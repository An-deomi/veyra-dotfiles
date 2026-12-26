"""Output preparation, atomic write/restore lifecycle, and template CLI operations."""
from __future__ import annotations

import hashlib
import json
import shutil
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
from typing import Any

from core.builtin_hooks import BUILTIN_HOOKS, HookContext
from core.io_utils import atomic_write_bytes, atomic_write_text, read_json_dict
from core.post_actions import run_builtin_actions_for_outputs, run_declarative_hooks
from core.template_importer import TemplateError, stage_import_source
from xdg_paths import is_live_session

from template_registry import (
    HOOK_PHASES,
    _community_roots,
    _community_state_path,
    _is_builtin_active,
    _paths_for_home,
    _resolve_source_file,
    _save_state_for_template,
    discover_templates,
    effective_mappings_for,
    emit,
    evaluate_requires,
    expand_path,
    get_template,
    load_overrides,
    read_template_state,
    save_overrides,
)
from template_renderer import (
    current_palette,
    enrich_palette,
    render_block_content,
    render_text,
    strip_block_content,
)

sys.dont_write_bytecode = True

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
    allow_scripts = bool(state.get("allow_script_hooks", False)) and not bool(tpl.get("untrustedImport", False))
    mode_str = "dark" if (bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))) else "light"
    hooks_map = tpl.get("hooks") if isinstance(tpl.get("hooks"), dict) else {}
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
            undo_hooks = hooks_map.get("undo") or []
            if undo_hooks:
                run_declarative_hooks(
                    "undo",
                    undo_hooks,
                    tpl,
                    paths["home"],
                    paths["config"],
                    {},
                    set(),
                    is_live_session(paths["home"]),
                    allow_scripts,
                    expand_path,
                    emit,
                    mode=mode_str,
                )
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

    post_apply_hooks = hooks_map.get("postApply") or []
    outputs_by_resolved = {target.resolve(strict=False): content for target, content in outputs_for_actions}
    handled_targets: set[Path] = set()
    if post_apply_hooks:
        hook_result = run_declarative_hooks(
            "postApply",
            post_apply_hooks,
            tpl,
            paths["home"],
            paths["config"],
            outputs_by_resolved,
            changed_paths,
            is_live_session(paths["home"]),
            allow_scripts,
            expand_path,
            emit,
            mode=mode_str,
        )
        handled_targets = hook_result.get("handled_targets") or set()

    ag_theme_resolved = (paths["home"] / ".gemini/config/theme.json").resolve(strict=False)
    ag_config_resolved = (paths["home"] / ".gemini/config/config.json").resolve(strict=False)
    foot_theme_resolved = (paths["config"] / "foot/themes/noctalia").resolve(strict=False)
    skip_builtin_paths: set[Path] = set()
    if ag_config_resolved in handled_targets:
        skip_builtin_paths.add(ag_theme_resolved)
    if foot_theme_resolved in handled_targets:
        skip_builtin_paths.add(foot_theme_resolved)
    builtin_action_outputs = [
        (target, content)
        for target, content in outputs_for_actions
        if target.resolve(strict=False) not in skip_builtin_paths
    ]

    run_builtin_actions_for_outputs(
        paths["home"],
        paths["config"],
        builtin_action_outputs,
        changed_paths,
        is_live_session(paths["home"]),
        emit,
        declarative_actions=None,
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
        req_status = evaluate_requires(tpl.get("requires"), home=home)
        summary = f"{len(tpl.get('outputs', []))} output(s) · {len(out_targets)} target(s)" if out_targets else "Dynamic extension target"
        origin_kind = (
            "builtin"
            if tpl["builtin"]
            else ("imported" if (tpl["format"] == "legacy" or tpl.get("untrustedImport")) else "community")
        )
        result.append({
            "id": tpl["id"],
            "name": tpl["name"],
            "version": tpl.get("version", "1.0.0"),
            "author": tpl.get("author", ""),
            "icon": tpl.get("icon", ""),
            "license": tpl.get("license", ""),
            "upstream": tpl.get("upstream", ""),
            "category": tpl["category"],
            "description": tpl["description"],
            "source": tpl["source"],
            "originKind": origin_kind,
            "untrustedImport": bool(tpl.get("untrustedImport", False)),
            "builtin": tpl["builtin"],
            "format": tpl["format"],
            "enabled": bool(state.get("enabled", False)),
            "settingKey": tpl.get("settingKey", ""),
            "requires": dict(tpl.get("requires") or {"paths": [], "binaries": [], "match": "any"}),
            "appDetected": bool(req_status["installed"]),
            "hasScriptHooks": bool(tpl.get("hasScriptHooks", False)),
            "scriptHooksAllowed": bool(state.get("allow_script_hooks", False)),
            "overridesBuiltin": bool(tpl.get("overridesBuiltin", False)),
            "defaultMappings": dict(tpl.get("mappings") or {}),
            "overrides": dict(user_overrides),
            "effectiveMappings": effective,
            "outputs": [out["target"] for out in tpl.get("outputs", [])],
            "summary": summary,
        })
    return result


def set_script_hooks_allowed(template_id: str, allowed: bool, home: str | Path | None = None) -> str:
    tpl = get_template(template_id, home=home)
    if allowed and tpl.get("untrustedImport"):
        raise TemplateError("Script hooks are blocked for untrusted imported templates.")
    state = read_template_state(tpl, home=home)
    state["allow_script_hooks"] = bool(allowed)
    _save_state_for_template(tpl, state, home=home)
    return f"{tpl['name']}: script hooks {'allowed' if allowed else 'disabled'}."


def run_hook(template_id: str, phase: str, home: str | Path | None = None) -> str:
    if phase not in HOOK_PHASES:
        raise TemplateError(f"Unsupported hook phase: {phase!r}. Expected one of {', '.join(HOOK_PHASES)}.")
    tpl = get_template(template_id, home=home)
    paths = _paths_for_home(home)
    state = read_template_state(tpl, home=home)
    hooks_map = tpl.get("hooks") if isinstance(tpl.get("hooks"), dict) else {}
    phase_hooks = hooks_map.get(phase) or []
    allow_scripts = bool(state.get("allow_script_hooks", False)) and not bool(tpl.get("untrustedImport", False))
    try:
        colors = current_palette(home=home)
        mode_str = "dark" if (bool(colors["is_dark"]) if "is_dark" in colors else bool(colors.get("wallpaperIsDark", True))) else "light"
    except Exception:
        mode_str = "dark"
    res = run_declarative_hooks(
        phase,
        phase_hooks,
        tpl,
        paths["home"],
        paths["config"],
        {},
        set(),
        is_live_session(paths["home"]),
        allow_scripts,
        expand_path,
        emit,
        mode=mode_str,
    )
    return f"{tpl['name']} ({phase}): ran {res['ran']}, skipped {res['skipped']}, failed {res['failed']}."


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
    hooks_map = tpl.get("hooks") if isinstance(tpl.get("hooks"), dict) else {}
    undo_hooks = hooks_map.get("undo") or []
    if undo_hooks:
        allow_scripts = bool(state.get("allow_script_hooks", False)) and not bool(tpl.get("untrustedImport", False))
        undo_res = run_declarative_hooks(
            "undo",
            undo_hooks,
            tpl,
            paths["home"],
            paths["config"],
            {},
            set(),
            is_live_session(paths["home"]),
            allow_scripts,
            expand_path,
            emit,
        )
        if undo_res["ran"]:
            notes.append(f"Ran {undo_res['ran']} undo hook(s).")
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

