#!/usr/bin/env python3
"""Backward-compatible CLI wrapper delegating community templates to template_engine."""
from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

from core.template_importer import TemplateError
import template_engine
from template_engine import emit, format_color, modify_color, token_color

SCRIPT_DIR = Path(__file__).resolve().parent
BUNDLED_TEMPLATE_ROOT = template_engine.BUNDLED_CUSTOM_ROOT


def _bind_home(home: str | Path | None = None) -> None:
    global HOME, CONFIG_HOME, DATA_HOME, CACHE_HOME, STATE_HOME
    global USER_TEMPLATE_ROOT, LEGACY_TEMPLATE_ROOT, TEMPLATE_ROOT, TEMPLATE_STATE_ROOT
    paths = template_engine._bind_home(home)
    HOME = paths["home"]
    CONFIG_HOME = paths["config"]
    DATA_HOME = paths["data"]
    CACHE_HOME = paths["cache"]
    STATE_HOME = paths["state"]
    USER_TEMPLATE_ROOT = paths["legacy_user_templates"]
    LEGACY_TEMPLATE_ROOT = paths["legacy_config_templates"]
    TEMPLATE_ROOT = USER_TEMPLATE_ROOT
    TEMPLATE_STATE_ROOT = paths["template_state"]


_bind_home()


def render_text(template_text: str, colors: dict[str, Any]) -> str:
    return template_engine.render_text(template_text, colors)


def expand_path(raw: str, allow_directory: bool = False) -> Path:
    return template_engine.expand_path(raw, home=HOME, allow_directory=allow_directory)


def list_templates() -> list[dict[str, Any]]:
    return template_engine.list_templates(home=HOME, only_source="community")


def apply_enabled(home: str | Path, colors: dict[str, Any], report: Any = None) -> None:
    _bind_home(home)
    template_engine.apply_all(home, colors, report=report, only_source="community")


def preview(template_id: str) -> str:
    return template_engine.preview(template_id, home=HOME)


def set_enabled(template_id: str, value: bool) -> str:
    return template_engine.set_enabled(template_id, value, home=HOME)


def restore_template(template_id: str) -> str:
    return template_engine.restore_template(template_id, home=HOME)


def remove_template(template_id: str) -> str:
    return template_engine.remove_template(template_id, home=HOME)


def import_source(source: str, output_path: str = "", name_override: str = "") -> str:
    return template_engine.import_source(
        source=source,
        output_path=output_path,
        name_override=name_override,
        home=HOME,
        legacy_root=True,
    )


def main() -> int:
    import argparse

    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("list", help="list community templates as JSON")
    imp = sub.add_parser("import", help="import a community template or standalone file")
    imp.add_argument("--source", required=True)
    imp.add_argument("--name", default="")
    imp.add_argument("--output-path", default="")
    en = sub.add_parser("set-enabled", help="enable or disable automatic updates")
    en.add_argument("template_id")
    en.add_argument("enabled", choices=("true", "false"))
    prev = sub.add_parser("preview", help="render a preview without writing any output")
    prev.add_argument("template_id")
    rest = sub.add_parser("restore", help="disable template and restore original app files")
    rest.add_argument("template_id")
    rem = sub.add_parser("remove", help="remove template and safely restore generated outputs")
    rem.add_argument("template_id")
    args = parser.parse_args()
    try:
        if args.command == "list":
            print(json.dumps(list_templates(), ensure_ascii=False), flush=True)
        elif args.command == "import":
            emit(import_source(args.source, args.output_path, args.name))
        elif args.command == "set-enabled":
            emit(set_enabled(args.template_id, args.enabled == "true"))
        elif args.command == "preview":
            emit(preview(args.template_id))
        elif args.command == "restore":
            emit(restore_template(args.template_id))
        elif args.command == "remove":
            emit(remove_template(args.template_id))
        return 0
    except (TemplateError, OSError, ValueError) as exc:
        emit(f"Error: {exc}", True)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
