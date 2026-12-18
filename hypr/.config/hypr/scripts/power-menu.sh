#!/usr/bin/env bash
# A small, safe power menu. Super+M used to exit Hyprland immediately, which
# is easy to hit by accident; this makes every destructive action deliberate.
set -euo pipefail

theme="$HOME/.config/rofi/anya-forger.rasi"

choice="$(
  printf '%s\n' "Lock" "Log out" "Suspend" "Reboot" "Shut down" |
    rofi -dmenu -i -no-custom -p "Power" \
      -mesg "Choose an action · Esc to cancel" \
      -theme "$theme" \
      -theme-str 'window {width: 28%;} listview {lines: 5;}'
)" || exit 0

case "$choice" in
  Lock)      exec hyprlock ;;
  "Log out") exec hyprctl dispatch exit ;;
  Suspend)   exec python3 "$HOME/.config/waybar/control-center.py" suspend ;;
  Reboot)    exec systemctl reboot ;;
  "Shut down") exec systemctl poweroff ;;
esac
