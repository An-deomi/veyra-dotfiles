#!/usr/bin/env python3
"""Apply cursor theme and size system-wide across Hyprland, GTK, Qt/KDE, XWayland/Steam, Flatpak, and UWSM."""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import json
import os
import re
import shutil
import subprocess
from pathlib import Path

from xdg_paths import is_live_session


def _write_if_changed(path: Path, content: str) -> bool:
    """Write *content* to *path* only when it differs from what is already on disk."""
    try:
        if path.is_file() and path.read_text(encoding="utf-8") == content:
            return False
    except OSError:
        pass
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(content, encoding="utf-8")
    return True


def _update_ini_section(path: Path, section: str, updates: dict[str, str]) -> bool:
    """Update *updates* inside [*section*] of an INI file, deduplicating matching keys."""
    if not updates:
        return False
    text = path.read_text(encoding="utf-8") if path.is_file() else ""
    lines = text.splitlines()
    target_header = f"[{section}]"

    out: list[str] = []
    in_section = False
    found_section = False
    seen: set[str] = set()

    def _flush_missing() -> None:
        for key, val in updates.items():
            if key not in seen:
                out.append(f"{key}={val}")
                seen.add(key)

    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]") and len(stripped) >= 2:
            if in_section:
                _flush_missing()
                in_section = False
            if stripped == target_header:
                in_section = True
                found_section = True
            out.append(line)
            continue

        if in_section and "=" in line and not stripped.startswith(("#", ";")):
            key = line.split("=", 1)[0].strip()
            if key in updates:
                if key not in seen:
                    out.append(f"{key}={updates[key]}")
                    seen.add(key)
                continue

        out.append(line)

    if in_section:
        _flush_missing()
    elif not found_section:
        if out and out[-1].strip() != "":
            out.append("")
        out.append(target_header)
        _flush_missing()

    return _write_if_changed(path, "\n".join(out) + "\n")


def _read_ini_value(path: Path, section: str, key: str) -> str:
    """Return the first value for *key* inside [*section*], or an empty string."""
    if not path.is_file():
        return ""
    target_header = f"[{section}]"
    in_section = False
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError:
        return ""
    for line in lines:
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]") and len(stripped) >= 2:
            in_section = stripped == target_header
            continue
        if in_section and "=" in line and not stripped.startswith(("#", ";")):
            k, v = line.split("=", 1)
            if k.strip() == key:
                return v.strip()
    return ""


def _sync_icon_themes(home: Path, theme_name: str) -> None:
    default_content = f"[Icon Theme]\nInherits={theme_name}\n"
    for icons_dir in (home / ".icons" / "default", home / ".local" / "share" / "icons" / "default"):
        try:
            _write_if_changed(icons_dir / "index.theme", default_content)
        except OSError:
            pass

    # Mirror user-installed cursor themes into ~/.icons so legacy libXcursor/Steam/Wine
    # clients that ignore XDG_DATA_HOME still find them.
    src = home / ".local" / "share" / "icons" / theme_name
    if src.is_dir():
        target = home / ".icons" / theme_name
        try:
            target.parent.mkdir(parents=True, exist_ok=True)
            if target.is_symlink():
                if os.readlink(target) != str(src) or not target.exists():
                    target.unlink()
                    target.symlink_to(src)
            elif not target.exists():
                target.symlink_to(src)
        except OSError:
            pass


def _sync_gtk(home: Path, theme_name: str, size: int) -> None:
    # GTK 2 (~/.gtkrc-2.0)
    gtk2 = home / ".gtkrc-2.0"
    gtk2_updates = {
        "gtk-cursor-theme-name": f'"{theme_name}"',
        "gtk-cursor-theme-size": str(size),
    }
    try:
        lines = gtk2.read_text(encoding="utf-8").splitlines() if gtk2.is_file() else []
        out: list[str] = []
        seen: set[str] = set()
        for line in lines:
            stripped = line.strip()
            if "=" in line and not stripped.startswith("#"):
                key = line.split("=", 1)[0].strip()
                if key in gtk2_updates:
                    if key not in seen:
                        out.append(f"{key}={gtk2_updates[key]}")
                        seen.add(key)
                    continue
            out.append(line)
        for key, val in gtk2_updates.items():
            if key not in seen:
                out.append(f"{key}={val}")
        _write_if_changed(gtk2, "\n".join(out) + "\n")
    except OSError:
        pass

    # GTK 3 & GTK 4 settings.ini (deduplicating repeated cursor keys)
    ini_updates = {
        "gtk-cursor-theme-name": theme_name,
        "gtk-cursor-theme-size": str(size),
    }
    for gtk_ini in (home / ".config" / "gtk-3.0" / "settings.ini", home / ".config" / "gtk-4.0" / "settings.ini"):
        try:
            _update_ini_section(gtk_ini, "Settings", ini_updates)
        except OSError:
            pass


def _sync_xresources(home: Path, theme_name: str, size: int, live: bool) -> None:
    xresources = home / ".Xresources"
    updates = {
        "Xcursor.theme": theme_name,
        "Xcursor.size": str(size),
    }
    try:
        lines = xresources.read_text(encoding="utf-8").splitlines() if xresources.is_file() else []
        out: list[str] = []
        seen: set[str] = set()
        for line in lines:
            stripped = line.strip()
            if ":" in line and not stripped.startswith("!"):
                key = line.split(":", 1)[0].strip()
                if key in updates:
                    if key not in seen:
                        out.append(f"{key}: {updates[key]}")
                        seen.add(key)
                    continue
            out.append(line)
        for key, val in updates.items():
            if key not in seen:
                out.append(f"{key}: {val}")
        _write_if_changed(xresources, "\n".join(out) + "\n")
    except OSError:
        pass

    if live and os.environ.get("DISPLAY") and shutil.which("xrdb"):
        try:
            subprocess.run(["xrdb", "-merge", str(xresources)], capture_output=True, timeout=3, check=False)
        except (OSError, subprocess.SubprocessError):
            pass


def _sync_xsettingsd(home: Path, theme_name: str, size: int, live: bool) -> None:
    conf = home / ".config" / "xsettingsd" / "xsettingsd.conf"
    updates = {
        "Gtk/CursorThemeName": f'"{theme_name}"',
        "Gtk/CursorThemeSize": str(size),
    }
    try:
        lines = conf.read_text(encoding="utf-8").splitlines() if conf.is_file() else []
        out: list[str] = []
        seen: set[str] = set()
        for line in lines:
            stripped = line.strip()
            if stripped and not stripped.startswith("#"):
                key = stripped.split(None, 1)[0]
                if key in updates:
                    if key not in seen:
                        out.append(f"{key} {updates[key]}")
                        seen.add(key)
                    continue
            out.append(line)
        for key, val in updates.items():
            if key not in seen:
                out.append(f"{key} {val}")
        _write_if_changed(conf, "\n".join(out) + "\n")
    except OSError:
        pass

    if not (live and os.environ.get("DISPLAY") and shutil.which("xsettingsd")):
        return

    pgrep = shutil.which("pgrep")
    running = False
    if pgrep:
        try:
            chk = subprocess.run([pgrep, "-x", "xsettingsd"], capture_output=True, timeout=2, check=False)
            running = chk.returncode == 0
        except (OSError, subprocess.SubprocessError):
            running = False

    if running and shutil.which("pkill"):
        try:
            subprocess.run(["pkill", "-HUP", "-x", "xsettingsd"], capture_output=True, timeout=3, check=False)
        except (OSError, subprocess.SubprocessError):
            pass
    elif not running:
        try:
            subprocess.Popen(
                ["xsettingsd"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        except OSError:
            pass


def _sync_kde_cursor(home: Path, theme_name: str, size: int, live: bool) -> None:
    kcminputrc = home / ".config" / "kcminputrc"
    try:
        _update_ini_section(
            kcminputrc,
            "Mouse",
            {"cursorTheme": theme_name, "cursorSize": str(size)},
        )
    except OSError:
        pass

    if live and shutil.which("dbus-send"):
        try:
            subprocess.run(
                [
                    "dbus-send",
                    "--type=signal",
                    "/KGlobalSettings",
                    "org.kde.KGlobalSettings.notifyChange",
                    "int32:5",
                    "int32:0",
                ],
                capture_output=True,
                timeout=2,
                check=False,
            )
        except (OSError, subprocess.SubprocessError):
            pass


def _sync_flatpak_cursor(home: Path, theme_name: str, size: int) -> None:
    flatpak_dir = home / ".local" / "share" / "flatpak"
    if not flatpak_dir.exists() and not shutil.which("flatpak"):
        return

    global_override = flatpak_dir / "overrides" / "global"
    required_fs = ("~/.icons:ro", "xdg-data/icons:ro")
    try:
        existing_fs = _read_ini_value(global_override, "Context", "filesystems")
        entries: list[str] = []
        for item in existing_fs.split(";"):
            cleaned = item.strip()
            if cleaned and cleaned not in entries:
                entries.append(cleaned)
        for req in required_fs:
            if req not in entries:
                entries.append(req)
        merged_fs = ";".join(entries) + ";"
        _update_ini_section(global_override, "Context", {"filesystems": merged_fs})
        _update_ini_section(
            global_override,
            "Environment",
            {
                "XCURSOR_THEME": theme_name,
                "XCURSOR_SIZE": str(size),
            },
        )
    except OSError:
        pass


_UWSM_EXPORT_RE = re.compile(r"^\s*export\s+(XCURSOR_THEME|XCURSOR_SIZE|HYPRCURSOR_THEME|HYPRCURSOR_SIZE)=")


def _sync_uwsm_env(home: Path, theme_name: str, size: int) -> None:
    uwsm_env = home / ".config" / "uwsm" / "env"
    if not uwsm_env.is_file():
        return
    updates = {
        "XCURSOR_THEME": theme_name,
        "XCURSOR_SIZE": str(size),
        "HYPRCURSOR_THEME": theme_name,
        "HYPRCURSOR_SIZE": str(size),
    }
    try:
        lines = uwsm_env.read_text(encoding="utf-8").splitlines()
        out: list[str] = []
        seen: set[str] = set()
        for line in lines:
            match = _UWSM_EXPORT_RE.match(line)
            if match:
                key = match.group(1)
                if key not in seen:
                    out.append(f"export {key}={updates[key]}")
                    seen.add(key)
                continue
            out.append(line)
        for key, val in updates.items():
            if key not in seen:
                out.append(f"export {key}={val}")
        _write_if_changed(uwsm_env, "\n".join(out) + "\n")
    except OSError:
        pass


def _sync_live_session(theme_name: str, size: int) -> None:
    if shutil.which("gsettings"):
        for key, val in (("cursor-theme", theme_name), ("cursor-size", str(size))):
            try:
                subprocess.run(
                    ["gsettings", "set", "org.gnome.desktop.interface", key, val],
                    capture_output=True,
                    timeout=3,
                    check=False,
                )
            except (OSError, subprocess.SubprocessError):
                pass

    env_pairs = {
        "XCURSOR_THEME": theme_name,
        "XCURSOR_SIZE": str(size),
        "HYPRCURSOR_THEME": theme_name,
        "HYPRCURSOR_SIZE": str(size),
    }
    if shutil.which("systemctl"):
        try:
            subprocess.run(
                ["systemctl", "--user", "set-environment", *[f"{k}={v}" for k, v in env_pairs.items()]],
                capture_output=True,
                timeout=3,
                check=False,
            )
        except (OSError, subprocess.SubprocessError):
            pass

    if shutil.which("dbus-update-activation-environment"):
        child_env = dict(os.environ)
        child_env.update(env_pairs)
        try:
            subprocess.run(
                ["dbus-update-activation-environment", "--systemd", *env_pairs.keys()],
                env=child_env,
                capture_output=True,
                timeout=3,
                check=False,
            )
        except (OSError, subprocess.SubprocessError):
            pass

    if shutil.which("hyprctl"):
        try:
            result = subprocess.run(
                ["hyprctl", "setcursor", theme_name, str(size)],
                capture_output=True,
                text=True,
                timeout=3,
                check=False,
            )
            if result.returncode:
                print(f"Warning: hyprctl setcursor failed: {result.stderr.strip()}", file=sys.stderr)
        except (OSError, subprocess.SubprocessError):
            pass


def apply_cursor(
    theme_name: str,
    size: int,
    home: Path | None = None,
    live: bool | None = None,
    update_prefs: bool | None = None,
) -> None:
    """Apply *theme_name* and *size* across all supported desktop toolkits and environments."""
    target_home = Path.home() if home is None else Path(home)
    is_live = is_live_session(target_home) if live is None else bool(live)
    should_update_prefs = (home is None) if update_prefs is None else bool(update_prefs)

    _sync_icon_themes(target_home, theme_name)
    _sync_gtk(target_home, theme_name, size)
    _sync_xresources(target_home, theme_name, size, is_live)
    _sync_xsettingsd(target_home, theme_name, size, is_live)
    _sync_kde_cursor(target_home, theme_name, size, is_live)
    _sync_flatpak_cursor(target_home, theme_name, size)
    _sync_uwsm_env(target_home, theme_name, size)

    if should_update_prefs:
        writer = (
            Path(__file__).resolve().parents[2]
            / "Core" / "Services" / "scripts" / "update_veyra_prefs.py"
        )
        if writer.is_file():
            subprocess.run(
                [sys.executable, str(writer), json.dumps({
                    "cursor_theme": theme_name,
                    "cursor_size": size,
                })],
                check=True,
                timeout=10,
            )

    if is_live:
        _sync_live_session(theme_name, size)


def main() -> None:
    if len(sys.argv) < 3:
        print("Usage: apply_cursor.py <ThemeName> <Size>", file=sys.stderr)
        sys.exit(1)

    theme_name = sys.argv[1]
    try:
        size = int(sys.argv[2])
        if not 1 <= size <= 256:
            raise ValueError()
    except ValueError:
        print("Cursor size must be between 1 and 256", file=sys.stderr)
        sys.exit(1)

    if not theme_name or theme_name in (".", "..") or any(c in theme_name for c in '"\\/\n\r'):
        print("Invalid cursor theme name", file=sys.stderr)
        sys.exit(1)

    apply_cursor(theme_name, size)


if __name__ == "__main__":
    main()
