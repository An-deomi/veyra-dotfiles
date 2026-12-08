"""Cached Material You (Matugen) palette generator with Noctalia scheme types."""
from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import threading
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

from xdg_paths import cache_home, state_home

SCHEME_ALIASES: dict[str, str] = {
    "auto": "auto",
    "fidelity": "scheme-fidelity",
    "scheme-fidelity": "scheme-fidelity",
    "tonal-spot": "scheme-tonal-spot",
    "scheme-tonal-spot": "scheme-tonal-spot",
    "expressive": "scheme-expressive",
    "scheme-expressive": "scheme-expressive",
    "vibrant": "scheme-vibrant",
    "scheme-vibrant": "scheme-vibrant",
    "content": "scheme-content",
    "scheme-content": "scheme-content",
    "neutral": "scheme-neutral",
    "scheme-neutral": "scheme-neutral",
    "monochrome": "scheme-monochrome",
    "scheme-monochrome": "scheme-monochrome",
    "rainbow": "scheme-rainbow",
    "scheme-rainbow": "scheme-rainbow",
    "fruit-salad": "scheme-fruit-salad",
    "scheme-fruit-salad": "scheme-fruit-salad",
}

DISK_CACHE_VERSION = 2
MAX_DISK_CACHE_ENTRIES = 96

_CACHE_LOCK = threading.Lock()
_MEM_CACHE: dict[str, dict[str, str]] = {}
_DISK_LOADED_PATH: Path | None = None


def normalize_scheme_type(scheme_type: str | None) -> str:
    if not isinstance(scheme_type, str):
        return "auto"
    cleaned = scheme_type.strip().lower().replace("_", "-")
    return SCHEME_ALIASES.get(cleaned, "auto")


def _scheme_type_for_accent(accent: str) -> str:
    """Use monochrome for near-greyscale accents and fidelity for chromatic ones."""
    hex_str = str(accent).strip().lstrip("#")
    if len(hex_str) >= 6:
        try:
            r = int(hex_str[0:2], 16)
            g = int(hex_str[2:4], 16)
            b = int(hex_str[4:6], 16)
            if max(r, g, b) - min(r, g, b) < 12:
                return "scheme-monochrome"
        except ValueError:
            pass
    return "scheme-fidelity"


def resolve_scheme_type(accent: str, scheme_type: str | None = "auto") -> str:
    normalized = normalize_scheme_type(scheme_type)
    if normalized == "auto":
        return _scheme_type_for_accent(accent)
    return normalized


def _normalize_accent(accent: str) -> str:
    cleaned = str(accent).strip().lstrip("#").lower()
    if len(cleaned) == 8:
        cleaned = cleaned[2:]
    if len(cleaned) == 3:
        cleaned = "".join(ch * 2 for ch in cleaned)
    return "#" + cleaned


def _clamp_contrast(contrast: Any) -> float:
    try:
        val = float(contrast)
    except (TypeError, ValueError):
        return 0.0
    return round(max(-1.0, min(1.0, val)), 2)


def _extract_hex(entry: Any) -> str | None:
    """Support both Matugen 3.x ('#rrggbb') and Matugen 4.x ({'color': '#rrggbb'})."""
    if isinstance(entry, str) and entry:
        return entry
    if isinstance(entry, dict):
        color = entry.get("color") or entry.get("hex")
        if isinstance(color, str) and color:
            return color
    return None


def _parse_matugen_json(data: dict[str, Any]) -> tuple[dict[str, str], dict[str, str]]:
    colors = data.get("colors", {})
    dark_pal: dict[str, str] = {}
    light_pal: dict[str, str] = {}
    if not isinstance(colors, dict):
        return dark_pal, light_pal

    for role, values in colors.items():
        if not isinstance(values, dict):
            continue
        dark_val = _extract_hex(values.get("dark")) or _extract_hex(values.get("default"))
        light_val = _extract_hex(values.get("light")) or _extract_hex(values.get("default"))
        if dark_val:
            dark_pal[f"m3_{role}"] = dark_val
        if light_val:
            light_pal[f"m3_{role}"] = light_val
    return dark_pal, light_pal


def _cache_file(home: str | Path | None = None) -> Path:
    return cache_home(home) / "veyra" / "matugen_cache.json"


def _cache_key(accent: str, is_dark: bool, resolved_scheme: str, contrast: float) -> str:
    mode = "dark" if is_dark else "light"
    return f"{accent}|{mode}|{resolved_scheme}|{contrast:+.2f}"


def _ensure_disk_cache_loaded(home: str | Path | None = None) -> None:
    global _DISK_LOADED_PATH
    path = _cache_file(home)
    if _DISK_LOADED_PATH == path:
        return
    _DISK_LOADED_PATH = path
    if not path.is_file():
        return
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
        if not isinstance(raw, dict) or raw.get("version") != DISK_CACHE_VERSION:
            return
        entries = raw.get("entries")
        if isinstance(entries, dict):
            for k, v in entries.items():
                if isinstance(k, str) and isinstance(v, dict) and v and k not in _MEM_CACHE:
                    _MEM_CACHE[k] = {str(tk): str(tv) for tk, tv in v.items() if isinstance(tv, str)}
    except (OSError, ValueError, TypeError):
        pass


def _save_disk_cache(home: str | Path | None = None) -> None:
    path = _cache_file(home)
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        items = [(k, v) for k, v in _MEM_CACHE.items() if v][-MAX_DISK_CACHE_ENTRIES:]
        payload = json.dumps({"version": DISK_CACHE_VERSION, "entries": dict(items)}, separators=(",", ":"))
        fd, tmp_name = tempfile.mkstemp(prefix=".matugen-cache-", suffix=".tmp", dir=str(path.parent))
        try:
            with os.fdopen(fd, "w", encoding="utf-8") as handle:
                handle.write(payload)
            os.replace(tmp_name, path)
        except BaseException:
            try:
                os.unlink(tmp_name)
            except OSError:
                pass
    except OSError:
        pass


def _invoke_matugen_raw(accent: str, is_dark: bool, resolved_scheme: str, contrast: float) -> dict[str, Any]:
    mode = "dark" if is_dark else "light"
    command = [
        "matugen", "color", "hex", accent,
        "--type", resolved_scheme,
        "--mode", mode,
        "--json", "hex",
        "--dry-run",
    ]
    if abs(contrast) >= 0.01:
        command.extend(["--contrast", f"{contrast:.2f}"])
    result = subprocess.run(
        command, capture_output=True, text=True, check=True, timeout=15
    )
    output = result.stdout
    start = output.find("{")
    if start < 0:
        raise ValueError("Matugen did not return JSON color data")
    return json.loads(output[start:])


def _invoke_matugen(accent: str, is_dark: bool, resolved_scheme: str, contrast: float) -> dict[str, str]:
    data = _invoke_matugen_raw(accent, is_dark, resolved_scheme, contrast)
    dark_pal, light_pal = _parse_matugen_json(data)
    return dark_pal if is_dark else light_pal


def generate_both(
    accent: str,
    scheme_type: str | None = "auto",
    contrast: float = 0.0,
    home: str | Path | None = None,
) -> tuple[dict[str, str], dict[str, str]]:
    """Generate (or return cached) both dark and light Material 3 palettes in one Matugen call."""
    norm_accent = _normalize_accent(accent)
    resolved_scheme = resolve_scheme_type(norm_accent, scheme_type)
    clamped_contrast = _clamp_contrast(contrast)
    dark_key = _cache_key(norm_accent, True, resolved_scheme, clamped_contrast)
    light_key = _cache_key(norm_accent, False, resolved_scheme, clamped_contrast)

    with _CACHE_LOCK:
        _ensure_disk_cache_loaded(home)
        cached_dark = _MEM_CACHE.get(dark_key)
        cached_light = _MEM_CACHE.get(light_key)
        if cached_dark and cached_light:
            _MEM_CACHE[dark_key] = _MEM_CACHE.pop(dark_key)
            _MEM_CACHE[light_key] = _MEM_CACHE.pop(light_key)
            return dict(cached_dark), dict(cached_light)

    # A single Matugen 4.x (and 3.x) invocation returns both dark and light palettes.
    data = _invoke_matugen_raw(norm_accent, True, resolved_scheme, clamped_contrast)
    dark_pal, light_pal = _parse_matugen_json(data)
    if not dark_pal or not light_pal:
        raise ValueError("Matugen returned an empty color palette")

    with _CACHE_LOCK:
        _MEM_CACHE[dark_key] = dict(dark_pal)
        _MEM_CACHE[light_key] = dict(light_pal)
        _save_disk_cache(home)
    return dark_pal, light_pal


def generate(
    accent: str,
    is_dark: bool,
    scheme_type: str | None = "auto",
    contrast: float = 0.0,
    home: str | Path | None = None,
    *,
    persist: bool = True,
) -> dict[str, str]:
    """Generate (or return cached) Material 3 tokens for accent + polarity + scheme."""
    norm_accent = _normalize_accent(accent)
    resolved_scheme = resolve_scheme_type(norm_accent, scheme_type)
    clamped_contrast = _clamp_contrast(contrast)
    key = _cache_key(norm_accent, bool(is_dark), resolved_scheme, clamped_contrast)

    with _CACHE_LOCK:
        _ensure_disk_cache_loaded(home)
        cached = _MEM_CACHE.get(key)
        if cached:
            _MEM_CACHE[key] = _MEM_CACHE.pop(key)
            return dict(cached)

    palette = _invoke_matugen(norm_accent, bool(is_dark), resolved_scheme, clamped_contrast)
    if not palette:
        raise ValueError("Matugen returned an empty color palette")

    with _CACHE_LOCK:
        _MEM_CACHE[key] = dict(palette)
        if persist:
            _save_disk_cache(home)
    return palette


def derive_veyra_colors(
    base_scheme: dict[str, Any],
    m3_palette: dict[str, str],
    is_dark: bool,
    resolved_scheme: str,
) -> dict[str, Any]:
    """Derive a full Veyra colorscheme.json payload from a Matugen M3 palette."""
    out = dict(base_scheme)
    bg = (
        m3_palette.get("m3_surface_container_lowest")
        or m3_palette.get("m3_background")
        or m3_palette.get("m3_surface")
        or str(base_scheme.get("bg", "#080a0b"))
    )
    fg = m3_palette.get("m3_on_surface") or str(base_scheme.get("fg", "#f0f2f4"))
    accent = m3_palette.get("m3_primary") or str(base_scheme.get("accent", "#a77ef5"))
    if resolved_scheme in ("scheme-monochrome", "scheme-neutral"):
        comp = m3_palette.get("m3_secondary") or m3_palette.get("m3_tertiary") or accent
    else:
        comp = m3_palette.get("m3_tertiary") or m3_palette.get("m3_secondary") or accent

    out["bg"] = bg
    out["opaqueBg"] = bg
    out["fg"] = fg
    out["accent"] = accent
    out["accentComplementary"] = comp
    out["wallpaperIsDark"] = bool(is_dark)
    # Remove stale pre-blended derived fields so apply_theme.py and Theme.qml
    # recompute overlayBase/bgSecondary/bgTertiary/muted/border from the new colors.
    for derived_key in (
        "overlayBase",
        "bgSecondary",
        "bgTertiary",
        "bgAccent",
        "bgAccentComplementary",
        "muted",
        "border",
    ):
        out.pop(derived_key, None)
    return out


def _atomic_write_json(path: Path, data: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=f".{path.name}.", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(data, handle, indent=2)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.replace(tmp_name, path)
    except BaseException:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def _read_json_dict(path: Path) -> dict[str, Any]:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def reapply_active_scheme(home: str | Path | None = None) -> bool:
    """Re-derive active colorscheme.json from the current seed using settings_prefs scheme/contrast, then apply."""
    home_str = str(home) if home is not None else os.environ.get("HOME", str(Path.home()))
    state_dir = state_home(home_str) / "veyra"
    scheme_path = state_dir / "colorscheme.json"
    prefs_path = state_dir / "settings_prefs.json"
    seed_path = state_dir / "theme_seed.json"

    current = _read_json_dict(scheme_path)
    if not current or "accent" not in current:
        return False

    prefs = _read_json_dict(prefs_path)
    scheme_type = normalize_scheme_type(prefs.get("matugenSchemeType", "auto"))
    contrast = _clamp_contrast(prefs.get("matugenContrast", 0.0))

    seed_data = _read_json_dict(seed_path)
    last_derived = seed_data.get("lastDerived") if isinstance(seed_data.get("lastDerived"), dict) else {}

    # Detect whether the user switched to a new wallpaper/preset since our last transform.
    current_sig = (
        str(current.get("bg", "")).lower(),
        str(current.get("accent", "")).lower(),
        str(current.get("accentComplementary", "")).lower(),
    )
    last_sig = (
        str(last_derived.get("bg", "")).lower(),
        str(last_derived.get("accent", "")).lower(),
        str(last_derived.get("accentComplementary", "")).lower(),
    )
    if not seed_data.get("seed") or current_sig != last_sig:
        seed_base = {
            "bg": current.get("bg", "#080a0b"),
            "fg": current.get("fg", "#f0f2f4"),
            "accent": current.get("accent", "#a77ef5"),
            "accentComplementary": current.get("accentComplementary", "#f57eb6"),
        }
    else:
        seed_base = dict(seed_data["seed"])

    from color_utils import get_brightness
    is_dark = bool(current.get("wallpaperIsDark", get_brightness(str(seed_base["bg"])) <= 0.5))

    if scheme_type == "auto" and abs(contrast) < 0.01:
        # Restore the un-transformed seed (or cached wallpaper variant if wallpaper mode is active).
        next_scheme = dict(current)
        restored = False
        if current.get("generateFromWallpaper"):
            wp_variant = cache_home(home_str) / "quickshell" / (
                "wallpaper_colorscheme_dark.json" if is_dark else "wallpaper_colorscheme_light.json"
            )
            wp_data = _read_json_dict(wp_variant)
            if wp_data.get("bg") and wp_data.get("accent"):
                for k in ("bg", "fg", "accent", "accentComplementary"):
                    if k in wp_data:
                        next_scheme[k] = wp_data[k]
                next_scheme["opaqueBg"] = next_scheme["bg"]
                restored = True
        if not restored:
            for k in ("bg", "fg", "accent", "accentComplementary"):
                if k in seed_base:
                    next_scheme[k] = seed_base[k]
            next_scheme["opaqueBg"] = next_scheme["bg"]
        for derived_key in ("overlayBase", "bgSecondary", "bgTertiary", "bgAccent", "bgAccentComplementary", "muted", "border"):
            next_scheme.pop(derived_key, None)
    else:
        seed_accent = str(seed_base.get("accent", "#a77ef5"))
        resolved = resolve_scheme_type(seed_accent, scheme_type)
        dark_pal, light_pal = generate_both(seed_accent, scheme_type=scheme_type, contrast=contrast, home=home_str)
        active_pal = dark_pal if is_dark else light_pal
        next_scheme = derive_veyra_colors(current, active_pal, is_dark, resolved)

    _atomic_write_json(
        seed_path,
        {
            "seed": seed_base,
            "lastDerived": {
                "bg": next_scheme.get("bg", ""),
                "accent": next_scheme.get("accent", ""),
                "accentComplementary": next_scheme.get("accentComplementary", ""),
            },
        },
    )
    _atomic_write_json(scheme_path, next_scheme)

    import apply_theme
    apply_theme.main()
    return True


if __name__ == "__main__":
    if "--reapply-active" in sys.argv[1:]:
        ok = reapply_active_scheme()
        raise SystemExit(0 if ok else 1)
