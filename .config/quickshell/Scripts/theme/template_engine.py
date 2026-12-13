#!/usr/bin/env python3
"""Unified declarative app-theming and community template engine for Veyra."""
from __future__ import annotations

import argparse
import colorsys
import hashlib
import json
import os
import re
import shutil
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

from core.builtin_hooks import BUILTIN_HOOKS, HookContext
from core.io_utils import atomic_write_bytes, atomic_write_text, read_json_dict
from core.post_actions import run_builtin_actions_for_outputs
from core.template_importer import TemplateError, stage_import_source
from xdg_paths import cache_home, config_home, data_home, is_live_session, state_home

import sys

sys.dont_write_bytecode = True

SCRIPT_DIR = Path(__file__).resolve().parent
BUILTIN_TEMPLATE_ROOT = SCRIPT_DIR / "templates"
BUNDLED_CUSTOM_ROOT = SCRIPT_DIR.parents[1] / "custom_templates"

PLACEHOLDER_RE = re.compile(r"\{\{\s*(.*?)\s*\}\}", re.DOTALL)
BLOCK_TAG_RE = re.compile(r"<\*\s*(.*?)\s*\*>", re.DOTALL)
SAFE_TEMPLATE_ID_RE = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")
SAFE_SLOT_RE = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,63}")

COLOR_FORMATS = {
    "hex", "hex_stripped", "rgb", "rgb_csv", "rgba",
    "red", "green", "blue", "alpha", "hue", "saturation",
    "lightness", "hsl", "hsla",
}

PALETTE_TOKENS: list[str] = [
    "accent",
    "accentComplementary",
    "bg",
    "opaqueBg",
    "bgSecondary",
    "bgTertiary",
    "bgAccent",
    "bgAccentComplementary",
    "fg",
    "muted",
    "border",
    "shadow",
    "overlayBase",
    "source_color",
    "primary",
    "primary_container",
    "on_primary",
    "on_primary_container",
    "inverse_primary",
    "secondary",
    "secondary_container",
    "on_secondary",
    "on_secondary_container",
    "tertiary",
    "tertiary_container",
    "on_tertiary",
    "on_tertiary_container",
    "background",
    "on_background",
    "surface",
    "surface_variant",
    "surface_bright",
    "surface_dim",
    "surface_container_lowest",
    "surface_container_low",
    "surface_container",
    "surface_container_high",
    "surface_container_highest",
    "on_surface",
    "on_surface_variant",
    "outline",
    "outline_variant",
    "error",
    "error_container",
    "on_error",
    "on_error_container",
]
PALETTE_TOKEN_SET = set(PALETTE_TOKENS)

DEFAULT_LEGACY_MAPPINGS: dict[str, str] = {
    "primary": "primary",
    "secondary": "secondary",
    "tertiary": "tertiary",
    "surface": "surface",
    "on_surface": "on_surface",
    "on_surface_variant": "on_surface_variant",
    "outline": "outline",
    "error": "error",
}

ROLE_ALIASES: dict[str, tuple[str, ...]] = {
    "source_color": ("accent",),
    "surface": ("opaqueBg", "bg"),
    "on_surface": ("fg",),
    "surface_variant": ("bgSecondary", "bg"),
    "on_surface_variant": ("muted", "fg"),
    "surface_dim": ("opaqueBg", "bg"),
    "surface_bright": ("bgSecondary", "opaqueBg", "bg"),
    "surface_container_lowest": ("opaqueBg", "bg"),
    "surface_container_low": ("bgSecondary", "bg"),
    "surface_container": ("bgSecondary", "bg"),
    "surface_container_high": ("bgTertiary", "bgSecondary", "bg"),
    "surface_container_highest": ("bgTertiary", "bgSecondary", "bg"),
    "primary": ("accent",),
    "on_primary": ("fg",),
    "primary_container": ("bgAccent", "accent"),
    "on_primary_container": ("fg",),
    "inverse_primary": ("accentComplementary", "accent"),
    "secondary": ("accentComplementary", "accent"),
    "on_secondary": ("fg",),
    "secondary_container": ("bgAccentComplementary", "bgAccent"),
    "on_secondary_container": ("fg",),
    "tertiary": ("overlayBase", "accentComplementary", "accent"),
    "on_tertiary": ("fg",),
    "tertiary_container": ("bgAccent", "bgSecondary"),
    "on_tertiary_container": ("fg",),
    "error": ("accentComplementary",),
    "on_error": ("fg",),
    "error_container": ("bgAccentComplementary",),
    "on_error_container": ("fg",),
    "outline": ("border", "muted"),
    "outline_variant": ("border", "muted"),
    "shadow": ("shadow", "bg"),
    "scrim": ("shadow", "bg"),
    "background": ("bg", "opaqueBg"),
    "on_background": ("fg",),
    "hover": ("bgAccent", "bgSecondary"),
    "on_hover": ("fg",),
    "inverse_surface": ("fg",),
    "inverse_on_surface": ("bg", "opaqueBg"),
    "inverse_primary": ("accentComplementary", "accent"),
    "terminal_background": ("bg", "opaqueBg"),
    "terminal_foreground": ("fg",),
    "terminal_normal_black": ("terminal_color0", "surface_container_lowest", "bg"),
    "terminal_normal_red": ("terminal_color1", "error", "accentComplementary"),
    "terminal_normal_green": ("terminal_color2", "tertiary", "accent"),
    "terminal_normal_yellow": ("terminal_color3", "secondary", "accentComplementary"),
    "terminal_normal_blue": ("terminal_color4", "primary", "accent"),
    "terminal_normal_magenta": ("terminal_color5", "tertiary", "accentComplementary"),
    "terminal_normal_cyan": ("terminal_color6", "secondary", "accent"),
    "terminal_normal_white": ("terminal_color7", "on_surface", "overlayBase", "fg"),
    "terminal_bright_black": ("terminal_color8", "outline", "muted"),
    "terminal_bright_red": ("terminal_color9", "error", "accentComplementary"),
    "terminal_bright_green": ("terminal_color10", "tertiary_container", "accent"),
    "terminal_bright_yellow": ("terminal_color11", "secondary_container", "accentComplementary"),
    "terminal_bright_blue": ("terminal_color12", "primary_container", "accent"),
    "terminal_bright_magenta": ("terminal_color13", "tertiary", "accentComplementary"),
    "terminal_bright_cyan": ("terminal_color14", "secondary_container", "accent"),
    "terminal_bright_white": ("terminal_color15", "on_surface", "fg"),
    "terminal_selection_fg": ("terminal_foreground", "fg"),
    "terminal_selection_bg": ("terminal_selection_bg", "bgAccent"),
    "terminal_cursor_text": ("fg", "on_primary"),
    "terminal_cursor": ("terminal_cursor", "accent"),
    "terminal_color0": ("terminal_color0", "bg"),
    "terminal_color1": ("terminal_color1", "error"),
    "terminal_color2": ("terminal_color2", "tertiary"),
    "terminal_color3": ("terminal_color3", "secondary"),
    "terminal_color4": ("terminal_color4", "primary"),
    "terminal_color5": ("terminal_color5", "tertiary"),
    "terminal_color6": ("terminal_color6", "secondary"),
    "terminal_color7": ("terminal_color7", "fg"),
    "terminal_color8": ("terminal_color8", "muted"),
    "terminal_color9": ("terminal_color9", "error"),
    "terminal_color10": ("terminal_color10", "tertiary"),
    "terminal_color11": ("terminal_color11", "secondary"),
    "terminal_color12": ("terminal_color12", "primary"),
    "terminal_color13": ("terminal_color13", "tertiary"),
    "terminal_color14": ("terminal_color14", "secondary"),
    "terminal_color15": ("terminal_color15", "fg"),
}

_MODE_PALETTE_CACHE: dict[tuple[str, bool, str, float], dict[str, Any]] = {}


def emit(message: str, error: bool = False) -> None:
    print(message, file=sys.stderr if error else sys.stdout, flush=True)


def _home_path(home: str | Path | None = None) -> Path:
    return Path(home or os.environ.get("HOME") or Path.home()).expanduser().resolve(strict=False)


def _paths_for_home(home: str | Path | None = None) -> dict[str, Path]:
    h = _home_path(home)
    cfg = config_home(h).resolve(strict=False)
    dat = data_home(h).resolve(strict=False)
    cac = cache_home(h).resolve(strict=False)
    st = state_home(h).resolve(strict=False)
    return {
        "home": h,
        "config": cfg,
        "data": dat,
        "cache": cac,
        "state": st,
        "builtin_templates": BUILTIN_TEMPLATE_ROOT,
        "user_templates": dat / "veyra/templates",
        "legacy_user_templates": dat / "veyra/custom_templates",
        "legacy_config_templates": cfg / "quickshell/custom_templates",
        "bundled_custom_templates": BUNDLED_CUSTOM_ROOT,
        "app_cache": cac / "quickshell/app-themes",
        "builtin_originals": st / "veyra-app-themes/manager/originals",
        "builtin_active": st / "veyra-app-themes/manager/active",
        "template_state": st / "veyra/template_state",
        "legacy_custom_state": st / "veyra/custom_templates",
        "overrides": st / "veyra/template_overrides.json",
        "prefs": st / "veyra/settings_prefs.json",
    }


def _bind_home(home: str | Path | None = None) -> dict[str, Path]:
    global HOME, CONFIG_HOME, DATA_HOME, CACHE_HOME, STATE_HOME
    global USER_TEMPLATE_ROOT, LEGACY_TEMPLATE_ROOT, TEMPLATE_ROOT, TEMPLATE_STATE_ROOT
    paths = _paths_for_home(home)
    HOME = paths["home"]
    CONFIG_HOME = paths["config"]
    DATA_HOME = paths["data"]
    CACHE_HOME = paths["cache"]
    STATE_HOME = paths["state"]
    USER_TEMPLATE_ROOT = paths["user_templates"]
    LEGACY_TEMPLATE_ROOT = paths["legacy_config_templates"]
    TEMPLATE_ROOT = paths["legacy_user_templates"]
    TEMPLATE_STATE_ROOT = paths["template_state"]
    return paths


_bind_home()


def _community_roots(paths: dict[str, Path]) -> list[Path]:
    candidates = [
        paths["user_templates"],
        paths["legacy_user_templates"],
        paths["legacy_config_templates"],
        paths["bundled_custom_templates"],
    ]
    roots: list[Path] = []
    seen_resolved: set[Path] = set()
    for cand in candidates:
        try:
            res = cand.resolve(strict=False)
        except OSError:
            res = cand
        if res in seen_resolved:
            continue
        seen_resolved.add(res)
        roots.append(cand)
    return roots


def _migrate_legacy_user_templates(paths: dict[str, Path]) -> None:
    legacy_root = paths["legacy_config_templates"]
    bundled_root = paths["bundled_custom_templates"]
    try:
        same_as_bundled = legacy_root.resolve(strict=False) == bundled_root.resolve(strict=False)
    except OSError:
        same_as_bundled = legacy_root == bundled_root
    if not same_as_bundled or not legacy_root.is_dir():
        return
    bundled_data = read_json_dict(bundled_root / ".veyra-bundled.json")
    bundled_ids: set[str] = set()
    try:
        raw = json.loads((bundled_root / ".veyra-bundled.json").read_text(encoding="utf-8"))
        if isinstance(raw, list):
            bundled_ids = {x for x in raw if isinstance(x, str)}
    except (OSError, ValueError):
        pass
    del bundled_data
    for folder in legacy_root.iterdir():
        if not folder.is_dir() or folder.name.startswith(".") or folder.name in bundled_ids:
            continue
        meta = read_json_dict(folder / "template.json")
        tid = meta.get("id")
        if not isinstance(tid, str) or not SAFE_TEMPLATE_ID_RE.fullmatch(tid):
            continue
        dest_root = paths["legacy_user_templates"]
        dest_root.mkdir(parents=True, exist_ok=True)
        dest = dest_root / tid
        if dest.exists():
            continue
        try:
            shutil.move(str(folder), str(dest))
        except OSError:
            continue


def _normalize_manifest(folder: Path, source_kind: str) -> dict[str, Any] | None:
    manifest_file = folder / "manifest.json"
    legacy_file = folder / "template.json"
    if manifest_file.is_file():
        raw = read_json_dict(manifest_file)
        if not raw:
            return None
        tid = str(raw.get("id") or folder.name).strip()
        if not SAFE_TEMPLATE_ID_RE.fullmatch(tid):
            return None
        raw_mappings = raw.get("mappings") if isinstance(raw.get("mappings"), dict) else {}
        mappings = {str(k): str(v) for k, v in raw_mappings.items() if isinstance(k, str) and isinstance(v, str) and v.strip()}
        outputs: list[dict[str, Any]] = []
        for out in raw.get("outputs", []):
            if not isinstance(out, dict):
                continue
            target = str(out.get("target") or "").strip()
            src = out.get("source")
            if not target or not src:
                continue
            mode = str(out.get("mode") or "replace").strip().lower()
            if mode not in {"replace", "block"}:
                mode = "replace"
            outputs.append({
                "source": src,
                "target": target,
                "mode": mode,
                "beginMarker": str(out.get("beginMarker") or f"# >>> VEYRA {tid} BEGIN"),
                "endMarker": str(out.get("endMarker") or f"# <<< VEYRA {tid} END"),
                "preserveInode": bool(out.get("preserveInode", False)),
                "requiresPath": str(out.get("requiresPath") or out.get("requires_path") or ""),
                "requiresParent": str(out.get("requiresParent") or ""),
            })
        apply_script = raw.get("applyScript")
        if source_kind != "builtin" or not isinstance(apply_script, str) or apply_script not in BUILTIN_HOOKS:
            apply_script = None
        return {
            "id": tid,
            "name": str(raw.get("name") or tid),
            "category": str(raw.get("category") or "misc"),
            "description": str(raw.get("description") or ""),
            "enabledByDefault": bool(raw.get("enabledByDefault", False)),
            "settingKey": str(raw.get("settingKey") or "") if source_kind == "builtin" else "",
            "mappings": mappings,
            "outputs": outputs,
            "templateFile": str(raw.get("templateFile") or ""),
            "applyScript": apply_script,
            "postActions": raw.get("postActions") if isinstance(raw.get("postActions"), list) else raw.get("post_actions"),
            "source": source_kind,
            "builtin": source_kind == "builtin",
            "format": "manifest",
            "folder": folder,
            "sourceDir": folder,
        }

    if legacy_file.is_file() and source_kind != "builtin":
        raw = read_json_dict(legacy_file)
        if not raw:
            return None
        tid = str(raw.get("id") or "").strip()
        if not SAFE_TEMPLATE_ID_RE.fullmatch(tid):
            return None
        raw_mappings = raw.get("mappings") if isinstance(raw.get("mappings"), dict) else DEFAULT_LEGACY_MAPPINGS
        mappings = {str(k): str(v) for k, v in raw_mappings.items() if isinstance(k, str) and isinstance(v, str) and v.strip()}
        src_dir = (folder / "source") if (folder / "source").is_dir() else folder
        outputs = []
        for entry in raw.get("entries", []):
            if not isinstance(entry, dict):
                continue
            input_paths = entry.get("input_paths")
            if not isinstance(input_paths, dict) or not input_paths:
                continue
            req = str(entry.get("requires_path") or "")
            for out_path in entry.get("output_paths", []):
                if not isinstance(out_path, str) or not out_path.strip():
                    continue
                outputs.append({
                    "source": dict(input_paths),
                    "target": out_path.strip(),
                    "mode": "replace",
                    "beginMarker": f"# >>> VEYRA {tid} BEGIN",
                    "endMarker": f"# <<< VEYRA {tid} END",
                    "preserveInode": False,
                    "requiresPath": req,
                    "requiresParent": "",
                })
        return {
            "id": tid,
            "name": str(raw.get("name") or tid),
            "category": str(raw.get("category") or "custom"),
            "description": str(raw.get("description") or raw.get("origin") or "Community template"),
            "enabledByDefault": bool(raw.get("enabledByDefault", raw.get("default_enabled", False))),
            "settingKey": "",
            "mappings": mappings,
            "outputs": outputs,
            "templateFile": "",
            "applyScript": None,
            "postActions": raw.get("post_actions") if isinstance(raw.get("post_actions"), list) else None,
            "source": "community",
            "builtin": False,
            "format": "legacy",
            "folder": folder,
            "sourceDir": src_dir,
            "_raw_legacy": raw,
        }
    return None


def discover_templates(home: str | Path | None = None, only_source: str | None = None) -> list[dict[str, Any]]:
    paths = _paths_for_home(home)
    _migrate_legacy_user_templates(paths)

    roots: list[tuple[Path, str]] = []
    if only_source in (None, "community"):
        for r in _community_roots(paths):
            roots.append((r, "community"))
    if only_source in (None, "builtin"):
        roots.append((paths["builtin_templates"], "builtin"))

    discovered: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for root, source_kind in roots:
        if not root.is_dir():
            continue
        for folder in sorted(root.iterdir()):
            if not folder.is_dir() or folder.name.startswith("."):
                continue
            tpl = _normalize_manifest(folder, source_kind)
            if tpl is None or tpl["id"] in seen_ids:
                continue
            seen_ids.add(tpl["id"])
            discovered.append(tpl)

    # Stable display sort: built-ins in clean alphabetical/logical order or community after, or sorted by source + name.
    discovered.sort(key=lambda item: (0 if item["builtin"] else 1, item["name"].lower(), item["id"]))
    return discovered


def get_template(template_id: str, home: str | Path | None = None) -> dict[str, Any]:
    if not SAFE_TEMPLATE_ID_RE.fullmatch(template_id):
        raise TemplateError("Invalid template ID.")
    for tpl in discover_templates(home=home):
        if tpl["id"] == template_id:
            return tpl
    raise TemplateError(f"Template not found: {template_id}.")


# --- Overrides ---

def load_overrides(home: str | Path | None = None) -> dict[str, dict[str, str]]:
    paths = _paths_for_home(home)
    raw = read_json_dict(paths["overrides"])
    if isinstance(raw.get("templates"), dict) and len(raw) == 1:
        raw = raw["templates"]
    cleaned: dict[str, dict[str, str]] = {}
    for tid, slot_map in raw.items():
        if not isinstance(tid, str) or not isinstance(slot_map, dict):
            continue
        valid_slots = {
            str(slot): str(val)
            for slot, val in slot_map.items()
            if isinstance(slot, str) and isinstance(val, str) and val.strip()
        }
        if valid_slots:
            cleaned[tid] = valid_slots
    return cleaned


def save_overrides(home: str | Path | None, overrides: dict[str, dict[str, str]]) -> None:
    paths = _paths_for_home(home)
    atomic_write_text(
        paths["overrides"],
        json.dumps(overrides, indent=2, sort_keys=True, ensure_ascii=False) + "\n",
        mode=0o600,
        durable=True,
        skip_if_unchanged=True,
    )


def effective_mappings_for(tpl: dict[str, Any], overrides: dict[str, dict[str, str]]) -> dict[str, str]:
    merged = dict(tpl.get("mappings") or {})
    user_map = overrides.get(tpl["id"], {})
    for slot, target_key in user_map.items():
        if isinstance(slot, str) and isinstance(target_key, str) and target_key.strip():
            merged[slot] = target_key.strip()
    return merged


def set_override(template_id: str, slot: str, palette_key: str, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    if not SAFE_SLOT_RE.fullmatch(slot):
        raise TemplateError(f"Invalid mapping slot: {slot!r}")
    overrides = load_overrides(home)
    key = palette_key.strip()
    default_key = (tpl.get("mappings") or {}).get(slot, "")
    if key in {"", "__default__", default_key}:
        if template_id in overrides:
            overrides[template_id].pop(slot, None)
            if not overrides[template_id]:
                overrides.pop(template_id, None)
        save_overrides(home, overrides)
        return f"{tpl['name']}: reset '{slot}' to default ({default_key or slot})."
    if key not in PALETTE_TOKEN_SET:
        raise TemplateError(f"Unknown palette token: {key!r}")
    overrides.setdefault(template_id, {})[slot] = key
    save_overrides(home, overrides)
    return f"{tpl['name']}: mapped '{slot}' -> '{key}'."


def reset_overrides(template_id: str, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    overrides = load_overrides(home)
    overrides.pop(template_id, None)
    save_overrides(home, overrides)
    return f"{tpl['name']}: reset all color mapping overrides."


# --- State & Active Tracking ---

def _builtin_active_marker(paths: dict[str, Path], template_id: str) -> Path:
    return paths["builtin_active"] / f"{template_id}.json"


def _is_builtin_active(paths: dict[str, Path], template_id: str) -> bool:
    return _builtin_active_marker(paths, template_id).exists()


def _set_builtin_active(paths: dict[str, Path], template_id: str, active: bool) -> None:
    marker = _builtin_active_marker(paths, template_id)
    if active:
        atomic_write_text(
            marker,
            json.dumps({"active": True}, indent=2, sort_keys=True) + "\n",
            durable=True,
            skip_if_unchanged=True,
        )
    else:
        marker.unlink(missing_ok=True)


def _community_state_path(paths: dict[str, Path], template_id: str) -> Path:
    if not SAFE_TEMPLATE_ID_RE.fullmatch(template_id):
        raise TemplateError("Invalid template ID for local state.")
    return paths["template_state"] / f"{template_id}.json"


def _save_community_state(paths: dict[str, Path], template_id: str, state: dict[str, Any]) -> None:
    path = _community_state_path(paths, template_id)
    path.parent.mkdir(parents=True, exist_ok=True, mode=0o700)
    try:
        path.parent.chmod(0o700)
    except OSError:
        pass
    fd, tmp_name = tempfile.mkstemp(prefix="." + template_id + "-", suffix=".tmp", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            os.chmod(tmp_name, 0o600)
            json.dump(state, stream, indent=2, ensure_ascii=False)
            stream.write("\n")
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(tmp_name, path)
    finally:
        try:
            os.unlink(tmp_name)
        except FileNotFoundError:
            pass


def read_template_state(tpl: dict[str, Any], home: str | Path | None = None) -> dict[str, Any]:
    paths = _paths_for_home(home)
    tid = tpl["id"]
    state_path = _community_state_path(paths, tid)
    raw = read_json_dict(state_path)
    if not raw:
        raw = read_json_dict(paths["legacy_custom_state"] / f"{tid}.json")
    if raw:
        enabled = bool(raw.get("enabled", False))
        backups = raw.get("backups") if isinstance(raw.get("backups"), dict) else {}
        last_hashes = raw.get("last_hashes") if isinstance(raw.get("last_hashes"), dict) else {}
        blocks = raw.get("blocks") if isinstance(raw.get("blocks"), dict) else {}
    else:
        legacy_meta = tpl.get("_raw_legacy") if isinstance(tpl.get("_raw_legacy"), dict) else {}
        enabled = bool(legacy_meta.get("enabled", tpl.get("enabledByDefault", False)))
        backups = legacy_meta.get("backups") if isinstance(legacy_meta.get("backups"), dict) else {}
        last_hashes = legacy_meta.get("last_hashes") if isinstance(legacy_meta.get("last_hashes"), dict) else {}
        blocks = {}

    if tpl.get("settingKey"):
        prefs = read_json_dict(paths["prefs"])
        if tpl["settingKey"] in prefs:
            enabled = bool(prefs[tpl["settingKey"]])

    return {
        "enabled": enabled,
        "backups": dict(backups),
        "last_hashes": dict(last_hashes),
        "blocks": dict(blocks),
    }


def _save_state_for_template(tpl: dict[str, Any], state: dict[str, Any], home: str | Path | None = None) -> None:
    paths = _paths_for_home(home)
    _save_community_state(paths, tpl["id"], state)
    if tpl.get("builtin"):
        _set_builtin_active(paths, tpl["id"], bool(state.get("enabled", False)))


# --- Path Expansion & Rendering ---

def expand_path(raw: str, home: str | Path | None = None, allow_directory: bool = False) -> Path:
    paths = _paths_for_home(home)
    raw = raw.strip()
    xdg = {
        "$XDG_CONFIG_HOME": str(paths["config"]),
        "${XDG_CONFIG_HOME}": str(paths["config"]),
        "$XDG_DATA_HOME": str(paths["data"]),
        "${XDG_DATA_HOME}": str(paths["data"]),
        "$XDG_STATE_HOME": str(paths["state"]),
        "${XDG_STATE_HOME}": str(paths["state"]),
        "$XDG_CACHE_HOME": str(paths["cache"]),
        "${XDG_CACHE_HOME}": str(paths["cache"]),
    }
    for token, actual in xdg.items():
        if raw == token or raw.startswith(token + "/"):
            raw = actual + raw[len(token):]
            break
    if raw == "~" or raw.startswith("~/"):
        raw = str(paths["home"]) + raw[1:]
    raw = os.path.expandvars(raw)
    path = Path(raw)
    if not path.is_absolute():
        path = paths["config"] / "quickshell" / path
    resolved = path.resolve(strict=False)
    allowed_roots = (paths["home"], paths["config"], paths["data"], paths["state"], paths["cache"])
    if not any(resolved.is_relative_to(root) for root in allowed_roots):
        raise TemplateError(f"Output path must resolve inside your home directory: {raw}")
    if path.is_symlink():
        raise TemplateError(f"Refusing to overwrite a symbolic link: {path}")
    if resolved == paths["home"] or (resolved.is_dir() and not allow_directory):
        raise TemplateError(f"Output path must name a file, not a directory: {path}")
    return resolved


def _resolve_source_file(tpl: dict[str, Any], output_spec: dict[str, Any], colors: dict[str, Any]) -> Path | None:
    src = output_spec["source"]
    src_dir: Path = tpl["sourceDir"]
    if isinstance(src, dict):
        is_dark = bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))
        mode = "dark" if is_dark else "light"
        rel = src.get(mode) or src.get("default") or src.get("dark") or src.get("light")
    else:
        rel = str(src)
    if not rel:
        return None
    p = Path(str(rel))
    if p.is_absolute():
        raise TemplateError(f"Template source path must be relative: {rel}")
    candidate = (src_dir / p).resolve(strict=False)
    if not candidate.is_relative_to(src_dir.resolve()):
        raise TemplateError(f"Template source path escapes folder: {rel}")
    if not candidate.is_file():
        raise TemplateError(f"Template source file missing: {rel}")
    return candidate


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
    cache_key = (accent.lower(), want_dark, scheme_type, contrast)
    cached = _MODE_PALETTE_CACHE.get(cache_key)
    if cached is not None:
        return cached
    alt = dict(colors)
    alt["is_dark"] = want_dark
    try:
        from matugen_palette import generate as generate_matugen_palette
        alt.update(generate_matugen_palette(accent, want_dark, scheme_type=scheme_type, contrast=contrast, home=home or HOME))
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
        try:
            from matugen_palette import generate_both as generate_matugen_both
            dark_m3, light_m3 = generate_matugen_both(
                str(out.get("accent") or "#a77ef5"),
                scheme_type=scheme_type,
                contrast=contrast,
                home=paths["home"],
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

def prepare_outputs(
    tpl: dict[str, Any],
    colors: dict[str, Any],
    mappings: dict[str, str],
    home: str | Path | None = None,
) -> list[dict[str, Any]]:
    rendered: list[dict[str, Any]] = []
    for spec in tpl.get("outputs", []):
        req_parent = spec.get("requiresParent", "")
        if req_parent:
            try:
                parent_path = expand_path(req_parent, home=home, allow_directory=True)
            except TemplateError:
                parent_path = Path(req_parent).expanduser()
            if not parent_path.is_dir():
                continue
        req_path = spec.get("requiresPath", "")
        if req_path:
            try:
                req_resolved = expand_path(req_path, home=home, allow_directory=True)
            except TemplateError:
                req_resolved = Path(req_path).expanduser()
            if not req_resolved.exists():
                continue

        source_file = _resolve_source_file(tpl, spec, colors)
        if source_file is None:
            continue
        rendered_text = render_text(source_file.read_text(encoding="utf-8"), colors, mappings)
        target_path = expand_path(spec["target"], home=home)
        rendered.append({
            "target": target_path,
            "fragment": rendered_text,
            "mode": spec["mode"],
            "beginMarker": spec["beginMarker"],
            "endMarker": spec["endMarker"],
            "preserveInode": bool(spec.get("preserveInode", False)),
        })
    return rendered


def _sha256(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def _write_in_place(path: Path, data: bytes) -> None:
    try:
        if path.is_file() and path.read_bytes() == data:
            return
    except OSError:
        pass
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("wb") as handle:
        handle.write(data)


def _restore_outputs(tpl: dict[str, Any], state: dict[str, Any], home: str | Path | None = None) -> list[str]:
    notes: list[str] = []
    paths = _paths_for_home(home)
    backups = state.get("backups", {})
    last_hashes = state.get("last_hashes", {})
    blocks = state.get("blocks", {})

    # Strip any managed block outputs first without disturbing surrounding user lines.
    for raw_path, block_info in list(blocks.items()):
        path = Path(raw_path)
        if isinstance(block_info, dict) and path.is_file():
            try:
                current = path.read_text(encoding="utf-8", errors="replace")
                stripped = strip_block_content(current, str(block_info.get("beginMarker", "")), str(block_info.get("endMarker", "")))
                if not block_info.get("existed_before") and not stripped.strip():
                    path.unlink(missing_ok=True)
                    notes.append(f"Removed block output file: {path}")
                elif stripped != current:
                    atomic_write_text(path, stripped, durable=True, skip_if_unchanged=True)
                    notes.append(f"Removed managed block from: {path}")
            except OSError as exc:
                notes.append(f"Could not clean block in {path}: {exc}")
        blocks.pop(raw_path, None)
        last_hashes.pop(raw_path, None)

    for raw_path, last_hash in list(last_hashes.items()):
        path = Path(raw_path)
        if not path.exists() or not path.is_file():
            continue
        try:
            # Skip user-modified files for community templates; always restore backed-up built-in targets.
            if not tpl.get("builtin") and _sha256(path.read_bytes()) != last_hash:
                notes.append(f"Left modified output untouched: {path}")
                continue
            backup_name = backups.get(raw_path)
            if backup_name == "__NO_FILE__":
                path.unlink(missing_ok=True)
                backups.pop(raw_path, None)
                notes.append(f"Removed generated file: {path}")
            elif backup_name and Path(backup_name).is_file():
                shutil.copy2(backup_name, path)
                if not tpl.get("builtin"):
                    Path(backup_name).unlink(missing_ok=True)
                backups.pop(raw_path, None)
                notes.append(f"Restored backup: {path}")
            else:
                path.unlink(missing_ok=True)
                notes.append(f"Removed generated file: {path}")
            last_hashes.pop(raw_path, None)
        except OSError as exc:
            notes.append(f"Could not clean {path}: {exc}")

    # Legacy Antigravity seed cleanup when antigravity theme was tracked.
    ag_resolved = (paths["home"] / ".gemini/config/theme.json").resolve()
    if any(Path(p).resolve(strict=False) == ag_resolved for p in list(backups.keys()) + list(last_hashes.keys())):
        ag_cfg = paths["home"] / ".gemini/config/config.json"
        ag_bak = ag_cfg.with_name(ag_cfg.name + ".veyra-backup")
        if ag_bak.is_file():
            try:
                shutil.copy2(ag_bak, ag_cfg)
                ag_bak.unlink(missing_ok=True)
            except OSError:
                pass
    return notes


def apply_template(
    tpl: dict[str, Any],
    colors: dict[str, Any],
    home: str | Path | None = None,
    overrides: dict[str, dict[str, str]] | None = None,
    report: Any = None,
    force: bool = False,
) -> tuple[str, str]:
    paths = _paths_for_home(home)
    tid = tpl["id"]
    state = read_template_state(tpl, home=home)
    was_active = _is_builtin_active(paths, tid) if tpl.get("builtin") else bool(state.get("enabled", False))
    is_enabled = True if force else bool(state.get("enabled", False))
    effective_map = effective_mappings_for(tpl, overrides if overrides is not None else load_overrides(home))

    if not is_enabled:
        if was_active:
            _restore_outputs(tpl, state, home=home)
            if tpl.get("applyScript") in BUILTIN_HOOKS:
                ctx = HookContext(
                    template_id=tid,
                    folder=tpl["folder"],
                    meta=tpl,
                    home=paths["home"],
                    config_root=paths["config"],
                    cache_root=paths["app_cache"],
                    originals_dir=paths["builtin_originals"],
                    colors=colors,
                    mappings=effective_map,
                    outputs=[],
                    changed_paths=set(),
                    was_active=was_active,
                    render_text=render_text,
                    emit=emit,
                )
                BUILTIN_HOOKS[tpl["applyScript"]](ctx, False)
            state["enabled"] = False
            _save_state_for_template(tpl, state, home=home)
        if report is not None:
            report.record("app" if tpl["builtin"] else "custom", tpl["name"], "skipped", "disabled")
        return "skipped", "disabled"

    planned = prepare_outputs(tpl, colors, effective_map, home=home)
    if not planned and not tpl.get("applyScript"):
        detail = "no matching output targets present" if tpl.get("outputs") else "no outputs configured"
        if report is not None:
            report.record("app" if tpl["builtin"] else "custom", tpl["name"], "skipped", detail)
        return "skipped", detail

    backups = state.setdefault("backups", {})
    last_hashes = state.setdefault("last_hashes", {})
    blocks = state.setdefault("blocks", {})
    outputs_for_actions: list[tuple[Path, bytes]] = []
    changed_paths: set[Path] = set()
    updated_count = 0
    unchanged_count = 0

    for item in planned:
        target: Path = item["target"]
        key = str(target)
        mode = item["mode"]
        if mode == "block":
            existed_before = target.is_file()
            existing_text = target.read_text(encoding="utf-8", errors="replace") if existed_before else ""
            final_text = render_block_content(existing_text, item["fragment"], item["beginMarker"], item["endMarker"])
            content = final_text.encode("utf-8")
            blocks[key] = {
                "beginMarker": item["beginMarker"],
                "endMarker": item["endMarker"],
                "existed_before": existed_before if key not in blocks else bool(blocks[key].get("existed_before", existed_before)),
            }
        else:
            content = item["fragment"].encode("utf-8")
            if key not in backups:
                if tpl["builtin"]:
                    digest = hashlib.sha256(key.encode("utf-8")).hexdigest()
                    bdir = paths["builtin_originals"] / tid
                    bdir.mkdir(parents=True, exist_ok=True)
                    bpath = bdir / f"{digest}.original"
                    if target.is_file():
                        if not bpath.exists():
                            shutil.copy2(target, bpath)
                        backups[key] = str(bpath)
                    else:
                        backups[key] = "__NO_FILE__"
                elif target.is_file():
                    bpath = target.with_name(target.name + ".veyra-backup")
                    if not bpath.exists():
                        shutil.copy2(target, bpath)
                    backups[key] = str(bpath)
                else:
                    backups[key] = "__NO_FILE__"

        outputs_for_actions.append((target, content))
        try:
            identical = target.is_file() and target.read_bytes() == content
        except OSError:
            identical = False
        if identical:
            unchanged_count += 1
        else:
            if item["preserveInode"]:
                _write_in_place(target, content)
            else:
                atomic_write_bytes(target, content, mode=0o600 if not tpl["builtin"] else 0o644, durable=False, skip_if_unchanged=True)
            updated_count += 1
            changed_paths.add(target.resolve(strict=False))
        last_hashes[key] = _sha256(content)

    state["enabled"] = True if force else bool(state.get("enabled", True))

    if tpl.get("applyScript") in BUILTIN_HOOKS:
        ctx = HookContext(
            template_id=tid,
            folder=tpl["folder"],
            meta=tpl,
            home=paths["home"],
            config_root=paths["config"],
            cache_root=paths["app_cache"],
            originals_dir=paths["builtin_originals"],
            colors=colors,
            mappings=effective_map,
            outputs=outputs_for_actions,
            changed_paths=changed_paths,
            was_active=was_active,
            render_text=render_text,
            emit=emit,
        )
        BUILTIN_HOOKS[tpl["applyScript"]](ctx, True)

    run_builtin_actions_for_outputs(
        paths["home"],
        paths["config"],
        outputs_for_actions,
        changed_paths,
        is_live_session(paths["home"]),
        emit,
        declarative_actions=tpl.get("postActions"),
    )

    _save_state_for_template(tpl, state, home=home)
    detail = f"updated {updated_count} file(s); {unchanged_count} unchanged"
    status = "ok" if (updated_count > 0 or tpl.get("applyScript")) else "unchanged"
    if report is not None:
        report.record("app" if tpl["builtin"] else "custom", tpl["name"], status, detail)
    return status, detail


def apply_all(
    home: str | Path | None,
    colors: dict[str, Any],
    report: Any = None,
    only_source: str | None = None,
    template_id: str | None = None,
    force: bool = False,
) -> dict[str, tuple[str, str]]:
    paths = _paths_for_home(home)
    for d in (paths["builtin_originals"], paths["builtin_active"], paths["app_cache"], paths["template_state"]):
        d.mkdir(parents=True, exist_ok=True)
    enriched = enrich_palette(colors, home=home)
    overrides = load_overrides(home)

    if template_id:
        templates = [get_template(template_id, home=home)]
    else:
        templates = discover_templates(home=home, only_source=only_source)

    results: dict[str, tuple[str, str]] = {}

    def _worker(tpl: dict[str, Any]) -> tuple[str, str, str]:
        try:
            st, detail = apply_template(tpl, enriched, home=home, overrides=overrides, report=report, force=force)
            return tpl["id"], st, detail
        except Exception as exc:
            emit(f"Veyra template '{tpl['name']}' failed: {exc}", True)
            if report is not None:
                report.record("app" if tpl["builtin"] else "custom", tpl["name"], "failed", str(exc))
            return tpl["id"], "failed", str(exc)

    if len(templates) <= 1:
        for tpl in templates:
            tid, st, detail = _worker(tpl)
            results[tid] = (st, detail)
    else:
        with ThreadPoolExecutor(max_workers=min(4, len(templates))) as pool:
            for tid, st, detail in pool.map(_worker, templates):
                results[tid] = (st, detail)
    return results


# --- Listing & Lifecycle CLI Operations ---

def list_templates(home: str | Path | None = None, only_source: str | None = None) -> list[dict[str, Any]]:
    overrides = load_overrides(home)
    result: list[dict[str, Any]] = []
    for tpl in discover_templates(home=home, only_source=only_source):
        state = read_template_state(tpl, home=home)
        out_targets = list(dict.fromkeys(out["target"] for out in tpl.get("outputs", [])))
        user_overrides = overrides.get(tpl["id"], {})
        effective = effective_mappings_for(tpl, overrides)
        summary = f"{len(tpl.get('outputs', []))} output(s) · {len(out_targets)} target(s)" if out_targets else "Dynamic extension target"
        result.append({
            "id": tpl["id"],
            "name": tpl["name"],
            "category": tpl["category"],
            "description": tpl["description"],
            "source": tpl["source"],
            "builtin": tpl["builtin"],
            "format": tpl["format"],
            "enabled": bool(state.get("enabled", False)),
            "settingKey": tpl.get("settingKey", ""),
            "defaultMappings": dict(tpl.get("mappings") or {}),
            "overrides": dict(user_overrides),
            "effectiveMappings": effective,
            "outputs": [out["target"] for out in tpl.get("outputs", [])],
            "summary": summary,
        })
    return result


def set_enabled(template_id: str, enabled: bool, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    paths = _paths_for_home(home)
    state = read_template_state(tpl, home=home)
    state["enabled"] = bool(enabled)
    _save_state_for_template(tpl, state, home=home)

    setting_key = tpl.get("settingKey")
    if setting_key:
        prefs = read_json_dict(paths["prefs"])
        prefs[setting_key] = bool(enabled)
        atomic_write_text(
            paths["prefs"],
            json.dumps(prefs, indent=2, sort_keys=True, ensure_ascii=False) + "\n",
            mode=0o600,
            durable=True,
            skip_if_unchanged=True,
        )

    return f"{tpl['name']}: automatic palette updates {'enabled' if enabled else 'disabled'}."


def preview(template_id: str, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    colors = current_palette(home=home)
    overrides = load_overrides(home)
    effective = effective_mappings_for(tpl, overrides)
    lines = [f"Preview: {tpl['name']} ({tpl['source']})", "No files will be written."]
    for out in tpl.get("outputs", []):
        source_file = _resolve_source_file(tpl, out, colors)
        if source_file is None:
            continue
        rendered = render_text(source_file.read_text(encoding="utf-8"), colors, effective)
        lines.append(f"\n→ {out['target']} [{out['mode']}]")
        excerpt = "\n".join(rendered.splitlines()[:6])
        if len(excerpt) > 700:
            excerpt = excerpt[:700] + "…"
        lines.append(excerpt if excerpt else "(empty output)")
    return "\n".join(lines)


def restore_template(template_id: str, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    state = read_template_state(tpl, home=home)
    state["enabled"] = False
    notes = _restore_outputs(tpl, state, home=home)
    paths = _paths_for_home(home)
    if tpl.get("applyScript") in BUILTIN_HOOKS:
        ctx = HookContext(
            template_id=tpl["id"],
            folder=tpl["folder"],
            meta=tpl,
            home=paths["home"],
            config_root=paths["config"],
            cache_root=paths["app_cache"],
            originals_dir=paths["builtin_originals"],
            colors={},
            mappings=dict(tpl.get("mappings") or {}),
            outputs=[],
            changed_paths=set(),
            was_active=_is_builtin_active(paths, tpl["id"]),
            render_text=render_text,
            emit=emit,
        )
        BUILTIN_HOOKS[tpl["applyScript"]](ctx, False)
    _save_state_for_template(tpl, state, home=home)
    if tpl.get("settingKey"):
        prefs = read_json_dict(paths["prefs"])
        if prefs:
            prefs[tpl["settingKey"]] = False
            atomic_write_text(paths["prefs"], json.dumps(prefs, indent=2, sort_keys=True) + "\n", mode=0o600, durable=True, skip_if_unchanged=True)
    if notes:
        return f"Restored '{tpl['name']}' and disabled automatic updates.\n" + "\n".join(notes)
    return f"Disabled '{tpl['name']}'. No generated files needed restoring."


def remove_template(template_id: str, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    if tpl.get("builtin"):
        raise TemplateError("Built-in templates cannot be removed. Disable the template instead.")
    paths = _paths_for_home(home)
    folder: Path = tpl["folder"]
    try:
        is_bundled = folder.resolve().is_relative_to(paths["bundled_custom_templates"].resolve())
    except OSError:
        is_bundled = False
    if is_bundled:
        raise TemplateError("Bundled templates cannot be removed. Disable the template instead.")
    state = read_template_state(tpl, home=home)
    if state.get("enabled"):
        raise TemplateError("Disable this template before removing it.")
    notes = _restore_outputs(tpl, state, home=home)
    shutil.rmtree(folder)
    _community_state_path(paths, template_id).unlink(missing_ok=True)
    (paths["legacy_custom_state"] / f"{template_id}.json").unlink(missing_ok=True)
    overrides = load_overrides(home)
    if overrides.pop(template_id, None) is not None:
        save_overrides(home, overrides)
    suffix = "\n" + "\n".join(notes) if notes else ""
    return f"Removed template '{tpl['name']}'." + suffix


def import_source(
    source: str,
    output_path: str = "",
    name_override: str = "",
    home: str | Path | None = None,
    legacy_root: bool = False,
) -> str:
    paths = _paths_for_home(home)
    dest_root = paths["legacy_user_templates"] if legacy_root else paths["user_templates"]
    return stage_import_source(
        source=source,
        user_root=dest_root,
        existing_roots=_community_roots(paths) + [paths["builtin_templates"]],
        output_path=output_path,
        name_override=name_override,
    )


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--home", default=None, help="Override home directory")
    sub = parser.add_subparsers(dest="command", required=True)

    ls_cmd = sub.add_parser("list", help="list all discovered built-in and community templates as JSON")
    ls_cmd.add_argument("--source", choices=("builtin", "community"), default=None)

    sub.add_parser("palette-tokens", help="list selectable palette token keys as JSON")
    sub.add_parser("templates-dir", help="print user community templates directory")

    ap_cmd = sub.add_parser("apply", help="render and apply templates using current active palette")
    ap_cmd.add_argument("--id", default="", help="apply a specific template ID")
    ap_cmd.add_argument("--force", action="store_true", help="apply even if currently disabled")

    en_cmd = sub.add_parser("set-enabled", help="enable or disable a template")
    en_cmd.add_argument("template_id")
    en_cmd.add_argument("enabled", choices=("true", "false"))

    ov_cmd = sub.add_parser("set-override", help="override a template color mapping slot")
    ov_cmd.add_argument("template_id")
    ov_cmd.add_argument("slot")
    ov_cmd.add_argument("palette_key")

    rst_ov_cmd = sub.add_parser("reset-overrides", help="clear all user color mapping overrides for a template")
    rst_ov_cmd.add_argument("template_id")

    prev_cmd = sub.add_parser("preview", help="render a preview without writing any output")
    prev_cmd.add_argument("template_id")

    rest_cmd = sub.add_parser("restore", help="disable template and restore original app files")
    rest_cmd.add_argument("template_id")

    imp_cmd = sub.add_parser("import", help="import a template folder, GitHub URL, or standalone file")
    imp_cmd.add_argument("--source", required=True)
    imp_cmd.add_argument("--name", default="")
    imp_cmd.add_argument("--output-path", default="")

    rem_cmd = sub.add_parser("remove", help="remove a community template and restore backups")
    rem_cmd.add_argument("template_id")

    args = parser.parse_args(argv)
    home = args.home
    try:
        if args.command == "list":
            print(json.dumps(list_templates(home=home, only_source=args.source), ensure_ascii=False), flush=True)
        elif args.command == "palette-tokens":
            print(json.dumps(PALETTE_TOKENS, ensure_ascii=False), flush=True)
        elif args.command == "templates-dir":
            d = _paths_for_home(home)["user_templates"]
            d.mkdir(parents=True, exist_ok=True)
            print(str(d), flush=True)
        elif args.command == "apply":
            colors = current_palette(home=home)
            res = apply_all(home=home, colors=colors, template_id=args.id or None, force=bool(args.force))
            print(json.dumps({"results": {k: {"status": v[0], "detail": v[1]} for k, v in res.items()}}, ensure_ascii=False), flush=True)
        elif args.command == "set-enabled":
            emit(set_enabled(args.template_id, args.enabled == "true", home=home))
        elif args.command == "set-override":
            emit(set_override(args.template_id, args.slot, args.palette_key, home=home))
        elif args.command == "reset-overrides":
            emit(reset_overrides(args.template_id, home=home))
        elif args.command == "preview":
            emit(preview(args.template_id, home=home))
        elif args.command == "restore":
            emit(restore_template(args.template_id, home=home))
        elif args.command == "import":
            emit(import_source(args.source, args.output_path, args.name, home=home))
        elif args.command == "remove":
            emit(remove_template(args.template_id, home=home))
        return 0
    except (TemplateError, OSError, ValueError) as exc:
        emit(f"Error: {exc}", True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
