import importlib.util
import unittest
from pathlib import Path
from PIL import Image


REPO_QUICKSHELL = Path(__file__).resolve().parent.parent


class TestPixelCompanionCats(unittest.TestCase):
    def test_shiero_and_kuro_sprite_sheets_have_16_distinct_frames(self) -> None:
        script_path = REPO_QUICKSHELL / "Scripts" / "pixel" / "generate_pixel_assets.py"
        spec = importlib.util.spec_from_file_location("generate_pixel_assets_test", script_path)
        assert spec and spec.loader
        mod = importlib.util.module_from_spec(spec)
        spec.loader.exec_module(mod)

        self.assertEqual(len(mod.SHIERO_FRAMES), 16)
        self.assertNotEqual(mod.SHIERO_PALETTE["F"], mod.KURO_PALETTE["F"])
        self.assertNotEqual(mod.SHIERO_PALETTE["E"], mod.KURO_PALETTE["E"])

        shiero_path = REPO_QUICKSHELL / "assets" / "pixel" / "shiero.png"
        kuro_path = REPO_QUICKSHELL / "assets" / "pixel" / "kuro.png"
        self.assertTrue(shiero_path.is_file())
        self.assertTrue(kuro_path.is_file())

        shiero_img = Image.open(shiero_path)
        kuro_img = Image.open(kuro_path)
        self.assertEqual(shiero_img.size, (384, 24))
        self.assertEqual(kuro_img.size, (384, 24))
        self.assertNotEqual(shiero_img.tobytes(), kuro_img.tobytes())

        for frame_idx in range(16):
            box = (frame_idx * 24, 0, (frame_idx + 1) * 24, 24)
            self.assertIsNotNone(shiero_img.crop(box).getbbox(), f"Empty Shiero frame {frame_idx}")
            self.assertIsNotNone(kuro_img.crop(box).getbbox(), f"Empty Kuro frame {frame_idx}")


if __name__ == "__main__":
    unittest.main()
