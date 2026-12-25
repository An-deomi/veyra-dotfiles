import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
THEME_DIR = ROOT / "Scripts" / "theme"
SYSTEM_DIR = ROOT / "Scripts" / "system"
for p in (THEME_DIR, SYSTEM_DIR):
    if str(p) not in sys.path:
        sys.path.insert(0, str(p))

import app_theme_manager
import custom_template_manager
import plugin_catalog
import scan_plugins
import template_engine

PALETTE = {
    "bg": "#111318",
    "opaqueBg": "#111318",
    "fg": "#e6e9ef",
    "overlayBase": "#cfd6e6",
    "bgSecondary": "#1c2029",
    "bgTertiary": "#242936",
    "bgAccent": "#2d3548",
    "bgAccentComplementary": "#3a2d40",
    "muted": "#8c95a6",
    "border": "#313847",
    "accent": "#7aa2f7",
    "accentComplementary": "#f7768e",
    "shadow": "#000000",
    "is_dark": True,
    "m3_primary": "#7aa2f7",
    "m3_on_primary": "#10141c",
    "m3_primary_container": "#2d3548",
    "m3_on_primary_container": "#dce6ff",
    "m3_inverse_primary": "#3d59a1",
    "m3_secondary": "#f7768e",
    "m3_secondary_container": "#3a2d40",
    "m3_on_secondary": "#1d1014",
    "m3_on_secondary_container": "#ffd9e0",
    "m3_tertiary": "#9ece6a",
    "m3_tertiary_container": "#283620",
    "m3_on_tertiary": "#11180d",
    "m3_on_tertiary_container": "#dcf5c4",
    "m3_background": "#111318",
    "m3_on_background": "#e6e9ef",
    "m3_surface": "#111318",
    "m3_surface_variant": "#1c2029",
    "m3_surface_bright": "#2c313f",
    "m3_surface_dim": "#0d0f14",
    "m3_surface_container_lowest": "#0b0d12",
    "m3_surface_container_low": "#171a22",
    "m3_surface_container": "#1c2029",
    "m3_surface_container_high": "#242936",
    "m3_surface_container_highest": "#2c3242",
    "m3_on_surface": "#e6e9ef",
    "m3_on_surface_variant": "#8c95a6",
    "m3_outline": "#565f73",
    "m3_outline_variant": "#313847",
    "m3_error": "#f7768e",
    "m3_on_error": "#1d1014",
    "m3_error_container": "#4a1f28",
    "m3_on_error_container": "#ffd9e0",
}


class TemplateEngineAndPluginsTests(unittest.TestCase):
    def test_builtin_manifests_migrated_cleanly(self):
        self.assertFalse((THEME_DIR / "app_templates").exists())
        builtins = template_engine.discover_templates(home=Path("/tmp/veyra-nonexistent-home"), only_source="builtin")
        ids = {t["id"] for t in builtins}
        self.assertEqual(
            ids,
            {"zen-browser", "spicetify", "heroiclauncher", "papirus-icons", "telegram", "vscodium", "steam"},
        )
        for tpl in builtins:
            self.assertTrue(tpl["builtin"])
            self.assertEqual(tpl["source"], "builtin")
            self.assertTrue(tpl["settingKey"])
            for out in tpl["outputs"]:
                src = (tpl["sourceDir"] / out["source"]).resolve()
                self.assertTrue(src.is_file(), f"Missing template source {src}")

    def test_replace_mode_backup_and_restore(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / ".config/myapp/theme.conf"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("original=true\n", encoding="utf-8")

            tpl_dir = home / ".local/share/veyra/templates/myapp"
            tpl_dir.mkdir(parents=True, exist_ok=True)
            (tpl_dir / "theme.conf").write_text("accent={{primary}}\nsurface={{surface.hex_stripped}}\n", encoding="utf-8")
            (tpl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "myapp",
                    "name": "My App",
                    "category": "misc",
                    "description": "Test replace mode",
                    "enabledByDefault": True,
                    "mappings": {"primary": "accent", "surface": "opaqueBg"},
                    "outputs": [
                        {"source": "theme.conf", "target": "$XDG_CONFIG_HOME/myapp/theme.conf", "mode": "replace"}
                    ],
                }),
                encoding="utf-8",
            )

            with patch.dict("os.environ", {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"), "XDG_CACHE_HOME": str(home / ".cache")}, clear=False):
                results = template_engine.apply_all(home, PALETTE)
                self.assertEqual(results["myapp"][0], "ok")
                self.assertEqual(target.read_text(encoding="utf-8"), "accent=#7aa2f7\nsurface=111318\n")

                msg = template_engine.restore_template("myapp", home=home)
                self.assertIn("Restored", msg)
                self.assertEqual(target.read_text(encoding="utf-8"), "original=true\n")

    def test_block_mode_preserves_user_lines_and_strips_cleanly(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / ".config/demo/app.ini"
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text("[general]\nfont=Inter\n\n# tail comment\n", encoding="utf-8")

            tpl_dir = home / ".local/share/veyra/templates/demo-block"
            tpl_dir.mkdir(parents=True, exist_ok=True)
            (tpl_dir / "snippet.ini").write_text("primary={{primary}}\ntext={{text | darken(10)}}\n", encoding="utf-8")
            (tpl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "demo-block",
                    "name": "Demo Block",
                    "enabledByDefault": True,
                    "mappings": {"primary": "accent", "text": "fg"},
                    "outputs": [
                        {
                            "source": "snippet.ini",
                            "target": "$XDG_CONFIG_HOME/demo/app.ini",
                            "mode": "block",
                            "beginMarker": "# >>> VEYRA DEMO BEGIN",
                            "endMarker": "# <<< VEYRA DEMO END",
                        }
                    ],
                }),
                encoding="utf-8",
            )

            with patch.dict("os.environ", {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"), "XDG_CACHE_HOME": str(home / ".cache")}, clear=False):
                template_engine.apply_all(home, PALETTE)
                first = target.read_text(encoding="utf-8")
                self.assertIn("font=Inter", first)
                self.assertIn("# tail comment", first)
                self.assertIn("# >>> VEYRA DEMO BEGIN\nprimary=#7aa2f7", first)

                # Update mapping override and re-apply; marker block updates in place once.
                template_engine.set_override("demo-block", "primary", "accentComplementary", home=home)
                template_engine.apply_all(home, PALETTE, template_id="demo-block", force=True)
                updated = target.read_text(encoding="utf-8")
                self.assertEqual(updated.count("# >>> VEYRA DEMO BEGIN"), 1)
                self.assertIn("primary=#f7768e", updated)
                self.assertIn("font=Inter", updated)
                self.assertIn("# tail comment", updated)

                # Restore removes only the marked block.
                template_engine.restore_template("demo-block", home=home)
                restored = target.read_text(encoding="utf-8")
                self.assertNotIn("# >>> VEYRA DEMO BEGIN", restored)
                self.assertIn("font=Inter", restored)
                self.assertIn("# tail comment", restored)

    def test_user_color_mapping_overrides_and_reset(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            target = home / ".config/override-test/colors.txt"
            tpl_dir = home / ".local/share/veyra/templates/override-app"
            tpl_dir.mkdir(parents=True, exist_ok=True)
            (tpl_dir / "colors.txt").write_text(
                "slot={{primary}}\nmatugen={{colors.primary.default.hex}}\ncomplementary={{secondary.hex_stripped}}\n",
                encoding="utf-8",
            )
            (tpl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "override-app",
                    "name": "Override App",
                    "enabledByDefault": True,
                    "mappings": {"primary": "primary", "secondary": "secondary"},
                    "outputs": [{"source": "colors.txt", "target": "$XDG_CONFIG_HOME/override-test/colors.txt"}],
                }),
                encoding="utf-8",
            )

            with patch.dict("os.environ", {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"), "XDG_CACHE_HOME": str(home / ".cache")}, clear=False):
                template_engine.set_override("override-app", "primary", "tertiary", home=home)
                template_engine.set_override("override-app", "secondary", "accent", home=home)
                ov_file = home / ".local/state/veyra/template_overrides.json"
                self.assertTrue(ov_file.is_file())
                self.assertEqual(json.loads(ov_file.read_text(encoding="utf-8"))["override-app"]["primary"], "tertiary")

                template_engine.apply_all(home, PALETTE)
                rendered = target.read_text(encoding="utf-8")
                self.assertIn("slot=#9ece6a", rendered)
                self.assertIn("matugen=#9ece6a", rendered)
                self.assertIn("complementary=7aa2f7", rendered)

                template_engine.reset_overrides("override-app", home=home)
                template_engine.apply_all(home, PALETTE)
                reset_rendered = target.read_text(encoding="utf-8")
                self.assertIn("slot=#7aa2f7", reset_rendered)
                self.assertIn("complementary=f7768e", reset_rendered)

    def test_community_and_legacy_discovery_and_wrappers(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            # Legacy template under custom_templates/<id>/
            legacy_dir = home / ".local/share/veyra/custom_templates/legacy-widget"
            (legacy_dir / "source").mkdir(parents=True, exist_ok=True)
            (legacy_dir / "source/in.css").write_text("color: {{colors.primary.default.hex}};\n", encoding="utf-8")
            (legacy_dir / "template.json").write_text(
                json.dumps({
                    "id": "legacy-widget",
                    "name": "Legacy Widget",
                    "default_enabled": True,
                    "entries": [
                        {
                            "name": "main",
                            "input_paths": {"default": "in.css"},
                            "output_paths": ["$XDG_CONFIG_HOME/legacy-widget/out.css"],
                        }
                    ],
                }),
                encoding="utf-8",
            )

            # Community template under templates/<id>/ with disallowed applyScript stripped
            comm_dir = home / ".local/share/veyra/templates/heroiclauncher"
            comm_dir.mkdir(parents=True, exist_ok=True)
            (comm_dir / "custom.css").write_text("/* community override */\nbody { color: {{primary}}; }\n", encoding="utf-8")
            (comm_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "heroiclauncher",
                    "name": "Heroic Community Override",
                    "enabledByDefault": False,
                    "mappings": {"primary": "accent"},
                    "applyScript": "builtin:steam",
                    "outputs": [{"source": "custom.css", "target": "$XDG_CONFIG_HOME/heroic-community/out.css"}],
                }),
                encoding="utf-8",
            )

            with patch.dict("os.environ", {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config"), "XDG_DATA_HOME": str(home / ".local/share"), "XDG_STATE_HOME": str(home / ".local/state"), "XDG_CACHE_HOME": str(home / ".cache")}, clear=False):
                listed = {item["id"]: item for item in template_engine.list_templates(home=home)}
                self.assertIn("legacy-widget", listed)
                self.assertEqual(listed["legacy-widget"]["format"], "legacy")
                self.assertFalse(listed["legacy-widget"]["builtin"])

                # Community manifest wins over built-in ID collision and strips applyScript.
                heroic_tpl = template_engine.get_template("heroiclauncher", home=home)
                self.assertEqual(heroic_tpl["source"], "community")
                self.assertIsNone(heroic_tpl["applyScript"])

                # Legacy wrapper compatibility
                custom_template_manager._bind_home(home)
                self.assertEqual(custom_template_manager.render_text("{{colors.primary.default.hex}}", PALETTE), "#7aa2f7")
                custom_list = {item["id"] for item in custom_template_manager.list_templates()}
                self.assertIn("legacy-widget", custom_list)
                self.assertNotIn("zen-browser", custom_list)

                custom_template_manager.apply_enabled(home, PALETTE)
                self.assertEqual((home / ".config/legacy-widget/out.css").read_text(encoding="utf-8"), "color: #7aa2f7;\n")
                app_theme_manager.apply(home, PALETTE)

    def test_scan_plugins_slots_and_safety(self):
        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "veyra"
            empty_scan = scan_plugins.scan_extensions(data_dir=data_dir)
            self.assertEqual(empty_scan["wings"], [])
            self.assertEqual(empty_scan["desktop"], [])
            self.assertEqual(empty_scan["templates"], [])
            self.assertEqual(empty_scan["themes"], [])
            self.assertEqual(empty_scan["errors"], [])

            wing_dir = data_dir / "plugins/wings/focus-timer"
            wing_dir.mkdir(parents=True)
            (wing_dir / "FocusWing.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (wing_dir / "manifest.json").write_text(
                json.dumps({"id": "focus-timer", "name": "Focus Timer", "icon": "timer", "description": "Wing", "entry": "FocusWing.qml", "defaultSide": "left"}),
                encoding="utf-8",
            )

            desk_dir = data_dir / "plugins/desktop/sticky"
            desk_dir.mkdir(parents=True)
            (desk_dir / "Sticky.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (desk_dir / "manifest.json").write_text(
                json.dumps({"id": "sticky", "name": "Sticky", "icon": "note", "description": "Desktop", "entry": "Sticky.qml", "defaultWidth": 220, "defaultHeight": 160}),
                encoding="utf-8",
            )

            # Unsafe traversal entry should be skipped with an error reported.
            bad_wing = data_dir / "plugins/wings/bad-wing"
            bad_wing.mkdir(parents=True)
            (bad_wing / "manifest.json").write_text(
                json.dumps({"id": "bad-wing", "name": "Bad", "entry": "../../etc/passwd.qml"}),
                encoding="utf-8",
            )

            tpl_dir = data_dir / "templates/neofetch-comm"
            tpl_dir.mkdir(parents=True)
            (tpl_dir / "manifest.json").write_text(
                json.dumps({"id": "neofetch-comm", "name": "Neofetch", "category": "terminal", "description": "Comm", "outputs": []}),
                encoding="utf-8",
            )

            theme_dir = data_dir / "themes/nord-pack"
            (theme_dir / "icons").mkdir(parents=True)
            (theme_dir / "manifest.json").write_text(
                json.dumps({"id": "nord-pack", "name": "Nord Pack", "author": "alice", "mode": "dark", "iconsDir": "icons"}),
                encoding="utf-8",
            )

            result = scan_plugins.scan_extensions(data_dir=data_dir)
            self.assertEqual([w["id"] for w in result["wings"]], ["focus-timer"])
            self.assertEqual(result["wings"][0]["defaultSide"], "left")
            self.assertTrue(result["wings"][0]["entryUrl"].endswith("FocusWing.qml"))
            self.assertEqual([d["id"] for d in result["desktop"]], ["sticky"])
            self.assertEqual(result["desktop"][0]["defaultWidth"], 220)
            self.assertEqual([t["id"] for t in result["templates"]], ["neofetch-comm"])
            self.assertEqual([t["id"] for t in result["themes"]], ["nord-pack"])
            self.assertTrue(any("bad-wing" in err for err in result["errors"]))

    def test_scan_plugins_desktop_entrypoints_defaults_and_safety(self):
        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "veyra"

            # Modern desktop widget using entryPoints.desktopWidget + version + clamping
            vinyl_dir = data_dir / "plugins/desktop/vinyl-player"
            vinyl_dir.mkdir(parents=True)
            (vinyl_dir / "DesktopWidget.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (vinyl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "vinyl-player",
                    "name": "Vinyl Player",
                    "version": "1.2.3",
                    "author": "veyra",
                    "icon": "pixel-music",
                    "description": "Turntable widget",
                    "entryPoints": {"desktopWidget": "DesktopWidget.qml"},
                    "defaultWidth": 264,
                    "defaultHeight": 336,
                    "defaultData": {"showProgress": True},
                }),
                encoding="utf-8",
            )

            # Defaults and clamping when omitted or out of bounds
            clamped_dir = data_dir / "plugins/desktop/clamped-card"
            clamped_dir.mkdir(parents=True)
            (clamped_dir / "DesktopWidget.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (clamped_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "clamped-card",
                    "name": "Clamped Card",
                    "entryPoints": {"desktopWidget": "DesktopWidget.qml"},
                    "defaultWidth": 12,
                    "defaultHeight": 9999,
                }),
                encoding="utf-8",
            )

            default_dir = data_dir / "plugins/desktop/default-card"
            default_dir.mkdir(parents=True)
            (default_dir / "DesktopWidget.qml").write_text("import QtQuick\nItem {}\n", encoding="utf-8")
            (default_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "default-card",
                    "name": "Default Card",
                    "entryPoints": {"desktopWidget": "DesktopWidget.qml"},
                    "defaultWidth": True,
                }),
                encoding="utf-8",
            )

            # Traversal inside entryPoints.desktopWidget must be rejected
            bad_desk = data_dir / "plugins/desktop/bad-desk"
            bad_desk.mkdir(parents=True)
            (bad_desk / "manifest.json").write_text(
                json.dumps({
                    "id": "bad-desk",
                    "name": "Bad Desktop",
                    "entryPoints": {"desktopWidget": "../outside.qml"},
                }),
                encoding="utf-8",
            )

            result = scan_plugins.scan_extensions(data_dir=data_dir)
            by_id = {d["id"]: d for d in result["desktop"]}
            self.assertEqual(set(by_id.keys()), {"vinyl-player", "clamped-card", "default-card"})

            vinyl = by_id["vinyl-player"]
            self.assertEqual(vinyl["version"], "1.2.3")
            self.assertEqual(vinyl["author"], "veyra")
            self.assertEqual(vinyl["entry"], "DesktopWidget.qml")
            self.assertEqual(vinyl["entryPoints"], {"desktopWidget": "DesktopWidget.qml"})
            self.assertTrue(vinyl["entryUrl"].endswith("DesktopWidget.qml"))
            self.assertEqual(vinyl["defaultWidth"], 264)
            self.assertEqual(vinyl["defaultHeight"], 336)
            self.assertEqual(vinyl["defaultData"], {"showProgress": True})

            clamped = by_id["clamped-card"]
            self.assertEqual(clamped["version"], "1.0.0")
            self.assertEqual(clamped["defaultWidth"], 80)
            self.assertEqual(clamped["defaultHeight"], 1600)

            default_item = by_id["default-card"]
            self.assertEqual(default_item["defaultWidth"], 240)
            self.assertEqual(default_item["defaultHeight"], 180)
            self.assertEqual(default_item["defaultData"], {})

            self.assertTrue(any("bad-desk" in err for err in result["errors"]))

    def test_plugin_catalog_path_traversal_and_symlink_rejection(self):
        for bad_id in ("../evil", "Bad_ID", "", "a/b", "foo..bar", ".hidden"):
            with self.assertRaises(ValueError):
                plugin_catalog.validate_plugin_id(bad_id)

        with tempfile.TemporaryDirectory() as tmp:
            base = Path(tmp) / "staging"
            base.mkdir()
            for bad_rel in (
                "../outside.qml",
                "/etc/passwd",
                "sub/../../escape.qml",
                "a\\b.qml",
                "./a.qml",
                "dir//file.qml",
                "dir/",
                "",
            ):
                with self.assertRaises(ValueError):
                    plugin_catalog.validate_relative_path(bad_rel)
                with self.assertRaises(ValueError):
                    plugin_catalog.safe_join_under(base, bad_rel)

            outside = Path(tmp) / "secret.txt"
            outside.write_text("nope", encoding="utf-8")
            (base / "link.qml").symlink_to(outside)
            with self.assertRaises(ValueError):
                plugin_catalog.safe_join_under(base, "link.qml")

            # cmd_install rejects traversal in catalog path or files list
            data_dir = Path(tmp) / "veyra"
            bad_registry = {
                "schemaVersion": 1,
                "plugins": [
                    {
                        "id": "bad-file",
                        "kind": "desktop",
                        "version": "1.0.0",
                        "path": "desktop/bad-file",
                        "files": ["manifest.json", "../escape.qml"],
                    },
                    {
                        "id": "abs-file",
                        "kind": "desktop",
                        "version": "1.0.0",
                        "path": "desktop/abs-file",
                        "files": ["manifest.json", "/etc/passwd"],
                    },
                    {
                        "id": "bad-path",
                        "kind": "desktop",
                        "version": "1.0.0",
                        "path": "../outside",
                        "files": ["manifest.json", "DesktopWidget.qml"],
                    },
                    {
                        "id": "sym-dest",
                        "kind": "desktop",
                        "version": "1.0.0",
                        "path": "desktop/sym-dest",
                        "files": ["manifest.json", "DesktopWidget.qml"],
                    },
                ],
            }

            def fake_fetcher(url, _timeout, _max_bytes):
                if url.endswith("registry.json"):
                    return json.dumps(bad_registry).encode("utf-8")
                return b"unused"

            for pid in ("bad-file", "abs-file", "bad-path"):
                with self.assertRaises(ValueError):
                    plugin_catalog.cmd_install(pid, data_dir=data_dir, fetcher=fake_fetcher)

            plugins_root = data_dir / "plugins" / "desktop"
            plugins_root.mkdir(parents=True, exist_ok=True)
            real_target = Path(tmp) / "real-target"
            real_target.mkdir()
            (plugins_root / "sym-dest").symlink_to(real_target)
            with self.assertRaises(ValueError):
                plugin_catalog.cmd_install("sym-dest", data_dir=data_dir, fetcher=fake_fetcher)
            self.assertEqual(list(real_target.iterdir()), [])
            self.assertEqual([p.name for p in plugins_root.iterdir()], ["sym-dest"])

    def test_plugin_catalog_version_comparison_and_fetch_statuses(self):
        self.assertEqual(plugin_catalog.compare_versions("1.0.0", "1.0.0"), 0)
        self.assertEqual(plugin_catalog.compare_versions("1.2.0", "1.10.0"), -1)
        self.assertEqual(plugin_catalog.compare_versions("2.0.0", "1.9.9"), 1)
        self.assertEqual(plugin_catalog.compare_versions("1.2", "1.2.0"), 0)
        self.assertEqual(plugin_catalog.compare_versions("1.0.0-beta.1", "1.0.0"), -1)
        self.assertEqual(plugin_catalog.classify_plugin_status(None, "1.0.0"), "available")
        self.assertEqual(plugin_catalog.classify_plugin_status("1.0.0", "1.0.0"), "installed")
        self.assertEqual(plugin_catalog.classify_plugin_status("1.0.0", "1.2.0"), "update-available")
        self.assertEqual(plugin_catalog.classify_plugin_status("2.0.0", "1.9.0"), "installed")

        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "veyra"
            for pid, ver in (("same-ver", "1.0.0"), ("old-ver", "1.0.0")):
                d = data_dir / "plugins" / "desktop" / pid
                d.mkdir(parents=True)
                (d / "manifest.json").write_text(json.dumps({"id": pid, "version": ver}), encoding="utf-8")

            registry = {
                "schemaVersion": 1,
                "repo": "An-deomi/veyra-plugins",
                "plugins": [
                    {
                        "id": "same-ver",
                        "kind": "desktop",
                        "name": "Same Version",
                        "version": "1.0.0",
                        "author": "veyra",
                        "description": "Up to date",
                        "icon": "pixel-apps",
                        "path": "desktop/same-ver",
                        "files": ["manifest.json", "DesktopWidget.qml"],
                    },
                    {
                        "id": "old-ver",
                        "kind": "desktop",
                        "name": "Old Version",
                        "version": "1.2.0",
                        "author": "veyra",
                        "description": "Has update",
                        "icon": "pixel-apps",
                        "path": "desktop/old-ver",
                        "files": ["manifest.json", "DesktopWidget.qml"],
                    },
                    {
                        "id": "new-plugin",
                        "kind": "desktop",
                        "name": "New Plugin",
                        "version": "0.5.0",
                        "author": "community",
                        "description": "Not installed",
                        "icon": "pixel-apps",
                        "path": "desktop/new-plugin",
                        "files": ["manifest.json", "DesktopWidget.qml"],
                    },
                ],
            }

            result = plugin_catalog.cmd_fetch(
                data_dir=data_dir,
                fetcher=lambda _url, _t, _m: json.dumps(registry).encode("utf-8"),
            )
            self.assertTrue(result["ok"])
            by_id = {p["id"]: p for p in result["plugins"]}
            self.assertEqual(by_id["same-ver"]["status"], "installed")
            self.assertEqual(by_id["same-ver"]["installedVersion"], "1.0.0")
            self.assertEqual(by_id["old-ver"]["status"], "update-available")
            self.assertEqual(by_id["old-ver"]["installedVersion"], "1.0.0")
            self.assertEqual(by_id["new-plugin"]["status"], "available")
            self.assertEqual(by_id["new-plugin"]["installedVersion"], "")

    def test_plugin_catalog_install_update_and_uninstall(self):
        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "veyra"
            current_ver = {"v": "1.0.0"}

            def fake_fetcher(url, _timeout, _max_bytes):
                if url.endswith("registry.json"):
                    return json.dumps({
                        "schemaVersion": 1,
                        "repo": "An-deomi/veyra-plugins",
                        "plugins": [
                            {
                                "id": "demo-widget",
                                "kind": "desktop",
                                "name": "Demo Widget",
                                "version": current_ver["v"],
                                "path": "desktop/demo-widget",
                                "files": ["manifest.json", "DesktopWidget.qml", "sub/helper.js"],
                            }
                        ],
                    }).encode("utf-8")
                if url.endswith("manifest.json"):
                    return json.dumps({
                        "id": "demo-widget",
                        "name": "Demo Widget",
                        "version": current_ver["v"],
                        "entryPoints": {"desktopWidget": "DesktopWidget.qml"},
                    }).encode("utf-8")
                if url.endswith("DesktopWidget.qml"):
                    return f"import QtQuick\nItem {{ property string ver: \"{current_ver['v']}\" }}\n".encode("utf-8")
                if url.endswith("sub/helper.js"):
                    return f"var VERSION = '{current_ver['v']}';\n".encode("utf-8")
                raise AssertionError(f"Unexpected URL: {url}")

            installed = plugin_catalog.cmd_install("demo-widget", data_dir=data_dir, fetcher=fake_fetcher)
            self.assertTrue(installed["ok"])
            self.assertEqual(installed["version"], "1.0.0")
            self.assertEqual(installed["files"], 3)

            plugins_root = data_dir / "plugins" / "desktop"
            dest = plugins_root / "demo-widget"
            self.assertTrue((dest / "DesktopWidget.qml").is_file())
            self.assertTrue((dest / "sub" / "helper.js").is_file())
            self.assertEqual([p.name for p in plugins_root.iterdir()], ["demo-widget"])

            # Atomic update replaces existing install cleanly
            current_ver["v"] = "1.1.0"
            updated = plugin_catalog.cmd_install("demo-widget", data_dir=data_dir, fetcher=fake_fetcher)
            self.assertTrue(updated["ok"])
            self.assertEqual(updated["version"], "1.1.0")
            self.assertIn('1.1.0', (dest / "DesktopWidget.qml").read_text(encoding="utf-8"))
            self.assertIn('1.1.0', (dest / "sub" / "helper.js").read_text(encoding="utf-8"))
            self.assertEqual([p.name for p in plugins_root.iterdir()], ["demo-widget"])

            # Uninstall removes plugin cleanly; second uninstall is a no-op
            removed = plugin_catalog.cmd_uninstall("demo-widget", data_dir=data_dir)
            self.assertEqual(removed, {"ok": True, "id": "demo-widget", "removed": True})
            self.assertFalse(dest.exists())
            removed_again = plugin_catalog.cmd_uninstall("demo-widget", data_dir=data_dir)
            self.assertEqual(removed_again, {"ok": True, "id": "demo-widget", "removed": False})
            with self.assertRaises(ValueError):
                plugin_catalog.cmd_uninstall("../evil", data_dir=data_dir)

    def test_plugin_catalog_preserves_executable_permissions(self):
        import os
        import stat

        with tempfile.TemporaryDirectory() as tmp:
            data_dir = Path(tmp) / "veyra"
            files_map = {
                "manifest.json": json.dumps({
                    "id": "exec-widget",
                    "name": "Exec Widget",
                    "version": "1.0.0",
                    "entryPoints": {"desktopWidget": "DesktopWidget.qml"},
                }).encode("utf-8"),
                "DesktopWidget.qml": b"import QtQuick\nItem {}\n",
                "bin/helper": b"\x7fELF\x02\x01\x01\x00fake-elf",
                "bridge.py": b"#!/usr/bin/env python3\nprint('ok')\n",
                "declared.tool": b"plain-declared-exec\n",
            }
            reg = {
                "schemaVersion": 1,
                "repo": "An-deomi/veyra-plugins",
                "plugins": [
                    {
                        "id": "exec-widget",
                        "kind": "desktop",
                        "name": "Exec Widget",
                        "version": "1.0.0",
                        "path": "desktop/exec-widget",
                        "files": list(files_map.keys()),
                        "executables": ["declared.tool"],
                    }
                ],
            }

            def fake_fetcher(url, _timeout, _max_bytes):
                if url.endswith("registry.json"):
                    return json.dumps(reg).encode("utf-8")
                for rel, payload in files_map.items():
                    if url.endswith("/" + rel):
                        return payload
                raise AssertionError(f"Unexpected URL: {url}")

            res = plugin_catalog.cmd_install("exec-widget", data_dir=data_dir, fetcher=fake_fetcher)
            self.assertTrue(res["ok"])
            dest = Path(res["dir"])
            for rel in ("bin/helper", "bridge.py", "declared.tool"):
                mode = stat.S_IMODE((dest / rel).stat().st_mode)
                self.assertEqual(mode, 0o755, f"{rel} expected 0755, got {oct(mode)}")
                self.assertTrue(os.access(dest / rel, os.X_OK))
            for rel in ("manifest.json", "DesktopWidget.qml"):
                mode = stat.S_IMODE((dest / rel).stat().st_mode)
                self.assertEqual(mode, 0o644, f"{rel} expected 0644, got {oct(mode)}")

            # Reject path traversal and undeclared executables
            for bad_execs in (["../escape"], ["not-in-files"]):
                bad_reg = json.loads(json.dumps(reg))
                bad_reg["plugins"][0]["executables"] = bad_execs

                def bad_fetcher(url, _t, _m, _r=bad_reg):
                    if url.endswith("registry.json"):
                        return json.dumps(_r).encode("utf-8")
                    raise AssertionError(f"Should not download files for invalid executables: {url}")

                with self.assertRaises(ValueError):
                    plugin_catalog.cmd_install("exec-widget", data_dir=data_dir, fetcher=bad_fetcher)
