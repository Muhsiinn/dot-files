#!/usr/bin/env bash
set -euo pipefail

# Night light for Hyprland using hyprsunset.
# Warm temperature is easy on the eyes for reading with room lights off.

TEMP="${NIGHT_LIGHT_TEMP:-3500}"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/hypr"
STATE_FILE="$STATE_DIR/night-light.state"
PIDFILE="$STATE_DIR/hyprsunset.pid"

mkdir -p "$STATE_DIR"

have() { command -v "$1" >/dev/null 2>&1; }

notify() {
    if have notify-send; then
        notify-send -a "Night Light" "Night Light" "$1" -t 1800
    fi
}

ensure_hyprsunset() {
    if ! have hyprsunset; then
        notify "hyprsunset is not installed. Run: sudo pacman -S hyprsunset"
        echo "hyprsunset is not installed." >&2
        echo "Install it with: sudo pacman -S --needed hyprsunset" >&2
        exit 1
    fi
}

is_running() {
    pgrep -x hyprsunset >/dev/null 2>&1
}

start_light() {
    ensure_hyprsunset
    if is_running; then
        # Already running; just set the temperature.
        hyprctl hyprsunset temperature "$TEMP" >/dev/null 2>&1 || true
    else
        # Start hyprsunset in the background with the reading temperature.
        nohup hyprsunset -t "$TEMP" >/dev/null 2>&1 &
        disown || true
        # Give it a moment to create its socket.
        sleep 0.2
    fi
    echo "on" > "$STATE_FILE"
    notify "On (${TEMP}K) — warm screen for reading in the dark"
}

stop_light() {
    if is_running; then
        # Reset to identity then quit cleanly.
        hyprctl hyprsunset identity >/dev/null 2>&1 || true
        pkill -x hyprsunset >/dev/null 2>&1 || true
    fi
    echo "off" > "$STATE_FILE"
    notify "Off"
}

status() {
    if is_running; then
        echo "on"
    else
        echo "off"
    fi
}

case "${1:-toggle}" in
    on)     start_light ;;
    off)    stop_light ;;
    toggle) if is_running; then stop_light; else start_light; fi ;;
    status) status ;;
    *)
        echo "Usage: $0 {on|off|toggle|status}" >&2
        echo "Optional: NIGHT_LIGHT_TEMP=3000 $0 on" >&2
        exit 2
        ;;
esac
