#!/usr/bin/env bash
# Clipboard history picker for the Anya Rofi setup.
# Requires the cliphist systemd user service to be running.
set -euo pipefail

theme="$HOME/.config/rofi/anya-forger.rasi"

if ! command -v cliphist >/dev/null 2>&1; then
  rofi -e 'cliphist is not installed. Install it with: sudo pacman -S cliphist'
  exit 0
fi

if ! entries="$(cliphist list 2>/dev/null)"; then
  rofi -e 'Could not read clipboard history. Check: systemctl --user status cliphist'
  exit 0
fi

if [[ -z "$entries" ]]; then
  rofi -e 'Clipboard history is empty.'
  exit 0
fi

selected="$(
  printf '%s\n' "$entries" |
    rofi -dmenu -i \
      -p 'Clipboard' \
      -mesg 'Enter: copy selection back to the clipboard' \
      -display-columns 2 \
      -theme "$theme" \
      -theme-str 'window {width: 50%;} listview {lines: 10;}'
)" || exit 0

[[ -n "${selected//[[:space:]]/}" ]] || exit 0

printf '%s' "$selected" | cliphist decode | wl-copy
