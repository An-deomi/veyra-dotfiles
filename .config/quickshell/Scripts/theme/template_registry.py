"""Template discovery, manifest normalization, state, and override storage for Veyra."""
from __future__ import annotations

import json
import os
import re
import shutil
import sys
import tempfile
from pathlib import Path
from typing import Any

from core.builtin_hooks import BUILTIN_HOOKS
from core.io_utils import atomic_write_text, read_json_dict
from core.template_importer import TemplateError
from xdg_paths import cache_home, config_home, data_home, state_home

sys.dont_write_bytecode = True

SCRIPT_DIR = Path(__file__).resolve().parent
BUILTIN_TEMPLATE_ROOT = SCRIPT_DIR / "templates"
BUNDLED_CUSTOM_ROOT = SCRIPT_DIR.parents[1] / "custom_templates"

SAFE_TEMPLATE_ID_RE = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")
SAFE_SLOT_RE = re.compile(r"[A-Za-z0-9_][A-Za-z0-9_-]{0,63}")

HOOK_PHASES: tuple[str, ...] = ("postInstall", "postApply", "undo")
ALLOWED_TEMPLATE_CATEGORIES: tuple[str, ...] = (
    "ai",
    "audio",
    "browser",
    "chat",
    "compositor",
    "editor",
    "gaming",
    "launcher",
    "system",
    "terminal",
    "misc",
)
DECLARATIVE_HOOK_TYPES: set[str] = {
    "json_merge",
    "json_restore",
    "yaml_merge",
    "yaml_restore",
    "signal_process",
    "osc_pty_push",
    "copy_files",
}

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


def _normalize_requires(raw: Any) -> dict[str, Any]:
    if not isinstance(raw, dict):
        return {"paths": [], "binaries": [], "match": "any"}
    raw_paths = raw.get("paths")
    paths = [p.strip() for p in raw_paths if isinstance(p, str) and p.strip()] if isinstance(raw_paths, list) else []
    raw_bins = raw.get("binaries")
    binaries = [b.strip() for b in raw_bins if isinstance(b, str) and b.strip()] if isinstance(raw_bins, list) else []
    match = str(raw.get("match") or "any").strip().lower()
    if match not in {"any", "all"}:
        match = "any"
    return {"paths": paths, "binaries": binaries, "match": match}


def _normalize_hook_item(item: Any, phase: str, *, strip_scripts: bool) -> dict[str, Any] | None:
    if not isinstance(item, dict):
        return None
    kind = str(item.get("type") or "").strip()
    if kind == "json_merge":
        source = str(item.get("source") or "").strip()
        target = str(item.get("target") or "").strip()
        section = str(item.get("section") or "").strip()
        raw_keys = item.get("keys")
        keys = [k.strip() for k in raw_keys if isinstance(k, str) and k.strip()] if isinstance(raw_keys, list) else []
        if not (source and target and section and keys):
            return None
        return {"type": "json_merge", "source": source, "target": target, "section": section, "keys": keys}
    if kind == "json_restore":
        target = str(item.get("target") or "").strip()
        if not target:
            return None
        return {"type": "json_restore", "target": target}
    if kind == "yaml_merge":
        source = str(item.get("source") or "").strip()
        target = str(item.get("target") or "").strip()
        section = str(item.get("section") or "").strip()
        raw_keys = item.get("keys")
        keys = [k.strip() for k in raw_keys if isinstance(k, str) and k.strip()] if isinstance(raw_keys, list) else []
        if not (source and target and section and keys):
            return None
        return {"type": "yaml_merge", "source": source, "target": target, "section": section, "keys": keys}
    if kind == "yaml_restore":
        target = str(item.get("target") or "").strip()
        if not target:
            return None
        return {"type": "yaml_restore", "target": target}
    if kind == "signal_process":
        proc = str(item.get("process") or "").strip()
        if not proc:
            return None
        sig = str(item.get("signal") or "SIGUSR1").strip().upper()
        if sig not in {"SIGUSR1", "SIGUSR2", "SIGHUP"}:
            sig = "SIGUSR1"
        return {
            "type": "signal_process",
            "process": proc,
            "signal": sig,
            "whenChanged": bool(item.get("whenChanged", True)),
        }
    if kind == "osc_pty_push":
        raw_procs = item.get("processes")
        procs = [p.strip() for p in raw_procs if isinstance(p, str) and p.strip()] if isinstance(raw_procs, list) else []
        source = str(item.get("source") or "").strip()
        if not (procs and source):
            return None
        return {
            "type": "osc_pty_push",
            "processes": procs,
            "source": source,
            "whenChanged": bool(item.get("whenChanged", True)),
        }
    if kind == "copy_files":
        src = str(item.get("from") or "").strip()
        dst = str(item.get("to") or "").strip()
        if not (src and dst):
            return None
        return {
            "type": "copy_files",
            "from": src,
            "to": dst,
            "overwrite": bool(item.get("overwrite", False)),
        }
    if kind == "script":
        if strip_scripts:
            return None
        rel_path = str(item.get("path") or "").strip()
        if not rel_path:
            return None
        raw_timeout = item.get("timeout", 30)
        try:
            timeout = int(raw_timeout)
        except (TypeError, ValueError):
            timeout = 30
        timeout = max(1, min(120, timeout))
        default_when_changed = phase == "postApply"
        return {
            "type": "script",
            "path": rel_path,
            "timeout": timeout,
            "whenChanged": bool(item.get("whenChanged", default_when_changed)),
        }
    return None


def _normalize_hooks(
    raw_hooks: Any,
    legacy_post_actions: Any = None,
    *,
    strip_scripts: bool = False,
) -> dict[str, list[dict[str, Any]]]:
    normalized: dict[str, list[dict[str, Any]]] = {phase: [] for phase in HOOK_PHASES}
    if isinstance(raw_hooks, dict):
        for phase in HOOK_PHASES:
            entries = raw_hooks.get(phase)
            if not isinstance(entries, list):
                continue
            for entry in entries:
                norm = _normalize_hook_item(entry, phase, strip_scripts=strip_scripts)
                if norm is not None:
                    normalized[phase].append(norm)
    if isinstance(legacy_post_actions, list):
        for entry in legacy_post_actions:
            norm = _normalize_hook_item(entry, "postApply", strip_scripts=True)
            if norm is not None and norm not in normalized["postApply"]:
                normalized["postApply"].append(norm)
    return normalized


def _expand_check_path(raw: str, home: str | Path | None = None) -> Path | None:
    text = raw.strip()
    if not text:
        return None
    paths = _paths_for_home(home)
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
        if text == token or text.startswith(token + "/"):
            text = actual + text[len(token):]
            break
    if text == "~" or text.startswith("~/"):
        text = str(paths["home"]) + text[1:]
    text = os.path.expandvars(text)
    p = Path(text)
    if not p.is_absolute():
        p = paths["home"] / p
    return p


def evaluate_requires(requires: dict[str, Any] | None, home: str | Path | None = None) -> dict[str, Any]:
    norm = _normalize_requires(requires)
    req_paths: list[str] = norm["paths"]
    req_bins: list[str] = norm["binaries"]
    match_mode: str = norm["match"]
    if not req_paths and not req_bins:
        return {"installed": True, "matchedPaths": [], "matchedBinaries": []}

    matched_paths: list[str] = []
    for raw_p in req_paths:
        expanded = _expand_check_path(raw_p, home=home)
        if expanded is not None and expanded.exists():
            matched_paths.append(raw_p)

    matched_bins: list[str] = []
    for raw_b in req_bins:
        if "/" in raw_b or raw_b.startswith(("~", "$")):
            expanded = _expand_check_path(raw_b, home=home)
            if expanded is not None and expanded.is_file() and os.access(expanded, os.X_OK):
                matched_bins.append(raw_b)
        else:
            if shutil.which(raw_b) is not None:
                matched_bins.append(raw_b)

    group_results: list[bool] = []
    if req_paths:
        group_results.append(bool(matched_paths))
    if req_bins:
        group_results.append(bool(matched_bins))
    installed = all(group_results) if match_mode == "all" else any(group_results)
    return {
        "installed": installed,
        "matchedPaths": matched_paths,
        "matchedBinaries": matched_bins,
    }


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
        legacy_post_actions = raw.get("postActions") if isinstance(raw.get("postActions"), list) else raw.get("post_actions")
        untrusted_import = bool(raw.get("untrustedImport", False)) and source_kind != "builtin"
        hooks = _normalize_hooks(raw.get("hooks"), legacy_post_actions, strip_scripts=untrusted_import)
        has_script_hooks = any(h["type"] == "script" for p in HOOK_PHASES for h in hooks[p])
        return {
            "id": tid,
            "name": str(raw.get("name") or tid),
            "version": str(raw.get("version") or "1.0.0").strip() or "1.0.0",
            "author": str(raw.get("author") or ("veyra" if source_kind == "builtin" else "")).strip(),
            "icon": str(raw.get("icon") or "").strip(),
            "license": str(raw.get("license") or "").strip(),
            "upstream": str(raw.get("upstream") or "").strip(),
            "category": str(raw.get("category") or "misc"),
            "description": str(raw.get("description") or ""),
            "enabledByDefault": bool(raw.get("enabledByDefault", False)),
            "settingKey": str(raw.get("settingKey") or "") if source_kind == "builtin" else "",
            "untrustedImport": untrusted_import,
            "requires": _normalize_requires(raw.get("requires")),
            "mappings": mappings,
            "outputs": outputs,
            "templateFile": str(raw.get("templateFile") or ""),
            "applyScript": apply_script,
            "postActions": legacy_post_actions,
            "hooks": hooks,
            "hasScriptHooks": has_script_hooks,
            "overridesBuiltin": False,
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
        legacy_post_actions = raw.get("post_actions") if isinstance(raw.get("post_actions"), list) else None
        return {
            "id": tid,
            "name": str(raw.get("name") or tid),
            "version": "1.0.0",
            "author": "",
            "icon": "",
            "license": "",
            "upstream": str(raw.get("origin") or "").strip(),
            "category": str(raw.get("category") or "custom"),
            "description": str(raw.get("description") or raw.get("origin") or "Community template"),
            "enabledByDefault": bool(raw.get("enabledByDefault", raw.get("default_enabled", False))),
            "settingKey": "",
            "untrustedImport": True,
            "requires": {"paths": [], "binaries": [], "match": "any"},
            "mappings": mappings,
            "outputs": outputs,
            "templateFile": "",
            "applyScript": None,
            "postActions": legacy_post_actions,
            "hooks": _normalize_hooks(None, legacy_post_actions, strip_scripts=True),
            "hasScriptHooks": False,
            "overridesBuiltin": False,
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

    builtin_ids: set[str] = set()
    builtin_root = paths["builtin_templates"]
    if builtin_root.is_dir():
        for folder in sorted(builtin_root.iterdir()):
            if not folder.is_dir() or folder.name.startswith("."):
                continue
            btpl = _normalize_manifest(folder, "builtin")
            if btpl is not None:
                builtin_ids.add(btpl["id"])

    roots: list[tuple[Path, str]] = []
    if only_source in (None, "community"):
        for r in _community_roots(paths):
            roots.append((r, "community"))
    if only_source in (None, "builtin"):
        roots.append((builtin_root, "builtin"))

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
            tpl["overridesBuiltin"] = (not tpl["builtin"]) and (tpl["id"] in builtin_ids)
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
        allow_script_hooks = bool(raw.get("allow_script_hooks", False))
    else:
        legacy_meta = tpl.get("_raw_legacy") if isinstance(tpl.get("_raw_legacy"), dict) else {}
        enabled = bool(legacy_meta.get("enabled", tpl.get("enabledByDefault", False)))
        backups = legacy_meta.get("backups") if isinstance(legacy_meta.get("backups"), dict) else {}
        last_hashes = legacy_meta.get("last_hashes") if isinstance(legacy_meta.get("last_hashes"), dict) else {}
        blocks = {}
        allow_script_hooks = False

    if tpl.get("untrustedImport"):
        allow_script_hooks = False

    if tpl.get("settingKey"):
        prefs = read_json_dict(paths["prefs"])
        if tpl["settingKey"] in prefs:
            enabled = bool(prefs[tpl["settingKey"]])

    return {
        "enabled": enabled,
        "backups": dict(backups),
        "last_hashes": dict(last_hashes),
        "blocks": dict(blocks),
        "allow_script_hooks": allow_script_hooks,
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

