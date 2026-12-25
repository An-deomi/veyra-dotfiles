#!/usr/bin/env python3
"""On-demand Community Plugin Catalog client for Veyra desktop widgets.

No background polling: intended to be invoked only on explicit user action
(fetch / install / uninstall) from Settings Studio or the CLI.
"""
from __future__ import annotations

import argparse
import json
import os
import re
import secrets
import shutil
import sys
import tempfile
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable

sys.dont_write_bytecode = True

DEFAULT_REGISTRY_URL = "https://raw.githubusercontent.com/An-deomi/veyra-plugins/main/registry.json"
DEFAULT_RAW_BASE_URL = "https://raw.githubusercontent.com/An-deomi/veyra-plugins/main"
SAFE_ID_RE = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")
MAX_FILES_PER_PLUGIN = 64
MAX_FILE_BYTES = 10 * 1024 * 1024
USER_AGENT = "veyra-plugin-catalog/1.0"

Fetcher = Callable[[str, int, int], bytes]


def resolve_data_dir(home: str | Path | None = None, data_dir: str | Path | None = None) -> Path:
    if data_dir is not None:
        return Path(data_dir).expanduser().resolve(strict=False)
    h = Path(home or os.environ.get("HOME") or Path.home()).expanduser().resolve(strict=False)
    xdg_data = os.environ.get("XDG_DATA_HOME", "").strip() if home is None else ""
    base = Path(xdg_data).expanduser() if xdg_data else (h / ".local/share")
    return (base / "veyra").resolve(strict=False)


def desktop_plugins_dir(home: str | Path | None = None, data_dir: str | Path | None = None) -> Path:
    return resolve_data_dir(home=home, data_dir=data_dir) / "plugins" / "desktop"


def validate_plugin_id(plugin_id: Any) -> str:
    if not isinstance(plugin_id, str):
        raise ValueError(f"Invalid plugin id: {plugin_id!r}")
    pid = plugin_id.strip()
    if not SAFE_ID_RE.fullmatch(pid):
        raise ValueError(f"Invalid plugin id {pid!r}; expected [a-z0-9][a-z0-9_-]{{0,80}}")
    return pid


def validate_relative_path(rel_value: Any) -> Path:
    if not isinstance(rel_value, str) or not rel_value:
        raise ValueError(f"Invalid relative path: {rel_value!r}")
    if "\x00" in rel_value or "\\" in rel_value or rel_value.startswith("/"):
        raise ValueError(f"Unsafe path rejected: {rel_value!r}")
    parts = rel_value.split("/")
    if ":" in parts[0]:
        raise ValueError(f"Unsafe path rejected (drive prefix): {rel_value!r}")
    for part in parts:
        if part in ("", ".", ".."):
            raise ValueError(f"Unsafe path segment rejected in: {rel_value!r}")
    return Path(*parts)


def safe_join_under(base_dir: Path, rel_path: Any) -> Path:
    rel = validate_relative_path(rel_path)
    base_resolved = base_dir.resolve(strict=False)
    cur = base_resolved
    for part in rel.parts:
        cur = cur / part
        if cur.is_symlink():
            raise ValueError(f"Symlink rejected in path: {rel_path!r}")
    candidate = (base_resolved / rel).resolve(strict=False)
    if not candidate.is_relative_to(base_resolved) or candidate == base_resolved:
        raise ValueError(f"Path escapes target directory: {rel_path!r}")
    if candidate.is_symlink():
        raise ValueError(f"Symlink rejected in path: {rel_path!r}")
    return candidate


def parse_version(version_str: Any) -> tuple[tuple[int, ...], str]:
    raw = str(version_str or "").strip()
    if raw.startswith(("v", "V")):
        raw = raw[1:]
    raw = raw.split("+", 1)[0]
    if "-" in raw:
        core, prerelease = raw.split("-", 1)
    else:
        core, prerelease = raw, ""
    segments: list[int] = []
    for part in core.split("."):
        if not part:
            continue
        match = re.match(r"(\d+)", part)
        if not match:
            segments = [0]
            break
        segments.append(int(match.group(1)))
    if not segments:
        segments = [0]
    return tuple(segments), prerelease.strip().lower()


def compare_versions(local_version: Any, remote_version: Any) -> int:
    local_nums, local_pre = parse_version(local_version)
    remote_nums, remote_pre = parse_version(remote_version)
    max_len = max(len(local_nums), len(remote_nums))
    l_pad = local_nums + (0,) * (max_len - len(local_nums))
    r_pad = remote_nums + (0,) * (max_len - len(remote_nums))
    if l_pad < r_pad:
        return -1
    if l_pad > r_pad:
        return 1
    if local_pre == remote_pre:
        return 0
    if local_pre == "":
        return 1
    if remote_pre == "":
        return -1
    return -1 if local_pre < remote_pre else 1


def classify_plugin_status(local_version: str | None, remote_version: str) -> str:
    if local_version is None:
        return "available"
    if compare_versions(local_version, remote_version) < 0:
        return "update-available"
    return "installed"


def _http_get_bytes(url: str, timeout: int = 8, max_bytes: int = MAX_FILE_BYTES) -> bytes:
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme.lower() != "https":
        raise ValueError(f"Only https:// URLs are permitted, got {url!r}")
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    with urllib.request.urlopen(req, timeout=timeout) as resp:
        data = resp.read(max_bytes + 1)
    if len(data) > max_bytes:
        raise ValueError(f"Downloaded file exceeds maximum allowed size ({max_bytes} bytes): {url}")
    return data


def _fetch_bytes(url: str, timeout: int, max_bytes: int, fetcher: Fetcher | None) -> bytes:
    if fetcher is not None:
        return fetcher(url, timeout, max_bytes)
    return _http_get_bytes(url, timeout=timeout, max_bytes=max_bytes)


def _fetch_registry(registry_url: str, timeout: int, fetcher: Fetcher | None) -> dict[str, Any]:
    raw = _fetch_bytes(registry_url, timeout, MAX_FILE_BYTES, fetcher)
    data = json.loads(raw.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("Registry JSON root must be an object")
    plugins = data.get("plugins")
    if not isinstance(plugins, list):
        raise ValueError("Registry JSON 'plugins' field must be an array")
    return data


def _encode_rel_url(path: Path) -> str:
    return "/".join(urllib.parse.quote(part, safe="") for part in path.parts)


def read_local_installed_versions(plugins_root: Path) -> dict[str, str]:
    installed: dict[str, str] = {}
    if not plugins_root.is_dir() or plugins_root.is_symlink():
        return installed
    for folder in sorted(plugins_root.iterdir()):
        if not folder.is_dir() or folder.name.startswith(".") or folder.is_symlink():
            continue
        manifest_path = folder / "manifest.json"
        if manifest_path.is_symlink() or not manifest_path.is_file():
            continue
        try:
            data = json.loads(manifest_path.read_text(encoding="utf-8"))
        except (OSError, ValueError):
            continue
        if not isinstance(data, dict):
            continue
        pid = str(data.get("id") or folder.name).strip()
        if not SAFE_ID_RE.fullmatch(pid):
            continue
        installed[pid] = str(data.get("version") or "0.0.0").strip() or "0.0.0"
    return installed


def _validate_executables(raw_execs: Any, allowed_files: set[str], pid: str) -> list[str]:
    if raw_execs is None:
        return []
    if not isinstance(raw_execs, list):
        raise ValueError(f"{pid}: 'executables' must be an array")
    clean_execs: list[str] = []
    for item in raw_execs:
        rel = validate_relative_path(item).as_posix()
        if rel not in allowed_files:
            raise ValueError(f"{pid}: executable path {rel!r} is not listed in 'files'")
        clean_execs.append(rel)
    return clean_execs


def _should_mark_executable(rel_posix: str, content: bytes, declared_execs: set[str]) -> bool:
    return rel_posix in declared_execs or content.startswith(b"\x7fELF") or content.startswith(b"#!")


def _assert_no_symlinks(root_dir: Path) -> None:
    for dirpath, dirnames, filenames in os.walk(root_dir, followlinks=False):
        base = Path(dirpath)
        for name in dirnames:
            p = base / name
            if p.is_symlink():
                raise ValueError(f"Symlink rejected inside plugin package: {p}")
        for name in filenames:
            p = base / name
            if p.is_symlink():
                raise ValueError(f"Symlink rejected inside plugin package: {p}")


def cmd_fetch(
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
    registry_url: str = DEFAULT_REGISTRY_URL,
    timeout: int = 8,
    fetcher: Fetcher | None = None,
) -> dict[str, Any]:
    reg = _fetch_registry(registry_url, timeout, fetcher)
    plugins_root = desktop_plugins_dir(home=home, data_dir=data_dir)
    local_versions = read_local_installed_versions(plugins_root)
    items: list[dict[str, Any]] = []
    warnings: list[str] = []

    for entry in reg["plugins"]:
        if not isinstance(entry, dict):
            warnings.append("Skipped non-object entry in registry")
            continue
        kind = str(entry.get("kind") or "desktop").strip().lower()
        if kind not in ("desktop", ""):
            continue
        try:
            pid = validate_plugin_id(entry.get("id"))
            rel_path = validate_relative_path(entry.get("path"))
            raw_files = entry.get("files")
            if not isinstance(raw_files, list) or not raw_files:
                raise ValueError(f"{pid}: missing 'files' list")
            clean_files = [validate_relative_path(f).as_posix() for f in raw_files]
            clean_execs = _validate_executables(entry.get("executables"), set(clean_files), pid)
        except ValueError as exc:
            warnings.append(str(exc))
            continue

        remote_version = str(entry.get("version") or "1.0.0").strip() or "1.0.0"
        installed_version = local_versions.get(pid)
        status = classify_plugin_status(installed_version, remote_version)
        items.append({
            "id": pid,
            "kind": "desktop",
            "name": str(entry.get("name") or pid),
            "version": remote_version,
            "installedVersion": installed_version or "",
            "status": status,
            "author": str(entry.get("author") or ""),
            "description": str(entry.get("description") or ""),
            "icon": str(entry.get("icon") or "pixel-layers"),
            "path": rel_path.as_posix(),
            "files": clean_files,
            "executables": clean_execs,
        })

    raw_schema = reg.get("schemaVersion")
    schema_version = int(raw_schema) if isinstance(raw_schema, int) and not isinstance(raw_schema, bool) else 1
    return {
        "ok": True,
        "repo": str(reg.get("repo") or ""),
        "schemaVersion": schema_version,
        "plugins": items,
        "warnings": warnings,
        "error": "",
    }


def _find_registry_entry(reg: dict[str, Any], pid: str) -> dict[str, Any]:
    for entry in reg["plugins"]:
        if not isinstance(entry, dict):
            continue
        kind = str(entry.get("kind") or "desktop").strip().lower()
        if kind not in ("desktop", ""):
            continue
        if str(entry.get("id") or "").strip() == pid:
            return entry
    raise ValueError(f"Plugin {pid!r} not found in catalog")


def _validate_staged_manifest(staging_dir: Path, pid: str) -> dict[str, Any]:
    manifest_path = safe_join_under(staging_dir, "manifest.json")
    if not manifest_path.is_file():
        raise ValueError("Downloaded plugin is missing manifest.json")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("Downloaded manifest.json must be a JSON object")
    manifest_id = str(manifest.get("id") or pid).strip()
    if manifest_id != pid:
        raise ValueError(f"Manifest id {manifest_id!r} does not match catalog id {pid!r}")

    entry_rel: Any = manifest.get("entry")
    if isinstance(manifest.get("entryPoints"), dict):
        dw_entry = manifest["entryPoints"].get("desktopWidget")
        if isinstance(dw_entry, str) and dw_entry.strip():
            entry_rel = dw_entry
    entry_path = safe_join_under(staging_dir, entry_rel)
    if entry_path.suffix.lower() != ".qml" or not entry_path.is_file():
        raise ValueError(f"Downloaded plugin QML entry is missing or unsafe: {entry_rel!r}")
    return manifest


def cmd_install(
    plugin_id: str,
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
    registry_url: str = DEFAULT_REGISTRY_URL,
    raw_base_url: str | None = None,
    timeout: int = 8,
    fetcher: Fetcher | None = None,
) -> dict[str, Any]:
    pid = validate_plugin_id(plugin_id)
    reg = _fetch_registry(registry_url, timeout, fetcher)
    entry = _find_registry_entry(reg, pid)

    catalog_path = validate_relative_path(entry.get("path"))
    raw_files = entry.get("files")
    if not isinstance(raw_files, list) or not raw_files:
        raise ValueError(f"Catalog entry {pid!r} has no files listed")
    if len(raw_files) > MAX_FILES_PER_PLUGIN:
        raise ValueError(f"Catalog entry {pid!r} exceeds maximum file count ({MAX_FILES_PER_PLUGIN})")
    clean_files = [validate_relative_path(f) for f in raw_files]
    clean_file_set = {f.as_posix() for f in clean_files}
    if "manifest.json" not in clean_file_set:
        raise ValueError(f"Catalog entry {pid!r} must include manifest.json")
    declared_execs = set(_validate_executables(entry.get("executables"), clean_file_set, pid))

    raw_base = (raw_base_url or registry_url.rsplit("/", 1)[0]).rstrip("/")
    encoded_catalog_path = _encode_rel_url(catalog_path)

    plugins_root = desktop_plugins_dir(home=home, data_dir=data_dir)
    if plugins_root.is_symlink():
        raise ValueError(f"Plugins directory must not be a symlink: {plugins_root}")
    plugins_root.mkdir(parents=True, exist_ok=True)
    plugins_root_resolved = plugins_root.resolve(strict=True)

    dest_dir = plugins_root_resolved / pid
    if dest_dir.is_symlink():
        raise ValueError(f"Refusing to replace symlinked plugin path: {dest_dir}")

    staging_dir = Path(tempfile.mkdtemp(prefix=f".tmp-install-{pid}-", dir=plugins_root_resolved))
    try:
        for rel_file in clean_files:
            rel_posix = rel_file.as_posix()
            target_file = safe_join_under(staging_dir, rel_posix)
            url = f"{raw_base}/{encoded_catalog_path}/{_encode_rel_url(rel_file)}"
            content = _fetch_bytes(url, timeout, MAX_FILE_BYTES, fetcher)
            if len(content) > MAX_FILE_BYTES:
                raise ValueError(f"Downloaded file exceeds maximum allowed size ({MAX_FILE_BYTES} bytes): {url}")
            # Ensure every parent directory below staging_dir exists and is not a symlink.
            parent = target_file.parent
            parent.mkdir(parents=True, exist_ok=True)
            safe_join_under(staging_dir, rel_posix)
            target_file.write_bytes(content)
            os.chmod(target_file, 0o755 if _should_mark_executable(rel_posix, content, declared_execs) else 0o644)

        _assert_no_symlinks(staging_dir)
        manifest = _validate_staged_manifest(staging_dir, pid)

        if not dest_dir.exists():
            os.rename(staging_dir, dest_dir)
        else:
            if not dest_dir.is_dir():
                raise ValueError(f"Existing destination is not a directory: {dest_dir}")
            backup_dir = plugins_root_resolved / f".tmp-backup-{pid}-{os.getpid()}-{secrets.token_hex(4)}"
            os.rename(dest_dir, backup_dir)
            try:
                os.rename(staging_dir, dest_dir)
            except Exception:
                if backup_dir.exists() and not dest_dir.exists():
                    os.rename(backup_dir, dest_dir)
                raise
            shutil.rmtree(backup_dir, ignore_errors=True)
    finally:
        if staging_dir.exists():
            shutil.rmtree(staging_dir, ignore_errors=True)

    return {
        "ok": True,
        "id": pid,
        "version": str(entry.get("version") or manifest.get("version") or "1.0.0"),
        "dir": str(dest_dir),
        "files": len(clean_files),
    }


def cmd_uninstall(
    plugin_id: str,
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
) -> dict[str, Any]:
    pid = validate_plugin_id(plugin_id)
    plugins_root = desktop_plugins_dir(home=home, data_dir=data_dir)
    if plugins_root.is_symlink():
        raise ValueError(f"Plugins directory must not be a symlink: {plugins_root}")
    plugins_root_resolved = plugins_root.resolve(strict=False)
    target = plugins_root_resolved / pid
    if target.is_symlink():
        raise ValueError(f"Refusing to uninstall symlinked path: {target}")
    target_resolved = target.resolve(strict=False)
    if target.parent != plugins_root_resolved or not target_resolved.is_relative_to(plugins_root_resolved) or target_resolved == plugins_root_resolved:
        raise ValueError(f"Refusing to remove unsafe target path: {target}")
    if not target.exists():
        return {"ok": True, "id": pid, "removed": False}
    if not target.is_dir():
        raise ValueError(f"Target path is not a directory: {target}")
    shutil.rmtree(target)
    return {"ok": True, "id": pid, "removed": True}


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--home", default=None)
    parser.add_argument("--data-dir", default=None)
    parser.add_argument("--registry-url", default=DEFAULT_REGISTRY_URL)
    parser.add_argument("--raw-base-url", default=None)
    parser.add_argument("--timeout", type=int, default=8)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("fetch", help="Fetch registry.json and compare against local installed plugins")
    p_install = sub.add_parser("install", help="Validate, download, and atomically install a plugin")
    p_install.add_argument("plugin_id")
    p_uninstall = sub.add_parser("uninstall", help="Safely remove an installed desktop plugin")
    p_uninstall.add_argument("plugin_id")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        if args.command == "fetch":
            result = cmd_fetch(
                data_dir=args.data_dir,
                home=args.home,
                registry_url=args.registry_url,
                timeout=max(1, args.timeout),
            )
        elif args.command == "install":
            result = cmd_install(
                args.plugin_id,
                data_dir=args.data_dir,
                home=args.home,
                registry_url=args.registry_url,
                raw_base_url=args.raw_base_url,
                timeout=max(1, args.timeout),
            )
        elif args.command == "uninstall":
            result = cmd_uninstall(
                args.plugin_id,
                data_dir=args.data_dir,
                home=args.home,
            )
        else:
            raise ValueError(f"Unknown command: {args.command}")
        print(json.dumps(result, ensure_ascii=False), flush=True)
        return 0
    except (ValueError, OSError, urllib.error.URLError, json.JSONDecodeError) as exc:
        print(json.dumps({"ok": False, "error": str(exc)}, ensure_ascii=False), flush=True)
        print(str(exc), file=sys.stderr, flush=True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
