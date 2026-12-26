#!/usr/bin/env python3
"""Manage 1-click Veyra Rice Profiles combining bar, Hyprland, opacity, and palette style."""

from __future__ import annotations

import json
import os
import re
import sys
import tempfile
import unicodedata
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

SCHEME_TYPES = {
    "auto",
    "scheme-fidelity",
    "scheme-tonal-spot",
    "scheme-expressive",
    "scheme-vibrant",
    "scheme-content",
    "scheme-neutral",
    "scheme-monochrome",
    "scheme-rainbow",
    "scheme-fruit-salad",
}
BAR_STYLES = {"island", "convex"}
BORDER_STYLES = {"gradient", "accent", "complementary", "subtle"}
CONTRAST_STEPS = (-0.5, 0.0, 0.5, 1.0)
SURFACE_TINT_STEPS = (0.0, 1.0, 1.5)


def state_home() -> Path:
    return Path(os.environ.get("XDG_STATE_HOME", str(Path.home() / ".local" / "state"))).expanduser()


def profile_dir() -> Path:
    return state_home() / "veyra" / "rice_profiles"


def slugify(name: str) -> str:
    raw = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode("ascii").lower()
    slug = re.sub(r"[^a-z0-9]+", "-", raw).strip("-")
    if not slug:
        raise ValueError("Choose a profile name containing letters or numbers.")
    return slug[:48]


def _clamp_int(val: Any, lo: int, hi: int, default: int) -> int:
    try:
        num = int(round(float(val)))
    except (TypeError, ValueError):
        return default
    return max(lo, min(hi, num))


def _clamp_float(val: Any, lo: float, hi: float, default: float, decimals: int = 2) -> float:
    try:
        num = float(val)
    except (TypeError, ValueError):
        return default
    return round(max(lo, min(hi, num)), decimals)


def _snap_contrast(val: Any, default: float = 0.0) -> float:
    try:
        num = float(val)
    except (TypeError, ValueError):
        return default
    return min(CONTRAST_STEPS, key=lambda step: abs(step - num))


def _snap_surface_tint(val: Any, default: float = 1.0) -> float:
    try:
        num = float(val)
    except (TypeError, ValueError):
        return default
    return min(SURFACE_TINT_STEPS, key=lambda step: abs(step - num))


def _bool(val: Any, default: bool) -> bool:
    if isinstance(val, bool):
        return val
    return default


def clean_settings(raw: Any) -> dict[str, Any]:
    if not isinstance(raw, dict):
        raise ValueError("Profile settings must be a JSON object.")

    bar_style = str(raw.get("barStyle", "island")).strip().lower()
    if bar_style not in BAR_STYLES:
        bar_style = "island"

    scheme = str(raw.get("matugenSchemeType", "auto")).strip().lower()
    if scheme not in SCHEME_TYPES:
        scheme = "auto"

    border_style = str(raw.get("hyprBorderStyle", "gradient")).strip().lower()
    if border_style not in BORDER_STYLES:
        border_style = "gradient"

    return {
        "barStyle": bar_style,
        "shellBackgroundOpacity": _clamp_float(raw.get("shellBackgroundOpacity"), 0.30, 1.0, 0.85, 2),
        "matugenSchemeType": scheme,
        "matugenContrast": _snap_contrast(raw.get("matugenContrast"), 0.0),
        "darkSurfaceTint": _snap_surface_tint(raw.get("darkSurfaceTint"), 1.0),
        "hyprBorderSize": _clamp_int(raw.get("hyprBorderSize"), 0, 10, 2),
        "hyprBorderStyle": border_style,
        "hyprBorderAngle": _clamp_int(raw.get("hyprBorderAngle"), 0, 360, 45),
        "hyprAnimBorderSpin": _bool(raw.get("hyprAnimBorderSpin"), True),
        "hyprSmartBorderless": _bool(raw.get("hyprSmartBorderless"), False),
        "hyprRounding": _clamp_int(raw.get("hyprRounding"), 0, 40, 16),
        "hyprRoundingPower": _clamp_float(raw.get("hyprRoundingPower"), 1.0, 4.0, 2.5, 1),
        "hyprGapsIn": _clamp_int(raw.get("hyprGapsIn"), 0, 30, 4),
        "hyprGapsOut": _clamp_int(raw.get("hyprGapsOut"), 0, 60, 8),
        "hyprSmartGaps": _bool(raw.get("hyprSmartGaps"), False),
        "hyprBlur": _bool(raw.get("hyprBlur"), True),
        "hyprBlurSize": _clamp_int(raw.get("hyprBlurSize"), 1, 20, 6),
        "hyprBlurPasses": _clamp_int(raw.get("hyprBlurPasses"), 1, 10, 3),
        "hyprBlurXray": _bool(raw.get("hyprBlurXray"), False),
        "hyprShadow": _bool(raw.get("hyprShadow"), True),
        "shadowGlowEnabled": _bool(raw.get("shadowGlowEnabled"), True),
        "hyprActiveOpacity": _clamp_int(raw.get("hyprActiveOpacity"), 20, 100, 100),
        "hyprInactiveOpacity": _clamp_int(raw.get("hyprInactiveOpacity"), 20, 100, 95),
        "terminalOpacityFoot": _clamp_int(raw.get("terminalOpacityFoot"), 40, 100, 90),
        "terminalOpacityKitty": _clamp_int(raw.get("terminalOpacityKitty"), 40, 100, 90),
        "enableAnimations": _bool(raw.get("enableAnimations"), True),
        "animationSpeedFactor": _clamp_float(raw.get("animationSpeedFactor"), 0.1, 2.0, 1.0, 1),
        "pixelModeEnabled": _bool(raw.get("pixelModeEnabled"), False),
    }


def summarize_settings(settings: dict[str, Any]) -> str:
    bar = "Island" if settings["barStyle"] == "island" else "Convex"
    blur = "Blur on" if settings["hyprBlur"] else "Blur off"
    shadow = "Glow" if (settings["hyprShadow"] and settings["shadowGlowEnabled"]) else ("Shadow" if settings["hyprShadow"] else "Flat")
    pixel = " · Pixel UI" if settings.get("pixelModeEnabled") else ""
    return f"{bar} · {settings['hyprBorderSize']}px border · {settings['hyprRounding']}px round · {blur} · {shadow}{pixel}"


BUILTIN_PROFILES: tuple[dict[str, Any], ...] = (
    {
        "id": "veyra-glass",
        "name": "Veyra Glass",
        "builtin": True,
        "settings": clean_settings({
            "barStyle": "island",
            "shellBackgroundOpacity": 0.85,
            "matugenSchemeType": "auto",
            "matugenContrast": 0.0,
            "hyprBorderSize": 2,
            "hyprBorderStyle": "gradient",
            "hyprBorderAngle": 45,
            "hyprAnimBorderSpin": True,
            "hyprSmartBorderless": False,
            "hyprRounding": 16,
            "hyprRoundingPower": 2.5,
            "hyprGapsIn": 4,
            "hyprGapsOut": 8,
            "hyprSmartGaps": False,
            "hyprBlur": True,
            "hyprBlurSize": 6,
            "hyprBlurPasses": 3,
            "hyprBlurXray": False,
            "hyprShadow": True,
            "shadowGlowEnabled": True,
            "hyprActiveOpacity": 100,
            "hyprInactiveOpacity": 95,
            "terminalOpacityFoot": 90,
            "terminalOpacityKitty": 90,
            "enableAnimations": True,
            "animationSpeedFactor": 1.0,
        }),
    },
    {
        "id": "minimal-clean",
        "name": "Minimal Clean",
        "builtin": True,
        "settings": clean_settings({
            "barStyle": "convex",
            "shellBackgroundOpacity": 0.95,
            "matugenSchemeType": "scheme-neutral",
            "matugenContrast": 0.0,
            "hyprBorderSize": 1,
            "hyprBorderStyle": "subtle",
            "hyprBorderAngle": 45,
            "hyprAnimBorderSpin": False,
            "hyprSmartBorderless": True,
            "hyprRounding": 10,
            "hyprRoundingPower": 2.0,
            "hyprGapsIn": 2,
            "hyprGapsOut": 4,
            "hyprSmartGaps": True,
            "hyprBlur": False,
            "hyprBlurSize": 4,
            "hyprBlurPasses": 1,
            "hyprBlurXray": False,
            "hyprShadow": False,
            "shadowGlowEnabled": False,
            "hyprActiveOpacity": 100,
            "hyprInactiveOpacity": 100,
            "terminalOpacityFoot": 95,
            "terminalOpacityKitty": 95,
            "enableAnimations": True,
            "animationSpeedFactor": 1.1,
        }),
    },
    {
        "id": "snappy-eco",
        "name": "Snappy Eco",
        "builtin": True,
        "settings": clean_settings({
            "barStyle": "island",
            "shellBackgroundOpacity": 0.92,
            "matugenSchemeType": "scheme-tonal-spot",
            "matugenContrast": 0.5,
            "hyprBorderSize": 2,
            "hyprBorderStyle": "accent",
            "hyprBorderAngle": 45,
            "hyprAnimBorderSpin": False,
            "hyprSmartBorderless": False,
            "hyprRounding": 12,
            "hyprRoundingPower": 2.0,
            "hyprGapsIn": 4,
            "hyprGapsOut": 6,
            "hyprSmartGaps": False,
            "hyprBlur": False,
            "hyprBlurSize": 4,
            "hyprBlurPasses": 1,
            "hyprBlurXray": False,
            "hyprShadow": False,
            "shadowGlowEnabled": False,
            "hyprActiveOpacity": 100,
            "hyprInactiveOpacity": 100,
            "terminalOpacityFoot": 95,
            "terminalOpacityKitty": 95,
            "enableAnimations": True,
            "animationSpeedFactor": 1.4,
            "pixelModeEnabled": False,
        }),
    },
    {
        "id": "veyra-pixel",
        "name": "Veyra Pixel",
        "builtin": True,
        "settings": clean_settings({
            "barStyle": "island",
            "shellBackgroundOpacity": 0.96,
            "matugenSchemeType": "scheme-tonal-spot",
            "matugenContrast": 0.5,
            "hyprBorderSize": 2,
            "hyprBorderStyle": "accent",
            "hyprBorderAngle": 45,
            "hyprAnimBorderSpin": False,
            "hyprSmartBorderless": False,
            "hyprRounding": 0,
            "hyprRoundingPower": 1.0,
            "hyprGapsIn": 4,
            "hyprGapsOut": 8,
            "hyprSmartGaps": False,
            "hyprBlur": False,
            "hyprBlurSize": 2,
            "hyprBlurPasses": 1,
            "hyprBlurXray": False,
            "hyprShadow": False,
            "shadowGlowEnabled": False,
            "hyprActiveOpacity": 100,
            "hyprInactiveOpacity": 100,
            "terminalOpacityFoot": 96,
            "terminalOpacityKitty": 96,
            "enableAnimations": True,
            "animationSpeedFactor": 1.3,
            "pixelModeEnabled": True,
        }),
    },
)

BUILTIN_IDS = {entry["id"] for entry in BUILTIN_PROFILES}


def _atomic_write_json(path: Path, payload: dict[str, Any]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    os.chmod(path.parent, 0o700)
    fd, temp_name = tempfile.mkstemp(prefix=".rice-profile-", suffix=".tmp", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            json.dump(payload, stream, ensure_ascii=False, indent=2)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.chmod(temp_name, 0o600)
        os.replace(temp_name, path)
    finally:
        try:
            os.unlink(temp_name)
        except FileNotFoundError:
            pass


def list_profiles() -> list[dict[str, Any]]:
    items: list[dict[str, Any]] = []
    for entry in BUILTIN_PROFILES:
        items.append({
            "id": entry["id"],
            "name": entry["name"],
            "builtin": True,
            "summary": summarize_settings(entry["settings"]),
            "settings": dict(entry["settings"]),
        })

    folder = profile_dir()
    if folder.is_dir():
        for path in sorted(folder.glob("*.json"), key=lambda p: p.name.casefold()):
            if path.stem in BUILTIN_IDS:
                continue
            try:
                data = json.loads(path.read_text(encoding="utf-8"))
                if not isinstance(data, dict):
                    continue
                settings = clean_settings(data.get("settings"))
                name = str(data.get("name") or path.stem).strip()[:48] or path.stem
                items.append({
                    "id": path.stem,
                    "name": name,
                    "builtin": False,
                    "summary": summarize_settings(settings),
                    "settings": settings,
                })
            except (OSError, ValueError, json.JSONDecodeError):
                continue
    return items


def save_profile(name: str, raw_settings: Any) -> dict[str, Any]:
    clean_name = name.strip()
    if not clean_name or len(clean_name) > 48:
        raise ValueError("Profile names must contain 1–48 characters.")
    profile_id = slugify(clean_name)
    if profile_id in BUILTIN_IDS:
        raise ValueError(f"'{profile_id}' is a built-in profile name. Choose a different name.")
    settings = clean_settings(raw_settings)
    payload = {"name": clean_name, "settings": settings}
    _atomic_write_json(profile_dir() / f"{profile_id}.json", payload)
    return {"ok": True, "id": profile_id, "name": clean_name}


def delete_profile(profile_id: str) -> dict[str, Any]:
    clean_id = profile_id.strip()
    if clean_id in BUILTIN_IDS:
        raise ValueError("Built-in profiles cannot be deleted.")
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{0,47}", clean_id):
        raise ValueError("Invalid rice profile identifier.")
    target = profile_dir() / f"{clean_id}.json"
    try:
        target.unlink()
    except FileNotFoundError:
        raise ValueError("Rice profile no longer exists.")
    return {"ok": True, "deleted": clean_id}


def main(argv: list[str]) -> int:
    if len(argv) < 2:
        print("Usage: rice_profile_manager.py list | save <name> <settings-json> | delete <id>", file=sys.stderr)
        return 2
    command = argv[1]
    if command == "list":
        print(json.dumps(list_profiles(), ensure_ascii=False))
        return 0
    if command == "save" and len(argv) == 4:
        result = save_profile(argv[2], json.loads(argv[3]))
        print(json.dumps(result, ensure_ascii=False))
        return 0
    if command == "delete" and len(argv) == 3:
        result = delete_profile(argv[2])
        print(json.dumps(result, ensure_ascii=False))
        return 0
    raise ValueError("Invalid rice profile command or arguments.")


if __name__ == "__main__":
    try:
        raise SystemExit(main(sys.argv))
    except (OSError, ValueError, json.JSONDecodeError) as exc:
        print(str(exc), file=sys.stderr)
        raise SystemExit(1)
