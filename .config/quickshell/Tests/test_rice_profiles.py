import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SYSTEM_SCRIPTS_DIR = Path(__file__).resolve().parents[1] / "Scripts" / "system"
if str(SYSTEM_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SYSTEM_SCRIPTS_DIR))

import rice_profile_manager


class RiceProfileManagerTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.state_home = Path(self._tmp.name) / "state"
        self.state_home.mkdir(parents=True)
        self._env = mock.patch.dict(os.environ, {"XDG_STATE_HOME": str(self.state_home)})
        self._env.start()

    def tearDown(self):
        self._env.stop()
        self._tmp.cleanup()

    def test_lists_builtin_profiles_by_default(self):
        profiles = rice_profile_manager.list_profiles()
        ids = [item["id"] for item in profiles]
        self.assertEqual(ids, ["veyra-glass", "minimal-clean", "snappy-eco", "veyra-pixel"])
        self.assertTrue(all(item["builtin"] for item in profiles))

    def test_veyra_pixel_profile_settings_and_protection(self):
        profiles = {item["id"]: item for item in rice_profile_manager.list_profiles()}
        pixel = profiles["veyra-pixel"]
        self.assertEqual(pixel["name"], "Veyra Pixel")
        self.assertTrue(pixel["builtin"])
        self.assertIn("Pixel UI", pixel["summary"])
        self.assertLessEqual(pixel["settings"]["hyprRounding"], 2)
        self.assertFalse(pixel["settings"]["hyprBlur"])
        self.assertTrue(pixel["settings"]["pixelModeEnabled"])
        with self.assertRaises(ValueError):
            rice_profile_manager.save_profile("Veyra Pixel", {})
        with self.assertRaises(ValueError):
            rice_profile_manager.delete_profile("veyra-pixel")

    def test_save_clamps_values_and_deletes_custom_profile(self):
        saved = rice_profile_manager.save_profile(
            "My Night Rice",
            {
                "barStyle": "convex",
                "hyprBorderSize": 99,
                "terminalOpacityFoot": 10,
                "matugenSchemeType": "unknown-scheme",
                "hyprBlur": False,
            },
        )
        self.assertEqual(saved["id"], "my-night-rice")

        profiles = {item["id"]: item for item in rice_profile_manager.list_profiles()}
        self.assertIn("my-night-rice", profiles)
        custom = profiles["my-night-rice"]
        self.assertFalse(custom["builtin"])
        self.assertEqual(custom["settings"]["barStyle"], "convex")
        self.assertEqual(custom["settings"]["hyprBorderSize"], 10)
        self.assertEqual(custom["settings"]["terminalOpacityFoot"], 40)
        self.assertEqual(custom["settings"]["matugenSchemeType"], "auto")
        self.assertFalse(custom["settings"]["hyprBlur"])

        deleted = rice_profile_manager.delete_profile("my-night-rice")
        self.assertEqual(deleted["deleted"], "my-night-rice")
        ids_after = [item["id"] for item in rice_profile_manager.list_profiles()]
        self.assertNotIn("my-night-rice", ids_after)

    def test_builtin_profiles_are_protected(self):
        with self.assertRaises(ValueError):
            rice_profile_manager.save_profile("Veyra Glass", {})
        with self.assertRaises(ValueError):
            rice_profile_manager.delete_profile("veyra-glass")


if __name__ == "__main__":
    unittest.main()
