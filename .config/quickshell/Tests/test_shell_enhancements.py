import json
import os
import sys
import tempfile
import unittest
import wave
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Modules" / "ControlCenter" / "scripts"))
sys.path.insert(0, str(ROOT / "Scripts" / "theme"))
sys.path.insert(0, str(ROOT / "Scripts" / "music"))
sys.path.insert(0, str(ROOT / "Scripts" / "pixel"))

import audio
import fetch_lyrics
import generate_sfx
import vibe_manager
import vpn


class ShellEnhancementsTests(unittest.TestCase):
    def test_vpn_skips_killswitch_and_selects_proton0(self):
        sample = "\n".join([
            "Xiaomi 11T Pro:802-11-wireless:wlan0:activated",
            "pvpn-killswitch-ipv6:dummy:ipv6leakintrf0:activated",
            "ProtonVPN NL#960:wireguard:proton0:activated",
            "ProtonVPN US#12:wireguard::",
        ])
        parsed = vpn.parse_connections(sample)
        self.assertTrue(parsed["active"])
        self.assertEqual(parsed["name"], "ProtonVPN NL#960")
        self.assertEqual(parsed["device"], "proton0")
        self.assertEqual(len(parsed["profiles"]), 2)

    def test_vibe_manager_seeds_saves_and_deletes(self):
        with tempfile.TemporaryDirectory() as tmp:
            cfg_dir = Path(tmp) / "config"
            state_dir = Path(tmp) / "state"
            presets = cfg_dir / "quickshell" / "theme-presets"
            presets.mkdir(parents=True)
            (presets / "zelda.json").write_text(
                json.dumps({
                    "name": "zelda",
                    "bg": "#120e03",
                    "fg": "#ede1ca",
                    "accent": "#efc100",
                    "accentComplementary": "#9ccc89",
                }),
                encoding="utf-8",
            )
            with mock.patch.dict(os.environ, {"XDG_CONFIG_HOME": str(cfg_dir), "XDG_STATE_HOME": str(state_dir)}):
                vibes = vibe_manager.load_vibes()
                self.assertEqual(len(vibes), 1)
                self.assertEqual(vibes[0]["shader"], "warm")
                self.assertTrue(vibes[0]["builtin"])

                saved = vibe_manager.save_vibe({
                    "name": "Late Night",
                    "bg": "#0a0a0f",
                    "fg": "#f0f0f4",
                    "accent": "#ff7ab0",
                    "accentComplementary": "#6bc6a7",
                    "shader": "crt",
                    "cavaStyle": "mirror",
                })
                self.assertFalse(saved["builtin"])
                self.assertEqual(len(vibe_manager.load_vibes()), 2)

                # Builtin cannot be deleted
                self.assertFalse(vibe_manager.delete_vibe("preset-zelda")["ok"])
                # Custom can be deleted
                self.assertTrue(vibe_manager.delete_vibe(saved["id"])["ok"])
                self.assertEqual(len(vibe_manager.load_vibes()), 1)

    def test_fetch_lyrics_lrc_parser_and_cache_key(self):
        lrc = "[00:01.50]First line\n[00:10.250][00:20.00]Chorus\n[00:05.00]Second line\n"
        parsed = fetch_lyrics.parse_lrc(lrc)
        self.assertEqual([item["ms"] for item in parsed], [1500, 5000, 10250, 20000])
        self.assertEqual(parsed[2]["text"], "Chorus")
        self.assertEqual(
            fetch_lyrics.cache_key("Miku ", "World is Mine"),
            fetch_lyrics.cache_key("miku", "world is mine"),
        )

    def test_audio_cycle_default_rotates_sinks(self):
        fake_sinks = [
            {"name": "sink_a", "description": "Speakers"},
            {"name": "sink_b", "description": "Headphones"},
        ]

        class _Res:
            def __init__(self, stdout, rc=0):
                self.stdout = stdout
                self.stderr = ""
                self.returncode = rc

        calls = []

        def fake_run(cmd):
            calls.append(cmd)
            if cmd[:2] == ["pactl", "get-default-sink"]:
                return _Res("sink_a\n")
            return _Res("", 0)

        with mock.patch.object(audio, "pj", return_value=fake_sinks), mock.patch.object(audio, "run", side_effect=fake_run):
            res = audio.cycle_default("out")
            self.assertTrue(res["ok"])
            self.assertEqual(res["default"], "sink_b")
            self.assertEqual(res["desc"], "Headphones")
            self.assertIn(["pactl", "set-default-sink", "sink_b"], calls)

    def test_generate_sfx_writes_valid_wavs(self):
        with tempfile.TemporaryDirectory() as tmp:
            out_dir = Path(tmp) / "sfx"
            created = generate_sfx.generate_all(out_dir=out_dir)
            self.assertEqual(len(created), 10)
            # Idempotent second pass writes zero files
            self.assertEqual(len(generate_sfx.generate_all(out_dir=out_dir)), 0)
            for wav_path in created:
                with wave.open(str(wav_path), "rb") as wf:
                    self.assertEqual(wf.getnchannels(), 1)
                    self.assertEqual(wf.getsampwidth(), 2)
                    self.assertEqual(wf.getframerate(), 44100)
                    self.assertGreater(wf.getnframes(), 100)

    def test_parse_ethernet_devices_prefers_connected(self):
        sample = "\n".join([
            "wlan0:wifi:connected:HomeWifi",
            "enp2s0:ethernet:unavailable:--",
            "enp3s0:ethernet:connected:Wired connection 1",
        ])
        parsed = vpn.parse_ethernet_devices(sample)
        self.assertTrue(parsed["available"])
        self.assertTrue(parsed["connected"])
        self.assertEqual(parsed["device"], "enp3s0")
        self.assertEqual(parsed["connection"], "Wired connection 1")

        unplugged = "\n".join([
            "wlan0:wifi:connected:HomeWifi",
            "enp2s0:ethernet:unavailable:--",
        ])
        parsed_unplugged = vpn.parse_ethernet_devices(unplugged)
        self.assertTrue(parsed_unplugged["available"])
        self.assertFalse(parsed_unplugged["connected"])
        self.assertEqual(parsed_unplugged["device"], "enp2s0")
        self.assertEqual(parsed_unplugged["connection"], "")


if __name__ == "__main__":
    unittest.main()
