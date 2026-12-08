"""Auto-stage Veyra Glass SDDM theme.conf, background, and avatar (no sudo needed)."""
from __future__ import annotations

import shutil
import sys
from pathlib import Path
from typing import Any

_THEME_ROOT = str(Path(__file__).resolve().parents[1])
if _THEME_ROOT not in sys.path:
    sys.path.insert(0, _THEME_ROOT)

from core.io_utils import atomic_write_text, read_json_dict
from xdg_paths import cache_home, data_home, state_home


def _resolve_current_wallpaper(home_path: Path) -> Path | None:
    wp_file = cache_home(home_path) / "current_wallpaper"
    if not wp_file.is_file():
        return None
    try:
        raw = wp_file.read_text(encoding="utf-8").splitlines()[0].strip()
    except (OSError, IndexError):
        return None
    if not raw:
        return None
    candidate = Path(raw)
    if candidate.is_absolute():
        return candidate if candidate.is_file() else None
    prefs = read_json_dict(state_home(home_path) / "veyra" / "settings_prefs.json")
    wp_dir_str = str(prefs.get("wallpaperDirectory") or "").strip()
    wp_dir = Path(wp_dir_str).expanduser() if wp_dir_str else (home_path / "Pictures" / "Wallpapers")
    resolved = wp_dir / raw
    return resolved if resolved.is_file() else None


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


def apply(home: str, colors: dict[str, Any]) -> bool:
    """Keep ~/.local/share/veyra/sddm-theme/ synced with active palette & wallpaper."""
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
        if _copy_if_changed(wp, stage_dir / "background.jpg"):
            changed = True

    face = home_path / ".face"
    if face.is_file():
        if _copy_if_changed(face, stage_dir / "avatar.jpg"):
            changed = True

    return changed
