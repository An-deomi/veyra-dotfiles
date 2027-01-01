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

resolve_sddm_theme_settings() {
    local user_home="${HOME:-}"
    if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
        local sudo_home
        sudo_home="$(getent passwd "$SUDO_USER" 2>/dev/null | cut -d: -f6 || true)"
        if [[ -n "$sudo_home" ]]; then
            user_home="$sudo_home"
        fi
    fi

    local detected_cursor="" detected_size="" detected_font="" detected_font_size=""
    if command -v python3 >/dev/null 2>&1 && [[ -n "$user_home" ]]; then
        local prefs_out
        prefs_out="$(python3 - "$user_home" <<'PY' 2>/dev/null || true
import configparser
import json
import re
import sys
from pathlib import Path

home = Path(sys.argv[1])

def read_text(path: Path) -> str:
    try:
        return path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        return ""

def lua_str(text: str, key: str) -> str:
    m = re.search(rf'\b{re.escape(key)}\s*=\s*"([^"\r\n]+)"', text)
    return m.group(1).strip() if m else ""

def lua_int(text: str, key: str) -> str:
    m = re.search(rf"\b{re.escape(key)}\s*=\s*(\d+)", text)
    return m.group(1) if m else ""

def read_json(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}

def read_ini(path: Path, section: str, key: str) -> str:
    cfg = configparser.ConfigParser(interpolation=None)
    cfg.optionxform = str
    try:
        cfg.read(path, encoding="utf-8")
        return cfg.get(section, key, fallback="").strip()
    except (OSError, configparser.Error):
        return ""

veyra_lua = read_text(home / ".config/hypr/veyra-settings.lua")
user_lua = read_text(home / ".config/hypr/userprefs.local.lua")
settings = read_json(home / ".local/state/veyra/settings_prefs.json")
gtk_ini = home / ".config/gtk-3.0/settings.ini"
qt6_conf = home / ".config/qt6ct/qt6ct.conf"

cursor_theme = (
    lua_str(veyra_lua, "cursor_theme")
    or str(settings.get("cursorTheme") or "").strip()
    or lua_str(user_lua, "cursor_theme")
    or read_ini(gtk_ini, "Settings", "gtk-cursor-theme-name")
)
cursor_size = (
    lua_int(veyra_lua, "cursor_size")
    or str(settings.get("cursorSize") or "").strip()
    or lua_int(user_lua, "cursor_size")
    or read_ini(gtk_ini, "Settings", "gtk-cursor-theme-size")
)

gtk_font = read_ini(gtk_ini, "Settings", "gtk-font-name")
gtk_family, gtk_size = "", ""
if gtk_font:
    m = re.match(r"^(.*?)\s+(\d+)$", gtk_font)
    if m:
        gtk_family, gtk_size = m.group(1).strip(), m.group(2)
    else:
        gtk_family = gtk_font

qt_font = read_ini(qt6_conf, "Fonts", "general").strip('"').strip("'")
qt_size = ""
if qt_font:
    parts = [p.strip() for p in qt_font.split(",")]
    if len(parts) >= 2 and parts[1].isdigit():
        qt_size = parts[1]

font_family = str(settings.get("fontFamily") or "").strip() or gtk_family
font_size = gtk_size or qt_size

def clean(val: str) -> str:
    return re.sub(r"[\x00-\x1f\x7f]+", "", str(val)).strip()

print(clean(cursor_theme))
print(clean(cursor_size))
print(clean(font_family))
print(clean(font_size))
PY
)"
        {
            IFS= read -r detected_cursor || true
            IFS= read -r detected_size || true
            IFS= read -r detected_font || true
            IFS= read -r detected_font_size || true
        } <<< "$prefs_out"
    fi

    sanitize_line() {
        printf '%s' "$1" | tr -d '\000-\037\177' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'
    }

    CURSOR_THEME="$(sanitize_line "${SDDM_CURSOR_THEME:-${detected_cursor:-}}")"
    [[ -z "$CURSOR_THEME" ]] && CURSOR_THEME="Bibata-Modern-Ice"

    local raw_size
    raw_size="$(sanitize_line "${SDDM_CURSOR_SIZE:-${detected_size:-}}")"
    if [[ "$raw_size" =~ ^[0-9]+$ ]] && (( raw_size >= 8 && raw_size <= 256 )); then
        CURSOR_SIZE="$raw_size"
    else
        CURSOR_SIZE="24"
    fi

    local override_font
    override_font="$(sanitize_line "${SDDM_FONT:-}")"
    if [[ -n "$override_font" ]]; then
        FONT_SPEC="$override_font"
    else
        local font_family raw_font_size font_size
        font_family="$(sanitize_line "${SDDM_FONT_FAMILY:-${detected_font:-}}")"
        [[ -z "$font_family" ]] && font_family="Geist"
        raw_font_size="$(sanitize_line "${SDDM_FONT_SIZE:-${detected_font_size:-}}")"
        if [[ "$raw_font_size" =~ ^[0-9]+$ ]] && (( raw_font_size >= 6 && raw_font_size <= 72 )); then
            font_size="$raw_font_size"
        else
            font_size="11"
        fi
        FONT_SPEC="${font_family},${font_size},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    fi
}

resolve_sddm_theme_settings
rm -f "$LEGACY_CONF_FILE"
cat > "$CONF_FILE" <<EOF
[Theme]
Current=veyra-glass
CursorTheme=${CURSOR_THEME}
CursorSize=${CURSOR_SIZE}
Font=${FONT_SPEC}
EOF
chmod 0644 "$CONF_FILE"

if [[ ! -d /usr/lib/qt6/qml/Qt5Compat/GraphicalEffects && ! -d /usr/lib64/qt6/qml/Qt5Compat/GraphicalEffects ]]; then
    echo "WARNING: Qt6 Qt5Compat.GraphicalEffects module was not found (required by Main.qml)." >&2
    echo "         Install 'qt6-5compat' (e.g. sudo pacman -S qt6-5compat) before rebooting into SDDM." >&2
fi

echo "Installed Veyra Glass SDDM theme to $TARGET_DIR"
echo "Active config written to $CONF_FILE"
echo "Note: SDDM reads $CONF_DIR on service startup, so reboot (or run 'sudo systemctl restart sddm', which closes open apps) to see the new theme."
echo "To revert later: sudo $0 --uninstall"
