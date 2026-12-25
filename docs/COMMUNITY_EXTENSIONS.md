# Veyra Community Extensions

Veyra discovers drop-in community extensions under `~/.local/share/veyra/` (honoring `$XDG_DATA_HOME`). Folders that are empty or absent are skipped cleanly with zero background polling, zero QML loading, and zero idle RAM/VRAM overhead.

## Directory Layout

| Slot | Path | Purpose |
| :--- | :--- | :--- |
| **Island Wings** | `~/.local/share/veyra/plugins/wings/<id>/manifest.json` | Community QML widgets attachable to the left or right bar/wing slot. |
| **Desktop Widgets** | `~/.local/share/veyra/plugins/desktop/<id>/manifest.json` | Drop-in desktop canvas widgets hosted on `WlrLayer.Bottom` with per-monitor layout persistence and zero idle cost when inactive. |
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

Desktop widgets are self-contained QML plugins rendered on a per-monitor `WlrLayer.Bottom` canvas (`DesktopWidgetsLayer.qml`) mounted inside a `LazyLoader` in `shell.qml`. When no widget instances are active, the layer stays completely unloaded (zero idle RAM/GPU cost). Empty wallpaper areas are click-through via `mask` and skipped by Hyprland compositing via `HyprlandWindow.visibleMask`.

### Manifest Format

```json
{
  "id": "vinyl-player",
  "name": "Vinyl Player",
  "version": "1.0.0",
  "author": "veyra",
  "icon": "pixel-music",
  "description": "Neo-Cartoon pixel turntable synced to MPRIS playback.",
  "entryPoints": {
    "desktopWidget": "DesktopWidget.qml"
  },
  "defaultWidth": 264,
  "defaultHeight": 336,
  "defaultData": {}
}
```

- `id`: Unique slug matching `[a-z0-9][a-z0-9_-]{0,80}`.
- `version`: Semver string shown in Settings Studio (defaults to `"1.0.0"`).
- `entryPoints.desktopWidget`: Relative path to the root `.qml` entry inside `<id>/` (legacy `"entry"` is also supported as a fallback).
- `defaultWidth` / `defaultHeight`: Preferred logical size in pixels (clamped to `[80, 1600]`, defaulting to `240×180`).
- `defaultData`: Optional initial JSON object seeded into each new instance's `widgetData`.

### Injected `pluginApi`

Widgets must **not** use relative imports into Veyra core shell files (`qs.Core`, etc.) and should **not** spawn duplicate `playerctl` processes. Declare `property var pluginApi: null` on the root item; Veyra injects:

| Field | Type | Description |
| :--- | :--- | :--- |
| `pluginId` | `string` | Plugin manifest `id`. |
| `pluginDir` | `string` | Absolute path to the plugin directory. |
| `screenName` | `string` | Monitor output name hosting this instance. |
| `widgetIndex` | `int` | Index in the monitor's widget list. |
| `widgetData` | `object` | Persisted per-instance configuration object. |
| `updateWidgetData(props)` | `function` | Merges `props` into this instance's persisted `widgetData`. |
| `editMode` | `bool` | `true` while Desktop Edit Mode is active (disable inner interactive buttons). |
| `widgetScale` | `real` | Current user scale factor (`0.5`–`2.5`). |
| `tokens` | `Tokens` | Live Veyra Neo-Cartoon design tokens (`surface0`, `surface1`, `accent`, `outlineWidth`, `hardShadowColor`, etc.). |
| `theme` / `colors` | `ThemeService` / `Theme` | Live Matugen/Veyra color palette (`isDark`, `bg`, `fg`, `accent`, `accentComplementary`). |
| `media` | `object` | Shared MPRIS state (`hasPlayer`, `isPlaying`, `playerName`, `trackTitle`, `trackArtist`, `trackAlbum`, `trackArtUrl`, `position`, `length`, `progress`, `canGoPrevious`, `canGoNext`, `canTogglePlaying`, `canSeek`, `togglePlaying()`, `next()`, `previous()`, `seek(seconds)`, `formatTime(seconds)`). |
| `eco` | `object` | Eco Visuals state (`active`, `level`, `isMax`, `powerProfile`, `powerSaver`, `animationsEnabled`). Pause continuous animations when `eco.isMax` is `true`. |
| `playUiSound(kind)` | `function` | Optional helper to play a Veyra UI sound effect. |

### Instance Persistence (`~/.local/state/veyra/desktop_widgets.json`)

Per-monitor widget placement and state are persisted atomically (written only when modified, never polled):

```json
{
  "schemaVersion": 1,
  "monitors": {
    "DP-1": [
      {
        "pluginId": "vinyl-player",
        "x": 80,
        "y": 96,
        "scale": 1.0,
        "zIndex": 0,
        "widgetData": {}
      }
    ]
  }
}
```

### Authoring Guidelines

- Avoid `Qt5Compat.GraphicalEffects`; prefer pure `Rectangle`s, `Canvas` (repainted only on state/size changes), and `Quickshell.Widgets` (`ClippingRectangle`).
- Handle `pluginApi === null` safely with fallback values so the widget loads cleanly before `onLoaded` injects `pluginApi`.
- Keep all hard-offset shadows inside the declared `defaultWidth × defaultHeight` bounding box so edit-mode outlines and `HyprlandWindow.visibleMask` match the visual frame.
- Manage placement, edit mode, and installed widgets in **Settings Studio → Veyra Shell → Desktop Widgets**.

### Community Plugin Catalog

Veyra includes an **on-demand** Community Plugin Catalog (zero background polling) backed by the official registry:

- **Repository**: `https://github.com/An-deomi/veyra-plugins`
- **Registry URL**: `https://raw.githubusercontent.com/An-deomi/veyra-plugins/main/registry.json`

Open **Settings Studio → Veyra Shell → Desktop Widgets → Community Plugin Catalog** and click **Browse Catalog** to fetch available desktop widgets, compare versions against local installs, and install, update, or uninstall plugins atomically. The same operations are available via CLI:

```bash
python3 ~/.config/quickshell/Scripts/system/plugin_catalog.py fetch
python3 ~/.config/quickshell/Scripts/system/plugin_catalog.py install <plugin-id>
python3 ~/.config/quickshell/Scripts/system/plugin_catalog.py uninstall <plugin-id>
```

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
