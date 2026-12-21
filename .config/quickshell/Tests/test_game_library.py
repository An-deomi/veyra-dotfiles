import json
import os
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "Scripts" / "system"))

import game_library


class GameLibraryTests(unittest.TestCase):
    def test_scan_steam_parses_and_filters_runtimes(self):
        with tempfile.TemporaryDirectory() as tmp:
            steam_root = Path(tmp) / "Steam"
            steamapps = steam_root / "steamapps"
            cache = steam_root / "appcache" / "librarycache"
            steamapps.mkdir(parents=True)
            cache.mkdir(parents=True)

            (steamapps / "appmanifest_374320.acf").write_text(
                '"AppState"\n{\n  "appid"\t"374320"\n  "name"\t"DARK SOULS™ III"\n}\n',
                encoding="utf-8",
            )
            (steamapps / "appmanifest_1493710.acf").write_text(
                '"AppState"\n{\n  "appid"\t"1493710"\n  "name"\t"Proton Experimental"\n}\n',
                encoding="utf-8",
            )
            (steamapps / "appmanifest_228980.acf").write_text(
                '"AppState"\n{\n  "appid"\t"228980"\n  "name"\t"Steamworks Common Redistributables"\n}\n',
                encoding="utf-8",
            )
            cover = cache / "374320_library_600x900.jpg"
            cover.write_bytes(b"jpg")

            games = game_library.scan_steam(steam_root)
            self.assertEqual(len(games), 1)
            self.assertEqual(games[0]["name"], "DARK SOULS™ III")
            self.assertEqual(games[0]["source"], "STEAM")
            self.assertEqual(games[0]["cover"], f"file://{cover}")
            self.assertEqual(games[0]["launchCmd"], ["steam", "steam://rungameid/374320"])

    def test_scan_heroic_sideload(self):
        with tempfile.TemporaryDirectory() as tmp:
            heroic = Path(tmp) / "heroic"
            sideload = heroic / "sideload_apps"
            sideload.mkdir(parents=True)
            (sideload / "library.json").write_text(
                json.dumps({
                    "games": [
                        {
                            "runner": "sideload",
                            "app_name": "abc123",
                            "title": "Touhou 6",
                            "is_installed": True,
                            "art_cover": "https://example.invalid/cover.png",
                        },
                        {
                            "runner": "sideload",
                            "app_name": "gone",
                            "title": "Uninstalled",
                            "is_installed": False,
                        },
                    ]
                }),
                encoding="utf-8",
            )
            games = game_library.scan_heroic(heroic)
            self.assertEqual(len(games), 1)
            self.assertEqual(games[0]["name"], "Touhou 6")
            self.assertEqual(games[0]["source"], "HEROIC")
            self.assertEqual(games[0]["launchCmd"], ["xdg-open", "heroic://launch/sideload/abc123"])

    def test_scan_cemu_prefers_base_title_over_update(self):
        with tempfile.TemporaryDirectory() as tmp:
            cemu = Path(tmp) / "Cemu"
            cemu.mkdir(parents=True)
            (cemu / "title_list_cache.xml").write_text(
                """<?xml version="1.0" encoding="UTF-8"?>
<title_list>
  <title titleId="0005000e101c9500" group_id="00001c95">
    <name>Zelda BotW</name>
    <path>/games/update</path>
  </title>
  <title titleId="00050000101c9500" group_id="00001c95">
    <name>Zelda BotW</name>
    <path>/games/base</path>
  </title>
</title_list>
""",
                encoding="utf-8",
            )
            games = game_library.scan_cemu(cemu)
            self.assertEqual(len(games), 1)
            self.assertEqual(games[0]["id"], "cemu:00050000101c9500")
            self.assertEqual(games[0]["launchCmd"], ["cemu", "-g", "/games/base"])

    def test_detect_active_and_log_session(self):
        with tempfile.TemporaryDirectory() as tmp:
            steam_root = Path(tmp) / "Steam"
            (steam_root / "steamapps").mkdir(parents=True)
            (steam_root / "steamapps" / "appmanifest_374320.acf").write_text(
                '"AppState" { "appid" "374320" "name" "Dark Souls III" }',
                encoding="utf-8",
            )
            self.assertEqual(
                game_library.detect_active_game("steam_app_374320", "", steam_root=steam_root),
                "Dark Souls III",
            )
            self.assertEqual(
                game_library.detect_active_game("Cemu", "Cemu 2.0 - Zelda BotW [US] [00050000101c9500]"),
                "Zelda BotW",
            )
            self.assertEqual(game_library.detect_active_game("kitty", "bash"), "")

            state_dir = Path(tmp) / "state"
            with mock.patch.dict(os.environ, {"XDG_STATE_HOME": str(state_dir)}):
                summary1 = game_library.log_session("Dark Souls III", 120, now_ts=1_700_000_000)
                summary2 = game_library.log_session("Zelda BotW", 60, now_ts=1_700_000_100)
                self.assertEqual(summary1["totalTodaySec"], 120)
                self.assertEqual(summary2["totalTodaySec"], 180)
                self.assertEqual(summary2["totalWeekSec"], 180)
                saved = json.loads((state_dir / "veyra" / "game_sessions.json").read_text(encoding="utf-8"))
                self.assertEqual(len(saved), 2)


if __name__ == "__main__":
    unittest.main()
