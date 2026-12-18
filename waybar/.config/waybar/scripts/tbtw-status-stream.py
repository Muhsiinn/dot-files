#!/usr/bin/env python3
"""Translate tbtw's status stream into Waybar's custom-module JSON format."""

import json
import signal
import subprocess
import sys


def waybar_status(state: dict) -> dict:
    today = int(state.get("today_seconds", 0))
    if state.get("active"):
        elapsed = int(state.get("elapsed_seconds", 0))
        hours, remainder = divmod(elapsed, 3600)
        minutes, seconds = divmod(remainder, 60)
        project = state.get("project") or "Unknown project"
        status = state.get("status", "active")
        if status == "active":
            text = f"󰔟 {project} {hours:02}:{minutes:02}:{seconds:02}"
        else:
            text = f"󰔟 {project} paused"
        tooltip = f"{status.capitalize()} · {project}\nSession active time: {hours}h {minutes:02}m {seconds:02}s"
    else:
        hours, remainder = divmod(today, 3600)
        minutes = remainder // 60
        text = f"󰔟 No active session | Today: {hours:02}h {minutes:02}m"
        tooltip = "No active tracking session"
    tooltip += f"\nToday total: {today // 3600}h {(today % 3600) // 60:02}m"
    return {"text": text, "tooltip": tooltip, "class": state.get("status", "unavailable")}


def main() -> int:
    try:
        child = subprocess.Popen(
            ["tbtw", "status", "--json", "--watch"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
            bufsize=1,
        )
    except OSError as exc:
        print(json.dumps({"text": "󰔟 tbtw unavailable", "tooltip": str(exc), "class": "unavailable"}), flush=True)
        return 1

    def stop_child(_signum, _frame):
        if child.poll() is None:
            child.terminate()
            try:
                child.wait(timeout=2)
            except subprocess.TimeoutExpired:
                child.kill()
                child.wait()
        raise SystemExit(0)

    signal.signal(signal.SIGTERM, stop_child)
    signal.signal(signal.SIGINT, stop_child)
    assert child.stdout is not None
    for line in child.stdout:
        try:
            state = json.loads(line)
            print(json.dumps(waybar_status(state), ensure_ascii=False), flush=True)
        except (json.JSONDecodeError, TypeError, ValueError) as exc:
            print(json.dumps({"text": "󰔟 tbtw unavailable", "tooltip": str(exc), "class": "unavailable"}), flush=True)
    return child.wait()


if __name__ == "__main__":
    raise SystemExit(main())
