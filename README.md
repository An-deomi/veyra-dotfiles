# Veyra Dotfiles

A wallpaper-driven **Hyprland 0.57+ (Lua)** and **Quickshell** desktop rice (**Veyra**) for Arch Linux / CachyOS, built upon and customized from [**t4lentles5/minflair**](https://github.com/t4lentles5/minflair).

<p align="center">
  <img src="assets/screenshots/island-desktop.png" alt="Veyra Island Mode Desktop" width="100%" />
</p>

## Showcase

| Convex Mode (Connected Bar & Bezel Frame) | Live Island Overview (`SUPER + Tab`) |
| :---: | :---: |
| <img src="assets/screenshots/convex-desktop.png" alt="Veyra Convex Mode" width="100%" /> | <img src="assets/screenshots/island-overview.png" alt="Veyra Island Overview" width="100%" /> |

<details>
<summary><b>More Previews (Dashboard & Quick-Note Pad)</b></summary>
<br />
<p align="center">
  <img src="assets/screenshots/dashboard-quicknote.png" alt="Veyra Dashboard and Quick Note" width="680" />
</p>
</details>

## Highlights

- **Adaptive Wallpaper Palette & Live Hot-Reload**: Extracts dark/light Material You + accent palettes from your active wallpaper (`awww` + `matugen`) via `apply_theme.py` and updates the entire desktop without restarts:
  - **GTK 3 & GTK 4 / Libadwaita live CSS reload**: Uses `colorreload-gtk-module` for GTK 3 and Veyra's custom compiled GIO C module (`libgioveyracss.so` via `GIO_EXTRA_MODULES`) to live-reload open GTK 4 / Libadwaita apps immediately.
  - **Qt5 / Qt6 / KDE**: Updates `qt5ct`, `qt6ct`, `Veyra.colors`, and `kdeglobals` (`QT_QPA_PLATFORMTHEME=kde`) so open Qt6 apps (e.g. Dolphin) recolor live.
  - **System & Terminals**: Hyprland (`colors.local.lua` + `hyprtoolkit.conf`), Quickshell tokens & themed SVG icons, Kitty (`theme.conf` + live reload), Foot (`noctalia`), Fastfetch (`noctalia.jsonc`), Starship (`[palettes.quickshell]`), Btop (`quickshell.theme`), LazyGit, Neovim, and `xsettingsd`.
  - **App Themes & Custom Templates**: Zen Browser, Spicetify (+ Marketplace), Heroic Launcher, Papirus folder icons, Telegram, VSCodium, Discord/Vesktop/Vencord/BetterDiscord (`veyra.theme.css`), and **Live Steam CEF Theming** (`steam-veyra-theme` daemon).
  - **Built-in Theme Presets & Noctalia Scheme Studio**: Includes `orange window`, `blue miku`, and `girl black and white` presets, a **Material You Scheme Style** picker (`Auto`, `Fidelity`, `Tonal Spot`, `Expressive`, `Vibrant`, `Content`, `Neutral`, `Monochrome`, `Rainbow`, `Fruit Salad`) + **Palette Contrast** control, disk-cached parallel palette generation with latest-wins coalescing lock, and full Noctalia `<* if / for *>` community template support (including automatic Antigravity dark/light theme sync).
- **Dynamic Island, Convex & Gaming Bar Styles**:
  - **Rotating Two-Color Gradient Borders** (`Theme.accent` ↔ `Theme.accentComplementary`) on Island capsules, expanded Island popups, and the connected Convex bar + screen frame bezel.
  - Live **Island Overview** (`SUPER + Tab`) with `ScreencopyView` window thumbnails per workspace and an inline system tray (supported in both Island and Convex bar styles).
  - **Focus / Pomodoro Timer** (`25m Focus`, `5m Break`, `15m Long`) inside the Island Clock popup.
  - **Quick-Note Pad & Task List** inside the Dashboard (`CTRL + ALT + D`) with auto-save and one-click copy.
  - **Auto-Hide on Gaming Workspace** (`SUPER + G`).
  - Cursor-origin `awww` wallpaper grow transitions, album art media toasts, and keyboard-layout OSDs.
- **Desktop Widgets Layer**: Optional click-through desktop widgets (Clock, Calendar with notes, Sticky Notes, and a Desktop Cava audio visualizer) with snap-to-grid positioning and opacity controls.
- **Veyra Glass SDDM Login Theme**: Frosted dark-glass Qt6 SDDM theme (`~/.local/share/veyra/sddm-theme/`) that syncs your active wallpaper, avatar (`~/.face`), and Veyra accent palette via `sync-sddm-wallpaper.sh`.
- **Native GLSL ES 3.00 Screen Shaders**: Toggle/cycle `Bloom`, `Vibrance`, `Film Grain`, `CRT`, and `Warm` shaders via `SUPER + ALT + H` or Veyra Settings.
- **Control Center & Settings Studio** (`SUPER + X` / `SUPER + Z`):
  - Dedicated QuickSettings hero cards & Settings pages for **Wi-Fi**, **Hotspot** (Overview / Devices / Settings tabs), **Bluetooth**, **Audio**, and **Desktop Widgets**.
  - Live controls for **Accent Window Glow**, **Hyprland Animations**, **Lock Screen** clock layouts & font weights, and **Default Apps**.
- **Laptop Eco & Idle Rules**: Automatic battery vs AC rules to drop blur passes / pause border spin / gently dim on unplug and restore full visuals on AC, plus `hypridle` screen dimming and battery-aware suspend.
- **UI Sound Effects**: Subtle stereo audio cues on screenshots, recording start/stop, charger plug/unplug, lock/unlock, and Pomodoro completion (`sound-theme-freedesktop` / Ocean).
- **Safe Installer & Health Doctor**: Automated idempotent installer (`./install.sh`) with timestamped backups, local-config preservation, GTK4 GIO module compilation, and a 45+ check diagnostic doctor (`./doctor.sh`).

---

## Quick Start

```bash
git clone https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

# Preview everything install.sh will do (zero filesystem changes)
./install.sh --dry-run

# Install dependencies (Arch / CachyOS + AUR) and deploy Veyra configs
./install.sh --deps

# Or deploy configs only (no sudo / package installation)
./install.sh --no-deps

# Optional: also install the Veyra Glass SDDM login theme (uses sudo)
./install.sh --no-deps --sddm

# Run health, wiring & daemon diagnostics anytime
./doctor.sh
```

### Optional Post-Install Integrations

```bash
# Install or update the Veyra Glass SDDM login theme anytime
~/.local/share/veyra/sddm-theme/sync-sddm-wallpaper.sh
sudo ~/.local/share/veyra/sddm-theme/install-sddm.sh

# Enable live Steam CEF theming daemon (requires CEF debugging port, e.g. via Lumen/Millennium)
systemctl --user enable --now steam-veyra-theme.service

# Optional: enable the Quickshell Alt-Tab overlay daemon (default uses zero-RAM native Hyprland Alt+Tab)
systemctl --user enable --now fast-alt-tab.service
```

### Installer Options (`./install.sh`)

| Flag | Description |
|---|---|
| `-n`, `--dry-run` | Preview backups, file deployments, template seeding, GIO module build, and symlinks without modifying files or running `sudo` |
| `-y`, `--yes` | Non-interactive mode (auto-accept confirmation prompts) |
| `--deps` | Install missing Arch/CachyOS packages via `pacman` and AUR packages (`otf-geist`, `bibata-cursor-theme-bin`, etc.) via `paru` or `yay` |
| `--no-deps` | Skip system package checks/installation completely (never invokes `sudo` unless `--sddm` is also passed) |
| `--sddm` | Sync current wallpaper/palette and install the Veyra Glass SDDM theme into `/usr/share/sddm/themes/veyra-glass` (uses `sudo`) |
| `--backup-dir <dir>` | Custom backup destination (defaults to `~/.local/share/veyra-backups/<timestamp>/`) |
| `--no-color` | Disable ANSI colors |
| `-h`, `--help` | Show full usage and preserved user-local file list |

**What `./install.sh` guarantees:**
- Automatically backs up any existing `~/.config/{hypr,quickshell,kitty,foot,fastfetch,starship,fish,btop,cava,uwsm,fontconfig}`, `~/.config/starship.toml`, `~/.Xresources`, `~/.local/share/veyra`, `~/.local/bin/steam-veyra-theme`, and the Veyra systemd user units before touching anything.
- Never overwrites your machine-local overrides on re-install (`~/.config/hypr/{userprefs.local.lua,monitors.lua,veyra-settings.lua,keybinds_custom.lua,windowrules.local.lua}`, `~/.config/quickshell/hotspot_backend.json`, `~/.local/share/veyra/todo.json`, `~/.local/state/veyra/settings_prefs.json`), while seeding sanitized `.example` defaults on a fresh install.
- Compiles `~/.local/lib/veyra-gio-modules/libgioveyracss.so` for zero-restart GTK 4 / Libadwaita theme reloading, links `~/.config/starship.toml -> starship/starship.toml`, initializes your dynamic palette via `apply_theme.py` (even in headless/TTY installs), and verifies the setup with `./doctor.sh`.

### Rice Health Doctor (`./doctor.sh`)

`./doctor.sh` inspects 45+ checkpoints across your setup and prints actionable remediation commands:
- **Environment & Session**: Arch/CachyOS detection, Wayland session status, Hyprland `>= 0.57` + native Lua `configerrors` check.
- **Binaries**: Core (`Hyprland`/`hyprctl`, `quickshell`, `awww`, `matugen`, `python3`, `jq`), Rice apps (`kitty`, `foot`, `btop`, `fastfetch`, `starship`, `fish`), and Desktop utilities (`grim`, `slurp`, `wl-clipboard`, `cliphist`, `brightnessctl`, `hypridle`, `hyprsunset`, `hyprpicker`, `pw-play`, `wpctl`, `cava`, `nmcli`, `bluetoothctl`).
- **Fonts & Cursors**: `Geist`, `JetBrainsMono Nerd Font`, and `Bibata-Modern-Ice`.
- **Config, Wiring & Theme Pipeline**: Lua modules, 5 GLSL shaders, `shell.qml`, Starship symlink, Kitty/Foot/Btop/Cava/Fastfetch/UWSM/Fontconfig/`.Xresources`, GTK4 GIO live-reload module, Veyra Glass SDDM theme, Steam CEF theming, custom templates, UI sound assets, foreign `/home/<user>` path leaks, `apply_theme.py` syntax compilation, and generated palette files (`hypr`, `hyprtoolkit`, `kitty`, `btop`, `gtk-4.0`, `starship`).
- **Live Daemons**: `Hyprland`, `quickshell`, `awww-daemon`, `hypridle`, `cliphist` watcher, and `pipewire` (gracefully skipped in TTY/CI).

Supports `--help`, `--no-color`, `--strict` (warnings exit `1`), and `--json` (machine-readable report).

---

## Dependencies

- **Core:** `hyprland` (`>= 0.57` with native Lua config), `quickshell`, `awww`, `matugen`, `python`, `python-aiohttp`, `jq`, `gcc`, `pkgconf`
- **Rice Apps & Theming:** `kitty`, `foot`, `btop`, `lazygit`, `fastfetch`, `starship`, `fish`, `qt5ct`, `qt6ct`
- **Desktop Utilities:** `grim`, `slurp`, `wl-clipboard`, `cliphist`, `brightnessctl`, `hypridle`, `hyprsunset`, `hyprpicker`, `pipewire` (`pw-play`), `wireplumber` (`wpctl`), `sound-theme-freedesktop`, `cava`, `networkmanager` (`nmcli`), `bluez-utils` (`bluetoothctl`)
- **Fonts & Cursors:** `ttf-jetbrains-mono-nerd`, `otf-geist` (AUR), `bibata-cursor-theme-bin` (AUR)

---

## Keybinds

| Shortcut | Action |
|---|---|
| `SUPER + Space` | App Launcher (`=math`, `:emoji`, `!g`, `!yt`, `!ddg`, `!gh`, `!aw`, `cb`, `>cmd`) |
| `SUPER + Tab` | Live Island Overview (workspace window thumbnails + tray) |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Instant native window toggle / workspace window cycle |
| `SUPER + \`` | Toggle dropdown Kitty scratchpad |
| `SUPER + T` / `SUPER + SHIFT + T` | Open Kitty / floating Kitty |
| `SUPER + E` | File manager |
| `SUPER + Return` | Code editor |
| `SUPER + W` | Browser |
| `SUPER + Q` | Close active window |
| `SUPER + F` / `SUPER + D` | Fullscreen / Maximize |
| `SUPER + ALT + Space` | Toggle floating |
| `SUPER + G` | Switch to Gaming workspace (hides top bar) |
| `SUPER + Z` | Veyra Settings |
| `SUPER + K` | Keybinds Manager |
| `SUPER + X` | Control Center |
| `SUPER + V` | Clipboard History |
| `SUPER + A` | Notifications Center |
| `SUPER + SHIFT + W` | Wallpaper Selector |
| `SUPER + ALT + S` / `Print` | Screenshot Widget (`Shift+Print` full screen, `Ctrl+Print` silent capture) |
| `SUPER + ALT + N` | Toggle Night Light (`hyprsunset`) |
| `SUPER + ALT + H` | Cycle GLSL Screen Shader (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`) |
| `SUPER + L` | Lock Screen |
| `SUPER + ALT + C` | Power Menu |
| `SUPER + R` | Restart Quickshell |
| `CTRL + ALT + D` | Dashboard (Updates, Quick Note, Quote) |
| `3-finger swipe` (left/right) | Switch workspaces |

---

## Directory Layout

```text
dotfiles/
├── install.sh                       # Safe, idempotent installer (--dry-run, --deps/--no-deps, --sddm, backups)
├── doctor.sh                        # Rice health, dependency, wiring & live daemon diagnostics
├── .Xresources                      # Bibata-Modern-Ice Xcursor configuration for XWayland apps
├── .config/
│   ├── hypr/                        # Hyprland 0.57+ Lua modules, animations, 5 GLSL shaders, hypridle, alt-tab
│   │   └── examples/                # Portable templates for userprefs.local.lua, monitors.lua, veyra-settings.lua
│   ├── quickshell/                  # Veyra shell (Island/Convex/Gaming bars, DesktopWidgets, Settings, GIO GTK4 reload, Theme engine, presets)
│   ├── kitty/                       # Kitty terminal config + fallback noctalia theme
│   ├── foot/                        # Foot terminal config (wired to dynamic noctalia theme)
│   ├── btop/                        # Btop system monitor config (wired to dynamic quickshell theme)
│   ├── cava/                        # Cava audio visualizer config
│   ├── fastfetch/                   # Fastfetch layout (dynamically colored from wallpaper)
│   ├── starship/                    # Starship prompt config using [palettes.quickshell]
│   ├── starship.toml                # Relative symlink -> starship/starship.toml
│   ├── fish/                        # Portable Fish shell config
│   ├── uwsm/                        # Wayland session env (GTK/Qt live reload, GIO_EXTRA_MODULES, cursor, defaults)
│   ├── fontconfig/                  # Font rendering & default Geist / JetBrainsMono Nerd Font aliases
│   └── systemd/user/                # Optional user units (steam-veyra-theme.service, fast-alt-tab.service)
├── .local/
│   ├── bin/
│   │   └── steam-veyra-theme        # Live Material You / Veyra CEF theme sync for Steam
│   └── share/veyra/
│       ├── custom_templates/        # Discord/Vesktop, Fastfetch, and Foot dynamic palette templates
│       ├── sddm-theme/              # Veyra Glass Qt6 SDDM theme + installer & wallpaper/palette sync script
│       └── settings_prefs.json.example  # Sanitized default Veyra shell preferences
├── assets/screenshots/              # Showcase desktop previews
├── LICENSE
└── README.md
```

---

## Credits

- Based on [**MinFlair**](https://github.com/t4lentles5/minflair) by [**@t4lentles5**](https://github.com/t4lentles5) — thank you for the original modular Hyprland + Quickshell foundation.
- Modified, extended, and maintained as **Veyra** by [**@An-deomi**](https://github.com/An-deomi).

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE), matching upstream [t4lentles5/minflair](https://github.com/t4lentles5/minflair).
