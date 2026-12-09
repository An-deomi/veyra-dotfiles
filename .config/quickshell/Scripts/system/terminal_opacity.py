#!/usr/bin/env python3
"""Read and update Foot and Kitty background opacity settings atomically."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

MIN_OPACITY = 40
MAX_OPACITY = 100
DEFAULT_OPACITY = 90


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config"))).expanduser()


def foot_config_path() -> Path:
    return config_home() / "foot" / "foot.ini"


def kitty_config_path() -> Path:
    return config_home() / "kitty" / "kitty.conf"


def clamp_percent(raw: int | float | str) -> int:
    val = int(round(float(raw)))
    return max(MIN_OPACITY, min(MAX_OPACITY, val))


def _atomic_write_text(path: Path, payload: str, mode: int = 0o644) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(payload)
        os.chmod(temp_name, mode)
        os.replace(temp_name, path)
    except Exception:
        try:
            os.unlink(temp_name)
        except OSError:
            pass
        raise


def _is_live_session() -> bool:
    if not os.environ.get("WAYLAND_DISPLAY"):
        return False
    try:
        real_home = Path.home().resolve()
        cfg = config_home().resolve()
        return cfg == real_home / ".config" or real_home in cfg.parents
    except OSError:
        return False


def read_foot_opacity(path: Path | None = None) -> int:
    target = path or foot_config_path()
    if not target.is_file():
        return DEFAULT_OPACITY
    section = ""
    candidates: dict[str, str] = {}
    for raw_line in target.read_text(encoding="utf-8", errors="replace").splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith(("#", ";")):
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            section = stripped[1:-1].strip().lower()
            continue
        if "=" in stripped and section in ("colors-dark", "colors"):
            key, value = stripped.split("=", 1)
            if key.strip().lower() == "alpha":
                candidates[section] = value.strip()
    raw_val = candidates.get("colors-dark") or candidates.get("colors")
    if not raw_val:
        return DEFAULT_OPACITY
    try:
        return clamp_percent(float(raw_val) * 100.0)
    except ValueError:
        return DEFAULT_OPACITY


def read_kitty_opacity(path: Path | None = None) -> int:
    target = path or kitty_config_path()
    if not target.is_file():
        return DEFAULT_OPACITY
    for raw_line in target.read_text(encoding="utf-8", errors="replace").splitlines():
        stripped = raw_line.strip()
        if not stripped or stripped.startswith("#"):
            continue
        match = re.match(r"^background_opacity\s+([0-9]+(?:\.[0-9]+)?)\b", stripped)
        if match:
            try:
                return clamp_percent(float(match.group(1)) * 100.0)
            except ValueError:
                return DEFAULT_OPACITY
    return DEFAULT_OPACITY


def _find_ini_section(lines: list[str], section_name: str) -> tuple[int, int] | None:
    target_header = f"[{section_name.lower()}]"
    start = None
    for idx, line in enumerate(lines):
        if line.strip().lower() == target_header:
            start = idx
            break
    if start is None:
        return None
    end = len(lines)
    for idx in range(start + 1, len(lines)):
        s = lines[idx].strip()
        if s.startswith("[") and s.endswith("]"):
            end = idx
            break
    return start, end


def set_foot_opacity(percent: int | float | str, path: Path | None = None) -> str:
    pct = clamp_percent(percent)
    formatted = f"{pct / 100.0:.2f}"
    target = path or foot_config_path()
    mode = (target.stat().st_mode & 0o777) if target.is_file() else 0o644
    lines = target.read_text(encoding="utf-8", errors="replace").splitlines() if target.is_file() else []

    bounds = _find_ini_section(lines, "colors-dark") or _find_ini_section(lines, "colors")
    if bounds is not None:
        start, end = bounds
        replaced = False
        new_section = []
        for line in lines[start + 1:end]:
            stripped = line.strip()
            if not stripped.startswith(("#", ";")) and re.match(r"^alpha\s*=", stripped, re.IGNORECASE):
                if not replaced:
                    new_section.append(f"alpha={formatted}")
                    replaced = True
            else:
                new_section.append(line)
        if not replaced:
            new_section.append(f"alpha={formatted}")
        updated_lines = lines[:start + 1] + new_section + lines[end:]
    else:
        updated_lines = list(lines)
        if updated_lines and updated_lines[-1].strip() != "":
            updated_lines.append("")
        updated_lines.extend(["[colors-dark]", f"alpha={formatted}"])

    _atomic_write_text(target, "\n".join(updated_lines) + "\n", mode=mode)
    return formatted


def set_kitty_opacity(percent: int | float | str, path: Path | None = None, notify_live: bool = True) -> str:
    pct = clamp_percent(percent)
    formatted = f"{pct / 100.0:.2f}"
    target = path or kitty_config_path()
    mode = (target.stat().st_mode & 0o777) if target.is_file() else 0o644
    lines = target.read_text(encoding="utf-8", errors="replace").splitlines() if target.is_file() else []

    updated_lines: list[str] = []
    replaced = False
    for line in lines:
        stripped = line.strip()
        if not stripped.startswith("#") and re.match(r"^background_opacity\b", stripped):
            if not replaced:
                updated_lines.append(f"background_opacity          {formatted}")
                replaced = True
        else:
            updated_lines.append(line)
    if not replaced:
        if updated_lines and updated_lines[-1].strip() != "":
            updated_lines.append("")
        updated_lines.append(f"background_opacity          {formatted}")

    _atomic_write_text(target, "\n".join(updated_lines) + "\n", mode=mode)

    if notify_live and _is_live_session() and shutil.which("pkill"):
        try:
            subprocess.run(["pkill", "-USR1", "-x", "kitty"], check=False, timeout=2)
        except (OSError, subprocess.SubprocessError):
            pass

    return formatted


def main(argv: list[str]) -> int:
    try:
        if len(argv) == 2 and argv[1] == "read":
            print(json.dumps({
                "foot": read_foot_opacity(),
                "kitty": read_kitty_opacity(),
            }))
            return 0
        if len(argv) == 4 and argv[1] == "set":
            target = argv[2].strip().lower()
            pct = clamp_percent(argv[3])
            if target == "foot":
                value = set_foot_opacity(pct)
            elif target == "kitty":
                value = set_kitty_opacity(pct)
            else:
                raise ValueError("Target must be 'foot' or 'kitty'")
            print(json.dumps({"ok": True, "target": target, "percent": pct, "value": value}))
            return 0
        if len(argv) == 4 and argv[1] == "sync":
            foot_pct = clamp_percent(argv[2])
            kitty_pct = clamp_percent(argv[3])
            foot_val = set_foot_opacity(foot_pct)
            kitty_val = set_kitty_opacity(kitty_pct)
            print(json.dumps({
                "ok": True,
                "foot": {"percent": foot_pct, "value": foot_val},
                "kitty": {"percent": kitty_pct, "value": kitty_val},
            }))
            return 0
        print(json.dumps({"ok": False, "message": "Usage: terminal_opacity.py read | set <foot|kitty> <percent> | sync <foot_pct> <kitty_pct>"}))
        return 2
    except (OSError, ValueError) as exc:
        print(json.dumps({"ok": False, "message": str(exc)}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
