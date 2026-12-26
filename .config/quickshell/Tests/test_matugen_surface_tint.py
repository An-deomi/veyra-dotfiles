import contextlib
import io
import json
import math
import os
import sys
import tempfile
import types
import unittest
from pathlib import Path
from unittest import mock

QUICKSHELL_DIR = Path(__file__).resolve().parents[1]
THEME_SCRIPTS = QUICKSHELL_DIR / "Scripts" / "theme"
SYSTEM_SCRIPTS = QUICKSHELL_DIR / "Scripts" / "system"

for p in (str(THEME_SCRIPTS), str(SYSTEM_SCRIPTS)):
    if p not in sys.path:
        sys.path.insert(0, p)

import matugen_palette as mp
import rice_profile_manager as rpm
from color_utils import contrast_ratio


def _make_sample_dark(primary: str, on_surface: str = "#e6e1e5", base: tuple[str, ...] | None = None) -> dict[str, str]:
    vals = base or (
        "#0e0d0c",
        "#141210",
        "#141210",
        "#141210",
        "#1c1a17",
        "#211f1b",
        "#2b2824",
        "#35322d",
        "#3a3731",
    )
    return {
        "m3_surface_container_lowest": vals[0],
        "m3_background": vals[1],
        "m3_surface_dim": vals[2],
        "m3_surface": vals[3],
        "m3_surface_container_low": vals[4],
        "m3_surface_container": vals[5],
        "m3_surface_container_high": vals[6],
        "m3_surface_container_highest": vals[7],
        "m3_surface_bright": vals[8],
        "m3_primary": primary,
        "m3_on_surface": on_surface,
        "m3_secondary": "#ccc2dc",
        "m3_tertiary": "#efb8c8",
    }


def _make_sample_light(primary: str = "#6750a4") -> dict[str, str]:
    return {
        "m3_surface_container_lowest": "#ffffff",
        "m3_background": "#fef7ff",
        "m3_surface_dim": "#ded8e1",
        "m3_surface": "#fef7ff",
        "m3_surface_container_low": "#f7f2fa",
        "m3_surface_container": "#f3edf7",
        "m3_surface_container_high": "#ece6f0",
        "m3_surface_container_highest": "#e6e0e9",
        "m3_surface_bright": "#fef7ff",
        "m3_primary": primary,
        "m3_on_surface": "#1d1b20",
    }


def _rgb_tuple(hex_color: str) -> tuple[int, int, int]:
    h = hex_color.lstrip("#")
    return int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)


class MatugenSurfaceTintTests(unittest.TestCase):
    def setUp(self) -> None:
        self._orig_mem_cache = dict(mp._MEM_CACHE)
        self._orig_disk_path = mp._DISK_LOADED_PATH
        mp._MEM_CACHE.clear()
        mp._DISK_LOADED_PATH = None

    def tearDown(self) -> None:
        mp._MEM_CACHE.clear()
        mp._MEM_CACHE.update(self._orig_mem_cache)
        mp._DISK_LOADED_PATH = self._orig_disk_path

    def test_dark_lift_and_primary_tint_without_mutating_input_or_non_surfaces(self) -> None:
        raw = _make_sample_dark("#f8d66f", on_surface="#e9e2d6")
        snapshot = dict(raw)

        tinted = mp.tint_dark_surfaces(raw, "scheme-fidelity", contrast=0.0, strength=1.0)
        self.assertEqual(raw, snapshot, "Input palette must not be mutated")

        for non_surface in ("m3_primary", "m3_on_surface", "m3_secondary", "m3_tertiary"):
            self.assertEqual(tinted[non_surface], raw[non_surface])

        for role in mp._DARK_SURFACE_SPEC:
            raw_L, raw_a, raw_b = mp._hex_to_oklab(raw[role])
            new_L, new_a, new_b = mp._hex_to_oklab(tinted[role])
            self.assertGreater(new_L, raw_L, f"{role} should lift in OKLab L")
            self.assertGreater(
                math.hypot(new_a, new_b),
                math.hypot(raw_a, raw_b),
                f"{role} should carry more chroma toward primary",
            )

    def test_off_subtle_rich_scaling_and_lightness_cap(self) -> None:
        raw = _make_sample_dark("#a77ef5")
        off = mp.tint_dark_surfaces(raw, "scheme-fidelity", strength=0.0)
        subtle = mp.tint_dark_surfaces(raw, "scheme-fidelity", strength=1.0)
        rich = mp.tint_dark_surfaces(raw, "scheme-fidelity", strength=1.5)

        self.assertEqual(off, raw)
        for role in mp._DARK_SURFACE_SPEC:
            sL, sa, sb = mp._hex_to_oklab(subtle[role])
            rL, ra, rb = mp._hex_to_oklab(rich[role])
            orig_L, _, _ = mp._hex_to_oklab(raw[role])
            self.assertGreater(
                math.hypot(ra, rb),
                math.hypot(sa, sb),
                f"Rich should deepen tint chroma on {role}",
            )
            self.assertLessEqual(rL, sL + 0.005, f"Rich should not wash out lightness on {role}")
            self.assertLessEqual(rL, orig_L + 0.065 + 0.01, f"Lightness lift cap respected on {role}")

    def test_light_mode_untouched_and_cache_stays_raw(self) -> None:
        raw_dark = _make_sample_dark("#daba57", on_surface="#e9e2d6")
        raw_light = _make_sample_light("#705d00")
        raw_json = {
            "colors": {
                role.removeprefix("m3_"): {
                    "dark": {"color": raw_dark[role]},
                    "light": {"color": raw_light[role]},
                }
                for role in raw_light
            }
        }
        with tempfile.TemporaryDirectory() as tmp:
            with mock.patch.object(mp, "_invoke_matugen_raw", return_value=raw_json) as invoke_mock:
                d_sub, l_sub = mp.generate_both("#daba57", scheme_type="auto", contrast=0.0, home=tmp, surface_tint=1.0)
                d_rich, l_rich = mp.generate_both("#daba57", scheme_type="auto", contrast=0.0, home=tmp, surface_tint=1.5)
                d_off, l_off = mp.generate_both("#daba57", scheme_type="auto", contrast=0.0, home=tmp, surface_tint=0.0)

                self.assertEqual(invoke_mock.call_count, 1, "Matugen should only be called once across tint levels")
                self.assertEqual(l_sub, l_rich)
                self.assertEqual(l_sub, l_off)
                self.assertEqual(l_off, raw_light)
                self.assertEqual(d_off["m3_surface"], raw_dark["m3_surface"])
                self.assertNotEqual(d_sub["m3_surface"], raw_dark["m3_surface"])
                self.assertNotEqual(d_rich["m3_surface"], d_sub["m3_surface"])

                # generate() light mode untouched too
                g_light = mp.generate("#daba57", False, scheme_type="auto", contrast=0.0, home=tmp, surface_tint=1.5)
                self.assertEqual(g_light, raw_light)

    def test_monochrome_and_greyscale_stay_neutral(self) -> None:
        mono_raw = _make_sample_dark(
            "#ffffff",
            on_surface="#e5e5e5",
            base=("#0e0e0e", "#131313", "#131313", "#131313", "#1b1b1b", "#1f1f1f", "#2a2a2a", "#353535", "#393939"),
        )
        for strength in (1.0, 1.5):
            tinted = mp.tint_dark_surfaces(mono_raw, "scheme-monochrome", strength=strength)
            for role in mp._DARK_SURFACE_SPEC:
                r, g, b = _rgb_tuple(tinted[role])
                self.assertEqual(r, g, f"{role} should stay neutral under monochrome (r={r}, g={g}, b={b})")
                self.assertEqual(g, b, f"{role} should stay neutral under monochrome (r={r}, g={g}, b={b})")
            self.assertGreater(
                mp._hex_to_oklab(tinted["m3_surface"])[0],
                mp._hex_to_oklab(mono_raw["m3_surface"])[0],
            )

        grey_bg = mp.tint_dark_bg("#0b0b0b", "#c8c8c8", strength=1.5)
        r, g, b = _rgb_tuple(grey_bg)
        self.assertEqual((r, g), (g, b))

    def test_on_surface_contrast_floor_across_hues_and_strengths(self) -> None:
        cases = (
            ("gold", "#f8d66f", "#e9e2d6"),
            ("purple", "#d3bbff", "#e6e0e9"),
            ("blue", "#9bcfff", "#e0e2e8"),
            ("rose", "#ffb3ac", "#f1dedc"),
            ("emerald", "#6ee591", "#dee4dc"),
        )
        for name, primary, on_surface in cases:
            raw = _make_sample_dark(primary, on_surface=on_surface)
            for strength in (0.0, 1.0, 1.5):
                tinted = mp.tint_dark_surfaces(raw, "scheme-fidelity", strength=strength)
                surface_cr = contrast_ratio(on_surface, tinted["m3_surface"])
                self.assertGreaterEqual(
                    surface_cr,
                    7.0,
                    f"{name} strength={strength} m3_surface contrast {surface_cr:.2f}:1 < 7.0",
                )
                for role in mp._DARK_SURFACE_SPEC:
                    cr = contrast_ratio(on_surface, tinted[role])
                    self.assertGreaterEqual(
                        cr,
                        4.5,
                        f"{name} strength={strength} {role} contrast {cr:.2f}:1 < 4.5",
                    )

    def test_reapply_active_scheme_wallpaper_toggling_and_manual_preset_preserved(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            state_dir = home / ".local/state/veyra"
            cache_dir = home / ".cache/quickshell"
            state_dir.mkdir(parents=True)
            cache_dir.mkdir(parents=True)

            # Wallpaper dark mode: 1.0 -> 1.0 (idempotent) -> 1.5 -> 0.0 (exact rawBg)
            raw_bg = "#0b0a08"
            wp_dark = {
                "name": "Wallpaper Theme",
                "generateFromWallpaper": True,
                "bg": raw_bg,
                "rawBg": raw_bg,
                "fg": "#f4f2f0",
                "accent": "#daba57",
                "accentComplementary": "#4ae7e5",
            }
            (cache_dir / "wallpaper_colorscheme_dark.json").write_text(json.dumps(wp_dark), encoding="utf-8")
            (state_dir / "colorscheme.json").write_text(
                json.dumps(dict(wp_dark, opaqueBg=raw_bg, wallpaperIsDark=True)),
                encoding="utf-8",
            )
            (state_dir / "theme_seed.json").write_text(
                json.dumps(
                    {
                        "seed": {
                            "bg": raw_bg,
                            "fg": "#f4f2f0",
                            "accent": "#daba57",
                            "accentComplementary": "#4ae7e5",
                        },
                        "lastDerived": {
                            "bg": raw_bg,
                            "accent": "#daba57",
                            "accentComplementary": "#4ae7e5",
                        },
                    }
                ),
                encoding="utf-8",
            )

            fake_apply = mock.MagicMock()
            with mock.patch.dict(os.environ, {"HOME": str(home), "XDG_STATE_HOME": "", "XDG_CACHE_HOME": ""}):
                with mock.patch.dict(sys.modules, {"apply_theme": types.SimpleNamespace(main=fake_apply)}):
                    (state_dir / "settings_prefs.json").write_text(
                        json.dumps({"matugenSchemeType": "auto", "matugenContrast": 0.0, "darkSurfaceTint": 1.0}),
                        encoding="utf-8",
                    )
                    self.assertTrue(mp.reapply_active_scheme(home=home))
                    first = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
                    self.assertNotEqual(first["bg"], raw_bg)
                    self.assertEqual(first["bg"], first["opaqueBg"])

                    # Re-applying at 1.0 must not compound
                    self.assertTrue(mp.reapply_active_scheme(home=home))
                    second = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
                    self.assertEqual(second["bg"], first["bg"])

                    # Rich (1.5) should deepen chroma relative to Subtle (1.0)
                    (state_dir / "settings_prefs.json").write_text(
                        json.dumps({"matugenSchemeType": "auto", "matugenContrast": 0.0, "darkSurfaceTint": 1.5}),
                        encoding="utf-8",
                    )
                    self.assertTrue(mp.reapply_active_scheme(home=home))
                    rich = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
                    self.assertNotEqual(rich["bg"], first["bg"])
                    self.assertEqual(rich["bg"], rich["opaqueBg"])
                    saved_wp = json.loads((cache_dir / "wallpaper_colorscheme_dark.json").read_text(encoding="utf-8"))
                    self.assertEqual(saved_wp["rawBg"], raw_bg)

                    # Off (0.0) restores exact rawBg
                    (state_dir / "settings_prefs.json").write_text(
                        json.dumps({"matugenSchemeType": "auto", "matugenContrast": 0.0, "darkSurfaceTint": 0.0}),
                        encoding="utf-8",
                    )
                    self.assertTrue(mp.reapply_active_scheme(home=home))
                    off = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
                    self.assertEqual(off["bg"], raw_bg)
                    self.assertEqual(off["opaqueBg"], raw_bg)

                    # Manual / custom preset bg must NOT be overridden
                    custom_bg = "#221b06"
                    custom_scheme = {
                        "name": "Custom",
                        "generateFromWallpaper": False,
                        "wallpaperIsDark": True,
                        "bg": custom_bg,
                        "opaqueBg": custom_bg,
                        "fg": "#ede1ca",
                        "accent": "#efc100",
                        "accentComplementary": "#9ccc89",
                    }
                    (state_dir / "colorscheme.json").write_text(json.dumps(custom_scheme), encoding="utf-8")
                    for tint in (0.0, 1.0, 1.5):
                        (state_dir / "settings_prefs.json").write_text(
                            json.dumps({"matugenSchemeType": "auto", "matugenContrast": 0.0, "darkSurfaceTint": tint}),
                            encoding="utf-8",
                        )
                        self.assertTrue(mp.reapply_active_scheme(home=home))
                        after = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
                        self.assertEqual(after["bg"], custom_bg, f"Custom preset bg changed at tint={tint}")
                        self.assertEqual(after["opaqueBg"], custom_bg)

    def test_wallpaper_cache_version_and_rice_profile_snapping(self) -> None:
        gen_src = (THEME_SCRIPTS / "generate_theme.py").read_text(encoding="utf-8")
        self.assertIn("WALLPAPER_CACHE_VERSION = 2", gen_src)

        self.assertEqual(rpm.clean_settings({})["darkSurfaceTint"], 1.0)
        self.assertEqual(rpm.clean_settings({"darkSurfaceTint": 0.2})["darkSurfaceTint"], 0.0)
        self.assertEqual(rpm.clean_settings({"darkSurfaceTint": 0.9})["darkSurfaceTint"], 1.0)
        self.assertEqual(rpm.clean_settings({"darkSurfaceTint": 1.4})["darkSurfaceTint"], 1.5)
        self.assertEqual(rpm.clean_settings({"darkSurfaceTint": "bad"})["darkSurfaceTint"], 1.0)

    def test_generate_theme_main_writes_dark_and_light_variants(self) -> None:
        import generate_theme as gt

        raw_dark = {
            "name": "Wallpaper Theme",
            "generateFromWallpaper": True,
            "bg": "#0b0a08",
            "fg": "#f4f2f0",
            "accent": "#daba57",
            "accentComplementary": "#4ae7e5",
        }
        raw_light = {
            "name": "Wallpaper Theme Light",
            "generateFromWallpaper": True,
            "bg": "#f6f4ef",
            "fg": "#1e1b18",
            "accent": "#8a6d1c",
            "accentComplementary": "#177b79",
        }
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp)
            img = home / "wp.png"
            img.write_bytes(b"fake")
            buf = io.StringIO()
            env_patch = {
                "HOME": str(home),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "XDG_STATE_HOME": str(home / ".local/state"),
            }
            with mock.patch.dict(os.environ, env_patch):
                with mock.patch.object(sys, "argv", ["generate_theme.py", str(img), "True"]):
                    with mock.patch.object(gt, "prepare_image", return_value=(str(img), str(img))):
                        with mock.patch.object(gt, "get_brightness", return_value=0.2):
                            with mock.patch.object(gt, "extract_histogram_colors", return_value={"#0b0a08": 100}):
                                with mock.patch.object(gt, "generate_palette", return_value=(raw_dark, raw_light)):
                                    with contextlib.redirect_stdout(buf):
                                        gt.main()

            cache_dir = home / ".cache/quickshell"
            state_dir = home / ".local/state/veyra"
            wp_dark = json.loads((cache_dir / "wallpaper_colorscheme_dark.json").read_text(encoding="utf-8"))
            wp_light = json.loads((cache_dir / "wallpaper_colorscheme_light.json").read_text(encoding="utf-8"))
            active = json.loads((state_dir / "colorscheme.json").read_text(encoding="utf-8"))
            seed = json.loads((state_dir / "theme_seed.json").read_text(encoding="utf-8"))

            self.assertEqual(wp_dark["rawBg"], "#0b0a08")
            self.assertEqual(wp_dark["bg"], wp_dark["opaqueBg"])
            self.assertNotEqual(wp_dark["bg"], "#0b0a08")
            self.assertEqual(wp_light, raw_light)
            self.assertEqual(seed["seed"]["bg"], "#0b0a08")
            self.assertEqual(active["bg"], wp_dark["bg"])
            self.assertEqual(active["opaqueBg"], wp_dark["bg"])

            colors_lines = [line for line in buf.getvalue().splitlines() if line.startswith("COLORS:")]
            self.assertEqual(len(colors_lines), 1)
            payload = json.loads(colors_lines[0][7:])
            self.assertIn("dark", payload)
            self.assertIn("light", payload)
            self.assertTrue(payload["activeIsDark"])
            self.assertEqual(payload["dark"]["bg"], wp_dark["bg"])
            self.assertEqual(payload["light"], raw_light)


if __name__ == "__main__":
    unittest.main()
