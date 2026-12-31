import importlib.util
import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


REPO_QUICKSHELL = Path(__file__).resolve().parent.parent


class TestVeyraSysmonC(unittest.TestCase):
    def test_build_and_emit_valid_schemas(self) -> None:
        if not (shutil.which("gcc") or shutil.which("cc")):
            self.skipTest("No C compiler available")

        build_path = REPO_QUICKSHELL / "Scripts" / "system" / "sysmon" / "build.py"
        spec = importlib.util.spec_from_file_location("veyra_sysmon_build_test", build_path)
        assert spec and spec.loader
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        with tempfile.TemporaryDirectory() as tmp:
            binary = mod.ensure_built(output_dir=Path(tmp), force=True)
            self.assertIsNotNone(binary)
            assert binary is not None
            self.assertTrue(binary.is_file())

            # 1) --island --once
            res_island = subprocess.run(
                [str(binary), "--island", "--once"],
                capture_output=True,
                text=True,
                timeout=10,
                check=True,
            )
            island = json.loads(res_island.stdout.strip())
            for key in ("cpu", "cpuTemp", "ramUsed", "ramTotal", "swapUsed", "swapTotal", "diskUsed", "diskTotal", "uptime", "load", "processes", "rx", "tx", "gpu"):
                self.assertIn(key, island)
            self.assertIsInstance(island["processes"], list)
            self.assertGreater(island["ramTotal"], 0)

            # 2) --gpu-only --once
            res_gpu = subprocess.run(
                [str(binary), "--gpu-only", "--once"],
                capture_output=True,
                text=True,
                timeout=10,
                check=True,
            )
            gpu_data = json.loads(res_gpu.stdout.strip())
            self.assertEqual(list(gpu_data.keys()), ["gpu"])

            # 3) --lock 6000 --once
            res_lock = subprocess.run(
                [str(binary), "--lock", "6000", "--once"],
                capture_output=True,
                text=True,
                timeout=10,
                check=True,
            )
            lock_data = json.loads(res_lock.stdout.strip())
            self.assertIn("system", lock_data)
            for key in ("cpu_usage", "mem_used_gb", "mem_total_gb", "uptime"):
                self.assertIn(key, lock_data["system"])
            self.assertGreater(lock_data["system"]["mem_total_gb"], 0)


if __name__ == "__main__":
    unittest.main()
