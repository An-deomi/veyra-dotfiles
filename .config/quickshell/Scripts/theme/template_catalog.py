#!/usr/bin/env python3
"""On-demand Community Template Catalog client for Veyra app theming.

Mirrors Scripts/system/plugin_catalog.py: zero background polling, strict
path/symlink/size hardening, atomic install/update swaps, and executable bit
preservation. Supports --local-repo / VEYRA_TEMPLATES_REPO_DIR for local testing.
"""
from __future__ import annotations

import argparse
import contextlib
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
from typing import Any, Callable, Iterator

sys.dont_write_bytecode = True

_HERE = str(Path(__file__).resolve().parent)
if _HERE not in sys.path:
    sys.path.insert(0, _HERE)

import template_engine  # noqa: E402
import template_registry  # noqa: E402
from core.io_utils import atomic_write_text, read_json_dict  # noqa: E402
from xdg_paths import cache_home, data_home  # noqa: E402

DEFAULT_REGISTRY_URL = "https://raw.githubusercontent.com/An-deomi/veyra-templates/main/registry.json"
DEFAULT_RAW_BASE_URL = "https://raw.githubusercontent.com/An-deomi/veyra-templates/main"
SAFE_ID_RE = re.compile(r"[a-z0-9][a-z0-9_-]{0,80}")
MAX_FILES_PER_TEMPLATE = 64
MAX_FILE_BYTES = 10 * 1024 * 1024
USER_AGENT = "veyra-template-catalog/1.0"
FORBIDDEN_CATALOG_KEYS = {"applyScript", "settingKey", "untrustedImport"}

Fetcher = Callable[[str, int, int], bytes]


def _home_path(home: str | Path | None = None) -> Path:
    return Path(home or os.environ.get("HOME") or Path.home()).expanduser().resolve(strict=False)


def resolve_data_dir(home: str | Path | None = None, data_dir: str | Path | None = None) -> Path:
    if data_dir is not None:
        return Path(data_dir).expanduser().resolve(strict=False)
    return (data_home(_home_path(home)) / "veyra").resolve(strict=False)


def user_templates_dir(home: str | Path | None = None, data_dir: str | Path | None = None) -> Path:
    return resolve_data_dir(home=home, data_dir=data_dir) / "templates"


def catalog_cache_path(home: str | Path | None = None) -> Path:
    return (cache_home(_home_path(home)) / "veyra" / "template_catalog_cache.json").resolve(strict=False)


def resolve_local_repo(local_repo: str | Path | None = None) -> Path | None:
    raw = str(local_repo).strip() if local_repo is not None else os.environ.get("VEYRA_TEMPLATES_REPO_DIR", "").strip()
    if not raw:
        return None
    return Path(raw).expanduser().resolve(strict=False)


@contextlib.contextmanager
def _xdg_data_context(data_dir: str | Path | None) -> Iterator[None]:
    """Align template_engine's XDG_DATA_HOME when callers pass an explicit --data-dir."""
    if data_dir is None:
        yield
        return
    resolved = Path(data_dir).expanduser().resolve(strict=False)
    if resolved.name != "veyra":
        yield
        return
    old_val = os.environ.get("XDG_DATA_HOME")
    os.environ["XDG_DATA_HOME"] = str(resolved.parent)
    try:
        yield
    finally:
        if old_val is None:
            os.environ.pop("XDG_DATA_HOME", None)
        else:
            os.environ["XDG_DATA_HOME"] = old_val


def validate_template_id(template_id: Any) -> str:
    if not isinstance(template_id, str):
        raise ValueError(f"Invalid template id: {template_id!r}")
    tid = template_id.strip()
    if not SAFE_ID_RE.fullmatch(tid):
        raise ValueError(f"Invalid template id {tid!r}; expected [a-z0-9][a-z0-9_-]{{0,80}}")
    return tid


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


def classify_template_status(local_version: str | None, remote_version: str) -> str:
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


def _read_local_repo_bytes(repo_root: Path, rel_path: str, max_bytes: int = MAX_FILE_BYTES) -> bytes:
    target = safe_join_under(repo_root, rel_path)
    if not target.is_file():
        raise FileNotFoundError(f"File missing in local repo: {target}")
    size = target.stat().st_size
    if size > max_bytes:
        raise ValueError(f"Local repo file exceeds maximum allowed size ({max_bytes} bytes): {rel_path}")
    return target.read_bytes()


def _fetch_bytes(url: str, timeout: int, max_bytes: int, fetcher: Fetcher | None) -> bytes:
    if fetcher is not None:
        return fetcher(url, timeout, max_bytes)
    return _http_get_bytes(url, timeout=timeout, max_bytes=max_bytes)


def _parse_registry_json(raw: bytes) -> dict[str, Any]:
    data = json.loads(raw.decode("utf-8"))
    if not isinstance(data, dict):
        raise ValueError("Registry JSON root must be an object")
    templates = data.get("templates")
    if not isinstance(templates, list):
        raise ValueError("Registry JSON 'templates' field must be an array")
    return data


def _save_catalog_cache(home: str | Path | None, raw: bytes) -> None:
    try:
        cache_file = catalog_cache_path(home=home)
        atomic_write_text(cache_file, raw.decode("utf-8"), mode=0o600, durable=False, skip_if_unchanged=True)
    except (OSError, UnicodeDecodeError):
        pass


def _load_catalog_cache(home: str | Path | None) -> dict[str, Any] | None:
    cache_file = catalog_cache_path(home=home)
    if cache_file.is_symlink() or not cache_file.is_file():
        return None
    try:
        return _parse_registry_json(cache_file.read_bytes())
    except (OSError, ValueError, UnicodeDecodeError):
        return None


def _load_registry(
    registry_url: str,
    timeout: int,
    *,
    home: str | Path | None = None,
    local_repo: str | Path | None = None,
    fetcher: Fetcher | None = None,
    allow_cache: bool = False,
) -> tuple[dict[str, Any], bool, bool, str]:
    repo_root = resolve_local_repo(local_repo)
    if repo_root is not None:
        if not repo_root.is_dir():
            raise ValueError(f"Local templates repository not found: {repo_root}")
        raw = _read_local_repo_bytes(repo_root, "registry.json", MAX_FILE_BYTES)
        return _parse_registry_json(raw), False, False, ""

    try:
        raw = _fetch_bytes(registry_url, timeout, MAX_FILE_BYTES, fetcher)
        reg = _parse_registry_json(raw)
        _save_catalog_cache(home, raw)
        return reg, False, False, ""
    except (OSError, urllib.error.URLError, TimeoutError, ValueError) as exc:
        if allow_cache:
            cached_reg = _load_catalog_cache(home)
            if cached_reg is not None:
                return cached_reg, True, True, f"Offline mode: showing cached catalog ({exc})"
        raise


def _encode_rel_url(path: Path) -> str:
    return "/".join(urllib.parse.quote(part, safe="") for part in path.parts)


def read_local_installed_versions(templates_root: Path) -> dict[str, str]:
    installed: dict[str, str] = {}
    if not templates_root.is_dir() or templates_root.is_symlink():
        return installed
    for folder in sorted(templates_root.iterdir()):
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
        tid = str(data.get("id") or folder.name).strip()
        if not SAFE_ID_RE.fullmatch(tid):
            continue
        installed[tid] = str(data.get("version") or "0.0.0").strip() or "0.0.0"
    return installed


def _validate_executables(raw_execs: Any, allowed_files: set[str], tid: str) -> list[str]:
    if raw_execs is None:
        return []
    if not isinstance(raw_execs, list):
        raise ValueError(f"{tid}: 'executables' must be an array")
    clean_execs: list[str] = []
    for item in raw_execs:
        rel = validate_relative_path(item).as_posix()
        if rel not in allowed_files:
            raise ValueError(f"{tid}: executable path {rel!r} is not listed in 'files'")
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
                raise ValueError(f"Symlink rejected inside template package: {p}")
        for name in filenames:
            p = base / name
            if p.is_symlink():
                raise ValueError(f"Symlink rejected inside template package: {p}")


def _validate_staged_manifest(staging_dir: Path, tid: str) -> dict[str, Any]:
    manifest_path = safe_join_under(staging_dir, "manifest.json")
    if not manifest_path.is_file():
        raise ValueError("Downloaded template is missing manifest.json")
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    if not isinstance(manifest, dict):
        raise ValueError("Downloaded manifest.json must be a JSON object")
    manifest_id = str(manifest.get("id") or tid).strip()
    if manifest_id != tid:
        raise ValueError(f"Manifest id {manifest_id!r} does not match catalog id {tid!r}")
    for forbidden in FORBIDDEN_CATALOG_KEYS:
        if forbidden in manifest:
            raise ValueError(f"Catalog template manifest contains forbidden key {forbidden!r}")

    outputs = manifest.get("outputs")
    if not isinstance(outputs, list) or not outputs:
        raise ValueError("Downloaded template manifest must declare a non-empty 'outputs' array")
    for idx, out in enumerate(outputs):
        if not isinstance(out, dict):
            raise ValueError(f"Invalid outputs[{idx}] entry in manifest.json")
        src = out.get("source")
        if isinstance(src, str):
            src_path = safe_join_under(staging_dir, src)
            if not src_path.is_file():
                raise ValueError(f"Template output source missing: {src!r}")
        elif isinstance(src, dict) and src:
            for mode_key, rel_src in src.items():
                src_path = safe_join_under(staging_dir, rel_src)
                if not src_path.is_file():
                    raise ValueError(f"Template output source ({mode_key}) missing: {rel_src!r}")
        else:
            raise ValueError(f"Invalid outputs[{idx}].source in manifest.json")

    hooks = manifest.get("hooks")
    if isinstance(hooks, dict):
        for phase in template_registry.HOOK_PHASES:
            entries = hooks.get(phase)
            if not isinstance(entries, list):
                continue
            for item in entries:
                if isinstance(item, dict) and str(item.get("type") or "").strip() == "script":
                    script_rel = item.get("path")
                    script_path = safe_join_under(staging_dir, script_rel)
                    if not script_path.is_file() or not os.access(script_path, os.X_OK):
                        raise ValueError(f"Template hook script missing or not executable: {script_rel!r}")
    return manifest


def _find_registry_entry(reg: dict[str, Any], tid: str) -> dict[str, Any]:
    for entry in reg["templates"]:
        if not isinstance(entry, dict):
            continue
        if str(entry.get("id") or "").strip() == tid:
            return entry
    raise ValueError(f"Template {tid!r} not found in catalog")


def _read_script_hooks_allowed(home: str | Path | None, tid: str) -> bool:
    paths = template_registry._paths_for_home(home)
    state_raw = read_json_dict(paths["template_state"] / f"{tid}.json")
    return bool(state_raw.get("allow_script_hooks", False))


def cmd_list(
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
    registry_url: str = DEFAULT_REGISTRY_URL,
    local_repo: str | Path | None = None,
    timeout: int = 8,
    fetcher: Fetcher | None = None,
) -> dict[str, Any]:
    reg, cached, offline, offline_warning = _load_registry(
        registry_url,
        timeout,
        home=home,
        local_repo=local_repo,
        fetcher=fetcher,
        allow_cache=True,
    )
    templates_root = user_templates_dir(home=home, data_dir=data_dir)
    local_versions = read_local_installed_versions(templates_root)
    builtin_ids = {t["id"] for t in template_registry.discover_templates(home=home, only_source="builtin")}

    items: list[dict[str, Any]] = []
    warnings: list[str] = []
    if offline_warning:
        warnings.append(offline_warning)

    for entry in reg["templates"]:
        if not isinstance(entry, dict):
            warnings.append("Skipped non-object entry in registry")
            continue
        try:
            tid = validate_template_id(entry.get("id"))
            rel_path = validate_relative_path(entry.get("path"))
            raw_files = entry.get("files")
            if not isinstance(raw_files, list) or not raw_files:
                raise ValueError(f"{tid}: missing 'files' list")
            clean_files = [validate_relative_path(f).as_posix() for f in raw_files]
            clean_execs = _validate_executables(entry.get("executables"), set(clean_files), tid)
        except ValueError as exc:
            warnings.append(str(exc))
            continue

        remote_version = str(entry.get("version") or "1.0.0").strip() or "1.0.0"
        installed_version = local_versions.get(tid)
        status = classify_template_status(installed_version, remote_version)
        req_spec = template_registry._normalize_requires(entry.get("requires"))
        app_detected = bool(template_registry.evaluate_requires(req_spec, home=home)["installed"])
        has_script_hooks = bool(entry.get("hasScriptHooks", False))
        script_allowed = _read_script_hooks_allowed(home, tid) if (installed_version is not None and has_script_hooks) else False

        items.append({
            "id": tid,
            "name": str(entry.get("name") or tid),
            "version": remote_version,
            "installedVersion": installed_version or "",
            "installed": installed_version is not None,
            "updateAvailable": status == "update-available",
            "status": status,
            "author": str(entry.get("author") or ""),
            "category": str(entry.get("category") or "misc"),
            "description": str(entry.get("description") or ""),
            "icon": str(entry.get("icon") or "pixel-palette"),
            "requires": req_spec,
            "appDetected": app_detected,
            "hasScriptHooks": has_script_hooks,
            "scriptHooksAllowed": script_allowed,
            "overridesBuiltin": tid in builtin_ids,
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
        "cached": cached,
        "offline": offline,
        "warning": offline_warning,
        "templates": items,
        "warnings": warnings,
        "error": "",
    }


def cmd_install(
    template_id: str,
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
    registry_url: str = DEFAULT_REGISTRY_URL,
    raw_base_url: str | None = None,
    local_repo: str | Path | None = None,
    timeout: int = 8,
    fetcher: Fetcher | None = None,
    action: str = "install",
) -> dict[str, Any]:
    tid = validate_template_id(template_id)
    repo_root = resolve_local_repo(local_repo)
    reg, _cached, _offline, _warn = _load_registry(
        registry_url,
        timeout,
        home=home,
        local_repo=repo_root,
        fetcher=fetcher,
        allow_cache=False,
    )
    entry = _find_registry_entry(reg, tid)

    catalog_path = validate_relative_path(entry.get("path"))
    raw_files = entry.get("files")
    if not isinstance(raw_files, list) or not raw_files:
        raise ValueError(f"Catalog entry {tid!r} has no files listed")
    if len(raw_files) > MAX_FILES_PER_TEMPLATE:
        raise ValueError(f"Catalog entry {tid!r} exceeds maximum file count ({MAX_FILES_PER_TEMPLATE})")
    clean_files = [validate_relative_path(f) for f in raw_files]
    clean_file_set = {f.as_posix() for f in clean_files}
    if "manifest.json" not in clean_file_set:
        raise ValueError(f"Catalog entry {tid!r} must include manifest.json")
    declared_execs = set(_validate_executables(entry.get("executables"), clean_file_set, tid))

    raw_base = (raw_base_url or registry_url.rsplit("/", 1)[0]).rstrip("/")
    encoded_catalog_path = _encode_rel_url(catalog_path)

    templates_root = user_templates_dir(home=home, data_dir=data_dir)
    if templates_root.is_symlink():
        raise ValueError(f"Templates directory must not be a symlink: {templates_root}")
    templates_root.mkdir(parents=True, exist_ok=True)
    templates_root_resolved = templates_root.resolve(strict=True)

    dest_dir = templates_root_resolved / tid
    if dest_dir.is_symlink():
        raise ValueError(f"Refusing to replace symlinked template path: {dest_dir}")

    staging_dir = Path(tempfile.mkdtemp(prefix=f".tmp-install-{tid}-", dir=templates_root_resolved))
    try:
        for rel_file in clean_files:
            rel_posix = rel_file.as_posix()
            target_file = safe_join_under(staging_dir, rel_posix)
            if repo_root is not None:
                local_rel = f"{catalog_path.as_posix()}/{rel_posix}"
                content = _read_local_repo_bytes(repo_root, local_rel, MAX_FILE_BYTES)
            else:
                url = f"{raw_base}/{encoded_catalog_path}/{_encode_rel_url(rel_file)}"
                content = _fetch_bytes(url, timeout, MAX_FILE_BYTES, fetcher)
                if len(content) > MAX_FILE_BYTES:
                    raise ValueError(f"Downloaded file exceeds maximum allowed size ({MAX_FILE_BYTES} bytes): {url}")
            target_file.parent.mkdir(parents=True, exist_ok=True)
            safe_join_under(staging_dir, rel_posix)
            target_file.write_bytes(content)
            os.chmod(target_file, 0o755 if _should_mark_executable(rel_posix, content, declared_execs) else 0o644)

        _assert_no_symlinks(staging_dir)
        manifest = _validate_staged_manifest(staging_dir, tid)

        if not dest_dir.exists():
            os.rename(staging_dir, dest_dir)
        else:
            if not dest_dir.is_dir():
                raise ValueError(f"Existing destination is not a directory: {dest_dir}")
            backup_dir = templates_root_resolved / f".tmp-backup-{tid}-{os.getpid()}-{secrets.token_hex(4)}"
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

    post_install_note = ""
    try:
        with _xdg_data_context(data_dir):
            post_install_note = template_engine.run_hook(tid, "postInstall", home=home)
    except Exception as exc:
        post_install_note = f"postInstall hook warning: {exc}"

    return {
        "ok": True,
        "action": action,
        "id": tid,
        "version": str(entry.get("version") or manifest.get("version") or "1.0.0"),
        "dir": str(dest_dir),
        "files": len(clean_files),
        "postInstall": post_install_note,
    }


def cmd_update(
    template_id: str,
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
    registry_url: str = DEFAULT_REGISTRY_URL,
    raw_base_url: str | None = None,
    local_repo: str | Path | None = None,
    timeout: int = 8,
    fetcher: Fetcher | None = None,
) -> dict[str, Any]:
    return cmd_install(
        template_id,
        data_dir=data_dir,
        home=home,
        registry_url=registry_url,
        raw_base_url=raw_base_url,
        local_repo=local_repo,
        timeout=timeout,
        fetcher=fetcher,
        action="update",
    )


def cmd_uninstall(
    template_id: str,
    *,
    data_dir: str | Path | None = None,
    home: str | Path | None = None,
) -> dict[str, Any]:
    tid = validate_template_id(template_id)
    templates_root = user_templates_dir(home=home, data_dir=data_dir)
    if templates_root.is_symlink():
        raise ValueError(f"Templates directory must not be a symlink: {templates_root}")
    templates_root_resolved = templates_root.resolve(strict=False)
    target = templates_root_resolved / tid
    if target.is_symlink():
        raise ValueError(f"Refusing to uninstall symlinked path: {target}")
    target_resolved = target.resolve(strict=False)
    if target.parent != templates_root_resolved or not target_resolved.is_relative_to(templates_root_resolved) or target_resolved == templates_root_resolved:
        raise ValueError(f"Refusing to remove unsafe target path: {target}")
    if not target.exists():
        return {"ok": True, "id": tid, "removed": False, "restored": False, "restoreNote": ""}
    if not target.is_dir():
        raise ValueError(f"Target path is not a directory: {target}")

    restore_note = ""
    restored = False
    with _xdg_data_context(data_dir):
        try:
            restore_note = template_engine.restore_template(tid, home=home)
            restored = True
        except Exception as exc:
            restore_note = f"restore warning: {exc}"

    shutil.rmtree(target)
    return {
        "ok": True,
        "id": tid,
        "removed": True,
        "restored": restored,
        "restoreNote": restore_note,
    }


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--home", default=None)
    parser.add_argument("--data-dir", default=None)
    parser.add_argument("--registry-url", default=DEFAULT_REGISTRY_URL)
    parser.add_argument("--raw-base-url", default=None)
    parser.add_argument("--local-repo", default=None)
    parser.add_argument("--timeout", type=int, default=8)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("list", help="List registry.json templates merged with local status and app detection")
    p_install = sub.add_parser("install", help="Validate, download, and atomically install a template")
    p_install.add_argument("template_id")
    p_update = sub.add_parser("update", help="Atomically update an installed template while preserving state")
    p_update.add_argument("template_id")
    p_uninstall = sub.add_parser("uninstall", help="Restore backups, run undo hooks, and remove a template")
    p_uninstall.add_argument("template_id")
    return parser


def main(argv: list[str] | None = None) -> int:
    parser = build_parser()
    args = parser.parse_args(argv)
    try:
        if args.command == "list":
            result = cmd_list(
                data_dir=args.data_dir,
                home=args.home,
                registry_url=args.registry_url,
                local_repo=args.local_repo,
                timeout=max(1, args.timeout),
            )
        elif args.command == "install":
            result = cmd_install(
                args.template_id,
                data_dir=args.data_dir,
                home=args.home,
                registry_url=args.registry_url,
                raw_base_url=args.raw_base_url,
                local_repo=args.local_repo,
                timeout=max(1, args.timeout),
            )
        elif args.command == "update":
            result = cmd_update(
                args.template_id,
                data_dir=args.data_dir,
                home=args.home,
                registry_url=args.registry_url,
                raw_base_url=args.raw_base_url,
                local_repo=args.local_repo,
                timeout=max(1, args.timeout),
            )
        elif args.command == "uninstall":
            result = cmd_uninstall(
                args.template_id,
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
