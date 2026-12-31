#!/usr/bin/env bash
# ==============================================================================
# Veyra Dotfiles — Safe, Idempotent Rice Installer (install.sh)
# Installs Veyra configs for Hyprland 0.57+ (Lua) & Quickshell with automatic
# timestamped backups, local preference preservation, template seeding, and
# post-install verification via doctor.sh.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# ------------------------------------------------------------------------------
# CLI Options & Defaults
# ------------------------------------------------------------------------------
DRY_RUN=0
ASSUME_YES=0
DEPS_MODE="auto"   # auto | install | skip
INSTALL_SDDM=0
BACKUP_DIR=""
USE_COLOR=1
COLOR_FLAG=""
ONLY_COMPONENTS=""
SKIP_COMPONENTS=""
DO_UPDATE=0
DO_ROLLBACK=0
ROLLBACK_TARGET=""
NO_AUTODETECT=0

ALL_COMPONENTS=(hypr quickshell kitty foot fastfetch starship fish btop cava uwsm fontconfig autostart)

if [[ -n "${NO_COLOR:-}" || "${TERM:-}" == "dumb" || ! -t 1 ]]; then
    USE_COLOR=0
fi

usage() {
    cat <<'EOF'
Usage: ./install.sh [OPTIONS]

Safe, idempotent installer for Veyra Dotfiles (Hyprland 0.57+ Lua & Quickshell).

Options:
  -h, --help                Show this help message and exit
  -n, --dry-run             Preview all planned actions without modifying any files
  -y, --yes                 Non-interactive mode (accept prompts automatically)
      --deps                Install Arch/CachyOS dependencies (pacman + paru/yay)
      --no-deps             Skip system package installation (never invokes sudo)
      --only <csv>          Deploy only selected components (comma-separated)
                            Available: hypr,quickshell,kitty,foot,fastfetch,
                            starship,fish,btop,cava,uwsm,fontconfig,autostart
      --skip <csv>          Skip selected components (comma-separated)
      --no-autodetect       Skip hardware auto-detection (GPU, UWSM, keyboard)
      --update              Pull latest repo changes (git pull --ff-only),
                            redeploy configs safely, and reload live session
      --rollback [target]   Restore a previous backup from ~/.local/share/veyra-backups
                            (defaults to "latest"; pass "list" to list backups)
      --sddm                Also install the Veyra Glass SDDM login theme (uses sudo)
      --backup-dir <dir>    Custom backup directory
                            (default: ~/.local/share/veyra-backups/<timestamp>)
      --no-color            Disable ANSI color output
      --color               Force ANSI color output

Preserved User-Local Files (never overwritten on re-install):
  ~/.config/hypr/userprefs.local.lua
  ~/.config/hypr/monitors.lua
  ~/.config/hypr/veyra-settings.lua
  ~/.config/hypr/keybinds_custom.lua
  ~/.config/hypr/windowrules.local.lua
  ~/.config/uwsm/env.local
  ~/.config/quickshell/hotspot_backend.json
  ~/.local/share/veyra/todo.json
  ~/.local/state/veyra/settings_prefs.json
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help)
            usage
            exit 0
            ;;
        -n|--dry-run)
            DRY_RUN=1
            shift
            ;;
        -y|--yes)
            ASSUME_YES=1
            shift
            ;;
        --deps)
            DEPS_MODE="install"
            shift
            ;;
        --no-deps)
            DEPS_MODE="skip"
            shift
            ;;
        --only)
            if [[ $# -lt 2 || -z "${2:-}" ]]; then
                printf 'Error: --only requires a comma-separated component list.\n' >&2
                exit 2
            fi
            ONLY_COMPONENTS="$2"
            shift 2
            ;;
        --only=*)
            ONLY_COMPONENTS="${1#*=}"
            if [[ -z "$ONLY_COMPONENTS" ]]; then
                printf 'Error: --only requires a non-empty component list.\n' >&2
                exit 2
            fi
            shift
            ;;
        --skip)
            if [[ $# -lt 2 || -z "${2:-}" ]]; then
                printf 'Error: --skip requires a comma-separated component list.\n' >&2
                exit 2
            fi
            SKIP_COMPONENTS="$2"
            shift 2
            ;;
        --skip=*)
            SKIP_COMPONENTS="${1#*=}"
            if [[ -z "$SKIP_COMPONENTS" ]]; then
                printf 'Error: --skip requires a non-empty component list.\n' >&2
                exit 2
            fi
            shift
            ;;
        --no-autodetect)
            NO_AUTODETECT=1
            shift
            ;;
        --update)
            DO_UPDATE=1
            shift
            ;;
        --rollback)
            DO_ROLLBACK=1
            if [[ $# -ge 2 && -n "${2:-}" && "${2}" != -* ]]; then
                ROLLBACK_TARGET="$2"
                shift 2
            else
                ROLLBACK_TARGET="latest"
                shift
            fi
            ;;
        --rollback=*)
            DO_ROLLBACK=1
            ROLLBACK_TARGET="${1#*=}"
            [[ -z "$ROLLBACK_TARGET" ]] && ROLLBACK_TARGET="latest"
            shift
            ;;
        --sddm)
            INSTALL_SDDM=1
            shift
            ;;
        --backup-dir)
            if [[ $# -lt 2 || -z "${2:-}" ]]; then
                printf 'Error: --backup-dir requires a directory argument.\n' >&2
                exit 2
            fi
            BACKUP_DIR="$2"
            shift 2
            ;;
        --backup-dir=*)
            BACKUP_DIR="${1#*=}"
            if [[ -z "$BACKUP_DIR" ]]; then
                printf 'Error: --backup-dir requires a non-empty directory argument.\n' >&2
                exit 2
            fi
            shift
            ;;
        --no-color)
            USE_COLOR=0
            COLOR_FLAG="--no-color"
            shift
            ;;
        --color)
            USE_COLOR=1
            COLOR_FLAG="--color"
            shift
            ;;
        *)
            printf 'Error: Unknown option: %s\n\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

# ------------------------------------------------------------------------------
# Colors & Logging Helpers
# ------------------------------------------------------------------------------
if [[ "$USE_COLOR" -eq 1 ]]; then
    C_RESET=$'\033[0m'
    C_BOLD=$'\033[1m'
    C_DIM=$'\033[2m'
    C_GREEN=$'\033[38;5;78m'
    C_YELLOW=$'\033[38;5;221m'
    C_RED=$'\033[38;5;203m'
    C_CYAN=$'\033[38;5;117m'
    C_BLUE=$'\033[38;5;111m'
    C_MAGENTA=$'\033[38;5;183m'
else
    C_RESET=""
    C_BOLD=""
    C_DIM=""
    C_GREEN=""
    C_YELLOW=""
    C_RED=""
    C_CYAN=""
    C_BLUE=""
    C_MAGENTA=""
fi

log_step() { printf '\n%s%s▸ %s%s\n' "$C_MAGENTA" "$C_BOLD" "$*" "$C_RESET"; }
log_info() { printf '  %s[INFO]%s %s\n' "$C_BLUE" "$C_RESET" "$*"; }
log_ok()   { printf '  %s[ OK ]%s %s\n' "$C_GREEN" "$C_RESET" "$*"; }
log_warn() { printf '  %s[WARN]%s %s\n' "$C_YELLOW" "$C_RESET" "$*"; }
log_err()  { printf '  %s[FAIL]%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; }
log_dry()  { printf '  %s[DRY-RUN]%s %s\n' "$C_CYAN" "$C_RESET" "$*"; }

TMP_ITEMS=()
cleanup() {
    local p
    if (( ${#TMP_ITEMS[@]} > 0 )); then
        for p in "${TMP_ITEMS[@]}"; do
            [[ -n "$p" && -e "$p" ]] && rm -rf -- "$p"
        done
    fi
}
trap cleanup EXIT

# ------------------------------------------------------------------------------
# Pre-flight & Path Resolution
# ------------------------------------------------------------------------------
CURRENT_UID="$(id -u)"
if [[ "$CURRENT_UID" -eq 0 ]]; then
    log_err "Do not run install.sh as root. Run as your regular user; sudo is requested only if --deps is used."
    exit 1
fi

REAL_HOME="$(getent passwd "$CURRENT_UID" 2>/dev/null | cut -d: -f6 || true)"
if [[ -z "$REAL_HOME" ]]; then
    REAL_HOME="$HOME"
fi

resolve_xdg_dir() {
    local var_val="$1"
    local default_rel="$2"
    if [[ -n "$var_val" ]]; then
        if [[ "$HOME" != "$REAL_HOME" && "$var_val" == "$REAL_HOME"/* ]]; then
            printf '%s/%s' "${HOME%/}" "$default_rel"
            return
        fi
        printf '%s' "${var_val%/}"
    else
        printf '%s/%s' "${HOME%/}" "$default_rel"
    fi
}

CONFIG_HOME="$(resolve_xdg_dir "${XDG_CONFIG_HOME:-}" ".config")"
DATA_HOME="$(resolve_xdg_dir "${XDG_DATA_HOME:-}" ".local/share")"
STATE_HOME="$(resolve_xdg_dir "${XDG_STATE_HOME:-}" ".local/state")"
CACHE_HOME="$(resolve_xdg_dir "${XDG_CACHE_HOME:-}" ".cache")"

export XDG_CONFIG_HOME="$CONFIG_HOME"
export XDG_DATA_HOME="$DATA_HOME"
export XDG_STATE_HOME="$STATE_HOME"
export XDG_CACHE_HOME="$CACHE_HOME"

TIMESTAMP="$(date +%Y%m%d-%H%M%S)"
if [[ -z "$BACKUP_DIR" ]]; then
    BACKUP_DIR="$DATA_HOME/veyra-backups/$TIMESTAMP"
fi

pretty_path() {
    local p="$1"
    if [[ "$p" == "$HOME"/* ]]; then
        printf '~/%s' "${p#"$HOME"/}"
    elif [[ "$p" == "$HOME" ]]; then
        printf '~'
    else
        printf '%s' "$p"
    fi
}

printf '\n%s%s╭──────────────────────────────────────────────────────────────────────────────╮%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
printf '%s%s│  Veyra Dotfiles Installer — Hyprland 0.57+ (Lua) & Quickshell                │%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
printf '%s%s╰──────────────────────────────────────────────────────────────────────────────╯%s\n' "$C_CYAN" "$C_BOLD" "$C_RESET"
printf '  %sSource repo:%s  %s\n' "$C_DIM" "$C_RESET" "$SCRIPT_DIR"
printf '  %sTarget HOME:%s  %s\n' "$C_DIM" "$C_RESET" "$HOME"
if [[ "$DRY_RUN" -eq 1 ]]; then
    printf '  %sMode:%s         %sDRY-RUN (no filesystem changes or sudo calls)%s\n' \
        "$C_DIM" "$C_RESET" "$C_CYAN" "$C_RESET"
fi

# ------------------------------------------------------------------------------
# Component Selection Helpers (--only / --skip) & Rollback / Update Handlers
# ------------------------------------------------------------------------------
is_valid_component() {
    local name="$1"
    local c
    for c in "${ALL_COMPONENTS[@]}"; do
        [[ "$c" == "$name" ]] && return 0
    done
    return 1
}

csv_contains() {
    local csv="$1"
    local needle="$2"
    local item
    local IFS=','
    for item in $csv; do
        [[ "$item" == "$needle" ]] && return 0
    done
    return 1
}

validate_csv_components() {
    local flag="$1"
    local csv="$2"
    local item
    local IFS=','
    for item in $csv; do
        if [[ -z "$item" ]] || ! is_valid_component "$item"; then
            log_err "Unknown component '$item' in $flag. Valid: ${ALL_COMPONENTS[*]}"
            exit 2
        fi
    done
}

CONFIG_COMPONENTS=()
if [[ -n "$ONLY_COMPONENTS" ]]; then
    validate_csv_components "--only" "$ONLY_COMPONENTS"
fi
if [[ -n "$SKIP_COMPONENTS" ]]; then
    validate_csv_components "--skip" "$SKIP_COMPONENTS"
fi
for comp in "${ALL_COMPONENTS[@]}"; do
    if [[ -n "$ONLY_COMPONENTS" ]] && ! csv_contains "$ONLY_COMPONENTS" "$comp"; then
        continue
    fi
    if [[ -n "$SKIP_COMPONENTS" ]] && csv_contains "$SKIP_COMPONENTS" "$comp"; then
        continue
    fi
    CONFIG_COMPONENTS+=("$comp")
done

component_selected() {
    local target="$1"
    local c
    for c in "${CONFIG_COMPONENTS[@]}"; do
        [[ "$c" == "$target" ]] && return 0
    done
    return 1
}

if [[ "$DO_ROLLBACK" -eq 1 ]]; then
    BACKUPS_ROOT="$DATA_HOME/veyra-backups"
    log_step "Veyra Rollback"
    if [[ ! -d "$BACKUPS_ROOT" ]]; then
        log_err "No backups directory found at $(pretty_path "$BACKUPS_ROOT")."
        exit 1
    fi
    mapfile -t AVAILABLE_BACKUPS < <(find "$BACKUPS_ROOT" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort -r)
    if (( ${#AVAILABLE_BACKUPS[@]} == 0 )); then
        log_err "No backup snapshots found in $(pretty_path "$BACKUPS_ROOT")."
        exit 1
    fi
    if [[ "$ROLLBACK_TARGET" == "list" ]]; then
        log_info "Available backups in $(pretty_path "$BACKUPS_ROOT"):"
        for b in "${AVAILABLE_BACKUPS[@]}"; do
            printf '    - %s\n' "$b"
        done
        exit 0
    fi
    if [[ "$ROLLBACK_TARGET" == "latest" ]]; then
        SELECTED_BACKUP="$BACKUPS_ROOT/${AVAILABLE_BACKUPS[0]}"
    elif [[ -d "$ROLLBACK_TARGET" ]]; then
        SELECTED_BACKUP="$ROLLBACK_TARGET"
    elif [[ -d "$BACKUPS_ROOT/$ROLLBACK_TARGET" ]]; then
        SELECTED_BACKUP="$BACKUPS_ROOT/$ROLLBACK_TARGET"
    else
        log_err "Backup '$ROLLBACK_TARGET' not found. Run ./install.sh --rollback list to inspect backups."
        exit 1
    fi

    log_info "Selected backup: $(pretty_path "$SELECTED_BACKUP")"
    if [[ "$DRY_RUN" -eq 0 && "$ASSUME_YES" -eq 0 ]]; then
        if [[ ! -t 0 ]]; then
            log_err "Non-interactive shell without --yes (-y). Re-run with --rollback --yes."
            exit 1
        fi
        printf '  Restore files from %s into %s? [y/N] ' "$(pretty_path "$SELECTED_BACKUP")" "$HOME"
        read -r rb_reply
        if [[ ! "$rb_reply" =~ ^[Yy]([Ee][Ss])?$ ]]; then
            log_info "Rollback cancelled by user."
            exit 0
        fi
    fi

    RESTORED=0
    while IFS= read -r -d '' bfile; do
        rel="${bfile#"$SELECTED_BACKUP"/}"
        dest="$HOME/$rel"
        if [[ "$DRY_RUN" -eq 1 ]]; then
            log_dry "Would restore $(pretty_path "$dest")"
        else
            mkdir -p -- "$(dirname -- "$dest")"
            cp -a -- "$bfile" "$dest"
        fi
        RESTORED=$((RESTORED + 1))
    done < <(find "$SELECTED_BACKUP" \( -type f -o -type l \) -print0)

    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would restore $RESTORED file(s) from $(pretty_path "$SELECTED_BACKUP")"
    else
        log_ok "Restored $RESTORED file(s) from $(pretty_path "$SELECTED_BACKUP")"
    fi
    exit 0
fi

if (( ${#CONFIG_COMPONENTS[@]} == 0 )); then
    log_err "No components selected after applying --only / --skip filters."
    exit 2
fi

if [[ "$DO_UPDATE" -eq 1 ]]; then
    log_step "Updating Veyra repository (--update)"
    if [[ "$DEPS_MODE" == "auto" ]]; then
        DEPS_MODE="skip"
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would run: git -C $SCRIPT_DIR pull --ff-only"
    elif command -v git >/dev/null 2>&1 && [[ -d "$SCRIPT_DIR/.git" ]]; then
        if git -C "$SCRIPT_DIR" pull --ff-only; then
            log_ok "Repository updated cleanly"
        else
            log_err "git pull --ff-only failed (local commits or dirty tree in $SCRIPT_DIR). Resolve manually before --update."
            exit 1
        fi
    else
        log_warn "Not a git checkout; skipping git pull and redeploying current files"
    fi
fi

log_step "Running pre-flight checks"

for req_dir in \
    "$SCRIPT_DIR/.config/hypr" \
    "$SCRIPT_DIR/.config/quickshell" \
    "$SCRIPT_DIR/.config/kitty" \
    "$SCRIPT_DIR/.config/foot" \
    "$SCRIPT_DIR/.config/fastfetch" \
    "$SCRIPT_DIR/.config/starship" \
    "$SCRIPT_DIR/.config/fish" \
    "$SCRIPT_DIR/.config/btop" \
    "$SCRIPT_DIR/.config/cava" \
    "$SCRIPT_DIR/.config/uwsm" \
    "$SCRIPT_DIR/.config/fontconfig" \
    "$SCRIPT_DIR/.config/autostart" \
    "$SCRIPT_DIR/.config/systemd/user" \
    "$SCRIPT_DIR/.local/share/veyra/sddm-theme" \
    "$SCRIPT_DIR/.local/share/veyra/sddm-theme/assets"; do
    if [[ ! -d "$req_dir" ]]; then
        log_err "Repository directory missing: $req_dir"
        exit 1
    fi
done
for req_file in \
    "$SCRIPT_DIR/.Xresources" \
    "$SCRIPT_DIR/.local/bin/steam-veyra-theme"; do
    if [[ ! -f "$req_file" ]]; then
        log_err "Repository file missing: $req_file"
        exit 1
    fi
done
log_ok "Verified Veyra repository source structure"

# Prevent accidental install over self if someone cloned directly into $HOME
if [[ "$(realpath -m -- "$SCRIPT_DIR")" == "$(realpath -m -- "$HOME")" ]]; then
    log_err "Repository root cannot be identical to \$HOME ($HOME). Clone into e.g. ~/dotfiles first."
    exit 1
fi

if [[ "$DRY_RUN" -eq 0 && "$ASSUME_YES" -eq 0 ]]; then
    if [[ ! -t 0 ]]; then
        log_err "Non-interactive shell detected without --yes (-y). Re-run with --yes or --dry-run."
        exit 1
    fi
    printf '\n  Proceed with installing Veyra configs into %s? [y/N] ' "$HOME"
    read -r reply
    if [[ ! "$reply" =~ ^[Yy]([Ee][Ss])?$ ]]; then
        log_info "Installation cancelled by user."
        exit 0
    fi
fi

# ------------------------------------------------------------------------------
# Step 1: Optional Arch / CachyOS Dependency Installation
# ------------------------------------------------------------------------------
VEYRA_ALL_PACKAGES=(
    hyprland
    quickshell
    awww
    matugen
    python
    python-aiohttp
    python-pam
    python-dbus
    python-gobject
    jq
    gcc
    pkgconf
    kitty
    foot
    btop
    lazygit
    fastfetch
    starship
    fish
    qt5ct
    qt6ct
    grim
    slurp
    wf-recorder
    tesseract
    tesseract-data-eng
    imagemagick
    wl-clipboard
    cliphist
    libnotify
    playerctl
    brightnessctl
    power-profiles-daemon
    hypridle
    hyprsunset
    hyprpicker
    pipewire
    wireplumber
    sound-theme-freedesktop
    cava
    networkmanager
    iw
    udiskie
    bluez-utils
    ttf-jetbrains-mono-nerd
    otf-geist
    bibata-cursor-theme-bin
    linux-wifi-hotspot
)

detect_alt_power_manager() {
    local alt
    for alt in tlp tlp-pd tuned tuned-ppd; do
        if pacman -Qq "$alt" >/dev/null 2>&1; then
            printf '%s' "$alt"
            return 0
        fi
    done
    return 1
}

install_dependencies() {
    if ! command -v pacman >/dev/null 2>&1; then
        log_warn "pacman not detected — skipping automated Arch/CachyOS package installation."
        return 0
    fi

    local missing_pacman=()
    local missing_aur=()
    local skipped_ppd_reason=""
    local alt_pm=""
    local pkg
    for pkg in "${VEYRA_ALL_PACKAGES[@]}"; do
        if pacman -Qq "$pkg" >/dev/null 2>&1; then
            continue
        fi
        if [[ "$pkg" == "power-profiles-daemon" ]] && alt_pm="$(detect_alt_power_manager)"; then
            skipped_ppd_reason="$alt_pm"
            log_info "Skipping power-profiles-daemon ($alt_pm is already installed)"
            continue
        fi
        if pacman -Si "$pkg" >/dev/null 2>&1; then
            missing_pacman+=("$pkg")
        else
            missing_aur+=("$pkg")
        fi
    done

    if (( ${#missing_pacman[@]} == 0 && ${#missing_aur[@]} == 0 )); then
        if [[ -n "$skipped_ppd_reason" ]]; then
            log_ok "All required Veyra packages are already installed (skipped power-profiles-daemon; $skipped_ppd_reason installed)"
        else
            log_ok "All ${#VEYRA_ALL_PACKAGES[@]} Veyra packages are already installed"
        fi
        return 0
    fi

    local aur_helper=""
    if command -v paru >/dev/null 2>&1; then
        aur_helper="paru"
    elif command -v yay >/dev/null 2>&1; then
        aur_helper="yay"
    fi

    if [[ "$DRY_RUN" -eq 1 ]]; then
        if (( ${#missing_pacman[@]} > 0 )); then
            log_dry "Would run: sudo pacman -S --needed ${missing_pacman[*]}"
        fi
        if (( ${#missing_aur[@]} > 0 )); then
            if [[ -n "$aur_helper" ]]; then
                log_dry "Would run: $aur_helper -S --needed ${missing_aur[*]}"
            else
                log_dry "Would advise installing AUR packages via paru/yay: ${missing_aur[*]}"
            fi
        fi
        return 0
    fi

    local noconfirm_flag=()
    if [[ "$ASSUME_YES" -eq 1 ]]; then
        noconfirm_flag=(--noconfirm)
    fi

    if (( ${#missing_pacman[@]} > 0 )); then
        log_info "Installing official repository packages (${#missing_pacman[@]}): ${missing_pacman[*]}"
        sudo pacman -S --needed "${noconfirm_flag[@]}" "${missing_pacman[@]}"
        log_ok "Official packages installed"
    fi

    if (( ${#missing_aur[@]} > 0 )); then
        if [[ -n "$aur_helper" ]]; then
            log_info "Installing AUR packages via $aur_helper (${#missing_aur[@]}): ${missing_aur[*]}"
            "$aur_helper" -S --needed "${noconfirm_flag[@]}" "${missing_aur[@]}"
            log_ok "AUR packages installed"
        else
            log_warn "No AUR helper (paru/yay) found. Install manually: paru -S --needed ${missing_aur[*]}"
        fi
    fi
}

log_step "Checking package dependencies"
case "$DEPS_MODE" in
    skip)
        log_info "Skipping system dependency installation (--no-deps)"
        ;;
    install)
        install_dependencies
        ;;
    auto)
        if [[ "$DRY_RUN" -eq 1 ]]; then
            install_dependencies
        elif [[ "$ASSUME_YES" -eq 1 || ! -t 0 ]]; then
            log_info "Skipping system package installation in non-interactive mode (pass --deps to install packages)"
        elif command -v pacman >/dev/null 2>&1; then
            MISSING_COUNT=0
            SKIPPED_PPD_REASON=""
            for pkg in "${VEYRA_ALL_PACKAGES[@]}"; do
                if pacman -Qq "$pkg" >/dev/null 2>&1; then
                    continue
                fi
                if [[ "$pkg" == "power-profiles-daemon" ]] && alt_pm="$(detect_alt_power_manager)"; then
                    SKIPPED_PPD_REASON="$alt_pm"
                    continue
                fi
                MISSING_COUNT=$((MISSING_COUNT + 1))
            done
            if (( MISSING_COUNT == 0 )); then
                if [[ -n "$SKIPPED_PPD_REASON" ]]; then
                    log_ok "All required Veyra packages are already installed (skipped power-profiles-daemon; $SKIPPED_PPD_REASON installed)"
                else
                    log_ok "All ${#VEYRA_ALL_PACKAGES[@]} Veyra packages are already installed"
                fi
            else
                printf '  %d Veyra package(s) are not installed. Install now with pacman/AUR? [y/N] ' "$MISSING_COUNT"
                read -r dep_reply
                if [[ "$dep_reply" =~ ^[Yy]([Ee][Ss])?$ ]]; then
                    install_dependencies
                else
                    log_info "Skipped package installation (run ./install.sh --deps anytime)"
                fi
            fi
        else
            log_info "Non-Arch system detected; skipping pacman check"
        fi
        ;;
esac

# ------------------------------------------------------------------------------
# Step 2: Automatic Timestamped Backup of Existing Configs
# ------------------------------------------------------------------------------
log_step "Checking existing configuration for backup"

SYSTEMD_UNITS=()
if component_selected "quickshell" || component_selected "hypr"; then
    SYSTEMD_UNITS=(steam-veyra-theme.service fast-alt-tab.service)
fi
BACKUP_ITEMS=()

for comp in "${CONFIG_COMPONENTS[@]}"; do
    target="$CONFIG_HOME/$comp"
    if [[ -e "$target" || -L "$target" ]]; then
        BACKUP_ITEMS+=(".config/$comp::$target")
    fi
done

if component_selected "starship" && [[ -e "$CONFIG_HOME/starship.toml" || -L "$CONFIG_HOME/starship.toml" ]]; then
    BACKUP_ITEMS+=(".config/starship.toml::$CONFIG_HOME/starship.toml")
fi

if (component_selected "hypr" || component_selected "uwsm") && [[ -e "$HOME/.Xresources" || -L "$HOME/.Xresources" ]]; then
    BACKUP_ITEMS+=(".Xresources::$HOME/.Xresources")
fi

if component_selected "quickshell" && [[ -e "$DATA_HOME/veyra" || -L "$DATA_HOME/veyra" ]]; then
    BACKUP_ITEMS+=(".local/share/veyra::$DATA_HOME/veyra")
fi

if component_selected "quickshell" && [[ -e "$HOME/.local/bin/steam-veyra-theme" || -L "$HOME/.local/bin/steam-veyra-theme" ]]; then
    BACKUP_ITEMS+=(".local/bin/steam-veyra-theme::$HOME/.local/bin/steam-veyra-theme")
fi

for unit in "${SYSTEMD_UNITS[@]}"; do
    unit_target="$CONFIG_HOME/systemd/user/$unit"
    if [[ -e "$unit_target" || -L "$unit_target" ]]; then
        BACKUP_ITEMS+=(".config/systemd/user/$unit::$unit_target")
    fi
done

if (( ${#BACKUP_ITEMS[@]} == 0 )); then
    log_ok "Clean target environment — no pre-existing Veyra configs required backup"
else
    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would create backup directory: $(pretty_path "$BACKUP_DIR")"
        for entry in "${BACKUP_ITEMS[@]}"; do
            src_path="${entry#*::}"
            log_dry "Would back up $(pretty_path "$src_path") -> $(pretty_path "$BACKUP_DIR/${entry%%::*}")"
        done
    else
        mkdir -p -- "$BACKUP_DIR"
        for entry in "${BACKUP_ITEMS[@]}"; do
            rel_dest="${entry%%::*}"
            src_path="${entry#*::}"
            dest_path="$BACKUP_DIR/$rel_dest"
            mkdir -p -- "$(dirname -- "$dest_path")"
            cp -a -- "$src_path" "$dest_path"
        done
        log_ok "Backed up ${#BACKUP_ITEMS[@]} existing path(s) to $(pretty_path "$BACKUP_DIR")"
    fi
fi

# ------------------------------------------------------------------------------
# Step 3: Deploy Configs & Preserve User-Local Files
# ------------------------------------------------------------------------------
log_step "Deploying Veyra configurations"

# Relative paths (under target destination) that belong strictly to the local user
# or runtime theme generator and must never be overwritten from the repo checkout.
is_excluded_relpath() {
    local dom="$1"  # e.g. .config/hypr or .local/share/veyra
    local rel="$2"  # e.g. modules/keybinds.lua
    local base="${rel##*/}"

    # Universal exclusions: VCS, bytecode, editor/backup artifacts
    # Keep in sync with the backup/artifact patterns in .gitignore.
    case "/$rel/" in
        */.git/*|*/__pycache__/*) return 0 ;;
    esac
    case "$base" in
        .git|.DS_Store|*.pyc|*.pyo|*.pyd|*.bak*|*.veyra-backup|*.minflair-backup|*.before-*|*.tmp|.userprefs.*|.veyra-settings.*|.bg-source|.sddm-bg-*)
            return 0
            ;;
    esac

    # Domain-specific user-local or machine-specific runtime files
    case "$dom/$rel" in
        .config/hypr/userprefs.local.lua|\
        .config/hypr/monitors.lua|\
        .config/hypr/veyra-settings.lua|\
        .config/hypr/keybinds_custom.lua|\
        .config/hypr/windowrules.local.lua|\
        .config/hypr/colors.local.lua|\
        .config/uwsm/env.local|\
        .config/quickshell/hotspot_backend.json|\
        .config/kitty/theme.conf|\
        .config/foot/themes/veyra|\
        .config/btop/themes/quickshell.theme|\
        .config/fastfetch/themes/noctalia.jsonc|\
        .config/fastfetch/themes/veyra.jsonc|\
        .config/fish/fish_variables|\
        .local/share/veyra/todo.json|\
        .local/share/veyra/assets/*|\
        .local/share/veyra/backups/*|\
        .local/share/veyra/sddm-theme/background.jpg|\
        .local/share/veyra/sddm-theme/avatar.jpg)
            return 0
            ;;
    esac

    return 1
}

sync_tree() {
    local dom="$1"
    local src_root="$2"
    local dst_root="$3"

    local copied=0
    if [[ "$DRY_RUN" -eq 1 ]]; then
        while IFS= read -r -d '' src_file; do
            local rel="${src_file#"$src_root"/}"
            if is_excluded_relpath "$dom" "$rel"; then
                continue
            fi
            copied=$((copied + 1))
        done < <(find "$src_root" \( -type f -o -type l \) -print0)
        log_dry "Would deploy $copied file(s) into $(pretty_path "$dst_root")"
        return 0
    fi

    # If target happened to be a symlink (e.g. previous GNU Stow setup), replace symlink with real directory
    if [[ -L "$dst_root" ]]; then
        rm -f -- "$dst_root"
    fi
    mkdir -p -- "$dst_root"

    while IFS= read -r -d '' src_file; do
        local rel="${src_file#"$src_root"/}"
        if is_excluded_relpath "$dom" "$rel"; then
            continue
        fi
        local dst_file="$dst_root/$rel"
        mkdir -p -- "$(dirname -- "$dst_file")"
        cp -dpf -- "$src_file" "$dst_file"
        copied=$((copied + 1))
    done < <(find "$src_root" \( -type f -o -type l \) -print0)

    log_ok "Deployed $(pretty_path "$dst_root") ($copied files)"
}

for comp in "${CONFIG_COMPONENTS[@]}"; do
    sync_tree ".config/$comp" "$SCRIPT_DIR/.config/$comp" "$CONFIG_HOME/$comp"
done
if component_selected "quickshell"; then
    sync_tree ".local/share/veyra" "$SCRIPT_DIR/.local/share/veyra" "$DATA_HOME/veyra"
fi

deploy_single_file() {
    local src_file="$1"
    local dst_file="$2"
    local label="$3"

    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would deploy $label -> $(pretty_path "$dst_file")"
        return 0
    fi
    mkdir -p -- "$(dirname -- "$dst_file")"
    cp -dpf -- "$src_file" "$dst_file"
    log_ok "Deployed $label -> $(pretty_path "$dst_file")"
}

if component_selected "hypr" || component_selected "uwsm"; then
    deploy_single_file "$SCRIPT_DIR/.Xresources" "$HOME/.Xresources" "Xcursor resources"
fi
if component_selected "quickshell"; then
    deploy_single_file "$SCRIPT_DIR/.local/bin/steam-veyra-theme" "$HOME/.local/bin/steam-veyra-theme" "Steam CEF theme sync script"
fi
if component_selected "kitty"; then
    deploy_single_file "$SCRIPT_DIR/.local/share/applications/kitty.desktop" "$DATA_HOME/applications/kitty.desktop" "Kitty single-instance desktop entry"
fi
for unit in "${SYSTEMD_UNITS[@]}"; do
    deploy_single_file "$SCRIPT_DIR/.config/systemd/user/$unit" "$CONFIG_HOME/systemd/user/$unit" "systemd user unit ($unit)"
done

# ------------------------------------------------------------------------------
# Hardware Auto-Detection (GPU topology, UWSM, keyboard layout) for fresh installs
# ------------------------------------------------------------------------------
DETECTED_GPU_PROFILE="generic" # generic | hybrid-intel-nvidia | hybrid-amd-nvidia | nvidia-only
DETECTED_IGPU_SLOT=""
DETECTED_LIBVA=""
DETECTED_UWSM=0
DETECTED_KB_LAYOUT=""

detect_hardware_defaults() {
    local dev class_hex vendor_hex slot
    local intel_slot="" amd_slot="" nvidia_slot=""
    local intel_connected=0 amd_connected=0 nvidia_connected=0
    local status_file card_dir card pci_path pci_slot conn_vendor

    if [[ -d /sys/bus/pci/devices ]]; then
        for dev in /sys/bus/pci/devices/*; do
            [[ -r "$dev/class" && -r "$dev/vendor" ]] || continue
            class_hex="$(cat "$dev/class" 2>/dev/null || true)"
            case "$class_hex" in
                0x0300*|0x0302*|0x0380*) ;;
                *) continue ;;
            esac
            vendor_hex="$(cat "$dev/vendor" 2>/dev/null || true)"
            slot="${dev##*/}"
            case "$vendor_hex" in
                0x8086) [[ -z "$intel_slot" ]] && intel_slot="$slot" ;;
                0x1002) [[ -z "$amd_slot" ]] && amd_slot="$slot" ;;
                0x10de) [[ -z "$nvidia_slot" ]] && nvidia_slot="$slot" ;;
            esac
        done
    fi

    # Check which GPU actually drives connected display(s) so a desktop CPU with
    # an unused Ryzen/Intel iGPU + discrete NVIDIA card isn't misclassified as Optimus.
    for status_file in /sys/class/drm/card*-*/status; do
        [[ -r "$status_file" ]] || continue
        [[ "$(cat "$status_file" 2>/dev/null || true)" == "connected" ]] || continue
        card_dir="${status_file%/status}"
        card="${card_dir##*/}"
        card="${card%%-*}"
        pci_path="$(readlink -f "/sys/class/drm/$card/device" 2>/dev/null || true)"
        [[ -r "$pci_path/vendor" ]] || continue
        conn_vendor="$(cat "$pci_path/vendor" 2>/dev/null || true)"
        pci_slot="${pci_path##*/}"
        case "$conn_vendor" in
            0x8086) intel_connected=1; intel_slot="$pci_slot" ;;
            0x1002) amd_connected=1; amd_slot="$pci_slot" ;;
            0x10de) nvidia_connected=1; nvidia_slot="$pci_slot" ;;
        esac
    done

    if [[ -n "$intel_slot" && -n "$nvidia_slot" ]]; then
        if [[ "$nvidia_connected" -eq 1 && "$intel_connected" -eq 0 ]]; then
            DETECTED_GPU_PROFILE="nvidia-only"
            DETECTED_LIBVA="nvidia"
        else
            DETECTED_GPU_PROFILE="hybrid-intel-nvidia"
            DETECTED_IGPU_SLOT="$intel_slot"
            DETECTED_LIBVA="iHD"
        fi
    elif [[ -n "$amd_slot" && -n "$nvidia_slot" ]]; then
        if [[ "$nvidia_connected" -eq 1 && "$amd_connected" -eq 0 ]]; then
            DETECTED_GPU_PROFILE="nvidia-only"
            DETECTED_LIBVA="nvidia"
        else
            DETECTED_GPU_PROFILE="hybrid-amd-nvidia"
            DETECTED_IGPU_SLOT="$amd_slot"
            DETECTED_LIBVA="radeonsi"
        fi
    elif [[ -n "$nvidia_slot" ]]; then
        DETECTED_GPU_PROFILE="nvidia-only"
        DETECTED_LIBVA="nvidia"
    elif [[ -n "$amd_slot" ]]; then
        DETECTED_GPU_PROFILE="amd"
    elif [[ -n "$intel_slot" ]]; then
        DETECTED_GPU_PROFILE="intel"
    fi

    if command -v uwsm >/dev/null 2>&1; then
        DETECTED_UWSM=1
    fi

    if command -v localectl >/dev/null 2>&1; then
        local xkb
        xkb="$(localectl status 2>/dev/null | awk -F: '/X11 Layout/{gsub(/[[:space:]]+/,"",$2); print $2; exit}' || true)"
        if [[ -n "$xkb" && "$xkb" =~ ^[a-z0-9,_-]+$ && "$xkb" != "n/a" ]]; then
            DETECTED_KB_LAYOUT="$xkb"
        fi
    fi
}

apply_autodetected_userprefs() {
    local target_file="$1"
    [[ -f "$target_file" ]] || return 0
    if [[ "$DETECTED_UWSM" -eq 1 ]]; then
        sed -i 's/use_uwsm = false/use_uwsm = true/' "$target_file"
    fi
    if [[ -n "$DETECTED_KB_LAYOUT" ]]; then
        sed -i "s/keyboard_layout = \"us\"/keyboard_layout = \"${DETECTED_KB_LAYOUT}\"/" "$target_file"
    fi
    if [[ -n "$DETECTED_IGPU_SLOT" ]]; then
        sed -i "s|-- drm_pci_slot = \"0000:00:02.0\",|drm_pci_slot = \"${DETECTED_IGPU_SLOT}\",|" "$target_file"
    fi
    if [[ -n "$DETECTED_LIBVA" && "$DETECTED_GPU_PROFILE" != "nvidia-only" ]]; then
        sed -i "s|-- libva_driver = \"iHD\",.*|libva_driver = \"${DETECTED_LIBVA}\",|" "$target_file"
    fi
}

seed_uwsm_env_local() {
    local env_local="$CONFIG_HOME/uwsm/env.local"
    if [[ -f "$env_local" ]]; then
        log_ok "Preserved existing $(pretty_path "$env_local")"
        return 0
    fi
    case "$DETECTED_GPU_PROFILE" in
        hybrid-intel-nvidia|hybrid-amd-nvidia|nvidia-only) ;;
        *) return 0 ;;
    esac

    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would auto-seed $(pretty_path "$env_local") for detected GPU profile: $DETECTED_GPU_PROFILE"
        return 0
    fi

    mkdir -p -- "$(dirname -- "$env_local")"
    case "$DETECTED_GPU_PROFILE" in
        hybrid-intel-nvidia)
            cat > "$env_local" <<'EOF'
# Auto-detected by Veyra install.sh: Intel + NVIDIA hybrid GPU
# Keeps desktop OpenGL/EGL on Intel iGPU while Vulkan/Proton games auto-select NVIDIA.
export LIBVA_DRIVER_NAME=iHD
export __GLX_VENDOR_LIBRARY_NAME=mesa
export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
EOF
            ;;
        hybrid-amd-nvidia)
            cat > "$env_local" <<'EOF'
# Auto-detected by Veyra install.sh: AMD + NVIDIA hybrid GPU
# Keeps desktop OpenGL/EGL on AMD iGPU while Vulkan/Proton games auto-select NVIDIA.
export LIBVA_DRIVER_NAME=radeonsi
export __GLX_VENDOR_LIBRARY_NAME=mesa
export __EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json
EOF
            ;;
        nvidia-only)
            cat > "$env_local" <<'EOF'
# Auto-detected by Veyra install.sh: NVIDIA-only GPU
export GBM_BACKEND=nvidia-drm
export __GLX_VENDOR_LIBRARY_NAME=nvidia
export LIBVA_DRIVER_NAME=nvidia
EOF
            ;;
    esac
    log_ok "Auto-seeded GPU overrides -> $(pretty_path "$env_local") ($DETECTED_GPU_PROFILE)"
}

# ------------------------------------------------------------------------------
# Step 3b: Install Veyra Pixel Cursors (Hyprcursor + XCursor)
# ------------------------------------------------------------------------------
VEYRA_CURSORS_URL="${VEYRA_CURSORS_URL:-https://github.com/An-deomi/veyra-pixel-cursors.git}"

veyra_cursor_installed() {
    local d
    for d in \
        "$DATA_HOME/icons/Veyra-Pixel-Dark" \
        "$HOME/.icons/Veyra-Pixel-Dark" \
        "/usr/share/icons/Veyra-Pixel-Dark"; do
        if [[ -d "$d/cursors" || -d "$d/hyprcursors" || -f "$d/index.theme" ]]; then
            return 0
        fi
    done
    return 1
}

install_veyra_cursors() {
    if ! (component_selected "hypr" || component_selected "uwsm"); then
        return 0
    fi
    log_step "Checking Veyra Pixel Cursors"
    if veyra_cursor_installed; then
        log_ok "Veyra-Pixel-Dark cursor theme is already installed"
        return 0
    fi
    if [[ "${VEYRA_OFFLINE:-0}" == "1" ]]; then
        log_info "VEYRA_OFFLINE=1 — skipping Veyra Pixel Cursors download"
        return 0
    fi
    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would install Veyra-Pixel-Dark & Veyra-Pixel-Light from $VEYRA_CURSORS_URL into $(pretty_path "$DATA_HOME/icons")"
        return 0
    fi

    local src_dir=""
    if [[ -n "${VEYRA_CURSORS_REPO:-}" && -d "${VEYRA_CURSORS_REPO}/Veyra-Pixel-Dark" ]]; then
        src_dir="$VEYRA_CURSORS_REPO"
    elif command -v git >/dev/null 2>&1; then
        local tmp_cursors
        tmp_cursors="$(mktemp -d "${TMPDIR:-/tmp}/veyra-cursors.XXXXXX")"
        TMP_ITEMS+=("$tmp_cursors")
        if git clone --depth 1 "$VEYRA_CURSORS_URL" "$tmp_cursors/repo" >/dev/null 2>&1 \
            || git -c http.version=HTTP/1.1 clone --depth 1 "$VEYRA_CURSORS_URL" "$tmp_cursors/repo" >/dev/null 2>&1; then
            src_dir="$tmp_cursors/repo"
        else
            log_warn "Could not download Veyra Pixel Cursors (offline or GitHub unreachable); will use Bibata-Modern-Ice fallback if installed"
            return 0
        fi
    else
        log_warn "git unavailable — skipping Veyra Pixel Cursors download"
        return 0
    fi

    mkdir -p -- "$DATA_HOME/icons" "$HOME/.icons"
    local variant installed_any=0
    for variant in Veyra-Pixel-Dark Veyra-Pixel-Light; do
        if [[ -d "$src_dir/$variant" ]]; then
            rm -rf -- "$DATA_HOME/icons/$variant"
            cp -a -- "$src_dir/$variant" "$DATA_HOME/icons/$variant"
            if [[ ! -d "$HOME/.icons/$variant" || -L "$HOME/.icons/$variant" ]]; then
                ln -sfn -- "$DATA_HOME/icons/$variant" "$HOME/.icons/$variant"
            fi
            installed_any=1
        fi
    done

    if [[ "$installed_any" -eq 1 ]]; then
        for default_dir in "$HOME/.icons/default" "$DATA_HOME/icons/default"; do
            if [[ ! -f "$default_dir/index.theme" ]]; then
                mkdir -p -- "$default_dir"
                printf '[Icon Theme]\nInherits=Veyra-Pixel-Dark\n' > "$default_dir/index.theme"
            fi
        done
        log_ok "Installed Veyra-Pixel-Dark & Veyra-Pixel-Light cursors into $(pretty_path "$DATA_HOME/icons")"
    fi
}

install_veyra_cursors

# If Veyra-Pixel-Dark could not be installed (e.g. offline) and Bibata-Modern-Ice
# is available, fall back cleanly so newly deployed configs never point at a missing cursor.
if [[ "$DRY_RUN" -eq 0 ]] && ! veyra_cursor_installed; then
    for bibata_dir in "$HOME/.icons/Bibata-Modern-Ice" "$DATA_HOME/icons/Bibata-Modern-Ice" "/usr/share/icons/Bibata-Modern-Ice"; do
        if [[ -d "$bibata_dir/cursors" || -f "$bibata_dir/index.theme" ]]; then
            [[ -f "$CONFIG_HOME/uwsm/env" ]] && sed -i 's/Veyra-Pixel-Dark/Bibata-Modern-Ice/g' "$CONFIG_HOME/uwsm/env"
            [[ -f "$HOME/.Xresources" ]] && sed -i 's/Veyra-Pixel-Dark/Bibata-Modern-Ice/g' "$HOME/.Xresources"
            log_info "Fell back to Bibata-Modern-Ice cursor theme (Veyra-Pixel-Dark unavailable offline)"
            break
        fi
    done
fi

# Report preserved local files and seed .example templates when absent
log_step "Preserving user-local settings & seeding templates"

if [[ "$NO_AUTODETECT" -eq 0 ]]; then
    detect_hardware_defaults
    log_info "Hardware auto-detect: gpu=$DETECTED_GPU_PROFILE${DETECTED_IGPU_SLOT:+ (iGPU $DETECTED_IGPU_SLOT)}, uwsm=$([[ "$DETECTED_UWSM" -eq 1 ]] && printf 'yes' || printf 'no'), kb=${DETECTED_KB_LAYOUT:-us}"
fi

seed_or_preserve() {
    local target_file="$1"
    local example_file="$2"
    local label="$3"
    local is_userprefs="${4:-0}"

    if [[ -f "$target_file" ]]; then
        log_ok "Preserved existing $label ($(pretty_path "$target_file"))"
    elif [[ -n "$example_file" && -f "$example_file" ]]; then
        if [[ "$DRY_RUN" -eq 1 ]]; then
            log_dry "Would seed $(pretty_path "$target_file") from $(pretty_path "$example_file")"
        else
            mkdir -p -- "$(dirname -- "$target_file")"
            cp -p -- "$example_file" "$target_file"
            if [[ "$is_userprefs" -eq 1 && "$NO_AUTODETECT" -eq 0 ]]; then
                apply_autodetected_userprefs "$target_file"
            fi
            log_ok "Seeded $label -> $(pretty_path "$target_file")"
        fi
    fi
}

# Check example paths from target (or repo source during --dry-run on empty HOME)
USERPREFS_EXAMPLE="$CONFIG_HOME/hypr/examples/userprefs.local.lua.example"
[[ ! -f "$USERPREFS_EXAMPLE" ]] && USERPREFS_EXAMPLE="$SCRIPT_DIR/.config/hypr/examples/userprefs.local.lua.example"

HOTSPOT_EXAMPLE="$CONFIG_HOME/quickshell/hotspot_backend.json.example"
[[ ! -f "$HOTSPOT_EXAMPLE" ]] && HOTSPOT_EXAMPLE="$SCRIPT_DIR/.config/quickshell/hotspot_backend.json.example"

SETTINGS_EXAMPLE="$DATA_HOME/veyra/settings_prefs.json.example"
[[ ! -f "$SETTINGS_EXAMPLE" ]] && SETTINGS_EXAMPLE="$SCRIPT_DIR/.local/share/veyra/settings_prefs.json.example"

if component_selected "hypr"; then
    seed_or_preserve "$CONFIG_HOME/hypr/userprefs.local.lua" "$USERPREFS_EXAMPLE" "Hyprland local prefs" 1
fi
if component_selected "uwsm" && [[ "$NO_AUTODETECT" -eq 0 ]]; then
    seed_uwsm_env_local
fi
if component_selected "quickshell"; then
    seed_or_preserve "$CONFIG_HOME/quickshell/hotspot_backend.json" "$HOTSPOT_EXAMPLE" "Hotspot backend config"
    seed_or_preserve "$STATE_HOME/veyra/settings_prefs.json" "$SETTINGS_EXAMPLE" "Veyra shell preferences"
fi

for optional_local in \
    "$CONFIG_HOME/hypr/monitors.lua" \
    "$CONFIG_HOME/hypr/veyra-settings.lua" \
    "$CONFIG_HOME/hypr/keybinds_custom.lua" \
    "$CONFIG_HOME/hypr/windowrules.local.lua" \
    "$CONFIG_HOME/uwsm/env.local"; do
    if [[ -f "$optional_local" ]]; then
        log_ok "Preserved existing $(pretty_path "$optional_local")"
    fi
done

TODO_JSON="$DATA_HOME/veyra/todo.json"
if [[ -f "$TODO_JSON" ]]; then
    log_ok "Preserved existing $(pretty_path "$TODO_JSON")"
elif [[ "$DRY_RUN" -eq 1 ]]; then
    log_dry "Would initialize empty task list at $(pretty_path "$TODO_JSON")"
else
    mkdir -p -- "$(dirname -- "$TODO_JSON")"
    printf '[]\n' > "$TODO_JSON"
    chmod 600 -- "$TODO_JSON"
    log_ok "Initialized empty task list at $(pretty_path "$TODO_JSON")"
fi

TEMPLATES_DIR="$DATA_HOME/veyra/templates"
if [[ ! -d "$TEMPLATES_DIR" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would create catalog templates directory at $(pretty_path "$TEMPLATES_DIR")"
    else
        mkdir -p -- "$TEMPLATES_DIR"
        log_ok "Initialized catalog templates directory at $(pretty_path "$TEMPLATES_DIR")"
    fi
fi

# ------------------------------------------------------------------------------
# Step 4: Executable Permissions, Starship Symlink & Theme Generation
# ------------------------------------------------------------------------------
log_step "Finalizing permissions, symlinks & dynamic theme palette"

if [[ "$DRY_RUN" -eq 1 ]]; then
    log_dry "Would set chmod +x on helper scripts under ~/.config/{hypr,quickshell}, ~/.local/share/veyra, and ~/.local/bin/steam-veyra-theme"
    log_dry "Would link $(pretty_path "$CONFIG_HOME/starship.toml") -> starship/starship.toml"
    log_dry "Would compile GTK4 live-reload GIO module -> $(pretty_path "$HOME/.local/lib/veyra-gio-modules/libgioveyracss.so")"
    log_dry "Would compile lightweight C telemetry helper -> $(pretty_path "$HOME/.local/bin/veyra-sysmon")"
    if [[ "$INSTALL_SDDM" -eq 1 ]]; then
        log_dry "Would sync wallpaper/palette and run: sudo $(pretty_path "$DATA_HOME/veyra/sddm-theme/install-sddm.sh")"
    fi
else
    CHMOD_COUNT=0
    for sroot in "$CONFIG_HOME/hypr" "$CONFIG_HOME/quickshell" "$DATA_HOME/veyra"; do
        [[ ! -d "$sroot" ]] && continue
        while IFS= read -r -d '' sfile; do
            chmod +x -- "$sfile"
            CHMOD_COUNT=$((CHMOD_COUNT + 1))
        done < <(find "$sroot" -type f -name '*.sh' -print0)

        while IFS= read -r -d '' pyfile; do
            if [[ "$(head -c 2 -- "$pyfile" 2>/dev/null)" == '#!' ]]; then
                chmod +x -- "$pyfile"
                CHMOD_COUNT=$((CHMOD_COUNT + 1))
            fi
        done < <(find "$sroot" -type f -name '*.py' -print0)
    done
    if [[ -f "$HOME/.local/bin/steam-veyra-theme" ]]; then
        chmod +x -- "$HOME/.local/bin/steam-veyra-theme"
        CHMOD_COUNT=$((CHMOD_COUNT + 1))
    fi
    log_ok "Ensured executable permissions on $CHMOD_COUNT script(s)"

    if component_selected "starship"; then
        mkdir -p -- "$CONFIG_HOME"
        ln -sfn -- "starship/starship.toml" "$CONFIG_HOME/starship.toml"
        log_ok "Linked $(pretty_path "$CONFIG_HOME/starship.toml") -> starship/starship.toml"
    fi

    # Build the GTK 4 / Libadwaita live CSS hot-reload GIO module
    GIO_BUILD_PY="$CONFIG_HOME/quickshell/Scripts/theme/gio_gtk4_reload/build.py"
    if component_selected "quickshell" && command -v python3 >/dev/null 2>&1 && [[ -f "$GIO_BUILD_PY" ]]; then
        if HOME="$HOME" PYTHONDONTWRITEBYTECODE=1 python3 "$GIO_BUILD_PY" >/dev/null 2>&1; then
            log_ok "Built GTK4 live-reload GIO module ($(pretty_path "$HOME/.local/lib/veyra-gio-modules/libgioveyracss.so"))"
        else
            log_warn "Skipped building GTK4 live-reload GIO module (ensure gcc, pkgconf, and glib2 headers are installed)"
        fi
    fi

    # Build the lightweight zero-dependency C telemetry helper (falls back to Python if gcc is absent)
    SYSMON_BUILD_PY="$CONFIG_HOME/quickshell/Scripts/system/sysmon/build.py"
    if component_selected "quickshell" && command -v python3 >/dev/null 2>&1 && [[ -f "$SYSMON_BUILD_PY" ]]; then
        if HOME="$HOME" PYTHONDONTWRITEBYTECODE=1 python3 "$SYSMON_BUILD_PY" >/dev/null 2>&1; then
            log_ok "Built C telemetry helper ($(pretty_path "$HOME/.local/bin/veyra-sysmon"))"
        else
            log_warn "Skipped building C telemetry helper (Quickshell will use Python fallback)"
        fi
    fi

    # Reload systemd user units when running inside the real user session
    if [[ "$HOME" == "$REAL_HOME" ]] && command -v systemctl >/dev/null 2>&1; then
        if systemctl --user daemon-reload >/dev/null 2>&1; then
            log_ok "Reloaded systemd user units (optional: systemctl --user enable --now steam-veyra-theme.service)"
        fi
    fi
fi

# Seed initial colorscheme.json when absent so apply_theme.py produces full palettes on fresh installs
STATE_COLORSCHEME="$STATE_HOME/veyra/colorscheme.json"
LEGACY_COLORSCHEME="$CACHE_HOME/quickshell/colorscheme.json"
DEFAULT_PRESET="$CONFIG_HOME/quickshell/theme-presets/orange-window.json"
[[ ! -f "$DEFAULT_PRESET" ]] && DEFAULT_PRESET="$SCRIPT_DIR/.config/quickshell/theme-presets/orange-window.json"

if [[ ! -s "$STATE_COLORSCHEME" && ! -s "$LEGACY_COLORSCHEME" ]]; then
    if [[ "$DRY_RUN" -eq 1 ]]; then
        log_dry "Would seed initial palette $(pretty_path "$STATE_COLORSCHEME") from default preset"
    else
        mkdir -p -- "$(dirname -- "$STATE_COLORSCHEME")"
        if [[ -s "$DEFAULT_PRESET" ]]; then
            cp -p -- "$DEFAULT_PRESET" "$STATE_COLORSCHEME"
        else
            cat > "$STATE_COLORSCHEME" <<'EOF'
{
  "name": "Veyra Default",
  "bg": "#080a0b",
  "fg": "#f0f2f4",
  "accent": "#65b2cc",
  "accentComplementary": "#6564cc"
}
EOF
        fi
        log_ok "Seeded initial colorscheme at $(pretty_path "$STATE_COLORSCHEME")"
    fi
fi

APPLY_THEME_PY="$CONFIG_HOME/quickshell/Scripts/theme/apply_theme.py"
if [[ "$DRY_RUN" -eq 1 ]]; then
    log_dry "Would run: python3 $(pretty_path "$APPLY_THEME_PY")"
elif command -v python3 >/dev/null 2>&1 && [[ -f "$APPLY_THEME_PY" ]]; then
    if [[ -n "${WAYLAND_DISPLAY:-}" && "$HOME" == "$REAL_HOME" ]]; then
        if PYTHONDONTWRITEBYTECODE=1 python3 "$APPLY_THEME_PY" >/dev/null 2>&1; then
            log_ok "Applied Veyra dynamic theme across connected apps"
        else
            log_warn "apply_theme.py reported a non-fatal error; checking fallback palette files"
        fi
    else
        # Headless / TTY / isolated-HOME run: stub out live-session signaling binaries
        # so apply_theme.py writes all target config files cleanly without touching any
        # outer desktop session (hyprctl, pkill, gsettings, dbus-send, systemctl).
        SHIM_DIR="$(mktemp -d "${TMPDIR:-/tmp}/veyra-install-shims.XXXXXX")"
        TMP_ITEMS+=("$SHIM_DIR")
        for shim_cmd in hyprctl pkill gsettings dbus-send systemctl; do
            printf '#!/bin/sh\nexit 0\n' > "$SHIM_DIR/$shim_cmd"
            chmod +x -- "$SHIM_DIR/$shim_cmd"
        done

        if env \
            -u DISPLAY \
            -u WAYLAND_DISPLAY \
            -u HYPRLAND_INSTANCE_SIGNATURE \
            -u DBUS_SESSION_BUS_ADDRESS \
            VEYRA_SAFE_TEST=1 \
            PATH="$SHIM_DIR:$PATH" \
            HOME="$HOME" \
            XDG_CONFIG_HOME="$CONFIG_HOME" \
            XDG_DATA_HOME="$DATA_HOME" \
            XDG_STATE_HOME="$STATE_HOME" \
            XDG_CACHE_HOME="$CACHE_HOME" \
            PYTHONDONTWRITEBYTECODE=1 \
            python3 "$APPLY_THEME_PY" >/dev/null 2>&1; then
            log_ok "Generated initial Veyra theme palettes (headless-safe mode)"
        else
            log_warn "apply_theme.py encountered an issue in headless mode; applying static fallbacks"
        fi
    fi
else
    log_warn "python3 not found — seeding static fallback palette files"
fi

# Static fallback guarantee for generated files required at startup
if [[ "$DRY_RUN" -eq 0 ]]; then
    if [[ ! -s "$CONFIG_HOME/hypr/colors.local.lua" && -s "$CONFIG_HOME/hypr/colors.lua" ]]; then
        cp -p -- "$CONFIG_HOME/hypr/colors.lua" "$CONFIG_HOME/hypr/colors.local.lua"
        log_ok "Seeded fallback $(pretty_path "$CONFIG_HOME/hypr/colors.local.lua")"
    fi
    if [[ ! -s "$CONFIG_HOME/kitty/theme.conf" && -s "$CONFIG_HOME/kitty/themes/noctalia.conf" ]]; then
        cp -p -- "$CONFIG_HOME/kitty/themes/noctalia.conf" "$CONFIG_HOME/kitty/theme.conf"
        log_ok "Seeded fallback $(pretty_path "$CONFIG_HOME/kitty/theme.conf")"
    fi

    # Live reload when running --update inside an active Hyprland session
    if [[ "$DO_UPDATE" -eq 1 && -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && "$HOME" == "$REAL_HOME" ]]; then
        log_step "Reloading live session (--update)"
        if command -v hyprctl >/dev/null 2>&1; then
            hyprctl reload >/dev/null 2>&1 && log_ok "Reloaded Hyprland configuration" || log_warn "hyprctl reload reported an error"
        fi
        if pgrep -u "$CURRENT_UID" -x hypridle >/dev/null 2>&1 && command -v hyprctl >/dev/null 2>&1; then
            pkill -u "$CURRENT_UID" -x hypridle >/dev/null 2>&1 || true
            sleep 0.2
            hyprctl eval 'hl.exec_cmd("hypridle")' >/dev/null 2>&1 && log_ok "Restarted hypridle" || true
        fi
    fi

    # Optional system-wide Veyra Glass SDDM login theme installation
    if [[ "$INSTALL_SDDM" -eq 1 ]]; then
        log_step "Installing Veyra Glass SDDM theme"
        if [[ -x "$DATA_HOME/veyra/sddm-theme/sync-sddm-wallpaper.sh" ]]; then
            "$DATA_HOME/veyra/sddm-theme/sync-sddm-wallpaper.sh" >/dev/null 2>&1 || true
        fi
        sudo "$DATA_HOME/veyra/sddm-theme/install-sddm.sh"
        log_ok "Installed Veyra Glass SDDM theme"
    else
        log_info "Tip: To install the Veyra Glass SDDM login theme, run: ./install.sh --sddm (or sudo ~/.local/share/veyra/sddm-theme/install-sddm.sh)"
    fi
fi

# ------------------------------------------------------------------------------
# Step 5: Run Veyra Doctor Verification
# ------------------------------------------------------------------------------
log_step "Running Veyra Doctor verification"

DOCTOR_SH="$SCRIPT_DIR/doctor.sh"
if [[ ! -x "$DOCTOR_SH" ]]; then
    log_warn "doctor.sh not found or not executable at $DOCTOR_SH"
elif [[ "$DRY_RUN" -eq 1 ]]; then
    log_dry "Would run: $DOCTOR_SH${COLOR_FLAG:+ $COLOR_FLAG}"
    printf '\n%s%s✓ Dry-run complete. Re-run ./install.sh without --dry-run to apply changes.%s\n\n' \
        "$C_GREEN" "$C_BOLD" "$C_RESET"
else
    DOCTOR_ARGS=()
    [[ -n "$COLOR_FLAG" ]] && DOCTOR_ARGS+=("$COLOR_FLAG")
    "$DOCTOR_SH" "${DOCTOR_ARGS[@]}"
fi
