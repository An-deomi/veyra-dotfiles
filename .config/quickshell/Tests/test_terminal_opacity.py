import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SYSTEM_SCRIPTS_DIR = Path(__file__).resolve().parents[1] / "Scripts" / "system"
if str(SYSTEM_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SYSTEM_SCRIPTS_DIR))

import terminal_opacity


class TerminalOpacityTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.cfg_home = Path(self._tmp.name) / "config"
        self.cfg_home.mkdir(parents=True)
        self._env = mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": str(self.cfg_home), "WAYLAND_DISPLAY": ""})
        self._env.start()

    def tearDown(self):
        self._env.stop()
        self._tmp.cleanup()

    def test_defaults_when_configs_absent(self):
        self.assertEqual(terminal_opacity.read_foot_opacity(), 90)
        self.assertEqual(terminal_opacity.read_kitty_opacity(), 90)

    def test_set_and_read_foot_and_kitty_preserve_existing_lines(self):
        foot_path = self.cfg_home / "foot" / "foot.ini"
        foot_path.parent.mkdir(parents=True)
        foot_path.write_text(
            "[main]\nshell=fish\n\n[colors-dark]\nalpha=0.85\nblur=yes\n",
            encoding="utf-8",
        )
        kitty_path = self.cfg_home / "kitty" / "kitty.conf"
        kitty_path.parent.mkdir(parents=True)
        kitty_path.write_text(
            "include theme.conf\nbackground_opacity          0.85\ncursor_trail 2\n",
            encoding="utf-8",
        )

        self.assertEqual(terminal_opacity.read_foot_opacity(), 85)
        self.assertEqual(terminal_opacity.read_kitty_opacity(), 85)

        terminal_opacity.set_foot_opacity(72)
        terminal_opacity.set_kitty_opacity(95, notify_live=False)

        self.assertEqual(terminal_opacity.read_foot_opacity(), 72)
        self.assertEqual(terminal_opacity.read_kitty_opacity(), 95)

        foot_text = foot_path.read_text(encoding="utf-8")
        self.assertIn("shell=fish", foot_text)
        self.assertIn("blur=yes", foot_text)
        self.assertIn("alpha=0.72", foot_text)

        kitty_text = kitty_path.read_text(encoding="utf-8")
        self.assertIn("include theme.conf", kitty_text)
        self.assertIn("cursor_trail 2", kitty_text)
        self.assertIn("background_opacity          0.95", kitty_text)

    def test_clamping_and_missing_sections(self):
        terminal_opacity.set_foot_opacity(10)
        terminal_opacity.set_kitty_opacity(150, notify_live=False)
        self.assertEqual(terminal_opacity.read_foot_opacity(), 40)
        self.assertEqual(terminal_opacity.read_kitty_opacity(), 100)


if __name__ == "__main__":
    unittest.main()
