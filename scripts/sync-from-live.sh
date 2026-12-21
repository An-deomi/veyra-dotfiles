#!/usr/bin/env bash
# ==============================================================================
# Veyra Dotfiles — Sync Live Configs into Repo + Run Quality & Leak Checks
# Copies edited live rice files from $HOME into this repository while excluding
# private, machine-local, and runtime-generated artifacts, then validates tests,
# QML syntax, Hyprland config health, and personal-path leaks.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
REPO_DIR="$(cd -- "$SCRIPT_DIR/.." && pwd -P)"

DRY_RUN=0
RUN_CHECKS=1

usage() {
    cat <<'EOF'
Usage: ./scripts/sync-from-live.sh [OPTIONS]

Sync live desktop configurations from $HOME into this repository and verify
repository health (privacy leak scan, Python tests, qmllint, Hyprland config).

Options:
  -n, --dry-run    Preview rsync changes without writing files into the repo
      --no-check   Sync files only; skip unit tests, qmllint, and health checks
  -h, --help       Show this help message and exit
EOF
}

while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--dry-run)
            DRY_RUN=1
            shift
            ;;
        --no-check)
            RUN_CHECKS=0
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'Error: Unknown option: %s\n\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

RSYNC_COMMON=(
    -rlptDm
    --exclude='.git/'
    --exclude='__pycache__/'
    --exclude='*.pyc'
    --exclude='*.pyo'
    --exclude='*.pyd'
    --exclude='*.bak'
    --exclude='*.bak*'
    --exclude='*backup*'
    --exclude='*.minflair-backup'
    --exclude='*.veyra-backup'
    --exclude='*.before-*'
    --exclude='*.tmp'
    --exclude='.*.tmp'
    --exclude='*~'
    --exclude='.DS_Store'
)
if [[ "$DRY_RUN" -eq 1 ]]; then
    RSYNC_COMMON+=(--dry-run --itemize-changes)
fi

sync_dir() {
    local src="$1"
    local dst="$2"
    shift 2
    if [[ ! -d "$src" ]]; then
        return 0
    fi
    if [[ "$DRY_RUN" -eq 0 ]]; then
        mkdir -p -- "$dst"
    fi
    rsync "${RSYNC_COMMON[@]}" "$@" "${src%/}/" "${dst%/}/"
}

sync_file() {
    local src="$1"
    local dst="$2"
    if [[ ! -f "$src" ]]; then
        return 0
    fi
    if [[ "$DRY_RUN" -eq 0 ]]; then
        mkdir -p -- "$(dirname -- "$dst")"
    fi
    rsync "${RSYNC_COMMON[@]}" "$src" "$dst"
}

printf '▸ Syncing live Veyra configurations from %s into %s\n' "$HOME" "$REPO_DIR"

# Hyprland (anchored excludes keep modules/monitors.lua tracked cleanly)
sync_dir "$HOME/.config/hypr" "$REPO_DIR/.config/hypr" \
    --exclude='/monitors.lua' \
    --exclude='/userprefs.local.lua' \
    --exclude='/veyra-settings.lua' \
    --exclude='/keybinds_custom.lua' \
    --exclude='/windowrules.local.lua' \
    --exclude='/colors.local.lua' \
    --exclude='/hyprtoolkit.conf' \
    --exclude='/.userprefs.*' \
    --exclude='/.veyra-settings.*'

# Quickshell
sync_dir "$HOME/.config/quickshell" "$REPO_DIR/.config/quickshell" \
    --exclude='/hotspot_backend.json'

# Terminal, prompt, shell, system monitors, compositor environment & autostart
sync_dir "$HOME/.config/kitty" "$REPO_DIR/.config/kitty" \
    --exclude='/theme.conf'
sync_dir "$HOME/.config/foot" "$REPO_DIR/.config/foot" \
    --exclude='/themes/noctalia'
sync_dir "$HOME/.config/fastfetch" "$REPO_DIR/.config/fastfetch" \
    --exclude='/themes/noctalia.jsonc'
sync_dir "$HOME/.config/starship" "$REPO_DIR/.config/starship"
sync_dir "$HOME/.config/fish" "$REPO_DIR/.config/fish" \
    --exclude='/fish_variables'
sync_dir "$HOME/.config/btop" "$REPO_DIR/.config/btop" \
    --exclude='/themes/quickshell.theme'
sync_dir "$HOME/.config/cava" "$REPO_DIR/.config/cava" \
    --exclude='/shaders/' \
    --exclude='/themes/'
sync_dir "$HOME/.config/uwsm" "$REPO_DIR/.config/uwsm"
sync_dir "$HOME/.config/fontconfig" "$REPO_DIR/.config/fontconfig"
sync_dir "$HOME/.config/autostart" "$REPO_DIR/.config/autostart" \
    --exclude='/luatools-overlay.desktop'

# Systemd user units, Steam CEF script & Xresources
sync_file "$HOME/.config/systemd/user/steam-veyra-theme.service" \
    "$REPO_DIR/.config/systemd/user/steam-veyra-theme.service"
sync_file "$HOME/.config/systemd/user/fast-alt-tab.service" \
    "$REPO_DIR/.config/systemd/user/fast-alt-tab.service"
sync_file "$HOME/.local/bin/steam-veyra-theme" \
    "$REPO_DIR/.local/bin/steam-veyra-theme"
sync_file "$HOME/.Xresources" "$REPO_DIR/.Xresources"

# Custom Noctalia templates & SDDM theme (exclude personal images & .bg-source)
sync_dir "$HOME/.local/share/veyra/custom_templates" \
    "$REPO_DIR/.local/share/veyra/custom_templates"
sync_dir "$HOME/.local/share/veyra/sddm-theme" \
    "$REPO_DIR/.local/share/veyra/sddm-theme" \
    --exclude='/.bg-source' \
    --exclude='/background.jpg' \
    --exclude='/avatar.jpg' \
    --exclude='/theme.conf'

if [[ -f "$REPO_DIR/.config/quickshell/docs/COMMUNITY_EXTENSIONS.md" ]]; then
    sync_file "$REPO_DIR/.config/quickshell/docs/COMMUNITY_EXTENSIONS.md" \
        "$REPO_DIR/docs/COMMUNITY_EXTENSIONS.md"
fi

printf '  [ OK ] Live file sync complete%s\n' "$([[ "$DRY_RUN" -eq 1 ]] && printf ' (dry-run)' || true)"

if [[ "$RUN_CHECKS" -eq 1 ]]; then
    printf '\n▸ Running verification checks\n'

    # 1. Privacy / hardcoded /home/<user>/ leak scan across the repository
    LEAKS=()
    while IFS= read -r hit; do
        [[ -z "$hit" ]] && continue
        file_part="${hit%%:*}"
        rest_part="${hit#*:}"
        while IFS= read -r mpath; do
            [[ -z "$mpath" ]] && continue
            muser="${mpath#/home/}"
            muser="${muser%/}"
            case "$muser" in
                user|username|you|your-user|your_user|example|alice|bob|other_user)
                    continue
                    ;;
            esac
            LEAKS+=("${file_part#"$REPO_DIR"/}: $mpath")
        done < <(printf '%s\n' "$rest_part" | grep -oE '/home/[A-Za-z0-9._-]+/' || true)
    done < <(
        grep -rnI \
            --exclude-dir=.git \
            --exclude-dir=__pycache__ \
            --exclude-dir=docs \
            --exclude-dir=assets \
            --exclude='README*.md' \
            --exclude='*.bak*' \
            --exclude='*backup*' \
            '/home/[A-Za-z0-9._-]\{1,\}/' "$REPO_DIR" 2>/dev/null || true
    )

    if (( ${#LEAKS[@]} > 0 )); then
        printf '  [FAIL] Hardcoded /home/<user>/ path leak(s) found:\n' >&2
        printf '    %s\n' "${LEAKS[@]}" >&2
        exit 1
    fi
    printf '  [ OK ] Leak scan: 0 hardcoded /home/<user>/ paths\n'

    # 2. Shell script syntax checks
    bash -n "$REPO_DIR/install.sh" "$REPO_DIR/doctor.sh" "$REPO_DIR/scripts/sync-from-live.sh"
    if [[ -f "$REPO_DIR/.local/share/veyra/sddm-theme/install-sddm.sh" ]]; then
        bash -n "$REPO_DIR/.local/share/veyra/sddm-theme/install-sddm.sh"
    fi
    printf '  [ OK ] Bash syntax check passed (install.sh, doctor.sh, sync-from-live.sh)\n'

    # 3 & 4. Full Veyra check suite on the synced repository copy (falls back to $HOME checks)
    if [[ -x "$REPO_DIR/.config/quickshell/Scripts/check.sh" ]]; then
        PYTHONDONTWRITEBYTECODE=1 "$REPO_DIR/.config/quickshell/Scripts/check.sh"
        printf '  [ OK ] Synced repository check.sh passed\n'
    else
        if [[ -d "$HOME/.config/quickshell/Tests" ]]; then
            PYTHONDONTWRITEBYTECODE=1 python3 -m unittest discover -s "$HOME/.config/quickshell/Tests"
            printf '  [ OK ] Python unit tests passed\n'
        fi

        if command -v qmllint >/dev/null 2>&1 && [[ -d "$HOME/.config/quickshell" ]]; then
            mapfile -t QML_FILES < <(find "$HOME/.config/quickshell" -type f -name '*.qml' | sort)
            if (( ${#QML_FILES[@]} > 0 )); then
                QML_OUT="$(qmllint "${QML_FILES[@]}" 2>&1)" || {
                    printf '%s\n' "$QML_OUT" >&2
                    exit 1
                }
                printf '  [ OK ] qmllint passed (%d QML files)\n' "${#QML_FILES[@]}"
            fi
        fi
    fi

    # 5. Live Hyprland configerrors check when running in an active session
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]] && command -v hyprctl >/dev/null 2>&1; then
        CFG_ERRS="$(hyprctl configerrors 2>/dev/null | sed '/^[[:space:]]*$/d' || true)"
        if [[ -n "$CFG_ERRS" ]]; then
            printf '  [FAIL] hyprctl configerrors reported errors:\n%s\n' "$CFG_ERRS" >&2
            exit 1
        fi
        printf '  [ OK ] hyprctl configerrors: 0 errors\n'
    fi
fi

printf '\n▸ Repository git status\n'
git -C "$REPO_DIR" status -s || true
git -C "$REPO_DIR" diff --stat || true
