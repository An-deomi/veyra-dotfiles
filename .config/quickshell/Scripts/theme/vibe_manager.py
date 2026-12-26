#!/usr/bin/env python3
"""Manage Veyra 'Vibe Cartridges' (palette + wallpaper + shader + CAVA presets).

Stdlib-only. Subcommands:
  list
  save            (reads JSON object from stdin)
  delete <id>
"""
from __future__ import annotations

import json
import os
import re
import sys
import tempfile
import unicodedata
from pathlib import Path

sys.dont_write_bytecode = True

VALID_SHADERS = {"none", "vibrance", "bloom", "film-grain", "crt", "warm"}
VALID_CAVA_STYLES = {"wave", "bars", "mirror", "radial"}
HEX_RE = re.compile(r"^#[0-9a-fA-F]{6}([0-9a-fA-F]{2})?$")

STARTER_VIBES_BY_SLUG = {
    "antigravity-zero-g": {"shader": "vibrance", "cavaStyle": "wave"},
    "girl-black-and-white": {"shader": "film-grain", "cavaStyle": "bars"},
    "zelda": {"shader": "warm", "cavaStyle": "wave"},
    "blue-miku": {"shader": "vibrance", "cavaStyle": "mirror"},
    "miku-red": {"shader": "vibrance", "cavaStyle": "wave"},
    "mekuxtetu": {"shader": "vibrance", "cavaStyle": "bars"},
    "orange-window": {"shader": "bloom", "cavaStyle": "wave"},
}


def _home() -> Path:
    return Path(os.environ.get("HOME", str(Path.home())))


def _config_home() -> Path:
    raw = os.environ.get("XDG_CONFIG_HOME", "").strip()
    return Path(raw) if raw else _home() / ".config"


def _state_home() -> Path:
    raw = os.environ.get("XDG_STATE_HOME", "").strip()
    return Path(raw) if raw else _home() / ".local" / "state"


def vibes_path() -> Path:
    return _state_home() / "veyra" / "vibes.json"


def preset_dir() -> Path:
    return _config_home() / "quickshell" / "theme-presets"


def _slugify(name: str) -> str:
    raw = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode("ascii").lower()
    slug = re.sub(r"[^a-z0-9]+", "-", raw).strip("-")
    return (slug or "vibe")[:48]


def _valid_hex(val: object, fallback: str) -> str:
    s = str(val or "").strip()
    return s if HEX_RE.fullmatch(s) else fallback


def _atomic_write(path: Path, payload: object) -> None:
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    fd, tmp_name = tempfile.mkstemp(prefix=".vibes-", suffix=".tmp", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, ensure_ascii=False, indent=2)
            fh.write("\n")
            fh.flush()
            os.fsync(fh.fileno())
        os.chmod(tmp_name, 0o600)
        os.replace(tmp_name, path)
    finally:
        try:
            os.unlink(tmp_name)
        except FileNotFoundError:
            pass


def _seed_from_presets() -> list[dict]:
    pdir = preset_dir()
    seeded: list[dict] = []
    if not pdir.is_dir():
        return seeded
    for path in sorted(pdir.glob("*.json")):
        try:
            raw = json.loads(path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if not isinstance(raw, dict):
            continue
        slug = path.stem.lower()
        name = str(raw.get("name") or slug.replace("-", " ")).strip()
        defaults = STARTER_VIBES_BY_SLUG.get(slug, {"shader": "none", "cavaStyle": "wave"})
        seeded.append({
            "id": f"preset-{_slugify(slug)}",
            "name": name,
            "builtin": True,
            "wallpaper": "",
            "bg": _valid_hex(raw.get("bg"), "#111318"),
            "fg": _valid_hex(raw.get("fg"), "#f0f2f4"),
            "accent": _valid_hex(raw.get("accent"), "#7aa2f7"),
            "accentComplementary": _valid_hex(raw.get("accentComplementary"), "#9ece6a"),
            "shader": defaults["shader"],
            "cavaStyle": defaults["cavaStyle"],
            "pixelMode": True,
        })
    return seeded


def load_vibes() -> list[dict]:
    path = vibes_path()
    if not path.exists():
        seeded = _seed_from_presets()
        if seeded:
            _atomic_write(path, seeded)
        return seeded
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        if isinstance(data, list):
            return [v for v in data if isinstance(v, dict)]
    except (OSError, ValueError):
        pass
    return []


def save_vibe(raw: object) -> dict:
    if not isinstance(raw, dict):
        raise ValueError("Expected JSON object.")
    name = str(raw.get("name") or "").strip()[:48]
    if not name:
        raise ValueError("Vibe name is required.")
    shader = str(raw.get("shader") or "none").strip()
    if shader not in VALID_SHADERS:
        shader = "none"
    cava_style = str(raw.get("cavaStyle") or "wave").strip()
    if cava_style not in VALID_CAVA_STYLES:
        cava_style = "wave"

    vibe_id = str(raw.get("id") or "").strip() or f"custom-{_slugify(name)}"
    entry = {
        "id": vibe_id,
        "name": name,
        "builtin": False,
        "wallpaper": str(raw.get("wallpaper") or "").strip(),
        "bg": _valid_hex(raw.get("bg"), "#111318"),
        "fg": _valid_hex(raw.get("fg"), "#f0f2f4"),
        "accent": _valid_hex(raw.get("accent"), "#7aa2f7"),
        "accentComplementary": _valid_hex(raw.get("accentComplementary"), "#9ece6a"),
        "shader": shader,
        "cavaStyle": cava_style,
        "pixelMode": bool(raw.get("pixelMode", True)),
    }

    vibes = load_vibes()
    # Replace if same custom id exists; never overwrite builtin entry with same id
    replaced = False
    for idx, existing in enumerate(vibes):
        if existing.get("id") == vibe_id and not existing.get("builtin"):
            vibes[idx] = entry
            replaced = True
            break
    if not replaced:
        if any(v.get("id") == vibe_id for v in vibes):
            suffix = 2
            while any(v.get("id") == f"{vibe_id}-{suffix}" for v in vibes):
                suffix += 1
            entry["id"] = f"{vibe_id}-{suffix}"
        vibes.append(entry)
    _atomic_write(vibes_path(), vibes)
    return entry


def delete_vibe(vibe_id: str) -> dict:
    target = (vibe_id or "").strip()
    vibes = load_vibes()
    kept = []
    removed = False
    for v in vibes:
        if v.get("id") == target and not v.get("builtin"):
            removed = True
            continue
        kept.append(v)
    if removed:
        _atomic_write(vibes_path(), kept)
    return {"ok": removed, "id": target}


def main(argv: list[str]) -> int:
    if not argv:
        print(json.dumps(load_vibes(), ensure_ascii=False))
        return 0
    cmd = argv[0]
    if cmd == "list":
        print(json.dumps(load_vibes(), ensure_ascii=False))
        return 0
    if cmd == "save":
        try:
            payload = json.loads(sys.stdin.read() or "{}")
            entry = save_vibe(payload)
            print(json.dumps({"ok": True, "vibe": entry}, ensure_ascii=False))
            return 0
        except Exception as exc:
            print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False))
            return 1
    if cmd == "delete" and len(argv) >= 2:
        print(json.dumps(delete_vibe(argv[1]), ensure_ascii=False))
        return 0
    print(json.dumps({"ok": False, "error": "unknown command"}))
    return 1


if __name__ == "__main__":
    raise SystemExit(main(sys.argv[1:]))
