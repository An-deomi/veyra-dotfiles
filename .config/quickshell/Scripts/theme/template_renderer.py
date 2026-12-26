"""Color formatting, filter evaluation, template block rendering, and palette enrichment."""
from __future__ import annotations

import colorsys
import re
import sys
from pathlib import Path
from typing import Any

from core.io_utils import read_json_dict
from core.template_importer import TemplateError

from template_registry import (
    COLOR_FORMATS,
    PALETTE_TOKEN_SET,
    ROLE_ALIASES,
    _MODE_PALETTE_CACHE,
    _home_path,
    _paths_for_home,
)

sys.dont_write_bytecode = True

PLACEHOLDER_RE = re.compile(r"\{\{\s*(.*?)\s*\}\}", re.DOTALL)
BLOCK_TAG_RE = re.compile(r"<\*\s*(.*?)\s*\*>", re.DOTALL)


def color_hex(value: Any) -> str:
    s = str(value).strip()
    if not s.startswith("#"):
        s = "#" + s
    raw = s[1:]
    if len(raw) == 8:
        raw = raw[2:]
    if len(raw) == 3:
        raw = "".join(ch * 2 for ch in raw)
    if len(raw) != 6 or not re.fullmatch(r"[0-9a-fA-F]{6}", raw):
        raise TemplateError(f"Unsupported color value: {value}")
    return "#" + raw.lower()


def _direct_color_for_key(key: str, colors: dict[str, Any]) -> str | None:
    for candidate in ("m3_" + key, key):
        if candidate in colors:
            try:
                return color_hex(colors[candidate])
            except TemplateError:
                continue
    return None


def token_color(role: str, colors: dict[str, Any], mappings: dict[str, str] | None = None) -> str:
    mapped = mappings.get(role, role) if mappings else role
    direct = _direct_color_for_key(mapped, colors)
    if direct is not None:
        return direct
    for alt in ROLE_ALIASES.get(mapped, ()):
        resolved = _direct_color_for_key(alt, colors)
        if resolved is not None:
            return resolved
    if mapped != role:
        for alt in ROLE_ALIASES.get(role, ()):
            resolved = _direct_color_for_key(alt, colors)
            if resolved is not None:
                return resolved
    return color_hex(colors.get("accent", "#a77ef5"))


def _has_known_token(slot: str, colors: dict[str, Any], mappings: dict[str, str] | None = None) -> bool:
    if mappings and slot in mappings:
        return True
    if slot in PALETTE_TOKEN_SET or slot in ROLE_ALIASES:
        return True
    return ("m3_" + slot) in colors or slot in colors


def modify_color(value: str, filter_name: str, argument: str = "") -> str:
    base = color_hex(value)
    r, g, b = (int(base[i:i + 2], 16) / 255 for i in (1, 3, 5))
    h, l, s = colorsys.rgb_to_hls(r, g, b)
    if filter_name == "darken":
        l = max(0.0, l - float(argument) / 100)
    elif filter_name == "lighten":
        l = min(1.0, l + float(argument) / 100)
    elif filter_name == "saturate":
        s = min(1.0, s + float(argument) / 100)
    elif filter_name == "desaturate":
        s = max(0.0, s - float(argument) / 100)
    elif filter_name == "set_alpha":
        return base
    elif filter_name == "invert":
        return "#" + "".join(f"{255 - int(base[i:i + 2], 16):02x}" for i in (1, 3, 5))
    elif filter_name == "grayscale":
        gray = round((0.2126 * r + 0.7152 * g + 0.0722 * b) * 255)
        return f"#{gray:02x}{gray:02x}{gray:02x}"
    elif filter_name in {"hex_stripped", "hex-stripped"}:
        return base[1:]
    else:
        raise TemplateError(f"Unsupported template filter: {filter_name}")
    nr, ng, nb = colorsys.hls_to_rgb(h, l, s)
    return "#%02x%02x%02x" % (round(nr * 255), round(ng * 255), round(nb * 255))


def format_color(base: str, fmt: str, alpha: float = 1.0) -> str:
    base = color_hex(base)
    r, g, b = (int(base[i:i + 2], 16) for i in (1, 3, 5))
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    if fmt == "hex":
        return base
    if fmt == "hex_stripped":
        return base[1:]
    if fmt == "rgb":
        return f"rgb({r}, {g}, {b})"
    if fmt == "rgb_csv":
        return f"{r},{g},{b}"
    if fmt == "rgba":
        return f"rgba({r}, {g}, {b}, {alpha:g})"
    if fmt == "red":
        return str(r)
    if fmt == "green":
        return str(g)
    if fmt == "blue":
        return str(b)
    if fmt == "alpha":
        return f"{alpha:g}"
    if fmt == "hue":
        return str(round((h * 360) % 360))
    if fmt == "saturation":
        return str(round(s * 100))
    if fmt == "lightness":
        return str(round(l * 100))
    if fmt == "hsl":
        return f"hsl({round((h * 360) % 360)}, {round(s * 100)}%, {round(l * 100)}%)"
    if fmt == "hsla":
        return f"hsla({round((h * 360) % 360)}, {round(s * 100)}%, {round(l * 100)}%, {alpha:g})"
    raise TemplateError(f"Unsupported color format: {fmt}")


def _palette_for_mode(colors: dict[str, Any], requested_mode: str, home: Path | None = None) -> dict[str, Any]:
    if requested_mode not in ("dark", "light"):
        return colors
    want_dark = requested_mode == "dark"
    cur_dark = bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))
    if cur_dark == want_dark:
        return colors
    precomputed = colors.get("_m3_dark" if want_dark else "_m3_light")
    if isinstance(precomputed, dict) and precomputed:
        alt = dict(colors)
        alt["is_dark"] = want_dark
        alt.update(precomputed)
        return alt
    accent = str(colors.get("accent") or colors.get("primary") or colors.get("m3_primary") or "#a77ef5")
    scheme_type = str(colors.get("matugen_scheme_type", "auto"))
    try:
        contrast = float(colors.get("matugen_contrast", 0.0))
    except (TypeError, ValueError):
        contrast = 0.0
    surface_tint = colors.get("dark_surface_tint", None)
    cache_key = (accent.lower(), want_dark, scheme_type, contrast, surface_tint)
    cached = _MODE_PALETTE_CACHE.get(cache_key)
    if cached is not None:
        return cached
    alt = dict(colors)
    alt["is_dark"] = want_dark
    try:
        from matugen_palette import generate as generate_matugen_palette
        alt.update(
            generate_matugen_palette(
                accent,
                want_dark,
                scheme_type=scheme_type,
                contrast=contrast,
                home=home or _home_path(),
                surface_tint=surface_tint,
            )
        )
    except Exception:
        pass
    _MODE_PALETTE_CACHE[cache_key] = alt
    return alt


def _apply_color_filters(value: str, filter_parts: list[str], fmt: str) -> str:
    alpha = 1.0
    for filt in filter_parts:
        m = re.fullmatch(r"([a-zA-Z_]+)(?:\s*\(\s*([-+]?[0-9]*\.?[0-9]+)\s*\)|\s*:?[ \t]+([-+]?[0-9]*\.?[0-9]+))?", filt)
        if not m:
            raise TemplateError(f"Unsupported template filter syntax: {filt}")
        fname, arg = m.group(1), m.group(2) or m.group(3) or ""
        if fname == "set_alpha":
            alpha = max(0.0, min(1.0, float(arg)))
        value = modify_color(str(value), fname, arg)
    return format_color(str(value), fmt, alpha)


def _compute_steam_hue_rotate(colors: dict[str, Any], mappings: dict[str, str] | None = None) -> str:
    primary_hex = token_color("primary", colors, mappings).lstrip("#")
    r, g, b = (int(primary_hex[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
    h, _, _ = colorsys.rgb_to_hls(r, g, b)
    return str(int(round((h * 360.0 - 215.0) % 360.0)))


def evaluate_expression(
    expression: str,
    colors: dict[str, Any],
    loop_vars: dict[str, Any] | None = None,
    mappings: dict[str, str] | None = None,
) -> str:
    parts = [x.strip() for x in expression.split("|")]
    base_expr = parts[0]

    if loop_vars:
        if base_expr in loop_vars and isinstance(loop_vars[base_expr], str):
            value: Any = loop_vars[base_expr]
        else:
            loop_match = re.fullmatch(r"([a-zA-Z_][a-zA-Z0-9_]*)\.(default|dark|light)\.([a-zA-Z0-9_]+)", base_expr)
            if loop_match and loop_match.group(1) in loop_vars and isinstance(loop_vars[loop_match.group(1)], dict):
                var_name, mode_name, fmt = loop_match.groups()
                role = str(loop_vars[var_name].get("role", ""))
                mode_colors = _palette_for_mode(colors, mode_name)
                return _apply_color_filters(token_color(role, mode_colors, mappings), parts[1:], fmt)
            value = None
    else:
        value = None

    if value is not None:
        pass
    elif base_expr == "mode":
        is_dark = bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))
        value = "dark" if is_dark else "light"
    elif base_expr == "image":
        value = ""
    elif base_expr == "steam_hue_rotate":
        value = _compute_steam_hue_rotate(colors, mappings)
    else:
        full_match = re.fullmatch(r"colors\.([a-zA-Z0-9_]+)\.(default|dark|light)\.([a-zA-Z0-9_]+)", base_expr)
        if full_match:
            role, mode_name, fmt = full_match.groups()
            mode_colors = _palette_for_mode(colors, mode_name)
            return _apply_color_filters(token_color(role, mode_colors, mappings), parts[1:], fmt)

        # Declarative slot shorthands: {{slot}}, {{slot.fmt}}, {{slot.mode.fmt}}
        shorthand = re.fullmatch(r"([a-zA-Z0-9_-]+)(?:\.(default|dark|light))?(?:\.([a-zA-Z0-9_]+))?", base_expr)
        if shorthand:
            slot, mode_name, fmt = shorthand.groups()
            if _has_known_token(slot, colors, mappings) and (fmt is None or fmt in COLOR_FORMATS):
                mode_colors = _palette_for_mode(colors, mode_name or "default")
                return _apply_color_filters(token_color(slot, mode_colors, mappings), parts[1:], fmt or "hex")

        raise TemplateError(f"Unsupported template expression: {{{{ {expression} }}}}")

    if parts[1:]:
        for filt in parts[1:]:
            m = re.fullmatch(r"([a-zA-Z_]+)(?:\s*:?\s*(.*))?", filt)
            if not m:
                raise TemplateError(f"Unsupported template filter syntax: {filt}")
            fname, arg = m.group(1), (m.group(2) or "").strip().strip('"\'')
            if fname == "replace":
                vals = [x.strip().strip('"\'') for x in arg.split(",", 1)]
                if len(vals) != 2:
                    raise TemplateError("replace filter needs two string arguments")
                value = str(value).replace(vals[0], vals[1])
            elif fname in {"lower_case", "snake_case", "kebab_case", "camel_case", "pascal_case"}:
                words = re.findall(r"[A-Za-z0-9]+", str(value))
                if fname == "lower_case":
                    value = str(value).lower()
                elif fname == "snake_case":
                    value = "_".join(w.lower() for w in words)
                elif fname == "kebab_case":
                    value = "-".join(w.lower() for w in words)
                elif fname == "camel_case":
                    value = (words[0].lower() + "".join(w.title() for w in words[1:])) if words else ""
                else:
                    value = "".join(w.title() for w in words)
            else:
                raise TemplateError(f"Unsupported template filter: {fname}")
    return str(value)


def _eval_condition(expr: str, colors: dict[str, Any]) -> bool:
    cond = expr.strip()
    is_dark = bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))
    mode_val = "dark" if is_dark else "light"
    env_vals = {
        "mode": mode_val,
        "is_dark": is_dark,
        "is_light": not is_dark,
        "true": True,
        "false": False,
    }
    eq_match = re.fullmatch(r"([a-zA-Z0-9_.]+)\s*(==|!=)\s*(['\"]?)([a-zA-Z0-9_.-]+)\3", cond)
    if eq_match:
        lhs_key, op, _q, rhs_val = eq_match.groups()
        lhs = env_vals.get(lhs_key, lhs_key)
        rhs: Any = rhs_val
        if isinstance(lhs, bool):
            rhs = rhs_val.lower() == "true"
        return (lhs == rhs) if op == "==" else (lhs != rhs)
    if cond.startswith("not "):
        return not _eval_condition(cond[4:], colors)
    if cond.startswith("!"):
        return not _eval_condition(cond[1:], colors)
    if cond in env_vals:
        return bool(env_vals[cond])
    raise TemplateError(f"Unsupported template condition: <* if {expr} *>")


def _iter_color_roles(colors: dict[str, Any]) -> list[str]:
    roles: list[str] = []
    seen: set[str] = set()
    for key in colors:
        if key.startswith("m3_"):
            role = key[3:]
            if role not in seen:
                seen.add(role)
                roles.append(role)
    if not roles:
        roles.extend(("background", "on_background", "surface", "on_surface", "primary", "on_primary", "secondary", "tertiary", "outline"))
    return roles


def _render_blocks(
    text: str,
    colors: dict[str, Any],
    loop_vars: dict[str, Any] | None = None,
    mappings: dict[str, str] | None = None,
) -> str:
    tokens = list(BLOCK_TAG_RE.finditer(text))
    if not tokens:
        return PLACEHOLDER_RE.sub(lambda m: evaluate_expression(m.group(1), colors, loop_vars, mappings), text)

    def _parse(pos: int, tok_idx: int, stop_tags: set[str]) -> tuple[str, int, int, str | None]:
        out: list[str] = []
        n = len(tokens)
        while tok_idx < n:
            m = tokens[tok_idx]
            tag = m.group(1).strip()
            segment = text[pos:m.start()]
            if segment:
                out.append(PLACEHOLDER_RE.sub(lambda em: evaluate_expression(em.group(1), colors, loop_vars, mappings), segment))
            pos = m.end()
            tok_idx += 1

            if tag in stop_tags:
                return "".join(out), pos, tok_idx, tag

            if tag.startswith("if "):
                cond_expr = tag[3:].strip()
                true_body, pos, tok_idx, end_tag = _parse(pos, tok_idx, {"else", "endif"})
                false_body = ""
                if end_tag == "else":
                    false_body, pos, tok_idx, end_tag = _parse(pos, tok_idx, {"endif"})
                if end_tag != "endif":
                    raise TemplateError("Unclosed <* if ... *> block in template.")
                out.append(true_body if _eval_condition(cond_expr, colors) else false_body)
            elif tag.startswith("for "):
                for_match = re.fullmatch(r"for\s+([a-zA-Z_][a-zA-Z0-9_]*)\s*,\s*([a-zA-Z_][a-zA-Z0-9_]*)\s+in\s+colors", tag)
                if not for_match:
                    raise TemplateError(f"Unsupported template loop: <* {tag} *>")
                name_var, val_var = for_match.groups()
                body_start = pos
                depth = 1
                end_m = None
                while tok_idx < n:
                    cur = tokens[tok_idx]
                    ctag = cur.group(1).strip()
                    tok_idx += 1
                    if ctag.startswith("for "):
                        depth += 1
                    elif ctag == "endfor":
                        depth -= 1
                        if depth == 0:
                            end_m = cur
                            break
                if end_m is None:
                    raise TemplateError("Unclosed <* for ... *> block in template.")
                raw_body = text[body_start:end_m.start()]
                pos = end_m.end()
                for role in _iter_color_roles(colors):
                    child_vars = dict(loop_vars or {})
                    child_vars[name_var] = role
                    child_vars[val_var] = {"role": role}
                    out.append(_render_blocks(raw_body, colors, child_vars, mappings))
            else:
                raise TemplateError(f"Unsupported template directive: <* {tag} *>")

        tail = text[pos:]
        if tail:
            out.append(PLACEHOLDER_RE.sub(lambda em: evaluate_expression(em.group(1), colors, loop_vars, mappings), tail))
        return "".join(out), len(text), n, None

    rendered, _pos, _idx, unmatched = _parse(0, 0, set())
    if unmatched is not None:
        raise TemplateError(f"Unexpected template directive: <* {unmatched} *>")
    return rendered


def render_text(
    template_text: str,
    colors: dict[str, Any],
    mappings: dict[str, str] | None = None,
) -> str:
    result = _render_blocks(template_text, colors, mappings=mappings)
    if "{{" in result or "}}" in result:
        raise TemplateError("Template contains unresolved placeholders; no output was written.")
    return result


def render_block_content(
    existing_text: str,
    rendered_fragment: str,
    begin_marker: str,
    end_marker: str,
) -> str:
    if not begin_marker or not end_marker:
        raise TemplateError("Block mode requires non-empty beginMarker and endMarker.")
    block_body = rendered_fragment.rstrip("\n")
    replacement = f"{begin_marker}\n{block_body}\n{end_marker}"
    begin_idx = existing_text.find(begin_marker)
    end_idx = existing_text.find(end_marker, begin_idx + len(begin_marker)) if begin_idx != -1 else -1
    if begin_idx != -1 and end_idx != -1:
        return existing_text[:begin_idx] + replacement + existing_text[end_idx + len(end_marker):]
    if not existing_text:
        return replacement + "\n"
    sep = "" if existing_text.endswith("\n\n") else ("\n" if existing_text.endswith("\n") else "\n\n")
    return existing_text + sep + replacement + "\n"


def strip_block_content(existing_text: str, begin_marker: str, end_marker: str) -> str:
    begin_idx = existing_text.find(begin_marker)
    if begin_idx == -1:
        return existing_text
    end_idx = existing_text.find(end_marker, begin_idx + len(begin_marker))
    if end_idx == -1:
        return existing_text
    after_end = end_idx + len(end_marker)
    if after_end < len(existing_text) and existing_text[after_end] == "\n":
        after_end += 1
    before = existing_text[:begin_idx].rstrip("\n")
    after = existing_text[after_end:].lstrip("\n")
    if before and after:
        return before + "\n\n" + after
    if before:
        return before + "\n"
    return after


# --- Palette Construction ---

def enrich_palette(colors: dict[str, Any], home: str | Path | None = None) -> dict[str, Any]:
    paths = _paths_for_home(home)
    out = dict(colors)
    is_dark = bool(out["is_dark"]) if "is_dark" in out else bool(out.get("wallpaperIsDark", True))
    out["is_dark"] = is_dark
    if "_m3_dark" not in out or "_m3_light" not in out:
        prefs = read_json_dict(paths["prefs"])
        scheme_type = str(out.get("matugen_scheme_type") or prefs.get("matugenSchemeType", "auto"))
        try:
            contrast = float(out.get("matugen_contrast", prefs.get("matugenContrast", 0.0)))
        except (TypeError, ValueError):
            contrast = 0.0
        out["matugen_scheme_type"] = scheme_type
        out["matugen_contrast"] = contrast
        surface_tint = out.get("dark_surface_tint", prefs.get("darkSurfaceTint", 1.0))
        out["dark_surface_tint"] = surface_tint
        try:
            from matugen_palette import generate_both as generate_matugen_both
            dark_m3, light_m3 = generate_matugen_both(
                str(out.get("accent") or "#a77ef5"),
                scheme_type=scheme_type,
                contrast=contrast,
                home=paths["home"],
                surface_tint=surface_tint,
            )
            out["_m3_dark"] = dark_m3
            out["_m3_light"] = light_m3
            selected_m3 = dark_m3 if is_dark else light_m3
            for k, v in selected_m3.items():
                out.setdefault(k, v)
        except Exception:
            pass
    if "terminal_color0" not in out:
        try:
            from color_utils import terminal_palette
            out.update(terminal_palette(out))
        except Exception:
            pass
    return out


def current_palette(home: str | Path | None = None) -> dict[str, Any]:
    paths = _paths_for_home(home)
    candidates = [
        paths["state"] / "veyra/colorscheme.json",
        paths["cache"] / "quickshell/colorscheme.json",
    ]
    file = next((c for c in candidates if c.is_file()), candidates[0])
    data = read_json_dict(file)
    if not data:
        raise TemplateError(f"Could not read palette JSON: {file}")
    try:
        from color_utils import blend_hex, get_brightness, resolve_color, sanitize_color
        bg = sanitize_color(data.get("bg", "#000000"))
        opaque_bg = sanitize_color(data.get("opaqueBg", bg))
        fg = sanitize_color(data.get("fg", "#ffffff"))
        accent = sanitize_color(data.get("accent", "#a77ef5"))
        complementary = sanitize_color(data.get("accentComplementary", "#f57eb6"))
        shadow = sanitize_color(data.get("shadow", "#000000"))
        dark = get_brightness(bg) <= 0.5
        fallback = blend_hex(accent, fg, 0.7 if dark else 1.0)
        overlay = resolve_color(data.get("overlayBase"), bg, fallback=fallback)
        colors: dict[str, Any] = {
            "bg": bg, "opaqueBg": opaque_bg, "fg": fg, "overlayBase": overlay,
            "bgSecondary": resolve_color(data.get("bgSecondary"), bg, fallback=blend_hex(overlay, bg, 0.06 if dark else 0.10)),
            "bgTertiary": resolve_color(data.get("bgTertiary"), bg, fallback=blend_hex(overlay, bg, 0.02 if dark else 0.04)),
            "bgAccent": resolve_color(data.get("bgAccent"), bg, fallback=blend_hex(accent, bg, 0.15 if dark else 0.30)),
            "bgAccentComplementary": resolve_color(data.get("bgAccentComplementary"), bg, fallback=blend_hex(complementary, bg, 0.15 if dark else 0.30)),
            "muted": resolve_color(data.get("muted"), bg, fallback=blend_hex(fg, bg, 0.40)),
            "border": resolve_color(data.get("border"), bg, fallback=blend_hex(fg, bg, 0.10 if dark else 0.20)),
            "accent": accent, "accentComplementary": complementary, "shadow": shadow, "is_dark": dark,
        }
    except Exception:
        colors = dict(data)
        colors["is_dark"] = bool(colors.get("wallpaperIsDark", True))
    return enrich_palette(colors, home=home)


# --- Plan / Render / Write / Restore ---
