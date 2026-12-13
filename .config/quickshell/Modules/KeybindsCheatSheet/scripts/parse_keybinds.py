#!/usr/bin/env python3
"""Parse Veyra Hyprland keybindings + user overrides + custom shortcuts."""

import json
import os
import re
import sys
from pathlib import Path

sys.dont_write_bytecode = True
SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from keybind_manager import canonical_combo, normalize_combo, paths, read_overrides  # noqa: E402

KEY_MAP = {
    "Return": "Enter",
    "SPACE": "Space",
    "Tab": "Tab",
    "Left": "←",
    "Right": "→",
    "Up": "↑",
    "Down": "↓",
    "left": "←",
    "right": "→",
    "up": "↑",
    "down": "↓",
    "BackSpace": "Backspace",
    "Escape": "Esc",
    "Delete": "Del",
    "Minus": "-",
    "Equal": "=",
    "comma": ",",
    "period": ".",
    "code:82": "Num -",
    "code:86": "Num +",
    "mouse_down": "Scroll ↓",
    "mouse_up": "Scroll ↑",
    "mouse:272": "LClick",
    "mouse:273": "RClick",
    "XF86Calculator": "Calc",
    "XF86AudioRaiseVolume": "Vol ↑",
    "XF86AudioLowerVolume": "Vol ↓",
    "XF86AudioMute": "Mute",
    "XF86AudioMicMute": "Mic Mute",
    "XF86MonBrightnessUp": "Bri ↑",
    "XF86MonBrightnessDown": "Bri ↓",
    "XF86AudioPlay": "Play/Pause",
    "XF86AudioPause": "Pause",
    "XF86AudioNext": "Next",
    "XF86AudioPrev": "Prev",
    "XF86AudioStop": "Stop",
    "Print": "Print",
}

KEY_MAP_LOWER = {k.lower(): v for k, v in KEY_MAP.items()}

MOD_MAP = {
    "$mainMod": "Super",
    "SUPER": "Super",
    "META": "Super",
    "WIN": "Super",
    "MOD": "Super",
    "SHIFT": "Shift",
    "CTRL": "Ctrl",
    "CONTROL": "Ctrl",
    "ALT": "Alt",
}

SECTION_MERGE_HYPR = {
    "Applications": "Applications",
    "Screenshots": "System",
    "Tools": "System",
    "Quickshell Widgets": "Quickshell",
    "Quickshell Apps": "Quickshell",
    "Quickshell Extras (Ctrl+Alt)": "Quickshell",
    "Volume": "System",
    "Brightness": "System",
    "Media Player": "System",
    "Window Management": "Windows",
    "Window Groups": "Windows",
    "Navigation": "Windows",
    "Mouse Binds": "Windows",
    "Zoom": "Windows",
    "Workspaces": "Workspaces",
}

EXEC_CMD_RE = re.compile(r'hl\.dsp\.exec_cmd\(\s*"((?:[^"\\]|\\.)*)"\s*\)')


def parse_mods(mod_str):
    mod_str = (
        mod_str.replace("mainMod", "SUPER")
        .replace("..", "")
        .replace('"', "")
        .replace("'", "")
    )
    parts = re.split(r"\s+", mod_str.strip())
    return [MOD_MAP.get(p.upper(), MOD_MAP.get(p, p)) for p in parts if p]


def parse_key(key_str):
    k = key_str.strip()
    if k in KEY_MAP:
        return KEY_MAP[k]
    lowered = k.lower()
    if lowered in KEY_MAP_LOWER:
        return KEY_MAP_LOWER[lowered]
    return k.upper() if len(k) == 1 else k


def combo_to_display_keys(combo_str):
    parts = [p.strip() for p in str(combo_str or "").split("+") if p.strip()]
    if not parts:
        return []
    mods = [MOD_MAP.get(p.upper(), p) for p in parts[:-1]]
    return mods + [parse_key(parts[-1])]


def _extract_exec_cmd(line):
    match = EXEC_CMD_RE.search(line)
    if not match:
        return ""
    raw = match.group(1)
    return raw.replace('\\"', '"').replace("\\\\", "\\")


def _disambiguate_desc(base_desc, mods, raw_key, line):
    low_key = raw_key.lower()

    if base_desc == "Open Calculator" and low_key == "xf86calculator":
        return "Open Calculator (Media Key)"
    if base_desc == "Play / Pause" and low_key == "xf86audiopause":
        return "Pause Media"
    if base_desc == "Cycle Windows & Island Overview":
        if "islandOverview" in line:
            return "Island Overview"
        if "cycleWindows" in line:
            return "Cycle Windows"
    if base_desc == "Zoom Out / In":
        numpad = " (Numpad)" if low_key.startswith("code:") else ""
        if "-0.3" in line:
            return f"Zoom Out{numpad}"
        if "0.3" in line:
            return f"Zoom In{numpad}"

    if base_desc == "Previous / Next Workspace, Next Empty":
        if "emptym" in line:
            return "Next Empty Workspace"
        if "window.move" in line:
            return "Move Window to Next Workspace" if "m+1" in line else "Move Window to Previous Workspace"
        if "focus" in line:
            return "Next Workspace" if "m+1" in line else "Previous Workspace"

    if base_desc == "Scroll Through Workspaces and Monitors":
        if "window.move" in line and "monitor" in line:
            return "Move Window to Prev Monitor (Scroll ↑)" if '"-1"' in line else "Move Window to Next Monitor (Scroll ↓)"
        if "window.move" in line and "workspace" in line:
            return "Move Window to Prev Workspace (Ctrl + Shift)" if "m-1" in line else "Move Window to Next Workspace (Ctrl + Shift)"
        if "Ctrl" in mods:
            return "Previous Workspace (Ctrl + Scroll ↑)" if "m-1" in line else "Next Workspace (Ctrl + Scroll ↓)"
        return "Previous Workspace (Scroll ↓)" if "m-1" in line else "Next Workspace (Scroll ↑)"

    dir_labels = {"left": "Left", "right": "Right", "up": "Up", "down": "Down"}
    dir_groups = {"Move Focus", "Move Window Position", "Resize Active Window", "Swap Window Position"}
    if low_key in dir_labels and base_desc in dir_groups:
        return f"{base_desc} — {dir_labels[low_key]}"

    if low_key in {"mouse_up", "mouse_down"}:
        arrow = "Scroll ↑" if low_key == "mouse_up" else "Scroll ↓"
        mod_hint = " + ".join(m for m in mods if m != "Super")
        suffix = f"{mod_hint} + {arrow}" if mod_hint else arrow
        return f"{base_desc} — {suffix}"

    return base_desc


def _disambiguate_with_counter(label, seen_labels):
    count = seen_labels.get(label, 0) + 1
    seen_labels[label] = count
    if count == 1:
        return label
    return f"{label} ({count})"


def parse_keybinds(filepath):
    path = Path(filepath)
    if not path.is_file():
        print("[]")
        return

    merged = {}
    section_order = []
    current_target = None
    current_desc = None
    seen_labels = {}

    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except Exception:
        print("[]")
        return

    custom_json, _, overrides_json, _ = paths()
    overrides = read_overrides(overrides_json)

    i = 0
    while i < len(lines):
        line = lines[i].rstrip()
        i += 1
        stripped = line.strip()

        if not stripped:
            current_desc = None
            continue

        if stripped.startswith("local ") or stripped.startswith("$"):
            continue

        if stripped.startswith("-- ## "):
            name = stripped[6:].strip()
            target = SECTION_MERGE_HYPR.get(name, name)
            if target not in merged:
                merged[target] = []
                section_order.append(target)
                seen_labels[target] = {}

            merged[target].append({"is_subheader": True, "name": name})
            current_target = target
            current_desc = None
            continue

        if stripped.startswith("-- # "):
            current_desc = stripped[5:].strip()
            continue

        # Collapse-safe handling for workspace 1..0 loop block
        if stripped.startswith("for ") and stripped.endswith(" do"):
            if current_desc and current_target:
                clean_desc = re.sub(r"\s*\(1\.\.0\)\s*$", "", current_desc).strip()
                label = "Switch / Move Workspace (1..0)" if "Workspace" in clean_desc else current_desc
                merged[current_target].append({
                    "keys": ["Super", "1", "0"],
                    "defaultKeys": ["Super", "1", "0"],
                    "desc": label,
                    "custom": False,
                    "editable": False,
                    "defaultCombo": "",
                    "canonicalDefault": "",
                    "combo": "",
                    "defaultCommand": "",
                    "customCommand": "",
                    "command": "",
                    "disabled": False,
                    "modified": False,
                    "category": current_target,
                })
            current_desc = None
            depth = 1
            while i < len(lines) and depth > 0:
                inner = lines[i].strip()
                i += 1
                if inner.startswith("for ") and inner.endswith(" do"):
                    depth += 1
                elif inner == "end":
                    depth -= 1
            continue

        # Skip shim assignment (`hl.bind = ...`)
        if re.match(r"^hl\.bind\s*=", stripped):
            continue

        if re.match(r"^hl\.(?:bind[a-z]*|keyword)\s*\(", stripped) and "," not in stripped:
            while "," not in line and i < len(lines):
                line += " " + lines[i].strip()
                i += 1
            stripped = line.strip()

        raw_mods = ""
        raw_key = ""
        bind_m = re.match(r"^hl\.bind[a-z]*\s*\(\s*(.*?)\s*,", stripped)
        if bind_m:
            arg = bind_m.group(1)
            clean = (
                arg.replace("mainMod", "SUPER")
                .replace("..", "")
                .replace('"', "")
                .replace("'", "")
                .strip()
            )
            parts = [p.strip() for p in clean.split("+") if p.strip()]
            if len(parts) >= 2:
                raw_mods = " ".join(parts[:-1])
                raw_key = parts[-1]
            elif len(parts) == 1:
                raw_mods = ""
                raw_key = parts[0]
        else:
            kw_m = re.match(
                r'^hl\.keyword\(\s*"bind[a-z]*"\s*,\s*"(.*?),\s*(.+?),', stripped
            )
            if kw_m:
                raw_mods = kw_m.group(1)
                raw_key = kw_m.group(2)

        if not raw_key or not current_target or not current_desc:
            continue

        mods = parse_mods(raw_mods)
        raw_combo_input = " + ".join(raw_mods.split() + [raw_key]) if raw_mods else raw_key
        try:
            default_combo = normalize_combo(raw_combo_input)
            canon = canonical_combo(default_combo)
        except ValueError:
            default_combo = raw_combo_input
            canon = raw_combo_input.lower()

        default_keys = combo_to_display_keys(default_combo)
        default_cmd = _extract_exec_cmd(stripped)

        candidate_label = _disambiguate_desc(current_desc, mods, raw_key, stripped)
        label = _disambiguate_with_counter(candidate_label, seen_labels[current_target])

        rebound = overrides["rebinds"].get(canon, "")
        effective_combo = rebound if rebound else default_combo
        effective_keys = combo_to_display_keys(effective_combo)
        is_disabled = bool(overrides["disabled"].get(canon, False))
        custom_cmd = overrides["commands"].get(canon, "")
        is_modified = bool(rebound) or bool(custom_cmd) or is_disabled

        merged[current_target].append({
            "keys": effective_keys,
            "defaultKeys": default_keys,
            "desc": label,
            "custom": False,
            "editable": True,
            "defaultCombo": default_combo,
            "canonicalDefault": canon,
            "combo": effective_combo,
            "defaultCommand": default_cmd,
            "customCommand": custom_cmd,
            "command": custom_cmd or default_cmd,
            "disabled": is_disabled,
            "modified": is_modified,
            "category": current_target,
        })

    sections = [{"section": name, "binds": merged[name]} for name in section_order]

    # Append user-defined shortcuts saved by the Veyra Keybinds Manager.
    custom_entries = []
    try:
        loaded_custom = json.loads(custom_json.read_text(encoding="utf-8"))
        if isinstance(loaded_custom, list):
            custom_entries = [entry for entry in loaded_custom if isinstance(entry, dict)]
    except (FileNotFoundError, OSError, json.JSONDecodeError):
        custom_entries = []

    section_lookup = {section["section"]: section for section in sections}
    for entry in custom_entries:
        combo = str(entry.get("combo", "")).strip()
        name = str(entry.get("name", "")).strip()
        entry_id = str(entry.get("id", "")).strip()
        category = str(entry.get("category", "My Shortcuts")).strip()
        command = str(entry.get("command", "")).strip()
        if not combo or not name or not entry_id or not command:
            continue
        target = (
            category
            if category in {"Applications", "Windows", "Workspaces", "System", "Quickshell"}
            else "My Shortcuts"
        )
        if target not in section_lookup:
            section_lookup[target] = {"section": target, "binds": []}
            sections.append(section_lookup[target])
        custom_keys = combo_to_display_keys(combo)
        if not custom_keys:
            continue
        section_lookup[target]["binds"].append({
            "keys": custom_keys,
            "defaultKeys": [],
            "desc": name,
            "custom": True,
            "editable": True,
            "defaultCombo": "",
            "canonicalDefault": "",
            "combo": combo,
            "defaultCommand": "",
            "customCommand": command,
            "command": command,
            "disabled": False,
            "modified": False,
            "id": entry_id,
            "category": category,
        })

    print(json.dumps(sections))


if __name__ == "__main__":
    config_home = Path(os.environ.get("XDG_CONFIG_HOME") or (Path.home() / ".config"))
    conf = str(config_home / "hypr" / "modules" / "keybinds.lua")
    if len(sys.argv) > 1 and not sys.argv[1].startswith("--"):
        conf = sys.argv[1]
    parse_keybinds(conf)
