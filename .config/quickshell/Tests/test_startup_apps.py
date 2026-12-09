import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

SYSTEM_SCRIPTS_DIR = Path(__file__).resolve().parents[1] / "Scripts" / "system"
if str(SYSTEM_SCRIPTS_DIR) not in sys.path:
    sys.path.insert(0, str(SYSTEM_SCRIPTS_DIR))

import startup_apps


class StartupAppsTests(unittest.TestCase):
    def setUp(self):
        self._tmp = tempfile.TemporaryDirectory()
        self.root = Path(self._tmp.name)
        self.cfg_home = self.root / "config"
        self.sys_xdg = self.root / "etc-xdg"
        (self.cfg_home / "autostart").mkdir(parents=True)
        (self.sys_xdg / "autostart").mkdir(parents=True)
        self._env = mock.patch.dict(
            os.environ,
            {
                "XDG_CONFIG_HOME": str(self.cfg_home),
                "XDG_CONFIG_DIRS": str(self.sys_xdg),
                "XDG_CURRENT_DESKTOP": "Hyprland",
            },
        )
        self._env.start()

    def tearDown(self):
        self._env.stop()
        self._tmp.cleanup()

    def _write_desktop(self, base: Path, name: str, body: str) -> Path:
        path = base / "autostart" / name
        path.write_text(body, encoding="utf-8")
        return path

    def test_lists_user_and_relevant_system_entries(self):
        self._write_desktop(
            self.sys_xdg,
            "blueman.desktop",
            "[Desktop Entry]\nName=Blueman Applet\nComment=Bluetooth Manager\nExec=blueman-applet\n",
        )
        self._write_desktop(
            self.sys_xdg,
            "plasma-only.desktop",
            "[Desktop Entry]\nName=Plasma Shell\nOnlyShowIn=KDE;\nExec=plasmashell\n",
        )
        self._write_desktop(
            self.cfg_home,
            "custom-app.desktop",
            "[Desktop Entry]\nName=Custom Tool\nExec=custom-tool\n",
        )

        items = {item["id"]: item for item in startup_apps.list_entries()}
        self.assertIn("blueman.desktop", items)
        self.assertIn("custom-app.desktop", items)
        self.assertNotIn("plasma-only.desktop", items)
        self.assertEqual(items["blueman.desktop"]["source"], "system")
        self.assertTrue(items["blueman.desktop"]["enabled"])
        self.assertEqual(items["custom-app.desktop"]["source"], "user")

    def test_disable_and_reenable_system_entry_uses_and_cleans_override(self):
        self._write_desktop(
            self.sys_xdg,
            "nm-applet.desktop",
            "[Desktop Entry]\nName=Network\nComment=Manage networks\nExec=nm-applet\nNotShowIn=KDE;GNOME;\n",
        )

        res = startup_apps.set_enabled("nm-applet.desktop", False)
        self.assertTrue(res["ok"])
        override_path = self.cfg_home / "autostart" / "nm-applet.desktop"
        self.assertTrue(override_path.is_file())

        items = {item["id"]: item for item in startup_apps.list_entries()}
        self.assertEqual(items["nm-applet.desktop"]["source"], "override")
        self.assertFalse(items["nm-applet.desktop"]["enabled"])
        self.assertEqual(items["nm-applet.desktop"]["exec"], "nm-applet")

        res2 = startup_apps.set_enabled("nm-applet.desktop", True)
        self.assertTrue(res2["ok"])
        self.assertFalse(override_path.exists())
        items2 = {item["id"]: item for item in startup_apps.list_entries()}
        self.assertEqual(items2["nm-applet.desktop"]["source"], "system")
        self.assertTrue(items2["nm-applet.desktop"]["enabled"])

    def test_disable_custom_user_override_preserves_custom_exec(self):
        self._write_desktop(
            self.sys_xdg,
            "arch-update-tray.desktop",
            "[Desktop Entry]\nName=Arch Update\nExec=arch-update --tray\n",
        )
        self._write_desktop(
            self.cfg_home,
            "arch-update-tray.desktop",
            "[Desktop Entry]\nName=Cachy-Update\nExec=/bin/sh -c 'sleep 1; exec arch-update --tray'\n",
        )

        startup_apps.set_enabled("arch-update-tray.desktop", False)
        items = {item["id"]: item for item in startup_apps.list_entries()}
        self.assertFalse(items["arch-update-tray.desktop"]["enabled"])
        self.assertEqual(items["arch-update-tray.desktop"]["source"], "override")

        startup_apps.set_enabled("arch-update-tray.desktop", True)
        text = (self.cfg_home / "autostart" / "arch-update-tray.desktop").read_text(encoding="utf-8")
        self.assertIn("Exec=/bin/sh -c", text)


if __name__ == "__main__":
    unittest.main()
