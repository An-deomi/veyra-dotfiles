#!/usr/bin/env bash
# Start the Veyra shell and prove it actually rendered.
#
# A single bad binding can make Quickshell load a config with zero surfaces:
# the process stays alive, the bar simply never appears, and the only clue is a
# line in stderr. This wrapper checks for real surfaces after startup and turns
# a silent failure into a visible notification.

set -uo pipefail

CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/quickshell"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/veyra"
LOG="$STATE_DIR/shell-startup.log"
ATTEMPTS=24
INTERVAL=0.5

mkdir -p "$STATE_DIR"

if ! command -v qs >/dev/null 2>&1; then
    timeout 5 notify-send -u critical "Veyra: quickshell missing" "The 'qs' binary is not installed." 2>/dev/null || true
    exit 1
fi

is_veyra_shell_running() {
    pgrep -u "$UID" -f "(^|/)qs[[:space:]].*-p[[:space:]]+${CONFIG_DIR}([[:space:]]|$)" >/dev/null 2>&1
}

# Already running? Nothing to supervise.
if is_veyra_shell_running; then
    exit 0
fi

: >"$LOG"
export QT_QPA_PLATFORMTHEME="kde"
export QT_QPA_PLATFORMTHEME_QT5="qt5ct"
export QT_QPA_PLATFORMTHEME_QT6="kde"
case ":${GTK_MODULES:-}:" in
    *:colorreload-gtk-module:*) ;;
    "::") export GTK_MODULES="colorreload-gtk-module" ;;
    *) export GTK_MODULES="${GTK_MODULES}:colorreload-gtk-module" ;;
esac
VEYRA_GIO_DIR="$HOME/.local/lib/veyra-gio-modules"
case ":${GIO_EXTRA_MODULES:-}:" in
    *":${VEYRA_GIO_DIR}:"*) ;;
    "::") export GIO_EXTRA_MODULES="$VEYRA_GIO_DIR" ;;
    *) export GIO_EXTRA_MODULES="${GIO_EXTRA_MODULES}:${VEYRA_GIO_DIR}" ;;
esac
if command -v dbus-update-activation-environment >/dev/null 2>&1; then
    dbus-update-activation-environment --systemd \
        QT_QPA_PLATFORMTHEME QT_QPA_PLATFORMTHEME_QT5 QT_QPA_PLATFORMTHEME_QT6 \
        GTK_MODULES GIO_EXTRA_MODULES >/dev/null 2>&1 || true
fi
python3 "$CONFIG_DIR/Scripts/system/default_apps.py" sync-terminal >/dev/null 2>&1 || true
cd "$HOME" 2>/dev/null || true
if ! busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1; then
    SNI_BIN="$(python3 "$CONFIG_DIR/Scripts/system/sni_watcher/build.py" --print-path 2>/dev/null || true)"
    if [ -n "$SNI_BIN" ] && [ -x "$SNI_BIN" ]; then
        setsid "$SNI_BIN" >/dev/null 2>&1 &
        for _ in 1 2 3 4 5; do
            busctl --user status org.kde.StatusNotifierWatcher >/dev/null 2>&1 && break
            sleep 0.05
        done
    fi
fi
QSG_RENDER_LOOP=threaded MALLOC_ARENA_MAX=2 MALLOC_TRIM_THRESHOLD_=131072 setsid qs -p "$CONFIG_DIR" >>"$LOG" 2>&1 &

for _ in $(seq 1 "$ATTEMPTS"); do
    sleep "$INTERVAL"
    if ! is_veyra_shell_running; then
        break
    fi
    if command -v hyprctl >/dev/null 2>&1; then
        layers="$(hyprctl layers 2>/dev/null || true)"
        if grep -q quickshell <<<"$layers"; then
            exit 0
        fi
    fi
done

# Still alive but nothing on screen, or it died outright.
if is_veyra_shell_running; then
    reason="started, but no surfaces were created"
else
    reason="exited during startup"
fi

summary=$(grep -aE "ERROR|Type .* unavailable|Property value set multiple times|syntax error" "$LOG" 2>/dev/null | tail -n 4)
if [ -z "$summary" ]; then
    summary="See $LOG"
fi

printf 'Veyra shell %s\n%s\n' "$reason" "$summary" >&2

# timeout: a missing notification daemon must not stall startup.
if command -v notify-send >/dev/null 2>&1; then
    timeout 5 notify-send -u critical -a Veyra "Veyra shell failed to start" "$reason
$summary" 2>/dev/null || true
fi

# Hyprland's own overlay, so the message survives a broken notification daemon.
if command -v hyprctl >/dev/null 2>&1; then
    hyprctl notify 3 8000 "rgb(ff5555)" "Veyra shell $reason — see shell-startup.log" >/dev/null 2>&1 || true
fi

exit 1
