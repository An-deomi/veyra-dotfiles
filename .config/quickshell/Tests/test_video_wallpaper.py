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


if __name__ == "__main__":
    unittest.main()
