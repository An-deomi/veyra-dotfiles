#!/usr/bin/env python3
"""Ask running toolkit applications to reload freshly generated Veyra colors.

This is best-effort: applications that ignore desktop/theme change notifications
cannot be forced to rebuild their style without application-specific support.
"""
from __future__ import annotations

import argparse
import os
import re
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path

sys.dont_write_bytecode = True

from xdg_paths import config_home, data_home


def run(args: list[str], timeout: float = 4.0) -> subprocess.CompletedProcess[str] | None:
    try:
        return subprocess.run(args, capture_output=True, text=True, timeout=timeout, check=False)
    except (OSError, subprocess.SubprocessError):
        return None


def gsettings_get(key: str) -> str | None:
    result = run(["gsettings", "get", "org.gnome.desktop.interface", key])
    if result is None or result.returncode != 0:
        return None
    value = result.stdout.strip()
    if len(value) >= 2 and value[0] == "'" and value[-1] == "'":
        return value[1:-1]
    return value or None


def gsettings_set(key: str, value: str) -> bool:
    result = run(["gsettings", "set", "org.gnome.desktop.interface", key, value])
    return result is not None and result.returncode == 0


def _atomic_rewrite_bytes(path: Path) -> None:
    data = path.read_bytes()
    mode = stat.S_IMODE(path.stat().st_mode)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "wb") as stream:
            stream.write(data)
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(tmp_name, mode)
        os.replace(tmp_name, path)
    except BaseException:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def _update_ini_theme_name(ini_path: Path, theme_name: str) -> None:
    if not ini_path.is_file() or ini_path.is_symlink():
        return
    try:
        text = ini_path.read_text(encoding="utf-8")
    except OSError:
        return
    if re.search(r"(?m)^gtk-theme-name=.*$", text):
        updated = re.sub(r"(?m)^gtk-theme-name=.*$", f"gtk-theme-name={theme_name}", text)
        if updated != text:
            mode = stat.S_IMODE(ini_path.stat().st_mode)
            fd, tmp_name = tempfile.mkstemp(prefix=f".{ini_path.name}.", suffix=".tmp", dir=str(ini_path.parent))
            try:
                with os.fdopen(fd, "w", encoding="utf-8", newline="") as stream:
                    stream.write(updated)
                    stream.flush()
                    os.fsync(stream.fileno())
                os.chmod(tmp_name, mode)
                os.replace(tmp_name, ini_path)
            except BaseException:
                try:
                    os.unlink(tmp_name)
                except OSError:
                    pass


def refresh_gtk(home: Path, dry_run: bool = False) -> list[str]:
    actions: list[str] = []
    themes_dir = data_home(home) / "themes"
    slot_a = themes_dir / "Veyra-A" / "gtk-3.0" / "gtk.css"
    slot_b = themes_dir / "Veyra-B" / "gtk-3.0" / "gtk.css"
    theme = gsettings_get("gtk-theme")

    if slot_a.is_file() and slot_b.is_file():
        next_theme = "Veyra-B" if theme == "Veyra-A" else "Veyra-A"
        if dry_run:
            actions.append(f"GTK: hot-swap theme slot {theme!r} -> {next_theme!r}")
        else:
            if gsettings_set("gtk-theme", next_theme):
                actions.append(f"GTK: switched live theme slot to {next_theme}")
            else:
                actions.append("GTK: couldn't update gsettings gtk-theme")
            _update_ini_theme_name(config_home(home) / "gtk-3.0" / "settings.ini", next_theme)
            _update_ini_theme_name(config_home(home) / "gtk-4.0" / "settings.ini", next_theme)
            xsettings_conf = config_home(home) / "xsettingsd" / "xsettingsd.conf"
            if xsettings_conf.is_file() and not xsettings_conf.is_symlink():
                try:
                    content = xsettings_conf.read_text(encoding="utf-8")
                    updated, count = re.subn(
                        r'(?m)^Net/ThemeName\s+.*$',
                        f'Net/ThemeName "{next_theme}"',
                        content,
                        count=1,
                    )
                    if count:
                        xsettings_conf.write_text(updated, encoding="utf-8")
                except OSError:
                    pass
    elif theme:
        if theme == "adw-gtk3-dark":
            temporary = "adw-gtk3"
        elif theme == "adw-gtk3":
            temporary = "adw-gtk3-dark"
        elif theme != "Adwaita":
            temporary = "Adwaita"
        else:
            temporary = "HighContrast"
        if dry_run:
            actions.append(f"GTK3: switch theme {theme!r} -> {temporary!r} -> {theme!r}")
        elif gsettings_set("gtk-theme", temporary) and gsettings_set("gtk-theme", theme):
            actions.append("GTK3: requested a theme-change notification")
        else:
            gsettings_set("gtk-theme", theme)
            actions.append("GTK3: theme refresh could not be requested (setting is unavailable)")

    # Under XWayland, nudge xsettingsd if present so X11 GTK3 clients receive changes.
    xsettings = run(["pgrep", "-x", "xsettingsd"])
    if xsettings is not None and xsettings.returncode == 0:
        if dry_run:
            actions.append("XSettings: send SIGHUP to xsettingsd")
        else:
            result = run(["pkill", "-HUP", "-x", "xsettingsd"])
            actions.append("XSettings: signalled xsettingsd" if result is not None and result.returncode == 0 else "XSettings: couldn't signal xsettingsd")
    return actions


def refresh_qt(home: Path, dry_run: bool = False) -> list[str]:
    actions: list[str] = []
    for relative in ("qt5ct/qt5ct.conf", "qt6ct/qt6ct.conf"):
        config = config_home(home) / relative
        if not config.is_file() or config.is_symlink():
            continue
        if dry_run:
            actions.append(f"Qt: atomically replace {config}")
            continue
        try:
            # qt5ct/qt6ct use QFileSystemWatcher on their config directory, which
            # triggers on atomic rename (os.replace) rather than utime alone.
            _atomic_rewrite_bytes(config)
            actions.append(f"Qt: requested live refresh through {config.name}")
        except OSError as exc:
            actions.append(f"Qt: couldn't refresh {config.name}: {exc}")
    if not actions:
        actions.append("Qt: no qt5ct/qt6ct config file found; only KDE notification may apply")
    return actions


def _emit_kf6_kdeglobals_config_changed() -> tuple[bool, str]:
    try:
        from gi.repository import Gio, GLib
    except Exception as exc:
        return False, f"PyGObject Gio unavailable: {exc}"

    changed_groups = {
        "General": [b"AccentColor", b"ColorScheme", b"ColorSchemeHash"],
        "Icons": [b"Theme"],
        "KDE": [b"widgetStyle", b"contrast"],
        "UiSettings": [b"ColorScheme"],
        "WM": [
            b"activeBackground", b"activeBlend", b"activeForeground",
            b"inactiveBackground", b"inactiveBlend", b"inactiveForeground",
        ],
        "ColorEffects:Disabled": [
            b"Color", b"ColorAmount", b"ColorEffect",
            b"ContrastAmount", b"ContrastEffect", b"IntensityAmount", b"IntensityEffect",
        ],
        "ColorEffects:Inactive": [
            b"ChangeSelectionColor", b"Color", b"ColorAmount", b"ColorEffect",
            b"ContrastAmount", b"ContrastEffect", b"Enable",
            b"IntensityAmount", b"IntensityEffect",
        ],
    }
    color_keys = [
        b"BackgroundAlternate", b"BackgroundNormal", b"DecorationFocus", b"DecorationHover",
        b"ForegroundActive", b"ForegroundInactive", b"ForegroundLink", b"ForegroundNegative",
        b"ForegroundNeutral", b"ForegroundNormal", b"ForegroundPositive", b"ForegroundVisited",
    ]
    for section in (
        "Colors:Button", "Colors:Complementary", "Colors:Header",
        "Colors:Header][Inactive", "Colors:Selection", "Colors:Tooltip",
        "Colors:View", "Colors:Window",
    ):
        changed_groups[section] = color_keys

    try:
        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        payload = GLib.Variant("(a{saay})", (changed_groups,))
        bus.emit_signal(None, "/kdeglobals", "org.kde.kconfig.notify", "ConfigChanged", payload)
        bus.flush_sync(None)
        return True, ""
    except Exception as exc:
        return False, str(exc)


def _unload_kded_gtkconfig() -> None:
    """Unload kded6 gtkconfig before emitting ConfigChanged so it cannot clobber GTK CSS."""
    try:
        from gi.repository import Gio, GLib

        bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        bus.call_sync(
            "org.kde.kded6",
            "/kded",
            "org.kde.kded6",
            "unloadModule",
            GLib.Variant("(s)", ("gtkconfig",)),
            None,
            Gio.DBusCallFlags.NO_AUTO_START,
            1500,
            None,
        )
    except Exception:
        pass


def notify_kde(home: Path, dry_run: bool = False) -> list[str]:
    actions: list[str] = []
    if not dry_run:
        _unload_kded_gtkconfig()
    kdeglobals = config_home(home) / "kdeglobals"
    if kdeglobals.is_file():
        if dry_run:
            actions.append(f"KDE: touch {kdeglobals}")
        else:
            try:
                os.utime(kdeglobals, None)
                actions.append("KDE: refreshed kdeglobals modification time")
            except OSError as exc:
                actions.append(f"KDE: couldn't touch kdeglobals: {exc}")

    if dry_run:
        actions.append("KDE: emit /kdeglobals org.kde.kconfig.notify.ConfigChanged")
    else:
        kf6_ok, kf6_err = _emit_kf6_kdeglobals_config_changed()
        if kf6_ok:
            actions.append("KDE: emitted KF6 /kdeglobals ConfigChanged signal")
        else:
            actions.append(f"KDE: KF6 ConfigChanged unavailable: {kf6_err[:180]}")

    dbus_send = shutil.which("dbus-send")
    if not dbus_send:
        actions.append("KDE: dbus-send not installed; skipped legacy palette notification")
        return actions
    # KGlobalSettings::ChangeType enum: PaletteChanged=0, StyleChanged=2.
    if dry_run:
        actions.append("KDE: emit KGlobalSettings PaletteChanged & StyleChanged notifications")
    else:
        ok = True
        detail = ""
        for change_type in ("int32:0", "int32:2"):
            signal = [
                dbus_send, "--session", "--type=signal", "/KGlobalSettings",
                "org.kde.KGlobalSettings.notifyChange", change_type, "int32:0",
            ]
            result = run(signal)
            if result is None or result.returncode != 0:
                ok = False
                detail = ((result.stderr or result.stdout).strip() if result else "dbus-send failed")
        if ok:
            actions.append("KDE: emitted PaletteChanged and StyleChanged notifications for running KDE apps")
        else:
            actions.append(f"KDE: palette notification unavailable: {detail[:180]}")
    return actions


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gtk", action="store_true", help="refresh running GTK applications")
    parser.add_argument("--qt", action="store_true", help="refresh running qt5ct/qt6ct applications")
    parser.add_argument("--kde", action="store_true", help="notify running KDE applications")
    parser.add_argument("--dry-run", action="store_true", help="print actions without changing settings")
    args = parser.parse_args()
    home = Path.home()
    actions: list[str] = []
    if args.kde:
        actions.extend(notify_kde(home, args.dry_run))
    if args.qt:
        actions.extend(refresh_qt(home, args.dry_run))
    if args.gtk:
        actions.extend(refresh_gtk(home, args.dry_run))
    for action in actions:
        print("Veyra live theme:", action)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
