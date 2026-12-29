import json
import os
import subprocess
import sys
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
THEME_DIR = ROOT / "Scripts" / "theme"
if str(THEME_DIR) not in sys.path:
    sys.path.insert(0, str(THEME_DIR))

from gio_gtk4_reload.build import ensure_built
from color_utils import contrast_ratio
from core import io_utils, post_actions, status_report
import custom_template_manager
import generate_theme
import matugen_palette
from theme_appliers import antigravity_plugin, gtk, kcolorscheme, sddm_stage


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
            try:
                so_path = ensure_built(mod_dir)
            except RuntimeError as exc:
                if "pkg-config" in str(exc):
                    self.skipTest(f"GTK4/GIO build deps unavailable: {exc}")
                raise
            if so_path is None:
                self.skipTest("GTK4/GIO module build skipped (compiler or GTK4/GIO dev headers unavailable)")
            self.assertTrue(so_path.is_file())

            if not os.environ.get("WAYLAND_DISPLAY"):
                self.skipTest("No active WAYLAND_DISPLAY for realized GTK4 widget test")

            child_code = """
import os, sys
try:
    import gi
    gi.require_version('Gtk', '4.0')
    from gi.repository import Gtk, GLib
except (ImportError, ValueError) as exc:
    sys.stderr.write(f"GTK4 runtime unavailable: {exc}\\n")
    raise SystemExit(77)

if not Gtk.init_check():
    sys.stderr.write("Gtk.init_check() failed\\n")
    raise SystemExit(77)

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
            if res.returncode == 77:
                self.skipTest(res.stderr.strip() or "GTK4 runtime unavailable")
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
            self.assertIn("window.popup, .background.popup { background-color: transparent; }", gtk3_colors)
            self.assertTrue((cfg_dir / "gtk-4.0" / "colors.css").is_file())

            gtk4_veyra = (gtk4_dir / "veyra.css").read_text(encoding="utf-8")
            self.assertIn(
                "popover, popover.background, popover.menu, dialog-host > dialog.background { background-color: transparent; }",
                gtk4_veyra,
            )
            self.assertIn("popover:not(.osd) > contents, popover:not(.osd) > arrow, menu, .menu:not(popover) {", gtk4_veyra)
            self.assertNotIn("popover, popover > contents, popover.background, menu, .menu {", gtk4_veyra)
            self.assertIn("window:not(.popup), .background:not(popover):not(tooltip):not(.popup):not(dialog) {", gtk4_veyra)

            for slot in ("Veyra-A", "Veyra-B"):
                self.assertTrue((data_dir / "themes" / slot / "gtk-3.0" / "gtk.css").is_file())
                self.assertTrue((data_dir / "themes" / slot / "gtk-4.0" / "gtk.css").is_file())

    def test_gtk_applier_pixel_mode_uses_live_palette_and_generates_svgs(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            cfg_dir = tmp_path / ".config"
            data_dir = tmp_path / ".local" / "share"
            state_dir = tmp_path / ".local" / "state"
            prefs_dir = state_dir / "veyra"
            prefs_dir.mkdir(parents=True)
            (prefs_dir / "settings_prefs.json").write_text(
                json.dumps({"pixelModeEnabled": True}),
                encoding="utf-8",
            )

            colors = dict(SAMPLE_COLORS, accent="#89b4fa", m3_primary="#89b4fa")
            with patch.dict(
                os.environ,
                {
                    "HOME": str(tmp_path),
                    "XDG_CONFIG_HOME": str(cfg_dir),
                    "XDG_DATA_HOME": str(data_dir),
                    "XDG_STATE_HOME": str(state_dir),
                },
            ):
                gtk.apply(str(tmp_path), colors)

            expected_svgs = (
                "checkbox-unchecked.svg",
                "checkbox-checked.svg",
                "checkbox-mixed.svg",
                "radio-unchecked.svg",
                "radio-checked.svg",
                "frame-stepped.svg",
            )

            for rel in ("gtk-3.0/veyra.css", "gtk-4.0/veyra.css"):
                css = (cfg_dir / rel).read_text(encoding="utf-8")
                self.assertIn("Pixel Mode", css)
                self.assertIn("@define-color accent_color #89b4fa;", css)
                self.assertIn("button.suggested-action", css)
                self.assertIn('url("assets/checkbox-checked.svg")', css)

            for slot in ("Veyra-A", "Veyra-B"):
                slot_dir = data_dir / "themes" / slot
                self.assertIn("#89b4fa", (slot_dir / "gtk-3.0" / "gtk.css").read_text(encoding="utf-8"))
                self.assertIn("#89b4fa", (slot_dir / "gtk-4.0" / "gtk.css").read_text(encoding="utf-8"))
                self.assertIn("Pixel Mode", (slot_dir / "gtk-4.0" / "gtk.css").read_text(encoding="utf-8"))

            for assets_dir in (
                cfg_dir / "gtk-3.0" / "assets",
                cfg_dir / "gtk-4.0" / "assets",
                data_dir / "themes" / "Veyra-A" / "gtk-4.0" / "assets",
                data_dir / "themes" / "Veyra-B" / "gtk-4.0" / "assets",
            ):
                for name in expected_svgs:
                    svg_path = assets_dir / name
                    self.assertTrue(svg_path.is_file(), f"Missing {svg_path}")
                    ET.fromstring(svg_path.read_text(encoding="utf-8"))

    def test_gtk_applier_strips_colorreload_module_from_settings_and_xsettings(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            cfg_dir = tmp_path / ".config"
            data_dir = tmp_path / ".local" / "share"
            gtk3_dir = cfg_dir / "gtk-3.0"
            xsettings_dir = cfg_dir / "xsettingsd"
            gtk3_dir.mkdir(parents=True)
            xsettings_dir.mkdir(parents=True)
            settings_ini = gtk3_dir / "settings.ini"
            xsettings_conf = xsettings_dir / "xsettingsd.conf"

            env = {
                "HOME": str(tmp_path),
                "XDG_CONFIG_HOME": str(cfg_dir),
                "XDG_DATA_HOME": str(data_dir),
            }

            # Single colorreload-gtk-module entry is removed cleanly; new xsettingsd.conf omits it.
            settings_ini.write_text(
                "[Settings]\ngtk-modules=colorreload-gtk-module\ngtk-font-name=Geist 11\n",
                encoding="utf-8",
            )
            with patch.dict(os.environ, env):
                gtk.apply(str(tmp_path), SAMPLE_COLORS)

            ini_text = settings_ini.read_text(encoding="utf-8")
            self.assertNotIn("colorreload-gtk-module", ini_text)
            self.assertNotIn("gtk-modules=", ini_text)
            self.assertIn("gtk-font-name=Geist 11", ini_text)
            self.assertNotIn("colorreload-gtk-module", xsettings_conf.read_text(encoding="utf-8"))

            # Other modules in settings.ini and xsettingsd.conf are preserved.
            settings_ini.write_text(
                "[Settings]\ngtk-modules=colorreload-gtk-module:canberra-gtk-module\n",
                encoding="utf-8",
            )
            xsettings_conf.write_text(
                'Net/ThemeName "Veyra-A"\nGtk/Modules "colorreload-gtk-module:window-decorations-gtk-module"\n',
                encoding="utf-8",
            )
            with patch.dict(os.environ, env):
                gtk.apply(str(tmp_path), SAMPLE_COLORS)

            ini_text = settings_ini.read_text(encoding="utf-8")
            self.assertIn("gtk-modules=canberra-gtk-module", ini_text)
            self.assertNotIn("colorreload-gtk-module", ini_text)
            xs_text = xsettings_conf.read_text(encoding="utf-8")
            self.assertIn('Gtk/Modules "window-decorations-gtk-module"', xs_text)
            self.assertNotIn("colorreload-gtk-module", xs_text)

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
            expected_tinted = matugen_palette.tint_dark_surfaces(
                fake_palette,
                "scheme-vibrant",
                0.0,
                matugen_palette.DEFAULT_SURFACE_TINT,
            )
            with patch.object(matugen_palette, "_invoke_matugen", return_value=fake_palette) as mocked:
                matugen_palette._MEM_CACHE.clear()
                matugen_palette._DISK_LOADED_PATH = None
                first = matugen_palette.generate(
                    "#65bfcc", True, scheme_type="vibrant", home=tmp, surface_tint=0.0
                )
                second = matugen_palette.generate(
                    "#65bfcc", True, scheme_type="scheme-vibrant", home=tmp, surface_tint=0.0
                )
                self.assertEqual(first, fake_palette)
                self.assertEqual(second, fake_palette)
                self.assertEqual(mocked.call_count, 1)

                # Clear memory cache to verify disk cache persistence and OKLab surface tinting.
                matugen_palette._MEM_CACHE.clear()
                matugen_palette._DISK_LOADED_PATH = None
                third = matugen_palette.generate(
                    "#65bfcc", True, scheme_type="vibrant", home=tmp, surface_tint=0.0
                )
                tinted = matugen_palette.generate(
                    "#65bfcc", True, scheme_type="vibrant", home=tmp
                )
                self.assertEqual(third, fake_palette)
                self.assertEqual(tinted, expected_tinted)
                self.assertNotEqual(tinted["m3_surface"], fake_palette["m3_surface"])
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

    def test_core_io_status_report_and_json_merge(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            cfg = tmp_path / "config.json"
            cfg.write_text('{"userSettings": {"themeMode": "THEME_MODE_DARK", "customThemeSeedsDark": {"primary": "#111111"}}, "other": true}\n', encoding="utf-8")
            src = b'{"userSettings": {"customThemeSeedsDark": {"primary": "#85d1ec"}, "customThemeSeedsLight": {"primary": "#00677e"}}}'
            updated, init_new = post_actions.run_json_merge(
                src, cfg, section_key="userSettings", merge_keys=("customThemeSeedsDark", "customThemeSeedsLight")
            )
            self.assertTrue(updated)
            self.assertFalse(init_new)
            self.assertTrue((tmp_path / "config.json.veyra-backup").is_file())
            merged = io_utils.read_json_dict(cfg)
            self.assertEqual(merged["other"], True)
            self.assertEqual(merged["userSettings"]["themeMode"], "THEME_MODE_DARK")
            self.assertEqual(merged["userSettings"]["customThemeSeedsDark"]["primary"], "#85d1ec")

            # Second identical merge should be a no-op.
            updated2, _ = post_actions.run_json_merge(
                src, cfg, section_key="userSettings", merge_keys=("customThemeSeedsDark", "customThemeSeedsLight")
            )
            self.assertFalse(updated2)

            # StatusReport writes valid JSON summary.
            rep = status_report.StatusReport(tmp_path)
            rep.record("applier", "GTK", "ok", "", 12.3)
            rep.record("custom", "Foot", "unchanged", "0 updated")
            rep.record("app", "Steam", "failed", "offline")
            out_path = rep.save()
            self.assertIsNotNone(out_path)
            saved = io_utils.read_json_dict(out_path)
            self.assertEqual(saved["summary"]["ok"], 1)
            self.assertEqual(saved["summary"]["unchanged"], 1)
            self.assertEqual(saved["summary"]["failed"], 1)

    def test_sddm_stage_and_wallpaper_extraction_cache(self):
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            stage_dir = tmp_path / ".local/share/veyra/sddm-theme"
            stage_dir.mkdir(parents=True)
            (stage_dir / "Main.qml").write_text("// stub\n", encoding="utf-8")
            with patch.dict(os.environ, {"HOME": str(tmp_path), "XDG_DATA_HOME": str(tmp_path / ".local/share"), "XDG_STATE_HOME": str(tmp_path / ".local/state"), "XDG_CACHE_HOME": str(tmp_path / ".cache")}):
                self.assertTrue(sddm_stage.apply(str(tmp_path), SAMPLE_COLORS))
                conf = (stage_dir / "theme.conf").read_text(encoding="utf-8")
                self.assertIn("accent=#f2f2f2", conf)
                self.assertIn("accentComplementary=#d4d4d4", conf)
                # Identical re-run returns False (unchanged).
                self.assertFalse(sddm_stage.apply(str(tmp_path), SAMPLE_COLORS))

                # Wallpaper extraction cache hit + invalidation on file change.
                wp = tmp_path / "wall.png"
                wp.write_bytes(b"fake-image-v1")
                key, hit = generate_theme._load_cached_extraction(str(wp))
                self.assertIsNotNone(key)
                self.assertIsNone(hit)
                generate_theme._save_cached_extraction(key, True, {"bg": "#000000"}, {"bg": "#ffffff"})
                _key2, hit2 = generate_theme._load_cached_extraction(str(wp))
                self.assertIsNotNone(hit2)
                self.assertEqual(hit2["dark"]["bg"], "#000000")
                wp.write_bytes(b"fake-image-v2-longer")
                _key3, hit3 = generate_theme._load_cached_extraction(str(wp))
                self.assertIsNone(hit3)

    def test_antigravity_plugin_applier_syncs_dark_light_palettes_and_svgs(self):
        dynamic_colors = dict(SAMPLE_COLORS)
        dynamic_colors.update({
            "bg": "#0c0809",
            "opaqueBg": "#0c0809",
            "fg": "#f4eff1",
            "accent": "#ff3272",
            "accentComplementary": "#ff8b31",
            "_m3_dark": {
                "m3_surface": "#1a0e12",
                "m3_surface_container": "#26171c",
                "m3_on_surface": "#f4dfe5",
                "m3_primary": "#ffb2c2",
                "m3_tertiary": "#ffb987",
            },
            "_m3_light": {
                "m3_surface": "#fff8f8",
                "m3_surface_container": "#f7ebee",
                "m3_on_surface": "#28171c",
                "m3_primary": "#b8004a",
                "m3_tertiary": "#8c4a0e",
            },
        })

        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            # Safe no-op when plugin is not installed.
            self.assertFalse(antigravity_plugin.apply(tmp_path, dynamic_colors))

            plugin_dir = tmp_path / ".gemini" / "config" / "plugins" / "veyra-pixel"
            tpl_dir = plugin_dir / "templates"
            tpl_dir.mkdir(parents=True)
            (plugin_dir / "plugin.json").write_text('{"name": "veyra-pixel"}\n', encoding="utf-8")
            (tpl_dir / "winter-dusk-home.svg").write_text(
                '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16">'
                '<rect x="0" y="0" width="16" height="16" fill="{{bg}}"/>'
                '<rect x="1" y="1" width="2" height="2" fill="{{lantern}}"/>'
                '</svg>\n',
                encoding="utf-8",
            )
            (tpl_dir / "overcast-morning-home.svg").write_text(
                '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 16 16">'
                '<rect x="0" y="0" width="16" height="16" fill="{{bg}}"/>'
                '<rect x="1" y="1" width="2" height="2" fill="{{lantern_mid}}"/>'
                '</svg>\n',
                encoding="utf-8",
            )

            self.assertTrue(antigravity_plugin.apply(tmp_path, dynamic_colors))
            # Identical re-run is a no-op.
            self.assertFalse(antigravity_plugin.apply(tmp_path, dynamic_colors))

            for mode_name in ("dark", "light"):
                theme_path = plugin_dir / "themes" / f"veyra-pixel-{mode_name}.json"
                raw = theme_path.read_text(encoding="utf-8")
                self.assertNotIn("#000000", raw.lower())
                self.assertNotIn("#ffffff", raw.lower())
                data = json.loads(raw)
                self.assertEqual(data["label"], "Veyra Pixel")
                self.assertEqual(data["mode"], mode_name)
                seeds = data["seeds"]
                bg, card = seeds["background"], seeds["card"]
                self.assertGreaterEqual(contrast_ratio(seeds["foreground"], bg), 4.5)
                self.assertGreaterEqual(contrast_ratio(seeds["foreground"], card), 4.5)
                self.assertGreaterEqual(contrast_ratio(seeds["primaryForeground"], seeds["primary"]), 4.5)
                for key in ("codeForeground", "link", "success", "warning", "error"):
                    self.assertGreaterEqual(contrast_ratio(seeds[key], bg), 4.5, f"{mode_name}.{key}/bg")
                    self.assertGreaterEqual(contrast_ratio(seeds[key], card), 4.5, f"{mode_name}.{key}/card")
                for key, val in data["syntax"].items():
                    self.assertGreaterEqual(contrast_ratio(val, bg), 4.5, f"{mode_name}.syntax.{key}/bg")
                    self.assertGreaterEqual(contrast_ratio(val, card), 4.5, f"{mode_name}.syntax.{key}/card")

            for svg_name in ("winter-dusk-home.svg", "overcast-morning-home.svg"):
                rendered = (plugin_dir / "assets" / svg_name).read_text(encoding="utf-8")
                self.assertNotIn("{{", rendered)
                ET.fromstring(rendered)


if __name__ == "__main__":
    unittest.main()
