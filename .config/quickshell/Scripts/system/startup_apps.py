#!/usr/bin/env python3
"""List and toggle XDG autostart entries (both ~/.config/autostart and /etc/xdg/autostart)."""

from __future__ import annotations

import json
import os
import re
import sys
import tempfile
from pathlib import Path

SAFE_ID = re.compile(r"^[A-Za-z0-9_.-]+\.desktop$")


def config_home() -> Path:
    return Path(os.environ.get("XDG_CONFIG_HOME", str(Path.home() / ".config"))).expanduser()


def autostart_dir() -> Path:
    return config_home() / "autostart"


def system_autostart_dirs() -> list[Path]:
    raw = os.environ.get("XDG_CONFIG_DIRS", "/etc/xdg")
    dirs: list[Path] = []
    seen: set[str] = set()
    user_dir = str(autostart_dir().resolve()) if autostart_dir().exists() else str(autostart_dir())
    for item in raw.split(":"):
        item = item.strip()
        if not item:
            continue
        candidate = Path(item).expanduser() / "autostart"
        key = str(candidate)
        if key not in seen and key != user_dir:
            seen.add(key)
            dirs.append(candidate)
    return dirs


def current_desktops() -> set[str]:
    raw = os.environ.get("XDG_CURRENT_DESKTOP", "Hyprland")
    tokens = {part.strip().casefold() for part in raw.split(":") if part.strip()}
    return tokens or {"hyprland"}


def parse_desktop_entry(path: Path) -> dict[str, str]:
    values: dict[str, str] = {}
    in_entry = False
    for raw_line in path.read_text(encoding="utf-8", errors="replace").splitlines():
        line = raw_line.strip()
        if line.startswith("[") and line.endswith("]"):
            in_entry = line == "[Desktop Entry]"
            continue
        if not in_entry or not line or line.startswith(("#", ";")) or "=" not in line:
            continue
        key, value = line.split("=", 1)
        values[key.strip()] = value.strip()
    return values


def _split_desktop_list(raw: str) -> set[str]:
    return {item.strip().casefold() for item in raw.split(";") if item.strip()}


def applies_to_desktop(values: dict[str, str], desktops: set[str] | None = None) -> bool:
    if desktops is None:
        desktops = current_desktops()
    only_in = values.get("OnlyShowIn", "")
    if only_in.strip():
        allowed = _split_desktop_list(only_in)
        if not (desktops & allowed):
            return False
    not_in = values.get("NotShowIn", "")
    if not_in.strip():
        blocked = _split_desktop_list(not_in)
        if desktops & blocked:
            return False
    return True


def _is_enabled(values: dict[str, str]) -> bool:
    hidden = values.get("Hidden", "false").lower() == "true"
    gnome_enabled = values.get("X-GNOME-Autostart-enabled", "true").lower() != "false"
    return (not hidden) and gnome_enabled


def _collect_system_entries() -> dict[str, tuple[Path, dict[str, str]]]:
    found: dict[str, tuple[Path, dict[str, str]]] = {}
    for directory in system_autostart_dirs():
        if not directory.is_dir():
            continue
        for path in sorted(directory.glob("*.desktop"), key=lambda p: p.name.casefold()):
            if path.name in found or not path.is_file():
                continue
            try:
                found[path.name] = (path, parse_desktop_entry(path))
            except OSError:
                continue
    return found


def list_entries() -> list[dict]:
    desktops = current_desktops()
    sys_entries = _collect_system_entries()
    user_dir = autostart_dir()
    user_entries: dict[str, tuple[Path, dict[str, str]]] = {}
    if user_dir.is_dir():
        for path in sorted(user_dir.glob("*.desktop"), key=lambda p: p.name.casefold()):
            if not path.is_file():
                continue
            try:
                user_entries[path.name] = (path, parse_desktop_entry(path))
            except OSError:
                continue

    entries: list[dict] = []
    all_ids = sorted(set(sys_entries.keys()) | set(user_entries.keys()), key=str.casefold)
    for entry_id in all_ids:
        sys_item = sys_entries.get(entry_id)
        user_item = user_entries.get(entry_id)

        if user_item is not None and sys_item is not None:
            sys_vals = sys_item[1]
            user_vals = user_item[1]
            merged = dict(sys_vals)
            merged.update(user_vals)
            source = "override"
            effective_vals = merged
        elif user_item is not None:
            source = "user"
            effective_vals = user_item[1]
        elif sys_item is not None:
            sys_vals = sys_item[1]
            if not applies_to_desktop(sys_vals, desktops):
                continue
            source = "system"
            effective_vals = sys_vals
        else:
            continue

        stem = entry_id[:-8] if entry_id.endswith(".desktop") else entry_id
        entries.append({
            "id": entry_id,
            "name": effective_vals.get("Name", stem) or stem,
            "comment": effective_vals.get("Comment", ""),
            "exec": effective_vals.get("Exec", ""),
            "enabled": _is_enabled(effective_vals),
            "icon": effective_vals.get("Icon", ""),
            "source": source,
        })

    entries.sort(key=lambda item: (item["name"].casefold(), item["id"].casefold()))
    return entries


def update_key(lines: list[str], key: str, value: str | None) -> list[str]:
    section_start = None
    section_end = len(lines)
    for index, line in enumerate(lines):
        if line.strip() == "[Desktop Entry]":
            section_start = index
            break
    if section_start is None:
        raise ValueError("The file has no [Desktop Entry] section")

    for index in range(section_start + 1, len(lines)):
        if lines[index].strip().startswith("[") and lines[index].strip().endswith("]"):
            section_end = index
            break

    before = lines[:section_start + 1]
    section = lines[section_start + 1:section_end]
    after = lines[section_end:]
    updated_section = []
    found = False
    for line in section:
        if line.strip().startswith(key + "="):
            if not found and value is not None:
                updated_section.append(f"{key}={value}")
            found = True
        else:
            updated_section.append(line)

    if value is not None and not found:
        updated_section.append(f"{key}={value}")
    return before + updated_section + after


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


def set_enabled(entry_id: str, enabled: bool) -> dict:
    if not SAFE_ID.fullmatch(entry_id):
        raise ValueError("Invalid startup entry name")

    user_dir = autostart_dir()
    user_dir.mkdir(parents=True, exist_ok=True)
    user_root = user_dir.resolve()
    user_path = (user_root / entry_id).resolve()
    if user_path.parent != user_root:
        raise ValueError("Invalid startup entry path")

    sys_entries = _collect_system_entries()
    sys_item = sys_entries.get(entry_id)

    if not user_path.exists():
        if sys_item is None:
            raise FileNotFoundError("Startup entry was not found")
        sys_path, sys_vals = sys_item
        if enabled:
            if _is_enabled(sys_vals):
                return {"ok": True, "message": f"Enabled {entry_id}"}
            lines = sys_path.read_text(encoding="utf-8", errors="replace").splitlines()
            lines = update_key(lines, "Hidden", None)
            lines = update_key(lines, "X-GNOME-Autostart-enabled", "true")
            _atomic_write_text(user_path, "\n".join(lines) + "\n", mode=0o644)
        else:
            display_name = sys_vals.get("Name") or entry_id[:-8]
            lines = [
                "[Desktop Entry]",
                "Type=Application",
                f"Name={display_name}",
                "Hidden=true",
                "X-GNOME-Autostart-enabled=false",
            ]
            _atomic_write_text(user_path, "\n".join(lines) + "\n", mode=0o644)
        return {"ok": True, "message": f"{'Enabled' if enabled else 'Disabled'} {entry_id}"}

    if not user_path.is_file():
        raise FileNotFoundError("Startup entry was not found")

    user_vals = parse_desktop_entry(user_path)
    if enabled and sys_item is not None:
        _, sys_vals = sys_item
        if not user_vals.get("Exec") and _is_enabled(sys_vals):
            user_path.unlink()
            return {"ok": True, "message": f"Enabled {entry_id} (restored system default)"}

    original = user_path.read_text(encoding="utf-8", errors="replace")
    lines = original.splitlines()
    if enabled:
        lines = update_key(lines, "Hidden", None)
        lines = update_key(lines, "X-GNOME-Autostart-enabled", "true")
    else:
        lines = update_key(lines, "Hidden", "true")
        lines = update_key(lines, "X-GNOME-Autostart-enabled", "false")

    mode = user_path.stat().st_mode & 0o777
    _atomic_write_text(user_path, "\n".join(lines) + "\n", mode=mode)
    return {"ok": True, "message": f"{'Enabled' if enabled else 'Disabled'} {entry_id}"}


def main() -> int:
    try:
        if len(sys.argv) == 2 and sys.argv[1] == "list":
            print(json.dumps(list_entries()))
            return 0
        if len(sys.argv) == 4 and sys.argv[1] == "set":
            enabled_arg = sys.argv[3].strip().lower()
            if enabled_arg not in {"true", "false"}:
                raise ValueError("Expected true or false")
            print(json.dumps(set_enabled(sys.argv[2], enabled_arg == "true")))
            return 0
        print(json.dumps({"ok": False, "message": "Usage: startup_apps.py list | set ENTRY.desktop true|false"}))
        return 2
    except (OSError, ValueError) as error:
        print(json.dumps({"ok": False, "message": str(error)}))
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
