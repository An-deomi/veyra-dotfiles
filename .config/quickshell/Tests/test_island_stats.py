import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "Scripts" / "system"))
import island_stats


class IslandStatsHardwareTests(unittest.TestCase):
    def test_cpu_temp_supports_amd_k10temp_and_zenpower(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            hw = Path(tmp) / "hwmon0"
            hw.mkdir()
            (hw / "name").write_text("k10temp\n", encoding="utf-8")
            (hw / "temp1_input").write_text("54321\n", encoding="utf-8")

            with mock.patch.object(island_stats.glob, "glob", side_effect=lambda pat: [str(hw)] if "hwmon" in pat else []):
                self.assertEqual(island_stats.cpu_temp(), 54)

            (hw / "name").write_text("zenpower\n", encoding="utf-8")
            (hw / "temp1_input").write_text("61800\n", encoding="utf-8")
            with mock.patch.object(island_stats.glob, "glob", side_effect=lambda pat: [str(hw)] if "hwmon" in pat else []):
                self.assertEqual(island_stats.cpu_temp(), 62)

    def test_find_amd_prefers_largest_vram_and_queries_sysfs(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            igpu = root / "0000:04:00.0"
            dgpu = root / "0000:01:00.0"
            for dev, vram_bytes, busy, temp_mc in (
                (igpu, 512 * 1024 * 1024, "12", "45000"),
                (dgpu, 8192 * 1024 * 1024, "68", "63400"),
            ):
                (dev / "hwmon" / "hwmon3").mkdir(parents=True)
                (dev / "vendor").write_text("0x1002\n", encoding="utf-8")
                (dev / "class").write_text("0x030000\n", encoding="utf-8")
                (dev / "gpu_busy_percent").write_text(f"{busy}\n", encoding="utf-8")
                (dev / "mem_info_vram_used").write_text(f"{2048 * 1024 * 1024}\n", encoding="utf-8")
                (dev / "mem_info_vram_total").write_text(f"{vram_bytes}\n", encoding="utf-8")
                (dev / "hwmon" / "hwmon3" / "temp1_input").write_text(f"{temp_mc}\n", encoding="utf-8")

            real_glob = island_stats.glob.glob

            def fake_glob(pat: str):
                if pat == "/sys/bus/pci/devices/*":
                    return [str(igpu), str(dgpu)]
                return real_glob(pat)

            with mock.patch.object(island_stats.glob, "glob", side_effect=fake_glob):
                vendor, dev = island_stats.find_gpu()
                self.assertEqual(vendor, "amd")
                self.assertEqual(dev, str(dgpu))

                stats = island_stats.amd_query(dev)
                self.assertEqual(
                    stats,
                    {
                        "state": "on",
                        "util": 68,
                        "temp": 63,
                        "memUsed": 2048,
                        "memTotal": 8192,
                    },
                )


if __name__ == "__main__":
    unittest.main()
