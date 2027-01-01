<div align="center">

<p>
  <img src="assets/veyra-shiero-logo.png" alt="Pixel Shiero — Ginger Tabby Companion" width="76" height="76" />
  &nbsp;&nbsp;
  <img src="assets/veyra-ren-logo.png" alt="Pixel Ren — Veyra Mascot" width="92" height="92" />
  &nbsp;&nbsp;
  <img src="assets/veyra-kuro-logo.png" alt="Pixel Kuro — Midnight Tuxedo Companion" width="76" height="76" />
</p>

# Veyra

**Minimal and sleek when you want focus. Indie pixel art when you want soul. All configured from the UI — no config files required.**

A daily-driver **Hyprland 0.57+ (Lua) + Quickshell** desktop with live wallpaper-to-everything theming, interactive pixel cat companions, and a full Settings Studio that lets you tune your entire compositor without opening a code editor.

![Hyprland >= 0.57 Lua](https://img.shields.io/badge/Hyprland-%3E%3D%200.57%20Lua-58a6ff?style=flat-square&labelColor=181c28)
![Shell Quickshell](https://img.shields.io/badge/Shell-Quickshell-4ee2c0?style=flat-square&labelColor=181c28)
![App Templates 8 Built-in · 10 Catalog](https://img.shields.io/badge/App%20Templates-8%20Built--in%20%C2%B7%2010%20Catalog-58a6ff?style=flat-square&labelColor=181c28)
![Tests 129 Unit Tests](https://img.shields.io/badge/Tests-129%20Unit%20Tests-4ee2c0?style=flat-square&labelColor=181c28)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-58a6ff?style=flat-square&labelColor=181c28)](LICENSE)

[Showcase](#showcase) · [Why Veyra](#what-veyra-is-best-at) · [Companions](#meet-shiero--kuro) · [Quick Start](#quick-start) · [Reference](#reference) · [Ecosystem](#veyra-ecosystem)

</div>

<p align="center">
  <img src="assets/screenshots/veyra-showcase.gif" alt="Veyra Animated Desktop Showcase" width="100%" />
</p>

> [!IMPORTANT]
> **Requires Hyprland >= 0.57 (native Lua config).** Older `.conf`-based Hyprland releases are not supported. Works on Arch / CachyOS desktops & laptops across **Intel**, **AMD (Ryzen + AMDGPU)**, **NVIDIA**, and **hybrid GPU** setups.

---

## Showcase

<table>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-desktop.png" alt="Veyra Pixel Mode Desktop with Live Widgets and Kuro" width="100%" />
      <sub><strong>Desktop &amp; Live Widgets</strong> — Pixel Mode Island bar, spinning vinyl deck, pixel weather, Pomodoro lamp, live audio bars &amp; Kuro.</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-settings.png" alt="Veyra Settings Studio" width="100%" />
      <sub><strong>Veyra Settings Studio (<code>SUPER + Z</code>)</strong> — Simple &amp; Advanced modes, <code>Ctrl+K</code> search, live font specimen &amp; 1-click theme sync.</sub>
    </td>
  </tr>
  <tr>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-control-center.png" alt="Veyra Control Center" width="100%" />
      <sub><strong>Control Center (<code>SUPER + X</code>)</strong> — Wi-Fi, Bluetooth, Hotspot, VPN, Screen Shaders, Game Mode, Pixel Mode &amp; power profiles in one grid.</sub>
    </td>
    <td width="50%" align="center">
      <img src="assets/screenshots/veyra-launcher.png" alt="Veyra App Launcher with Pixel Clerk" width="100%" />
      <sub><strong>App Launcher (<code>SUPER + Space</code>)</strong> — Instant search with <code>=math</code>, <code>:emoji</code>, <code>cb</code> clipboard, <code>&gt;cmd</code>, web bangs &amp; Pixel Clerk NPC.</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="assets/screenshots/veyra-wallpaper.png" alt="Veyra Wallpaper and Video Carousel" width="88%" />
  <br />
  <sub><strong>Wallpaper &amp; Video Carousel (<code>SUPER + SHIFT + W</code>)</strong> — Static images + native <code>.mp4</code>/<code>.webm</code> wallpapers, live Matugen recoloring &amp; a walking cat track.</sub>
</p>

---

## What Veyra Is Best At

### 1. Sleek Minimal *and* Retro Pixel Art — Switch in One Click
You shouldn't have to pick between a clean modern desktop and an expressive pixel-art rice. Toggle **Pixel Mode** right from the Control Center or First-Run Welcome Wizard to instantly transform the entire shell:
- **Smooth Mode:** Soft rounded capsules, sculpted concave bar shoulders, and sleek modern typography.
- **Pixel Mode:** Crisp `2px` outlines, neo-cartoon hard shadows, stepped pixel HUD notches, 200+ recolored pixel SVGs, and custom animated cursors ([veyra-pixel-cursors](https://github.com/An-deomi/veyra-pixel-cursors)).
- **3 Bar Styles + Visual Editor:** Switch between **Dynamic Island**, **Convex Bar**, and auto-hidden **Gaming Bar**, then rearrange widgets visually in the **Bar Blueprint Editor** — and optionally hide any tray apps right from *Clock & Tray*.

### 2. Zero-Editor Hyprland 0.57 Studio
Most Hyprland rices make you dig through Lua or `.conf` files just to fix a monitor or tweak an animation. In Veyra, nearly every compositor setting lives in **Settings Studio (`SUPER + Z`)**:
- **Safe Display Layout:** Visual monitor preview, quick placement buttons (*Side-by-Side / Left / Right / Above / Below*), scaling, rotation, VRR, and a **15-second auto-revert timer** so a bad resolution never leaves you stuck on a black screen.
- **Hyprland 0.57 Blur & Animations:** Pick from all **11 Hyprland 0.57 blur variants** (`kawase`, `frost`, `acrylic`, `prism`, `aurora`, `haze`, `drops`, `water`, `ripple`, `heat_shimmer`, `fluid_jar`), **1-click Animation Presets** (*Expressive*, *Snappy*, *Silk*, *Neo-Bounce*, *Minimal*), 7 bezier curves, window/workspace/layer styles, wraparound, and resize/drag animations.
- **Input, Gestures & Power:** Keyboard layout switcher, Caps Lock remap, repeat rate/delay, NumLock at login, 3-finger touchpad swipe & invert, plus **Hypridle** timers with **Auto-Dim Before Lock** and **Only Auto-Suspend on Battery**.
- **Workspaces, GPU & Self-Care:** Primary monitor, persistent workspace count, GPU profile switcher (`auto`, Intel+NVIDIA, AMD+NVIDIA, NVIDIA-only), UWSM toggle, plus built-in **Run Health Check (`doctor.sh`)**, **Check Hyprland Config**, and **1-Click Update** right inside *About System*.

### 3. Live Wallpaper-to-Everything Theming
Pick any image or `.mp4`/`.webm` video wallpaper and **Matugen** recolors your entire desktop live — no logout required:
- **Core Desktop Sync:** GTK 3 & live-reloading GTK 4 (via a tiny built-in GIO module), Qt5/Qt6, KDE Color Schemes, Hyprland borders/glows, Starship, Kitty, Foot, Btop, Cava, Fastfetch, Lock Screen, and the matching Qt6 **Veyra Glass SDDM** login screen (with 1-click passwordless **Lock ↔ SDDM Sync** for custom lock wallpaper, blur/dim, clock format, card style & mascot).
- **18 App Templates (8 Built-in + 10 Catalog):** Manage everything in *Theme Studio → App Templates* — built-in support for `gtk_pixel`, `kitty`, `steam` (live CEF sync), `zen-browser`, `vscodium`, `telegram`, `heroiclauncher`, and `papirus-icons`, plus 1-click installs from [veyra-templates](https://github.com/An-deomi/veyra-templates) with automatic **App detected** badges.
- **Fine-Tune the Mood:** OKLab **Dark Surface Tint** (*Off / Subtle / Rich*), 5 live GLSL screen shaders (`SUPER + ALT + H`), and 1-click **Rice Profiles** to save and swap whole setups.

### 4. Customizable Lock Screen & Visual Widget Editor
Design your lock screen without locking and unlocking ten times:
- **Full-Screen Unlocked Editor:** Launch **Settings → Lock Screen → Open Lock Screen Editor** (or `qs ipc call lockScreen toggleEdit`) to drag your Clock, Login Box, and any installed [veyra-plugins](https://github.com/An-deomi/veyra-plugins) widget (**Pixel Moon**, **Pixel Terrarium**, **Pixel Weather**, **Vinyl Player**, etc.) with `16px` grid snap and center alignment guides.
- **Tailored Auth & QoL:** Switch between **Regular** and slim **Compact** login cards, adjust card opacity and Shiero mascot visibility, set a dedicated **Custom Lock Wallpaper**, enable an optional **Passwordless Grace Period** (`0–60s`, auto-revoked on suspend), and toggle 2-click **Lock Power Pills** (Suspend / Reboot / Power Off).
- **1-Click Lock ↔ SDDM Sync:** Push your lock screen's custom wallpaper, blur, dim, 24h clock, auth style, and mascot straight to `/usr/share/sddm/themes/veyra-glass/` passwordlessly.

### 5. Built for Daily Driving, Laptops & Gaming
- **First-Run Welcome Wizard:** Pops up once on fresh login so you can pick *Smooth vs Pixel*, *Island vs Convex*, and auto-theme your installed apps in 10 seconds.
- **Gaming Mode (`SUPER + G`):** Dedicated gaming workspace that hides the bar, pauses background effects, and stays out of your GPU's way.
- **Smart Battery Eco Visuals:** Automatically tones down heavy blur/animations when unplugged or on low battery, while keeping a lean `~1–2%` idle CPU footprint.
- **Hardware-Agnostic & Safe to Try:** Auto-detects Intel, AMD, NVIDIA, and hybrid setups on install, backs up your existing configs automatically, and supports `--dry-run`, `--only`/`--skip`, `--update`, and `--rollback`.

---

## Meet Shiero & Kuro

Two interactive 16-frame pixel cats that live in your top bar or float anywhere on your screen as a click-through overlay — **Shiero** (warm ginger tabby) and **Kuro** (midnight tuxedo cat).

<p align="center">
  <img src="assets/screenshots/companions-showcase.png" alt="Shiero and Kuro 16-Frame Pixel Companion Cats" width="92%" />
</p>

They react automatically to your music, rain, late-night coding, battery saver, and CPU spikes — and you can interact with them directly:
- **Click** — Chirp, little hop, and a cat-specific contextual chat bubble.
- **Double-click** — **Pet / Scritches** with purr animation, floating pixel hearts, and an affection streak.
- **Middle-click** — **Toss Yarn** for a playful pounce animation.
- **Scroll wheel on the cat** — **Give a Fish Treat** for a happy snack animation.
- **Right-click** — Toggle **Nap / Wake** in the bar, or open the quick menu (*Shiero / Kuro*, *Pet / Yarn / Treat / Nap*, size `1x–3x`, backdrop & lock) in Floating Overlay mode.

---

## Quick Start

### 1-Line Install (Recommended)

```bash
curl -fsSL https://raw.githubusercontent.com/An-deomi/veyra-dotfiles/main/bootstrap.sh | bash -s -- --deps
```

### Manual Clone (Full Control & Safe Preview)

```bash
git clone --depth 1 https://github.com/An-deomi/veyra-dotfiles.git ~/dotfiles
cd ~/dotfiles

# Preview everything first without touching a single file
./install.sh --dry-run

# Full install on Arch / CachyOS (installs packages + auto-detects GPU, UWSM & keyboard)
./install.sh --deps

# Or deploy configs only (skips pacman/AUR & sudo)
./install.sh --no-deps

# Or keep your own terminal/shell and install only Hyprland + Quickshell
./install.sh --only hypr,quickshell

# Verify everything is wired cleanly
./doctor.sh
```

> [!TIP]
> **Changed your mind or want to update later?** Run `./install.sh --update` to pull the latest improvements without touching your personal settings, or `./install.sh --rollback` to restore your previous configs from `~/.local/share/veyra-backups/`.

---

## Reference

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

`./doctor.sh` runs **54** checks across 8 categories (and can also be launched directly from **Settings Studio → About System → Run Health Check**):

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
│       ├── plugins/                 # Bundled desktop widget plugins (pixel-weather, nordic-weather)
│       ├── sddm-theme/              # Pixel Art & Neo-Cartoon Qt6 SDDM theme + installer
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
