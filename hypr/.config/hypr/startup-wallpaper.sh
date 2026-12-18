#!/usr/bin/env bash
set -euo pipefail

# Keep the active theme wallpaper fixed; choose another with Super+Alt+Shift+W.
exec python3 "$HOME/.config/hypr/scripts/workspace-wallpaper.py"
