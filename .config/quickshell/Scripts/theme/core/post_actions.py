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


def _safe_relative_template_path(template_folder: Path, rel_value: str, *, allow_dir: bool = False) -> Path:
    if not rel_value or "\x00" in rel_value or "\\" in rel_value or rel_value.startswith("/"):
        raise ValueError(f"Unsafe relative path in template hook: {rel_value!r}")
    parts = rel_value.split("/")
    if ":" in parts[0]:
        raise ValueError(f"Unsafe path prefix in template hook: {rel_value!r}")
    for part in parts:
        if part in ("", ".", ".."):
            raise ValueError(f"Unsafe path segment in template hook: {rel_value!r}")
    root_resolved = template_folder.resolve(strict=True)
    cur = root_resolved
    for part in parts:
        cur = cur / part
        if cur.is_symlink():
            raise ValueError(f"Symlink rejected in template hook path: {rel_value!r}")
    candidate = cur.resolve(strict=False)
    if not candidate.is_relative_to(root_resolved) or candidate == root_resolved:
        raise ValueError(f"Template hook path escapes template directory: {rel_value!r}")
    if allow_dir:
        if not candidate.exists():
            raise ValueError(f"Template hook source does not exist: {rel_value!r}")
    elif not candidate.is_file():
        raise ValueError(f"Template hook file not found: {rel_value!r}")
    return candidate


def run_json_restore(target_path: Path) -> bool:
    """Restore *target_path* from its one-time .veyra-backup file if present and safe."""
    if target_path.is_symlink():
        raise ValueError(f"Refusing to restore symlink target: {target_path}")
    backup_path = target_path.with_name(target_path.name + ".veyra-backup")
    if backup_path.is_symlink() or not backup_path.is_file():
        return False
    shutil.copy2(backup_path, target_path)
    backup_path.unlink(missing_ok=True)
    return True


def _deep_merge_mapping(dst: dict[str, Any], updates: dict[str, Any]) -> bool:
    changed = False
    for key, val in updates.items():
        if isinstance(val, dict) and isinstance(dst.get(key), dict):
            if _deep_merge_mapping(dst[key], val):
                changed = True
        elif dst.get(key) != val:
            dst[key] = val
            changed = True
    return changed


def run_yaml_merge(
    source_bytes: bytes,
    target_path: Path,
    *,
    section_key: str,
    merge_keys: tuple[str, ...],
) -> tuple[bool, bool]:
    """Safely merge *merge_keys* inside *section_key* from YAML *source_bytes* into *target_path*.

    Returns (updated, initialized_new). Creates a one-time .veyra-backup before first merge.
    """
    try:
        import yaml
    except ImportError as exc:
        raise RuntimeError("PyYAML is required for yaml_merge hooks") from exc

    if target_path.is_symlink():
        raise ValueError(f"Refusing to merge into symlink target: {target_path}")

    payload = yaml.safe_load(source_bytes.decode("utf-8"))
    if not isinstance(payload, dict):
        return False, False
    src_section = payload.get(section_key)
    if not isinstance(src_section, dict):
        return False, False
    valid_updates = {k: src_section[k] for k in merge_keys if k in src_section}
    if not valid_updates:
        return False, False

    if target_path.is_file():
        backup_path = target_path.with_name(target_path.name + ".veyra-backup")
        if not backup_path.exists():
            shutil.copy2(target_path, backup_path)
        existing_text = target_path.read_text(encoding="utf-8")
        existing = yaml.safe_load(existing_text) if existing_text.strip() else {}
        if existing is None:
            existing = {}
        if not isinstance(existing, dict):
            raise ValueError(f"{target_path.name} root is not a YAML mapping")
        dst_section = existing.setdefault(section_key, {})
        if dst_section is None:
            dst_section = {}
            existing[section_key] = dst_section
        if not isinstance(dst_section, dict):
            raise ValueError(f"{target_path.name} {section_key} is not a YAML mapping")
        changed = _deep_merge_mapping(dst_section, valid_updates)
        if changed:
            dumped = yaml.safe_dump(existing, sort_keys=False, allow_unicode=True)
            atomic_write_bytes(target_path, dumped.encode("utf-8"), durable=True, skip_if_unchanged=True)
        return changed, False

    target_path.parent.mkdir(parents=True, exist_ok=True)
    atomic_write_bytes(target_path, source_bytes, durable=True, skip_if_unchanged=True)
    return True, True


def run_yaml_restore(target_path: Path) -> bool:
    """Restore *target_path* from its one-time .veyra-backup file if present and safe."""
    return run_json_restore(target_path)


def run_copy_files(
    template_folder: Path,
    rel_src: str,
    target_path: Path,
    *,
    overwrite: bool = False,
) -> int:
    """Copy a regular file or directory tree from *template_folder*/*rel_src* to *target_path*."""
    src_path = _safe_relative_template_path(template_folder, rel_src, allow_dir=True)
    copied = 0
    if src_path.is_file():
        if target_path.is_symlink():
            raise ValueError(f"Refusing to overwrite symlink: {target_path}")
        if target_path.is_dir():
            dest_file = target_path / src_path.name
        else:
            dest_file = target_path
        if dest_file.is_symlink():
            raise ValueError(f"Refusing to overwrite symlink: {dest_file}")
        if overwrite or not dest_file.exists():
            dest_file.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src_path, dest_file)
            copied += 1
        return copied

    for dirpath, dirnames, filenames in os.walk(src_path, followlinks=False):
        base = Path(dirpath)
        dirnames[:] = [d for d in dirnames if not (base / d).is_symlink()]
        rel_dir = base.relative_to(src_path)
        for fname in filenames:
            src_file = base / fname
            if src_file.is_symlink() or not src_file.is_file():
                continue
            dest_file = target_path / rel_dir / fname
            if dest_file.is_symlink():
                raise ValueError(f"Refusing to overwrite symlink: {dest_file}")
            if overwrite or not dest_file.exists():
                dest_file.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src_file, dest_file)
                copied += 1
    return copied


def run_script_hook(
    template_folder: Path,
    rel_script: str,
    *,
    timeout: int = 30,
    env_extra: dict[str, str] | None = None,
) -> tuple[bool, str]:
    """Execute a validated template-local hook script directly (no shell=True)."""
    script_path = _safe_relative_template_path(template_folder, rel_script, allow_dir=False)
    if not os.access(script_path, os.X_OK):
        raise ValueError(f"Template hook script is not executable: {rel_script!r}")
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    bounded_timeout = max(1, min(120, int(timeout)))
    proc = subprocess.run(
        [str(script_path)],
        cwd=str(template_folder),
        env=env,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        timeout=bounded_timeout,
        check=False,
    )
    if proc.returncode != 0:
        err_text = (proc.stderr or proc.stdout or "").strip()
        detail = err_text if err_text else f"exit code {proc.returncode}"
        return False, detail
    out_text = (proc.stdout or "").strip()
    return True, out_text or "ok"


def run_declarative_hooks(
    phase: str,
    hooks: list[dict[str, Any]],
    tpl: dict[str, Any],
    home: Path,
    config_root: Path,
    outputs_by_resolved: dict[Path, bytes],
    changed_paths: set[Path],
    live_session: bool,
    allow_script_hooks: bool,
    expand_path_fn: Callable[..., Path],
    emit: EmitFn,
    mode: str = "dark",
) -> dict[str, Any]:
    """Execute declarative hooks (and consent-gated script hooks) for a lifecycle phase."""
    del config_root
    ran = 0
    skipped = 0
    failed = 0
    handled_targets: set[Path] = set()
    tid = str(tpl.get("id") or "")
    tname = str(tpl.get("name") or tid)
    folder = Path(tpl["folder"])

    for action in hooks or []:
        if not isinstance(action, dict):
            continue
        kind = str(action.get("type") or "").strip()
        try:
            if kind == "json_merge":
                src_path = expand_path_fn(str(action["source"]), home=home)
                src_resolved = src_path.resolve(strict=False)
                if src_resolved in outputs_by_resolved:
                    src_bytes = outputs_by_resolved[src_resolved]
                elif src_path.is_file():
                    src_bytes = src_path.read_bytes()
                else:
                    skipped += 1
                    continue
                target_path = expand_path_fn(str(action["target"]), home=home)
                section = str(action.get("section") or "").strip()
                keys = tuple(str(k) for k in (action.get("keys") or []) if isinstance(k, str) and k.strip())
                updated, initialized = run_json_merge(src_bytes, target_path, section_key=section, merge_keys=keys)
                handled_targets.add(target_path.resolve(strict=False))
                ran += 1
                if initialized:
                    emit(f"Veyra: initialized {target_path} from {tname}.", False)
                elif updated:
                    emit(f"Veyra: merged {tname} settings into {target_path}.", False)
            elif kind == "json_restore":
                target_path = expand_path_fn(str(action["target"]), home=home)
                restored = run_json_restore(target_path)
                handled_targets.add(target_path.resolve(strict=False))
                if restored:
                    ran += 1
                    emit(f"Veyra: restored backup for {target_path}.", False)
                else:
                    skipped += 1
            elif kind == "yaml_merge":
                src_path = expand_path_fn(str(action["source"]), home=home)
                src_resolved = src_path.resolve(strict=False)
                if src_resolved in outputs_by_resolved:
                    src_bytes = outputs_by_resolved[src_resolved]
                elif src_path.is_file():
                    src_bytes = src_path.read_bytes()
                else:
                    skipped += 1
                    continue
                target_path = expand_path_fn(str(action["target"]), home=home)
                section = str(action.get("section") or "").strip()
                keys = tuple(str(k) for k in (action.get("keys") or []) if isinstance(k, str) and k.strip())
                updated, initialized = run_yaml_merge(src_bytes, target_path, section_key=section, merge_keys=keys)
                handled_targets.add(target_path.resolve(strict=False))
                ran += 1
                if initialized:
                    emit(f"Veyra: initialized {target_path} from {tname}.", False)
                elif updated:
                    emit(f"Veyra: merged {tname} settings into {target_path}.", False)
            elif kind == "yaml_restore":
                target_path = expand_path_fn(str(action["target"]), home=home)
                restored = run_yaml_restore(target_path)
                handled_targets.add(target_path.resolve(strict=False))
                if restored:
                    ran += 1
                    emit(f"Veyra: restored backup for {target_path}.", False)
                else:
                    skipped += 1
            elif kind == "signal_process":
                when_changed = bool(action.get("whenChanged", True))
                if not live_session or (when_changed and not changed_paths):
                    skipped += 1
                    continue
                proc_name = str(action.get("process") or "").strip()
                sig_name = str(action.get("signal") or "SIGUSR1").strip().upper()
                sig_num = {"SIGUSR1": signal.SIGUSR1, "SIGUSR2": signal.SIGUSR2, "SIGHUP": signal.SIGHUP}.get(sig_name)
                if proc_name and sig_num is not None:
                    count = run_signal_process(proc_name, sig_num)
                    ran += 1
                    if count:
                        emit(f"Veyra: signalled {count} '{proc_name}' process(es) ({sig_name}).", False)
                else:
                    skipped += 1
            elif kind == "osc_pty_push":
                when_changed = bool(action.get("whenChanged", True))
                if not live_session or (when_changed and not changed_paths):
                    skipped += 1
                    continue
                src_path = expand_path_fn(str(action["source"]), home=home)
                src_resolved = src_path.resolve(strict=False)
                if src_resolved in outputs_by_resolved:
                    src_bytes = outputs_by_resolved[src_resolved]
                elif src_path.is_file():
                    src_bytes = src_path.read_bytes()
                else:
                    skipped += 1
                    continue
                procs = tuple(str(p).strip() for p in (action.get("processes") or []) if isinstance(p, str) and p.strip())
                if not procs:
                    skipped += 1
                    continue
                payload = _build_foot_osc_payload(src_bytes)
                refreshed, failures = run_osc_pty_push(procs, payload)
                handled_targets.add(src_resolved)
                ran += 1
                if refreshed:
                    emit(f"Veyra: live-updated palette in {len(refreshed)} running terminal(s).", False)
                elif failures:
                    emit("Veyra: live terminal color push failed: " + "; ".join(failures[:3]), True)
            elif kind == "copy_files":
                rel_src = str(action.get("from") or "").strip()
                target_path = expand_path_fn(str(action["to"]), home=home, allow_directory=True)
                copied = run_copy_files(folder, rel_src, target_path, overwrite=bool(action.get("overwrite", False)))
                ran += 1
                if copied:
                    emit(f"Veyra: copied {copied} file(s) for {tname}.", False)
            elif kind == "script":
                if tpl.get("untrustedImport"):
                    emit(f"Veyra: blocked script hook for untrusted imported template '{tname}'.", True)
                    skipped += 1
                    continue
                if not allow_script_hooks:
                    emit(f"Veyra: skipped script hook for '{tname}' (enable script hook consent to allow).", False)
                    skipped += 1
                    continue
                if phase == "postApply" and bool(action.get("whenChanged", True)) and not changed_paths:
                    skipped += 1
                    continue
                rel_script = str(action.get("path") or "").strip()
                timeout = int(action.get("timeout", 30))
                env_extra = {
                    "VEYRA_TEMPLATE_ID": tid,
                    "VEYRA_TEMPLATE_DIR": str(folder),
                    "VEYRA_HOME": str(home),
                    "VEYRA_HOOK_PHASE": phase,
                    "VEYRA_MODE": mode,
                    "VEYRA_LIVE_SESSION": "1" if live_session else "0",
                    "VEYRA_CHANGED_FILES": "\n".join(sorted(str(p) for p in changed_paths)),
                }
                ok, detail = run_script_hook(folder, rel_script, timeout=timeout, env_extra=env_extra)
                if ok:
                    ran += 1
                else:
                    failed += 1
                    emit(f"Veyra: hook script '{rel_script}' for '{tname}' failed: {detail}", True)
            else:
                skipped += 1
        except Exception as exc:
            failed += 1
            emit(f"Veyra: hook '{kind}' ({phase}) for '{tname}' failed: {exc}", True)

    return {"ran": ran, "skipped": skipped, "failed": failed, "handled_targets": handled_targets}
