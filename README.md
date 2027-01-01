<div align="center">

<p>
  <img src="assets/veyra-shiero-logo.png" alt="Pixel Shiero — Ginger Tabby Companion" width="76" height="76" />
  &nbsp;&nbsp;
  <img src="assets/veyra-ren-logo.png" alt="Pixel Ren — Veyra Mascot" width="92" height="92" />
  &nbsp;&nbsp;
  <img src="assets/veyra-kuro-logo.png" alt="Pixel Kuro — Midnight Tuxedo Companion" width="76" height="76" />
</p>

# Veyra

A personal Hyprland 0.57+ and Quickshell desktop built to feel calm when you're working and playful when you're not — without making you live inside config files.

![Hyprland >= 0.57 Lua](https://img.shields.io/badge/Hyprland-%3E%3D%200.57%20Lua-58a6ff?style=flat-square&labelColor=181c28)
![Shell Quickshell](https://img.shields.io/badge/Shell-Quickshell-4ee2c0?style=flat-square&labelColor=181c28)
![App Templates 8 Built-in · 10 Catalog](https://img.shields.io/badge/App%20Templates-8%20Built--in%20%C2%B7%2010%20Catalog-58a6ff?style=flat-square&labelColor=181c28)
![Tests 129 Unit Tests](https://img.shields.io/badge/Tests-129%20Unit%20Tests-4ee2c0?style=flat-square&labelColor=181c28)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-58a6ff?style=flat-square&labelColor=181c28)](LICENSE)

[Tour](#a-quick-tour) · [Daily Use](#what-it-feels-like-to-use) · [Companions](#shiero-and-kuro) · [Quick Start](#quick-start) · [Reference](#reference) · [Ecosystem](#veyra-ecosystem)

</div>

<p align="center">
  <img src="assets/screenshots/veyra-showcase.gif" alt="Veyra Animated Desktop Showcase" width="100%" />
</p>

> [!IMPORTANT]
> Requires **Hyprland >= 0.57** with native Lua configuration support (older `.conf`-based Hyprland releases won't work). Tested on Arch and CachyOS across Intel, AMD, NVIDIA, and hybrid laptop setups.

---

## A Quick Tour

<p align="center">
  <img src="assets/screenshots/veyra-desktop.png" alt="Veyra Desktop with Live Pixel Widgets" width="100%" />
</p>

The home desktop in Pixel Mode: the Dynamic Island top bar paired with live desktop widgets — spinning vinyl player, Koi Tank terrarium, Cyber-Deck system monitor, Damascus pixel weather, live lunar phase diorama, Pomodoro lamp, and audio bars — all automatically colored from the current wallpaper.

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-settings.png" alt="Veyra Settings Studio" width="100%" />
      <br />
      <sub><strong>Settings Studio (<code>SUPER + Z</code>)</strong> — Tune monitors, blur, animations, themes, and lock screen options with <code>Ctrl+K</code> search.</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-control-center.png" alt="Veyra Control Center" width="100%" />
      <br />
      <sub><strong>Control Center (<code>SUPER + X</code>)</strong> — Quick toggles for Wi-Fi, Bluetooth, Hotspot, VPN, screen shaders, Game Mode, and Pixel Mode.</sub>
    </td>
  </tr>
</table>

<details>
<summary><strong>More UI shots — Launcher, Wallpaper Carousel &amp; Lock Screen Editor</strong></summary>

<br />

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-launcher.png" alt="Veyra App Launcher with Pixel Clerk" width="100%" />
      <br />
      <sub><strong>App Launcher (<code>SUPER + Space</code>)</strong> — Search apps, run <code>=math</code>, pick <code>:emoji</code>, browse clipboard history (<code>cb</code>), or use web bangs.</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-wallpaper.png" alt="Veyra Wallpaper and Video Carousel" width="100%" />
      <br />
      <sub><strong>Wallpaper &amp; Video Carousel (<code>SUPER + SHIFT + W</code>)</strong> — Switch static images or <code>.mp4</code>/<code>.webm</code> video wallpapers with instant palette extraction.</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/screenshots/veyra-lock-editor.png" alt="Veyra Unlocked Lock Screen Editor" width="94%" />
  <br />
  <sub><strong>Lock Screen Editor (<code>Settings -&gt; Lock Screen</code>)</strong> — Drag your clock, login box, and desktop widgets around on a live preview without locking your session.</sub>
</p>

</details>

---

## What It Feels Like to Use

Most Hyprland setups make you pick a lane — either a super clean minimal shell or an expressive pixel-art rice — and then expect you to edit dotfiles every time you plug in a monitor or want a different animation curve. Veyra grew out of wanting both, with a proper UI for everything you actually touch day to day.

### Switch the mood in one click
Flip **Pixel Mode** in the Control Center (or during the short First-Run Welcome Wizard) to swap between a smooth, soft-rounded desktop and a crisp indie pixel-art look with `2px` outlines, hard shadows, custom pixel icons, and animated cursors from [veyra-pixel-cursors](https://github.com/An-deomi/veyra-pixel-cursors). You can also switch between three bar layouts (Dynamic Island, Convex Bar, or an auto-hidden Gaming Bar), rearrange widgets visually in the Bar Blueprint Editor, and hide noisy tray apps from *Clock & Tray*.

### Change a wallpaper, watch everything follow
Pick any image or `.mp4`/`.webm` video wallpaper and Matugen updates the whole desktop live — GTK 3 and GTK 4 apps, Qt/KDE apps, Hyprland borders, Kitty, Foot, Starship, Btop, Cava, Fastfetch, your lock screen, and the matching Qt6 **Veyra Glass SDDM** login screen. Eight app templates ship built in (`gtk_pixel`, `kitty`, `steam`, `zen-browser`, `vscodium`, `telegram`, `heroiclauncher`, `papirus-icons`), and ten more live in [veyra-templates](https://github.com/An-deomi/veyra-templates) as 1-click installs with automatic app detection. You can also save whole setups as Rice Profiles and swap back anytime.

### Tune Hyprland without opening a text editor
Press `SUPER + Z` to open **Settings Studio**. Display arrangement has a visual monitor preview and a 15-second auto-revert timer so a bad resolution never leaves you staring at a black screen. Blur styles, animation presets, keyboard layouts, touchpad gestures, Hypridle sleep timers, workspaces, GPU profiles, and even health checks (`doctor.sh`) and 1-click updates all live in the UI.

### A lock screen you can actually arrange
Open **Settings -> Lock Screen -> Open Lock Screen Editor** (or run `qs ipc call lockScreen toggleEdit`) to drag your clock, login box, and any installed [veyra-plugins](https://github.com/An-deomi/veyra-plugins) widget — like Pixel Moon, Pixel Terrarium, Pixel Weather, or Vinyl Player — with `16px` grid snapping and center guides. You can choose between a Regular or slim Compact login card, dial in opacity, pick a dedicated lock wallpaper, set an optional passwordless grace period (`0-60s`, automatically revoked on suspend), toggle 2-click power pills, and push the whole look straight to SDDM in one click without `sudo`.

### Built for laptops and gaming too
Hit `SUPER + G` to jump into a clean Gaming workspace that hides the bar and pauses background eye candy. On battery, Smart Eco Visuals automatically dials back heavy blur and animations while keeping idle CPU usage around `1-2%`. And when you're trying Veyra out, `install.sh` backs up your existing configs first, auto-detects your GPU and keyboard layout, and supports `--dry-run`, `--only`/`--skip`, `--update`, and `--rollback`.

---

## Shiero and Kuro

Two 16-frame pixel cats can perch on your top bar or float anywhere on screen as a click-through overlay: **Shiero** (ginger tabby) and **Kuro** (midnight tuxedo).

<p align="center">
  <img src="assets/screenshots/companions-showcase.png" alt="Shiero and Kuro 16-Frame Pixel Companion Cats" width="92%" />
</p>

They react on their own to music playback, rain, late-night sessions, battery saver, and CPU spikes, and they respond when you interact with them:

- **Click** to make them hop and say something contextual.
- **Double-click** for pets, purring, and floating pixel hearts.
- **Middle-click** to toss a ball of yarn.
- **Scroll on the cat** to hand over a fish treat.
- **Right-click** to toggle nap mode in the bar, or open the quick menu (switch cat, actions, `1x-3x` scale, backdrop, lock) when floating.

---

## Quick Start

### One-line install (recommended)

```bash
curl -fsSL https://raw.githubusercontent.com/An-deomi/veyra-dotfiles/main/bootstrap.sh | bash -s -- --deps
```

### Manual clone (preview first or pick components)

```bash
git clone --depth 1 https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

# Preview everything without touching a single file
./install.sh --dry-run

# Full install on Arch / CachyOS (installs packages + detects GPU, UWSM & keyboard)
./install.sh --deps

# Deploy configs only (skips pacman/AUR and sudo)
./install.sh --no-deps

# Keep your own terminal/shell and install only Hyprland + Quickshell
./install.sh --only hypr,quickshell

# Check that everything is wired cleanly
./doctor.sh
```

> [!TIP]
> Run `./install.sh --update` later to pull updates without overwriting your personal settings, or `./install.sh --rollback` to restore your previous configs from `~/.local/share/veyra-backups/`.

---

## Reference

<details>
<summary><strong>Under the Hood (Architecture &amp; Technical Details)</strong></summary>

- **Hyprland 0.57+ Lua Compositor:** Native Lua modules under `.config/hypr/` supporting all 11 Hyprland 0.57 blur variants (`kawase`, `frost`, `acrylic`, `prism`, `aurora`, `haze`, `drops`, `water`, `ripple`, `heat_shimmer`, `fluid_jar`), 5 animation presets (*Expressive*, *Snappy*, *Silk*, *Neo-Bounce*, *Minimal*), 7 bezier curves, window/workspace/layer animation styles, wraparound, and 5 live GLSL screen shaders (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`).
- **Live Theming Pipeline:** `apply_theme.py` uses Matugen plus OKLab dark surface tinting (*Off / Subtle / Rich*). Live GTK 4 / Libadwaita reloads are handled by a small compiled GIO module (`~/.local/lib/veyra-gio-modules/libgioveyracss.so`), GTK 3 reloads via `colorreload-gtk-module`, Qt6 via KDE plasma platform theme notifications, and Steam via an optional live CEF theming daemon (`steam-veyra-theme.service`).
- **Session & Hardware Portability:** UWSM-compatible Wayland environment with machine-local overrides in `~/.config/uwsm/env.local` and `~/.config/hypr/userprefs.local.lua`, GPU profile switching (`auto`, Intel+NVIDIA, AMD+NVIDIA, NVIDIA-only), and Hypridle controls including *Auto-Dim Before Lock* and *Only Auto-Suspend on Battery*.
- **Lean Native Helpers:** Zero-dependency C helpers for telemetry (`veyra-sysmon`) and StatusNotifierWatcher (`veyra-sni-watcher`), compiled automatically on demand into `~/.local/bin/`.
- **Lock <-> SDDM Sync:** `sync-sddm-wallpaper.sh` reads `colorscheme.json` and `settings_prefs.json` (preferring `lockScreenCustomWallpaper` over the desktop wallpaper, with `ffmpeg` first-frame extraction for video wallpapers) and writes synced `theme.conf` + `background.jpg` + `avatar.jpg` passwordlessly into `/usr/share/sddm/themes/veyra-glass/` once initialized by `install-sddm.sh`.

</details>

<details>
<summary><strong>Keybinds Cheat Sheet</strong></summary>

| Shortcut | Action |
|---|---|
| `SUPER + Space` | App Launcher (`=math`, `:emoji`, `!g`, `!yt`, `!ddg`, `!gh`, `!aw`, `cb`, `>cmd`) |
| `SUPER + Tab` | Live Island Overview (drag-and-drop workspaces, quick controls & tray) |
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
| `SUPER + SHIFT + W` | Wallpaper & Video Selector |
| `SUPER + ALT + S` / `Print` | Screenshot Widget (`Shift + Print` launches [rishot](https://github.com/An-deomi/rishot), `Ctrl + Print` silent) |
| `SUPER + ALT + N` | Toggle Night Light (`hyprsunset`) |
| `SUPER + ALT + H` | Cycle GLSL Screen Shader (`Bloom`, `Vibrance`, `Film Grain`, `CRT`, `Warm`) |
| `SUPER + L` | Lock Screen |
| `SUPER + ALT + C` | Power Menu |
| `SUPER + R` | Restart Quickshell |
| `CTRL + ALT + D` | Quick Note |
| `3-finger swipe` (left / right) | Switch workspaces |

</details>

<details>
<summary><strong>Installer Flags, Guarantees &amp; Optional Daemons</strong></summary>

### Installer Flags (`./install.sh`)

- `--dry-run` (`-n`): Show backups, copied files, auto-detected hardware, and build steps without modifying anything.
- `--yes` (`-y`): Auto-accept prompts.
- `--deps` / `--no-deps`: Install missing `pacman`/AUR packages or skip system package checks completely.
- `--only <csv>` / `--skip <csv>`: Deploy only selected components (or skip ones you manage yourself, e.g. `--skip fish,kitty,starship`).
- `--no-autodetect`: Skip automatic GPU topology, UWSM, and keyboard layout detection on fresh installs.
- `--update`: Pull latest changes (`git pull --ff-only`), redeploy safely without touching local files, and reload Hyprland + `hypridle`.
- `--rollback [latest|list|<snapshot>]`: List or restore previous backups from `~/.local/share/veyra-backups/`.
- `--sddm`: Sync wallpaper/palette and install `~/.local/share/veyra/sddm-theme/` into `/usr/share/sddm/themes/veyra-glass` (uses `sudo`).
- `--backup-dir <dir>`: Override backup location (defaults to `~/.local/share/veyra-backups/<timestamp>/`).

`install.sh` backs up existing configs before writing, auto-detects GPU topology / UWSM / keyboard layout on fresh installs, auto-installs [veyra-pixel-cursors](https://github.com/An-deomi/veyra-pixel-cursors) (`Veyra-Pixel-Dark`, falling back to `Bibata-Modern-Ice` offline), preserves machine-local files (`~/.config/hypr/{userprefs.local.lua,monitors.lua,veyra-settings.lua,keybinds_custom.lua,windowrules.local.lua}`, `~/.config/uwsm/env.local`, `~/.config/quickshell/hotspot_backend.json`, `~/.local/share/veyra/todo.json`, `~/.local/state/veyra/settings_prefs.json`), compiles `~/.local/lib/veyra-gio-modules/libgioveyracss.so`, runs `apply_theme.py`, and finishes with `./doctor.sh`.

To sync edits from `$HOME` back into the repo and run leak/lint/unit checks (129 Python unit tests + `qmllint` + `luac` + `shellcheck`), run `./scripts/sync-from-live.sh`.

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

`./doctor.sh` runs **54** checks across 8 categories (and can also be launched directly from **Settings Studio -> About System -> Run Health Check**):

- **Environment & Session (3):** OS/distribution, active Wayland session, Hyprland `>= 0.57` Lua support.
- **Core Binaries (7):** `hyprland`/`hyprctl`, `quickshell`, `awww`, `matugen`, `python3`, `python-pam` (lock auth), `jq`.
- **Rice Apps (6):** `kitty`, `foot`, `btop`, `fastfetch`, `starship`, `fish`.
- **Desktop Utilities (13):** `grim`, `slurp`, `wl-clipboard`, `cliphist`, `brightnessctl`, `hypridle`, `hyprsunset`, `hyprpicker`, `pw-play`, `wpctl`, `cava`, `nmcli`, `bluetoothctl`.
- **Fonts & Cursors (3):** `Geist`, `JetBrainsMono Nerd Font`, `Veyra-Pixel-Dark` (or `Bibata-Modern-Ice` fallback).
- **Config & Wiring (14):** Hyprland Lua config, local prefs, GLSL shaders, Quickshell `shell.qml`, Starship symlink, Kitty config & theme, Fastfetch config, rice extras & session env, GTK 4 live-reload GIO module, Veyra Glass SDDM theme, Steam CEF live theming, custom templates, Veyra & UI sound assets, portable paths check.
- **Theme Pipeline (2):** `apply_theme.py` compile check and generated palette targets.
- **Live Daemons (6):** Hyprland, Quickshell (Veyra bar), `awww-daemon`, `hypridle`, `cliphist` watcher, `pipewire`.

</details>

<details>
<summary><strong>Full Dependencies</strong></summary>

- **Core:** `hyprland` (`>= 0.57` with Lua config support), `quickshell`, `awww`, `matugen`, `python`, `python-aiohttp`, `python-pam`, `python-dbus`, `python-gobject`, `jq`, `gcc`, `pkgconf`
- **Terminals, Shell & Apps:** `kitty`, `foot`, `btop`, `lazygit`, `fastfetch`, `starship`, `fish`, `qt5ct`, `qt6ct`
- **Desktop Utilities:** `grim`, `slurp`, `wf-recorder`, `tesseract`, `tesseract-data-eng`, `imagemagick`, `wl-clipboard`, `cliphist`, `libnotify` (`notify-send`), `playerctl`, `brightnessctl`, `power-profiles-daemon` (skipped by `install.sh` if `tlp` or `tuned` is installed), `hypridle`, `hyprsunset`, `hyprpicker`, `pipewire` (`pw-play`), `wireplumber` (`wpctl`), `sound-theme-freedesktop`, `cava`, `networkmanager` (`nmcli`), `iw`, `udiskie`, `bluez-utils` (`bluetoothctl`), `linux-wifi-hotspot` (AUR)
- **Fonts & Cursors:** `ttf-jetbrains-mono-nerd`, `otf-geist` (AUR), [veyra-pixel-cursors](https://github.com/An-deomi/veyra-pixel-cursors) (auto-installed by `install.sh`), `bibata-cursor-theme-bin` (AUR fallback)
- **Optional Extras:** [**rishot**](https://github.com/An-deomi/rishot) (Veyra-themed annotation screenshot tool used by `SHIFT + Print`; install with `curl -fsSL https://raw.githubusercontent.com/An-deomi/rishot/main/install.sh | sh`)

</details>

<details>
<summary><strong>Directory Layout</strong></summary>

```text
dotfiles/
├── bootstrap.sh                     # 1-line remote shallow-clone + install wrapper
├── install.sh                       # Idempotent installer (--dry-run, --deps, --only/--skip, --update, --rollback, --sddm)
├── doctor.sh                        # 54-check dependency, wiring, leak & live daemon health checker
├── docs/
│   └── COMMUNITY_EXTENSIONS.md      # Guide for drop-in widgets, app templates, and themes/icon packs
├── scripts/
│   └── sync-from-live.sh            # Sync $HOME edits into repo + run leak scan, check.sh & hyprctl checks
├── .Xresources                      # Default Xcursor config for XWayland
├── .config/
│   ├── hypr/                        # Hyprland 0.57+ Lua modules, animations, 5 GLSL shaders, hypridle, alt-tab
│   │   └── examples/                # Templates for userprefs.local.lua, monitors.lua, veyra-settings.lua
│   ├── quickshell/                  # Veyra shell (Island/Convex/Gaming bars, Settings Studio, ControlCenter, Launcher, Shiero & Kuro, LockScreen, 129-test suite)
│   ├── kitty/                       # Kitty config + fallback theme
│   ├── foot/                        # Foot config wired to dynamic veyra palette
│   ├── btop/                        # Btop config wired to dynamic quickshell theme
│   ├── cava/                        # Live-themed Cava audio visualizer config
│   ├── fastfetch/                   # Fastfetch layout + custom pixel-art cat ASCII logo
│   ├── starship/                    # Starship prompt using [palettes.quickshell]
│   ├── starship.toml                # Relative symlink -> starship/starship.toml
│   ├── fish/                        # Portable Fish config & functions
│   ├── uwsm/                        # GPU-agnostic Wayland session env (+ env.local override support)
│   ├── fontconfig/                  # Geist + JetBrainsMono Nerd Font defaults
│   ├── autostart/                   # User XDG autostart overrides
│   └── systemd/user/                # Optional user units (steam-veyra-theme.service, fast-alt-tab.service)
├── .local/
│   ├── bin/
│   │   └── steam-veyra-theme        # Live Material You / Veyra CEF theme sync for Steam
│   └── share/veyra/
│       ├── plugins/                 # 8 bundled desktop/lock-screen widget plugins (nordic-weather, pixel-clock, pixel-focus, pixel-sysmon, pixel-visualizer, pixel-weather, quest-notes, vinyl-player)
│       ├── sddm-theme/              # Pixel Art & Neo-Cartoon Qt6 SDDM theme + installer & Lock <-> SDDM sync script
│       └── settings_prefs.json.example  # Sanitized default Veyra shell preferences
├── assets/
│   ├── veyra-shiero-logo.png        # Pixel Shiero mascot icon
│   ├── veyra-ren-logo.png           # Pixel Ren mascot icon
│   ├── veyra-kuro-logo.png          # Pixel Kuro mascot icon
│   └── screenshots/                 # Showcase GIF, desktop/UI screenshots & Shiero/Kuro strip
├── LICENSE
└── README.md
```

</details>

---

## Veyra Ecosystem

| Repository | Description |
| :--- | :--- |
| **[veyra-dotfiles](https://github.com/An-deomi/veyra-dotfiles)** | **Hyprland (Lua) + Quickshell desktop shell & live-themed dotfiles** |
| [veyra-plugins](https://github.com/An-deomi/veyra-plugins) | On-demand community desktop & lock-screen widget plugins (11 plugins) |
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
