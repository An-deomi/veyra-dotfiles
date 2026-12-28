<div align="center">

<img src="assets/veyra-ren-logo.png" alt="Pixel Ren — Veyra Mascot" width="96" height="96" />

# Veyra

Daily-driver CachyOS + Hyprland + Quickshell desktop with an Indie-Pixel / Neo-Cartoon aesthetic and live Matugen + awww theming — forked from [t4lentles5/minflair](https://github.com/t4lentles5/minflair).

![Hyprland >= 0.57 Lua](https://img.shields.io/badge/Hyprland-%3E%3D%200.57%20Lua-58a6ff?style=flat-square&labelColor=181c28)
![Shell Quickshell](https://img.shields.io/badge/Shell-Quickshell-4ee2c0?style=flat-square&labelColor=181c28)
![Templates 7 Built-in · 10 Catalog](https://img.shields.io/badge/Templates-7%20Built--in%20%C2%B7%2010%20Catalog-58a6ff?style=flat-square&labelColor=181c28)
![Tests 120 Python Unit Tests](https://img.shields.io/badge/Tests-120%20Python%20Unit%20Tests-4ee2c0?style=flat-square&labelColor=181c28)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-58a6ff?style=flat-square&labelColor=181c28)](LICENSE)

[Quick Start](#quick-start) · [Highlights](#highlights) · [App Theming](#app-theming) · [Reference](#reference) · [Ecosystem](#veyra-ecosystem)

</div>

<p align="center">
  <img src="assets/screenshots/veyra-showcase.gif" alt="Veyra Animated Shell Showcase" width="100%" />
</p>

> [!IMPORTANT]
> **Requires Hyprland >= 0.57 (native Lua config).** Older `.conf`-based Hyprland releases are not supported.

## Quick Start

```bash
git clone https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

./install.sh --dry-run   # preview changes without modifying anything
./install.sh --deps      # install Arch/CachyOS packages + deploy configs
# or: ./install.sh --no-deps  (deploy configs only, skips pacman/AUR & sudo)
./doctor.sh              # verify dependencies, wiring & live daemons
```

<details>
<summary><strong>Full Gallery (19 previews)</strong></summary>

<p align="center">
  <img src="assets/screenshots/island-desktop.png" alt="Veyra Island Mode Desktop" width="100%" />
</p>

| Convex Bar & Frame | Live Island Overview (`SUPER + Tab`) |
| :---: | :---: |
| <img src="assets/screenshots/convex-desktop.png" alt="Veyra Convex Bar and Frame" width="100%" /> | <img src="assets/screenshots/island-overview.png" alt="Veyra Live Island Overview" width="100%" /> |

| Control Center (`SUPER + X`) | Settings Studio (`SUPER + Z`) |
| :---: | :---: |
| <img src="assets/screenshots/control-center.png" alt="Veyra Control Center" width="100%" /> | <img src="assets/screenshots/settings-studio.png" alt="Veyra Settings Studio" width="100%" /> |

| App Launcher (`SUPER + Space`) | Wallpaper Carousel (`SUPER + SHIFT + W`) |
| :---: | :---: |
| <img src="assets/screenshots/launcher.png" alt="Veyra App Launcher" width="100%" /> | <img src="assets/screenshots/wallpaper-selector.png" alt="Veyra Wallpaper Carousel" width="100%" /> |

| Clock, Weather & Pomodoro | Field Journal QuickNote (`CTRL + ALT + D`) |
| :---: | :---: |
| <img src="assets/screenshots/clock-pomodoro.png" alt="Veyra Clock, Weather and Pomodoro" width="100%" /> | <img src="assets/screenshots/quicknote.png" alt="Veyra Field Journal QuickNote" width="100%" /> |

| Mini Music Widget | RPG Pocket Notifications (`SUPER + A`) |
| :---: | :---: |
| <img src="assets/screenshots/music-widget.png" alt="Veyra Mini Music Widget" width="100%" /> | <img src="assets/screenshots/notifications-center.png" alt="Veyra RPG Pocket Notifications" width="100%" /> |

| Bento Clipboard Memory Deck (`SUPER + V`) | Bento Emote Dex (`SUPER + ,`) |
| :---: | :---: |
| <img src="assets/screenshots/clipboard.png" alt="Veyra Bento Clipboard Memory Deck" width="100%" /> | <img src="assets/screenshots/emoji.png" alt="Veyra Bento Emote Dex" width="100%" /> |

| System Monitor Panel | System Pause Power Menu (`SUPER + ALT + C`) |
| :---: | :---: |
| <img src="assets/screenshots/sysmon-panel.png" alt="Veyra System Monitor Panel" width="100%" /> | <img src="assets/screenshots/power-menu.png" alt="Veyra System Pause Power Menu" width="100%" /> |

| Photo Mode Screen Capture (`Print` / `SUPER + ALT + S`) | Keybinds Manager (`SUPER + K`) |
| :---: | :---: |
| <img src="assets/screenshots/screen-capture.png" alt="Veyra Photo Mode Screen Capture" width="100%" /> | <img src="assets/screenshots/keybinds.png" alt="Veyra Keybinds Manager" width="100%" /> |

| Hardened Lock Screen (`SUPER + L`) | Pixel Art SDDM Login Theme (`veyra-glass`) |
| :---: | :---: |
| <img src="assets/screenshots/lock-screen.png" alt="Veyra Lock Screen" width="100%" /> | <img src="assets/screenshots/sddm-pixel.png" alt="Veyra Pixel Art SDDM Login Theme" width="100%" /> |

</details>

## Highlights

- **Hyprland `>= 0.57` (Lua) + Quickshell**: Zero-polling architecture with lean idle footprint (`~1–2%` CPU), Eco Visuals tiers, and AC/battery rules.
- **Indie-Pixel & Neo-Cartoon UI**: Matte Matugen surfaces, `2px` outlines, hard-offset shadows, `100+` recolored pixel SVGs, and dual branding — the geometric **Split-V** HUD mark (`VeyraBarMark`) in the bar and the animated **Pixel Ren** mascot (`AnimatedVeyra`) in About System & GitHub, alongside **Pixel Shiero** and **Pixel Ren** companion widgets.
- **Dynamic Bars & Reactive Pixel Mode**: Full reactive **Pixel Mode** across both **Island** (open-top stepped pixel HUD tabs in Attached mode) and **Convex** (stepped pixel notches, bezel, drawers, and square bar pills), sculpted concave shoulders in Smooth Attached mode, auto-hidden Gaming bar (`SUPER + G`), and live **`SUPER + Tab` Overview**.
- **Interactive Mini-Bar Blueprint Editor (`BarBlueprintEditor`)**: Live clickable bar preview with curated presets, dynamic widget lanes, custom buttons, the active window widget, and middle-click deep-linking straight into widget settings.
- **Bento Popups & Video Wallpapers**: Control Center (`SUPER + X`), App Launcher (`SUPER + Space`), Wallpaper Carousel with native `.mp4`/`.webm` wallpapers (`SUPER + SHIFT + W`), Clipboard (`SUPER + V`), Emote Dex (`SUPER + ,`), QuickNote (`CTRL + ALT + D`), Photo Mode (`Print`), and [rishot](https://github.com/An-deomi/rishot) (`SHIFT + Print`).
- **Settings Studio (`SUPER + Z`)**: Dual-pane rail, `Ctrl+K` search, **Simple | Advanced** mode, OKLab **Dark Surface Tint** (`Off | Subtle | Rich`), **Antigravity Zero-G** preset, 5 GLSL shaders, and 1-click Rice Profiles.
- **Appearance & Core Desktop Sync**: 5 Core Desktop sync toggles (GTK, KDE, Qt, Hyprland & SVGs), live Cava/Fastfetch, hardened `WlSessionLock` Lock Screen, and matching Qt6 Pixel SDDM (`veyra-glass`).
- **Extensible & Verified**: Drop-in [Community Extensions](docs/COMMUNITY_EXTENSIONS.md), desktop widgets ([veyra-plugins](https://github.com/An-deomi/veyra-plugins)), app templates ([veyra-templates](https://github.com/An-deomi/veyra-templates)), `./doctor.sh` (54 checks), and a **120-test Python unit test suite**.

## App Theming

Managed in **Settings Studio (`SUPER + Z`) → Theme Studio → App Templates** via a compact 3-tab layout (**Installed**, **Catalog**, **Import**).

- **7 Built-in Templates**: `heroiclauncher`, `kitty` (live `SIGUSR1` + OSC broadcast), `papirus-icons`, `steam` (CEF live sync), `telegram`, `vscodium`, `zen-browser`.
- **10 Community Templates**: On-demand install/update/uninstall from [veyra-templates](https://github.com/An-deomi/veyra-templates) with **App detected** badges (`requires`), preserved color-slot overrides, and default-off per-template script-hook consent.

## Reference

<details>
<summary><strong>Installer Flags, Guarantees &amp; Optional Daemons</strong></summary>

### Installer Flags (`./install.sh`)

- `--dry-run` (`-n`): Show backups, copied files, and build steps without modifying anything.
- `--yes` (`-y`): Auto-accept prompts.
- `--deps` / `--no-deps`: Install missing `pacman`/AUR packages or skip system package checks completely.
- `--sddm`: Sync wallpaper/palette and install `~/.local/share/veyra/sddm-theme/` into `/usr/share/sddm/themes/veyra-glass` (uses `sudo`).
- `--backup-dir <dir>`: Override backup location (defaults to `~/.local/share/veyra-backups/<timestamp>/`).

`install.sh` backs up existing configs before writing, preserves machine-local files (`~/.config/hypr/{userprefs.local.lua,monitors.lua,veyra-settings.lua,keybinds_custom.lua,windowrules.local.lua}`, `~/.config/quickshell/hotspot_backend.json`, `~/.local/share/veyra/todo.json`, `~/.local/state/veyra/settings_prefs.json`), compiles `~/.local/lib/veyra-gio-modules/libgioveyracss.so`, links `~/.config/starship.toml`, runs `apply_theme.py`, and finishes with `./doctor.sh`.

To sync edits from `$HOME` back into the repo and run leak/lint/unit checks (including the 120-test Python unit test suite), run `./scripts/sync-from-live.sh`.

### Optional Daemons & SDDM Preview

```bash
# Preview the SDDM login theme safely in a window
sddm-greeter-qt6 --test-mode --theme ~/.local/share/veyra/sddm-theme

# Re-sync wallpaper/colors & reinstall SDDM assets into /usr/share/sddm/themes/veyra-glass
~/.local/share/veyra/sddm-theme/sync-sddm-wallpaper.sh
sudo ~/.local/share/veyra/sddm-theme/install-sddm.sh

# Live Steam CEF theming daemon (pair with a CEF remote debug port)
systemctl --user enable --now steam-veyra-theme.service

# Optional Quickshell Alt-Tab switcher daemon (native Hyprland Alt+Tab is used by default)
systemctl --user enable --now fast-alt-tab.service
```

</details>

<details>
<summary><strong>Doctor 54-Check Breakdown (<code>./doctor.sh</code>)</strong></summary>

`./doctor.sh` runs **54** checks across 8 categories:

- **Environment & Session (3):** OS/distribution, active Wayland session, Hyprland `>= 0.57` Lua support.
- **Core Binaries (7):** `hyprland`/`hyprctl`, `quickshell`, `awww`, `matugen`, `python3`, `python-pam` (lock auth), `jq`.
- **Rice Apps (6):** `kitty`, `foot`, `btop`, `fastfetch`, `starship`, `fish`.
- **Desktop Utilities (13):** `grim`, `slurp`, `wl-clipboard`, `cliphist`, `brightnessctl`, `hypridle`, `hyprsunset`, `hyprpicker`, `pw-play`, `wpctl`, `cava`, `nmcli`, `bluetoothctl`.
- **Fonts & Cursors (3):** `Geist`, `JetBrainsMono Nerd Font`, `Bibata-Modern-Ice`.
- **Config & Wiring (14):** Hyprland Lua config, local prefs, GLSL shaders, Quickshell `shell.qml`, Starship symlink, Kitty config & theme, Fastfetch config, rice extras & session env, GTK 4 live-reload GIO module, Veyra Glass SDDM theme, Steam CEF live theming, custom templates, Veyra & UI sound assets, portable paths check.
- **Theme Pipeline (2):** `apply_theme.py` compile check and generated palette targets.
- **Live Daemons (6):** Hyprland, Quickshell (Veyra bar), `awww-daemon`, `hypridle`, `cliphist` watcher, `pipewire`.

</details>

<details>
<summary><strong>Full Dependencies</strong></summary>

- **Core:** `hyprland` (`>= 0.57` with Lua config support), `quickshell`, `awww`, `matugen`, `python`, `python-aiohttp`, `python-pam`, `python-dbus`, `python-gobject`, `jq`, `gcc`, `pkgconf`
- **Terminals, Shell & Apps:** `kitty`, `foot`, `btop`, `lazygit`, `fastfetch`, `starship`, `fish`, `qt5ct`, `qt6ct`
- **Desktop Utilities:** `grim`, `slurp`, `wf-recorder`, `tesseract`, `tesseract-data-eng`, `imagemagick`, `wl-clipboard`, `cliphist`, `libnotify` (`notify-send`), `playerctl`, `brightnessctl`, `power-profiles-daemon` (skipped by `install.sh` if `tlp` or `tuned` is installed), `hypridle`, `hyprsunset`, `hyprpicker`, `pipewire` (`pw-play`), `wireplumber` (`wpctl`), `sound-theme-freedesktop`, `cava`, `networkmanager` (`nmcli`), `iw`, `udiskie`, `bluez-utils` (`bluetoothctl`), `linux-wifi-hotspot` (AUR)
- **Fonts & Cursor:** `ttf-jetbrains-mono-nerd`, `otf-geist` (AUR), `bibata-cursor-theme-bin` (AUR)
- **Optional Extras:** [**rishot**](https://github.com/An-deomi/rishot) (Veyra-themed annotation screenshot fork used by `SHIFT + Print`; install with `curl -fsSL https://raw.githubusercontent.com/An-deomi/rishot/main/install.sh | sh`)

</details>

<details>
<summary><strong>Keybinds Table</strong></summary>

| Shortcut | Action |
|---|---|
| `SUPER + Space` | App Launcher (`=math`, `:emoji`, `!g`, `!yt`, `!ddg`, `!gh`, `!aw`, `cb`, `>cmd`) |
| `SUPER + Tab` | Live Island Overview (drag-and-drop moves, quick controls, badges, right-click menu & tray) |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Instant window toggle / workspace cycle |
| `` SUPER + ` `` (Grave) | Dropdown scratchpad terminal |
| `SUPER + T` / `SUPER + SHIFT + T` | Default terminal / floating terminal |
| `SUPER + E` | File manager |
| `SUPER + Return` | Code editor |
| `SUPER + W` | Browser |
| `SUPER + Q` | Close active window |
| `SUPER + F` / `SUPER + D` | Fullscreen / Maximize |
| `SUPER + ALT + Space` | Toggle floating |
| `SUPER + G` | Toggle Gaming workspace (hides top bar) |
| `SUPER + Z` | Veyra Settings Studio |
| `SUPER + K` | Keybinds Manager |
| `SUPER + X` | Control Center |
| `SUPER + H` | Toggle Wi-Fi Hotspot |
| `SUPER + V` | Clipboard History |
| `SUPER + ,` | Emoji Picker |
| `SUPER + A` | Notifications Center |
| `SUPER + SHIFT + W` | Wallpaper Selector |
| `SUPER + ALT + S` / `Print` | Screenshot Widget (`Shift + Print` launches [rishot](https://github.com/An-deomi/rishot) or falls back to full screen, `Ctrl + Print` silent) |
| `SUPER + ALT + N` | Toggle Night Light (`hyprsunset`) |
| `SUPER + ALT + H` | Cycle GLSL Screen Shader (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`) |
| `SUPER + L` | Lock Screen |
| `SUPER + ALT + C` | Power Menu |
| `SUPER + R` | Restart Quickshell |
| `CTRL + ALT + D` | Quick Note |
| `3-finger swipe` (left / right) | Switch workspaces |

</details>

<details>
<summary><strong>Directory Layout</strong></summary>

```text
dotfiles/
├── install.sh                       # Idempotent installer (--dry-run, --deps/--no-deps, --sddm, backups)
├── doctor.sh                        # 54-check dependency, wiring, leak & live daemon health checker
├── docs/
│   └── COMMUNITY_EXTENSIONS.md      # Guide for drop-in wings, app templates, and themes/icon packs
├── scripts/
│   └── sync-from-live.sh            # Sync $HOME edits into repo + run leak scan, check.sh & hyprctl checks
├── .Xresources                      # Bibata-Modern-Ice Xcursor config for XWayland
├── .config/
│   ├── hypr/                        # Hyprland 0.57+ Lua modules, animations, 5 GLSL shaders, hypridle, alt-tab
│   │   └── examples/                # Templates for userprefs.local.lua, monitors.lua, veyra-settings.lua
│   ├── quickshell/                  # Veyra shell (Island/Convex/Gaming bars, BarBlueprintEditor, ControlCenter, QuickNote, Settings, LockScreen, pixel SVGs, 120-test suite)
│   ├── kitty/                       # Kitty config + fallback theme
│   ├── foot/                        # Foot config wired to dynamic veyra palette
│   ├── btop/                        # Btop config wired to dynamic quickshell theme
│   ├── cava/                        # Live-themed Cava audio visualizer config
│   ├── fastfetch/                   # Fastfetch layout + custom pixel-art cat ASCII logo
│   ├── starship/                    # Starship prompt using [palettes.quickshell]
│   ├── starship.toml                # Relative symlink -> starship/starship.toml
│   ├── fish/                        # Portable Fish config & functions (steam, cbonsai)
│   ├── uwsm/                        # Wayland session env (Qt/GTK reload, GIO_EXTRA_MODULES, cursor)
│   ├── fontconfig/                  # Geist + JetBrainsMono Nerd Font defaults
│   ├── autostart/                   # User XDG autostart overrides (cachy-update tray delay, nm/blueman off)
│   └── systemd/user/                # Optional user units (steam-veyra-theme.service, fast-alt-tab.service)
├── .local/
│   ├── bin/
│   │   └── steam-veyra-theme        # Live Material You / Veyra CEF theme sync for Steam
│   └── share/veyra/
│       ├── custom_templates/        # Legacy local templates (Discord/Vesktop, Fastfetch, Foot)
│       ├── sddm-theme/              # Pixel Art & Neo-Cartoon Qt6 SDDM theme + pixel SVGs + installer
│       └── settings_prefs.json.example  # Sanitized default Veyra v2 shell preferences
├── assets/
│   ├── veyra-ren-logo.png           # Pixel Ren 256×256 transparent mascot logo
│   └── screenshots/                 # Showcase previews
├── LICENSE
└── README.md
```

</details>

## Veyra Ecosystem

| Repository | Description |
| :--- | :--- |
| **[veyra-dotfiles](https://github.com/An-deomi/veyra-dotfiles)** | **Hyprland (Lua) + Quickshell desktop shell & live-themed dotfiles** |
| [veyra-plugins](https://github.com/An-deomi/veyra-plugins) | On-demand community desktop widget plugins (9 plugins) |
| [veyra-templates](https://github.com/An-deomi/veyra-templates) | On-demand community app-theming templates (10 templates) |
| [veyra-pixel-steam](https://github.com/An-deomi/veyra-pixel-steam) | Standalone indie-pixel Steam theme for Millennium |
| [veyra-pixel-cursors](https://github.com/An-deomi/veyra-pixel-cursors) | Animated pixel-art Hyprcursor & XCursor theme (17 shapes, Light & Dark) |
| [rishot](https://github.com/An-deomi/rishot) | Veyra-themed screenshot annotation tool (`SHIFT + Print`) |

## Credits

- Based on [MinFlair](https://github.com/t4lentles5/minflair) by [@t4lentles5](https://github.com/t4lentles5) — appreciate the original modular Hyprland + Quickshell base.
- Secondary annotation screenshot tool [rishot](https://github.com/An-deomi/rishot) is a Veyra-themed fork of [Gakuseei/rishot](https://github.com/Gakuseei/rishot) by [@Gakuseei](https://github.com/Gakuseei).
- Customized, extended, and maintained as **Veyra** by [@An-deomi](https://github.com/An-deomi).

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE), matching upstream [t4lentles5/minflair](https://github.com/t4lentles5/minflair).
