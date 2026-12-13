#!/usr/bin/env python3
"""Backward-compatible wrapper delegating built-in app themes to template_engine."""
from __future__ import annotations

import sys
from pathlib import Path
from typing import Any

sys.dont_write_bytecode = True

import template_engine

SETTING_KEYS: dict[str, str] = {
    "zen-browser": "appThemeZenBrowserEnabled",
    "spicetify": "appThemeSpicetifyEnabled",
    "heroiclauncher": "appThemeHeroicEnabled",
    "papirus-icons": "appThemePapirusEnabled",
    "telegram": "appThemeTelegramEnabled",
    "vscodium": "appThemeVSCodiumEnabled",
    "steam": "appThemeSteamEnabled",
}


def _render_text(
    text: str,
    colors: dict[str, Any],
    dark_palette: dict[str, Any] | None = None,
    light_palette: dict[str, Any] | None = None,
) -> str:
    merged = dict(colors)
    if dark_palette is not None:
        merged["_m3_dark"] = dark_palette
    if light_palette is not None:
        merged["_m3_light"] = light_palette
    return template_engine.render_text(text, merged)


def apply(home: str | Path, colors: dict[str, Any], report: Any = None) -> None:
    """Apply all enabled built-in app templates via the unified template engine."""
    template_engine.apply_all(home, colors, report=report, only_source="builtin")


if __name__ == "__main__":
    raise SystemExit(template_engine.main())
