#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TARGET_DIR="/usr/share/sddm/themes/veyra-glass"
CONF_DIR="/etc/sddm.conf.d"
LEGACY_CONF_FILE="$CONF_DIR/99-veyra-theme.conf"
CONF_FILE="$CONF_DIR/zzz-veyra-theme.conf"

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "Please run as root: sudo $0 ${*:-}" >&2
    exit 1
fi

if [[ "${1:-}" == "--uninstall" ]]; then
    rm -f "$LEGACY_CONF_FILE" "$CONF_FILE"
    rm -rf "$TARGET_DIR"
    echo "Removed Veyra Glass SDDM theme, $LEGACY_CONF_FILE, and $CONF_FILE."
    echo "SDDM will fall back to your previous configuration in $CONF_DIR."
    exit 0
fi

STAMP="$(date +%Y%m%d-%H%M%S)"
if [[ -d "$CONF_DIR" ]]; then
    cp -a "$CONF_DIR" "/etc/sddm.conf.d.veyra-backup-$STAMP"
    echo "Backed up $CONF_DIR -> /etc/sddm.conf.d.veyra-backup-$STAMP"
fi

mkdir -p "$TARGET_DIR" "$CONF_DIR"
install -m 0644 "$SCRIPT_DIR/metadata.desktop" "$TARGET_DIR/metadata.desktop"
install -m 0644 "$SCRIPT_DIR/theme.conf" "$TARGET_DIR/theme.conf"
install -m 0644 "$SCRIPT_DIR/Main.qml" "$TARGET_DIR/Main.qml"
install -d -m 0755 "$TARGET_DIR/assets"
rm -f "$TARGET_DIR/assets/"*.svg
if compgen -G "$SCRIPT_DIR/assets/*.svg" >/dev/null; then
    install -m 0644 "$SCRIPT_DIR/assets/"*.svg "$TARGET_DIR/assets/"
fi
if [[ -f "$SCRIPT_DIR/background.jpg" ]]; then
    install -m 0644 "$SCRIPT_DIR/background.jpg" "$TARGET_DIR/background.jpg"
else
    touch "$TARGET_DIR/background.jpg" && chmod 0644 "$TARGET_DIR/background.jpg"
fi
if [[ -f "$SCRIPT_DIR/avatar.jpg" ]]; then
    install -m 0644 "$SCRIPT_DIR/avatar.jpg" "$TARGET_DIR/avatar.jpg"
else
    touch "$TARGET_DIR/avatar.jpg" && chmod 0644 "$TARGET_DIR/avatar.jpg"
fi

# Allow the installing desktop user to live-sync only the 3 pure data files
# (theme.conf, background.jpg, avatar.jpg) on wallpaper changes without sudo,
# while keeping Main.qml, metadata.desktop, and the directory strictly root-owned.
if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
    for data_file in theme.conf background.jpg avatar.jpg; do
        if [[ -f "$TARGET_DIR/$data_file" ]]; then
            chown "${SUDO_USER}:root" "$TARGET_DIR/$data_file"
            chmod 0644 "$TARGET_DIR/$data_file"
        fi
    done
    echo "Enabled passwordless live wallpaper/palette sync for user '$SUDO_USER' on SDDM data files."
fi

rm -f "$LEGACY_CONF_FILE"
cat > "$CONF_FILE" <<'EOF'
[Theme]
Current=veyra-glass
CursorTheme=Bibata-Modern-Ice
CursorSize=24
Font=Geist,11,-1,5,400,0,0,0,0,0,0,0,0,0,0,1
EOF
chmod 0644 "$CONF_FILE"

echo "Installed Veyra Glass SDDM theme to $TARGET_DIR"
echo "Active config written to $CONF_FILE"
echo "Note: SDDM reads $CONF_DIR on service startup, so reboot (or run 'sudo systemctl restart sddm', which closes open apps) to see the new theme."
echo "To revert later: sudo $0 --uninstall"
