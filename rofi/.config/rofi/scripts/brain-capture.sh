#!/usr/bin/env bash
set -euo pipefail

capture=$(rofi -dmenu -i \
  -p 'Capture' \
  -theme "$HOME/.config/rofi/anya-forger.rasi" \
  -theme-str 'window { width: 38%; } listview { enabled: false; }' \
  || true)

# Escape, empty input, or whitespace-only input leaves the inbox untouched.
[[ -n "${capture//[[:space:]]/}" ]] || exit 0

inbox="${KNOWLEDGE_BASE_DIR:-$HOME/Knowledge}/00_Inbox/brain-dump"
mkdir -p "$inbox"
printf '\n### %s\n%s\n' "$(date '+%H:%M')" "$capture" \
  >> "$inbox/$(date +%Y-%m-%d).md"
