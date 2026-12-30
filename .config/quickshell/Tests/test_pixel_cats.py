import ast
import struct
import unittest
from pathlib import Path


REPO_QUICKSHELL = Path(__file__).resolve().parent.parent


def _read_png_dimensions(path: Path) -> tuple[int, int]:
    data = path.read_bytes()
    if len(data) < 24 or data[:8] != b"\x89PNG\r\n\x1a\n":
        raise AssertionError(f"{path} is not a valid PNG file")
    chunk_len, chunk_type = struct.unpack(">I4s", data[8:16])
    if chunk_type != b"IHDR" or chunk_len != 13:
        raise AssertionError(f"{path} missing valid IHDR chunk")
    width, height = struct.unpack(">II", data[16:24])
    return width, height


class TestPixelCompanionCats(unittest.TestCase):
    def test_shiero_and_kuro_sprite_sheets_have_16_distinct_frames(self) -> None:
        script_path = REPO_QUICKSHELL / "Scripts" / "pixel" / "generate_pixel_assets.py"
        tree = ast.parse(script_path.read_text(encoding="utf-8"), filename=str(script_path))
        names = set()
        for node in tree.body:
            if isinstance(node, ast.Assign):
                for target in node.targets:
                    if isinstance(target, ast.Name):
                        names.add(target.id)
            elif isinstance(node, ast.AnnAssign) and isinstance(node.target, ast.Name):
                names.add(node.target.id)
        self.assertIn("SHIERO_PALETTE", names)
        self.assertIn("KURO_PALETTE", names)
        self.assertIn("SHIERO_FRAMES", names)

        shiero_path = REPO_QUICKSHELL / "assets" / "pixel" / "shiero.png"
        kuro_path = REPO_QUICKSHELL / "assets" / "pixel" / "kuro.png"
        self.assertTrue(shiero_path.is_file())
        self.assertTrue(kuro_path.is_file())

        self.assertEqual(_read_png_dimensions(shiero_path), (384, 24))
        self.assertEqual(_read_png_dimensions(kuro_path), (384, 24))
        self.assertNotEqual(shiero_path.read_bytes(), kuro_path.read_bytes())

        try:
            from PIL import Image
        except ImportError:
            return

        shiero_img = Image.open(shiero_path)
        kuro_img = Image.open(kuro_path)
        for frame_idx in range(16):
            box = (frame_idx * 24, 0, (frame_idx + 1) * 24, 24)
            self.assertIsNotNone(shiero_img.crop(box).getbbox(), f"Empty Shiero frame {frame_idx}")
            self.assertIsNotNone(kuro_img.crop(box).getbbox(), f"Empty Kuro frame {frame_idx}")


if __name__ == "__main__":
    unittest.main()
