import io
import json
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Modules/ControlCenter/scripts"))
import wifi
import bluetooth


class WifiHelperTests(unittest.TestCase):
    def test_freq_to_band(self):
        self.assertEqual(wifi._freq_to_band("2422 MHz"), "2.4 GHz")
        self.assertEqual(wifi._freq_to_band("5180 MHz"), "5 GHz")
        self.assertEqual(wifi._freq_to_band("6155 MHz"), "6 GHz")
        self.assertEqual(wifi._freq_to_band("--"), "")

    def test_looks_like_vpn_includes_cloudflare_warp_and_skips_killswitch(self):
        self.assertTrue(wifi._looks_like_vpn("CloudflareWARP", "tun", "CloudflareWARP"))
        self.assertTrue(wifi._looks_like_vpn("proton0", "tun", "ProtonVPN"))
        self.assertFalse(wifi._looks_like_vpn("pvpn-killswitch", "dummy", "pvpn-ipv6leak-protection killswitch"))
        self.assertFalse(wifi._looks_like_vpn("wlan0", "wifi", "HomeWifi"))

    def test_list_networks_merges_dual_band_ssids(self):
        scan_out = (
            "Error-cafee2:80: :WPA2:2422 MHz\n"
            "Error-cafee2:70:*:WPA2:5180 MHz\n"
            "CafeGuest:60: :--:2437 MHz\n"
        )
        saved = {
            "Error-cafee2": {
                "ssid": "Error-cafee2",
                "profile_uuid": "11111111-2222-3333-4444-555555555555",
                "can_change_password": True,
                "has_password": True,
            }
        }
        with patch.object(wifi, "run", return_value=SimpleNamespace(returncode=0, stdout=scan_out, stderr="")):
            nets = wifi.list_networks(False, saved)
        self.assertEqual(len(nets), 2)
        first = nets[0]
        self.assertEqual(first["ssid"], "Error-cafee2")
        self.assertTrue(first["active"])
        self.assertEqual(first["signal"], 80)
        self.assertEqual(first["bands"], ["2.4 GHz", "5 GHz"])
        self.assertEqual(first["active_band"], "5 GHz")
        self.assertEqual(nets[1]["security"], "")
        self.assertEqual(nets[1]["bands"], ["2.4 GHz"])

    def test_escape_wifi_qr(self):
        self.assertEqual(wifi.escape_wifi_qr('A;B:C,"D"\\E'), r'A\;B\:C\,\"D\"\\E')


class BluetoothHelperTests(unittest.TestCase):
    def test_rfkill_bluetooth_state_parses_soft_and_hard_blocks(self):
        soft_out = "2: dell-bluetooth: Bluetooth\n\tSoft blocked: yes\n\tHard blocked: no\n"
        with patch.object(bluetooth.shutil, "which", return_value="/usr/bin/rfkill"), \
             patch.object(bluetooth.subprocess, "run", return_value=SimpleNamespace(returncode=0, stdout=soft_out, stderr="")):
            self.assertEqual(bluetooth.rfkill_bluetooth_state(), (True, True, False))

        hard_out = "2: dell-bluetooth: Bluetooth\n\tSoft blocked: no\n\tHard blocked: yes\n"
        with patch.object(bluetooth.shutil, "which", return_value="/usr/bin/rfkill"), \
             patch.object(bluetooth.subprocess, "run", return_value=SimpleNamespace(returncode=0, stdout=hard_out, stderr="")):
            self.assertEqual(bluetooth.rfkill_bluetooth_state(), (True, False, True))

    def test_device_type_and_rssi_labels(self):
        self.assertEqual(bluetooth._device_type_label("audio-headset"), "Headphones")
        self.assertEqual(bluetooth._device_type_label("input-keyboard"), "Keyboard")
        self.assertEqual(bluetooth._device_type_label("input-gaming"), "Controller")
        self.assertEqual(bluetooth._rssi_label(-45), "Very close")
        self.assertEqual(bluetooth._rssi_label(-68), "Nearby")
        self.assertEqual(bluetooth._rssi_label(-85), "Far")

    def test_do_remove_validates_mac_and_emits_json(self):
        buf = io.StringIO()
        with patch.object(sys, "stdout", buf):
            code = bluetooth.do_remove("not-a-mac")
        self.assertEqual(code, 1)
        payload = json.loads(buf.getvalue())
        self.assertFalse(payload["ok"])

        buf2 = io.StringIO()
        before = {"devices": [{"mac": "AA:BB:CC:DD:EE:FF", "name": "Buds"}]}
        after = {"devices": []}
        with patch.object(bluetooth, "get_devices", side_effect=[before, after]), \
             patch.object(bluetooth, "_run_ctl", return_value=SimpleNamespace(returncode=0, stdout="Device has been removed", stderr="")), \
             patch.object(sys, "stdout", buf2):
            code2 = bluetooth.do_remove("AA:BB:CC:DD:EE:FF")
        self.assertEqual(code2, 0)
        payload2 = json.loads(buf2.getvalue())
        self.assertTrue(payload2["ok"])
        self.assertIn("Buds", payload2["message"])


if __name__ == "__main__":
    unittest.main()
