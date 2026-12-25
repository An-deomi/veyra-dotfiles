#!/usr/bin/env python3
"""Video wallpaper discovery, cached thumbnailing, and mpvpaper playback helper."""
from __future__ import annotations

import sys

sys.dont_write_bytecode = True

import argparse
import concurrent.futures
import contextlib
import fcntl
import hashlib
import json
import os
import random
import shutil
import subprocess
import tempfile
import time
from pathlib import Path
from typing import Any, Iterator

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif"}
VIDEO_EXTS = {".mp4", ".webm"}
ALL_EXTS = IMAGE_EXTS | VIDEO_EXTS
_BASE_MPV_OPTIONS = (
    "config=no ytdl=no load-scripts=no load-stats-overlay=no load-console=no "
    "load-select=no load-positioning=no load-commands=no load-context-menu=no "
    "load-auto-profiles=no osc=no osd-level=0 audio=no loop-file=inf panscan=1.0"
)
DEFAULT_MPV_OPTIONS = f"{_BASE_MPV_OPTIONS} hwdec=auto-safe"
INTEL_VAAPI_MPV_OPTIONS = f"{_BASE_MPV_OPTIONS} hwdec=vaapi,vaapi-copy gpu-hwdec-interop=vaapi"
THUMB_MAX_WIDTH = 1920


def is_video_path(path: str | Path) -> bool:
    """Return True if *path* has a supported video wallpaper extension."""
    if not path:
        return False
    return Path(str(path)).suffix.lower() in VIDEO_EXTS


def thumb_cache_dir(home: str | Path | None = None) -> Path:
    """Return the directory storing cached PNG thumbnails for video wallpapers."""
    if home is not None:
        base = Path(home).expanduser() / ".cache"
    else:
        xdg = os.environ.get("XDG_CACHE_HOME", "").strip()
        base = Path(xdg).expanduser() if xdg else (Path.home() / ".cache")
    return base / "veyra" / "video-thumbs"


def thumb_path_for(video_path: str | Path, home: str | Path | None = None) -> Path:
    """Return the deterministic cached PNG path keyed by realpath, size, and mtime_ns."""
    resolved = os.path.realpath(str(video_path))
    st = os.stat(resolved)
    key = f"{resolved}|{st.st_size}|{st.st_mtime_ns}".encode("utf-8")
    digest = hashlib.sha256(key).hexdigest()[:24]
    return thumb_cache_dir(home) / f"{digest}.png"


def _run_ffmpeg_frame(ffmpeg: str, video_path: str, output_path: str, seek_sec: str | None, timeout: int) -> bool:
    cmd = [ffmpeg, "-nostdin", "-y", "-hide_banner", "-loglevel", "error"]
    if seek_sec is not None:
        cmd.extend(["-ss", seek_sec])
    cmd.extend([
        "-i", video_path,
        "-vf", f"scale='min({THUMB_MAX_WIDTH},iw)':-2",
        "-frames:v", "1",
        output_path,
    ])
    try:
        res = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout, check=False)
        return res.returncode == 0 and os.path.isfile(output_path) and os.path.getsize(output_path) > 0
    except (OSError, subprocess.SubprocessError):
        return False


def ensure_thumbnail(
    video_path: str | Path,
    home: str | Path | None = None,
    timeout: int = 12,
) -> Path | None:
    """Return a cached PNG thumbnail for *video_path*, generating it via ffmpeg if needed."""
    src = Path(str(video_path))
    if not src.is_file():
        return None
    try:
        target = thumb_path_for(src, home=home)
    except OSError:
        return None

    try:
        if target.is_file() and target.stat().st_size > 0:
            return target
    except OSError:
        pass

    ffmpeg = shutil.which("ffmpeg")
    if not ffmpeg:
        return None

    try:
        target.parent.mkdir(parents=True, exist_ok=True)
    except OSError:
        return None

    fd, tmp_name = tempfile.mkstemp(prefix=".thumb-", suffix=".png", dir=str(target.parent))
    os.close(fd)
    try:
        ok = _run_ffmpeg_frame(ffmpeg, str(src), tmp_name, "00:00:01", timeout)
        if not ok:
            ok = _run_ffmpeg_frame(ffmpeg, str(src), tmp_name, None, timeout)
        if ok:
            os.chmod(tmp_name, 0o644)
            os.replace(tmp_name, target)
            return target
    except OSError:
        pass
    finally:
        try:
            if os.path.exists(tmp_name):
                os.unlink(tmp_name)
        except OSError:
            pass
    return None


def resolve_image_path(path: str | Path, home: str | Path | None = None) -> str:
    """Resolve a wallpaper path to a static image path (cached PNG for videos)."""
    raw = str(path or "").strip()
    if not raw:
        return ""
    if is_video_path(raw):
        thumb = ensure_thumbnail(raw, home=home)
        return str(thumb) if thumb is not None else ""
    return raw


def _iter_wallpaper_files(directory: str | Path) -> list[Path]:
    root = Path(str(directory)).expanduser()
    if not root.is_dir():
        return []
    found: list[Path] = []
    try:
        entries = list(os.scandir(root))
    except OSError:
        return []

    for entry in entries:
        try:
            if entry.is_file():
                p = Path(entry.path)
                if p.suffix.lower() in ALL_EXTS:
                    found.append(p)
            elif entry.is_dir(follow_symlinks=False):
                try:
                    sub_entries = list(os.scandir(entry.path))
                except OSError:
                    continue
                for sub in sub_entries:
                    try:
                        if sub.is_file():
                            p = Path(sub.path)
                            if p.suffix.lower() in ALL_EXTS:
                                found.append(p)
                    except OSError:
                        continue
        except OSError:
            continue

    found.sort(key=lambda p: (p.name.lower(), str(p)))
    return found


def is_animated_webp(path: Path) -> bool:
    """Return True if *path* is a WebP container carrying an ANIM chunk header."""
    try:
        with open(path, "rb") as handle:
            hdr = handle.read(64)
        return len(hdr) >= 16 and hdr[:4] == b"RIFF" and hdr[8:12] == b"WEBP" and b"ANIM" in hdr
    except OSError:
        return False


def is_animated_path(path: str | Path) -> bool:
    """Return True for videos (.mp4, .webm), GIFs, and animated WebP files."""
    if not path:
        return False
    p = Path(str(path))
    ext = p.suffix.lower()
    if ext in VIDEO_EXTS or ext == ".gif":
        return True
    if ext == ".webp":
        return is_animated_webp(p)
    return False


def _build_entry(path: Path, preview_path: str) -> dict[str, Any]:
    ext = path.suffix.lower()
    is_vid = ext in VIDEO_EXTS
    is_anim = is_animated_path(path)
    badge = ext.lstrip(".").upper() if is_anim else ""
    return {
        "name": path.name,
        "rawPath": str(path),
        "previewPath": preview_path,
        "filePath": f"file://{preview_path}" if preview_path else "",
        "isVideo": is_vid,
        "videoExt": ext.lstrip(".").upper() if is_vid else "",
        "isAnimated": is_anim,
        "mediaBadge": badge,
    }


def scan_wallpapers(directory: str | Path, home: str | Path | None = None) -> list[dict[str, Any]]:
    """Scan *directory* (depth 2) for images and videos, ensuring cached PNG thumbs for videos."""
    files = _iter_wallpaper_files(directory)
    previews: dict[str, str] = {}
    pending_videos: list[Path] = []

    for p in files:
        if p.suffix.lower() in VIDEO_EXTS:
            try:
                cached = thumb_path_for(p, home=home)
                if cached.is_file() and cached.stat().st_size > 0:
                    previews[str(p)] = str(cached)
                    continue
            except OSError:
                pass
            pending_videos.append(p)
        else:
            previews[str(p)] = str(p)

    if pending_videos:
        def _extract(vp: Path) -> tuple[str, str]:
            thumb = ensure_thumbnail(vp, home=home)
            return str(vp), (str(thumb) if thumb is not None else "")

        with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
            for raw, preview in pool.map(_extract, pending_videos):
                previews[raw] = preview

    return [_build_entry(p, previews.get(str(p), "")) for p in files]


def pick_random_wallpaper(directory: str | Path, home: str | Path | None = None) -> dict[str, Any] | None:
    """Select one random wallpaper from *directory* without generating unused thumbnails."""
    files = _iter_wallpaper_files(directory)
    if not files:
        return None
    chosen = random.choice(files)
    preview = resolve_image_path(chosen, home=home)
    return _build_entry(chosen, preview)


@contextlib.contextmanager
def _mpvpaper_lock() -> Iterator[None]:
    """Serialize mpvpaper play/stop transitions across concurrent helper calls."""
    runtime_dir = os.environ.get("XDG_RUNTIME_DIR", "").strip() or tempfile.gettempdir()
    lock_path = Path(runtime_dir) / f"veyra-mpvpaper-{os.getuid()}.lock"
    handle = None
    try:
        handle = open(lock_path, "a+", encoding="utf-8")
        fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
        yield
    finally:
        if handle is not None:
            try:
                fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
            except OSError:
                pass
            handle.close()


def _wait_mpvpaper_exit(pgrep: str, attempts: int = 10) -> bool:
    for _ in range(attempts):
        try:
            chk = subprocess.run([pgrep, "-x", "mpvpaper"], capture_output=True, timeout=2, check=False)
        except (OSError, subprocess.SubprocessError):
            return False
        if chk.returncode != 0:
            return True
        time.sleep(0.05)
    return False


def _stop_mpvpaper_unlocked() -> bool:
    """Stop any running mpvpaper process, escalating to SIGKILL if it refuses SIGTERM."""
    pkill = shutil.which("pkill")
    if not pkill:
        return False
    try:
        res = subprocess.run([pkill, "-x", "mpvpaper"], capture_output=True, text=True, timeout=3, check=False)
    except (OSError, subprocess.SubprocessError):
        return False

    if res.returncode == 0:
        pgrep = shutil.which("pgrep")
        if pgrep and not _wait_mpvpaper_exit(pgrep, attempts=10):
            try:
                subprocess.run([pkill, "-KILL", "-x", "mpvpaper"], capture_output=True, text=True, timeout=3, check=False)
            except (OSError, subprocess.SubprocessError):
                return False
            _wait_mpvpaper_exit(pgrep, attempts=10)
    return True


def stop_mpvpaper() -> bool:
    """Stop any running mpvpaper process under the transition lock."""
    with _mpvpaper_lock():
        return _stop_mpvpaper_unlocked()


def mpvpaper_supports_auto_pause(binary: str) -> bool:
    """Return True if *binary* advertises --auto-pause support in --help."""
    try:
        res = subprocess.run([binary, "--help"], capture_output=True, text=True, timeout=3, check=False)
        text = (res.stdout or "") + (res.stderr or "")
        return "--auto-pause" in text
    except (OSError, subprocess.SubprocessError):
        return False


def _drm_vendor_for_device(device_path: str) -> str:
    card_name = os.path.basename(str(device_path or "").strip())
    if not card_name.startswith("card"):
        return ""
    vendor_file = Path("/sys/class/drm") / card_name / "device" / "vendor"
    try:
        return vendor_file.read_text(encoding="utf-8").strip().lower()
    except OSError:
        return ""


def _mpvpaper_env(base_env: dict[str, str] | None = None) -> dict[str, str]:
    """Use Intel iHD VA-API when Hyprland renders on Intel DRM despite NVIDIA env vars."""
    env = dict(os.environ if base_env is None else base_env)
    drm_devices = env.get("AQ_DRM_DEVICES", "").strip()
    primary_drm = drm_devices.split(":", 1)[0].strip() if drm_devices else ""
    vendor = _drm_vendor_for_device(primary_drm) if primary_drm else ""
    if vendor == "0x8086":
        libva = env.get("LIBVA_DRIVER_NAME", "").strip().lower()
        if libva in ("", "nvidia"):
            has_ihd = any(
                os.path.isfile(path)
                for path in ("/usr/lib/dri/iHD_drv_video.so", "/usr/lib64/dri/iHD_drv_video.so")
            )
            if has_ihd:
                env["LIBVA_DRIVER_NAME"] = "iHD"
            elif libva == "nvidia":
                env.pop("LIBVA_DRIVER_NAME", None)
        if env.get("GBM_BACKEND", "").strip().lower().startswith("nvidia"):
            env.pop("GBM_BACKEND", None)
        if env.get("__GLX_VENDOR_LIBRARY_NAME", "").strip().lower() == "nvidia":
            env.pop("__GLX_VENDOR_LIBRARY_NAME", None)
    return env


def _mpv_options_for_env(env: dict[str, str]) -> str:
    if env.get("LIBVA_DRIVER_NAME", "").strip() == "iHD":
        return INTEL_VAAPI_MPV_OPTIONS
    return DEFAULT_MPV_OPTIONS


def play_video(video_path: str | Path, output: str = "ALL") -> dict[str, Any]:
    """Stop any previous mpvpaper instance and launch *video_path* on *output*."""
    binary = shutil.which("mpvpaper")
    if not binary:
        return {
            "ok": False,
            "code": "missing-mpvpaper",
            "error": "mpvpaper is not installed. Install mpvpaper to play video wallpapers.",
        }

    src = str(video_path or "").strip()
    if not src or not os.path.isfile(src):
        return {
            "ok": False,
            "code": "missing-file",
            "error": f"Video wallpaper not found: {src}",
        }

    with _mpvpaper_lock():
        _stop_mpvpaper_unlocked()

        mpv_env = _mpvpaper_env()
        cmd = [binary, "-o", _mpv_options_for_env(mpv_env), output or "ALL", src]

        with tempfile.TemporaryFile() as err_file:
            try:
                proc = subprocess.Popen(
                    cmd,
                    stdin=subprocess.DEVNULL,
                    stdout=subprocess.DEVNULL,
                    stderr=err_file,
                    env=mpv_env,
                    start_new_session=True,
                )
            except OSError as exc:
                return {
                    "ok": False,
                    "code": "launch-failed",
                    "error": f"Failed to launch mpvpaper: {exc}",
                }

            time.sleep(0.15)
            rc = proc.poll()
            if rc is not None and rc != 0:
                err_file.seek(0)
                detail = err_file.read(400).decode("utf-8", errors="replace").strip()
                return {
                    "ok": False,
                    "code": "launch-failed",
                    "error": detail or f"mpvpaper exited with code {rc}",
                }

    return {"ok": True, "path": src, "output": output or "ALL"}


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Veyra video wallpaper helper")
    sub = parser.add_subparsers(dest="command", required=True)

    scan_p = sub.add_parser("scan")
    scan_p.add_argument("directory")

    thumb_p = sub.add_parser("thumb")
    thumb_p.add_argument("path")

    play_p = sub.add_parser("play")
    play_p.add_argument("video_path")
    play_p.add_argument("--output", default="ALL")

    sub.add_parser("stop")

    rand_p = sub.add_parser("random")
    rand_p.add_argument("directory")

    args = parser.parse_args(argv)

    if args.command == "scan":
        print(json.dumps(scan_wallpapers(args.directory)))
        return 0

    if args.command == "thumb":
        thumb = ensure_thumbnail(args.path)
        ok = thumb is not None
        print(json.dumps({"ok": ok, "path": args.path, "thumbPath": str(thumb) if ok else ""}))
        return 0 if ok else 1

    if args.command == "play":
        result = play_video(args.video_path, output=args.output)
        print(json.dumps(result))
        if result.get("ok"):
            return 0
        return 2 if result.get("code") == "missing-mpvpaper" else 1

    if args.command == "stop":
        stop_mpvpaper()
        print(json.dumps({"ok": True}))
        return 0

    if args.command == "random":
        entry = pick_random_wallpaper(args.directory)
        if entry is None:
            print(json.dumps({"ok": False, "error": "No wallpapers found"}))
            return 1
        print(json.dumps(entry))
        return 0

    return 1


if __name__ == "__main__":
    raise SystemExit(main())
