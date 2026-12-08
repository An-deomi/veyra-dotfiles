import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
THEME_DIR = ROOT / "Scripts" / "theme"
if str(THEME_DIR) not in sys.path:
    sys.path.insert(0, str(THEME_DIR))

from gio_gtk4_reload.build import ensure_built
import custom_template_manager
import matugen_palette
from theme_appliers import gtk, kcolorscheme


SAMPLE_COLORS = {
    "bg": "#0a0b09",
    "opaqueBg": "#0a0b09",
    "fg": "#f2f3f0",
    "overlayBase": "#e0e0e0",
    "bgSecondary": "#181818",
    "bgTertiary": "#121212",
    "bgAccent": "#2c2c2c",
    "bgAccentComplementary": "#2c2c2c",
    "muted": "#9a9a9a",
    "border": "#303030",
    "accent": "#f2f2f2",
    "accentComplementary": "#d4d4d4",
    "shadow": "#000000",
    "is_dark": True,
    "m3_primary": "#ffffff",
    "m3_on_primary": "#141414",
    "m3_surface_container": "#1f1f1f",
    "m3_surface_container_high": "#2a2a2a",
    "m3_surface_container_lowest": "#0e0e0e",
    "m3_on_surface": "#f2f3f0",
    "m3_on_surface_variant": "#c6c6c6",
    "m3_outline": "#8e8e8e",
    "m3_outline_variant": "#444444",
    "m3_secondary": "#c6c6c6",
    "m3_on_secondary": "#1c1c1c",
    "m3_tertiary": "#e0e0e0",
    "m3_error": "#ffb4ab",
    "m3_on_error": "#690005",
}


class LiveThemeSyncTests(unittest.TestCase):
    def test_matugen_scheme_selection(self):
        self.assertEqual(matugen_palette._scheme_type_for_accent("#f2f2f2"), "scheme-monochrome")
        self.assertEqual(matugen_palette._scheme_type_for_accent("#121212"), "scheme-monochrome")
        self.assertEqual(matugen_palette._scheme_type_for_accent("#65bfcc"), "scheme-fidelity")
        self.assertEqual(matugen_palette._scheme_type_for_accent("#e0c7b7"), "scheme-fidelity")

    def test_kcolorscheme_clears_app_overrides_and_disables_gtkconfig(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            cfg_dir = tmp_path / ".config"
            cfg_dir.mkdir(parents=True)
            dolphinrc = cfg_dir / "dolphinrc"
            dolphinrc.write_text(
                "[General]\nVersion=202\n\n[MainWindow]\nMenuBar=Disabled\n\n[UiSettings]\nColorScheme=Veyra\n",
                encoding="utf-8",
            )

            with patch.dict(
                os.environ,
                {
                    "HOME": str(tmp_path),
                    "XDG_CONFIG_HOME": str(cfg_dir),
                    "XDG_DATA_HOME": str(tmp_path / ".local" / "share"),
                },
            ):
                kcolorscheme.apply(str(tmp_path), SAMPLE_COLORS)

            cleaned_dolphin = dolphinrc.read_text(encoding="utf-8")
            self.assertIn("[General]", cleaned_dolphin)
            self.assertIn("Version=202", cleaned_dolphin)
            self.assertIn("[MainWindow]", cleaned_dolphin)
            self.assertIn("MenuBar=Disabled", cleaned_dolphin)
            self.assertNotIn("ColorScheme=", cleaned_dolphin)
            self.assertNotIn("[UiSettings]", cleaned_dolphin)

            for kded_name in ("kded6rc", "kded5rc"):
                kded_text = (cfg_dir / kded_name).read_text(encoding="utf-8")
                self.assertIn("[Module-gtkconfig]", kded_text)
                self.assertIn("autoload=false", kded_text)

            kdeglobals_text = (cfg_dir / "kdeglobals").read_text(encoding="utf-8")
            self.assertIn("ColorSchemeHash=", kdeglobals_text)
            self.assertIn("ColorScheme=Veyra", kdeglobals_text)
            self.assertIn("AccentColor=255,255,255", kdeglobals_text)
            self.assertIn("[KDE]", kdeglobals_text)
            self.assertRegex(kdeglobals_text, r"(?m)^widgetStyle=.+$")
            self.assertIn("[Icons]", kdeglobals_text)
            self.assertIn("Theme=Papirus-Dark", kdeglobals_text)

    def test_gtk4_gio_module_live_reloads_realized_widget(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            mod_dir = tmp_path / "giomods"
            cfg_dir = tmp_path / "cfg"
            gtk4_dir = cfg_dir / "gtk-4.0"
            gtk4_dir.mkdir(parents=True)
            (gtk4_dir / "veyra.css").write_text(
                "window, button, label { color: #ff2233; }\n", encoding="utf-8"
            )
            so_path = ensure_built(mod_dir)
            self.assertIsNotNone(so_path)
            self.assertTrue(so_path.is_file())

            child_code = """
import os, gi
gi.require_version('Gtk', '4.0')
from gi.repository import Gtk, GLib

win = Gtk.Window()
btn = Gtk.Button(label="x")
win.set_child(btn)
win.realize()
btn.realize()
loop = GLib.MainLoop()
GLib.timeout_add(150, loop.quit)
loop.run()
initial = btn.get_color().to_string()
cfg = os.environ["XDG_CONFIG_HOME"]
with open(f"{cfg}/gtk-4.0/.tmp", "w") as f:
    f.write("window, button, label { color: #12ab34; }\\n")
os.replace(f"{cfg}/gtk-4.0/.tmp", f"{cfg}/gtk-4.0/veyra.css")
GLib.timeout_add(150, loop.quit)
loop.run()
after = btn.get_color().to_string()
print(f"{initial}|{after}")
"""
            env = {
                **os.environ,
                "XDG_CONFIG_HOME": str(cfg_dir),
                "GIO_EXTRA_MODULES": str(mod_dir),
                "GDK_BACKEND": "wayland",
            }
            res = subprocess.run(
                [sys.executable, "-c", child_code],
                env=env,
                capture_output=True,
                text=True,
                check=False,
                timeout=10,
            )
            self.assertEqual(res.returncode, 0, res.stderr)
            self.assertEqual(res.stdout.strip().splitlines()[-1], "rgb(255,34,51)|rgb(18,171,52)")

    def test_gtk_applier_cleans_kded_imports_and_writes_reload_files(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            cfg_dir = tmp_path / ".config"
            data_dir = tmp_path / ".local" / "share"
            gtk4_dir = cfg_dir / "gtk-4.0"
            gtk4_dir.mkdir(parents=True)
            (gtk4_dir / "gtk.css").write_text(
                '@import url("veyra.css");\n@import \'colors.css\';\n',
                encoding="utf-8",
            )

            with patch.dict(
                os.environ,
                {
                    "HOME": str(tmp_path),
                    "XDG_CONFIG_HOME": str(cfg_dir),
                    "XDG_DATA_HOME": str(data_dir),
                },
            ):
                gtk.apply(str(tmp_path), SAMPLE_COLORS)

            gtk4_css = (gtk4_dir / "gtk.css").read_text(encoding="utf-8")
            self.assertNotIn("@import 'colors.css';", gtk4_css)
            self.assertIn("/* veyra-palette:", gtk4_css)
            self.assertIn('@import url("veyra.css");', gtk4_css)

            gtk3_colors = (cfg_dir / "gtk-3.0" / "colors.css").read_text(encoding="utf-8")
            self.assertIn("Veyra GTK3", gtk3_colors)
            self.assertTrue((cfg_dir / "gtk-4.0" / "colors.css").is_file())

            for slot in ("Veyra-A", "Veyra-B"):
                self.assertTrue((data_dir / "themes" / slot / "gtk-3.0" / "gtk.css").is_file())
                self.assertTrue((data_dir / "themes" / slot / "gtk-4.0" / "gtk.css").is_file())

    def test_matugen_scheme_aliases_and_disk_cache(self):
        self.assertEqual(matugen_palette.resolve_scheme_type("#65bfcc", "auto"), "scheme-fidelity")
        self.assertEqual(matugen_palette.resolve_scheme_type("#65bfcc", "tonal-spot"), "scheme-tonal-spot")
        self.assertEqual(matugen_palette.resolve_scheme_type("#65bfcc", "scheme-vibrant"), "scheme-vibrant")
        self.assertEqual(matugen_palette.resolve_scheme_type("#65bfcc", "invalid-scheme"), "scheme-fidelity")

        # Verify Matugen 4.x nested {"color": "#hex"} and 3.x string payloads both parse.
        v4_dark, v4_light = matugen_palette._parse_matugen_json({
            "colors": {
                "primary": {"dark": {"color": "#ffb2b7"}, "light": {"color": "#9c404b"}},
                "surface": {"dark": "#140c0c", "light": "#fff8f7"},
            }
        })
        self.assertEqual(v4_dark, {"m3_primary": "#ffb2b7", "m3_surface": "#140c0c"})
        self.assertEqual(v4_light, {"m3_primary": "#9c404b", "m3_surface": "#fff8f7"})

        with tempfile.TemporaryDirectory() as tmp:
            fake_palette = {"m3_primary": "#123456", "m3_surface": "#0a0b0c"}
            with patch.object(matugen_palette, "_invoke_matugen", return_value=fake_palette) as mocked:
                matugen_palette._MEM_CACHE.clear()
                matugen_palette._DISK_LOADED_PATH = None
                first = matugen_palette.generate("#65bfcc", True, scheme_type="vibrant", home=tmp)
                second = matugen_palette.generate("#65bfcc", True, scheme_type="scheme-vibrant", home=tmp)
                self.assertEqual(first, fake_palette)
                self.assertEqual(second, fake_palette)
                self.assertEqual(mocked.call_count, 1)

                # Clear memory cache to verify disk cache persistence.
                matugen_palette._MEM_CACHE.clear()
                matugen_palette._DISK_LOADED_PATH = None
                third = matugen_palette.generate("#65bfcc", True, scheme_type="vibrant", home=tmp)
                self.assertEqual(third, fake_palette)
                self.assertEqual(mocked.call_count, 1)

    def test_custom_template_blocks_and_dark_light_polarity(self):
        colors = dict(SAMPLE_COLORS)
        colors["_m3_dark"] = {"m3_surface": "#101415", "m3_primary": "#85d1ec"}
        colors["_m3_light"] = {"m3_surface": "#f7fafc", "m3_primary": "#00677e"}
        colors["m3_surface"] = "#101415"
        colors["m3_primary"] = "#85d1ec"

        tpl = (
            '<* if mode == "dark" *>DARK<* else *>LIGHT<* endif *>|'
            "{{colors.surface.dark.hex}}|{{colors.surface.light.hex}}|"
            "<* for name, value in colors *><* if mode == 'dark' *>{{name}}={{value.default.hex}}; <* endif *><* endfor *>"
        )
        rendered = custom_template_manager.render_text(tpl, colors)
        self.assertTrue(rendered.startswith("DARK|#101415|#f7fafc|"))
        self.assertIn("primary=#85d1ec;", rendered)
        self.assertIn("surface=#101415;", rendered)

        colors["is_dark"] = False
        rendered_light = custom_template_manager.render_text('<* if mode == "dark" *>DARK<* else *>LIGHT<* endif *>', colors)
        self.assertEqual(rendered_light, "LIGHT")


if __name__ == "__main__":
    unittest.main()
