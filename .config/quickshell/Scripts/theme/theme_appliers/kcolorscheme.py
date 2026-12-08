import configparser
import hashlib
import os
from pathlib import Path
import re

from theme_appliers.file_utils import atomic_write_text
from xdg_paths import config_home, data_home


_HEADER_RE = re.compile(r"^\s*\[(.+)\]\s*$")


def _parse_ini_blocks(content: str) -> list[tuple[str | None, list[str]]]:
    """Parse INI content into ordered (group_name_or_none, list_of_lines) blocks."""
    blocks: list[tuple[str | None, list[str]]] = []
    current_group: str | None = None
    current_lines: list[str] = []
    for line in content.splitlines(keepends=True):
        match = _HEADER_RE.match(line)
        if match:
            blocks.append((current_group, current_lines))
            current_group = match.group(1)
            current_lines = [line]
        else:
            current_lines.append(line)
    blocks.append((current_group, current_lines))
    return blocks


def _strip_uisettings_colorscheme(
    blocks: list[tuple[str | None, list[str]]],
) -> list[tuple[str | None, list[str]]]:
    """Remove [UiSettings] ColorScheme so KF6 stays in System Default mode."""
    cleaned_blocks: list[tuple[str | None, list[str]]] = []
    for group, block_lines in blocks:
        if group == "UiSettings":
            kept = [block_lines[0]]
            for raw_line in block_lines[1:]:
                if "=" in raw_line and not raw_line.lstrip().startswith("#"):
                    if raw_line.split("=", 1)[0].strip() == "ColorScheme":
                        continue
                kept.append(raw_line)
            if any(line.strip() for line in kept[1:]):
                cleaned_blocks.append((group, kept))
        else:
            cleaned_blocks.append((group, block_lines))
    return cleaned_blocks


def _clear_per_app_colorscheme_overrides(cfg_dir: Path) -> None:
    """Clear per-app [UiSettings] ColorScheme pins from KDE *rc files."""
    if not cfg_dir.is_dir():
        return
    for rc_path in cfg_dir.glob("*rc"):
        if rc_path.is_symlink() or not rc_path.is_file():
            continue
        if rc_path.name in ("kdeglobals", "kded5rc", "kded6rc"):
            continue
        try:
            content = rc_path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError):
            continue
        if "[UiSettings]" not in content or "ColorScheme" not in content:
            continue
        cleaned_blocks = _strip_uisettings_colorscheme(_parse_ini_blocks(content))
        cleaned = "".join("".join(block_lines) for _, block_lines in cleaned_blocks)
        if cleaned != content:
            atomic_write_text(str(rc_path), cleaned)


def _merge_kdeglobals_sections(kdeglobals_path: str, sections: dict[str, dict[str, str]]) -> None:
    try:
        with open(kdeglobals_path, "r", encoding="utf-8") as handle:
            content = handle.read()
    except OSError:
        content = ""

    blocks = _parse_ini_blocks(content)
    existing_groups = {group: idx for idx, (group, _) in enumerate(blocks) if group is not None}

    for group, updates in sections.items():
        if group in existing_groups:
            block_idx = existing_groups[group]
            _, block_lines = blocks[block_idx]
            new_block = [block_lines[0]]
            seen_keys: set[str] = set()
            for raw_line in block_lines[1:]:
                if "=" in raw_line and not raw_line.lstrip().startswith("#"):
                    key_part = raw_line.split("=", 1)[0].strip()
                    if key_part in updates:
                        if key_part not in seen_keys:
                            new_block.append(f"{key_part}={updates[key_part]}\n")
                            seen_keys.add(key_part)
                        continue
                new_block.append(raw_line)
            # Ensure trailing newline before inserting missing keys.
            if new_block and not new_block[-1].endswith(("\n", "\r")):
                new_block[-1] += "\n"
            insert_at = len(new_block)
            while insert_at > 1 and new_block[insert_at - 1].strip() == "":
                insert_at -= 1
            missing = [f"{k}={v}\n" for k, v in updates.items() if k not in seen_keys]
            blocks[block_idx] = (group, new_block[:insert_at] + missing + new_block[insert_at:])
        else:
            if blocks and blocks[-1][1]:
                last_lines = blocks[-1][1]
                if not last_lines[-1].endswith(("\n", "\r")):
                    last_lines[-1] += "\n"
                if last_lines[-1].strip() != "":
                    last_lines.append("\n")
            new_lines = [f"[{group}]\n"] + [f"{k}={v}\n" for k, v in updates.items()] + ["\n"]
            blocks.append((group, new_lines))
            existing_groups[group] = len(blocks) - 1

    cleaned_blocks = _strip_uisettings_colorscheme(blocks)
    merged = "".join("".join(block_lines) for _, block_lines in cleaned_blocks)
    atomic_write_text(kdeglobals_path, merged)


def _preferred_kde_widget_style(cfg_dir: Path) -> str:
    """Resolve the user's KDE/Qt6 widget style without leaking qt6ct-style proxy."""
    qt6ct_conf = cfg_dir / "qt6ct" / "qt6ct.conf"
    if qt6ct_conf.is_file():
        parser = configparser.ConfigParser()
        parser.optionxform = str
        try:
            parser.read(qt6ct_conf, encoding="utf-8")
            configured = parser.get("Appearance", "style", fallback="").strip()
            if configured and configured != "qt6ct-style":
                return configured
        except (OSError, configparser.Error):
            pass
    if Path("/usr/lib/qt6/plugins/styles/darkly6.so").is_file():
        return "Darkly"
    return "Breeze"


def _disable_kded_gtkconfig(cfg_dir: Path) -> None:
    """Prevent kded's gtkconfig module from overwriting Veyra's GTK configs."""
    for rc_name in ("kded6rc", "kded5rc"):
        _merge_kdeglobals_sections(
            str(cfg_dir / rc_name),
            {"Module-gtkconfig": {"autoload": "false"}},
        )


def apply(home, colors):
    def rgb(value):
        value = str(value).lstrip("#")[:6]
        return ",".join(str(int(value[i:i + 2], 16)) for i in (0, 2, 4))

    bg = colors["bg"]
    fg = colors["fg"]
    primary = colors.get("m3_primary", colors["accent"])
    on_primary = colors.get("m3_on_primary", bg)
    surface = colors.get("m3_surface_container", colors["bgSecondary"])
    raised = colors.get("m3_surface_container_high", surface)
    tertiary = colors.get("m3_tertiary", colors["accentComplementary"])
    error = colors.get("m3_error", "#ffb4ab")
    muted = colors.get("m3_on_surface_variant", colors["muted"])

    sections = {
        "ColorEffects:Disabled": {
            "Color": rgb(bg),
            "ColorAmount": "0",
            "ColorEffect": "0",
            "ContrastAmount": "0.65",
            "ContrastEffect": "1",
            "IntensityAmount": "0.1",
            "IntensityEffect": "2",
        },
        "ColorEffects:Inactive": {
            "ChangeSelectionColor": "true",
            "Color": rgb(muted),
            "ColorAmount": "0.025",
            "ColorEffect": "2",
            "ContrastAmount": "0.1",
            "ContrastEffect": "2",
            "Enable": "false",
            "IntensityAmount": "0",
            "IntensityEffect": "0",
        },
    }
    roles = {
        "Button": (raised, surface, fg),
        "Complementary": (bg, surface, primary),
        "Header": (surface, bg, fg),
        "Header][Inactive": (surface, bg, fg),
        "Selection": (primary, surface, on_primary),
        "Tooltip": (surface, bg, fg),
        "View": (surface, bg, fg),
        "Window": (surface, bg, fg),
    }
    for section, (alternate, background, text) in roles.items():
        sections["Colors:" + section] = {
            "BackgroundAlternate": rgb(alternate),
            "BackgroundNormal": rgb(background),
            "DecorationFocus": rgb(primary),
            "DecorationHover": rgb(primary),
            "ForegroundActive": rgb(primary),
            "ForegroundInactive": rgb(muted),
            "ForegroundLink": rgb(primary),
            "ForegroundNegative": rgb(error),
            "ForegroundNeutral": rgb(tertiary),
            "ForegroundNormal": rgb(text),
            "ForegroundPositive": rgb(tertiary),
            "ForegroundVisited": rgb(muted),
        }
    sections["Colors:Selection"].update({
        "BackgroundNormal": rgb(primary),
        "ForegroundNormal": rgb(on_primary),
        "ForegroundActive": rgb(on_primary),
    })
    sections["General"] = {"ColorScheme": "Veyra", "Name": "Veyra"}
    sections["KDE"] = {"contrast": "4"}
    sections["WM"] = {
        "activeBackground": rgb(primary),
        "activeBlend": rgb(on_primary),
        "activeForeground": rgb(on_primary),
        "inactiveBackground": rgb(bg),
        "inactiveBlend": rgb(muted),
        "inactiveForeground": rgb(muted),
    }
    output = []
    for section, values in sections.items():
        output.append("[" + section + "]")
        output.extend(key + "=" + value for key, value in values.items())
        output.append("")
    scheme_text = "\n".join(output)

    directory = os.path.join(str(data_home(home)), "color-schemes")
    os.makedirs(directory, exist_ok=True)
    path = os.path.join(directory, "Veyra.colors")
    atomic_write_text(path, scheme_text)

    scheme_hash = hashlib.sha1(scheme_text.encode("utf-8")).hexdigest()

    # Synchronize live palette sections directly into ~/.config/kdeglobals while
    # preserving unrelated user keys (Icons, TerminalApplication, etc.).
    cfg_dir = config_home(home)
    kdeglobals_updates: dict[str, dict[str, str]] = {}
    for section_name, section_vals in sections.items():
        if section_name in ("General", "KDE"):
            continue
        kdeglobals_updates[section_name] = dict(section_vals)
    kdeglobals_updates["General"] = {
        "AccentColor": rgb(primary),
        "ColorScheme": "Veyra",
        "ColorSchemeHash": scheme_hash,
    }
    kdeglobals_updates["KDE"] = {
        "contrast": "4",
        "widgetStyle": _preferred_kde_widget_style(cfg_dir),
    }
    kdeglobals_updates["Icons"] = {
        "Theme": "Papirus-Dark" if colors.get("is_dark", True) else "Papirus-Light",
    }

    kdeglobals = os.path.join(str(cfg_dir), "kdeglobals")
    _merge_kdeglobals_sections(kdeglobals, kdeglobals_updates)
    _clear_per_app_colorscheme_overrides(cfg_dir)
    _disable_kded_gtkconfig(cfg_dir)
    print("Generated KDE color scheme:", path)
