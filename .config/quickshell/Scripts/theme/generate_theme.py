#!/usr/bin/env python3
import sys

sys.dont_write_bytecode = True

import json
import os
from pathlib import Path

from core.io_utils import atomic_write_json, read_json_dict
from xdg_paths import cache_home, state_home
from theme_extractors.image_utils import prepare_image
from theme_extractors.magick_utils import extract_histogram_colors, get_brightness
from theme_extractors.palette import generate_palette

_SYSTEM_DIR = str(Path(__file__).resolve().parents[1] / "system")
if _SYSTEM_DIR not in sys.path:
    sys.path.insert(0, _SYSTEM_DIR)

from video_wallpaper import card_thumb_path_for, is_video_path, resolve_image_path

WALLPAPER_CACHE_VERSION = 2
MAX_WALLPAPER_CACHE_ENTRIES = 128


def write_json_atomic(path, data):
    """Write palette JSON atomically so FileView never reads a partial file."""
    atomic_write_json(path, data, indent=2, durable=True)


def _wallpaper_cache_path() -> Path:
    return cache_home() / "veyra" / "wallpaper_extract_cache.json"


def _wallpaper_cache_key(image_path: str) -> str | None:
    try:
        resolved = os.path.realpath(image_path)
        st = os.stat(resolved)
        return f"{resolved}|{st.st_size}|{st.st_mtime_ns}"
    except OSError:
        return None


def _load_cached_extraction(image_path: str):
    key = _wallpaper_cache_key(image_path)
    if not key:
        return None, None
    data = read_json_dict(_wallpaper_cache_path())
    if data.get("version") != WALLPAPER_CACHE_VERSION:
        return key, None
    entries = data.get("entries")
    if not isinstance(entries, dict):
        return key, None
    hit = entries.get(key)
    if (
        isinstance(hit, dict)
        and isinstance(hit.get("dark"), dict)
        and isinstance(hit.get("light"), dict)
        and "is_dark" in hit
    ):
        return key, hit
    return key, None


def _save_cached_extraction(key: str | None, is_dark: bool, generated_dark: dict, generated_light: dict) -> None:
    if not key:
        return
    path = _wallpaper_cache_path()
    data = read_json_dict(path)
    entries = data.get("entries") if data.get("version") == WALLPAPER_CACHE_VERSION and isinstance(data.get("entries"), dict) else {}
    entries.pop(key, None)
    entries[key] = {
        "is_dark": bool(is_dark),
        "dark": generated_dark,
        "light": generated_light,
    }
    trimmed = dict(list(entries.items())[-MAX_WALLPAPER_CACHE_ENTRIES:])
    try:
        atomic_write_json(path, {"version": WALLPAPER_CACHE_VERSION, "entries": trimmed}, indent=None, durable=False)
    except OSError:
        pass


def main():
    if len(sys.argv) < 2:
        print("Usage: generate_theme.py <image_path>")
        sys.exit(1)

    raw_input = sys.argv[1]
    if not os.path.exists(raw_input):
        print(f"Error: image not found: {raw_input}")
        sys.exit(1)

    if is_video_path(raw_input):
        image_path = resolve_image_path(raw_input)
        if not image_path or not os.path.exists(image_path):
            print(f"Error: failed to extract thumbnail from video: {raw_input}")
            sys.exit(1)
    else:
        image_path = raw_input

    cache_key, cached = _load_cached_extraction(image_path)
    if cached is not None:
        is_dark = bool(cached["is_dark"])
        generated_dark = dict(cached["dark"])
        generated_light = dict(cached["light"])
    else:
        magick_path = None
        try:
            card_thumb = card_thumb_path_for(raw_input)
            if card_thumb.is_file() and card_thumb.stat().st_size > 0:
                magick_path = str(card_thumb)
        except OSError:
            magick_path = None
        if magick_path is None:
            _, magick_path = prepare_image(image_path)
        brightness = get_brightness(magick_path)
        is_dark = brightness <= 0.4

        histogram_colors = extract_histogram_colors(magick_path)
        if not histogram_colors:
            print("Error: ImageMagick returned no colors.")
            sys.exit(1)

        generated_dark, generated_light = generate_palette(histogram_colors)
        if not generated_dark:
            print("Error processing colors.")
            sys.exit(1)
        _save_cached_extraction(cache_key, is_dark, generated_dark, generated_light)

    cache_dir = os.path.join(str(cache_home()), "quickshell")
    os.makedirs(cache_dir, exist_ok=True)

    # Active scheme is user state; wallpaper variants are regenerable cache.
    state_dir = os.path.join(str(state_home()), "veyra")
    os.makedirs(state_dir, exist_ok=True)

    # Apply the user's chosen Material You scheme style / contrast / dark surface tint.
    effective_dark = dict(generated_dark)
    effective_light = dict(generated_light)
    prefs = read_json_dict(os.path.join(state_dir, "settings_prefs.json"))
    scheme_type = str(prefs.get("matugenSchemeType", "auto"))
    try:
        contrast = float(prefs.get("matugenContrast", 0.0))
    except (TypeError, ValueError):
        contrast = 0.0

    from matugen_palette import clamp_surface_tint, derive_veyra_colors, generate_both, resolve_scheme_type, tint_dark_bg

    surface_tint = clamp_surface_tint(prefs.get("darkSurfaceTint", 1.0))

    raw_dark_bg = str(generated_dark.get("bg", "#080a0b"))
    tinted_dark_bg = tint_dark_bg(
        raw_dark_bg,
        str(generated_dark.get("accent", "#a77ef5")),
        strength=surface_tint,
        contrast=contrast,
    )
    wallpaper_dark_out = dict(generated_dark)
    wallpaper_dark_out["bg"] = tinted_dark_bg
    wallpaper_dark_out["opaqueBg"] = tinted_dark_bg
    wallpaper_dark_out["rawBg"] = raw_dark_bg
    # Keep the raw wallpaper colors (plus lifted dark bg + rawBg) so switching back to Auto restores them losslessly.
    wallpaper_file_dark = os.path.join(cache_dir, "wallpaper_colorscheme_dark.json")
    write_json_atomic(wallpaper_file_dark, wallpaper_dark_out)

    wallpaper_file_light = os.path.join(cache_dir, "wallpaper_colorscheme_light.json")
    write_json_atomic(wallpaper_file_light, generated_light)

    if scheme_type != "auto" or abs(contrast) >= 0.01:
        try:
            seed_accent = str(generated_dark.get("accent", "#a77ef5"))
            resolved = resolve_scheme_type(seed_accent, scheme_type)
            dark_m3, light_m3 = generate_both(
                seed_accent,
                scheme_type=scheme_type,
                contrast=contrast,
                surface_tint=surface_tint,
            )
            effective_dark = derive_veyra_colors(generated_dark, dark_m3, True, resolved)
            effective_light = derive_veyra_colors(generated_light, light_m3, False, resolved)
        except Exception as exc:
            print(f"Warning: Matugen scheme transform failed ({exc}); using histogram palette", file=sys.stderr)
    else:
        effective_dark["bg"] = tinted_dark_bg
        effective_dark["opaqueBg"] = tinted_dark_bg

    active_file = os.path.join(state_dir, "colorscheme.json")
    legacy_active_file = os.path.join(cache_dir, "colorscheme.json")
    read_file = active_file if os.path.exists(active_file) else legacy_active_file
    should_write_active = True
    user_is_dark = is_dark

    curr_data = read_json_dict(read_file)
    if curr_data:
        should_write_active = curr_data.get("generateFromWallpaper", False)
        if "wallpaperIsDark" in curr_data:
            user_is_dark = curr_data["wallpaperIsDark"]

    if len(sys.argv) >= 3:
        should_write_active = sys.argv[2].lower() in ["true", "1", "yes"]

    active_generated = dict(effective_dark if user_is_dark else effective_light)
    active_generated["wallpaperIsDark"] = user_is_dark

    wallpaper_file = os.path.join(cache_dir, "wallpaper_colorscheme.json")
    write_json_atomic(wallpaper_file, active_generated)

    if should_write_active:
        raw_seed = generated_dark if user_is_dark else generated_light
        write_json_atomic(
            os.path.join(state_dir, "theme_seed.json"),
            {
                "seed": {
                    "bg": raw_seed.get("bg", "#080a0b"),
                    "fg": raw_seed.get("fg", "#f0f2f4"),
                    "accent": raw_seed.get("accent", "#a77ef5"),
                    "accentComplementary": raw_seed.get("accentComplementary", "#f57eb6"),
                },
                "lastDerived": {
                    "bg": active_generated.get("bg", ""),
                    "accent": active_generated.get("accent", ""),
                    "accentComplementary": active_generated.get("accentComplementary", ""),
                },
            },
        )
        write_json_atomic(active_file, active_generated)
        print("Success: Generated colorscheme.json and wallpaper variants")
    else:
        print("Success: Generated wallpaper variants (active colorscheme preserved)")

    print(
        "COLORS:"
        + json.dumps(
            {
                "dark": effective_dark,
                "light": effective_light,
                "activeIsDark": user_is_dark,
            }
        )
    )


if __name__ == "__main__":
    main()
