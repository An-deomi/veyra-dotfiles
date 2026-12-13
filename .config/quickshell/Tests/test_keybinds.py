import contextlib
import io
import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

KEYBINDS_SCRIPTS_DIR = (
    Path(__file__).resolve().parents[1] / "Modules" / "KeybindsCheatSheet" / "scripts"
)
if str(KEYBINDS_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(KEYBINDS_SCRIPTS_DIR))

import keybind_manager  # noqa: E402
import parse_keybinds  # noqa: E402


SAMPLE_KEYBINDS_LUA = """\
local mainMod = "SUPER"

-- ## Applications
-- # Open Terminal
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd("kitty"))

-- ## Window Management
-- # Close Active Window
hl.bind(mainMod .. " + Q", hl.dsp.window.close())

-- ## Navigation
-- # Move Focus
hl.bind(mainMod .. " + Left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + Right", hl.dsp.focus({ direction = "right" }))

-- ## Workspaces
-- # Switch to Workspace / Send Window to Workspace (1..0)
for i = 1, 10 do
    local key = i % 10
    hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
end

-- # Next Workspace
hl.bind(mainMod .. " + CONTROL + Right", hl.dsp.focus({ workspace = "m+1" }))
"""


class KeybindsTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.state_home = Path(self._tmp.name) / "state"
        self.config_home = Path(self._tmp.name) / "config"
        self.state_home.mkdir(parents=True)
        self.config_home.mkdir(parents=True)
        self._env = mock.patch.dict(
            os.environ,
            {
                "XDG_STATE_HOME": str(self.state_home),
                "XDG_CONFIG_HOME": str(self.config_home),
                "VEYRA_SAFE_TEST_MODE": "1",
            },
        )
        self._env.start()

    def tearDown(self):
        self._env.stop()
        self._tmp.cleanup()

    def test_combo_normalization_and_canonical_order(self):
        self.assertEqual(
            keybind_manager.normalize_combo("shift + meta + control + enter"),
            "SUPER + CTRL + SHIFT + Return",
        )
        self.assertEqual(
            keybind_manager.canonical_combo("Shift + Win + Control + Enter"),
            "SUPER+CTRL+SHIFT+return",
        )
        self.assertEqual(
            keybind_manager.canonical_combo("CTRL + SUPER + Return"),
            keybind_manager.canonical_combo("Meta + Control + enter"),
        )
        with self.assertRaises(ValueError):
            keybind_manager.normalize_combo("SUPER + SHIFT")
        with self.assertRaises(ValueError):
            keybind_manager.normalize_combo("SUPER + SUPER + K")

    def test_custom_shortcut_save_duplicate_edit_and_delete(self):
        c_json, c_lua, _, _ = keybind_manager.paths()
        saved = keybind_manager.save(
            c_json,
            c_lua,
            {
                "name": "Open Notes",
                "category": "Applications",
                "combo": "shift + meta + o",
                "command": "obsidian",
            },
        )
        self.assertEqual(saved["combo"], "SUPER + SHIFT + O")
        lua_text = c_lua.read_text(encoding="utf-8")
        self.assertIn('hl.bind("SUPER + SHIFT + O"', lua_text)
        self.assertIn("Veyra Keybinds Manager", lua_text)

        # Duplicate canonical combo rejected for a different custom ID
        with self.assertRaises(ValueError):
            keybind_manager.save(
                c_json,
                c_lua,
                {
                    "name": "Conflict",
                    "category": "My Shortcuts",
                    "combo": "Win + Shift + O",
                    "command": "kitty",
                },
            )

        # Edit in place preserves ID and updates combo/command
        edited = keybind_manager.save(
            c_json,
            c_lua,
            {
                "id": saved["id"],
                "name": "Open Obsidian",
                "category": "Applications",
                "combo": "SUPER + ALT + O",
                "command": "obsidian --ozone-platform=wayland",
            },
        )
        self.assertEqual(edited["id"], saved["id"])
        self.assertEqual(len(keybind_manager.read_entries(c_json)), 1)

        keybind_manager.delete(c_json, c_lua, saved["id"])
        self.assertEqual(keybind_manager.read_entries(c_json), [])

    def test_builtin_override_toggle_reset_and_reset_all(self):
        c_json, c_lua, o_json, o_lua = keybind_manager.paths()

        # Save a custom shortcut to verify reset_all leaves custom shortcuts intact
        keybind_manager.save(
            c_json,
            c_lua,
            {
                "name": "Launch Editor",
                "category": "Applications",
                "combo": "SUPER + ALT + E",
                "command": "zed",
            },
        )

        # Override built-in rebind + command
        ov = keybind_manager.override_builtin(
            c_json,
            o_json,
            o_lua,
            {
                "defaultCombo": "SUPER + T",
                "combo": "shift + super + return",
                "command": "foot",
                "disabled": False,
            },
        )
        self.assertEqual(ov["rebinds"]["SUPER+t"], "SUPER + SHIFT + Return")
        self.assertEqual(ov["commands"]["SUPER+t"], "foot")
        self.assertNotIn("SUPER+t", ov["disabled"])
        lua_text = o_lua.read_text(encoding="utf-8")
        self.assertIn('["SUPER+t"] = "SUPER + SHIFT + Return"', lua_text)
        self.assertIn('["SUPER+t"] = "foot"', lua_text)

        # Toggle disabled preserves rebind & command
        ov = keybind_manager.toggle_builtin(
            o_json, o_lua, {"defaultCombo": "SUPER + T", "disabled": True}
        )
        self.assertTrue(ov["disabled"]["SUPER+t"])
        self.assertEqual(ov["rebinds"]["SUPER+t"], "SUPER + SHIFT + Return")

        ov = keybind_manager.toggle_builtin(
            o_json, o_lua, {"defaultCombo": "SUPER + T", "disabled": False}
        )
        self.assertNotIn("SUPER+t", ov["disabled"])

        # Add another override then test reset_builtin and reset_all
        keybind_manager.override_builtin(
            c_json,
            o_json,
            o_lua,
            {"defaultCombo": "SUPER + Q", "combo": "SUPER + ALT + Q", "disabled": True},
        )
        ov = keybind_manager.reset_builtin(o_json, o_lua, "SUPER + T")
        self.assertNotIn("SUPER+t", ov["rebinds"])
        self.assertNotIn("SUPER+t", ov["commands"])
        self.assertTrue(ov["disabled"]["SUPER+q"])

        ov = keybind_manager.reset_all(o_json, o_lua)
        self.assertEqual(ov, {"rebinds": {}, "disabled": {}, "commands": {}})
        self.assertEqual(len(keybind_manager.read_entries(c_json)), 1)

    def test_parse_keybinds_fixture_and_overrides_overlay(self):
        c_json, c_lua, o_json, o_lua = keybind_manager.paths()
        lua_file = self.config_home / "hypr" / "modules" / "keybinds.lua"
        lua_file.parent.mkdir(parents=True, exist_ok=True)
        lua_file.write_text(SAMPLE_KEYBINDS_LUA, encoding="utf-8")

        keybind_manager.override_builtin(
            c_json,
            o_json,
            o_lua,
            {"defaultCombo": "SUPER + T", "combo": "SUPER + ALT + T", "disabled": True},
        )

        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            parse_keybinds.parse_keybinds(str(lua_file))
        sections = json.loads(buf.getvalue())

        by_sec = {s["section"]: s["binds"] for s in sections}
        apps = [b for b in by_sec["Applications"] if not b.get("is_subheader")]
        self.assertEqual(len(apps), 1)
        self.assertEqual(apps[0]["desc"], "Open Terminal")
        self.assertEqual(apps[0]["combo"], "SUPER + ALT + T")
        self.assertEqual(apps[0]["defaultCombo"], "SUPER + T")
        self.assertTrue(apps[0]["disabled"])
        self.assertTrue(apps[0]["modified"])

        win = [b for b in by_sec["Windows"] if not b.get("is_subheader")]
        descs = [b["desc"] for b in win]
        self.assertIn("Move Focus — Left", descs)
        self.assertIn("Move Focus — Right", descs)

        ws = [b for b in by_sec["Workspaces"] if not b.get("is_subheader")]
        self.assertEqual(ws[0]["desc"], "Switch / Move Workspace (1..0)")
        self.assertFalse(ws[0]["editable"])
        self.assertEqual(ws[1]["desc"], "Next Workspace")

    def test_parse_live_keybinds_has_no_package_manager(self):
        real_lua = Path.home() / ".config" / "hypr" / "modules" / "keybinds.lua"
        if not real_lua.is_file():
            self.skipTest("Live keybinds.lua not present")
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            parse_keybinds.parse_keybinds(str(real_lua))
        raw = buf.getvalue()
        self.assertNotIn("Package Manager", raw)
        self.assertNotIn("Dashboard", raw)
        sections = json.loads(raw)
        descs = [
            b["desc"]
            for s in sections
            for b in s["binds"]
            if not b.get("is_subheader")
        ]
        self.assertIn("Island Overview", descs)
        self.assertIn("Zoom In", descs)
        self.assertIn("Toggle Keybinds Manager", descs)
        self.assertIn("Quick Note", descs)
