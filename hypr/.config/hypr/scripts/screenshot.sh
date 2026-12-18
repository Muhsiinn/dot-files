#!/usr/bin/env bash
# One screenshot helper for the whole desktop.
#   screenshot.sh            region selection (drag a box)
#   screenshot.sh full       whole screen
#   screenshot.sh window     window under the cursor
#
# Saves to ~/Pictures/Screenshots, copies the PNG to the clipboard, and
# shows a notification through the Anya notification daemon.
set -euo pipefail

mode="${1:-region}"
dir="${SCREENSHOT_DIR:-$HOME/Pictures/Screenshots}"
mkdir -p "$dir"

file="$dir/$(date '+%Y-%m-%d_%H-%M-%S').png"

case "$mode" in
  full)
    grim "$file"
    ;;
  window)
    # Capture the focused window (Hyprland's activewindow geometry).
    geometry="$(hyprctl activewindow -j | python3 -c '
import json, sys
w = json.load(sys.stdin)
at, size = w.get("at"), w.get("size")
if not at or not size:
    sys.exit(1)
print(f"{at[0]},{at[1]} {size[0]}x{size[1]}")
')" || { notify-send --app-name="Screenshots" "Screenshot" "No active window"; exit 0; }
    grim -g "$geometry" "$file"
    ;;
  *)
    # slurp exits 1 when the user presses Esc or right-clicks.
    geometry="$(slurp)" || exit 0
    grim -g "$geometry" "$file"
    ;;
esac

if command -v wl-copy >/dev/null 2>&1; then
  wl-copy --type image/png < "$file"
fi

if command -v notify-send >/dev/null 2>&1; then
  notify-send --app-name="Screenshots" --icon="$file" \
    "Screenshot saved" "$(basename "$file") · copied to clipboard"
fi

printf '%s\n' "$file"
