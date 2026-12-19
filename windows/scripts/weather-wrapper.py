#!/usr/bin/env python3
"""Windows wrapper for waybar/scripts/weather.py ensuring UTF-8 JSON output."""

from __future__ import annotations

import runpy
import sys
from pathlib import Path

if hasattr(sys.stdout, "reconfigure"):
    sys.stdout.reconfigure(encoding="utf-8")

weather_script = Path(__file__).resolve().parent / "weather.py"
if not weather_script.is_file():
    print('{"text": "", "tooltip": "weather.py not found", "class": "unavailable"}')
    sys.exit(0)

runpy.run_path(str(weather_script), run_name="__main__")
