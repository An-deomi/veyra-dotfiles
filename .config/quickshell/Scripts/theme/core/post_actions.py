"""Safe, declarative post-apply actions for Veyra custom templates (no shell hooks)."""
from __future__ import annotations

import configparser
import json
import os
import re
import shutil
import signal
import subprocess
from pathlib import Path
from typing import Any, Callable

from .io_utils import atomic_write_bytes

EmitFn = Callable[[str, bool], None]


def run_signal_process(process_name: str, sig: int = signal.SIGUSR1) -> int:
    """Send a POSIX signal to current user's processes matching *process_name*."""
    if not re.fullmatch(r"[A-Za-z0-9._-]{1,32}", process_name):
        raise ValueError(f"Unsupported process name for signal action: {process_name!r}")
    uid = os.getuid()
    signalled = 0
    proc_root = Path("/proc")
    if not proc_root.is_dir():
        return 0
    for entry in proc_root.iterdir():
        if not entry.name.isdigit():
            continue
        try:
            if entry.stat().st_uid != uid:
                continue
            comm = (entry / "comm").read_text(encoding="utf-8", errors="ignore").strip()
            if comm == process_name:
                os.kill(int(entry.name), sig)
                signalled += 1
        except OSError:
            continue
    return signalled


def run_osc_pty_push(process_names: tuple[str, ...], payload: bytes) -> tuple[list[str], list[str]]:
    """Push raw OSC escape bytes to slave PTYs of descendant shells under *process_names*."""
    ps_result = subprocess.run(
        ["ps", "-eo", "pid=,ppid=,comm=,tty="],
        capture_output=True,
        text=True,
        timeout=3,
        check=False,
    )
    if ps_result.returncode != 0:
        raise RuntimeError("could not inspect running terminal processes")

    processes: dict[int, tuple[int, str, str]] = {}
    children: dict[int, list[int]] = {}
    for line in ps_result.stdout.splitlines():
        fields = line.split(maxsplit=3)
        if len(fields) != 4:
            continue
        try:
            pid, ppid = int(fields[0]), int(fields[1])
        except ValueError:
            continue
        comm, tty = fields[2], fields[3].strip()
        processes[pid] = (ppid, comm, tty)
        children.setdefault(ppid, []).append(pid)

    roots = [pid for pid, (_ppid, comm, _tty) in processes.items() if comm in process_names]
    live_ttys: set[str] = set()
    for root_pid in roots:
        stack = [root_pid]
        visited: set[int] = set()
        while stack:
            pid = stack.pop()
            if pid in visited:
                continue
            visited.add(pid)
            record = processes.get(pid)
            if record is None:
                continue
            _ppid, _comm, tty = record
            if tty and tty not in ("?", "??", "-") and not tty.startswith("/"):
                live_ttys.add(tty)
            stack.extend(children.get(pid, []))

    refreshed: list[str] = []
    failures: list[str] = []
    for tty in sorted(live_ttys):
        device = Path("/dev") / tty
        fd = None
        try:
            fd = os.open(
                str(device),
                os.O_WRONLY | getattr(os, "O_NOCTTY", 0) | getattr(os, "O_NONBLOCK", 0),
            )
            sent = 0
            while sent < len(payload):
                amount = os.write(fd, payload[sent:])
                if amount <= 0:
                    raise OSError("no bytes written to terminal")
                sent += amount
            refreshed.append(tty)
        except OSError as exc:
            failures.append(f"{device}: {exc}")
        finally:
            if fd is not None:
                os.close(fd)
    return refreshed, failures


def run_json_merge(
    source_bytes: bytes,
    target_path: Path,
    *,
    section_key: str,
    merge_keys: tuple[str, ...],
) -> tuple[bool, bool]:
    """Safely merge *merge_keys* inside *section_key* from *source_bytes* into *target_path*.

    Returns (updated, initialized_new). Creates a one-time .veyra-backup before first merge.
    """
    payload = json.loads(source_bytes.decode("utf-8"))
    if not isinstance(payload, dict):
        return False, False
    src_section = payload.get(section_key)
    if not isinstance(src_section, dict):
        return False, False
    valid_updates = {k: src_section[k] for k in merge_keys if isinstance(src_section.get(k), dict)}
    if not valid_updates:
        return False, False

    if target_path.is_file():
        backup_path = target_path.with_name(target_path.name + ".veyra-backup")
        if not backup_path.exists():
            shutil.copy2(target_path, backup_path)
        existing = json.loads(target_path.read_text(encoding="utf-8"))
        if not isinstance(existing, dict):
            raise ValueError(f"{target_path.name} root is not a JSON object")
        dst_section = existing.setdefault(section_key, {})
        if not isinstance(dst_section, dict):
            raise ValueError(f"{target_path.name} {section_key} is not a JSON object")
        changed = False
        for k, v in valid_updates.items():
            if dst_section.get(k) != v:
                dst_section[k] = v
                changed = True
        if changed:
            merged_bytes = (json.dumps(existing, indent=2, ensure_ascii=False) + "\n").encode("utf-8")
            atomic_write_bytes(target_path, merged_bytes, durable=True, skip_if_unchanged=True)
        return changed, False

    atomic_write_bytes(target_path, source_bytes, durable=True, skip_if_unchanged=True)
    return True, True


def _build_foot_osc_payload(foot_theme_content: bytes) -> bytes:
    parser = configparser.ConfigParser(interpolation=None, strict=False)
    parser.read_string(foot_theme_content.decode("utf-8"))
    if not parser.has_section("colors-dark"):
        raise ValueError("generated Foot theme has no [colors-dark] section")
    foot_colors = parser["colors-dark"]

    def foot_color(key: str) -> str:
        raw = foot_colors.get(key, "").strip()
        value = raw.split()[0].lstrip("#") if raw else ""
        if not re.fullmatch(r"[0-9a-fA-F]{6}", value):
            raise ValueError(f"invalid or missing Foot color {key}={raw!r}")
        return "#" + value

    sequences = [
        f"\x1b]10;{foot_color('foreground')}\x1b\\",
        f"\x1b]11;{foot_color('background')}\x1b\\",
    ]
    for color_index in range(16):
        key = f"regular{color_index}" if color_index < 8 else f"bright{color_index - 8}"
        sequences.append(f"\x1b]4;{color_index};{foot_color(key)}\x1b\\")
    for extra_index in (16, 17, 74, 179, 244):
        extra_key = str(extra_index)
        if extra_key in foot_colors:
            sequences.append(f"\x1b]4;{extra_index};{foot_color(extra_key)}\x1b\\")

    cursor_parts = foot_colors.get("cursor", "").split()
    if len(cursor_parts) >= 2:
        cursor_color = cursor_parts[1].lstrip("#")
        if re.fullmatch(r"[0-9a-fA-F]{6}", cursor_color):
            sequences.append(f"\x1b]12;#{cursor_color}\x1b\\")
    sequences.extend([
        f"\x1b]17;{foot_color('selection-background')}\x1b\\",
        f"\x1b]19;{foot_color('selection-foreground')}\x1b\\",
    ])
    return "".join(sequences).encode("ascii")


def run_builtin_actions_for_outputs(
    home: Path,
    config_root: Path,
    outputs: list[tuple[Path, bytes]],
    changed_paths: set[Path],
    live_session: bool,
    emit: EmitFn,
    declarative_actions: list[dict[str, Any]] | None = None,
) -> None:
    """Run safe built-in & declarative post-actions matching rendered template outputs."""
    by_resolved = {target.resolve(): content for target, content in outputs}

    # 1. Foot live OSC PTY push
    foot_path = (config_root / "foot/themes/noctalia").resolve()
    if live_session and foot_path in by_resolved and foot_path in changed_paths:
        try:
            payload = _build_foot_osc_payload(by_resolved[foot_path])
            refreshed, failures = run_osc_pty_push(("foot", "footclient"), payload)
            if refreshed:
                emit(f"Veyra: live-updated Foot palette in {len(refreshed)} running terminal(s).", False)
            elif failures:
                emit("Veyra: wrote Foot's theme file, but live color push failed: " + "; ".join(failures[:3]), True)
        except Exception as exc:
            emit(f"Veyra: could not live-update Foot colors: {exc}", True)

    # 2. Antigravity safe JSON seed merge (~/.gemini/config/theme.json -> config.json)
    ag_theme_path = (home / ".gemini/config/theme.json").resolve()
    if ag_theme_path in by_resolved:
        try:
            ag_config_path = home / ".gemini/config/config.json"
            updated, initialized = run_json_merge(
                by_resolved[ag_theme_path],
                ag_config_path,
                section_key="userSettings",
                merge_keys=("customThemeSeedsDark", "customThemeSeedsLight"),
            )
            if initialized:
                emit("Veyra: initialized ~/.gemini/config/config.json with Antigravity theme seeds.", False)
            elif updated:
                emit("Veyra: synced Antigravity theme seeds into ~/.gemini/config/config.json.", False)
        except Exception as exc:
            emit(f"Veyra: could not merge Antigravity theme into config.json: {exc}", True)

    # 3. Cava live reload via SIGUSR1 when a cava theme/config output changed
    if live_session:
        cava_dir = (config_root / "cava").resolve()
        if any(p.is_relative_to(cava_dir) for p in changed_paths):
            try:
                count = run_signal_process("cava", signal.SIGUSR1)
                if count:
                    emit(f"Veyra: live-reloaded {count} running cava instance(s).", False)
            except Exception as exc:
                emit(f"Veyra: could not reload cava: {exc}", True)

    # 4. Optional declarative actions declared in template.json
    for action in declarative_actions or []:
        if not isinstance(action, dict):
            continue
        kind = str(action.get("type", "")).strip()
        if kind == "signal_process" and live_session and changed_paths:
            proc_name = str(action.get("process", "")).strip()
            sig_name = str(action.get("signal", "SIGUSR1")).strip().upper()
            sig_num = {"SIGUSR1": signal.SIGUSR1, "SIGUSR2": signal.SIGUSR2, "SIGHUP": signal.SIGHUP}.get(sig_name)
            if proc_name and sig_num is not None:
                try:
                    count = run_signal_process(proc_name, sig_num)
                    if count:
                        emit(f"Veyra: signalled {count} '{proc_name}' process(es) ({sig_name}).", False)
                except Exception as exc:
                    emit(f"Veyra: declarative signal action failed for {proc_name}: {exc}", True)
