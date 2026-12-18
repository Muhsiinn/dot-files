#!/usr/bin/env python3
"""Choose a wallpaper for the active rice theme and apply it to every output."""
import json
import subprocess
from pathlib import Path

HOME = Path.home()
STATE = HOME / ".config/anya-rice"
THEME_FILE = STATE / "theme.json"
SELECTIONS = STATE / "wallpaper-selections.json"
WALLPAPER_DIRS = [HOME / "wallpapers", HOME / ".local/share/anya-rice/wallpapers"]
EXTENSIONS = {".jpg", ".jpeg", ".png", ".webp", ".avif"}

try:
    theme = json.loads(THEME_FILE.read_text()).get("name", "Crimson")
except (OSError, json.JSONDecodeError):
    theme = "Crimson"

images = sorted({p.resolve() for folder in WALLPAPER_DIRS if folder.is_dir() for p in folder.iterdir()
                 if p.is_file() and p.suffix.lower() in EXTENSIONS}, key=lambda p: p.name.casefold())
if not images:
    raise SystemExit("No wallpapers found in ~/wallpapers")

try:
    saved = json.loads(SELECTIONS.read_text()).get(theme)
except (OSError, json.JSONDecodeError):
    saved = None
labels = {f"{p.name}{'  ·  current' if str(p) == saved else ''}": p for p in images}
choice = subprocess.run(["rofi", "-dmenu", "-i", "-p", f"Wallpaper · {theme}", "-format", "s"],
                       input="\n".join(labels), text=True, capture_output=True)
if choice.returncode or choice.stdout.strip() not in labels:
    raise SystemExit(0)
image = labels[choice.stdout.strip()]

try:
    selections = json.loads(SELECTIONS.read_text())
except (OSError, json.JSONDecodeError):
    selections = {}
selections[theme] = str(image)
STATE.mkdir(parents=True, exist_ok=True)
SELECTIONS.write_text(json.dumps(selections, indent=2) + "\n")

monitors = json.loads(subprocess.check_output(["hyprctl", "-j", "monitors"], text=True))
for monitor in monitors:
    if monitor.get("disabled") or not monitor.get("name"):
        continue
    subprocess.run(["awww", "img", "-o", monitor["name"], "--transition-type", "fade",
                    "--transition-duration", "1.0", str(image)], check=True)
