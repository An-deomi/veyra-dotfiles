# Veyra v2 Dotfiles

Daily-driver **CachyOS + Hyprland + Quickshell** rice with an **Indie Game / Neo-Cartoon + Pixel Art** aesthetic and live wallpaper theming via `matugen` + `awww` — forked from [**t4lentles5/minflair**](https://github.com/t4lentles5/minflair).

> [!IMPORTANT]
> **Requires Hyprland >= 0.57 (native Lua config).** Older `.conf`-based Hyprland releases are not supported.

<p align="center">
  <img src="assets/screenshots/veyra-showcase.gif" alt="Veyra v2 Animated Shell Showcase" width="100%" />
</p>

## Previews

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

---

## Highlights

- **Neo-Cartoon & Pixel Art UI**: Opaque Matugen-tinted surfaces, `2px` contrast outlines, hard-offset shadows, `100+` wallpaper-recolored pixel SVGs, an interactive **Pixel Shiero** mascot, Launcher clerk NPC, and a Gaming Mode Boss Arena banner.
- **Dynamic Island, Convex & Gaming Bars**: Switch between floating/flush Island capsules (with outward-pushing side pills), a connected Convex bezel frame, or auto-hidden Gaming mode (`SUPER + G`), plus a Smart Right Pill and an interactive **`SUPER + Tab` Overview** (live previews, drag-and-drop & keyboard workspace moves, quick close/float/pin controls, active/media badges, and right-click action bar).
- **Bento Control Center & Popups**: 2-column quick toggles, Smart Ethernet/VPN hero + Mic pill, lazy-loaded sub-pages, App Launcher (`SUPER + Space`), Wallpaper Carousel with the **Shiero Platformer Track** (`SUPER + SHIFT + W`), Clipboard Memory Deck (`SUPER + V`), Emote Dex (`SUPER + ,`), QuickNote (`CTRL + ALT + D`), and labeled Photo Mode capture/record (`Print`), plus optional [**rishot**](https://github.com/An-deomi/rishot) annotation capture (`SHIFT + Print`).
- **Settings Studio (`SUPER + Z`)**: Dual-pane rail navigation with 2-column Bento cards, sticky sub-tabs, `Ctrl+K` instant search, and a persisted **Simple | Advanced** mode toggle.
- **Hardened Lock Screen & Pixel SDDM (`veyra-glass`)**: `WlSessionLock` lock screen with reload/restart protection plus a matching Qt6 SDDM login theme synced to your wallpaper, avatar, and palette (with dot-matrix backdrop, perched pixel cat, and 3-heart HP bar).
- **Live Wallpaper-Driven Theming**: Zero-restart theming across GTK 3/4, Qt/KDE, Hyprland, Foot, Fastfetch (custom pixel-art cat logo), live-reloaded Cava, themed `cbonsai`, **7 built-in app templates** (`heroiclauncher`, `kitty`, `papirus-icons`, `steam`, `telegram`, `vscodium`, `zen-browser`), plus on-demand **Community Templates** from [**veyra-templates**](https://github.com/An-deomi/veyra-templates) (with app detection and per-template script-hook consent), 5 GLSL shaders, and 1-click Rice Profiles.
- **Laptop-Friendly & Extensible**: Zero-polling Quickshell architecture, Eco Visuals tiers, AC/battery rules, and drop-in [**Community Extensions**](docs/COMMUNITY_EXTENSIONS.md) (Island wings, desktop widgets via [**veyra-plugins**](https://github.com/An-deomi/veyra-plugins), app templates via [**veyra-templates**](https://github.com/An-deomi/veyra-templates), themes, and icon packs).

---

## App Theming (Built-in vs. Community)

Manage all app templates in **Settings Studio (`SUPER + Z`) → Theme Studio → App Templates**:

- **Built-in Templates (7):** `heroiclauncher`, `kitty` (with live `SIGUSR1` + multi-terminal OSC broadcast), `papirus-icons`, `steam` (CEF live sync), `telegram`, `vscodium`, and `zen-browser` — bundled directly with Veyra.
- **Community Templates (on-demand):** Install, update, and uninstall templates such as `antigravity`, `btop`, `lazygit`, `neovim`, `spicetify`, `starship`, and `veyra-pixel-steam` directly from [**An-deomi/veyra-templates**](https://github.com/An-deomi/veyra-templates) with zero background polling, automatic **App detected** badges (`requires`), color-slot overrides preserved across updates, and default-off per-template consent for script hooks.

---

## Veyra Ecosystem

| Repository | Purpose |
| :--- | :--- |
| [**veyra-plugins**](https://github.com/An-deomi/veyra-plugins) | On-demand community desktop widget plugins |
| [**veyra-templates**](https://github.com/An-deomi/veyra-templates) | On-demand community app-theming templates |
| [**veyra-pixel-steam**](https://github.com/An-deomi/veyra-pixel-steam) | Standalone indie-pixel Steam theme for Millennium |
| [**veyra-pixel-cursors**](https://github.com/An-deomi/veyra-pixel-cursors) | Matching pixel-art Xcursor & Hyprcursor theme |
| [**rishot**](https://github.com/An-deomi/rishot) | Veyra-themed screenshot annotation tool (`SHIFT + Print`) |

---

## Quick Start

```bash
git clone https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

./install.sh --dry-run   # preview changes without modifying anything
./install.sh --deps      # install Arch/CachyOS packages + deploy configs
# or: ./install.sh --no-deps  (deploy configs only, skips pacman/AUR & sudo)
./doctor.sh              # verify dependencies, wiring & live daemons
```

---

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

To sync edits from `$HOME` back into the repo and run leak/lint/unit checks, run `./scripts/sync-from-live.sh`.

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
│   ├── quickshell/                  # Veyra shell (Island/Convex/Gaming bars, ControlCenter, QuickNote, Settings, LockScreen, pixel SVGs, Tests)
│   ├── kitty/                       # Kitty config + fallback theme
│   ├── foot/                        # Foot config wired to dynamic noctalia palette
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
├── assets/screenshots/              # Showcase previews
├── LICENSE
└── README.md
```

</details>

---

## Credits

- Based on [**MinFlair**](https://github.com/t4lentles5/minflair) by [**@t4lentles5**](https://github.com/t4lentles5) — appreciate the original modular Hyprland + Quickshell base.
- Secondary annotation screenshot tool [**rishot**](https://github.com/An-deomi/rishot) is a Veyra-themed fork of [**Gakuseei/rishot**](https://github.com/Gakuseei/rishot) by [**@Gakuseei**](https://github.com/Gakuseei).
- Customized, extended, and maintained as **Veyra** by [**@An-deomi**](https://github.com/An-deomi).

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE), matching upstream [t4lentles5/minflair](https://github.com/t4lentles5/minflair).
