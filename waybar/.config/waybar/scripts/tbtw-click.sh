#!/usr/bin/env bash
set -euo pipefail
action="${1:-toggle}"
if [[ "$action" == "stop" ]]; then
  tbtw stop
elif [[ "$action" == "start" ]]; then
  project="$(tbtw project list --names-only | rofi -dmenu -i -p 'Track project')"
  [[ -n "$project" ]] && tbtw start "$project"
elif tbtw status --json | python3 -c 'import json,sys; print(json.load(sys.stdin)["active"])' | grep -q True; then
  tbtw toggle
else
  project="$(tbtw project list --names-only | rofi -dmenu -i -p 'Track project')"
  [[ -n "$project" ]] && tbtw start "$project"
fi
