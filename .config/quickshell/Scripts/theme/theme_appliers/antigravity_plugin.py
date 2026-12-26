"""Dynamically update the Veyra Pixel Antigravity theme plugin from Veyra shell colors."""
from __future__ import annotations

import json
import os
import re
import sys
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

if __package__ in (None, ""):
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from color_utils import (  # noqa: E402
    _hsl_hex,
    blend_hex,
    contrast_ratio,
    get_brightness,
    rgb_to_hsl,
    sanitize_color,
)
from core.io_utils import atomic_write_text  # noqa: E402

PLUGIN_REL_PATH = Path(".gemini/config/plugins/veyra-pixel")
TOKEN_RE = re.compile(r"\{\{([a-z_]+)\}\}")

SOFT_DARK = "#141820"
SOFT_LIGHT = "#f2f4f8"
DEFAULT_ACCENT = "#8fa9db"
DEFAULT_WARM = "#e3be6d"

DARK_WALLPAPERS = {
    "home": {
        "src": "assets/winter-dusk-home.svg",
        "rendering": "pixelated",
        "opacity": 0.92,
    },
    "chat": {
        "src": "assets/winter-dusk-chat.svg",
        "rendering": "pixelated",
        "opacity": 0.88,
    },
    "chatColumn": {
        "src": "assets/winter-dusk-column.svg",
        "rendering": "pixelated",
        "opacity": 0.85,
    },
}

LIGHT_WALLPAPERS = {
    "home": {
        "src": "assets/overcast-morning-home.svg",
        "rendering": "pixelated",
        "opacity": 0.92,
    },
    "chat": {
        "src": "assets/overcast-morning-chat.svg",
        "rendering": "pixelated",
        "opacity": 0.85,
    },
    "chatColumn": {
        "src": "assets/overcast-morning-column.svg",
        "rendering": "pixelated",
        "opacity": 0.82,
    },
}

# Semantic hues keep code readable while gently harmonizing with the active wallpaper.
_SYNTAX_HUES: dict[str, float] = {
    "property": 216.0,
    "deleted": 354.0,
    "inserted": 144.0,
    "tag": 208.0,
    "constant": 42.0,
    "number": 28.0,
    "string": 142.0,
    "attrName": 40.0,
    "builtin": 192.0,
    "keyword": 262.0,
    "function": 212.0,
    "className": 43.0,
    "regex": 190.0,
}


def _safe_hex(value: Any, fallback: str) -> str:
    if not value:
        return fallback
    cleaned = sanitize_color(value).strip().lower()
    if re.fullmatch(r"#[0-9a-f]{3}", cleaned):
        cleaned = "#" + "".join(ch * 2 for ch in cleaned[1:])
    if re.fullmatch(r"#[0-9a-f]{6}", cleaned):
        return cleaned
    return fallback


def _hex_to_hsl(color: str) -> tuple[float, float, float]:
    c = _safe_hex(color, DEFAULT_ACCENT)
    r, g, b = (int(c[i:i + 2], 16) for i in (1, 3, 5))
    return rgb_to_hsl(r, g, b)


def _clamp_not_extreme(hex_color: str, is_dark: bool, *, is_surface: bool = False) -> str:
    """Keep colors off pure #000000/#ffffff and keep surfaces calm and matte."""
    h, s, l = _hex_to_hsl(hex_color)
    if is_surface:
        if is_dark:
            s = min(s, 0.30)
            l = max(0.085, min(0.13, l))
        else:
            s = min(s, 0.22)
            l = max(0.90, min(0.935, l))
    else:
        l = max(0.06, min(0.955, l))
    out = _hsl_hex(h, s, l)
    if out == "#000000":
        return "#0c0e14"
    if out == "#ffffff":
        return "#f5f7fa"
    return out


def _ensure_aa(fg: str, *surfaces: str, min_ratio: float = 4.5) -> str:
    """Guarantee >= min_ratio contrast against every provided surface without pure black/white."""
    candidate = _safe_hex(fg, SOFT_LIGHT)
    if not surfaces:
        return candidate
    if min(contrast_ratio(candidate, s) for s in surfaces) >= min_ratio:
        return _clamp_not_extreme(candidate, False)

    light_min = min(contrast_ratio(SOFT_LIGHT, s) for s in surfaces)
    dark_min = min(contrast_ratio(SOFT_DARK, s) for s in surfaces)
    target = SOFT_LIGHT if light_min >= dark_min else SOFT_DARK
    if min(contrast_ratio(target, s) for s in surfaces) < min_ratio:
        # Extreme mid-tone fallback (still off pure black/white).
        alt_light, alt_dark = "#f7f8fb", "#0e1117"
        target = alt_light if min(contrast_ratio(alt_light, s) for s in surfaces) >= min(
            contrast_ratio(alt_dark, s) for s in surfaces
        ) else alt_dark

    low, high = 0.0, 1.0
    for _ in range(24):
        mid = (low + high) / 2.0
        probe = blend_hex(target, candidate, mid)
        if min(contrast_ratio(probe, s) for s in surfaces) >= min_ratio:
            high = mid
        else:
            low = mid
    return _clamp_not_extreme(blend_hex(target, candidate, high), False)


def _with_alpha(hex_rgb: str, alpha_hex: str) -> str:
    return f"{_safe_hex(hex_rgb, DEFAULT_ACCENT)}{alpha_hex}"


def _nudge_hue(base_hue: float, target_hue: float, chromatic: bool, max_shift: float = 14.0) -> float:
    if not chromatic:
        return base_hue
    diff = ((target_hue - base_hue + 540.0) % 360.0) - 180.0
    shift = max(-max_shift, min(max_shift, diff * 0.25))
    return (base_hue + shift) % 360.0


def _pick_warm_hue(warm_candidate: str) -> float:
    h, s, _l = _hex_to_hsl(warm_candidate)
    if s < 0.15:
        return 42.0
    return h


def _build_syntax(
    background: str,
    card: str,
    fg: str,
    accent_hue: float,
    chromatic: bool,
    is_dark: bool,
) -> dict[str, str]:
    sat = 0.56 if is_dark else 0.54
    lit = 0.72 if is_dark else 0.36
    comment_raw = blend_hex(fg, background, 0.52 if is_dark else 0.62)
    punct_raw = blend_hex(fg, background, 0.68 if is_dark else 0.74)
    op_raw = blend_hex(fg, background, 0.80 if is_dark else 0.82)

    syntax: dict[str, str] = {
        "comment": _ensure_aa(comment_raw, background, card, min_ratio=4.5),
        "punctuation": _ensure_aa(punct_raw, background, card, min_ratio=4.5),
        "operator": _ensure_aa(op_raw, background, card, min_ratio=4.5),
        "variable": _ensure_aa(fg, background, card, min_ratio=4.5),
    }
    for key, base_hue in _SYNTAX_HUES.items():
        hue = _nudge_hue(base_hue, accent_hue, chromatic, max_shift=14.0)
        key_sat = sat * (0.90 if key in ("constant", "className", "attrName", "string", "inserted") else 1.0)
        key_lit = lit + (0.02 if is_dark and key in ("constant", "className", "attrName") else 0.0)
        raw = _hsl_hex(hue, key_sat, key_lit)
        syntax[key] = _ensure_aa(raw, background, card, min_ratio=4.5)
    syntax["attrValue"] = syntax["string"]
    return syntax


def build_theme_mode(colors: dict[str, Any], mode: str) -> tuple[dict[str, Any], dict[str, str]]:
    """Build (theme_json_dict, svg_token_dict) for 'dark' or 'light' mode."""
    is_dark = mode == "dark"
    m3_key = "_m3_dark" if is_dark else "_m3_light"
    m3 = colors.get(m3_key) if isinstance(colors.get(m3_key), dict) else {}

    raw_accent = _safe_hex(m3.get("m3_primary") or colors.get("accent"), DEFAULT_ACCENT)
    acc_h, acc_s, _acc_l = _hex_to_hsl(raw_accent)
    chromatic = acc_s >= 0.12

    raw_warm = _safe_hex(
        colors.get("accentComplementary") or m3.get("m3_tertiary"),
        DEFAULT_WARM,
    )
    warm_h = _pick_warm_hue(raw_warm)
    warm_s = max(0.55, min(0.76, _hex_to_hsl(raw_warm)[1] if _hex_to_hsl(raw_warm)[1] >= 0.15 else 0.65))

    # Build calm matte surfaces tuned to the wallpaper hue (never pure #000000 / #ffffff).
    if is_dark:
        bg_seed = m3.get("m3_surface") or m3.get("m3_background") or colors.get("opaqueBg") or colors.get("bg")
        if bg_seed:
            bg_h, bg_s, _ = _hex_to_hsl(_safe_hex(bg_seed, SOFT_DARK))
            background = _hsl_hex(bg_h if bg_s >= 0.05 else acc_h, min(0.26, max(0.14, bg_s if bg_s >= 0.05 else 0.18)), 0.105)
        else:
            background = _hsl_hex(acc_h, 0.20, 0.105)
        sidebar = _clamp_not_extreme(blend_hex("#0a0d12", background, 0.26), True)
        sidebar_strong = _clamp_not_extreme(blend_hex("#080b10", background, 0.42), True)
        card_src = _safe_hex(m3.get("m3_surface_container"), blend_hex(raw_accent, background, 0.09))
        card = _clamp_not_extreme(blend_hex(card_src, background, 0.55), True)
        if contrast_ratio(card, background) < 1.05:
            card = _clamp_not_extreme(blend_hex(raw_accent, background, 0.10), True)
        card_strong = _clamp_not_extreme(blend_hex("#e8eef8", card, 0.06), True)
        fg_raw = _safe_hex(m3.get("m3_on_surface") or colors.get("fg"), "#dce3ee")
        fg = _ensure_aa(blend_hex(fg_raw, "#dce3ee", 0.65), background, card, card_strong, min_ratio=7.0)
        primary_raw = _hsl_hex(acc_h, max(0.32, min(0.58, acc_s)) if chromatic else 0.36, 0.72)
        primary = _ensure_aa(primary_raw, background, card, min_ratio=4.5)
        primary_fg = _ensure_aa(SOFT_DARK, primary, min_ratio=4.5)
        warm_accent = _ensure_aa(_hsl_hex(warm_h, warm_s * 0.88, 0.69), background, card, min_ratio=4.5)
        link = _ensure_aa(_hsl_hex(acc_h, min(0.62, max(0.38, acc_s)) if chromatic else 0.44, 0.76), background, card, min_ratio=4.5)
        success = _ensure_aa(_hsl_hex(_nudge_hue(144.0, acc_h, chromatic, 10.0), 0.38, 0.65), background, card, min_ratio=4.5)
        warning = warm_accent
        error = _ensure_aa(_hsl_hex(_nudge_hue(354.0, acc_h, chromatic, 10.0), 0.56, 0.70), background, card, min_ratio=4.5)
        border_base = _safe_hex(primary, DEFAULT_ACCENT)
        seeds = {
            "background": background,
            "foreground": fg,
            "primary": primary,
            "primaryForeground": primary_fg,
            "codeForeground": warm_accent,
            "sidebar": sidebar,
            "card": card,
            "homeGlow": _with_alpha(border_base, "24"),
            "border": _with_alpha(border_base, "28"),
            "cardBorder": _with_alpha(blend_hex(border_base, fg, 0.25), "36"),
            "link": link,
            "success": success,
            "warning": warning,
            "error": error,
            "sidebarStrong": sidebar_strong,
            "cardStrong": card_strong,
            "borderStrong": _with_alpha(blend_hex(border_base, fg, 0.30), "52"),
            "cardBorderStrong": _with_alpha(blend_hex(border_base, fg, 0.40), "66"),
        }
        svg_tokens = {
            "bg": background,
            "sky_top": _clamp_not_extreme(blend_hex(primary, background, 0.11), True),
            "sky_mid": _clamp_not_extreme(blend_hex(primary, background, 0.05), True),
            "sky_band": _clamp_not_extreme(blend_hex(primary, background, 0.15), True),
            "sil_dark": _clamp_not_extreme(blend_hex(primary, background, 0.08), True),
            "sil_mid": _clamp_not_extreme(blend_hex(primary, background, 0.16), True),
            "sil_light": _clamp_not_extreme(blend_hex(primary, background, 0.25), True),
            "rail": _clamp_not_extreme(blend_hex(primary, background, 0.34), True),
            "rail_hi": _clamp_not_extreme(blend_hex(primary, background, 0.56), True),
            "snow_lo": _clamp_not_extreme(blend_hex(fg, primary, 0.42), False),
            "snow_hi": _clamp_not_extreme(blend_hex(fg, background, 0.85), False),
            "star": _clamp_not_extreme(fg, False),
            "lantern": warm_accent,
            "lantern_hi": _clamp_not_extreme(blend_hex("#f7ecc8", warm_accent, 0.45), False),
            "lantern_lo": _clamp_not_extreme(blend_hex(background, warm_accent, 0.34), True),
        }
        wallpapers = DARK_WALLPAPERS
        theme_id = "veyra-pixel-dark"
    else:
        bg_seed = m3.get("m3_surface_container") or m3.get("m3_surface") or raw_accent
        bg_h, bg_s, _ = _hex_to_hsl(_safe_hex(bg_seed, "#e7ecf2"))
        background = _hsl_hex(bg_h if bg_s >= 0.04 else acc_h, min(0.18, max(0.08, bg_s * 0.45 if bg_s >= 0.04 else 0.12)), 0.915)
        sidebar = _clamp_not_extreme(blend_hex(raw_accent, background, 0.06), False, is_surface=True)
        sidebar_strong = _clamp_not_extreme(blend_hex("#1e293b", sidebar, 0.05), False)
        card = _clamp_not_extreme(blend_hex("#f5f7fa", background, 0.58), False)
        card_strong = _clamp_not_extreme(blend_hex("#f7f9fc", background, 0.76), False)
        fg_raw = _safe_hex(m3.get("m3_on_surface"), "#202a38")
        fg = _ensure_aa(blend_hex(fg_raw, "#202a38", 0.55), background, card, card_strong, min_ratio=7.0)
        primary_raw = _hsl_hex(acc_h, max(0.34, min(0.54, acc_s)) if chromatic else 0.34, 0.40)
        primary = _ensure_aa(primary_raw, background, card, min_ratio=4.5)
        primary_fg = _ensure_aa("#f3f6fa", primary, min_ratio=4.5)
        warm_accent = _ensure_aa(_hsl_hex(warm_h, warm_s * 0.92, 0.34), background, card, min_ratio=4.5)
        link = _ensure_aa(_hsl_hex(acc_h, min(0.56, max(0.36, acc_s)) if chromatic else 0.38, 0.37), background, card, min_ratio=4.5)
        success = _ensure_aa(_hsl_hex(_nudge_hue(146.0, acc_h, chromatic, 10.0), 0.42, 0.30), background, card, min_ratio=4.5)
        warning = _ensure_aa(_hsl_hex(warm_h, min(0.82, max(0.62, warm_s)), 0.31), background, card, min_ratio=4.5)
        error = _ensure_aa(_hsl_hex(_nudge_hue(352.0, acc_h, chromatic, 10.0), 0.48, 0.42), background, card, min_ratio=4.5)
        border_base = _safe_hex(blend_hex(fg, primary, 0.35), "#324563")
        seeds = {
            "background": background,
            "foreground": fg,
            "primary": primary,
            "primaryForeground": primary_fg,
            "codeForeground": warm_accent,
            "sidebar": sidebar,
            "card": card,
            "homeGlow": _with_alpha(primary, "20"),
            "border": _with_alpha(border_base, "28"),
            "cardBorder": _with_alpha(border_base, "36"),
            "link": link,
            "success": success,
            "warning": warning,
            "error": error,
            "sidebarStrong": sidebar_strong,
            "cardStrong": card_strong,
            "borderStrong": _with_alpha(blend_hex(fg, border_base, 0.25), "52"),
            "cardBorderStrong": _with_alpha(blend_hex(fg, border_base, 0.25), "66"),
        }
        lantern_core = _hsl_hex(warm_h, min(0.76, max(0.58, warm_s)), 0.56)
        svg_tokens = {
            "bg": background,
            "sky_top": _clamp_not_extreme(blend_hex(primary, background, 0.14), False),
            "sky_mid": _clamp_not_extreme(blend_hex(primary, background, 0.07), False),
            "cloud_hi": _clamp_not_extreme(blend_hex("#f4f7fb", background, 0.72), False),
            "cloud_mid": _clamp_not_extreme(blend_hex("#eff3f8", background, 0.45), False),
            "cloud_shade": _clamp_not_extreme(blend_hex(primary, background, 0.22), False),
            "tree_dark": _clamp_not_extreme(blend_hex(primary, fg, 0.58), False),
            "tree_mid": _clamp_not_extreme(blend_hex(primary, background, 0.64), False),
            "tree_light": _clamp_not_extreme(blend_hex(primary, background, 0.44), False),
            "snow_cap": _clamp_not_extreme(blend_hex("#f5f7fb", background, 0.78), False),
            "rail": _clamp_not_extreme(blend_hex(primary, background, 0.42), False),
            "rail_hi": _clamp_not_extreme(blend_hex(primary, background, 0.25), False),
            "lantern": lantern_core,
            "lantern_mid": _clamp_not_extreme(blend_hex("#f4e4b5", lantern_core, 0.38), False),
            "lantern_hi": _clamp_not_extreme(blend_hex("#f8efc9", lantern_core, 0.65), False),
        }
        wallpapers = LIGHT_WALLPAPERS
        theme_id = "veyra-pixel-light"

    syntax = _build_syntax(background, card, fg, acc_h, chromatic, is_dark)
    theme_data = {
        "id": theme_id,
        "label": "Veyra Pixel",
        "mode": mode,
        "seeds": seeds,
        "syntax": syntax,
        "wallpapers": wallpapers,
    }
    return theme_data, svg_tokens


def _render_svg_template(template_text: str, tokens: dict[str, str]) -> str:
    def replace(match: re.Match[str]) -> str:
        key = match.group(1)
        if key not in tokens:
            raise KeyError(f"Unknown SVG template token: {{{{{key}}}}}")
        return tokens[key]

    return TOKEN_RE.sub(replace, template_text)


def apply(home: str | Path, colors: dict[str, Any]) -> bool:
    """Regenerate Veyra Pixel theme JSONs and parameterized SVGs when the plugin is installed."""
    home_path = Path(home or os.environ.get("HOME") or Path.home()).expanduser()
    plugin_dir = home_path / PLUGIN_REL_PATH
    if not (plugin_dir / "plugin.json").is_file():
        return False

    dark_theme, dark_svg = build_theme_mode(colors, "dark")
    light_theme, light_svg = build_theme_mode(colors, "light")

    changed = False
    for theme_obj in (dark_theme, light_theme):
        target = plugin_dir / "themes" / f"{theme_obj['id']}.json"
        rendered = json.dumps(theme_obj, indent=2, ensure_ascii=False) + "\n"
        changed |= atomic_write_text(target, rendered, mode=0o644, durable=True, skip_if_unchanged=True)

    templates_dir = plugin_dir / "templates"
    if templates_dir.is_dir():
        for tpl_path in sorted(templates_dir.glob("*.svg")):
            tokens = light_svg if tpl_path.name.startswith("overcast-morning-") else dark_svg
            rendered_svg = _render_svg_template(tpl_path.read_text(encoding="utf-8"), tokens)
            out_path = plugin_dir / "assets" / tpl_path.name
            changed |= atomic_write_text(out_path, rendered_svg, mode=0o644, durable=True, skip_if_unchanged=True)

    return changed


def _load_colors_for_cli(home: Path) -> dict[str, Any]:
    from xdg_paths import cache_home, state_home

    state_file = state_home(home) / "veyra" / "colorscheme.json"
    legacy_file = cache_home(home) / "quickshell" / "colorscheme.json"
    scheme_path = state_file if state_file.is_file() else legacy_file
    data = json.loads(scheme_path.read_text(encoding="utf-8"))

    prefs_path = state_home(home) / "veyra" / "settings_prefs.json"
    if not prefs_path.is_file():
        prefs_path = cache_home(home) / "quickshell" / "settings_prefs.json"
    prefs: dict[str, Any] = {}
    if prefs_path.is_file():
        try:
            loaded = json.loads(prefs_path.read_text(encoding="utf-8"))
            if isinstance(loaded, dict):
                prefs = loaded
        except (OSError, ValueError):
            pass

    bg = sanitize_color(data.get("bg", "#141923"))
    accent = sanitize_color(data.get("accent", DEFAULT_ACCENT))
    colors: dict[str, Any] = {
        "bg": bg,
        "opaqueBg": sanitize_color(data.get("opaqueBg", bg)),
        "fg": sanitize_color(data.get("fg", "#dce3ee")),
        "accent": accent,
        "accentComplementary": sanitize_color(data.get("accentComplementary", DEFAULT_WARM)),
        "is_dark": get_brightness(bg) <= 0.5,
    }
    try:
        from matugen_palette import generate_both

        dark_m3, light_m3 = generate_both(
            accent,
            scheme_type=prefs.get("matugenSchemeType", "auto"),
            contrast=prefs.get("matugenContrast", 0.0),
            home=str(home),
            surface_tint=prefs.get("darkSurfaceTint", 1.0),
        )
        colors["_m3_dark"] = dark_m3
        colors["_m3_light"] = light_m3
        colors.update(dark_m3 if colors["is_dark"] else light_m3)
    except Exception as exc:
        print(f"Veyra Pixel sync: Matugen unavailable, using shell base colors ({exc})")
    return colors


if __name__ == "__main__":
    home_dir = Path(os.environ.get("HOME") or Path.home()).expanduser()
    live_colors = _load_colors_for_cli(home_dir)
    updated = apply(home_dir, live_colors)
    status = "updated" if updated else "unchanged"
    print(f"Veyra Pixel plugin theme ({status}) from accent={live_colors['accent']}")
