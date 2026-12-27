#!/usr/bin/env python3
"""Unit tests for video wallpaper discovery, thumbnail caching, mpvpaper fallback, and SDDM resolution."""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path
from unittest import mock

QS_ROOT = Path(__file__).resolve().parents[1]
SYSTEM_DIR = QS_ROOT / "Scripts" / "system"
THEME_APPLIERS_DIR = QS_ROOT / "Scripts" / "theme" / "theme_appliers"

for _dir in (str(SYSTEM_DIR), str(THEME_APPLIERS_DIR)):
    if _dir not in sys.path:
        sys.path.insert(0, _dir)

import sddm_stage
import video_wallpaper


def _make_sample_video(path: Path, duration: str, color: str = "blue") -> None:
    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        raise unittest.SkipTest("ffmpeg is not installed")
    res = subprocess.run(
        [
            ffmpeg,
            "-nostdin",
            "-y",
            "-hide_banner",
            "-loglevel",
            "error",
            "-f",
            "lavfi",
            "-i",
            f"color=c={color}:s=320x180:d={duration}",
            "-c:v",
            "libx264",
            "-pix_fmt",
            "yuv420p",
            str(path),
        ],
        capture_output=True,
        text=True,
        timeout=15,
        check=False,
    )
    if res.returncode != 0:
        raise unittest.SkipTest(f"ffmpeg could not encode sample video: {res.stderr.strip()}")


class VideoWallpaperTests(unittest.TestCase):
    def test_is_video_path(self) -> None:
        self.assertTrue(video_wallpaper.is_video_path("/tmp/demo.mp4"))
        self.assertTrue(video_wallpaper.is_video_path("/tmp/DEMO.MP4"))
        self.assertTrue(video_wallpaper.is_video_path("/tmp/clip.webm"))
        self.assertTrue(video_wallpaper.is_video_path(Path("nested/loop.WEBM")))
        self.assertFalse(video_wallpaper.is_video_path("/tmp/pic.png"))
        self.assertFalse(video_wallpaper.is_video_path("/tmp/anim.gif"))
        self.assertFalse(video_wallpaper.is_video_path("/tmp/wall.webp"))
        self.assertFalse(video_wallpaper.is_video_path(""))

    def test_thumb_path_for_sensitive_to_path_and_mtime(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            a = Path(tmp) / "a.mp4"
            b = Path(tmp) / "b.mp4"
            a.write_bytes(b"same")
            b.write_bytes(b"same")

            key_a = video_wallpaper.thumb_path_for(a, home=home)
            key_b = video_wallpaper.thumb_path_for(b, home=home)
            self.assertNotEqual(key_a, key_b)
            self.assertEqual(key_a.suffix, ".png")
            self.assertTrue(str(key_a).startswith(str(home / ".cache" / "veyra" / "video-thumbs")))

            st = a.stat()
            os.utime(a, ns=(st.st_atime_ns, st.st_mtime_ns + 5_000_000_000))
            key_a_touched = video_wallpaper.thumb_path_for(a, home=home)
            self.assertNotEqual(key_a, key_a_touched)

    def test_ensure_thumbnail_extracts_long_and_short_clips_and_reuses_cache(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            long_clip = root / "long.mp4"
            short_clip = root / "short.mp4"
            _make_sample_video(long_clip, "1.5", color="red")
            _make_sample_video(short_clip, "0.4", color="green")

            long_thumb = video_wallpaper.ensure_thumbnail(long_clip, home=home)
            self.assertIsNotNone(long_thumb)
            assert long_thumb is not None
            self.assertTrue(long_thumb.is_file())
            self.assertGreater(long_thumb.stat().st_size, 0)
            self.assertEqual(long_thumb.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")

            first_mtime_ns = long_thumb.stat().st_mtime_ns
            time.sleep(0.02)
            with mock.patch.object(video_wallpaper, "_run_ffmpeg_frame", side_effect=AssertionError("should reuse cache")):
                cached_thumb = video_wallpaper.ensure_thumbnail(long_clip, home=home)
            self.assertEqual(cached_thumb, long_thumb)
            self.assertEqual(long_thumb.stat().st_mtime_ns, first_mtime_ns)

            short_thumb = video_wallpaper.ensure_thumbnail(short_clip, home=home)
            self.assertIsNotNone(short_thumb)
            assert short_thumb is not None
            self.assertTrue(short_thumb.is_file())
            self.assertGreater(short_thumb.stat().st_size, 0)
            self.assertEqual(short_thumb.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")

    def test_scan_wallpapers_mixed_media(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            sub_dir = wp_dir / "Loops"
            sub_dir.mkdir(parents=True)

            png = wp_dir / "alpha.png"
            png.write_bytes(b"\x89PNG\r\n\x1a\nfake")
            ignored = wp_dir / "notes.txt"
            ignored.write_text("ignore", encoding="utf-8")

            mp4 = wp_dir / "bravo.mp4"
            _make_sample_video(mp4, "0.4", color="blue")

            webm_path = sub_dir / "charlie.webm"
            webm_path.write_bytes(b"placeholder")
            fake_thumb = root / "charlie.png"
            fake_thumb.write_bytes(b"\x89PNG\r\n\x1a\nfake")

            real_ensure = video_wallpaper.ensure_thumbnail

            def _fake_ensure(path: str | Path, home: str | Path | None = None, timeout: int = 12) -> Path | None:
                if Path(str(path)).name == "charlie.webm":
                    return fake_thumb
                return real_ensure(path, home=home, timeout=timeout)

            with mock.patch.object(video_wallpaper, "ensure_thumbnail", side_effect=_fake_ensure):
                items = video_wallpaper.scan_wallpapers(wp_dir, home=home)

            self.assertEqual([item["name"] for item in items], ["alpha.png", "bravo.mp4", "charlie.webm"])

            by_name = {item["name"]: item for item in items}
            self.assertFalse(by_name["alpha.png"]["isVideo"])
            self.assertEqual(by_name["alpha.png"]["videoExt"], "")
            self.assertFalse(by_name["alpha.png"]["isAnimated"])
            self.assertEqual(by_name["alpha.png"]["mediaBadge"], "")
            self.assertEqual(by_name["alpha.png"]["previewPath"], str(png))
            self.assertEqual(by_name["alpha.png"]["filePath"], f"file://{png}")

            self.assertTrue(by_name["bravo.mp4"]["isVideo"])
            self.assertEqual(by_name["bravo.mp4"]["videoExt"], "MP4")
            self.assertTrue(by_name["bravo.mp4"]["isAnimated"])
            self.assertEqual(by_name["bravo.mp4"]["mediaBadge"], "MP4")
            self.assertTrue(by_name["bravo.mp4"]["previewPath"].endswith(".png"))
            self.assertTrue(by_name["bravo.mp4"]["filePath"].startswith("file://"))
            self.assertTrue(Path(by_name["bravo.mp4"]["previewPath"]).is_file())

            self.assertTrue(by_name["charlie.webm"]["isVideo"])
            self.assertEqual(by_name["charlie.webm"]["videoExt"], "WEBM")
            self.assertTrue(by_name["charlie.webm"]["isAnimated"])
            self.assertEqual(by_name["charlie.webm"]["mediaBadge"], "WEBM")
            self.assertEqual(by_name["charlie.webm"]["previewPath"], str(fake_thumb))

    def test_animated_media_detection_and_badges(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            wp_dir.mkdir(parents=True)

            gif = wp_dir / "loop.gif"
            gif.write_bytes(b"GIF89a\x01\x00\x01\x00")

            anim_webp = wp_dir / "anim.webp"
            anim_webp.write_bytes(b"RIFF\x24\x00\x00\x00WEBPVP8X\x0a\x00\x00\x00\x02\x00\x00\x00ANIM\x06\x00\x00\x00")

            static_webp = wp_dir / "still.webp"
            static_webp.write_bytes(b"RIFF\x18\x00\x00\x00WEBPVP8 \x0c\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00\x00")

            static_png = wp_dir / "still.png"
            static_png.write_bytes(b"\x89PNG\r\n\x1a\nfake")

            self.assertTrue(video_wallpaper.is_animated_webp(anim_webp))
            self.assertFalse(video_wallpaper.is_animated_webp(static_webp))
            self.assertTrue(video_wallpaper.is_animated_path(gif))
            self.assertTrue(video_wallpaper.is_animated_path(anim_webp))
            self.assertFalse(video_wallpaper.is_animated_path(static_webp))
            self.assertFalse(video_wallpaper.is_animated_path(static_png))

            items = video_wallpaper.scan_wallpapers(wp_dir, home=home)
            by_name = {item["name"]: item for item in items}

            self.assertTrue(by_name["loop.gif"]["isAnimated"])
            self.assertEqual(by_name["loop.gif"]["mediaBadge"], "GIF")
            self.assertFalse(by_name["loop.gif"]["isVideo"])

            self.assertTrue(by_name["anim.webp"]["isAnimated"])
            self.assertEqual(by_name["anim.webp"]["mediaBadge"], "WEBP")
            self.assertFalse(by_name["anim.webp"]["isVideo"])

            self.assertFalse(by_name["still.webp"]["isAnimated"])
            self.assertEqual(by_name["still.webp"]["mediaBadge"], "")

            self.assertFalse(by_name["still.png"]["isAnimated"])
            self.assertEqual(by_name["still.png"]["mediaBadge"], "")

    def test_play_video_missing_mpvpaper_returns_clean_error(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            clip = Path(tmp) / "clip.mp4"
            clip.write_bytes(b"data")
            with mock.patch.object(video_wallpaper.shutil, "which", return_value=None):
                res = video_wallpaper.play_video(clip)
                self.assertFalse(res["ok"])
                self.assertEqual(res["code"], "missing-mpvpaper")
                exit_code = video_wallpaper.main(["play", str(clip)])
                self.assertEqual(exit_code, 2)

    def test_stop_mpvpaper_escalates_to_sigkill(self) -> None:
        calls: list[list[str]] = []

        def fake_which(name: str) -> str | None:
            if name in ("pkill", "pgrep"):
                return f"/usr/bin/{name}"
            return None

        def fake_run(cmd: list[str], **_kwargs: object) -> subprocess.CompletedProcess[str]:
            calls.append(list(cmd))
            # Pretend mpvpaper survives SIGTERM polls and exits only after SIGKILL.
            if cmd[0].endswith("pgrep"):
                killed = any("-KILL" in c for c in calls)
                return subprocess.CompletedProcess(cmd, 1 if killed else 0, "", "")
            return subprocess.CompletedProcess(cmd, 0, "", "")

        with (
            mock.patch.object(video_wallpaper.shutil, "which", side_effect=fake_which),
            mock.patch.object(video_wallpaper.subprocess, "run", side_effect=fake_run),
            mock.patch.object(video_wallpaper.time, "sleep", return_value=None),
        ):
            self.assertTrue(video_wallpaper.stop_mpvpaper())

        self.assertIn(["/usr/bin/pkill", "-x", "mpvpaper"], calls)
        self.assertIn(["/usr/bin/pkill", "-KILL", "-x", "mpvpaper"], calls)

    def test_mpvpaper_env_uses_intel_vaapi_on_hybrid_drm(self) -> None:
        for token in video_wallpaper.DEFAULT_MPV_OPTIONS.split():
            self.assertFalse(token.startswith("--"), f"Unexpected leading dashes in {token!r}")

        base = {
            "AQ_DRM_DEVICES": "/dev/dri/card1:/dev/dri/card0",
            "LIBVA_DRIVER_NAME": "nvidia",
            "GBM_BACKEND": "nvidia-drm",
            "__GLX_VENDOR_LIBRARY_NAME": "nvidia",
        }
        with (
            mock.patch.object(video_wallpaper, "_drm_vendor_for_device", return_value="0x8086"),
            mock.patch.object(
                video_wallpaper.os.path,
                "isfile",
                side_effect=lambda p: p == "/usr/lib/dri/iHD_drv_video.so",
            ),
        ):
            out = video_wallpaper._mpvpaper_env(base)

        self.assertEqual(out.get("LIBVA_DRIVER_NAME"), "iHD")
        self.assertNotIn("GBM_BACKEND", out)
        self.assertNotIn("__GLX_VENDOR_LIBRARY_NAME", out)

        opts = video_wallpaper._mpv_options_for_env(out)
        self.assertIn("config=no", opts)
        self.assertIn("ytdl=no", opts)
        self.assertIn("load-scripts=no", opts)
        self.assertIn("load-stats-overlay=no", opts)
        self.assertIn("load-console=no", opts)
        self.assertIn("hwdec=vaapi,vaapi-copy", opts)
        self.assertIn("gpu-hwdec-interop=vaapi", opts)
        for token in opts.split():
            self.assertFalse(token.startswith("--"), f"Unexpected leading dashes in {token!r}")

        unset_libva_base = {
            "AQ_DRM_DEVICES": "/dev/dri/card1:/dev/dri/card0",
            "GBM_BACKEND": "nvidia-drm",
            "__GLX_VENDOR_LIBRARY_NAME": "nvidia",
        }
        with (
            mock.patch.object(video_wallpaper, "_drm_vendor_for_device", return_value="0x8086"),
            mock.patch.object(
                video_wallpaper.os.path,
                "isfile",
                side_effect=lambda p: p == "/usr/lib/dri/iHD_drv_video.so",
            ),
        ):
            out_unset = video_wallpaper._mpvpaper_env(unset_libva_base)

        self.assertEqual(out_unset.get("LIBVA_DRIVER_NAME"), "iHD")
        self.assertNotIn("GBM_BACKEND", out_unset)
        self.assertNotIn("__GLX_VENDOR_LIBRARY_NAME", out_unset)

    def test_sddm_stage_resolves_video_to_cached_png(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            wp_dir = home / "Pictures" / "Wallpapers"
            cache_dir = home / ".cache"
            wp_dir.mkdir(parents=True)
            cache_dir.mkdir(parents=True)

            clip = wp_dir / "night.mp4"
            _make_sample_video(clip, "0.4", color="purple")
            (cache_dir / "current_wallpaper").write_text("night.mp4\n", encoding="utf-8")

            env_patch = {
                "XDG_CACHE_HOME": str(cache_dir),
                "XDG_STATE_HOME": str(home / ".local" / "state"),
            }
            with mock.patch.dict(os.environ, env_patch, clear=False):
                resolved = sddm_stage._resolve_current_wallpaper(home)

            self.assertIsNotNone(resolved)
            assert resolved is not None
            self.assertEqual(resolved.suffix.lower(), ".png")
            self.assertTrue(resolved.is_file())
            self.assertTrue(str(resolved).startswith(str(cache_dir / "veyra" / "video-thumbs")))

    def test_card_thumb_path_for_sensitive_to_path_and_mtime(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            home = Path(tmp) / "home"
            a = Path(tmp) / "a.png"
            b = Path(tmp) / "b.png"
            a.write_bytes(b"same")
            b.write_bytes(b"same")

            key_a = video_wallpaper.card_thumb_path_for(a, home=home)
            key_b = video_wallpaper.card_thumb_path_for(b, home=home)
            self.assertNotEqual(key_a, key_b)
            self.assertEqual(key_a.suffix, ".webp")
            self.assertTrue(str(key_a).startswith(str(home / ".cache" / "veyra" / "card-thumbs")))

            st = a.stat()
            os.utime(a, ns=(st.st_atime_ns, st.st_mtime_ns + 5_000_000_000))
            key_a_touched = video_wallpaper.card_thumb_path_for(a, home=home)
            self.assertNotEqual(key_a, key_a_touched)

    def test_card_thumb_generation_reuse_warm_and_scan_fields(self) -> None:
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            wp_dir.mkdir(parents=True)

            png = wp_dir / "hero.png"
            Image.new("RGB", (800, 600), (40, 120, 180)).save(png, "PNG")

            gif = wp_dir / "anim.gif"
            f0 = Image.new("RGB", (400, 300), (200, 80, 90))
            f1 = Image.new("RGB", (400, 300), (80, 200, 90))
            f0.save(gif, "GIF", save_all=True, append_images=[f1], loop=0, duration=100)

            # Before warming, scan is non-blocking and leaves cardThumbPath empty
            before = {item["name"]: item for item in video_wallpaper.scan_wallpapers(wp_dir, home=home)}
            self.assertEqual(before["hero.png"]["cardThumbPath"], "")
            self.assertEqual(before["hero.png"]["thumbFilePath"], "")
            self.assertEqual(before["hero.png"]["previewPath"], str(png))
            self.assertEqual(before["hero.png"]["filePath"], f"file://{png}")

            card = video_wallpaper.ensure_card_thumbnail(png, home=home)
            self.assertIsNotNone(card)
            assert card is not None
            self.assertTrue(card.is_file())
            self.assertEqual(card.suffix, ".webp")
            with Image.open(card) as out_im:
                self.assertEqual(out_im.size, video_wallpaper.CARD_THUMB_SIZE)

            # Reuse check: mtime unchanged when ensure_card_thumbnail called again
            first_mtime = card.stat().st_mtime_ns
            time.sleep(0.02)
            self.assertEqual(video_wallpaper.ensure_card_thumbnail(png, home=home), card)
            self.assertEqual(card.stat().st_mtime_ns, first_mtime)

            # warm_card_thumbnails skips already cached hero.png and generates anim.gif
            stats = video_wallpaper.warm_card_thumbnails(wp_dir, home=home)
            self.assertEqual(stats, {"total": 2, "cached": 1, "generated": 1, "failed": 0, "pruned": 0})

            after = {item["name"]: item for item in video_wallpaper.scan_wallpapers(wp_dir, home=home)}
            self.assertEqual(after["hero.png"]["cardThumbPath"], str(card))
            self.assertEqual(after["hero.png"]["thumbFilePath"], f"file://{card}")
            self.assertEqual(after["hero.png"]["previewPath"], str(png))
            self.assertEqual(after["hero.png"]["filePath"], f"file://{png}")
            self.assertTrue(Path(after["anim.gif"]["cardThumbPath"]).is_file())
            self.assertTrue(after["anim.gif"]["thumbFilePath"].startswith("file://"))
            self.assertTrue(after["anim.gif"]["isAnimated"])
            self.assertEqual(after["anim.gif"]["mediaBadge"], "GIF")

    def test_card_thumb_for_video_and_corrupt_file(self) -> None:
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            wp_dir.mkdir(parents=True)

            mp4 = wp_dir / "clip.mp4"
            _make_sample_video(mp4, "0.4", color="teal")

            corrupt = wp_dir / "broken.png"
            corrupt.write_bytes(b"not-a-valid-png")

            # Fresh warm generates video card thumb and reports failure for corrupt image
            stats_first = video_wallpaper.warm_card_thumbnails(wp_dir, home=home)
            self.assertEqual(stats_first, {"total": 2, "cached": 0, "generated": 1, "failed": 1, "pruned": 0})

            vid_card = video_wallpaper.ensure_card_thumbnail(mp4, home=home)
            self.assertIsNotNone(vid_card)
            assert vid_card is not None
            self.assertTrue(vid_card.is_file())
            self.assertEqual(vid_card.suffix, ".webp")
            with Image.open(vid_card) as out_im:
                self.assertEqual(out_im.size, video_wallpaper.CARD_THUMB_SIZE)

            # Subsequent warm reuses cached video thumb and still counts corrupt file as failed
            stats_second = video_wallpaper.warm_card_thumbnails(wp_dir, home=home)
            self.assertEqual(stats_second, {"total": 2, "cached": 1, "generated": 0, "failed": 1, "pruned": 0})

            # Explicit preview_path path also works on a fresh cache
            home2 = root / "home2"
            preview = video_wallpaper.ensure_thumbnail(mp4, home=home2)
            self.assertIsNotNone(preview)
            assert preview is not None
            vid_card_explicit = video_wallpaper.ensure_card_thumbnail(mp4, home=home2, preview_path=preview)
            self.assertIsNotNone(vid_card_explicit)
            assert vid_card_explicit is not None
            with Image.open(vid_card_explicit) as out_im:
                self.assertEqual(out_im.size, video_wallpaper.CARD_THUMB_SIZE)

    def test_card_thumb_ffmpeg_fallback(self) -> None:
        if not shutil.which("ffmpeg"):
            raise unittest.SkipTest("ffmpeg is not installed")
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        import builtins

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            src = root / "sample.png"
            Image.new("RGB", (640, 480), (90, 140, 210)).save(src, "PNG")

            real_import = builtins.__import__

            def _block_pil(name: str, *args: object, **kwargs: object) -> object:
                if name == "PIL" or name.startswith("PIL."):
                    raise ImportError("Simulated missing Pillow")
                return real_import(name, *args, **kwargs)

            with mock.patch.object(builtins, "__import__", side_effect=_block_pil):
                card = video_wallpaper.ensure_card_thumbnail(src, home=home)

            self.assertIsNotNone(card)
            assert card is not None
            self.assertTrue(card.is_file())
            self.assertEqual(card.suffix, ".webp")
            with Image.open(card) as out_im:
                self.assertEqual(out_im.size, video_wallpaper.CARD_THUMB_SIZE)

    def test_card_thumb_exif_rotated_jpeg(self) -> None:
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            jpg = root / "rotated.jpg"

            im = Image.new("RGB", (1600, 900), (220, 30, 30))
            right_half = Image.new("RGB", (800, 900), (30, 30, 220))
            im.paste(right_half, (800, 0))
            exif = im.getexif()
            exif[274] = 6  # Rotate 90 degrees CW -> red becomes top half, blue becomes bottom half
            im.save(jpg, "JPEG", quality=95, exif=exif)

            card = video_wallpaper.ensure_card_thumbnail(jpg, home=home)
            self.assertIsNotNone(card)
            assert card is not None
            with Image.open(card) as out_im:
                self.assertEqual(out_im.size, video_wallpaper.CARD_THUMB_SIZE)
                rgb = out_im.convert("RGB")
                top_r, _top_g, top_b = rgb.getpixel((rgb.width // 2, rgb.height // 4))
                bot_r, _bot_g, bot_b = rgb.getpixel((rgb.width // 2, (rgb.height * 3) // 4))

            self.assertTrue(top_r > 150 and top_b < 80, f"Expected red top pixel, got {(top_r, _top_g, top_b)}")
            self.assertTrue(bot_b > 150 and bot_r < 80, f"Expected blue bottom pixel, got {(bot_r, _bot_g, bot_b)}")

    def test_scan_index_cache_hit_and_invalidation(self) -> None:
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            wp_dir.mkdir(parents=True)

            first_img = wp_dir / "a.png"
            first_img.write_bytes(b"\x89PNG\r\n\x1a\nfake")

            items1 = video_wallpaper.scan_wallpapers(wp_dir, home=home)
            self.assertEqual([i["name"] for i in items1], ["a.png"])
            self.assertTrue(video_wallpaper.wall_index_path(home).is_file())

            with mock.patch.object(video_wallpaper, "_iter_wallpaper_files", side_effect=AssertionError("should use index cache")):
                items2 = video_wallpaper.scan_wallpapers(wp_dir, home=home)
            self.assertEqual(items2, items1)

            # Adding a file updates root mtime_ns and invalidates the cache
            second_img = wp_dir / "b.png"
            second_img.write_bytes(b"\x89PNG\r\n\x1a\nfake2")
            st = wp_dir.stat()
            os.utime(wp_dir, ns=(st.st_atime_ns, st.st_mtime_ns + 5_000_000_000))
            items3 = video_wallpaper.scan_wallpapers(wp_dir, home=home)
            self.assertEqual([i["name"] for i in items3], ["a.png", "b.png"])

    def test_warm_card_thumbnails_priority_and_pruning(self) -> None:
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            wp_dir = root / "Wallpapers"
            wp_dir.mkdir(parents=True)
            fav_file = root / "favorites.json"

            p_old = wp_dir / "aaa_old.png"
            p_new = wp_dir / "bbb_new.png"
            p_fav = wp_dir / "ccc_fav.png"
            for p, col in [(p_old, (10, 20, 30)), (p_new, (40, 50, 60)), (p_fav, (70, 80, 90))]:
                Image.new("RGB", (320, 200), col).save(p, "PNG")

            base_ns = p_old.stat().st_mtime_ns
            os.utime(p_old, ns=(base_ns, base_ns - 10_000_000_000))
            os.utime(p_fav, ns=(base_ns, base_ns - 5_000_000_000))
            os.utime(p_new, ns=(base_ns, base_ns + 10_000_000_000))
            fav_file.write_text('["ccc_fav.png"]', encoding="utf-8")

            cdir = video_wallpaper.card_thumb_cache_dir(home)
            cdir.mkdir(parents=True, exist_ok=True)
            orphan = cdir / "000000000000000000000000.webp"
            orphan.write_bytes(b"stale")

            order: list[str] = []
            real_ensure = video_wallpaper.ensure_card_thumbnail

            def _record(src: str | Path, home: str | Path | None = None, preview_path: str | Path = "", timeout: int = 12) -> Path | None:
                order.append(Path(str(src)).name)
                return real_ensure(src, home=home, preview_path=preview_path, timeout=timeout)

            with mock.patch.object(video_wallpaper, "ensure_card_thumbnail", side_effect=_record):
                stats = video_wallpaper.warm_card_thumbnails(wp_dir, home=home, max_workers=1, favorites_path=fav_file)

            self.assertEqual(stats, {"total": 3, "cached": 0, "generated": 3, "failed": 0, "pruned": 1})
            self.assertEqual(order, ["ccc_fav.png", "bbb_new.png", "aaa_old.png"])
            self.assertFalse(orphan.exists())

    def test_ensure_thumbnail_extracts_png_from_gif_and_webp(self) -> None:
        try:
            from PIL import Image
        except ImportError:
            raise unittest.SkipTest("Pillow is not installed")

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            home = root / "home"
            gif = root / "loop.gif"
            webp = root / "loop.webp"
            f0 = Image.new("RGB", (320, 180), (220, 80, 60))
            f1 = Image.new("RGB", (320, 180), (60, 180, 220))
            f0.save(gif, "GIF", save_all=True, append_images=[f1], loop=0, duration=100)
            f0.save(webp, "WEBP", save_all=True, append_images=[f1], loop=0, duration=100)

            for src in (gif, webp):
                thumb = video_wallpaper.ensure_thumbnail(src, home=home)
                self.assertIsNotNone(thumb)
                assert thumb is not None
                self.assertTrue(thumb.is_file())
                self.assertEqual(thumb.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")

    def test_generate_theme_prefers_cached_card_thumb(self) -> None:
        theme_dir = str(QS_ROOT / "Scripts" / "theme")
        if theme_dir not in sys.path:
            sys.path.insert(0, theme_dir)
        import generate_theme

        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            raw_img = root / "huge.png"
            raw_img.write_bytes(b"raw")
            fake_card = root / "card.webp"
            fake_card.write_bytes(b"webp")

            captured: dict[str, str] = {}

            def _fake_brightness(path: str) -> float:
                captured["brightness_path"] = path
                return 0.2

            def _fake_hist(path: str) -> dict[str, int]:
                captured["hist_path"] = path
                return {"#112233": 100, "#44aaee": 40}

            with (
                mock.patch.dict(os.environ, {"XDG_CACHE_HOME": str(root / "cache"), "XDG_STATE_HOME": str(root / "state")}, clear=False),
                mock.patch.object(sys, "argv", ["generate_theme.py", str(raw_img), "False"]),
                mock.patch.object(generate_theme, "card_thumb_path_for", return_value=fake_card),
                mock.patch.object(generate_theme, "prepare_image", side_effect=AssertionError("should skip prepare_image when card thumb exists")),
                mock.patch.object(generate_theme, "get_brightness", side_effect=_fake_brightness),
                mock.patch.object(generate_theme, "extract_histogram_colors", side_effect=_fake_hist),
                mock.patch.object(generate_theme, "generate_palette", return_value=({"bg": "#112233", "fg": "#eef2f4", "accent": "#44aaee", "accentComplementary": "#ee8844"}, {"bg": "#eef2f4", "fg": "#112233", "accent": "#2277aa", "accentComplementary": "#aa5522"})),
            ):
                generate_theme.main()

            self.assertEqual(captured["brightness_path"], str(fake_card))
            self.assertEqual(captured["hist_path"], str(fake_card))


if __name__ == "__main__":
    unittest.main()
