#!/usr/bin/env bash
set -euo pipefail

USER_HOME="${HOME}"
if [[ "${EUID:-$(id -u)}" -eq 0 && -n "${SUDO_USER:-}" ]]; then
    USER_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
fi

STAGE_DIR="$USER_HOME/.local/share/veyra/sddm-theme"
SYSTEM_DIR="/usr/share/sddm/themes/veyra-glass"
SCHEME_JSON="$USER_HOME/.local/state/veyra/colorscheme.json"
PREFS_JSON="$USER_HOME/.local/state/veyra/settings_prefs.json"
CURRENT_WP_QS="$USER_HOME/.cache/quickshell/current_wallpaper"
CURRENT_WP_FILE="$USER_HOME/.cache/current_wallpaper"
WP_DIR="$USER_HOME/Pictures/Wallpapers"

WP_PATH=""
if [[ -f "$PREFS_JSON" ]]; then
    CUSTOM_WP="$(python3 - "$PREFS_JSON" "$USER_HOME" <<'PYEOF'
import json, os, pathlib, sys
prefs_path = pathlib.Path(sys.argv[1])
user_home = sys.argv[2]
try:
    data = json.loads(prefs_path.read_text(encoding="utf-8"))
    raw = str(data.get("lockScreenCustomWallpaper") or "").strip()
    if raw:
        if raw.startswith("~/"):
            raw = os.path.join(user_home, raw[2:])
        p = pathlib.Path(raw)
        if p.is_file():
            print(str(p))
except Exception:
    pass
PYEOF
    )"
    if [[ -n "$CUSTOM_WP" && -f "$CUSTOM_WP" ]]; then
        WP_PATH="$CUSTOM_WP"
    fi
fi

for wp_cache in "$CURRENT_WP_QS" "$CURRENT_WP_FILE"; do
    if [[ -z "$WP_PATH" && -f "$wp_cache" ]]; then
        WP_NAME="$(head -n1 "$wp_cache" | tr -d '\r\n')"
        if [[ -n "$WP_NAME" ]]; then
            [[ "$WP_NAME" = /* ]] && WP_PATH="$WP_NAME" || WP_PATH="$WP_DIR/$WP_NAME"
            [[ -f "$WP_PATH" ]] || WP_PATH=""
        fi
    fi
done
if [[ -z "$WP_PATH" ]] && command -v awww >/dev/null 2>&1; then
    WP_PATH="$(awww query 2>/dev/null | sed -n 's/.*currently displaying: image: //p' | head -n1 || true)"
fi

if [[ -n "$WP_PATH" && -f "$WP_PATH" ]]; then
    if [[ "${WP_PATH,,}" =~ \.(mp4|webm|mkv|mov|m4v)$ ]]; then
        if command -v ffmpeg >/dev/null 2>&1; then
            ffmpeg -y -v error -i "$WP_PATH" -frames:v 1 -q:v 2 "$STAGE_DIR/background.jpg"
            echo "Updated staged SDDM wallpaper (video frame) from: $WP_PATH"
        else
            echo "Skipped video wallpaper for SDDM (ffmpeg not installed): $WP_PATH" >&2
        fi
    elif [[ "${WP_PATH,,}" =~ \.(gif|webp|avif|jxl)$ ]] && command -v magick >/dev/null 2>&1; then
        magick "${WP_PATH}[0]" -strip -quality 92 "$STAGE_DIR/background.jpg"
        echo "Updated staged SDDM wallpaper from: $WP_PATH"
    else
        cp -f "$WP_PATH" "$STAGE_DIR/background.jpg"
        echo "Updated staged SDDM wallpaper from: $WP_PATH"
    fi
fi

if [[ -f "$USER_HOME/.face" ]]; then
    cp -f "$USER_HOME/.face" "$STAGE_DIR/avatar.jpg"
fi

python3 - "$SCHEME_JSON" "$PREFS_JSON" "$STAGE_DIR/theme.conf" <<'PYEOF'
import json, math, pathlib, sys

scheme_path = pathlib.Path(sys.argv[1])
prefs_path = pathlib.Path(sys.argv[2])
conf_path = pathlib.Path(sys.argv[3])

bg = "#08080c"
fg = "#f0eff4"
accent = "#47688b"
comp = "#8a4562"

if scheme_path.is_file():
    try:
        data = json.loads(scheme_path.read_text(encoding="utf-8"))
        bg = str(data.get("opaqueBg") or data.get("bg") or bg)
        fg = str(data.get("fg") or fg)
        accent = str(data.get("accent") or accent)
        comp = str(data.get("accentComplementary") or comp)
    except Exception:
        pass

prefs = {}
if prefs_path.is_file():
    try:
        loaded = json.loads(prefs_path.read_text(encoding="utf-8"))
        if isinstance(loaded, dict):
            prefs = loaded
    except Exception:
        pass

def pref_bool(key: str, default: bool) -> str:
    val = prefs.get(key)
    if isinstance(val, bool):
        return "true" if val else "false"
    return "true" if default else "false"

def pref_float(key: str, default: float, lo: float, hi: float) -> str:
    val = prefs.get(key)
    try:
        num = float(val) if val is not None else default
        if not math.isfinite(num):
            num = default
    except (TypeError, ValueError):
        num = default
    clamped = max(lo, min(hi, num))
    return f"{clamped:.2f}"

raw_auth_style = str(prefs.get("lockScreenAuthStyle") or "regular").strip().lower()
auth_style = raw_auth_style if raw_auth_style in ("regular", "compact") else "regular"

clock24h = pref_bool("lockScreen24h", True)
show_clock = pref_bool("lockScreenShowClock", True)
show_date = pref_bool("lockScreenShowDate", True)
bg_blur = pref_float("lockScreenBackgroundBlur", 1.0, 0.0, 1.0)
bg_dim = pref_float("lockScreenBackgroundDim", 0.7, 0.0, 0.95)
auth_opacity = pref_float("lockScreenAuthOpacity", 1.0, 0.25, 1.0)
show_mascot = pref_bool("lockScreenShowMascot", True)

conf_path.write_text(
    "[General]\n"
    "background=background.jpg\n"
    "font=Geist\n"
    f"accent={accent}\n"
    f"accentComplementary={comp}\n"
    f"bg={bg}\n"
    f"fg={fg}\n"
    f"clock24h={clock24h}\n"
    f"showClock={show_clock}\n"
    f"showDate={show_date}\n"
    f"backgroundBlur={bg_blur}\n"
    f"backgroundDim={bg_dim}\n"
    f"authStyle={auth_style}\n"
    f"authOpacity={auth_opacity}\n"
    f"showMascot={show_mascot}\n",
    encoding="utf-8",
)
PYEOF

if [[ -d "$SYSTEM_DIR" ]]; then
    if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
        install -m 0644 "$STAGE_DIR/theme.conf" "$SYSTEM_DIR/theme.conf"
        [[ -f "$STAGE_DIR/background.jpg" ]] && install -m 0644 "$STAGE_DIR/background.jpg" "$SYSTEM_DIR/background.jpg"
        [[ -f "$STAGE_DIR/avatar.jpg" ]] && install -m 0644 "$STAGE_DIR/avatar.jpg" "$SYSTEM_DIR/avatar.jpg"
        if [[ -n "${SUDO_USER:-}" && "${SUDO_USER}" != "root" ]]; then
            for data_file in theme.conf background.jpg avatar.jpg; do
                [[ -f "$SYSTEM_DIR/$data_file" ]] && chown "${SUDO_USER}:root" "$SYSTEM_DIR/$data_file"
            done
        fi
        echo "Synced into $SYSTEM_DIR"
    elif [[ -w "$SYSTEM_DIR/theme.conf" ]]; then
        cat "$STAGE_DIR/theme.conf" > "$SYSTEM_DIR/theme.conf"
        [[ -f "$STAGE_DIR/background.jpg" && -w "$SYSTEM_DIR/background.jpg" ]] && cat "$STAGE_DIR/background.jpg" > "$SYSTEM_DIR/background.jpg"
        [[ -f "$STAGE_DIR/avatar.jpg" && -w "$SYSTEM_DIR/avatar.jpg" ]] && cat "$STAGE_DIR/avatar.jpg" > "$SYSTEM_DIR/avatar.jpg"
        echo "Synced into $SYSTEM_DIR (passwordless)"
    else
        echo "Updated staged theme in $STAGE_DIR (run with sudo to push to $SYSTEM_DIR)"
    fi
else
    echo "Updated staged theme in $STAGE_DIR (SDDM theme not installed in $SYSTEM_DIR)"
fi
