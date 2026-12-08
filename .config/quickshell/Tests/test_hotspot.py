import io
import json
import sys
import unittest
from pathlib import Path
from types import SimpleNamespace
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Modules/ControlCenter/scripts"))
import hotspot


class HotspotHelperTests(unittest.TestCase):
    def test_format_start_error_explains_no_ir_channel_conflict(self):
        log = (
            "wlan0 is already associated with channel 36 (5180.0 MHz)\n"
            "Adapter supports the AP on one channel only, following wlan0 to channel 36\n"
            "ERROR: Your adapter can not transmit to channel 36, frequency band 5GHz."
        )
        msg = hotspot.format_start_error(log, exit_code=1, wifi="wlan0")
        self.assertIn("channel 36 (5GHz)", msg)
        self.assertIn("2.4 GHz", msg)
        self.assertIn("wlan0", msg)

    def test_format_start_error_preserves_other_errors(self):
        self.assertEqual(hotspot.format_start_error("Custom failure", exit_code=1), "Custom failure")
        self.assertIn("exit code 2", hotspot.format_start_error("", exit_code=2))

    def test_vpn_regex_matches_cloudflare_warp(self):
        self.assertIsNotNone(hotspot.VPN_INTERFACE_RE.match("CloudflareWARP"))
        self.assertIsNotNone(hotspot.VPN_INTERFACE_RE.match("proton0"))
        self.assertIsNone(hotspot.VPN_INTERFACE_RE.match("wlan0"))

    def test_escape_wifi_qr(self):
        self.assertEqual(hotspot.escape_wifi_qr(r'My;Net:Name,"1"\x'), r'My\;Net\:Name\,\"1\"\\x')

    def test_parse_station_dump_extracts_signal_traffic_and_duration(self):
        sample = (
            "Station f8:54:f6:40:84:5b (on ap0)\n"
            "\trx bytes:\t7243898\n"
            "\ttx bytes:\t92653441\n"
            "\tsignal:  \t-27 [-27, -27] dBm\n"
            "\tconnected time:\t1503 seconds\n"
        )
        with patch.object(hotspot.shutil, "which", return_value="/usr/bin/iw"), \
             patch.object(hotspot, "run", return_value=SimpleNamespace(returncode=0, stdout=sample, stderr="")):
            stations = hotspot.parse_station_dump("ap0")
        self.assertIn("f8:54:f6:40:84:5b", stations)
        st = stations["f8:54:f6:40:84:5b"]
        self.assertEqual(st["signal"], -27)
        self.assertEqual(st["signalQuality"], "Excellent")
        self.assertEqual(st["rxBytes"], 7243898)
        self.assertEqual(st["txBytes"], 92653441)
        self.assertEqual(st["connectedSeconds"], 1503)

    def test_wifi_channel_ap_check_flags_single_channel_no_ir_and_24ghz_option(self):
        dev_out = (
            "Interface wlan0\n"
            "\tssid Error-cafee2\n"
            "\twiphy 0\n"
            "\tchannel 36 (5180 MHz), width: 80 MHz, center1: 5210 MHz\n"
        )
        phy_out = (
            "\tBand 2:\n"
            "\t\t* 5180.0 MHz [36] (22.0 dBm) (no IR)\n"
            "\tvalid interface combinations:\n"
            "\t\t * #{ managed } <= 1, #{ AP, P2P-client } <= 1,\n"
            "\t\t   total <= 3, #channels <= 1\n"
            "\tHT Capability overrides:\n"
        )
        with patch.object(hotspot.shutil, "which", return_value="/usr/bin/iw"), \
             patch.object(hotspot, "active_wifi_connection", return_value="Error-cafee2"), \
             patch.object(hotspot, "ssid_has_24ghz_ap", return_value=True), \
             patch.object(hotspot, "run", side_effect=[
                 SimpleNamespace(returncode=0, stdout=dev_out, stderr=""),
                 SimpleNamespace(returncode=0, stdout=phy_out, stderr=""),
             ]):
            st = hotspot.wifi_channel_status("wlan0")
        self.assertFalse(st["ok"])
        self.assertTrue(st["blockedNoIr"])
        self.assertTrue(st["canSwitchTo24GHz"])
        self.assertEqual(st["activeConnection"], "Error-cafee2")
        self.assertIn("channel 36", st["detail"])

    def test_wifi_channel_ap_check_allows_24ghz_channel(self):
        dev_out = (
            "Interface wlan0\n"
            "\twiphy 0\n"
            "\tchannel 3 (2422 MHz), width: 20 MHz, center1: 2422 MHz\n"
        )
        phy_out = (
            "\tBand 1:\n"
            "\t\t* 2422.0 MHz [3] (22.0 dBm)\n"
            "\tvalid interface combinations:\n"
            "\t\t * #{ managed } <= 1, #{ AP } <= 1,\n"
            "\t\t   total <= 3, #channels <= 1\n"
            "\tHT Capability overrides:\n"
        )
        with patch.object(hotspot.shutil, "which", return_value="/usr/bin/iw"), \
             patch.object(hotspot, "run", side_effect=[
                 SimpleNamespace(returncode=0, stdout=dev_out, stderr=""),
                 SimpleNamespace(returncode=0, stdout=phy_out, stderr=""),
             ]):
            res = hotspot.wifi_channel_ap_check("wlan0")
        self.assertIsNotNone(res)
        self.assertTrue(res["ok"])
        self.assertIn("channel 3", res["detail"])

    def test_set_cfg_creates_missing_profile(self):
        calls = []

        def fake_run(cmd, timeout=10, input_text=None):
            calls.append(cmd)
            return SimpleNamespace(returncode=0, stdout="", stderr="")

        buf = io.StringIO()
        with patch.object(hotspot, "nm_get", return_value=""), \
             patch.object(hotspot, "run", side_effect=fake_run), \
             patch.object(hotspot, "running_instances", return_value=[]), \
             patch.object(hotspot, "is_active", return_value=False), \
             patch.object(hotspot, "invalidate_qr_cache"), \
             patch.object(sys, "stdout", buf):
            hotspot.set_cfg("FreshProfile", "MyHotspot", "supersecret")
        out = json.loads(buf.getvalue())
        self.assertTrue(out["success"])
        self.assertEqual(calls[0][:3], ["nmcli", "connection", "add"])
        self.assertIn("FreshProfile", calls[0])

    def test_set_cfg_stdin_reads_json_payload(self):
        recorded = []
        with patch.object(hotspot, "set_cfg", side_effect=lambda p, s, k: recorded.append((p, s, k))), \
             patch.object(sys, "stdin", io.StringIO(json.dumps({"profile": "P1", "ssid": "Net", "psk": "12345678"}))):
            hotspot.set_cfg_stdin()
        self.assertEqual(recorded, [("P1", "Net", "12345678")])


if __name__ == "__main__":
    unittest.main()
