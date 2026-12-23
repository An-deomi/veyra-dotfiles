# Veyra v2 Dotfiles

My daily-driver **CachyOS + Hyprland `0.57+` (Lua) + Quickshell** setup, forked and heavily reworked from [**t4lentles5/minflair**](https://github.com/t4lentles5/minflair).

Everything pulls its palette straight from whatever wallpaper I'm using via `matugen` + `awww`. In **v2**, I trimmed out the bloat and leaned all the way into an **Indie Game / Neo-Cartoon + Pixel Art** look — chunky `2px` outlines, solid hard-offset shadows, snappy push buttons, and `95+` crisp `crispEdges` pixel icons — while keeping idle RAM/GPU light for laptop battery life.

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

## What's New in Veyra v2

- **Indie Game / Neo-Cartoon + Pixel Art UI**: Replaced generic flat/glass panels with opaque Matugen-tinted surfaces, `2px` contrast outlines, solid hard-offset shadows (`Card`, `VeyraButton`, `KeycapBadge`, `VeyraSwitch`, `VeyraScrollBar`), stepped `PixelBorderFrame` / `PixelSegmentedBar` widgets, pixel-ghost empty states, `100+` monochrome pixel SVGs recolored automatically with your wallpaper (including 4 new Photo Mode capture/record icons), full Pixel Mode parity across switches, SysMon segmented bars, and LockScreen chrome, improved muted text/icon contrast, Tab focus rings & `Accessible` roles on core controls, and the built-in `veyra-pixel` Rice Profile.
- **Pixel Companions & Arcade Moments**: Interactive **Pixel Shiero** mascot in the top bar (reacts to idle/sleepy/music/CPU stress, with pokeable deadpan speech bubbles and chirp SFX), a **Launcher NPC** clerk header, and a **Boss Arena** banner transition with chime SFX when entering or leaving Gaming mode.
- **Smart Island, Convex & Gaming Bars**:
  - Switch between **Island** (floating or flush top-attached capsules), **Convex** (connected bezel frame), or auto-hidden **Gaming** mode (`SUPER + G`).
  - Animated Veyra emblem (`QuickNote` button), live download readout pill, **Smart Right Pill** (shows album art + `CavaBars` when media is playing, or active workspace badge that opens `SUPER + Tab` Overview when idle), smooth outward pushing of side pills as the center capsule expands, an interactive `SUPER + Tab` Overview (drag-and-drop & keyboard window moves, `+ New Workspace` drop target, quick close/float/pin controls, active/media badges, and right-click action bar), plus an optional Pomodoro focus clock popup and subtle backdrop dim.
- **Compact 2-Column Control Center (`SUPER + X`)**: Tightened into Bento quick toggles (`DND`, `Night Light`, `Caffeine`, `Game Mode`, `Eco Visuals`), a **Smart Ethernet / VPN** hero tile paired with a **Mic** mute pill, power profile/battery charge limit cards with custom pixel icons, and **lazy-loaded** **Wi-Fi**, **VPN & Ethernet** (live VPN IP/profiles + Proton VPN launcher + Ethernet speed/gateway/MAC), **Hotspot** (`SUPER + H`), **Bluetooth**, **Battery**, **Audio**, and **Shaders** sub-pages.
- **Wallpaper Carousel (`SUPER + SHIFT + W`)**: Browse wallpapers with live favorites filtering, `awww` grow transitions, crop/resize controls, instant Matugen theme generation, and the interactive **Shiero Platformer Track** scrubber — a 2× Pixel Shiero runner that flips & hops along the rail, deduplicated favorite pixel pips inside the track, hover filename previews, and glowing pixel heart eyes when landing on favorited wallpapers.
- **Responsive Settings Studio (`SUPER + Z`)**: Overhauled heavy pages (`Hyprland`, `Bar`, `Displays & Window Rules`, modular `Theme Studio` tabs, `Personalization`, `Power`, `Input`, `Integrations`, `Startup`, `Default Apps`) into 2-column Bento grids with sticky sub-tabs and a persisted **Simple | Advanced** sidebar toggle (with `Ctrl+K` search auto-revealing advanced sections) so you aren't endlessly scrolling.
- **Standalone QuickNote (`CTRL + ALT + D`) & Popups**: Lightweight auto-saving scratchpad + Neo-Cartoon **Launcher** (`SUPER + Space`), **Clipboard History** (`SUPER + V`), **Emoji Picker** (`SUPER + ,`), **Notifications Center** (`SUPER + A`), **Keybinds Manager** (`SUPER + K`), and labeled **Photo Mode** Screenshot / Recorder (`Print` / `SUPER + ALT + S`) with distinct pixel icons for every capture and record mode.
- **Hardened LockScreen + Pixel Art SDDM (`veyra-glass`)**:
  - `WlSessionLock` lockscreen pauses Quickshell hot-reloads and blocks `Super + R` restarts while locked so Hyprland never drops the lock surface.
  - Matching Qt6 SDDM theme (`~/.local/share/veyra/sddm-theme/`) that syncs your wallpaper, `~/.face` avatar, and Matugen colors — complete with a `32px` pixel dot-matrix backdrop, arcade corner brackets, floating pixel sprites, a perched pixel cat, a 3-heart HP bar on wrong passwords, pixel password gems, and a Caps Lock badge.
- **Live App Color Templates (`apply_theme.py` & modular `template_engine.py`)**:
  - Split into clean `template_registry`, `template_renderer`, and `template_apply` modules behind the backward-compatible `template_engine.py` facade/CLI.
  - **GTK 3 & GTK 4 / Libadwaita**: Zero-restart CSS reload using `colorreload-gtk-module` + compiled `libgioveyracss.so` via `GIO_EXTRA_MODULES`.
  - **Qt5 / Qt6 / KDE**, **Hyprland** (`colors.local.lua` + `hyprtoolkit.conf`), **Kitty** (`SIGUSR1`), **Foot** (live OSC broadcast), **Fastfetch** (with custom pixel-art cat ASCII logo), **Starship**, **Btop**, **LazyGit**, **Neovim**, and toggleable app packs (**Zen Browser**, **Spicetify**, **Heroic**, **Papirus** folders, **Telegram**, **VSCodium**, **Discord/Vesktop**, **Antigravity**, and live **Steam CEF** via `steam-veyra-theme`).
  - Built-in presets (`orange window`, `blue miku`, `girl black and white`, `miku red`, `zelda`), `10` Material You schemes, `5` GLSL screen shaders (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`), and 1-click **Rice Profiles**.
- **Battery-Friendly Laptop Tuning**: Zero-polling Quickshell architecture (native UPower `PowerProfiles` signals, IPC-pushed brightness & recorder state, `LazyLoader` inactive bar/visualizer surfaces and Control Center subpages, and on-demand `SysMonPanel` telemetry), Intel-first `AQ_DRM_DEVICES`, battery eco `screen_shader` disabling, automatic AC/battery visual rules, `3` Eco Visuals tiers (`Light`, `Blur Off`, `Max Eco`), smart battery dimming, `hypridle` sleep/lock timers, UI sound effects, and a cached fast-startup Fish config.

---

## Community Extensions

Want to hack on it without touching core shell files? Check out [**docs/COMMUNITY_EXTENSIONS.md**](docs/COMMUNITY_EXTENSIONS.md) — Veyra automatically picks up drop-ins under `~/.local/share/veyra/` (and stays at zero idle cost when folders are empty):

- **Island Wings** (`plugins/wings/<id>/manifest.json`): Drop in your own QML widget on the left or right bar slot.
- **App Color Templates** (`templates/<id>/manifest.json` or `custom_templates/<id>/template.json`): Declarative Noctalia/Matugen palettes with `replace` or marker `block` outputs and per-slot overrides in Theme Studio.
- **Themes & Icon Packs** (`themes/<id>/manifest.json`): Shareable dark/light palettes, token tweaks, and custom SVG icon overrides.

---

## Quick Start

```bash
git clone https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

# Preview everything install.sh will touch without making changes
./install.sh --dry-run

# Install Arch/CachyOS packages + deploy configs
./install.sh --deps

# Or deploy configs only (skips pacman/AUR & sudo)
./install.sh --no-deps

# Deploy configs + install the pixel Veyra Glass SDDM theme (uses sudo)
./install.sh --no-deps --sddm

# Run the health & wiring doctor anytime
./doctor.sh

# Sync local edits from $HOME back into the repo and run leak/lint/unit tests
./scripts/sync-from-live.sh
```

### Installer Flags (`./install.sh`)

- `--dry-run` (`-n`): Show backups, copied files, and build steps without modifying anything.
- `--yes` (`-y`): Auto-accept prompts.
- `--deps` / `--no-deps`: Install missing `pacman`/AUR packages or skip system package checks completely.
- `--sddm`: Sync wallpaper/palette and install `~/.local/share/veyra/sddm-theme/` into `/usr/share/sddm/themes/veyra-glass` (uses `sudo`).
- `--backup-dir <dir>`: Override backup location (defaults to `~/.local/share/veyra-backups/<timestamp>/`).

`install.sh` backs up existing configs before writing, preserves your machine-local files (`~/.config/hypr/{userprefs.local.lua,monitors.lua,veyra-settings.lua,keybinds_custom.lua,windowrules.local.lua}`, `~/.config/quickshell/hotspot_backend.json`, `~/.local/share/veyra/todo.json`, `~/.local/state/veyra/settings_prefs.json`), compiles `~/.local/lib/veyra-gio-modules/libgioveyracss.so`, links `~/.config/starship.toml`, runs `apply_theme.py`, and finishes with `./doctor.sh`.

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

---

## Dependencies

- **Core:** `hyprland` (`>= 0.57` with Lua config support), `quickshell`, `awww`, `matugen`, `python`, `python-aiohttp`, `python-pam`, `python-dbus`, `python-gobject`, `jq`, `gcc`, `pkgconf`
- **Terminals, Shell & Apps:** `kitty`, `foot`, `btop`, `lazygit`, `fastfetch`, `starship`, `fish`, `qt5ct`, `qt6ct`
- **Desktop Utilities:** `grim`, `slurp`, `wf-recorder`, `tesseract`, `tesseract-data-eng`, `imagemagick`, `wl-clipboard`, `cliphist`, `libnotify` (`notify-send`), `playerctl`, `brightnessctl`, `power-profiles-daemon` (skipped by `install.sh` if `tlp` or `tuned` is installed), `hypridle`, `hyprsunset`, `hyprpicker`, `pipewire` (`pw-play`), `wireplumber` (`wpctl`), `sound-theme-freedesktop`, `cava`, `networkmanager` (`nmcli`), `iw`, `udiskie`, `bluez-utils` (`bluetoothctl`), `linux-wifi-hotspot` (AUR)
- **Fonts & Cursor:** `ttf-jetbrains-mono-nerd`, `otf-geist` (AUR), `bibata-cursor-theme-bin` (AUR)

---

## Keybinds

| Shortcut | Action |
|---|---|
| `SUPER + Space` | App Launcher (`=math`, `:emoji`, `!g`, `!yt`, `!ddg`, `!gh`, `!aw`, `cb`, `>cmd`) |
| `SUPER + Tab` | Live Island Overview (workspace thumbnails + system tray) |
| `ALT + Tab` / `ALT + SHIFT + Tab` | Instant window toggle / workspace cycle |
| `SUPER + \`` | Dropdown scratchpad terminal |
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
| `SUPER + ALT + S` / `Print` | Screenshot Widget (`Shift + Print` full screen, `Ctrl + Print` silent) |
| `SUPER + ALT + N` | Toggle Night Light (`hyprsunset`) |
| `SUPER + ALT + H` | Cycle GLSL Screen Shader (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`) |
| `SUPER + L` | Lock Screen |
| `SUPER + ALT + C` | Power Menu |
| `SUPER + R` | Restart Quickshell |
| `CTRL + ALT + D` | Quick Note |
| `3-finger swipe` (left / right) | Switch workspaces |

---

## Directory Layout

```text
dotfiles/
├── install.sh                       # Idempotent installer (--dry-run, --deps/--no-deps, --sddm, backups)
├── doctor.sh                        # Dependency, wiring, leak & live daemon health checker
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
│   ├── cava/                        # Cava audio visualizer config
│   ├── fastfetch/                   # Fastfetch layout + wallpaper colors
│   ├── starship/                    # Starship prompt using [palettes.quickshell]
│   ├── starship.toml                # Relative symlink -> starship/starship.toml
│   ├── fish/                        # Portable Fish config & functions
│   ├── uwsm/                        # Wayland session env (Qt/GTK reload, GIO_EXTRA_MODULES, cursor)
│   ├── fontconfig/                  # Geist + JetBrainsMono Nerd Font defaults
│   ├── autostart/                   # User XDG autostart overrides (cachy-update tray delay, nm/blueman off)
│   └── systemd/user/                # Optional user units (steam-veyra-theme.service, fast-alt-tab.service)
├── .local/
│   ├── bin/
│   │   └── steam-veyra-theme        # Live Material You / Veyra CEF theme sync for Steam
│   └── share/veyra/
│       ├── custom_templates/        # Antigravity, Discord/Vesktop, Fastfetch, and Foot templates
│       ├── sddm-theme/              # Pixel Art & Neo-Cartoon Qt6 SDDM theme + pixel SVGs + installer
│       └── settings_prefs.json.example  # Sanitized default Veyra v2 shell preferences
├── assets/screenshots/              # Showcase previews
├── LICENSE
└── README.md
```

---

## Credits

- Based on [**MinFlair**](https://github.com/t4lentles5/minflair) by [**@t4lentles5**](https://github.com/t4lentles5) — appreciate the original modular Hyprland + Quickshell base.
- Customized, extended, and maintained as **Veyra** by [**@An-deomi**](https://github.com/An-deomi).

## License

GNU General Public License v3.0 (GPL-3.0) — see [LICENSE](LICENSE), matching upstream [t4lentles5/minflair](https://github.com/t4lentles5/minflair).
