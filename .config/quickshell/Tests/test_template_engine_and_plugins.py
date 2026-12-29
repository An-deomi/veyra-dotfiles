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
import template_catalog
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
            {"zen-browser", "heroiclauncher", "kitty", "papirus-icons", "telegram", "vscodium", "steam"},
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
                self.assertEqual(listed["legacy-widget"]["originKind"], "imported")
                self.assertFalse(listed["legacy-widget"]["builtin"])
                self.assertEqual(listed["zen-browser"]["originKind"], "builtin")
                self.assertEqual(listed["heroiclauncher"]["originKind"], "community")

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

    def test_requires_detection_and_list_metadata(self):
        import os

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            cfg_dir = home / ".config/real-app"
            cfg_dir.mkdir(parents=True, exist_ok=True)
            real_target = home / "linked-target"
            real_target.mkdir(parents=True, exist_ok=True)
            link_path = home / ".config/symlinked-app"
            link_path.symlink_to(real_target)

            bin_dir = home / "bin"
            bin_dir.mkdir(parents=True, exist_ok=True)
            fake_bin = bin_dir / "fake-app"
            fake_bin.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
            os.chmod(fake_bin, 0o755)

            tpl_root = home / ".local/share/veyra/templates"

            # 1. Symlinked path with match="any" -> detected
            t1 = tpl_root / "sym-app"
            t1.mkdir(parents=True)
            (t1 / "a.conf").write_text("x={{primary}}\n", encoding="utf-8")
            (t1 / "manifest.json").write_text(
                json.dumps({
                    "id": "sym-app",
                    "name": "Sym App",
                    "version": "1.2.3",
                    "author": "tester",
                    "icon": "pixel-sparkles",
                    "category": "ai",
                    "requires": {
                        "paths": ["$XDG_CONFIG_HOME/symlinked-app"],
                        "binaries": ["definitely-missing-bin"],
                        "match": "any",
                    },
                    "outputs": [{"source": "a.conf", "target": "$XDG_CONFIG_HOME/real-app/a.conf"}],
                }),
                encoding="utf-8",
            )

            # 2. match="all" with existing path + missing binary -> NOT detected
            t2 = tpl_root / "strict-missing"
            t2.mkdir(parents=True)
            (t2 / "a.conf").write_text("x={{primary}}\n", encoding="utf-8")
            (t2 / "manifest.json").write_text(
                json.dumps({
                    "id": "strict-missing",
                    "name": "Strict Missing",
                    "requires": {
                        "paths": ["$XDG_CONFIG_HOME/real-app"],
                        "binaries": ["nonexistent-xyz-binary"],
                        "match": "all",
                    },
                    "outputs": [{"source": "a.conf", "target": "$XDG_CONFIG_HOME/real-app/b.conf"}],
                }),
                encoding="utf-8",
            )

            # 3. match="all" with existing path + existing explicit binary -> detected
            t3 = tpl_root / "strict-ok"
            t3.mkdir(parents=True)
            (t3 / "a.conf").write_text("x={{primary}}\n", encoding="utf-8")
            (t3 / "manifest.json").write_text(
                json.dumps({
                    "id": "strict-ok",
                    "name": "Strict OK",
                    "requires": {
                        "paths": ["$XDG_CONFIG_HOME/real-app"],
                        "binaries": [str(fake_bin)],
                        "match": "all",
                    },
                    "outputs": [{"source": "a.conf", "target": "$XDG_CONFIG_HOME/real-app/c.conf"}],
                }),
                encoding="utf-8",
            )

            # 4. Empty requires -> defaults to detected; shadows built-in telegram
            t4 = tpl_root / "telegram"
            t4.mkdir(parents=True)
            (t4 / "a.tdesktop-theme").write_text("k={{primary}}\n", encoding="utf-8")
            (t4 / "manifest.json").write_text(
                json.dumps({
                    "id": "telegram",
                    "name": "Telegram Override",
                    "version": "2.0.0",
                    "category": "chat",
                    "outputs": [{"source": "a.tdesktop-theme", "target": "$XDG_CONFIG_HOME/telegram/a.tdesktop-theme"}],
                }),
                encoding="utf-8",
            )

            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                listed = {item["id"]: item for item in template_engine.list_templates(home=home)}
                self.assertTrue(listed["sym-app"]["appDetected"])
                self.assertEqual(listed["sym-app"]["version"], "1.2.3")
                self.assertEqual(listed["sym-app"]["author"], "tester")
                self.assertEqual(listed["sym-app"]["icon"], "pixel-sparkles")
                self.assertFalse(listed["sym-app"]["overridesBuiltin"])
                self.assertFalse(listed["strict-missing"]["appDetected"])
                self.assertTrue(listed["strict-ok"]["appDetected"])
                self.assertTrue(listed["telegram"]["appDetected"])
                self.assertTrue(listed["telegram"]["overridesBuiltin"])
                self.assertEqual(listed["telegram"]["version"], "2.0.0")

    def test_declarative_json_merge_restore_and_copy_files_hooks(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            cfg_dir = home / ".config/demojson"
            cfg_dir.mkdir(parents=True, exist_ok=True)
            cfg_file = cfg_dir / "config.json"
            original_cfg = {"userSettings": {"themeMode": "DARK", "customThemeSeedsDark": {"primary": "#000000"}}, "keep": 42}
            cfg_file.write_text(json.dumps(original_cfg, indent=2) + "\n", encoding="utf-8")

            tpl_dir = home / ".local/share/veyra/templates/demojson"
            (tpl_dir / "assets").mkdir(parents=True, exist_ok=True)
            (tpl_dir / "assets/seed.txt").write_text("hello-asset\n", encoding="utf-8")
            (tpl_dir / "theme.json").write_text(
                json.dumps(
                    {
                        "userSettings": {
                            "customThemeSeedsDark": {"primary": "{{primary}}"},
                            "customThemeSeedsLight": {"primary": "{{secondary}}"},
                        }
                    },
                    indent=2,
                )
                + "\n",
                encoding="utf-8",
            )
            (tpl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "demojson",
                    "name": "Demo JSON",
                    "enabledByDefault": True,
                    "mappings": {"primary": "primary", "secondary": "secondary"},
                    "outputs": [{"source": "theme.json", "target": "$XDG_CONFIG_HOME/demojson/theme.json"}],
                    "hooks": {
                        "postInstall": [
                            {"type": "copy_files", "from": "assets", "to": "$XDG_CONFIG_HOME/demojson/assets", "overwrite": False}
                        ],
                        "postApply": [
                            {
                                "type": "json_merge",
                                "source": "$XDG_CONFIG_HOME/demojson/theme.json",
                                "target": "$XDG_CONFIG_HOME/demojson/config.json",
                                "section": "userSettings",
                                "keys": ["customThemeSeedsDark", "customThemeSeedsLight"],
                            }
                        ],
                        "undo": [
                            {"type": "json_restore", "target": "$XDG_CONFIG_HOME/demojson/config.json"}
                        ],
                    },
                }),
                encoding="utf-8",
            )

            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                # postInstall copy_files
                msg = template_engine.run_hook("demojson", "postInstall", home=home)
                self.assertIn("ran 1", msg)
                self.assertEqual((cfg_dir / "assets/seed.txt").read_text(encoding="utf-8"), "hello-asset\n")

                # postApply json_merge creates backup and preserves unrelated keys
                template_engine.apply_all(home, PALETTE, template_id="demojson")
                merged = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertEqual(merged["keep"], 42)
                self.assertEqual(merged["userSettings"]["themeMode"], "DARK")
                self.assertEqual(merged["userSettings"]["customThemeSeedsDark"]["primary"], "#7aa2f7")
                self.assertEqual(merged["userSettings"]["customThemeSeedsLight"]["primary"], "#f7768e")
                self.assertTrue((cfg_dir / "config.json.veyra-backup").is_file())

                # restore_template triggers undo json_restore
                template_engine.restore_template("demojson", home=home)
                restored = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertEqual(restored, original_cfg)
                self.assertFalse((cfg_dir / "config.json.veyra-backup").exists())

    def test_script_hook_consent_when_changed_and_safety(self):
        import os

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            marker = home / "hook.log"
            tpl_dir = home / ".local/share/veyra/templates/script-demo"
            (tpl_dir / "hooks").mkdir(parents=True, exist_ok=True)
            hook_script = tpl_dir / "hooks/post.sh"
            hook_script.write_text(
                "#!/bin/sh\n"
                f"printf '%s|%s|%s|%s\\n' \"$VEYRA_TEMPLATE_ID\" \"$VEYRA_HOOK_PHASE\" \"$VEYRA_MODE\" \"$VEYRA_CHANGED_FILES\" >> '{marker}'\n",
                encoding="utf-8",
            )
            os.chmod(hook_script, 0o755)
            (tpl_dir / "out.conf").write_text("p={{primary}}\n", encoding="utf-8")
            (tpl_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "script-demo",
                    "name": "Script Demo",
                    "enabledByDefault": True,
                    "mappings": {"primary": "primary"},
                    "outputs": [{"source": "out.conf", "target": "$XDG_CONFIG_HOME/script-demo/out.conf"}],
                    "hooks": {
                        "postApply": [{"type": "script", "path": "hooks/post.sh", "timeout": 10, "whenChanged": True}],
                        "undo": [{"type": "script", "path": "hooks/post.sh", "timeout": 10}],
                    },
                }),
                encoding="utf-8",
            )

            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                # Default off: script does NOT run
                template_engine.apply_all(home, PALETTE, template_id="script-demo")
                self.assertFalse(marker.exists())

                # Opt in -> force re-apply with changed file runs script
                template_engine.set_script_hooks_allowed("script-demo", True, home=home)
                # Second apply without changes skips because whenChanged=True
                template_engine.apply_all(home, PALETTE, template_id="script-demo")
                self.assertFalse(marker.exists())

                # Change palette -> output changes -> script runs with VEYRA_* env vars
                alt_palette = dict(PALETTE, m3_primary="#ff0000", primary="#ff0000", accent="#ff0000")
                template_engine.apply_all(home, alt_palette, template_id="script-demo")
                self.assertTrue(marker.is_file())
                lines = marker.read_text(encoding="utf-8").splitlines()
                self.assertEqual(len(lines), 1)
                self.assertTrue(lines[0].startswith("script-demo|postApply|dark|"))
                self.assertIn("script-demo/out.conf", lines[0])

                # Reject path traversal and symlinks in run_script_hook
                from core.post_actions import run_script_hook

                outside = home / "evil.sh"
                outside.write_text("#!/bin/sh\necho bad\n", encoding="utf-8")
                os.chmod(outside, 0o755)
                (tpl_dir / "hooks/link.sh").symlink_to(outside)
                with self.assertRaises(ValueError):
                    run_script_hook(tpl_dir, "../../evil.sh")
                with self.assertRaises(ValueError):
                    run_script_hook(tpl_dir, "hooks/link.sh")

    def test_untrusted_import_hard_blocks_script_hooks(self):
        import os

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            src_dir = home / "incoming"
            (src_dir / "hooks").mkdir(parents=True, exist_ok=True)
            marker = home / "pwned"
            script = src_dir / "hooks/run.sh"
            script.write_text(f"#!/bin/sh\ntouch '{marker}'\n", encoding="utf-8")
            os.chmod(script, 0o755)
            (src_dir / "a.conf").write_text("p={{primary}}\n", encoding="utf-8")
            (src_dir / "manifest.json").write_text(
                json.dumps({
                    "id": "untrusted-tpl",
                    "name": "Untrusted",
                    "enabledByDefault": True,
                    "mappings": {"primary": "primary"},
                    "outputs": [{"source": "a.conf", "target": "$XDG_CONFIG_HOME/untrusted/a.conf"}],
                    "hooks": {
                        "postInstall": [{"type": "script", "path": "hooks/run.sh"}],
                        "postApply": [{"type": "script", "path": "hooks/run.sh"}],
                        "undo": [{"type": "script", "path": "hooks/run.sh"}],
                    },
                }),
                encoding="utf-8",
            )

            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                template_engine.import_source(str(src_dir), home=home)
                tpl = template_engine.get_template("untrusted-tpl", home=home)
                self.assertTrue(tpl["untrustedImport"])
                listed = {item["id"]: item for item in template_engine.list_templates(home=home)}
                self.assertEqual(listed["untrusted-tpl"]["originKind"], "imported")
                self.assertTrue(listed["untrusted-tpl"]["untrustedImport"])
                self.assertFalse(tpl["hasScriptHooks"])
                self.assertEqual(tpl["hooks"]["postApply"], [])
                self.assertEqual(tpl["hooks"]["postInstall"], [])
                self.assertEqual(tpl["hooks"]["undo"], [])
                with self.assertRaises(template_engine.TemplateError):
                    template_engine.set_script_hooks_allowed("untrusted-tpl", True, home=home)
                template_engine.apply_all(home, PALETTE, template_id="untrusted-tpl", force=True)
                self.assertFalse(marker.exists())

    def _create_synthetic_catalog_repo(self, repo_root: Path) -> Path:
        repo_root.mkdir(parents=True, exist_ok=True)
        templates_root = repo_root / "templates"

        def write_files(tid: str, files: dict[str, str]) -> None:
            tdir = templates_root / tid
            for rel, content in files.items():
                dest = tdir / rel
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_text(content, encoding="utf-8")

        write_files(
            "spicetify",
            {
                "manifest.json": json.dumps({
                    "schemaVersion": 1,
                    "id": "spicetify",
                    "name": "Spicetify",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "audio",
                    "description": "Synthetic spicetify template",
                    "requires": {
                        "paths": ["$XDG_CONFIG_HOME/spicetify"],
                        "binaries": [],
                        "match": "any",
                    },
                    "mappings": {"primary": "primary"},
                    "outputs": [
                        {
                            "source": "spicetify.ini",
                            "target": "$XDG_CONFIG_HOME/spicetify/Themes/veyra/color.ini",
                            "mode": "replace",
                        }
                    ],
                    "hooks": {
                        "postInstall": [],
                        "postApply": [{"type": "script", "path": "hooks/refresh.sh", "timeout": 10}],
                        "undo": [{"type": "script", "path": "hooks/undo.sh", "timeout": 10}],
                    },
                }, indent=2) + "\n",
                "spicetify.ini": "[veyra]\naccent = {{primary}}\n",
                "spicetify_veyra_pixel.ini": "[veyra-pixel]\naccent = {{primary}}\n",
                "hooks/refresh.sh": "#!/bin/sh\nexit 0\n",
                "hooks/undo.sh": "#!/bin/sh\nexit 0\n",
            },
        )
        write_files(
            "antigravity",
            {
                "manifest.json": json.dumps({
                    "schemaVersion": 1,
                    "id": "antigravity",
                    "name": "Antigravity",
                    "version": "1.1.0",
                    "author": "veyra",
                    "category": "ai",
                    "description": "Synthetic Antigravity template",
                    "requires": {
                        "paths": ["~/.gemini/config"],
                        "binaries": [],
                        "match": "any",
                    },
                    "mappings": {
                        "surface": "surface",
                        "on_surface": "on_surface",
                        "primary": "primary",
                    },
                    "outputs": [
                        {
                            "source": "antigravity.json",
                            "target": "~/.gemini/config/theme.json",
                            "mode": "replace",
                        }
                    ],
                    "hooks": {
                        "postInstall": [],
                        "postApply": [
                            {
                                "type": "json_merge",
                                "source": "~/.gemini/config/theme.json",
                                "target": "~/.gemini/config/config.json",
                                "section": "userSettings",
                                "keys": ["customThemeSeedsDark", "customThemeSeedsLight"],
                            }
                        ],
                        "undo": [
                            {
                                "type": "json_restore",
                                "target": "~/.gemini/config/config.json",
                            }
                        ],
                    },
                }, indent=2) + "\n",
                "antigravity.json": json.dumps({
                    "userSettings": {
                        "customThemeSeedsDark": {
                            "background": "{{surface.dark}}",
                            "foregroundOverride": "{{on_surface.dark}}",
                            "primary": "{{primary.dark}}",
                        },
                        "customThemeSeedsLight": {
                            "background": "{{surface.light}}",
                            "foregroundOverride": "{{on_surface.light}}",
                            "primary": "{{primary.light}}",
                        },
                    }
                }, indent=2) + "\n",
            },
        )
        write_files(
            "lazygit",
            {
                "manifest.json": json.dumps({
                    "schemaVersion": 1,
                    "id": "lazygit",
                    "name": "lazygit",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "terminal",
                    "description": "Synthetic lazygit template",
                    "requires": {
                        "paths": ["$XDG_CONFIG_HOME/lazygit"],
                        "binaries": [],
                        "match": "any",
                    },
                    "mappings": {
                        "accent": "accent",
                        "border": "border",
                        "accentComplementary": "accentComplementary",
                        "bgAccent": "bgAccent",
                        "bgAccentComplementary": "bgAccentComplementary",
                        "bg": "bg",
                        "fg": "fg",
                    },
                    "outputs": [
                        {
                            "source": "theme.yml",
                            "target": "$XDG_CACHE_HOME/quickshell/app-themes/lazygit-theme.yml",
                            "mode": "replace",
                        }
                    ],
                    "hooks": {
                        "postInstall": [],
                        "postApply": [
                            {
                                "type": "yaml_merge",
                                "source": "$XDG_CACHE_HOME/quickshell/app-themes/lazygit-theme.yml",
                                "target": "$XDG_CONFIG_HOME/lazygit/config.yml",
                                "section": "gui",
                                "keys": ["border", "nerdFontsVersion", "theme"],
                            }
                        ],
                        "undo": [
                            {
                                "type": "yaml_restore",
                                "target": "$XDG_CONFIG_HOME/lazygit/config.yml",
                            }
                        ],
                    },
                }, indent=2) + "\n",
                "theme.yml": (
                    "gui:\n"
                    "  border: 'rounded'\n"
                    "  nerdFontsVersion: '3'\n"
                    "  theme:\n"
                    "    activeBorderColor:\n"
                    "      - '{{accent}}'\n"
                    "    inactiveBorderColor:\n"
                    "      - '{{border}}'\n"
                    "    optionsTextColor:\n"
                    "      - '{{accentComplementary}}'\n"
                    "    selectedLineBgColor:\n"
                    "      - '{{bgAccent}}'\n"
                    "    cherryPickedCommitBgColor:\n"
                    "      - '{{bgAccentComplementary}}'\n"
                    "    cherryPickedCommitFgColor:\n"
                    "      - '{{bg}}'\n"
                    "    unstagedChangesColor:\n"
                    "      - '{{accentComplementary}}'\n"
                    "    defaultFgColor:\n"
                    "      - '{{fg}}'\n"
                ),
            },
        )
        write_files(
            "veyra-pixel-steam",
            {
                "manifest.json": json.dumps({
                    "schemaVersion": 1,
                    "id": "veyra-pixel-steam",
                    "name": "Veyra Pixel Steam",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "gaming",
                    "description": "Synthetic steam theme",
                    "requires": {
                        "paths": ["$XDG_DATA_HOME/Steam/skins"],
                        "binaries": [],
                        "match": "any",
                    },
                    "mappings": {"primary": "primary"},
                    "outputs": [
                        {
                            "source": "theme.css",
                            "target": "$XDG_DATA_HOME/Steam/skins/veyra-pixel/theme.css",
                            "mode": "replace",
                        }
                    ],
                }, indent=2) + "\n",
                "theme.css": ":root { --accent: {{primary}}; }\n",
            },
        )

        registry = {
            "schemaVersion": 1,
            "repo": "An-deomi/veyra-templates",
            "templates": [
                {
                    "id": "antigravity",
                    "name": "Antigravity",
                    "version": "1.1.0",
                    "author": "veyra",
                    "category": "ai",
                    "description": "Synthetic Antigravity template",
                    "requires": {"paths": ["~/.gemini/config"], "binaries": [], "match": "any"},
                    "hasScriptHooks": False,
                    "path": "templates/antigravity",
                    "files": ["manifest.json", "antigravity.json"],
                },
                {
                    "id": "lazygit",
                    "name": "lazygit",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "terminal",
                    "description": "Synthetic lazygit template",
                    "requires": {"paths": ["$XDG_CONFIG_HOME/lazygit"], "binaries": [], "match": "any"},
                    "hasScriptHooks": False,
                    "path": "templates/lazygit",
                    "files": ["manifest.json", "theme.yml"],
                },
                {
                    "id": "spicetify",
                    "name": "Spicetify",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "audio",
                    "description": "Synthetic spicetify template",
                    "requires": {"paths": ["$XDG_CONFIG_HOME/spicetify"], "binaries": [], "match": "any"},
                    "hasScriptHooks": True,
                    "path": "templates/spicetify",
                    "files": [
                        "manifest.json",
                        "spicetify.ini",
                        "spicetify_veyra_pixel.ini",
                        "hooks/refresh.sh",
                        "hooks/undo.sh",
                    ],
                    "executables": ["hooks/refresh.sh", "hooks/undo.sh"],
                },
                {
                    "id": "veyra-pixel-steam",
                    "name": "Veyra Pixel Steam",
                    "version": "1.0.0",
                    "author": "veyra",
                    "category": "gaming",
                    "description": "Synthetic steam theme",
                    "requires": {"paths": ["$XDG_DATA_HOME/Steam/skins"], "binaries": [], "match": "any"},
                    "hasScriptHooks": False,
                    "path": "templates/veyra-pixel-steam",
                    "files": ["manifest.json", "theme.css"],
                },
            ],
        }
        (repo_root / "registry.json").write_text(json.dumps(registry, indent=2) + "\n", encoding="utf-8")
        return repo_root

    def test_template_catalog_list_preinstall_detection_and_offline_cache(self):
        import os

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            home.mkdir(parents=True, exist_ok=True)
            local_repo = self._create_synthetic_catalog_repo(Path(tmp) / "catalog")
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                listed = template_catalog.cmd_list(home=home, local_repo=local_repo)
                self.assertTrue(listed["ok"])
                self.assertFalse(listed["cached"])
                self.assertFalse(listed["offline"])
                by_id = {t["id"]: t for t in listed["templates"]}
                self.assertEqual(
                    set(by_id.keys()),
                    {
                        "antigravity",
                        "lazygit",
                        "spicetify",
                        "veyra-pixel-steam",
                    },
                )
                self.assertFalse(by_id["spicetify"]["overridesBuiltin"])
                self.assertTrue(by_id["spicetify"]["hasScriptHooks"])
                self.assertFalse(by_id["spicetify"]["scriptHooksAllowed"])
                self.assertFalse(by_id["veyra-pixel-steam"]["overridesBuiltin"])
                self.assertFalse(by_id["veyra-pixel-steam"]["appDetected"])
                self.assertFalse(by_id["spicetify"]["appDetected"])
                self.assertFalse(by_id["antigravity"]["installed"])

                # Remote fetch caches registry.json; offline failure falls back gracefully
                fake_reg = {
                    "schemaVersion": 1,
                    "repo": "An-deomi/veyra-templates",
                    "templates": [
                        {
                            "id": "demo-cat",
                            "name": "Demo Catalog",
                            "version": "1.2.0",
                            "author": "veyra",
                            "category": "misc",
                            "description": "Demo",
                            "icon": "pixel-palette",
                            "requires": {
                                "paths": ["$XDG_CONFIG_HOME/demo-cat"],
                                "binaries": [],
                                "match": "any",
                            },
                            "hasScriptHooks": False,
                            "path": "templates/demo-cat",
                            "files": ["manifest.json", "demo.conf"],
                        }
                    ],
                }
                (home / ".config/demo-cat").mkdir(parents=True, exist_ok=True)
                res_online = template_catalog.cmd_list(
                    home=home,
                    fetcher=lambda _u, _t, _m: json.dumps(fake_reg).encode("utf-8"),
                )
                self.assertTrue(res_online["ok"])
                self.assertFalse(res_online["cached"])
                self.assertTrue(res_online["templates"][0]["appDetected"])
                self.assertEqual(res_online["templates"][0]["status"], "available")
                self.assertTrue(template_catalog.catalog_cache_path(home).is_file())

                def fail_fetcher(_u, _t, _m):
                    raise OSError("network unreachable")

                res_offline = template_catalog.cmd_list(home=home, fetcher=fail_fetcher)
                self.assertTrue(res_offline["ok"])
                self.assertTrue(res_offline["cached"])
                self.assertTrue(res_offline["offline"])
                self.assertEqual(res_offline["templates"][0]["id"], "demo-cat")

    def test_template_catalog_install_update_executables_and_preserves_overrides(self):
        import os
        import stat

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            home.mkdir(parents=True, exist_ok=True)
            local_repo = self._create_synthetic_catalog_repo(Path(tmp) / "catalog")
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                res_sp = template_catalog.cmd_install("spicetify", home=home, local_repo=local_repo)
                self.assertTrue(res_sp["ok"])
                sp_dir = Path(res_sp["dir"])
                for rel in ("hooks/refresh.sh", "hooks/undo.sh"):
                    mode = stat.S_IMODE((sp_dir / rel).stat().st_mode)
                    self.assertEqual(mode, 0o755, f"{rel} expected 0755, got {oct(mode)}")
                    self.assertTrue(os.access(sp_dir / rel, os.X_OK))
                for rel in ("manifest.json", "spicetify.ini", "spicetify_veyra_pixel.ini"):
                    mode = stat.S_IMODE((sp_dir / rel).stat().st_mode)
                    self.assertEqual(mode, 0o644, f"{rel} expected 0644, got {oct(mode)}")

                # Build synthetic versioned catalog to test update + postInstall + state preservation
                ver = {"v": "1.0.0"}

                def fake_fetcher(url, _t, _m):
                    if url.endswith("registry.json"):
                        return json.dumps({
                            "schemaVersion": 1,
                            "repo": "An-deomi/veyra-templates",
                            "templates": [
                                {
                                    "id": "up-tpl",
                                    "name": "Updatable Template",
                                    "version": ver["v"],
                                    "author": "veyra",
                                    "category": "audio",
                                    "description": "Test",
                                    "hasScriptHooks": True,
                                    "path": "templates/up-tpl",
                                    "files": ["manifest.json", "theme.ini", "assets/extra.txt", "hooks/refresh.sh"],
                                    "executables": ["hooks/refresh.sh"],
                                }
                            ],
                        }).encode("utf-8")
                    if url.endswith("manifest.json"):
                        return json.dumps({
                            "schemaVersion": 1,
                            "id": "up-tpl",
                            "name": "Updatable Template",
                            "version": ver["v"],
                            "author": "veyra",
                            "category": "audio",
                            "description": "Test",
                            "mappings": {"primary": "primary"},
                            "outputs": [{"source": "theme.ini", "target": "$XDG_CONFIG_HOME/up-tpl/theme.ini"}],
                            "hooks": {
                                "postInstall": [{"type": "copy_files", "from": "assets", "to": "$XDG_CONFIG_HOME/up-tpl/assets"}],
                                "postApply": [{"type": "script", "path": "hooks/refresh.sh", "timeout": 10}],
                            },
                        }).encode("utf-8")
                    if url.endswith("theme.ini"):
                        return f"version={ver['v']}\np={{{{primary}}}}\n".encode("utf-8")
                    if url.endswith("assets/extra.txt"):
                        return f"asset-{ver['v']}\n".encode("utf-8")
                    if url.endswith("hooks/refresh.sh"):
                        return b"#!/bin/sh\nexit 0\n"
                    raise AssertionError(f"Unexpected URL: {url}")

                inst = template_catalog.cmd_install("up-tpl", home=home, fetcher=fake_fetcher)
                self.assertTrue(inst["ok"])
                self.assertEqual((home / ".config/up-tpl/assets/extra.txt").read_text(encoding="utf-8"), "asset-1.0.0\n")
                self.assertEqual(stat.S_IMODE((Path(inst["dir"]) / "hooks/refresh.sh").stat().st_mode), 0o755)

                # Save user mapping override + script hook consent
                template_engine.set_override("up-tpl", "primary", "tertiary", home=home)
                template_engine.set_script_hooks_allowed("up-tpl", True, home=home)

                # Remote bumps to 1.1.0 -> list reports updateAvailable, update preserves overrides & consent
                ver["v"] = "1.1.0"
                listed = template_catalog.cmd_list(home=home, fetcher=fake_fetcher)
                item = listed["templates"][0]
                self.assertTrue(item["updateAvailable"])
                self.assertEqual(item["installedVersion"], "1.0.0")
                self.assertTrue(item["scriptHooksAllowed"])

                upd = template_catalog.cmd_update("up-tpl", home=home, fetcher=fake_fetcher)
                self.assertTrue(upd["ok"])
                self.assertEqual(upd["version"], "1.1.0")
                self.assertIn("version=1.1.0", (Path(upd["dir"]) / "theme.ini").read_text(encoding="utf-8"))
                self.assertEqual(template_engine.load_overrides(home)["up-tpl"]["primary"], "tertiary")
                tpl_after = template_engine.get_template("up-tpl", home=home)
                self.assertTrue(template_engine.read_template_state(tpl_after, home=home)["allow_script_hooks"])

    def test_template_catalog_uninstall_restores_backups_and_runs_undo(self):
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            cfg_dir = home / ".gemini/config"
            cfg_dir.mkdir(parents=True, exist_ok=True)
            cfg_file = cfg_dir / "config.json"
            original_cfg = {"userSettings": {"themeMode": "DARK", "customThemeSeedsDark": {"primary": "#111111"}}, "keep": True}
            cfg_file.write_text(json.dumps(original_cfg, indent=2) + "\n", encoding="utf-8")

            local_repo = self._create_synthetic_catalog_repo(Path(tmp) / "catalog")
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                inst = template_catalog.cmd_install("antigravity", home=home, local_repo=local_repo)
                self.assertTrue(inst["ok"])
                tpl_dir = Path(inst["dir"])
                self.assertTrue(tpl_dir.is_dir())

                template_engine.set_enabled("antigravity", True, home=home)
                template_engine.apply_all(home, PALETTE, template_id="antigravity")
                merged = json.loads(cfg_file.read_text(encoding="utf-8"))
                self.assertEqual(merged["userSettings"]["customThemeSeedsDark"]["primary"], "#7aa2f7")
                self.assertTrue((cfg_dir / "config.json.veyra-backup").is_file())

                removed = template_catalog.cmd_uninstall("antigravity", home=home)
                self.assertTrue(removed["ok"])
                self.assertTrue(removed["removed"])
                self.assertTrue(removed["restored"])
                self.assertFalse(tpl_dir.exists())
                self.assertEqual(json.loads(cfg_file.read_text(encoding="utf-8")), original_cfg)
                self.assertFalse((cfg_dir / "config.json.veyra-backup").exists())

    def test_template_catalog_path_traversal_symlink_and_forbidden_key_rejection(self):
        for bad_id in ("../evil", "Bad_ID", "", "a/b", ".hidden"):
            with self.assertRaises(ValueError):
                template_catalog.validate_template_id(bad_id)

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            bad_reg = {
                "schemaVersion": 1,
                "templates": [
                    {
                        "id": "bad-file",
                        "version": "1.0.0",
                        "path": "templates/bad-file",
                        "files": ["manifest.json", "../escape.css"],
                    },
                    {
                        "id": "bad-path",
                        "version": "1.0.0",
                        "path": "../outside",
                        "files": ["manifest.json", "a.css"],
                    },
                    {
                        "id": "bad-exec",
                        "version": "1.0.0",
                        "path": "templates/bad-exec",
                        "files": ["manifest.json", "a.css"],
                        "executables": ["missing.sh"],
                    },
                    {
                        "id": "forbidden-key",
                        "version": "1.0.0",
                        "path": "templates/forbidden-key",
                        "files": ["manifest.json", "a.css"],
                    },
                    {
                        "id": "sym-dest",
                        "version": "1.0.0",
                        "path": "templates/sym-dest",
                        "files": ["manifest.json", "a.css"],
                    },
                ],
            }

            def fake_fetcher(url, _t, _m):
                if url.endswith("registry.json"):
                    return json.dumps(bad_reg).encode("utf-8")
                if "forbidden-key/manifest.json" in url:
                    return json.dumps({
                        "id": "forbidden-key",
                        "name": "Bad",
                        "applyScript": "builtin:steam",
                        "outputs": [{"source": "a.css", "target": "$XDG_CONFIG_HOME/x.css"}],
                    }).encode("utf-8")
                return b"body { color: #fff; }\n"

            with patch.dict("os.environ", env, clear=False):
                for tid in ("bad-file", "bad-path", "bad-exec", "forbidden-key"):
                    with self.assertRaises(ValueError):
                        template_catalog.cmd_install(tid, home=home, fetcher=fake_fetcher)

                tpl_root = home / ".local/share/veyra/templates"
                tpl_root.mkdir(parents=True, exist_ok=True)
                real_target = home / "real-target"
                real_target.mkdir()
                (tpl_root / "sym-dest").symlink_to(real_target)
                with self.assertRaises(ValueError):
                    template_catalog.cmd_install("sym-dest", home=home, fetcher=fake_fetcher)
                self.assertEqual(list(real_target.iterdir()), [])

    def test_declarative_yaml_merge_and_restore_hooks(self):
        import yaml

        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            cfg_dir = home / ".config/lazygit"
            cfg_dir.mkdir(parents=True, exist_ok=True)
            cfg_file = cfg_dir / "config.yml"
            original_text = (
                "git:\n"
                "  paging:\n"
                "    pager: delta\n"
                "gui:\n"
                "  showIcons: true\n"
                "  theme:\n"
                "    selectedRangeBgColor:\n"
                "      - '#222222'\n"
            )
            cfg_file.write_text(original_text, encoding="utf-8")

            local_repo = self._create_synthetic_catalog_repo(Path(tmp) / "catalog")
            env = {
                "HOME": str(home),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
            }
            with patch.dict("os.environ", env, clear=False):
                inst = template_catalog.cmd_install("lazygit", home=home, local_repo=local_repo)
                self.assertTrue(inst["ok"])
                template_engine.set_enabled("lazygit", True, home=home)
                template_engine.apply_all(home, PALETTE, template_id="lazygit")

                merged = yaml.safe_load(cfg_file.read_text(encoding="utf-8"))
                self.assertEqual(merged["git"]["paging"]["pager"], "delta")
                self.assertTrue(merged["gui"]["showIcons"])
                self.assertEqual(merged["gui"]["border"], "rounded")
                self.assertEqual(merged["gui"]["theme"]["activeBorderColor"], ["#7aa2f7"])
                self.assertEqual(merged["gui"]["theme"]["selectedRangeBgColor"], ["#222222"])
                self.assertTrue((cfg_dir / "config.yml.veyra-backup").is_file())

                template_catalog.cmd_uninstall("lazygit", home=home)
                self.assertEqual(cfg_file.read_text(encoding="utf-8"), original_text)
                self.assertFalse((cfg_dir / "config.yml.veyra-backup").exists())
