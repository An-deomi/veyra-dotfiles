"""Safe GitHub and local importer helpers for user/community app templates."""
from __future__ import annotations

import json
import re
import shutil
import tempfile
import tomllib
import urllib.parse
from pathlib import Path, PurePosixPath
from typing import Any

MAX_DOWNLOAD = 40 * 1024 * 1024
MAX_TOTAL_FILES = 300
MAX_SINGLE_FILE = 8 * 1024 * 1024
SAFE_ID_RE = re.compile(r"[^a-z0-9]+")


class TemplateError(Exception):
    pass


def slugify(value: str) -> str:
    value = SAFE_ID_RE.sub("-", value.lower()).strip("-")
    return value[:60] or "custom-template"


def safe_copy_tree(source: Path, destination: Path) -> None:
    source = source.resolve(strict=True)
    count = 0
    total = 0
    for item in source.rglob("*"):
        rel = item.relative_to(source)
        if any(part in {".git", "__pycache__", ".venv", "node_modules"} for part in rel.parts):
            continue
        if item.is_symlink() or not item.is_file():
            continue
        size = item.stat().st_size
        if size > MAX_SINGLE_FILE:
            raise TemplateError(f"Refusing large template file: {rel} ({size} bytes).")
        total += size
        count += 1
        if count > MAX_TOTAL_FILES or total > MAX_DOWNLOAD:
            raise TemplateError("Template folder is too large (file or total-size limit reached).")
        target = destination / rel
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(item, target)
    if count == 0:
        raise TemplateError("The selected folder contains no regular template files.")


def _validate_https_url(url: str) -> None:
    parsed = urllib.parse.urlparse(url)
    if parsed.scheme.lower() != "https" or not parsed.netloc:
        raise TemplateError(f"Only https:// URLs are allowed (got {parsed.scheme or 'missing scheme'}).")


def fetch_bytes(url: str, max_bytes: int = MAX_DOWNLOAD) -> bytes:
    import urllib.error
    import urllib.request

    _validate_https_url(url)

    class _HttpsOnlyRedirectHandler(urllib.request.HTTPRedirectHandler):
        def redirect_request(self, req, fp, code, msg, headers, newurl):
            _validate_https_url(newurl)
            return super().redirect_request(req, fp, code, msg, headers, newurl)

    req = urllib.request.Request(url, headers={"User-Agent": "Veyra-Template-Importer/1.0"})
    opener = urllib.request.build_opener(_HttpsOnlyRedirectHandler())
    try:
        with opener.open(req, timeout=25) as response:
            _validate_https_url(response.geturl())
            data = response.read(max_bytes + 1)
    except (OSError, urllib.error.URLError, urllib.error.HTTPError) as exc:
        raise TemplateError(f"Download failed: {exc}") from exc
    if len(data) > max_bytes:
        raise TemplateError("Download is larger than the allowed size limit.")
    return data


def github_url_info(url: str) -> tuple[str, str, str, str] | None:
    parsed = urllib.parse.urlparse(url)
    host = (parsed.hostname or "").lower()
    parts = [urllib.parse.unquote(p) for p in parsed.path.strip("/").split("/") if p]
    if host == "github.com" and len(parts) >= 5 and parts[2] in {"tree", "blob"}:
        owner, repo, kind, branch = parts[:4]
        rel = "/".join(parts[4:])
        return owner, repo, branch, (kind + ":" + rel)
    if host == "raw.githubusercontent.com" and len(parts) >= 4:
        owner, repo, branch = parts[:3]
        rel = "/".join(parts[3:])
        return owner, repo, branch, "raw:" + rel
    return None


def create_official_builtin_manifest(owner: str, repo: str, branch: str, rel_folder: str, destination: Path) -> None:
    """Adapt a static template from Noctalia's built-in catalog without running hooks."""
    parts = PurePosixPath(rel_folder).parts
    if owner.lower() != "noctalia-dev" or repo.lower() != "noctalia":
        return
    if len(parts) != 3 or parts[:2] != ("assets", "templates"):
        return
    template_id = parts[2]
    if not re.fullmatch(r"[a-z0-9][a-z0-9-]{0,80}", template_id):
        return
    if (destination / "template.toml").is_file():
        return

    catalog_url = (
        f"https://raw.githubusercontent.com/{owner}/{repo}/"
        f"{urllib.parse.quote(branch, safe='')}/assets/templates/builtin.toml"
    )
    try:
        catalog_text = fetch_bytes(catalog_url, 2 * 1024 * 1024).decode("utf-8")
        catalog_data = tomllib.loads(catalog_text)
    except (UnicodeDecodeError, tomllib.TOMLDecodeError) as exc:
        raise TemplateError(f"Could not read Noctalia's built-in template catalog: {exc}") from exc

    catalog = catalog_data.get("catalog", {}).get(template_id)
    config = catalog_data.get("templates", {}).get(template_id)
    if not isinstance(catalog, dict) or not isinstance(config, dict):
        return

    if config.get("input_path_dynamic") or config.get("output_path_dynamic"):
        raise TemplateError(
            f"Noctalia's built-in '{template_id}' template uses a dynamic command-based path, "
            "which Veyra intentionally will not execute."
        )
    input_path = config.get("input_path")
    output_path = config.get("output_path")
    if not isinstance(input_path, str) or not input_path.strip() or not output_path:
        return

    root_input_parts = PurePosixPath(input_path).parts
    if ".." in root_input_parts or not root_input_parts or root_input_parts[:1] != (template_id,):
        raise TemplateError("The official template input is outside the selected template folder.")
    local_input = PurePosixPath(*root_input_parts[1:])
    if not local_input.parts or local_input.is_absolute() or ".." in local_input.parts:
        raise TemplateError("The official template has an unsafe input path.")
    if not (destination / local_input).is_file():
        raise TemplateError(f"Official template input file was not found in the selected folder: {local_input}")

    if isinstance(output_path, list):
        if not all(isinstance(item, str) and item.strip() for item in output_path):
            raise TemplateError("The official template has an invalid output_path list.")
        output_literal = json.dumps(output_path, ensure_ascii=False)
    elif isinstance(output_path, str) and output_path.strip():
        output_literal = json.dumps(output_path, ensure_ascii=False)
    else:
        raise TemplateError("The official template's output_path is missing or unsupported.")

    display_name = str(catalog.get("name") or template_id)
    category = str(catalog.get("category") or "misc")
    manifest = (
        f"[catalog.{template_id}]\n"
        f"name = {json.dumps(display_name, ensure_ascii=False)}\n"
        f"category = {json.dumps(category, ensure_ascii=False)}\n\n"
        f"[templates.{template_id}]\n"
        f"input_path = {json.dumps(local_input.as_posix(), ensure_ascii=False)}\n"
        f"output_path = {output_literal}\n"
    )
    (destination / "template.toml").write_text(manifest, encoding="utf-8")


def download_github_folder(url: str, destination: Path) -> None:
    """Download only the selected GitHub directory through the Contents API."""
    info = github_url_info(url)
    if not info:
        raise TemplateError(
            "Use a GitHub template-folder URL like https://github.com/OWNER/REPO/tree/main/APP, "
            "or a direct file URL. A repository root URL is ambiguous."
        )
    owner, repo, branch, mode_path = info
    if mode_path.startswith("blob:") or mode_path.startswith("raw:"):
        rel = mode_path.split(":", 1)[1]
        if mode_path.startswith("blob:"):
            raw_url = (
                f"https://raw.githubusercontent.com/{owner}/{repo}/"
                f"{urllib.parse.quote(branch, safe='')}/{urllib.parse.quote(rel, safe='/')}"
            )
        else:
            raw_url = url
        data = fetch_bytes(raw_url, MAX_SINGLE_FILE)
        filename = PurePosixPath(rel).name or "template.txt"
        destination.mkdir(parents=True, exist_ok=True)
        (destination / filename).write_bytes(data)
        return

    rel_folder = mode_path.split(":", 1)[1].strip("/")
    folder_parts = PurePosixPath(rel_folder).parts
    if not rel_folder or not folder_parts or ".." in folder_parts or PurePosixPath(rel_folder).is_absolute():
        raise TemplateError("Choose a specific safe template folder in the GitHub URL, not the repository root.")

    official_builtin = (
        owner.lower() == "noctalia-dev"
        and repo.lower() == "noctalia"
        and len(folder_parts) == 3
        and folder_parts[:2] == ("assets", "templates")
    )
    api_repo = (
        f"https://api.github.com/repos/{urllib.parse.quote(owner, safe='')}/"
        f"{urllib.parse.quote(repo, safe='')}"
    )
    pending = [rel_folder]
    visited: set[str] = set()
    matched = 0
    scanned = 0
    total = 0
    destination.mkdir(parents=True, exist_ok=True)

    while pending:
        current = pending.pop()
        if current in visited:
            continue
        visited.add(current)
        api_url = (
            f"{api_repo}/contents/{urllib.parse.quote(current, safe='/')}"
            f"?ref={urllib.parse.quote(branch, safe='')}"
        )
        try:
            listing = json.loads(fetch_bytes(api_url, 4 * 1024 * 1024).decode("utf-8"))
        except (UnicodeDecodeError, json.JSONDecodeError) as exc:
            raise TemplateError(f"GitHub returned an unreadable directory listing for '{current}'.") from exc
        if not isinstance(listing, list):
            raise TemplateError(f"'{current}' is not a GitHub folder. Paste the URL ending in /tree/BRANCH/FOLDER.")
        scanned += len(listing)
        if scanned > MAX_TOTAL_FILES * 4:
            raise TemplateError("The selected template folder contains too many files and subfolders.")

        for item in listing:
            if not isinstance(item, dict):
                continue
            item_type = item.get("type")
            api_path = item.get("path")
            if not isinstance(api_path, str):
                continue
            item_parts = PurePosixPath(api_path).parts
            if PurePosixPath(api_path).is_absolute() or ".." in item_parts:
                continue
            if item_parts[: len(folder_parts)] != folder_parts or len(item_parts) <= len(folder_parts):
                continue
            inner_parts = item_parts[len(folder_parts):]
            if any(part in {".git", "__pycache__", ".venv", "node_modules"} for part in item_parts):
                continue
            if item_type == "dir":
                pending.append(api_path)
                continue
            if item_type != "file":
                continue
            inner = PurePosixPath(*inner_parts)
            if inner.is_absolute() or ".." in inner.parts:
                continue
            if official_builtin and inner.name in {"apply.sh", "undo.sh"}:
                continue

            size = item.get("size", 0)
            if not isinstance(size, int) or size < 0:
                size = 0
            if size > MAX_SINGLE_FILE:
                raise TemplateError(f"Refusing large template file in GitHub folder: {inner} ({size} bytes).")
            if total + size > MAX_DOWNLOAD:
                raise TemplateError("GitHub template folder is larger than Veyra's download-size limit.")
            if matched + 1 > MAX_TOTAL_FILES:
                raise TemplateError("GitHub template folder contains too many files.")

            raw_url = (
                f"https://raw.githubusercontent.com/{owner}/{repo}/"
                f"{urllib.parse.quote(branch, safe='')}/{urllib.parse.quote(api_path, safe='/')}"
            )
            data = fetch_bytes(raw_url, MAX_SINGLE_FILE)
            if total + len(data) > MAX_DOWNLOAD:
                raise TemplateError("GitHub template folder is larger than Veyra's download-size limit.")
            target = destination / inner
            if not target.resolve(strict=False).is_relative_to(destination.resolve(strict=False)):
                raise TemplateError("A GitHub file path escaped the template folder; refusing to write it.")
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(data)
            total += len(data)
            matched += 1

    if matched == 0:
        raise TemplateError(
            f"No regular files were found in GitHub folder '{rel_folder}'. "
            "Check the repository, branch and folder name."
        )

    create_official_builtin_manifest(owner, repo, branch, rel_folder, destination)


def local_path_from_source(source: str) -> Path:
    parsed = urllib.parse.urlparse(source)
    if parsed.scheme == "file":
        return Path(urllib.parse.unquote(parsed.path)).expanduser()
    if parsed.scheme and parsed.scheme not in {"http", "https"}:
        raise TemplateError(f"Unsupported source scheme: {parsed.scheme}")
    return Path(source).expanduser()


def validate_source_relative(source_dir: Path, value: str) -> str:
    p = Path(value)
    if p.is_absolute():
        raise TemplateError(f"Template input path must be relative to its folder: {value}")
    resolved = (source_dir / p).resolve(strict=False)
    if not resolved.is_relative_to(source_dir.resolve()):
        raise TemplateError(f"Template input path escapes its folder: {value}")
    if not resolved.is_file():
        raise TemplateError(f"Template input file was not found: {value}")
    return resolved.relative_to(source_dir.resolve()).as_posix()


def build_entries(source_dir: Path) -> tuple[str, list[dict[str, Any]]]:
    manifest_path = source_dir / "template.toml"
    if not manifest_path.is_file():
        raise TemplateError(
            "No template.toml was found. For a standalone file, set the destination path; "
            "for a Noctalia template, select its folder containing template.toml."
        )
    try:
        manifest = tomllib.loads(manifest_path.read_text(encoding="utf-8"))
    except (OSError, tomllib.TOMLDecodeError) as exc:
        raise TemplateError(f"Could not parse template.toml: {exc}") from exc

    catalogs = manifest.get("catalog", {})
    templates = manifest.get("templates", {})
    if not isinstance(templates, dict) or not templates:
        raise TemplateError("The manifest has no [templates.*] entries.")
    catalog_name = next(iter(catalogs), next(iter(templates))) if isinstance(catalogs, dict) else next(iter(templates))
    catalog = catalogs.get(catalog_name, {}) if isinstance(catalogs, dict) else {}
    display_name = str(catalog.get("name") or catalog_name)
    entries: list[dict[str, Any]] = []
    for entry_name, cfg in templates.items():
        if not isinstance(cfg, dict):
            continue
        if cfg.get("input_path_dynamic") or cfg.get("output_path_dynamic"):
            continue
        input_path = cfg.get("input_path")
        input_modes = cfg.get("input_path_modes")
        output_path = cfg.get("output_path")
        if not input_path and not isinstance(input_modes, dict):
            continue
        if not output_path:
            continue
        rel_inputs: dict[str, str] = {}
        if isinstance(input_modes, dict):
            for mode in ("dark", "light"):
                val = input_modes.get(mode)
                if val:
                    rel_inputs[mode] = validate_source_relative(source_dir, str(val))
        elif input_path:
            rel_inputs["default"] = validate_source_relative(source_dir, str(input_path))
        if not rel_inputs:
            continue
        outputs = output_path if isinstance(output_path, list) else [output_path]
        outputs = [str(x) for x in outputs if isinstance(x, str) and x.strip()]
        if not outputs:
            continue
        entries.append({
            "name": str(entry_name),
            "input_paths": rel_inputs,
            "output_paths": outputs,
            "requires_path": str(cfg.get("requires_path")) if cfg.get("requires_path") else "",
        })
    if not entries:
        raise TemplateError(
            "No supported static entries were found. Veyra supports input_path, "
            "input_path_modes, and output_path; command-based paths and shell hooks are not run."
        )
    return display_name, entries


def stage_import_source(
    source: str,
    user_root: Path,
    existing_roots: list[Path],
    output_path: str = "",
    name_override: str = "",
) -> str:
    """Import a Noctalia manifest folder, declarative manifest.json folder, or standalone file."""
    user_root.mkdir(parents=True, exist_ok=True)
    if not source.strip():
        raise TemplateError("Enter a GitHub URL or local file/folder path.")

    def _unique_id(base: str) -> str:
        candidate = slugify(base)
        n = 2
        while any((root / candidate).exists() for root in existing_roots):
            candidate = f"{slugify(base)[:54]}-{n}"
            n += 1
        return candidate

    with tempfile.TemporaryDirectory(prefix="veyra-template-stage-") as stage_name:
        stage = Path(stage_name)
        source_dir = stage / "source"
        origin = source
        if source.startswith(("https://github.com/", "https://raw.githubusercontent.com/")):
            download_github_folder(source, source_dir)
        else:
            local = local_path_from_source(source)
            if not local.exists():
                raise TemplateError(f"Local source does not exist: {local}")
            if local.is_dir():
                safe_copy_tree(local, source_dir)
            elif local.is_file():
                if local.name in {"template.toml", "manifest.json"}:
                    safe_copy_tree(local.parent, source_dir)
                else:
                    source_dir.mkdir(parents=True, exist_ok=True)
                    if local.stat().st_size > MAX_SINGLE_FILE:
                        raise TemplateError("Selected template file is too large.")
                    shutil.copyfile(local, source_dir / local.name)
            else:
                raise TemplateError("Select a regular file or folder.")

        if (source_dir / "manifest.json").is_file():
            raw_manifest = json.loads((source_dir / "manifest.json").read_text(encoding="utf-8"))
            if not isinstance(raw_manifest, dict):
                raise TemplateError("Invalid manifest.json object.")
            display_name = name_override.strip() or str(raw_manifest.get("name") or raw_manifest.get("id") or "Template")
            template_id = _unique_id(str(raw_manifest.get("id") or display_name))
            raw_manifest["id"] = template_id
            raw_manifest["name"] = display_name
            raw_manifest["enabledByDefault"] = False
            # Strip executable hook keys from untrusted community imports.
            raw_manifest.pop("applyScript", None)
            raw_manifest.pop("reloadCommand", None)
            raw_manifest["untrustedImport"] = True
            if isinstance(raw_manifest.get("hooks"), dict):
                cleaned_hooks: dict[str, Any] = {}
                for phase_key, phase_items in raw_manifest["hooks"].items():
                    if isinstance(phase_items, list):
                        cleaned_hooks[phase_key] = [
                            item
                            for item in phase_items
                            if not (isinstance(item, dict) and str(item.get("type", "")).strip() == "script")
                        ]
                raw_manifest["hooks"] = cleaned_hooks
            target = user_root / template_id
            target.mkdir(parents=True, exist_ok=False)
            try:
                safe_copy_tree(source_dir, target)
                tmp = target / "manifest.json.tmp"
                tmp.write_text(json.dumps(raw_manifest, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
                tmp.replace(target / "manifest.json")
            except Exception:
                shutil.rmtree(target, ignore_errors=True)
                raise
            return f"Imported '{display_name}' as {template_id}. It starts disabled; shell hooks are not run."

        if (source_dir / "template.toml").is_file():
            display_name, entries = build_entries(source_dir)
            if name_override.strip():
                display_name = name_override.strip()
            base = name_override.strip() or display_name
            kind = "noctalia"
        else:
            files = [p for p in source_dir.rglob("*") if p.is_file() and not p.is_symlink()]
            if len(files) != 1:
                raise TemplateError("The selected source has no template.toml/manifest.json and is not a single file.")
            if not output_path.strip():
                raise TemplateError("For a standalone file, fill in its destination path before importing.")
            input_file = files[0]
            normal = source_dir / "template.input"
            if input_file != normal:
                shutil.move(str(input_file), str(normal))
            display_name = name_override.strip() or input_file.stem
            base = display_name
            kind = "single-file"
            entries = [{
                "name": display_name,
                "input_paths": {"default": "template.input"},
                "output_paths": [output_path.strip()],
                "requires_path": "",
            }]

        template_id = _unique_id(base)
        target = user_root / template_id
        target.mkdir(parents=True, exist_ok=False)
        try:
            shutil.copytree(source_dir, target / "source")
            metadata = {
                "id": template_id,
                "name": display_name,
                "origin": origin,
                "kind": kind,
                "entries": entries,
            }
            tmp = target / "template.json.tmp"
            tmp.write_text(json.dumps(metadata, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
            tmp.replace(target / "template.json")
        except Exception:
            shutil.rmtree(target, ignore_errors=True)
            raise
    return f"Imported '{display_name}' as {template_id}. It is disabled until you preview and enable it. Shell hooks were not imported or run."
