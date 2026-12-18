#!/usr/bin/env python3
"""Fixed theme wallpapers for Hyprland + awww.

Each workspace has a fixed random wallpaper assigned for 30 minutes.
Switching between workspaces shows that workspace's assigned wallpaper consistently.
Every 30 minutes (configurable via WALLPAPER_INTERVAL), a new set of random wallpapers
is generated for all workspaces, and the current screen transitions smoothly to the new image.

Configuration (environment variables, all optional):
    WALLPAPERS_DIR                  folder scanned for images (default: ~/wallpapers)
    WALLPAPER_INTERVAL              rotation period (default: 1800s / 30m)
    WALLPAPER_TRANSITION            awww transition type (default: fade)
    WALLPAPER_TRANSITION_DURATION   seconds (default: 1.0)
    DEFAULT_WORKSPACE               fallback workspace number (default: 2)
"""

import fcntl
import json
import os
import random
import signal
import socket
import subprocess
import time
from datetime import datetime

HOME = os.path.expanduser("~")
WALLPAPERS_DIR = os.path.abspath(
    os.path.expanduser(os.environ.get("WALLPAPERS_DIR", os.path.join(HOME, "wallpapers")))
)
FALLBACK_IMAGE = os.path.join(WALLPAPERS_DIR, "1.jpg")

RUNTIME_DIR = os.environ.get("XDG_RUNTIME_DIR", "/tmp")
HYPR_DIR = os.path.join(RUNTIME_DIR, "hypr")
LOG_FILE = os.path.join(HYPR_DIR, "workspace-wallpaper.log")
LOCK_FILE = os.path.join(HYPR_DIR, "workspace-wallpaper.lock")
THEME_FILE = os.path.join(HOME, ".config", "anya-rice", "theme.json")
WALLPAPER_SELECTIONS = os.path.join(HOME, ".config", "anya-rice", "wallpaper-selections.json")
THEME_WALLPAPERS = {
    "Crimson": os.path.join(HOME, ".local", "share", "anya-rice", "wallpapers", "crimson-megan-fox.jpg"),
    "DOS Blue": os.path.join(HOME, ".local", "share", "anya-rice", "wallpapers", "dos-blue.jpg"),
    "Matrix Green": os.path.join(HOME, ".local", "share", "anya-rice", "wallpapers", "matrix-green.jpg"),
    "Gruvbox CRT": os.path.join(HOME, ".local", "share", "anya-rice", "wallpapers", "gruvbox-crt.jpg"),
    "Black & White": os.path.join(HOME, ".local", "share", "anya-rice", "wallpapers", "black-white.jpg"),
}


def parse_interval(val, default=1800):
    if not val:
        return default
    try:
        val_str = str(val).strip().lower()
        if val_str.endswith("m"):
            return max(5, int(float(val_str[:-1]) * 60))
        elif val_str.endswith("h"):
            return max(5, int(float(val_str[:-1]) * 3600))
        elif val_str.endswith("s"):
            return max(5, int(float(val_str[:-1])))
        return max(5, int(float(val_str)))
    except (ValueError, TypeError):
        return default


ROTATION_INTERVAL = parse_interval(os.environ.get("WALLPAPER_INTERVAL", "1800"))
TRANSITION = os.environ.get("WALLPAPER_TRANSITION", "fade")
TRANSITION_DURATION = os.environ.get("WALLPAPER_TRANSITION_DURATION", "1.0")

MAX_WORKSPACES = 10
try:
    DEFAULT_WORKSPACE = int(os.environ.get("DEFAULT_WORKSPACE", "2"))
except ValueError:
    DEFAULT_WORKSPACE = 2
if not 1 <= DEFAULT_WORKSPACE <= MAX_WORKSPACES:
    DEFAULT_WORKSPACE = 2

IMAGE_EXTS = {".jpg", ".jpeg", ".png", ".webp", ".gif", ".bmp", ".tif", ".tiff", ".avif"}

TRIGGER_PREFIXES = (
    "workspace",
    "focusedmon",
    "moveworkspace",
    "createworkspace",
    "destroyworkspace",
    "monitoradded",
    "monitorremoved",
)

running = True
force_rotate_flag = False


def log(message):
    line = f"{datetime.now():%Y-%m-%d %H:%M:%S} {message}\n"
    try:
        os.makedirs(HYPR_DIR, exist_ok=True)
        with open(LOG_FILE, "a", encoding="utf-8") as handle:
            handle.write(line)
    except OSError:
        pass


class WorkspaceWallpaperManager:
    """Manages randomized wallpaper assignment per workspace for each time interval."""

    def __init__(self, folder, interval_seconds):
        self.folder = folder
        self.interval = interval_seconds
        self.last_rotation_time = 0.0
        self.workspace_map = {}  # str(workspace_id) -> file_path
        self.theme_wallpaper = None

    def get_all_images(self):
        try:
            names = os.listdir(self.folder)
        except OSError as exc:
            log(f"cannot read {self.folder}: {exc}")
            return []

        images = []
        for name in sorted(names):
            if name.startswith("."):
                continue
            ext = os.path.splitext(name)[1].lower()
            if ext in IMAGE_EXTS:
                p = os.path.join(self.folder, name)
                if os.path.isfile(p):
                    images.append(p)
        return images

    def rotate(self):
        """Shuffle wallpapers and assign a distinct wallpaper to each workspace."""
        all_images = self.get_all_images()
        if not all_images:
            self.workspace_map.clear()
            self.last_rotation_time = time.time()
            return

        old_map = dict(self.workspace_map)
        self.workspace_map.clear()

        # Create a shuffled pool
        pool = all_images[:]
        random.shuffle(pool)

        # Assign workspaces 1..MAX_WORKSPACES
        for ws in range(1, MAX_WORKSPACES + 1):
            ws_key = str(ws)
            # Prefer an image that differs from what this workspace had previously
            candidates = [img for img in pool if img != old_map.get(ws_key)]
            if not candidates:
                candidates = pool if pool else all_images[:]
                random.shuffle(candidates)

            chosen = candidates[0]
            if chosen in pool:
                pool.remove(chosen)
            self.workspace_map[ws_key] = chosen

            if not pool:
                pool = [img for img in all_images if img != chosen]
                random.shuffle(pool)

        self.last_rotation_time = time.time()
        mins = int(self.interval // 60)
        ws_summary = ", ".join(
            f"ws{ws}: {os.path.basename(self.workspace_map[str(ws)])}"
            for ws in range(1, min(5, MAX_WORKSPACES + 1))
            if str(ws) in self.workspace_map
        )
        log(f"rotated wallpapers for {mins}m cycle ({ws_summary}, ...)")

    def get_for_workspace(self, workspace_name):
        """Return the wallpaper for a workspace, picking a consistent one if unmapped."""
        ws_key = str(workspace_name).strip() if workspace_name else str(DEFAULT_WORKSPACE)

        # Check existing assignment
        assigned = self.workspace_map.get(ws_key)
        if assigned and os.path.isfile(assigned):
            return assigned

        all_images = self.get_all_images()
        if not all_images:
            return FALLBACK_IMAGE if os.path.isfile(FALLBACK_IMAGE) else None

        # If not assigned yet (e.g. named or high workspace), assign from unused images
        used = set(self.workspace_map.values())
        unused = [img for img in all_images if img not in used]
        chosen = random.choice(unused) if unused else random.choice(all_images)
        self.workspace_map[ws_key] = chosen
        return chosen


def monitors():
    try:
        result = subprocess.run(
            ["hyprctl", "-j", "monitors"],
            capture_output=True,
            text=True,
            timeout=5,
            check=True,
        )
        return json.loads(result.stdout)
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError) as exc:
        log(f"hyprctl monitors failed: {exc}")
        return []


def query_current_wallpapers(applied):
    """Read currently active wallpapers from awww query."""
    try:
        res = subprocess.run(
            ["awww", "query"],
            capture_output=True,
            text=True,
            timeout=5,
        )
        if res.returncode != 0:
            return
        for line in res.stdout.splitlines():
            if "currently displaying: image:" in line:
                parts = line.split(":")
                if len(parts) >= 2:
                    out = parts[1].strip()
                    img = line.split("currently displaying: image:", 1)[1].strip()
                    if out and img:
                        applied[out] = img
    except Exception as exc:
        log(f"awww query failed: {exc}")


def apply_wallpaper(output, image, applied, workspace_name=None, force=False):
    if not image:
        return
    if not force and applied.get(output) == image:
        return

    try:
        subprocess.run(
            [
                "awww",
                "img",
                "-o",
                output,
                "--transition-type",
                TRANSITION,
                "--transition-duration",
                TRANSITION_DURATION,
                image,
            ],
            capture_output=True,
            text=True,
            timeout=30,
            check=True,
        )
        applied[output] = image
        ws_info = f" (workspace {workspace_name})" if workspace_name else ""
        log(f"{output} -> {os.path.basename(image)}{ws_info}")
    except (OSError, subprocess.SubprocessError) as exc:
        log(f"awww failed for {output}: {exc}")
        applied.pop(output, None)


def refresh(applied, manager, force=False):
    """Use a fixed image for retro themes, otherwise keep per-workspace rotation."""
    active_monitors = monitors()
    if not active_monitors:
        return

    theme_wallpaper = current_theme_wallpaper()

    current_outputs = {m.get("name") for m in active_monitors if m.get("name")}
    for out in list(applied.keys()):
        if out not in current_outputs:
            applied.pop(out, None)

    for monitor in active_monitors:
        if monitor.get("disabled"):
            continue
        output = monitor.get("name")
        if not output:
            continue

        workspace_info = monitor.get("activeWorkspace") or {}
        workspace = str(workspace_info.get("name", "1"))

        target_image = theme_wallpaper or manager.get_for_workspace(workspace)
        if target_image:
            apply_wallpaper(output, target_image, applied, workspace_name=workspace, force=force)


def current_theme_wallpaper():
    try:
        with open(THEME_FILE, encoding="utf-8") as handle:
            theme_name = json.load(handle).get("name")
        with open(WALLPAPER_SELECTIONS, encoding="utf-8") as handle:
            selected = json.load(handle).get(theme_name)
    except (OSError, json.JSONDecodeError, AttributeError):
        selected = None
        try:
            with open(THEME_FILE, encoding="utf-8") as handle:
                theme_name = json.load(handle).get("name")
        except (OSError, json.JSONDecodeError, AttributeError):
            return None
    path = os.path.expanduser(selected) if selected else THEME_WALLPAPERS.get(theme_name)
    return path if path and os.path.isfile(path) else None


def ensure_daemon():
    if subprocess.run(["awww", "query"], capture_output=True).returncode == 0:
        return True

    log("starting awww-daemon")
    try:
        subprocess.Popen(
            ["awww-daemon", "--quiet"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
        )
    except OSError as exc:
        log(f"could not start awww-daemon: {exc}")
        return False

    for _ in range(50):
        time.sleep(0.1)
        if subprocess.run(["awww", "query"], capture_output=True).returncode == 0:
            return True
    return False


def event_socket_path():
    signature = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
    if not signature:
        return None
    return os.path.join(HYPR_DIR, signature, ".socket2.sock")


def stop(_signum, _frame):
    global running
    running = False


def trigger_force_rotate(_signum, _frame):
    global force_rotate_flag
    force_rotate_flag = True


def is_relevant(event_line):
    name = event_line.split(">>", 1)[0]
    return name.startswith(TRIGGER_PREFIXES)


def listen(applied, manager):
    global force_rotate_flag
    path = event_socket_path()
    if not path or not os.path.exists(path):
        return False

    sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    try:
        sock.connect(path)
        sock.settimeout(1.0)
        log(f"listening on {path}")

        buffer = b""
        while running:
            # Theme wallpapers stay fixed until explicitly changed in the picker.
            active_theme_wallpaper = current_theme_wallpaper()
            theme_changed = active_theme_wallpaper != manager.theme_wallpaper
            if theme_changed:
                refresh(applied, manager, force=True)
            manager.theme_wallpaper = active_theme_wallpaper

            try:
                chunk = sock.recv(4096)
            except socket.timeout:
                continue
            if not chunk:
                break
            buffer += chunk
            while b"\n" in buffer:
                line, buffer = buffer.split(b"\n", 1)
                event = line.decode("utf-8", "replace")
                if is_relevant(event):
                    refresh(applied, manager, force=False)
    except OSError as exc:
        log(f"event socket error: {exc}")
    finally:
        sock.close()

    return True


def acquire_lock():
    os.makedirs(HYPR_DIR, exist_ok=True)
    handle = open(LOCK_FILE, "w", encoding="utf-8")
    try:
        fcntl.flock(handle, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        handle.close()
        return None
    handle.write(str(os.getpid()))
    handle.flush()
    return handle


def main():
    lock = acquire_lock()
    if lock is None:
        log("another instance is already running, exiting")
        return 0

    if not ensure_daemon():
        log("awww-daemon is not available, exiting")
        return 1

    manager = WorkspaceWallpaperManager(WALLPAPERS_DIR, ROTATION_INTERVAL)
    applied = {}

    query_current_wallpapers(applied)

    signal.signal(signal.SIGTERM, stop)
    signal.signal(signal.SIGINT, stop)
    signal.signal(signal.SIGUSR1, trigger_force_rotate)

    manager.theme_wallpaper = current_theme_wallpaper()
    refresh(applied, manager, force=True)

    all_imgs = manager.get_all_images()
    mins = int(manager.interval // 60)
    mode = "fixed per-theme/manual selection"
    log(f"watching {WALLPAPERS_DIR} ({len(all_imgs)} wallpapers, {mode})")

    while running:
        if not listen(applied, manager):
            time.sleep(1.0)
            continue
        if running:
            time.sleep(1.0)

    log("stopped")
    lock.close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
