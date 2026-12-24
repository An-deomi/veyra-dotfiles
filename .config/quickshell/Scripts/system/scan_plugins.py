#!/usr/bin/env python3
"""Read-only scanner for drop-in Veyra community extensions under ~/.local/share/veyra/."""
from __future__ import annotations

import argparse
import json
import os
import re
import sys
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

SAFE_ID_RE = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")


def resolve_data_dir(home: str | Path | None = None, data_dir: str | Path | None = None) -> Path:
    if data_dir is not None:
        return Path(data_dir).expanduser().resolve(strict=False)
    h = Path(home or os.environ.get("HOME") or Path.home()).expanduser().resolve(strict=False)
    xdg_data = os.environ.get("XDG_DATA_HOME", "").strip() if home is None else ""
    base = Path(xdg_data).expanduser() if xdg_data else (h / ".local/share")
    return (base / "veyra").resolve(strict=False)


def _safe_relative_path(folder: Path, rel_value: Any, *, must_exist: bool = True, suffix: str | None = None) -> Path | None:
    if not isinstance(rel_value, str) or not rel_value.strip():
        return None
    rel = Path(rel_value.strip())
    if rel.is_absolute():
        return None
    folder_resolved = folder.resolve(strict=False)
    candidate = (folder_resolved / rel).resolve(strict=False)
    if not candidate.is_relative_to(folder_resolved):
        return None
    if candidate.is_symlink():
        return None
    if suffix and candidate.suffix.lower() != suffix.lower():
        return None
    if must_exist and not candidate.exists():
        return None
    return candidate


def _read_manifest(path: Path, errors: list[str]) -> dict[str, Any] | None:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError) as exc:
        errors.append(f"{path}: invalid JSON ({exc})")
        return None
    if not isinstance(data, dict):
        errors.append(f"{path}: manifest root must be a JSON object")
        return None
    return data


def _scan_qml_plugins(slot_dir: Path, kind: str, errors: list[str]) -> list[dict[str, Any]]:
    if not slot_dir.is_dir():
        return []
    found: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for folder in sorted(slot_dir.iterdir()):
        if not folder.is_dir() or folder.name.startswith(".") or folder.is_symlink():
            continue
        manifest_path = folder / "manifest.json"
        if not manifest_path.is_file():
            continue
        data = _read_manifest(manifest_path, errors)
        if data is None:
            continue
        pid = str(data.get("id") or folder.name).strip()
        if not SAFE_ID_RE.fullmatch(pid):
            errors.append(f"{manifest_path}: invalid plugin id {pid!r}")
            continue
        if pid in seen_ids:
            continue
        entry_rel: Any = data.get("entry")
        if kind == "desktop" and isinstance(data.get("entryPoints"), dict):
            dw_entry = data["entryPoints"].get("desktopWidget")
            if isinstance(dw_entry, str) and dw_entry.strip():
                entry_rel = dw_entry
        entry_path = _safe_relative_path(folder, entry_rel, must_exist=True, suffix=".qml")
        if entry_path is None or not entry_path.is_file():
            errors.append(f"{manifest_path}: missing or unsafe QML entry {entry_rel!r}")
            continue
        seen_ids.add(pid)
        item: dict[str, Any] = {
            "id": pid,
            "name": str(data.get("name") or pid),
            "version": str(data.get("version") or "1.0.0"),
            "icon": str(data.get("icon") or "sparkles"),
            "description": str(data.get("description") or ""),
            "entry": str(entry_rel),
            "entryUrl": entry_path.as_uri(),
            "dir": str(folder.resolve(strict=False)),
        }
        if kind == "wing":
            side = str(data.get("defaultSide") or "right").strip().lower()
            item["defaultSide"] = side if side in {"left", "right"} else "right"
        elif kind == "desktop":
            item["entryPoints"] = {"desktopWidget": str(entry_rel)}
            raw_w = data.get("defaultWidth")
            raw_h = data.get("defaultHeight")
            width = int(raw_w) if isinstance(raw_w, (int, float)) and not isinstance(raw_w, bool) else 240
            height = int(raw_h) if isinstance(raw_h, (int, float)) and not isinstance(raw_h, bool) else 180
            item["defaultWidth"] = max(80, min(1600, width))
            item["defaultHeight"] = max(80, min(1600, height))
            item["defaultData"] = data.get("defaultData") if isinstance(data.get("defaultData"), dict) else {}
            item["author"] = str(data.get("author") or "")
        found.append(item)
    return found


def _scan_templates(root_dir: Path, errors: list[str]) -> list[dict[str, Any]]:
    candidates = [root_dir / "templates", root_dir / "custom_templates"]
    found: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for base in candidates:
        if not base.is_dir():
            continue
        for folder in sorted(base.iterdir()):
            if not folder.is_dir() or folder.name.startswith(".") or folder.is_symlink():
                continue
            manifest_path = folder / "manifest.json"
            legacy_path = folder / "template.json"
            if manifest_path.is_file():
                fmt = "manifest"
                data = _read_manifest(manifest_path, errors)
                src_path = manifest_path
            elif legacy_path.is_file():
                fmt = "legacy"
                data = _read_manifest(legacy_path, errors)
                src_path = legacy_path
            else:
                continue
            if data is None:
                continue
            tid = str(data.get("id") or folder.name).strip()
            if not SAFE_ID_RE.fullmatch(tid):
                errors.append(f"{src_path}: invalid template id {tid!r}")
                continue
            if tid in seen_ids:
                continue
            seen_ids.add(tid)
            found.append({
                "id": tid,
                "name": str(data.get("name") or tid),
                "category": str(data.get("category") or "custom"),
                "description": str(data.get("description") or data.get("origin") or ""),
                "format": fmt,
                "dir": str(folder.resolve(strict=False)),
            })
    return found


def _scan_themes(themes_dir: Path, errors: list[str]) -> list[dict[str, Any]]:
    if not themes_dir.is_dir():
        return []
    found: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for folder in sorted(themes_dir.iterdir()):
        if not folder.is_dir() or folder.name.startswith(".") or folder.is_symlink():
            continue
        manifest_path = folder / "manifest.json"
        if not manifest_path.is_file():
            continue
        data = _read_manifest(manifest_path, errors)
        if data is None:
            continue
        tid = str(data.get("id") or folder.name).strip()
        if not SAFE_ID_RE.fullmatch(tid):
            errors.append(f"{manifest_path}: invalid theme id {tid!r}")
            continue
        if tid in seen_ids:
            continue
        icons_dir_raw = data.get("iconsDir")
        icons_dir = ""
        if isinstance(icons_dir_raw, str) and icons_dir_raw.strip():
            safe_icons = _safe_relative_path(folder, icons_dir_raw, must_exist=True)
            if safe_icons is None or not safe_icons.is_dir():
                errors.append(f"{manifest_path}: invalid iconsDir {icons_dir_raw!r}")
                continue
            icons_dir = str(safe_icons)
        seen_ids.add(tid)
        mode = str(data.get("mode") or "dark").strip().lower()
        found.append({
            "id": tid,
            "name": str(data.get("name") or tid),
            "author": str(data.get("author") or ""),
            "description": str(data.get("description") or ""),
            "mode": mode if mode in {"dark", "light", "both"} else "dark",
            "palette": data.get("palette") if isinstance(data.get("palette"), dict) else {},
            "tokens": data.get("tokens") if isinstance(data.get("tokens"), dict) else {},
            "iconsDir": icons_dir,
            "dir": str(folder.resolve(strict=False)),
        })
    return found


def scan_extensions(home: str | Path | None = None, data_dir: str | Path | None = None) -> dict[str, Any]:
    root_dir = resolve_data_dir(home=home, data_dir=data_dir)
    errors: list[str] = []
    return {
        "root": str(root_dir),
        "wings": _scan_qml_plugins(root_dir / "plugins/wings", "wing", errors),
        "desktop": _scan_qml_plugins(root_dir / "plugins/desktop", "desktop", errors),
        "templates": _scan_templates(root_dir, errors),
        "themes": _scan_themes(root_dir / "themes", errors),
        "errors": errors,
    }


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--home", default=None)
    parser.add_argument("--data-dir", default=None)
    args = parser.parse_args(argv)
    payload = scan_extensions(home=args.home, data_dir=args.data_dir)
    print(json.dumps(payload, ensure_ascii=False), flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
