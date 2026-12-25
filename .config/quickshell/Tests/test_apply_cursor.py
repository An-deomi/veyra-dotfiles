#!/usr/bin/env python3
"""Unit tests for system-wide cursor theme synchronization in apply_cursor.py."""
from __future__ import annotations

import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

QS_ROOT = Path(__file__).resolve().parents[1]
THEME_DIR = QS_ROOT / "Scripts" / "theme"
if str(THEME_DIR) not in sys.path:
    sys.path.insert(0, str(THEME_DIR))

import apply_cursor


class ApplyCursorTests(unittest.TestCase):
    def _seed_home(self, home: Path) -> None:
        (home / ".local" / "share" / "icons" / "Veyra-Pixel-Dark" / "cursors").mkdir(parents=True)
        (home / ".icons").mkdir(parents=True)
        (home / ".config" / "gtk-3.0").mkdir(parents=True)
        (home / ".config" / "gtk-4.0").mkdir(parents=True)
        (home / ".config" / "xsettingsd").mkdir(parents=True)
        (home / ".config" / "uwsm").mkdir(parents=True)
        (home / ".local" / "share" / "flatpak" / "overrides").mkdir(parents=True)

        (home / ".gtkrc-2.0").write_text(
            'gtk-theme-name="Veyra-A"\ngtk-cursor-theme-name="OldTheme"\ngtk-cursor-theme-name="OlderTheme"\ngtk-cursor-theme-size=16\n',
            encoding="utf-8",
        )
        (home / ".config" / "gtk-3.0" / "settings.ini").write_text(
            "[Settings]\ngtk-theme-name=Veyra-A\ngtk-cursor-theme-name=OldTheme\ngtk-cursor-theme-size=16\n",
            encoding="utf-8",
        )
        (home / ".config" / "gtk-4.0" / "settings.ini").write_text(
            "[Settings]\n"
            "gtk-application-prefer-dark-theme=true\n"
            "gtk-cursor-theme-name=OldTheme\n"
            "gtk-cursor-theme-size=16\n"
            "cursor-blink-time=1000\n"
            "gtk-cursor-theme-name=DuplicateTheme\n"
            "gtk-cursor-theme-size=32\n"
            "gtk-theme-name=Veyra-A\n",
            encoding="utf-8",
        )
        (home / ".Xresources").write_text(
            "Xft.dpi: 96\nXcursor.theme: OldTheme\nXcursor.theme: DupTheme\nXcursor.size: 16\n",
            encoding="utf-8",
        )
        (home / ".config" / "xsettingsd" / "xsettingsd.conf").write_text(
            'Net/ThemeName "Veyra-A"\n'
            'Gtk/CursorThemeSize 16\n'
            'Gtk/CursorThemeName "breeze_cursors"\n'
            'Xft/Antialias 1\n',
            encoding="utf-8",
        )
        (home / ".config" / "kcminputrc").write_text(
            "[Keyboard]\nNumLock=0\n",
            encoding="utf-8",
        )
        (home / ".local" / "share" / "flatpak" / "overrides" / "global").write_text(
            "[Context]\n"
            "unset-environment=GTK_THEME;ICON_THEME;\n"
            "filesystems=home;~/.icons:ro;\n"
            "\n"
            "[Environment]\n"
            "GTK_THEME=\n"
            "ICON_THEME=\n",
            encoding="utf-8",
        )
        (home / ".config" / "uwsm" / "env").write_text(
            "export XCURSOR_THEME=OldTheme\n"
            "export XCURSOR_SIZE=16\n"
            "# Disabled on Intel UHD 620 + MX130 hybrid GPU: export GBM_BACKEND=nvidia-drm\n"
            "export LIBVA_DRIVER_NAME=iHD\n",
            encoding="utf-8",
        )

    def test_system_wide_sync_and_idempotency(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            self._seed_home(home)

            with mock.patch.object(apply_cursor.shutil, "which", return_value="/usr/bin/flatpak"):
                apply_cursor.apply_cursor("Veyra-Pixel-Dark", 24, home=home, live=False, update_prefs=False)
                # Run twice to guarantee idempotency and zero duplicates.
                apply_cursor.apply_cursor("Veyra-Pixel-Dark", 24, home=home, live=False, update_prefs=False)

            # Icon defaults & ~/.icons mirror symlink
            self.assertEqual(
                (home / ".icons" / "default" / "index.theme").read_text(encoding="utf-8"),
                "[Icon Theme]\nInherits=Veyra-Pixel-Dark\n",
            )
            self.assertEqual(
                (home / ".local" / "share" / "icons" / "default" / "index.theme").read_text(encoding="utf-8"),
                "[Icon Theme]\nInherits=Veyra-Pixel-Dark\n",
            )
            mirror = home / ".icons" / "Veyra-Pixel-Dark"
            self.assertTrue(mirror.is_symlink())
            self.assertEqual(os.readlink(mirror), str(home / ".local" / "share" / "icons" / "Veyra-Pixel-Dark"))

            # GTK 2
            gtk2 = (home / ".gtkrc-2.0").read_text(encoding="utf-8")
            self.assertEqual(gtk2.count("gtk-cursor-theme-name="), 1)
            self.assertEqual(gtk2.count("gtk-cursor-theme-size="), 1)
            self.assertIn('gtk-cursor-theme-name="Veyra-Pixel-Dark"', gtk2)
            self.assertIn("gtk-cursor-theme-size=24", gtk2)
            self.assertIn('gtk-theme-name="Veyra-A"', gtk2)

            # GTK 3 & GTK 4 (duplicates collapsed)
            for rel in (".config/gtk-3.0/settings.ini", ".config/gtk-4.0/settings.ini"):
                text = (home / rel).read_text(encoding="utf-8")
                self.assertEqual(text.count("gtk-cursor-theme-name="), 1, rel)
                self.assertEqual(text.count("gtk-cursor-theme-size="), 1, rel)
                self.assertIn("gtk-cursor-theme-name=Veyra-Pixel-Dark", text, rel)
                self.assertIn("gtk-cursor-theme-size=24", text, rel)
                self.assertIn("gtk-theme-name=Veyra-A", text, rel)

            # Xresources
            xr = (home / ".Xresources").read_text(encoding="utf-8")
            self.assertEqual(xr.count("Xcursor.theme:"), 1)
            self.assertEqual(xr.count("Xcursor.size:"), 1)
            self.assertIn("Xft.dpi: 96", xr)
            self.assertIn("Xcursor.theme: Veyra-Pixel-Dark", xr)
            self.assertIn("Xcursor.size: 24", xr)

            # xsettingsd
            xs = (home / ".config" / "xsettingsd" / "xsettingsd.conf").read_text(encoding="utf-8")
            self.assertNotIn("breeze_cursors", xs)
            self.assertEqual(xs.count("Gtk/CursorThemeName "), 1)
            self.assertEqual(xs.count("Gtk/CursorThemeSize "), 1)
            self.assertIn('Gtk/CursorThemeName "Veyra-Pixel-Dark"', xs)
            self.assertIn("Gtk/CursorThemeSize 24", xs)
            self.assertIn('Net/ThemeName "Veyra-A"', xs)
            self.assertIn("Xft/Antialias 1", xs)

            # KDE kcminputrc
            kcm = (home / ".config" / "kcminputrc").read_text(encoding="utf-8")
            self.assertIn("[Keyboard]\nNumLock=0", kcm)
            self.assertEqual(kcm.count("[Mouse]"), 1)
            self.assertIn("cursorTheme=Veyra-Pixel-Dark", kcm)
            self.assertIn("cursorSize=24", kcm)

            # Flatpak overrides
            fp = (home / ".local" / "share" / "flatpak" / "overrides" / "global").read_text(encoding="utf-8")
            self.assertIn("unset-environment=GTK_THEME;ICON_THEME;", fp)
            self.assertEqual(fp.count("filesystems="), 1)
            self.assertIn("filesystems=home;~/.icons:ro;xdg-data/icons:ro;", fp)
            self.assertEqual(fp.count("XCURSOR_THEME="), 1)
            self.assertEqual(fp.count("XCURSOR_SIZE="), 1)
            self.assertIn("XCURSOR_THEME=Veyra-Pixel-Dark", fp)
            self.assertIn("XCURSOR_SIZE=24", fp)
            self.assertIn("GTK_THEME=", fp)

            # UWSM env
            uwsm = (home / ".config" / "uwsm" / "env").read_text(encoding="utf-8")
            self.assertEqual(uwsm.count("export XCURSOR_THEME="), 1)
            self.assertEqual(uwsm.count("export XCURSOR_SIZE="), 1)
            self.assertEqual(uwsm.count("export HYPRCURSOR_THEME="), 1)
            self.assertEqual(uwsm.count("export HYPRCURSOR_SIZE="), 1)
            self.assertIn("export XCURSOR_THEME=Veyra-Pixel-Dark", uwsm)
            self.assertIn("export HYPRCURSOR_THEME=Veyra-Pixel-Dark", uwsm)
            self.assertIn("export LIBVA_DRIVER_NAME=iHD", uwsm)
            self.assertIn("# Disabled on Intel UHD 620 + MX130 hybrid GPU: export GBM_BACKEND=nvidia-drm", uwsm)

    def test_never_overwrites_real_dir_in_dot_icons(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            (home / ".local" / "share" / "icons" / "MyTheme").mkdir(parents=True)
            real_dir = home / ".icons" / "MyTheme"
            real_dir.mkdir(parents=True)
            sentinel = real_dir / "keep.txt"
            sentinel.write_text("keep", encoding="utf-8")

            apply_cursor._sync_icon_themes(home, "MyTheme")
            self.assertFalse(real_dir.is_symlink())
            self.assertTrue(sentinel.is_file())


if __name__ == "__main__":
    unittest.main()
