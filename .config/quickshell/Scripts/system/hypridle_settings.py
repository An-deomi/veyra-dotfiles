#!/usr/bin/env python3
"""Safe, targeted Hypridle configuration editor for Veyra's Settings UI.

Supports updating timeout values for lock, DPMS-off, suspend, and auto-dim
listeners, toggling auto-dim before lock, and gating automatic suspend on
battery power (Discharging) while creating timestamped backups before every
atomic write.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from datetime import datetime
from pathlib import Path
from typing import Any

ACTIONS = ("lock", "screen_off", "suspend")
ACTION_LABELS = {
    "lock": "Lock screen",
    "screen_off": "Turn display off",
    "suspend": "Suspend system",
}
BATTERY_SUSPEND_CMD = "sh -c 'grep -q Discharging /sys/class/power_supply/BAT*/status 2>/dev/null && systemctl suspend'"
PLAIN_SUSPEND_CMD = "systemctl suspend"
DEFAULT_DIM_BLOCK = [
    "listener {\n",
    "  timeout = {seconds}\n",
    "  on-timeout = brightnessctl -s set 15% 2>/dev/null || true\n",
    "  on-resume = brightnessctl -r 2>/dev/null || true\n",
    "}\n",
]


def emit(data: dict[str, Any], exit_code: int = 0) -> None:
    print(json.dumps(data, ensure_ascii=False))
    raise SystemExit(exit_code)


def uncomment(line: str) -> str:
    """Strip Hyprlang # comments while respecting single/double quotes."""
    quote = ""
    escaped = False
    for i, char in enumerate(line):
        if escaped:
            escaped = False
            continue
        if char == "\\":
            escaped = True
            continue
        if quote:
            if char == quote:
                quote = ""
            continue
        if char in ("'", '"'):
            quote = char
        elif char == "#":
            return line[:i]
    return line


def brace_delta(code: str) -> int:
    quote = ""
    escaped = False
    delta = 0
    for char in code:
        if escaped:
            escaped = False
            continue
        if char == "\\":
            escaped = True
            continue
        if quote:
            if char == quote:
                quote = ""
            continue
        if char in ("'", '"'):
            quote = char
        elif char == "{":
            delta += 1
        elif char == "}":
            delta -= 1
    return delta


def process_argvs() -> list[list[str]]:
    found: list[list[str]] = []
    proc = Path("/proc")
    try:
        entries = list(proc.iterdir())
    except OSError:
        return found
    for entry in entries:
        if not entry.name.isdigit():
            continue
        try:
            if entry.stat().st_uid != os.getuid():
                continue
            if (entry / "comm").read_text(errors="replace").strip() != "hypridle":
                continue
            raw = (entry / "cmdline").read_bytes()
            argv = [part.decode(errors="replace") for part in raw.split(b"\0") if part]
            if argv and Path(argv[0]).name == "hypridle":
                found.append(argv)
        except (OSError, PermissionError):
            continue
    return found


def choose_config(argvs: list[list[str]]) -> Path:
    for argv in argvs:
        for idx, arg in enumerate(argv[:-1]):
            if arg in ("-c", "--config"):
                p = Path(os.path.expandvars(os.path.expanduser(argv[idx + 1])))
                if not p.is_absolute():
                    try:
                        cwd = Path(f"/proc/{next_pid_for_argv(argv)}/cwd").resolve()
                        p = cwd / p
                    except (StopIteration, OSError):
                        p = Path.cwd() / p
                return p
            if arg.startswith("--config="):
                return Path(os.path.expandvars(os.path.expanduser(arg.split("=", 1)[1])))
    xdg = os.environ.get("XDG_CONFIG_HOME")
    base = Path(xdg).expanduser() if xdg else Path.home() / ".config"
    return base / "hypr" / "hypridle.conf"


def next_pid_for_argv(argv: list[str]) -> int:
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            raw = (entry / "cmdline").read_bytes()
            candidate = [part.decode(errors="replace") for part in raw.split(b"\0") if part]
            if candidate == argv:
                return int(entry.name)
        except OSError:
            continue
    raise StopIteration


def variable_map(lines: list[str]) -> dict[str, str]:
    variables: dict[str, str] = {}
    for line in lines:
        code = uncomment(line)
        match = re.match(r"^\s*\$([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.*?)\s*$", code)
        if match:
            variables[match.group(1)] = match.group(2)
    return variables


def expand_vars(command: str, variables: dict[str, str]) -> str:
    result = command
    for _ in range(4):
        changed = False
        for name, value in variables.items():
            new, count = re.subn(rf"\${re.escape(name)}\b", lambda _m, v=value: v, result)
            if count:
                changed = True
                result = new
        if not changed:
            break
    return result


def classify_command(command: str, variables: dict[str, str]) -> str | None:
    command = expand_vars(command, variables).lower()
    # Brightness auto-dim commands.
    if re.search(r"\bbrightnessctl\b", command) and re.search(r"\bset\b", command):
        return "dim"
    # Lock-session commands or recognizable Wayland lock applications.
    lock_patterns = (
        r"\bloginctl\s+lock-session\b",
        r"\bqs\s+ipc\s+call\s+lockscreen\s+lock\b",
        r"\b(?:hyprlock|swaylock|gtklock|waylock|betterlockscreen)\b",
        r"\b(loginctl\s+lock|lockscreen\.sh|lock_screen)\b",
    )
    if any(re.search(pattern, command) for pattern in lock_patterns):
        return "lock"
    if re.search(r"\bdpms\b", command) and re.search(r"\b(?:off|disable)\b", command):
        return "screen_off"
    if re.search(r"\bsystemctl\s+(?:suspend|hibernate|hybrid-sleep|suspend-then-hibernate)\b", command) or re.search(r"\bloginctl\s+(?:suspend|hibernate)\b", command) or re.search(r"\bzzz\b", command):
        return "suspend"
    return None


def is_battery_guarded_suspend(command: str) -> bool:
    lower = command.lower()
    return "discharging" in lower and "systemctl" in lower and "suspend" in lower


def supports_battery_suspend_toggle(command: str) -> bool:
    stripped = command.strip().lower()
    return stripped == PLAIN_SUSPEND_CMD or is_battery_guarded_suspend(command)


def find_commented_dim_block(lines: list[str]) -> dict[str, Any] | None:
    """Locate a commented-out brightnessctl auto-dim listener block."""
    i = 0
    while i < len(lines):
        m = re.match(r"^\s*#\s*listener\s*\{", lines[i])
        if m:
            start = i
            j = i + 1
            timeout_line: int | None = None
            timeout_val: int | None = None
            has_dim_cmd = False
            while j < len(lines):
                raw = lines[j]
                if not re.match(r"^\s*#", raw):
                    break
                uncommented = re.sub(r"^\s*#\s?", "", raw)
                tm = re.match(r"^\s*timeout\s*=\s*(\d+)\b", uncommented)
                if tm:
                    timeout_line = j
                    timeout_val = int(tm.group(1))
                if re.search(r"\bbrightnessctl\b.*\bset\b", uncommented, flags=re.IGNORECASE):
                    has_dim_cmd = True
                if re.match(r"^\s*\}\s*$", uncommented):
                    if has_dim_cmd:
                        return {
                            "start": start,
                            "end": j,
                            "timeout_line": timeout_line,
                            "timeout": timeout_val or 180,
                        }
                    break
                j += 1
            i = j + 1
        else:
            i += 1
    return None


def parse_listeners(text: str) -> tuple[list[dict[str, Any]], dict[str, str]]:
    lines = text.splitlines(keepends=True)
    variables = variable_map(lines)
    blocks: list[dict[str, Any]] = []
    start: int | None = None
    depth = 0
    for i, line in enumerate(lines):
        code = uncomment(line)
        if start is None:
            if re.match(r"^\s*listener\s*\{", code):
                start = i
                depth = brace_delta(code)
                if depth == 0:
                    blocks.append(read_listener(lines, start, i, variables))
                    start = None
        else:
            depth += brace_delta(code)
            if depth == 0:
                blocks.append(read_listener(lines, start, i, variables))
                start = None
    return blocks, variables


def read_listener(lines: list[str], start: int, end: int, variables: dict[str, str]) -> dict[str, Any]:
    timeout_line: int | None = None
    timeout_value: int | None = None
    command_line: int | None = None
    timeout_command = ""
    for i in range(start + 1, end):
        code = uncomment(lines[i])
        timeout_match = re.match(r"^\s*timeout\s*=\s*(\d+)\b", code)
        if timeout_match:
            timeout_line = i
            timeout_value = int(timeout_match.group(1))
        command_match = re.match(r"^\s*on-timeout\s*=\s*(.*?)\s*$", code)
        if command_match:
            command_line = i
            timeout_command = command_match.group(1).strip()
    return {
        "start": start,
        "end": end,
        "timeout_line": timeout_line,
        "timeout": timeout_value,
        "command_line": command_line,
        "command": timeout_command,
        "action": classify_command(timeout_command, variables),
    }


def inspect_config(path: Path) -> dict[str, Any]:
    result: dict[str, Any] = {
        "ok": False,
        "config": str(path),
        "message": "",
        "actions": {key: {"found": False, "minutes": 0, "count": 0} for key in ACTIONS},
        "suspend_on_battery_only": False,
        "battery_suspend_supported": False,
        "auto_dim_enabled": False,
        "auto_dim_supported": False,
        "dim_minutes": 3,
    }
    if not path.is_file():
        result["message"] = f"Hypridle config not found: {path}. The controls stay disabled rather than creating a new idle configuration."
        return result
    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        result["message"] = f"Could not read {path}: {exc}"
        return result
    lines = text.splitlines(keepends=True)
    blocks, _ = parse_listeners(text)
    result["ok"] = True
    for action in ACTIONS:
        matches = [block for block in blocks if block["action"] == action]
        target = result["actions"][action]
        target["count"] = len(matches)
        target["found"] = len(matches) == 1 and matches[0]["timeout_line"] is not None and matches[0]["timeout"] is not None
        if target["found"]:
            target["minutes"] = max(1, int(round(matches[0]["timeout"] / 60)))
        elif len(matches) > 1:
            target["reason"] = "Multiple matching listeners; edit manually to avoid changing the wrong one."
        else:
            target["reason"] = "No recognizable listener found."

    suspend_matches = [block for block in blocks if block["action"] == "suspend"]
    if len(suspend_matches) == 1 and suspend_matches[0]["command_line"] is not None:
        cmd = suspend_matches[0]["command"]
        result["battery_suspend_supported"] = supports_battery_suspend_toggle(cmd)
        result["suspend_on_battery_only"] = is_battery_guarded_suspend(cmd)

    dim_matches = [block for block in blocks if block["action"] == "dim"]
    if len(dim_matches) == 1 and dim_matches[0]["timeout"] is not None:
        result["auto_dim_supported"] = True
        result["auto_dim_enabled"] = True
        result["dim_minutes"] = max(1, int(round(dim_matches[0]["timeout"] / 60)))
    else:
        commented_dim = find_commented_dim_block(lines)
        if commented_dim is not None:
            result["auto_dim_supported"] = True
            result["auto_dim_enabled"] = False
            result["dim_minutes"] = max(1, int(round(commented_dim["timeout"] / 60)))
        elif result["actions"]["lock"]["found"]:
            result["auto_dim_supported"] = True
            result["auto_dim_enabled"] = False
            result["dim_minutes"] = max(1, min(3, result["actions"]["lock"]["minutes"]))

    present = [f"{ACTION_LABELS[a]}: {result['actions'][a]['minutes']} min" for a in ACTIONS if result["actions"][a]["found"]]
    missing = [ACTION_LABELS[a] for a in ACTIONS if not result["actions"][a]["found"]]
    summary = "; ".join(present) if present else "No supported timeout listeners were detected."
    if result["auto_dim_enabled"]:
        summary += f"; Auto-dim: {result['dim_minutes']} min"
    if result["suspend_on_battery_only"]:
        summary += " (suspend on battery only)"
    if missing:
        summary += " Not detected: " + ", ".join(missing) + "."
    result["message"] = summary
    return result


def atomic_write(path: Path, content: str, original_mode: int) -> None:
    fd, temp_name = tempfile.mkstemp(prefix=f".{path.name}.veyra-", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8", newline="") as stream:
            stream.write(content)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temp_name, original_mode)
        os.replace(temp_name, path)
    finally:
        try:
            os.unlink(temp_name)
        except FileNotFoundError:
            pass


def restart_hypridle(argvs: list[list[str]]) -> str:
    systemctl = shutil.which("systemctl")
    if systemctl:
        try:
            active = subprocess.run([systemctl, "--user", "is-active", "--quiet", "hypridle.service"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3).returncode == 0
        except (OSError, subprocess.SubprocessError):
            active = False
        if active:
            try:
                result = subprocess.run([systemctl, "--user", "restart", "hypridle.service"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, timeout=8)
                if result.returncode == 0:
                    return "Hypridle restarted through its user service."
                return "Settings saved, but the Hypridle user service could not restart. Restart hypridle manually to apply them."
            except (OSError, subprocess.SubprocessError):
                return "Settings saved, but the Hypridle user service could not restart. Restart hypridle manually to apply them."
    if not argvs:
        return "Settings saved. Hypridle is not running; changes will apply when it starts."
    binary = shutil.which("hypridle")
    if not binary:
        return "Settings saved, but the hypridle executable was not found for restart."
    argv = argvs[0]
    pids: list[int] = []
    for entry in Path("/proc").iterdir():
        if not entry.name.isdigit():
            continue
        try:
            if entry.stat().st_uid == os.getuid() and (entry / "comm").read_text(errors="replace").strip() == "hypridle":
                pids.append(int(entry.name))
        except OSError:
            continue
    try:
        for pid in pids:
            os.kill(pid, signal.SIGTERM)
        deadline = time.monotonic() + 2.0
        while time.monotonic() < deadline:
            alive = []
            for pid in pids:
                if Path(f"/proc/{pid}").exists():
                    alive.append(pid)
            if not alive:
                break
            time.sleep(0.05)
        # Preserve the running daemon's original command-line arguments, including -c.
        if not argv or Path(argv[0]).name != "hypridle":
            argv = [binary]
        restarted = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True, close_fds=True)
        time.sleep(0.3)
        if restarted.poll() is not None:
            return "Settings saved, but Hypridle exited immediately after restart. Check hypridle's log/config syntax."
        return "Hypridle restarted with the updated configuration."
    except (OSError, subprocess.SubprocessError):
        return "Settings saved, but Hypridle could not be restarted. Restart it manually to apply them."


def apply_changes(
    path: Path,
    requested: dict[str, int],
    argvs: list[list[str]],
    *,
    suspend_on_battery_only: bool | None = None,
    auto_dim_enabled: bool | None = None,
    dim_minutes: int | None = None,
) -> dict[str, Any]:
    status = inspect_config(path)
    if not status["ok"]:
        return status
    try:
        original = path.read_text(encoding="utf-8")
    except OSError as exc:
        status["ok"] = False
        status["message"] = f"Could not read {path}: {exc}"
        return status
    lines = original.splitlines(keepends=True)
    blocks, _variables = parse_listeners(original)
    to_update: dict[int, int] = {}
    changed: list[str] = []
    not_found: list[str] = []
    for action, minutes in requested.items():
        if action not in ACTIONS:
            continue
        matches = [block for block in blocks if block["action"] == action]
        if len(matches) != 1 or matches[0]["timeout_line"] is None or matches[0]["timeout"] is None:
            not_found.append(ACTION_LABELS[action])
            continue
        bounded_minutes = max(1, min(480, int(minutes)))
        to_update[matches[0]["timeout_line"]] = bounded_minutes * 60
        changed.append(ACTION_LABELS[action])

    suspend_cmd_update: tuple[int, str] | None = None
    if suspend_on_battery_only is not None:
        suspend_matches = [block for block in blocks if block["action"] == "suspend"]
        if len(suspend_matches) == 1 and suspend_matches[0]["command_line"] is not None:
            cmd = suspend_matches[0]["command"]
            if supports_battery_suspend_toggle(cmd):
                target_cmd = BATTERY_SUSPEND_CMD if suspend_on_battery_only else PLAIN_SUSPEND_CMD
                suspend_cmd_update = (suspend_matches[0]["command_line"], target_cmd)
                changed.append("Battery-only suspend" if suspend_on_battery_only else "Always auto-suspend")

    dim_action: str | None = None
    dim_seconds = max(1, min(60, int(dim_minutes if dim_minutes is not None else status.get("dim_minutes", 3)))) * 60
    active_dim = [block for block in blocks if block["action"] == "dim"]
    commented_dim = find_commented_dim_block(lines)
    if auto_dim_enabled is True:
        if len(active_dim) == 1 and active_dim[0]["timeout_line"] is not None:
            to_update[active_dim[0]["timeout_line"]] = dim_seconds
            changed.append("Auto-dim")
        elif commented_dim is not None:
            dim_action = "uncomment"
            changed.append("Auto-dim")
        else:
            dim_action = "insert"
            changed.append("Auto-dim")
    elif auto_dim_enabled is False:
        if len(active_dim) == 1:
            dim_action = "comment"
            changed.append("Auto-dim disabled")

    if not to_update and suspend_cmd_update is None and dim_action is None:
        status["ok"] = False
        status["message"] = "No Hypridle setting was changed. " + ("Could not safely identify: " + ", ".join(not_found) if not_found else "")
        return status

    backup_root = Path.home() / ".local" / "share" / "veyra-backups" / "hypridle-settings"
    backup_root.mkdir(parents=True, exist_ok=True)
    stamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    backup_path = backup_root / f"hypridle.conf.{stamp}.bak"
    try:
        shutil.copy2(path, backup_path)
        for idx, new_seconds in to_update.items():
            line = lines[idx]
            match = re.match(r"^(\s*timeout\s*=\s*)(\d+)([^\r\n]*)(\r?\n?)\Z", line, flags=re.IGNORECASE)
            if not match:
                status["ok"] = False
                status["message"] = f"Timeout line changed format unexpectedly; no config written. Backup: {backup_path}"
                return status
            lines[idx] = f"{match.group(1)}{new_seconds}{match.group(3)}{match.group(4)}"

        if suspend_cmd_update is not None:
            cmd_idx, target_cmd = suspend_cmd_update
            line = lines[cmd_idx]
            match = re.match(r"^(\s*on-timeout\s*=\s*)(.*?)(\r?\n?)\Z", line, flags=re.IGNORECASE)
            if match:
                lines[cmd_idx] = f"{match.group(1)}{target_cmd}{match.group(3)}"

        if dim_action == "comment" and len(active_dim) == 1:
            blk = active_dim[0]
            for idx in range(blk["start"], blk["end"] + 1):
                if not lines[idx].lstrip().startswith("#"):
                    lines[idx] = "# " + lines[idx]
        elif dim_action == "uncomment" and commented_dim is not None:
            for idx in range(commented_dim["start"], commented_dim["end"] + 1):
                lines[idx] = re.sub(r"^(\s*)#\s?", r"\1", lines[idx], count=1)
                if idx == commented_dim["timeout_line"]:
                    tm = re.match(r"^(\s*timeout\s*=\s*)(\d+)([^\r\n]*)(\r?\n?)\Z", lines[idx], flags=re.IGNORECASE)
                    if tm:
                        lines[idx] = f"{tm.group(1)}{dim_seconds}{tm.group(3)}{tm.group(4)}"
        elif dim_action == "insert":
            lock_matches = [block for block in blocks if block["action"] == "lock"]
            insert_at = lock_matches[0]["start"] if lock_matches else len(lines)
            new_block = [item.format(seconds=dim_seconds) for item in DEFAULT_DIM_BLOCK] + ["\n"]
            lines[insert_at:insert_at] = new_block

        mode = path.stat().st_mode & 0o777
        atomic_write(path, "".join(lines), mode)
    except OSError as exc:
        status["ok"] = False
        status["message"] = f"Could not update {path}: {exc}. Backup: {backup_path}"
        return status
    restart_message = restart_hypridle(argvs)
    updated = inspect_config(path)
    updated["message"] = "Updated " + ", ".join(changed) + ". " + restart_message
    if not_found:
        updated["message"] += " Not changed because no unique listener was detected: " + ", ".join(not_found) + "."
    updated["backup"] = str(backup_path)
    return updated


def _parse_bool_flag(raw: str) -> bool:
    return raw.strip().lower() in ("1", "true", "yes", "on")


def main() -> None:
    argvs = process_argvs()
    config = choose_config(argvs)
    if len(sys.argv) < 2 or sys.argv[1] == "status":
        emit(inspect_config(config))
    if sys.argv[1] == "apply":
        requested: dict[str, int] = {}
        positional: list[str] = []
        suspend_on_battery_only: bool | None = None
        auto_dim_enabled: bool | None = None
        dim_minutes: int | None = None
        try:
            for arg in sys.argv[2:]:
                if arg.startswith("--battery-suspend="):
                    suspend_on_battery_only = _parse_bool_flag(arg.split("=", 1)[1])
                elif arg.startswith("--auto-dim="):
                    auto_dim_enabled = _parse_bool_flag(arg.split("=", 1)[1])
                elif arg.startswith("--dim-minutes="):
                    val = arg.split("=", 1)[1]
                    if val != "-":
                        dim_minutes = int(val)
                else:
                    positional.append(arg)
            if len(positional) > 0 and positional[0] != "-":
                requested["lock"] = int(positional[0])
            if len(positional) > 1 and positional[1] != "-":
                requested["screen_off"] = int(positional[1])
            if len(positional) > 2 and positional[2] != "-":
                requested["suspend"] = int(positional[2])
        except ValueError:
            emit({"ok": False, "config": str(config), "message": "Invalid timeout value supplied."}, 2)
        emit(
            apply_changes(
                config,
                requested,
                argvs,
                suspend_on_battery_only=suspend_on_battery_only,
                auto_dim_enabled=auto_dim_enabled,
                dim_minutes=dim_minutes,
            ),
            0,
        )
    emit({"ok": False, "config": str(config), "message": "Usage: hypridle_settings.py status | apply [lock_minutes|-] [screen_off_minutes|-] [suspend_minutes|-] [--battery-suspend=true|false] [--auto-dim=true|false] [--dim-minutes=N]"}, 2)


if __name__ == "__main__":
    main()
