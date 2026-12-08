"""Cached Material You (Matugen) palette generator with Noctalia scheme types."""
from __future__ import annotations

from concurrent.futures import ThreadPoolExecutor
import json
import os
import subprocess
import sys
import tempfile
import threading
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

from xdg_paths import cache_home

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
        entries = raw.get("entries") if isinstance(raw, dict) else None
        if isinstance(entries, dict):
            for k, v in entries.items():
                if isinstance(k, str) and isinstance(v, dict) and k not in _MEM_CACHE:
                    _MEM_CACHE[k] = {str(tk): str(tv) for tk, tv in v.items() if isinstance(tv, str)}
    except (OSError, ValueError, TypeError):
        pass


def _save_disk_cache(home: str | Path | None = None) -> None:
    path = _cache_file(home)
    try:
        path.parent.mkdir(parents=True, exist_ok=True)
        # Keep the most recent MAX_DISK_CACHE_ENTRIES entries (insertion-ordered dict).
        items = list(_MEM_CACHE.items())[-MAX_DISK_CACHE_ENTRIES:]
        payload = json.dumps({"version": 1, "entries": dict(items)}, separators=(",", ":"))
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


def _invoke_matugen(accent: str, is_dark: bool, resolved_scheme: str, contrast: float) -> dict[str, str]:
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
    data = json.loads(output[start:])
    colors = data.get("colors", {})
    palette: dict[str, str] = {}
    for role, values in colors.items():
        if isinstance(values, dict):
            color = values.get(mode) or values.get("default")
            if isinstance(color, str) and color:
                palette[f"m3_{role}"] = color
    return palette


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
        if cached is not None:
            # Refresh LRU recency.
            _MEM_CACHE[key] = _MEM_CACHE.pop(key)
            return dict(cached)

    palette = _invoke_matugen(norm_accent, bool(is_dark), resolved_scheme, clamped_contrast)

    with _CACHE_LOCK:
        _MEM_CACHE[key] = dict(palette)
        if persist:
            _save_disk_cache(home)
    return palette


def generate_both(
    accent: str,
    scheme_type: str | None = "auto",
    contrast: float = 0.0,
    home: str | Path | None = None,
) -> tuple[dict[str, str], dict[str, str]]:
    """Generate both dark and light Material 3 palettes, running misses in parallel."""
    with ThreadPoolExecutor(max_workers=2) as pool:
        dark_fut = pool.submit(generate, accent, True, scheme_type, contrast, home, persist=False)
        light_fut = pool.submit(generate, accent, False, scheme_type, contrast, home, persist=False)
        dark_pal = dark_fut.result()
        light_pal = light_fut.result()
    with _CACHE_LOCK:
        _save_disk_cache(home)
    return dark_pal, light_pal
