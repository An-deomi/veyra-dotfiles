"""Auto-stage Veyra Glass SDDM theme.conf, background, and avatar (and sync live if writable)."""
from __future__ import annotations

import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

_THEME_ROOT = str(Path(__file__).resolve().parents[1])
if _THEME_ROOT not in sys.path:
    sys.path.insert(0, _THEME_ROOT)
_SYSTEM_DIR = str(Path(__file__).resolve().parents[2] / "system")
if _SYSTEM_DIR not in sys.path:
    sys.path.insert(0, _SYSTEM_DIR)

from core.io_utils import atomic_write_text, read_json_dict
from video_wallpaper import ensure_thumbnail, is_video_path
from xdg_paths import cache_home, data_home, state_home

SYSTEM_SDDM_DIR = Path("/usr/share/sddm/themes/veyra-glass")
CONVERT_SUFFIXES = {".png", ".gif", ".webp", ".avif", ".jxl", ".bmp", ".tiff", ".tif"}


def _resolve_current_wallpaper(home_path: Path) -> Path | None:
    cache_root = cache_home(home_path)
    prefs = read_json_dict(state_home(home_path) / "veyra" / "settings_prefs.json")
    wp_dir_str = str(prefs.get("wallpaperDirectory") or "").strip()
    wp_dir = Path(wp_dir_str).expanduser() if wp_dir_str else (home_path / "Pictures" / "Wallpapers")

    resolved_wp: Path | None = None
    for wp_file in (cache_root / "quickshell" / "current_wallpaper", cache_root / "current_wallpaper"):
        if not wp_file.is_file():
            continue
        try:
            lines = wp_file.read_text(encoding="utf-8").splitlines()
            raw = lines[0].strip() if lines else ""
        except OSError:
            continue
        if not raw:
            continue
        candidate = Path(raw)
        if candidate.is_absolute():
            if candidate.is_file():
                resolved_wp = candidate
                break
        else:
            resolved = wp_dir / raw
            if resolved.is_file():
                resolved_wp = resolved
                break

    # Fallback: query live awww daemon if available.
    if resolved_wp is None and shutil.which("awww"):
        try:
            res = subprocess.run(["awww", "query"], capture_output=True, text=True, timeout=2, check=False)
            for line in res.stdout.splitlines():
                marker = "currently displaying: image: "
                if marker in line:
                    p = Path(line.split(marker, 1)[1].strip())
                    if p.is_file():
                        resolved_wp = p
                        break
        except (OSError, subprocess.SubprocessError):
            pass

    if resolved_wp is not None and is_video_path(resolved_wp):
        return ensure_thumbnail(resolved_wp, home=home_path)
    return resolved_wp


def _copy_if_changed(src: Path, dst: Path) -> bool:
    try:
        src_stat = src.stat()
        if dst.is_file():
            dst_stat = dst.stat()
            if dst_stat.st_size == src_stat.st_size and int(dst_stat.st_mtime) == int(src_stat.st_mtime):
                return False
        shutil.copy2(src, dst)
        return True
    except OSError:
        return False


def _stage_wallpaper_image(wp: Path, stage_dir: Path, home_path: Path | None = None) -> bool:
    """Copy or render frame 0 of *wp* into stage_dir/background.jpg only when source changes."""
    if is_video_path(wp):
        thumb = ensure_thumbnail(wp, home=home_path)
        if thumb is None:
            return False
        wp = thumb
    dst = stage_dir / "background.jpg"
    marker_file = stage_dir / ".bg-source"
    try:
        st = wp.stat()
        sig = f"{wp.resolve()}|{st.st_size}|{st.st_mtime_ns}"
    except OSError:
        return False

    if dst.is_file() and marker_file.is_file():
        try:
            if marker_file.read_text(encoding="utf-8").strip() == sig:
                return False
        except OSError:
            pass

    magick = shutil.which("magick")
    if wp.suffix.lower() in CONVERT_SUFFIXES and magick:
        fd, tmp_name = tempfile.mkstemp(prefix=".sddm-bg-", suffix=".jpg", dir=str(stage_dir))
        os.close(fd)
        try:
            res = subprocess.run(
                [magick, f"{wp}[0]", "-strip", "-quality", "92", tmp_name],
                capture_output=True,
                text=True,
                timeout=15,
                check=False,
            )
            if res.returncode == 0 and os.path.getsize(tmp_name) > 0:
                os.chmod(tmp_name, 0o644)
                os.replace(tmp_name, dst)
                atomic_write_text(marker_file, sig + "\n", mode=0o600, durable=False)
                return True
        except (OSError, subprocess.SubprocessError):
            pass
        finally:
            try:
                if os.path.exists(tmp_name):
                    os.unlink(tmp_name)
            except OSError:
                pass

    try:
        shutil.copy2(wp, dst)
        os.chmod(dst, 0o644)
        atomic_write_text(marker_file, sig + "\n", mode=0o600, durable=False)
        return True
    except OSError:
        return False


def _sync_writable_file(src: Path, dst: Path) -> bool:
    """Write *src* bytes in-place into *dst* if *dst* is user-writable (works inside root-owned dir)."""
    if not src.is_file() or not dst.is_file() or dst.is_symlink():
        return False
    if not os.access(dst, os.W_OK):
        return False
    try:
        src_bytes = src.read_bytes()
        if dst.read_bytes() == src_bytes:
            return False
        with open(dst, "wb") as handle:
            handle.write(src_bytes)
            handle.flush()
        return True
    except OSError:
        return False


def apply(home: str, colors: dict[str, Any], system_dir: Path | None = SYSTEM_SDDM_DIR) -> bool:
    """Keep ~/.local/share/veyra/sddm-theme/ synced and mirror into system SDDM data files if writable."""
    home_path = Path(home).expanduser() if home else Path.home()
    stage_dir = data_home(home_path) / "veyra" / "sddm-theme"
    if not (stage_dir / "Main.qml").is_file():
        return False

    prefs = read_json_dict(state_home(home_path) / "veyra" / "settings_prefs.json")
    font = str(prefs.get("fontFamily") or "Geist").strip() or "Geist"
    clock24h = "true" if bool(prefs.get("lockScreen24h", prefs.get("clock24h", False))) else "false"

    bg = str(colors.get("opaqueBg") or colors.get("bg") or "#08080c")
    fg = str(colors.get("fg") or "#f0eff4")
    accent = str(colors.get("accent") or "#47688b")
    comp = str(colors.get("accentComplementary") or accent)

    conf_text = (
        "[General]\n"
        "background=background.jpg\n"
        f"font={font}\n"
        f"accent={accent}\n"
        f"accentComplementary={comp}\n"
        f"bg={bg}\n"
        f"fg={fg}\n"
        f"clock24h={clock24h}\n"
    )
    changed = atomic_write_text(stage_dir / "theme.conf", conf_text, mode=0o644, durable=False)

    wp = _resolve_current_wallpaper(home_path)
    if wp is not None:
        if _stage_wallpaper_image(wp, stage_dir, home_path=home_path):
            changed = True

    face = home_path / ".face"
    if face.is_file():
        if _copy_if_changed(face, stage_dir / "avatar.jpg"):
            changed = True

    # Mirror the 3 pure data files into /usr/share/sddm/themes/veyra-glass/ automatically
    # when install-sddm.sh has granted the user write access to those data files.
    if system_dir is not None and system_dir.is_dir():
        for name in ("theme.conf", "background.jpg", "avatar.jpg"):
            if _sync_writable_file(stage_dir / name, system_dir / name):
                changed = True

    return changed
