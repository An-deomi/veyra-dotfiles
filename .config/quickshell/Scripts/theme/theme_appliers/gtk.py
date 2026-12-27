import os
import re
import shutil
import subprocess

from color_utils import sanitize_color
from theme_appliers.file_utils import atomic_write_text
from xdg_paths import config_home, data_home, is_live_session

LIBADWAITA_ACCENTS = {
    "blue": (0x35, 0x84, 0xE4),
    "teal": (0x21, 0x90, 0xA4),
    "green": (0x3A, 0x94, 0x4A),
    "yellow": (0xC8, 0x88, 0x00),
    "orange": (0xED, 0x5B, 0x00),
    "red": (0xE6, 0x2D, 0x42),
    "pink": (0xD5, 0x61, 0x99),
    "purple": (0x91, 0x41, 0xAC),
    "slate": (0x6F, 0x83, 0x96),
}


def _nearest_libadwaita_accent(hex_color: str) -> str:
    clean = sanitize_color(hex_color).lstrip("#")
    if len(clean) < 6:
        return "blue"
    try:
        r = int(clean[0:2], 16)
        g = int(clean[2:4], 16)
        b = int(clean[4:6], 16)
    except ValueError:
        return "blue"

    mx = max(r, g, b)
    mn = min(r, g, b)
    if mx - mn < 22:
        return "slate"

    best_name = "blue"
    best_dist = float("inf")
    for name, (ar, ag, ab) in LIBADWAITA_ACCENTS.items():
        if name == "slate":
            continue
        dist = (r - ar) ** 2 + (g - ag) ** 2 + (b - ab) ** 2
        if dist < best_dist:
            best_dist = dist
            best_name = name
    return best_name


def _set_ini_key(content: str, section: str, key: str, value: str) -> str:
    section_re = re.compile(rf"(?m)^\[{re.escape(section)}\]\s*$")
    key_re = re.compile(rf"(?m)^{re.escape(key)}=.*$")
    if key_re.search(content):
        return key_re.sub(f"{key}={value}", content)
    if section_re.search(content):
        return section_re.sub(f"[{section}]\n{key}={value}", content, count=1)
    prefix = content.rstrip()
    return (prefix + f"\n\n[{section}]\n{key}={value}\n") if prefix else f"[{section}]\n{key}={value}\n"


def _remove_gtk_module(content: str, module_name: str) -> str:
    match = re.search(r"(?m)^gtk-modules=(.*)$", content)
    if not match:
        return content
    remaining = [
        m.strip()
        for m in match.group(1).split(":")
        if m.strip() and m.strip() != module_name
    ]
    if remaining:
        return _set_ini_key(content, "Settings", "gtk-modules", ":".join(remaining))
    return re.sub(r"(?m)^gtk-modules=.*\r?\n?", "", content, count=1)


def _find_theme_css(home: str, theme_name: str, gtk_version: str) -> str | None:
    roots = (
        "/usr/share/themes",
        os.path.join(str(data_home(home)), "themes"),
        os.path.join(home, ".themes"),
    )
    for root in roots:
        candidate = os.path.join(root, theme_name, gtk_version, "gtk.css")
        if os.path.isfile(candidate):
            return candidate
    return None


def _gsettings_get(key: str) -> str | None:
    if not shutil.which("gsettings"):
        return None
    try:
        res = subprocess.run(
            ["gsettings", "get", "org.gnome.desktop.interface", key],
            capture_output=True,
            text=True,
            timeout=3,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if res.returncode != 0:
        return None
    val = res.stdout.strip()
    if len(val) >= 2 and val[0] == "'" and val[-1] == "'":
        return val[1:-1]
    return val or None


def _gsettings_set(key: str, value: str) -> bool:
    if not shutil.which("gsettings"):
        return False
    try:
        res = subprocess.run(
            ["gsettings", "set", "org.gnome.desktop.interface", key, value],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=4,
            check=False,
        )
        return res.returncode == 0
    except (OSError, subprocess.SubprocessError):
        return False


def _strip_xsettings_gtk_module(content: str, module_name: str) -> str:
    match = re.search(r'(?m)^Gtk/Modules\s+"([^"]*)"\s*$', content)
    if not match:
        return content
    remaining = [
        m.strip()
        for m in match.group(1).split(":")
        if m.strip() and m.strip() != module_name
    ]
    if remaining:
        return re.sub(
            r'(?m)^Gtk/Modules\s+"[^"]*"\s*$',
            'Gtk/Modules "' + ":".join(remaining) + '"',
            content,
            count=1,
        )
    return re.sub(r'(?m)^Gtk/Modules\s+"[^"]*"\s*\r?\n?', "", content, count=1)


def _sync_xsettings_theme(xsettings_path: str, gtk_theme: str) -> None:
    if os.path.isfile(xsettings_path):
        with open(xsettings_path, "r", encoding="utf-8") as f:
            content = f.read()
        updated, count = re.subn(
            r'(?m)^Net/ThemeName\s+.*$',
            'Net/ThemeName "' + gtk_theme + '"',
            content,
            count=1,
        )
        if count == 0:
            prefix = content.rstrip()
            updated = (prefix + f'\nNet/ThemeName "{gtk_theme}"\n') if prefix else f'Net/ThemeName "{gtk_theme}"\n'
        updated = _strip_xsettings_gtk_module(updated, "colorreload-gtk-module")
    else:
        updated = f'Net/ThemeName "{gtk_theme}"\n'
    atomic_write_text(xsettings_path, updated)


def apply(home, colors):
    bg = colors["bg"]
    fg = colors["fg"]
    bgSecondary = colors["bgSecondary"]
    bgTertiary = colors.get("bgTertiary", bgSecondary)
    bgAccent = colors.get("bgAccent", colors["accent"])
    bgAccentComplementary = colors.get(
        "bgAccentComplementary", colors["accentComplementary"]
    )
    overlayBase = colors.get("overlayBase", colors["accent"])
    accent = colors["accent"]
    accentComplementary = colors["accentComplementary"]
    muted = colors["muted"]
    border = colors["border"]
    shadow = colors["shadow"]
    is_dark = colors["is_dark"]

    mapping = {
        "primary": accent,
        "on_primary": bg,
        "primary_container": bgAccent,
        "on_primary_container": accent,
        "inverse_primary": bg,
        "primary_fixed": accent,
        "primary_fixed_dim": accent,
        "on_primary_fixed": bg,
        "on_primary_fixed_variant": accent,
        "secondary": fg,
        "on_secondary": bg,
        "secondary_container": bgSecondary,
        "on_secondary_container": fg,
        "secondary_fixed": fg,
        "secondary_fixed_dim": fg,
        "on_secondary_fixed": bg,
        "on_secondary_fixed_variant": fg,
        "tertiary": accentComplementary,
        "on_tertiary": bg,
        "tertiary_container": bgAccentComplementary,
        "on_tertiary_container": accentComplementary,
        "tertiary_fixed": accentComplementary,
        "tertiary_fixed_dim": accentComplementary,
        "on_tertiary_fixed": bg,
        "on_tertiary_fixed_variant": accentComplementary,
        "error": fg,
        "on_error": "#ffffff",
        "error_container": bgSecondary,
        "on_error_container": fg,
        "background": bg,
        "on_background": fg,
        "surface": bg,
        "on_surface": fg,
        "surface_dim": bg,
        "surface_bright": bgSecondary,
        "surface_container_lowest": bg,
        "surface_container_low": bgTertiary,
        "surface_container": bgSecondary,
        "surface_container_high": bgSecondary,
        "surface_container_highest": bgAccent,
        "surface_variant": bgSecondary,
        "on_surface_variant": muted,
        "surface_tint": bg,
        "outline": border,
        "outline_variant": border,
        "inverse_surface": fg,
        "inverse_on_surface": bg,
        "shadow": shadow,
        "scrim": shadow,
        "source_color": accent,
        "accent": accent,
        "accent_complementary": accentComplementary,
        "bg_secondary": bgSecondary,
        "bg_tertiary": bgTertiary,
        "bg_accent": bgAccent,
        "bg_accent_complementary": bgAccentComplementary,
        "overlay_base": overlayBase,
        "muted": muted,
    }

    mapping.update({
        "primary": colors.get("m3_primary", accent),
        "on_primary": colors.get("m3_on_primary", bg),
        "primary_container": colors.get("m3_primary_container", bgAccent),
        "on_primary_container": colors.get("m3_on_primary_container", fg),
        "secondary": colors.get("m3_secondary", fg),
        "on_secondary": colors.get("m3_on_secondary", bg),
        "secondary_container": colors.get("m3_secondary_container", bgSecondary),
        "on_secondary_container": colors.get("m3_on_secondary_container", fg),
        "tertiary": colors.get("m3_tertiary", accentComplementary),
        "on_tertiary": colors.get("m3_on_tertiary", bg),
        "tertiary_container": colors.get("m3_tertiary_container", bgAccentComplementary),
        "on_tertiary_container": colors.get("m3_on_tertiary_container", fg),
        "error": colors.get("m3_error", fg),
        "on_error": colors.get("m3_on_error", "#ffffff"),
        "error_container": colors.get("m3_error_container", bgSecondary),
        "on_error_container": colors.get("m3_on_error_container", fg),
        "background": colors.get("m3_background", bg),
        "on_background": colors.get("m3_on_background", fg),
        "surface": colors.get("m3_surface", bg),
        "on_surface": colors.get("m3_on_surface", fg),
        "surface_dim": colors.get("m3_surface_dim", bg),
        "surface_bright": colors.get("m3_surface_bright", bgSecondary),
        "surface_container_lowest": colors.get("m3_surface_container_lowest", bg),
        "surface_container_low": colors.get("m3_surface_container_low", bgTertiary),
        "surface_container": colors.get("m3_surface_container", bgSecondary),
        "surface_container_high": colors.get("m3_surface_container_high", bgSecondary),
        "surface_container_highest": colors.get("m3_surface_container_highest", bgAccent),
        "surface_variant": colors.get("m3_surface_variant", bgSecondary),
        "on_surface_variant": colors.get("m3_on_surface_variant", muted),
        "outline": colors.get("m3_outline", border),
        "outline_variant": colors.get("m3_outline_variant", border),
        "inverse_surface": colors.get("m3_inverse_surface", fg),
        "inverse_on_surface": colors.get("m3_inverse_on_surface", bg),
        "surface_tint": colors.get("m3_primary", accent),
        "source_color": colors.get("m3_primary", accent),
        "accent": colors.get("m3_primary", accent),
    })

    gtk_roles = {
        "accent_color": mapping["primary"],
        "accent_bg_color": mapping["primary"],
        "accent_fg_color": mapping["on_primary"],
        "destructive_bg_color": mapping["error"],
        "destructive_fg_color": mapping["on_error"],
        "error_bg_color": mapping["error"],
        "error_fg_color": mapping["on_error"],
        "window_bg_color": mapping["surface"],
        "window_fg_color": mapping["on_surface"],
        "view_bg_color": mapping["surface"],
        "view_fg_color": mapping["on_surface"],
        "headerbar_bg_color": mapping["surface_container"],
        "headerbar_fg_color": mapping["on_surface"],
        "headerbar_backdrop_color": mapping["surface"],
        "popover_bg_color": mapping["surface_container"],
        "popover_fg_color": mapping["on_surface"],
        "card_bg_color": mapping["surface_container"],
        "card_fg_color": mapping["on_surface"],
        "dialog_bg_color": mapping["surface"],
        "dialog_fg_color": mapping["on_surface"],
        "overview_bg_color": mapping["surface_container"],
        "overview_fg_color": mapping["on_surface"],
        "sidebar_bg_color": mapping["surface_container"],
        "sidebar_fg_color": mapping["on_surface"],
        "sidebar_backdrop_color": mapping["surface"],
        "sidebar_border_color": mapping["surface"],
        "secondary_sidebar_bg_color": mapping["surface"],
        "secondary_sidebar_fg_color": mapping["on_surface"],
    }

    legacy_roles = {
        "theme_selected_bg_color": gtk_roles["accent_bg_color"],
        "theme_selected_fg_color": gtk_roles["accent_fg_color"],
        "theme_unfocused_fg_color": mapping["on_surface"],
        "theme_unfocused_text_color": mapping["on_surface"],
        "theme_unfocused_bg_color": mapping["surface"],
        "theme_unfocused_base_color": mapping["surface"],
        "theme_unfocused_selected_bg_color": gtk_roles["accent_bg_color"],
        "theme_unfocused_selected_fg_color": gtk_roles["accent_fg_color"],
    }

    palette = {**gtk_roles, **legacy_roles}
    gtk3_lines = [
        "/* Veyra palette - GTK3; generated by Veyra */",
        "/* Base theme: adw-gtk3 */",
        "",
    ]
    for key, value in palette.items():
        gtk3_lines.append(f"@define-color {key} {sanitize_color(value)};")
    gtk3_surface = sanitize_color(mapping["surface"])
    gtk3_surface_container = sanitize_color(mapping["surface_container"])
    gtk3_surface_raised = sanitize_color(mapping["surface_container_high"])
    gtk3_fg = sanitize_color(mapping["on_surface"])
    gtk3_accent = sanitize_color(gtk_roles["accent_bg_color"])
    gtk3_on_accent = sanitize_color(gtk_roles["accent_fg_color"])
    gtk3_outline = sanitize_color(mapping["outline"])
    gtk3_popover = sanitize_color(mapping["surface_container"])
    gtk3_sidebar = sanitize_color(mapping["surface_container"])
    gtk3_lines.extend([
        "",
        "/* Veyra GTK3 widget palette overrides (colors only). */",
        f"window:not(.popup), .background:not(.popup):not(tooltip) {{ color: {gtk3_fg}; background-color: {gtk3_surface}; }}",
        f"headerbar, .titlebar {{ color: {gtk3_fg}; background-color: {gtk3_surface_container}; }}",
        f"headerbar title, headerbar .title, .titlebar title {{ color: {gtk3_fg}; }}",
        f"button {{ color: {gtk3_fg}; border-color: {gtk3_outline}; }}",
        f"button:not(.flat):not(.suggested-action):not(.destructive-action) {{ background-color: {gtk3_surface_container}; }}",
        f"button:hover:not(.suggested-action):not(.destructive-action) {{ background-color: {gtk3_surface_raised}; }}",
        f"button:checked, button:active, button.suggested-action, .suggested-action {{ color: {gtk3_on_accent}; background-color: {gtk3_accent}; }}",
        f"entry, spinbutton, combobox, textview, treeview.view, .view {{ color: {gtk3_fg}; background-color: {gtk3_surface}; }}",
        f"*:selected, selection {{ color: {gtk3_on_accent}; background-color: {gtk3_accent}; }}",
        "window.popup, .background.popup { background-color: transparent; }",
        f"popover, popover.background, menu, .menu, .context-menu {{ color: {gtk3_fg}; background-color: {gtk3_popover}; }}",
        f".sidebar, .navigation-sidebar {{ color: {gtk3_fg}; background-color: {gtk3_sidebar}; }}",
        f"tooltip, tooltip.background {{ color: {gtk3_fg}; background-color: {gtk3_popover}; }}",
    ])
    gtk3_css = "\n".join(gtk3_lines) + "\n"

    gtk4_lines = [
        "/* Veyra palette - GTK4; generated by Veyra */",
        "/* Base theme: adw-gtk3 / libadwaita */",
        "",
    ]
    for key, value in palette.items():
        gtk4_lines.append(f"@define-color {key} {sanitize_color(value)};")

    gtk4_vars = {
        key.replace("_", "-"): value for key, value in gtk_roles.items()
    }
    gtk4_vars.update({
        "error-color": mapping["error"],
        "warning-bg-color": mapping["tertiary_container"],
        "warning-fg-color": mapping["on_tertiary_container"],
        "warning-color": mapping["tertiary"],
        "success-color": mapping["secondary"],
        "success-bg-color": mapping["secondary_container"],
        "success-fg-color": mapping["on_secondary_container"],
        "shade-color": "rgba(0, 0, 0, 0.36)",
    })

    gtk4_lines.extend(["", ":root, window {"])
    for key, value in gtk4_vars.items():
        css_value = value if key == "shade-color" else sanitize_color(value)
        gtk4_lines.append(f"    --{key}: {css_value};")
    gtk4_lines.append("}")

    gtk4_surface = sanitize_color(mapping["surface"])
    gtk4_surface_container = sanitize_color(mapping["surface_container"])
    gtk4_surface_raised = sanitize_color(mapping["surface_container_high"])
    gtk4_fg = sanitize_color(mapping["on_surface"])
    gtk4_accent = sanitize_color(gtk_roles["accent_bg_color"])
    gtk4_on_accent = sanitize_color(gtk_roles["accent_fg_color"])
    gtk4_outline = sanitize_color(mapping["outline"])
    gtk4_lines.extend([
        "",
        "/* Veyra GTK4/libadwaita widget palette overrides (colors only). */",
        f"window:not(.popup), .background:not(popover):not(tooltip):not(.popup):not(dialog) {{ color: {gtk4_fg}; background-color: {gtk4_surface}; }}",
        f"headerbar, .titlebar {{ color: {gtk4_fg}; background-color: {gtk4_surface_container}; }}",
        f"headerbar title, headerbar .title, .titlebar title {{ color: {gtk4_fg}; }}",
        f"button {{ color: {gtk4_fg}; border-color: {gtk4_outline}; }}",
        f"button:not(.flat):not(.suggested-action):not(.destructive-action) {{ background-color: {gtk4_surface_container}; }}",
        f"button:hover:not(.suggested-action):not(.destructive-action) {{ background-color: {gtk4_surface_raised}; }}",
        f"button:checked, button.suggested-action, .suggested-action {{ color: {gtk4_on_accent}; background-color: {gtk4_accent}; }}",
        f"entry, spinbutton, combobox, textview, .view, listview row, list row {{ color: {gtk4_fg}; background-color: {gtk4_surface}; }}",
        f".card, preferencesgroup list {{ color: {gtk4_fg}; background-color: {gtk4_surface_container}; }}",
        f"switch:checked {{ color: {gtk4_on_accent}; background-color: {gtk4_accent}; }}",
        f"progressbar > trough > progress, scale > trough > highlight {{ background-color: {gtk4_accent}; }}",
        f"*:selected, selection {{ color: {gtk4_on_accent}; background-color: {gtk4_accent}; }}",
        "popover, popover.background, popover.menu, dialog-host > dialog.background { background-color: transparent; }",
        f"popover:not(.osd) > contents, popover:not(.osd) > arrow, menu, .menu:not(popover) {{ color: {gtk4_fg}; background-color: {gtk4_surface_container}; }}",
        f".sidebar, .navigation-sidebar {{ color: {gtk4_fg}; background-color: {gtk4_surface_container}; }}",
    ])
    gtk4_css = "\n".join(gtk4_lines) + "\n"

    gtk3_dir = os.path.join(str(config_home(home)), "gtk-3.0")
    gtk4_dir = os.path.join(str(config_home(home)), "gtk-4.0")
    os.makedirs(gtk3_dir, exist_ok=True)
    os.makedirs(gtk4_dir, exist_ok=True)

    atomic_write_text(os.path.join(gtk3_dir, "veyra.css"), gtk3_css)
    # libcolorreload-gtk-module watches ~/.config/gtk-3.0/colors.css for instant live reload.
    colors_css_path = os.path.join(gtk3_dir, "colors.css")
    atomic_write_text(colors_css_path, gtk3_css)
    try:
        os.chmod(colors_css_path, 0o644)
    except OSError:
        pass
    atomic_write_text(os.path.join(gtk4_dir, "veyra.css"), gtk4_css)
    gtk4_colors_css_path = os.path.join(gtk4_dir, "colors.css")
    atomic_write_text(gtk4_colors_css_path, gtk4_css)
    try:
        os.chmod(gtk4_colors_css_path, 0o644)
    except OSError:
        pass

    palette_tag = (
        f"{gtk_roles['window_bg_color']}-"
        f"{gtk_roles['window_fg_color']}-"
        f"{gtk_roles['accent_bg_color']}"
    )

    def ensure_import(config_dir):
        path = os.path.join(config_dir, "gtk.css")
        import_line = '@import url("veyra.css");'
        marker_line = f"/* veyra-palette: {palette_tag} */"

        if os.path.islink(path):
            backup = path + ".veyra-backup"
            try:
                if os.path.lexists(backup):
                    os.unlink(backup)
                os.rename(path, backup)
                print(f"GTK: {path} was a symlink; moved to {backup} before writing Veyra import.")
            except OSError as exc:
                print(f"GTK: refusing to replace symlink at {path}: {exc}; leaving it untouched.")
                return
            content = ""
        elif os.path.isfile(path):
            with open(path, "r", encoding="utf-8") as f:
                content = f.read()
        else:
            content = ""

        # Remove any kded6-injected @import 'colors.css'; and previous palette marker.
        content = re.sub(
            r"""(?m)^\s*@import\s+(?:url\(\s*)?['"]colors\.css['"](?:\s*\))?\s*;\s*$""",
            "",
            content,
        )
        content = re.sub(
            r"(?m)^\s*/\*\s*veyra-palette:.*?\*/\s*$",
            "",
            content,
        )
        content = content.strip()

        if import_line not in content:
            content = f"{content}\n\n{import_line}" if content else import_line

        content = f"{marker_line}\n{content}\n"
        atomic_write_text(path, content)

    ensure_import(gtk3_dir)
    ensure_import(gtk4_dir)

    # Dual-slot themes (~/.local/share/themes/Veyra-A & Veyra-B) let running
    # GTK 3 and plain GTK 4 apps reload CSS via theme-name swap without flashing light mode.
    adw_variant = "adw-gtk3-dark" if is_dark else "adw-gtk3"
    base_gtk3_path = _find_theme_css(home, adw_variant, "gtk-3.0")
    base_gtk4_path = _find_theme_css(home, adw_variant, "gtk-4.0")

    base_gtk3_import = (
        f'@import url("file://{base_gtk3_path}");'
        if base_gtk3_path
        else (
            '@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained-dark.css");'
            if is_dark
            else '@import url("resource:///org/gtk/libgtk/theme/Adwaita/gtk-contained.css");'
        )
    )
    base_gtk4_import = (
        f'@import url("file://{base_gtk4_path}");'
        if base_gtk4_path
        else (
            '@import url("resource:///org/gtk/libgtk/theme/Default/Default-dark.css");'
            if is_dark
            else '@import url("resource:///org/gtk/libgtk/theme/Default/Default-light.css");'
        )
    )

    slot_gtk3_css = f"{base_gtk3_import}\n\n{gtk3_css}"
    slot_gtk4_css = f"{base_gtk4_import}\n\n{gtk4_css}"
    themes_root = os.path.join(str(data_home(home)), "themes")
    for slot in ("Veyra-A", "Veyra-B"):
        slot_dir = os.path.join(themes_root, slot)
        gtk3_slot_dir = os.path.join(slot_dir, "gtk-3.0")
        gtk4_slot_dir = os.path.join(slot_dir, "gtk-4.0")
        os.makedirs(gtk3_slot_dir, exist_ok=True)
        os.makedirs(gtk4_slot_dir, exist_ok=True)
        for d in (themes_root, slot_dir, gtk3_slot_dir, gtk4_slot_dir):
            try:
                os.chmod(d, 0o755)
            except OSError:
                pass
        index_content = (
            "[Desktop Entry]\n"
            "Type=X-GNOME-Metatheme\n"
            f"Name={slot}\n"
            "Comment=Veyra dynamic live GTK theme\n"
            "Encoding=UTF-8\n\n"
            "[X-GNOME-Metatheme]\n"
            f"GtkTheme={slot}\n"
        )
        slot_files = (
            (os.path.join(slot_dir, "index.theme"), index_content),
            (os.path.join(gtk3_slot_dir, "gtk.css"), slot_gtk3_css),
            (os.path.join(gtk3_slot_dir, "gtk-dark.css"), slot_gtk3_css),
            (os.path.join(gtk4_slot_dir, "gtk.css"), slot_gtk4_css),
            (os.path.join(gtk4_slot_dir, "gtk-dark.css"), slot_gtk4_css),
        )
        for file_path, file_content in slot_files:
            atomic_write_text(file_path, file_content)
            try:
                os.chmod(file_path, 0o644)
            except OSError:
                pass

    live_session = is_live_session(home)
    current_theme = _gsettings_get("gtk-theme") if live_session else None
    gtk_theme = "Veyra-B" if current_theme == "Veyra-A" else "Veyra-A"

    color_scheme = "prefer-dark" if is_dark else "prefer-light"
    opposite_scheme = "prefer-light" if is_dark else "prefer-dark"
    accent_token = _nearest_libadwaita_accent(gtk_roles["accent_bg_color"])

    # Update GTK3 & GTK4 settings.ini cleanly.
    gtk3_ini = os.path.join(gtk3_dir, "settings.ini")
    if os.path.isfile(gtk3_ini):
        with open(gtk3_ini, "r", encoding="utf-8") as f:
            ini3_content = f.read()
    else:
        ini3_content = "[Settings]\n"
    ini3_content = _set_ini_key(ini3_content, "Settings", "gtk-theme-name", gtk_theme)
    ini3_content = _set_ini_key(
        ini3_content, "Settings", "gtk-application-prefer-dark-theme", "1" if is_dark else "0"
    )
    # Do not put colorreload-gtk-module in settings.ini: Chromium/CEF apps
    # (e.g. Spotify on XWayland) strip GTK_MODULES and then reset gtk-modules="",
    # causing GTK3 to dlclose libcolorreload-gtk-module.so while its GFileMonitor
    # on colors.css stays alive (SIGSEGV on next theme apply / shell restart).
    # Regular GTK3 apps still load it safely via the session GTK_MODULES env var.
    ini3_content = _remove_gtk_module(ini3_content, "colorreload-gtk-module")
    atomic_write_text(gtk3_ini, ini3_content)

    gtk4_ini = os.path.join(gtk4_dir, "settings.ini")
    if os.path.isfile(gtk4_ini):
        with open(gtk4_ini, "r", encoding="utf-8") as f:
            ini4_content = f.read()
    else:
        ini4_content = "[Settings]\n"
    ini4_content = _set_ini_key(ini4_content, "Settings", "gtk-theme-name", gtk_theme)
    ini4_content = _set_ini_key(
        ini4_content, "Settings", "gtk-application-prefer-dark-theme", "true" if is_dark else "false"
    )
    atomic_write_text(gtk4_ini, ini4_content)

    # Sync Libadwaita accent-color and color-scheme without flashing dark<->light
    # when color-scheme already matches. Theme slot flip (Veyra-A <-> Veyra-B)
    # happens right after in refresh_live_themes.py.
    if live_session and shutil.which("gsettings"):
        _gsettings_set("accent-color", accent_token)
        current_scheme = _gsettings_get("color-scheme")
        if current_scheme != color_scheme:
            _gsettings_set("color-scheme", opposite_scheme)
            _gsettings_set("color-scheme", color_scheme)

    xsettings = os.path.join(str(config_home(home)), "xsettingsd", "xsettingsd.conf")
    _sync_xsettings_theme(xsettings, gtk_theme)

    if live_session:
        try:
            from gio_gtk4_reload.build import ensure_built

            ensure_built()
        except Exception as exc:
            print(f"GTK: could not prepare GTK4 live-reload GIO module: {exc}")
