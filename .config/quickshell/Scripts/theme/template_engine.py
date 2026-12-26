#!/usr/bin/env python3
"""Unified declarative app-theming and community template engine for Veyra.

Public facade and CLI entrypoint over:
  - template_registry: discovery, manifest normalization, state & overrides
  - template_renderer: color transforms, expressions, block/text rendering
  - template_apply:    output staging, atomic apply/restore & management ops
"""
from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

sys.dont_write_bytecode = True

_HERE = str(Path(__file__).resolve().parent)
if _HERE not in sys.path:
    sys.path.insert(0, _HERE)

from core.template_importer import TemplateError
from template_apply import (
    apply_all,
    apply_template,
    import_source,
    list_templates,
    prepare_outputs,
    preview,
    remove_template,
    restore_template,
    run_hook,
    set_enabled,
    set_script_hooks_allowed,
)
from template_registry import (
    ALLOWED_TEMPLATE_CATEGORIES,
    BUNDLED_CUSTOM_ROOT,
    BUILTIN_TEMPLATE_ROOT,
    COLOR_FORMATS,
    HOOK_PHASES,
    PALETTE_TOKENS,
    PALETTE_TOKEN_SET,
    SCRIPT_DIR,
    _bind_home,
    _paths_for_home,
    discover_templates,
    effective_mappings_for,
    emit,
    evaluate_requires,
    expand_path,
    get_template,
    load_overrides,
    read_template_state,
    reset_overrides,
    save_overrides,
    set_override,
)
from template_renderer import (
    BLOCK_TAG_RE,
    PLACEHOLDER_RE,
    color_hex,
    current_palette,
    enrich_palette,
    evaluate_expression,
    format_color,
    modify_color,
    render_block_content,
    render_text,
    strip_block_content,
    token_color,
)

__all__ = [
    "SCRIPT_DIR",
    "BUILTIN_TEMPLATE_ROOT",
    "BUNDLED_CUSTOM_ROOT",
    "ALLOWED_TEMPLATE_CATEGORIES",
    "HOOK_PHASES",
    "COLOR_FORMATS",
    "PALETTE_TOKENS",
    "PALETTE_TOKEN_SET",
    "PLACEHOLDER_RE",
    "BLOCK_TAG_RE",
    "TemplateError",
    "emit",
    "_bind_home",
    "discover_templates",
    "get_template",
    "evaluate_requires",
    "load_overrides",
    "save_overrides",
    "effective_mappings_for",
    "set_override",
    "reset_overrides",
    "read_template_state",
    "expand_path",
    "color_hex",
    "token_color",
    "modify_color",
    "format_color",
    "evaluate_expression",
    "render_text",
    "render_block_content",
    "strip_block_content",
    "enrich_palette",
    "current_palette",
    "prepare_outputs",
    "apply_template",
    "apply_all",
    "list_templates",
    "set_enabled",
    "set_script_hooks_allowed",
    "run_hook",
    "preview",
    "restore_template",
    "remove_template",
    "import_source",
    "main",
]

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

    sh_cmd = sub.add_parser("set-script-hooks", help="allow or disallow script hooks for a template")
    sh_cmd.add_argument("template_id")
    sh_cmd.add_argument("allowed", choices=("true", "false"))

    rh_cmd = sub.add_parser("run-hook", help="run hooks for a lifecycle phase")
    rh_cmd.add_argument("template_id")
    rh_cmd.add_argument("phase", choices=HOOK_PHASES)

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
        elif args.command == "set-script-hooks":
            emit(set_script_hooks_allowed(args.template_id, args.allowed == "true", home=home))
        elif args.command == "run-hook":
            emit(run_hook(args.template_id, args.phase, home=home))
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
