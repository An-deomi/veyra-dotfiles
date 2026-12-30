#!/usr/bin/env bash
# ==============================================================================
# Veyra Dotfiles — Fast Shallow-Clone Bootstrapper (bootstrap.sh)
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/An-deomi/veyra-dotfiles/main/bootstrap.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/An-deomi/veyra-dotfiles/main/bootstrap.sh | bash -s -- --no-deps --only hypr,quickshell
# ==============================================================================
set -euo pipefail

REPO_URL="${VEYRA_REPO_URL:-https://github.com/An-deomi/veyra-dotfiles.git}"
TARGET_DIR="${VEYRA_DIR:-$HOME/dotfiles}"

if [[ "$(id -u)" -eq 0 ]]; then
    printf 'Error: Do not run bootstrap.sh as root. Run as your regular user.\n' >&2
    exit 1
fi

if ! command -v git >/dev/null 2>&1; then
    printf 'Error: git is required. Install it first (e.g. sudo pacman -S git).\n' >&2
    exit 1
fi

if [[ -d "$TARGET_DIR/.git" ]]; then
    printf '▸ Updating existing Veyra checkout in %s...\n' "$TARGET_DIR"
    git -C "$TARGET_DIR" pull --ff-only
elif [[ -e "$TARGET_DIR" ]]; then
    printf 'Error: %s already exists and is not a git repository. Set VEYRA_DIR to another path.\n' "$TARGET_DIR" >&2
    exit 1
else
    printf '▸ Shallow-cloning Veyra Dotfiles into %s...\n' "$TARGET_DIR"
    if ! git clone --depth 1 "$REPO_URL" "$TARGET_DIR"; then
        printf '▸ Retrying clone over HTTP/1.1...\n'
        rm -rf -- "$TARGET_DIR"
        git -c http.version=HTTP/1.1 clone --depth 1 "$REPO_URL" "$TARGET_DIR"
    fi
fi

cd "$TARGET_DIR"
exec ./install.sh "$@"
