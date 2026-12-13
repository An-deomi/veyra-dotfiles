# Veyra Community Extensions

Veyra discovers drop-in community extensions under `~/.local/share/veyra/` (honoring `$XDG_DATA_HOME`). Folders that are empty or absent are skipped cleanly with zero background polling, zero QML loading, and zero idle RAM/VRAM overhead.

## Directory Layout

| Slot | Path | Purpose |
| :--- | :--- | :--- |
| **Island Wings** | `~/.local/share/veyra/plugins/wings/<id>/manifest.json` | Community QML widgets attachable to the left or right bar/wing slot. |
| **Desktop Widgets** | `~/.local/share/veyra/plugins/desktop/<id>/manifest.json` | Reserved drop-in slot for future desktop canvas widgets. |
| **App Color Templates** | `~/.local/share/veyra/templates/<id>/manifest.json` | Declarative app theming templates rendered by `template_engine.py` (legacy `~/.local/share/veyra/custom_templates/<id>/template.json` is also discovered automatically). |
| **Themes & Icon Packs** | `~/.local/share/veyra/themes/<id>/manifest.json` | Community color palettes, token overrides, and optional local icon directories. |

All extension `id` values must match `[a-z0-9][a-z0-9_-]{0,80}` and match safe relative paths inside their own folder (symlinks and `..` path escapes are ignored).

---

## 1. Island Wing (`plugins/wings/<id>/manifest.json`)

```json
{
  "id": "pomodoro-wing",
  "name": "Pomodoro Wing",
  "icon": "timer",
  "description": "Compact focus timer for the Island bar.",
  "entry": "PomodoroWing.qml",
  "defaultSide": "right"
}
```

- `entry`: Relative path to a `.qml` file inside `<id>/`.
- `defaultSide`: `"left"` or `"right"`.

---

## 2. Desktop Widget (`plugins/desktop/<id>/manifest.json`)

```json
{
  "id": "weather-card",
  "name": "Weather Card",
  "icon": "cloud",
  "description": "Floating weather summary card.",
  "entry": "WeatherCard.qml",
  "defaultWidth": 260,
  "defaultHeight": 140
}
```

- `entry`: Relative path to a `.qml` file inside `<id>/`.
- `defaultWidth` / `defaultHeight`: Optional preferred dimensions in pixels.

---

## 3. Declarative App Template (`templates/<id>/manifest.json`)

```json
{
  "id": "btop-custom",
  "name": "btop (Custom)",
  "category": "terminal",
  "description": "Theme btop using customizable Veyra palette tokens.",
  "enabledByDefault": false,
  "mappings": {
    "primary": "accent",
    "surface": "opaqueBg",
    "text": "fg"
  },
  "outputs": [
    {
      "source": "btop.theme",
      "target": "$XDG_CONFIG_HOME/btop/themes/veyra.theme",
      "mode": "replace"
    },
    {
      "source": "snippet.conf",
      "target": "$XDG_CONFIG_HOME/myapp/config.conf",
      "mode": "block",
      "beginMarker": "# >>> VEYRA btop-custom BEGIN",
      "endMarker": "# <<< VEYRA btop-custom END"
    }
  ]
}
```

### Template Token Syntax
Templates support both concise slot shorthands and Noctalia/Matugen placeholders:
- `{{primary}}` / `{{primary.hex_stripped}}` / `{{surface.rgb}}` / `{{text | darken(10)}}`
- `{{colors.primary.default.hex}}` / `{{colors.surface.dark.rgba}}`
- `<* if mode == "dark" *>` ... `<* else *>` ... `<* endif *>`
- `<* for name, value in colors *>` ... `<* endfor *>`

### Output Modes & User Overrides
- `"mode": "replace"` writes the rendered file atomically (creating a one-time backup snapshot before first modification).
- `"mode": "block"` inserts or updates only the section delimited by `beginMarker` and `endMarker`, preserving surrounding lines untouched. Disabling or restoring strips only that delimited block.
- Users can remap any slot in `mappings` from **Theme Studio → Dynamic App Themes** without editing template files. Overrides are stored in `~/.local/state/veyra/template_overrides.json`.
- For security, shell `applyScript` / `reloadCommand` fields in community templates are never executed; safe declarative `postActions` (such as `signal_process`) remain supported.

---

## 4. Theme / Icon Pack (`themes/<id>/manifest.json`)

```json
{
  "id": "catppuccin-veyra",
  "name": "Catppuccin Veyra",
  "author": "community",
  "description": "Soft dark palette preset and custom token set.",
  "mode": "dark",
  "palette": {
    "bg": "#1e1e2e",
    "fg": "#cdd6f4",
    "accent": "#cba6f7",
    "accentComplementary": "#f38ba8"
  },
  "tokens": {
    "radiusMd": 12
  },
  "iconsDir": "icons"
}
```

- `mode`: `"dark"`, `"light"`, or `"both"`.
- `iconsDir`: Optional relative directory inside `<id>/` containing override SVG icons.
