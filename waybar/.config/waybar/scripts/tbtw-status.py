#!/usr/bin/env python3
import json
import subprocess
import sys

try:
    state = json.loads(subprocess.check_output(["tbtw", "status", "--json"], text=True, stderr=subprocess.DEVNULL))
    today = int(state["today_seconds"])
    if state["active"]:
        elapsed = int(state["elapsed_seconds"])
        h, rem = divmod(elapsed, 3600)
        m, s = divmod(rem, 60)
        text = f"󰔟 {state['project']} {h:02}:{m:02}:{s:02}" if state["status"] == "active" else f"󰔟 {state['project']} paused"
        tooltip = f"{state['status'].capitalize()} · {state['project']}\nSession active time: {h}h {m:02}m {s:02}s"
    else:
        h, rem = divmod(today, 3600)
        m = rem // 60
        text = f"󰔟 No active session | Today: {h:02}h {m:02}m"
        tooltip = "No active tracking session"
    print(json.dumps({"text": text, "tooltip": f"{tooltip}\nToday total: {today // 3600}h {(today % 3600) // 60:02}m", "class": state["status"]}))
except (OSError, subprocess.CalledProcessError, ValueError, KeyError) as exc:
    print(json.dumps({"text": "󰔟 tbtw unavailable", "tooltip": str(exc), "class": "unavailable"}))
