import importlib.util
import json
import os
import tempfile
import unittest
from pathlib import Path
from unittest import mock


REPO_QUICKSHELL = Path(__file__).resolve().parent.parent


def _load_module(name: str, rel_path: str):
    path = REPO_QUICKSHELL / rel_path
    spec = importlib.util.spec_from_file_location(name, path)
    assert spec and spec.loader
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


class TestHypridleSettings(unittest.TestCase):
    SAMPLE_CONF = """general {
  lock_cmd = loginctl lock-session
}

# Auto-dim disabled; uncomment and adjust timeout (seconds) to re-enable.
# listener {
#   timeout = 300
#   on-timeout = brightnessctl -s set 15% 2>/dev/null || true
#   on-resume = brightnessctl -r 2>/dev/null || true
# }

listener {
  timeout = 300
  on-timeout = loginctl lock-session
}

listener {
  timeout = 480
  on-timeout = hyprctl dispatch 'hl.dsp.dpms({action = "off"})'
  on-resume = hyprctl dispatch 'hl.dsp.dpms({action = "on"})'
}

listener {
  timeout = 600
  on-timeout = systemctl suspend
  on-resume = hyprctl dispatch 'hl.dsp.dpms({action = "on"})'
}
"""

    def setUp(self) -> None:
        self.mod = _load_module("hypridle_settings_test", "Scripts/system/hypridle_settings.py")

    def test_inspect_and_toggle_auto_dim_and_battery_suspend(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            tmp_path = Path(tmp)
            conf = tmp_path / "hypridle.conf"
            conf.write_text(self.SAMPLE_CONF, encoding="utf-8")

            with mock.patch.object(Path, "home", return_value=tmp_path), mock.patch.object(
                self.mod, "restart_hypridle", return_value="Restart skipped in test."
            ):
                initial = self.mod.inspect_config(conf)
                self.assertTrue(initial["ok"])
                self.assertTrue(initial["auto_dim_supported"])
                self.assertFalse(initial["auto_dim_enabled"])
                self.assertTrue(initial["battery_suspend_supported"])
                self.assertFalse(initial["suspend_on_battery_only"])

                enabled = self.mod.apply_changes(
                    conf,
                    {"lock": 5, "screen_off": 8, "suspend": 15},
                    [],
                    suspend_on_battery_only=True,
                    auto_dim_enabled=True,
                    dim_minutes=2,
                )
                self.assertTrue(enabled["ok"])
                self.assertTrue(enabled["auto_dim_enabled"])
                self.assertEqual(enabled["dim_minutes"], 2)
                self.assertTrue(enabled["suspend_on_battery_only"])
                self.assertEqual(enabled["actions"]["suspend"]["minutes"], 15)
                text = conf.read_text(encoding="utf-8")
                self.assertIn("Discharging", text)
                self.assertIn("timeout = 120", text)

                disabled = self.mod.apply_changes(
                    conf,
                    {},
                    [],
                    suspend_on_battery_only=False,
                    auto_dim_enabled=False,
                )
                self.assertTrue(disabled["ok"])
                self.assertFalse(disabled["auto_dim_enabled"])
                self.assertFalse(disabled["suspend_on_battery_only"])
                text_after = conf.read_text(encoding="utf-8")
                self.assertNotIn("Discharging", text_after)
                self.assertIn("on-timeout = systemctl suspend", text_after)


class TestManageHyprDesktop(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = _load_module("manage_hypr_desktop_test", "Scripts/system/manage_hypr_desktop.py")

    def test_monitor_snapshot_revert_and_confirm(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = {
                "XDG_CONFIG_HOME": str(Path(tmp) / "config"),
                "XDG_STATE_HOME": str(Path(tmp) / "state"),
                "HOME": tmp,
            }
            with mock.patch.dict(os.environ, env, clear=False), mock.patch.object(
                self.mod.subprocess,
                "run",
                return_value=mock.Mock(returncode=0, stdout="", stderr=""),
            ):
                monitors_path = self.mod.config_home() / "hypr" / "monitors.lua"
                revert_path = self.mod.state_home() / "veyra" / "monitors_revert.json"
                monitors_path.parent.mkdir(parents=True, exist_ok=True)
                original = "-- Original monitors\nhl.config({ monitor = { 'eDP-1,preferred,auto,1' } })\n"
                monitors_path.write_text(original, encoding="utf-8")

                payload = json.dumps([
                    {
                        "output": "eDP-1",
                        "mode": "1920x1080@60.00Hz",
                        "position": "0x0",
                        "scale": 1.25,
                        "transform": 0,
                        "vrr": 0,
                    }
                ])
                with mock.patch.object(self.mod.sys, "stdin", new=mock.Mock(read=lambda: payload)):
                    saved = self.mod.save_monitors(apply=True)
                self.assertTrue(saved["ok"])
                self.assertTrue(revert_path.is_file())
                self.assertIn("1.25", monitors_path.read_text(encoding="utf-8"))

                reverted = self.mod.revert_monitors()
                self.assertTrue(reverted["ok"])
                self.assertEqual(monitors_path.read_text(encoding="utf-8"), original)
                self.assertFalse(revert_path.is_file())

                # Test confirm removes snapshot without reverting
                with mock.patch.object(self.mod.sys, "stdin", new=mock.Mock(read=lambda: payload)):
                    self.mod.save_monitors(apply=True)
                self.assertTrue(revert_path.is_file())
                confirmed = self.mod.confirm_monitors()
                self.assertTrue(confirmed["ok"])
                self.assertFalse(revert_path.is_file())
                self.assertIn("1.25", monitors_path.read_text(encoding="utf-8"))

    def test_session_read_and_save(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            env = {
                "XDG_CONFIG_HOME": str(Path(tmp) / "config"),
                "XDG_STATE_HOME": str(Path(tmp) / "state"),
                "HOME": tmp,
            }
            with mock.patch.dict(os.environ, env, clear=False), mock.patch.object(
                self.mod.subprocess,
                "run",
                return_value=mock.Mock(returncode=0, stdout="", stderr=""),
            ):
                payload = json.dumps({
                    "gpuProfile": "nvidia-only",
                    "useUwsm": True,
                    "noHardwareCursors": True,
                    "primaryMonitor": "DP-1",
                    "persistentWorkspaces": 5,
                })
                with mock.patch.object(self.mod.sys, "stdin", new=mock.Mock(read=lambda: payload)):
                    res = self.mod.save_session_settings()
                self.assertTrue(res["ok"])
                uwsm_local = self.mod.config_home() / "uwsm" / "env.local"
                self.assertTrue(uwsm_local.is_file())
                self.assertIn("LIBVA_DRIVER_NAME=nvidia", uwsm_local.read_text(encoding="utf-8"))
                userprefs_local = self.mod.config_home() / "hypr" / "userprefs.local.lua"
                self.assertTrue(userprefs_local.is_file())
                self.assertIn("use_uwsm = true", userprefs_local.read_text(encoding="utf-8"))

                loaded = self.mod.read_session_settings()
                self.assertEqual(loaded["gpuProfile"], "nvidia-only")
                self.assertTrue(loaded["useUwsm"])


class TestUpdateVeyraPrefsHypr057(unittest.TestCase):
    def setUp(self) -> None:
        self.mod = _load_module("update_veyra_prefs_test", "Core/Services/scripts/update_veyra_prefs.py")

    def test_validates_and_writes_new_hyprland_057_keys(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            cfg = Path(tmp) / "config"
            target = cfg / "hypr" / "veyra-settings.lua"
            payload = json.dumps({
                "blur_variant": "acrylic",
                "anim_curve": "silk",
                "anim_window_style": "gnomed",
                "anim_workspace_style": "slidefadevert 20%",
                "anim_special_style": "slidevert",
                "anim_layer_style": "popin 90%",
                "anim_workspace_wraparound": True,
                "anim_manual_resizes": True,
                "anim_mouse_dragging": False,
                "keyboard_options": "grp:alt_shift_toggle,caps:escape",
                "repeat_rate": 45,
                "repeat_delay": 250,
                "numlock_by_default": True,
                "no_hardware_cursors": True,
                "primary_monitor": "DP-2",
                "persistent_workspaces": 4,
                "gesture_workspace_enabled": False,
                "gesture_workspace_invert": True,
            })
            with mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": str(cfg)}, clear=False), mock.patch.object(
                self.mod.sys, "argv", ["update_veyra_prefs.py", payload]
            ):
                self.mod.main()

            self.assertTrue(target.is_file())
            rendered = target.read_text(encoding="utf-8")
            self.assertIn('blur_variant = "acrylic",', rendered)
            self.assertIn('anim_curve = "silk",', rendered)
            self.assertIn('anim_special_style = "slidevert",', rendered)
            self.assertIn('anim_layer_style = "popin 90%",', rendered)
            self.assertIn("anim_workspace_wraparound = true,", rendered)
            self.assertIn("anim_manual_resizes = true,", rendered)
            self.assertIn("anim_mouse_dragging = false,", rendered)
            self.assertIn('keyboard_options = "grp:alt_shift_toggle,caps:escape",', rendered)
            self.assertIn("repeat_rate = 45,", rendered)
            self.assertIn("persistent_workspaces = 4,", rendered)
            self.assertIn("gesture_workspace_enabled = false,", rendered)
            self.assertIn("gesture_workspace_invert = true,", rendered)


if __name__ == "__main__":
    unittest.main()
