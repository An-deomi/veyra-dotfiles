#!/usr/bin/env python3
"""Manage Veyra custom Hyprland keybindings and built-in shortcut overrides.

Built-in Veyra shortcuts remain in ~/.config/hypr/modules/keybinds.lua.
Custom shortcuts are stored in keybinds_custom.json -> keybinds_custom.lua.
Built-in rebinds, command overrides, and disabled flags are stored in
keybinds_overrides.json -> keybinds_overrides.lua.
"""

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import uuid
from pathlib import Path

MOD_ORDER = ("SUPER", "CTRL", "ALT", "SHIFT")
MOD_ALIASES = {
    "SUPER": "SUPER",
    "META": "SUPER",
    "WIN": "SUPER",
    "MOD": "SUPER",
    "CTRL": "CTRL",
    "CONTROL": "CTRL",
    "ALT": "ALT",
    "SHIFT": "SHIFT",
}
ALLOWED_CATEGORIES = {
    "Applications",
    "Windows",
    "Workspaces",
    "System",
    "Quickshell",
    "My Shortcuts",
}
CANONICAL_KEYS = {
    "return": "Return",
    "enter": "Return",
    "space": "Space",
    "tab": "Tab",
    "esc": "Escape",
    "escape": "Escape",
    "backspace": "BackSpace",
    "delete": "Delete",
    "insert": "Insert",
    "home": "Home",
    "end": "End",
    "page_up": "Page_Up",
    "page_down": "Page_Down",
    "up": "Up",
    "down": "Down",
    "left": "Left",
    "right": "Right",
    "print": "Print",
    "pause": "Pause",
    "menu": "Menu",
    "minus": "Minus",
    "equal": "Equal",
    "comma": "comma",
    "period": "period",
}
KEY_RE = re.compile(
    r"^(?:[A-Z0-9]|F(?:[1-9]|1[0-2])|"
    r"RETURN|ENTER|SPACE|TAB|ESC|ESCAPE|BACKSPACE|DELETE|INSERT|HOME|END|"
    r"PAGE_UP|PAGE_DOWN|UP|DOWN|LEFT|RIGHT|PRINT|PAUSE|MENU|"
    r"XF86[A-Z0-9_]+|mouse:\d+|code:\d+|[A-Z][A-Z0-9_]{0,31})$",
    re.IGNORECASE,
)


def paths():
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
    state_home = Path(os.environ.get("XDG_STATE_HOME") or (Path.home() / ".local" / "state"))
    return (
        state_home / "veyra" / "keybinds_custom.json",
        config_home / "hypr" / "keybinds_custom.lua",
        state_home / "veyra" / "keybinds_overrides.json",
        config_home / "hypr" / "keybinds_overrides.lua",
    )


def read_entries(json_path):
    try:
        data = json.loads(json_path.read_text(encoding="utf-8"))
        if not isinstance(data, list):
            return []
        return [entry for entry in data if isinstance(entry, dict)]
    except FileNotFoundError:
        return []
    except (OSError, json.JSONDecodeError):
        return []


def read_overrides(json_path):
    empty = {"rebinds": {}, "disabled": {}, "commands": {}}
    try:
        data = json.loads(json_path.read_text(encoding="utf-8"))
    except (FileNotFoundError, OSError, json.JSONDecodeError):
        return empty
    if not isinstance(data, dict):
        return empty
    rebinds = data.get("rebinds")
    disabled = data.get("disabled")
    commands = data.get("commands")
    return {
        "rebinds": {str(k): str(v) for k, v in rebinds.items()} if isinstance(rebinds, dict) else {},
        "disabled": {str(k): bool(v) for k, v in disabled.items() if v} if isinstance(disabled, dict) else {},
        "commands": {str(k): str(v) for k, v in commands.items()} if isinstance(commands, dict) else {},
    }


def normalize_combo(value):
    if not isinstance(value, str) or not value.strip() or len(value) > 80:
        raise ValueError("Enter a shortcut such as SUPER + SHIFT + K.")
    if "\n" in value or "\r" in value:
        raise ValueError("Shortcut combinations must be a single line.")
    parts = [part.strip() for part in value.split("+")]
    if any(not part for part in parts):
        raise ValueError("The shortcut contains an empty key or modifier.")
    seen_mods = set()
    for part in parts[:-1]:
        mapped = MOD_ALIASES.get(part.upper())
        if not mapped:
            raise ValueError("Modifiers must be Super, Shift, Ctrl or Alt.")
        if mapped in seen_mods:
            raise ValueError("A modifier cannot be repeated.")
        seen_mods.add(mapped)
    ordered_mods = [m for m in MOD_ORDER if m in seen_mods]
    key = parts[-1].strip()
    if key.upper() in MOD_ALIASES or not KEY_RE.fullmatch(key):
        raise ValueError("The final part must be a valid key (for example K, F8, Return or Print).")
    if len(key) == 1 and key.isalpha():
        key = key.upper()
    elif key.lower() in CANONICAL_KEYS:
        key = CANONICAL_KEYS[key.lower()]
    elif re.fullmatch(r"f(?:[1-9]|1[0-2])", key, re.IGNORECASE):
        key = key.upper()
    return " + ".join(ordered_mods + [key])


def canonical_combo(value):
    norm = normalize_combo(value)
    parts = [part.strip() for part in norm.split("+")]
    mods = parts[:-1]
    key = parts[-1].lower()
    if key == "enter":
        key = "return"
    elif key == "esc":
        key = "escape"
    return "+".join(mods + [key])


def _validate_command(value):
    cmd = str(value).strip()
    if not cmd or len(cmd) > 1000 or "\x00" in cmd:
        raise ValueError("Enter a command (up to 1000 characters).")
    if "\n" in cmd or "\r" in cmd:
        raise ValueError("Commands must be a single line.")
    return cmd


def lua_quote(value):
    return '"' + (
        str(value)
        .replace("\\", "\\\\")
        .replace('"', '\\"')
        .replace("\n", "\\n")
        .replace("\r", "\\r")
        .replace("\t", "\\t")
    ) + '"'


def atomic_write(path, content, mode=0o600):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temp_name = tempfile.mkstemp(prefix=f".{path.name}.", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(content)
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(temp_name, mode)
        os.replace(temp_name, path)
    finally:
        try:
            os.unlink(temp_name)
        except FileNotFoundError:
            pass


def _safe_comment(value):
    """Strip control characters so generated Lua comments stay single-line."""
    text = "".join(ch for ch in str(value) if ord(ch) >= 32 and ord(ch) != 127)
    return text or "(unnamed)"


def write_generated_lua(lua_path, entries):
    lines = [
        "-- Generated by Veyra Keybinds Manager.",
        "-- Edit shortcuts in Veyra Keybinds Manager, not this file.",
        "",
    ]
    last_category = None
    for entry in entries:
        category = entry.get("category", "My Shortcuts")
        if category != last_category:
            lines.append(f"-- {_safe_comment(category)}")
            last_category = category
        lines.append(f"-- {_safe_comment(entry['name'])}")
        lines.append(
            f"hl.bind({lua_quote(entry['combo'])}, "
            f"hl.dsp.exec_cmd({lua_quote(entry['command'])}))"
        )
    lines.append("")
    atomic_write(lua_path, "\n".join(lines))


def write_generated_overrides_lua(lua_path, overrides):
    lines = [
        "-- Generated by Veyra Keybinds Manager.",
        "-- Edit shortcuts in Veyra Keybinds Manager, not this file.",
        "",
        "return {",
        "  rebinds = {",
    ]
    for k in sorted(overrides.get("rebinds", {})):
        lines.append(f"    [{lua_quote(k)}] = {lua_quote(overrides['rebinds'][k])},")
    lines.append("  },")
    lines.append("  disabled = {")
    for k in sorted(overrides.get("disabled", {})):
        if overrides["disabled"][k]:
            lines.append(f"    [{lua_quote(k)}] = true,")
    lines.append("  },")
    lines.append("  commands = {")
    for k in sorted(overrides.get("commands", {})):
        lines.append(f"    [{lua_quote(k)}] = {lua_quote(overrides['commands'][k])},")
    lines.append("  },")
    lines.append("}")
    lines.append("")
    atomic_write(lua_path, "\n".join(lines))


def persist(json_path, lua_path, entries):
    atomic_write(json_path, json.dumps(entries, ensure_ascii=False, indent=2) + "\n")
    write_generated_lua(lua_path, entries)


def persist_overrides(json_path, lua_path, overrides):
    normalized = {
        "rebinds": dict(sorted(overrides.get("rebinds", {}).items())),
        "disabled": {k: True for k in sorted(overrides.get("disabled", {})) if overrides["disabled"][k]},
        "commands": dict(sorted(overrides.get("commands", {}).items())),
    }
    atomic_write(json_path, json.dumps(normalized, ensure_ascii=False, indent=2) + "\n")
    write_generated_overrides_lua(lua_path, normalized)
    return normalized


def save(json_path, lua_path, payload):
    if not isinstance(payload, dict):
        raise ValueError("Invalid shortcut data.")
    name = str(payload.get("name", "")).strip()
    category = str(payload.get("category", "My Shortcuts")).strip()
    combo = normalize_combo(payload.get("combo", ""))
    canon = canonical_combo(combo)
    command = _validate_command(payload.get("command", ""))
    if not name or len(name) > 80:
        raise ValueError("Shortcut name must be between 1 and 80 characters.")
    if "\n" in name or "\r" in name:
        raise ValueError("Shortcut names must be a single line.")
    if category not in ALLOWED_CATEGORIES:
        raise ValueError("Choose one of the available categories.")

    entries = read_entries(json_path)
    entry_id = str(payload.get("id", "")).strip() or uuid.uuid4().hex[:12]
    for entry in entries:
        if entry.get("id") != entry_id and entry.get("combo"):
            try:
                existing_canon = canonical_combo(str(entry.get("combo", "")))
            except ValueError:
                existing_canon = str(entry.get("combo", "")).casefold()
            if existing_canon == canon:
                raise ValueError("That shortcut is already used by another custom shortcut.")

    updated = {
        "id": entry_id,
        "name": name,
        "category": category,
        "combo": combo,
        "command": command,
    }
    replaced = False
    for index, entry in enumerate(entries):
        if entry.get("id") == entry_id:
            entries[index] = updated
            replaced = True
            break
    if not replaced:
        entries.append(updated)
    persist(json_path, lua_path, entries)
    return updated


def delete(json_path, lua_path, entry_id):
    entries = read_entries(json_path)
    filtered = [entry for entry in entries if str(entry.get("id")) != entry_id]
    if len(filtered) == len(entries):
        raise ValueError("That custom shortcut no longer exists.")
    persist(json_path, lua_path, filtered)


def override_builtin(custom_json, overrides_json, overrides_lua, payload):
    if not isinstance(payload, dict):
        raise ValueError("Invalid shortcut override data.")
    canon = canonical_combo(payload.get("defaultCombo", ""))
    new_combo = normalize_combo(payload.get("combo", ""))
    new_canon = canonical_combo(new_combo)
    overrides = read_overrides(overrides_json)

    target_disabled = (
        bool(payload["disabled"])
        if "disabled" in payload
        else bool(overrides["disabled"].get(canon, False))
    )

    if not target_disabled:
        for other_canon, target_combo in overrides["rebinds"].items():
            if other_canon == canon or overrides["disabled"].get(other_canon, False):
                continue
            try:
                if canonical_combo(target_combo) == new_canon:
                    raise ValueError("That key combination is already used by another rebound shortcut.")
            except ValueError as err:
                if "already used" in str(err):
                    raise
        for entry in read_entries(custom_json):
            if not entry.get("combo"):
                continue
            try:
                if canonical_combo(str(entry.get("combo", ""))) == new_canon:
                    raise ValueError(
                        f"That key combination is already used by custom shortcut: {entry.get('name', 'custom')}."
                    )
            except ValueError as err:
                if "already used" in str(err):
                    raise

    if new_canon != canon:
        overrides["rebinds"][canon] = new_combo
    else:
        overrides["rebinds"].pop(canon, None)

    if payload.get("clearCommand"):
        overrides["commands"].pop(canon, None)
    elif "command" in payload and payload["command"] is not None and str(payload["command"]).strip() != "":
        overrides["commands"][canon] = _validate_command(payload["command"])

    if "disabled" in payload:
        if target_disabled:
            overrides["disabled"][canon] = True
        else:
            overrides["disabled"].pop(canon, None)

    return persist_overrides(overrides_json, overrides_lua, overrides)


def toggle_builtin(overrides_json, overrides_lua, payload):
    if not isinstance(payload, dict):
        raise ValueError("Invalid shortcut toggle data.")
    canon = canonical_combo(payload.get("defaultCombo", ""))
    overrides = read_overrides(overrides_json)
    if bool(payload.get("disabled", False)):
        overrides["disabled"][canon] = True
    else:
        overrides["disabled"].pop(canon, None)
    return persist_overrides(overrides_json, overrides_lua, overrides)


def reset_builtin(overrides_json, overrides_lua, default_combo):
    canon = canonical_combo(default_combo)
    overrides = read_overrides(overrides_json)
    overrides["rebinds"].pop(canon, None)
    overrides["disabled"].pop(canon, None)
    overrides["commands"].pop(canon, None)
    return persist_overrides(overrides_json, overrides_lua, overrides)


def reset_all(overrides_json, overrides_lua):
    return persist_overrides(overrides_json, overrides_lua, {"rebinds": {}, "disabled": {}, "commands": {}})


def reload_hyprland(no_reload=False):
    if (
        no_reload
        or os.environ.get("VEYRA_SAFE_TEST_MODE") == "1"
        or not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
        or not shutil.which("hyprctl")
    ):
        return {"reloaded": False, "configErrors": []}

    errors = []
    reloaded = False
    try:
        rel = subprocess.run(["hyprctl", "reload"], capture_output=True, text=True, timeout=5)
        reloaded = rel.returncode == 0
        if rel.returncode != 0:
            msg = (rel.stderr or rel.stdout or "").strip()
            if msg:
                errors.append(msg)
    except (OSError, subprocess.SubprocessError) as err:
        errors.append(str(err))

    try:
        cfg = subprocess.run(["hyprctl", "configerrors"], capture_output=True, text=True, timeout=3)
        for line in (cfg.stdout or "").splitlines():
            clean = line.strip()
            if clean:
                errors.append(clean)
    except (OSError, subprocess.SubprocessError) as err:
        errors.append(str(err))

    return {"reloaded": reloaded, "configErrors": errors}


def main():
    args = []
    no_reload = False
    for raw in sys.argv[1:]:
        if raw == "--no-reload":
            no_reload = True
        else:
            args.append(raw)

    custom_json, custom_lua, overrides_json, overrides_lua = paths()
    if not args:
        raise ValueError("Expected save, delete, override, toggle-builtin, reset-builtin, or reset-all action.")

    action = args[0]
    response = {"ok": True}

    if action == "save":
        if len(args) < 2:
            raise ValueError("Missing shortcut details.")
        payload = json.loads(args[1])
        response["entry"] = save(custom_json, custom_lua, payload)
    elif action == "delete":
        if len(args) < 2:
            raise ValueError("Missing shortcut ID.")
        delete(custom_json, custom_lua, args[1])
    elif action == "override":
        if len(args) < 2:
            raise ValueError("Missing override details.")
        payload = json.loads(args[1])
        response["overrides"] = override_builtin(custom_json, overrides_json, overrides_lua, payload)
    elif action == "toggle-builtin":
        if len(args) < 2:
            raise ValueError("Missing toggle details.")
        payload = json.loads(args[1])
        response["overrides"] = toggle_builtin(overrides_json, overrides_lua, payload)
    elif action == "reset-builtin":
        if len(args) < 2:
            raise ValueError("Missing default shortcut combo.")
        response["overrides"] = reset_builtin(overrides_json, overrides_lua, args[1])
    elif action == "reset-all":
        response["overrides"] = reset_all(overrides_json, overrides_lua)
    else:
        raise ValueError("Unknown action.")

    response.update(reload_hyprland(no_reload=no_reload))
    print(json.dumps(response))


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, json.JSONDecodeError) as error:
        print(str(error), file=sys.stderr)
        sys.exit(1)
