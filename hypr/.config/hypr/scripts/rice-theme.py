#!/usr/bin/env python3
"""Switch the desktop among a few fixed, low-color retro palettes."""

from __future__ import annotations

import json
import os
import re
import subprocess
import sys
import tempfile
from pathlib import Path

HOME = Path.home()
CONFIG = HOME / ".config"
STATE_DIR = CONFIG / "anya-rice"
THEME_FILE = STATE_DIR / "theme.json"
TEMPLATE_DIR = HOME / ".local" / "share" / "anya-rice" / "theme-templates"

# Gruvbox CRT uses the upstream Base16 Gruvbox Dark Medium palette.
# https://github.com/tinted-theming/base16-schemes/blob/main/gruvbox-dark-medium.yaml
THEMES = {
    "Crimson": {
        "id": "crimson", "background": "#13080d", "surface": "#26151c",
        "surfaceAlt": "#321b24", "foreground": "#f2e9ec", "muted": "#b59ea5",
        "accent": "#df7188", "accentLight": "#ffb6c4", "accentDark": "#9e4757",
        "yellow": "#ffd17c", "green": "#9d6c78", "blue": "#9a6e89",
        "opaque": False, "cursorTheme": "Bibata-Material-Pink-Rose",
    },
    "Matrix Green": {
        "id": "matrix-green", "background": "#030906", "surface": "#09160e",
        "surfaceAlt": "#102319", "foreground": "#f2f4f2", "muted": "#84a890",
        "accent": "#36d878", "accentLight": "#9cffbd", "accentDark": "#176b3a",
        "yellow": "#9cffbd", "green": "#70c987", "blue": "#7cb69a",
        "opaque": True, "cursorTheme": "Bibata-Material-Lime",
    },
    "DOS Blue": {
        "id": "dos-blue", "background": "#07101f", "surface": "#0d1b32",
        "surfaceAlt": "#142747", "foreground": "#f4f7ff", "muted": "#9aacc8",
        "accent": "#70b7ff", "accentLight": "#d8edff", "accentDark": "#285b9c",
        "yellow": "#dce8f7", "green": "#91c7eb", "blue": "#83a598",
        "opaque": True, "cursorTheme": "Bibata-Material-Deep-Blue",
    },
    "Gruvbox CRT": {
        "id": "gruvbox-crt", "background": "#282828", "surface": "#3c3836",
        "surfaceAlt": "#504945", "foreground": "#ebdbb2", "muted": "#bdae93",
        "accent": "#fabd2f", "accentLight": "#fe8019", "accentDark": "#d65d0e",
        "yellow": "#fabd2f", "green": "#b8bb26", "blue": "#83a598",
        "opaque": True, "cursorTheme": "Bibata-Material-Apricot",
    },
    "Black & White": {
        "id": "black-white", "background": "#080808", "surface": "#1b1b1b",
        "surfaceAlt": "#303030", "foreground": "#f4f4f4", "muted": "#a5a5a5",
        "accent": "#d5d5d5", "accentLight": "#ffffff", "accentDark": "#686868",
        "yellow": "#e4e4e4", "green": "#bdbdbd", "blue": "#909090",
        "opaque": False, "activeOpacity": 0.90, "inactiveOpacity": 0.78,
        "pillOpacity": 0.68, "hoverOpacity": 0.78, "tooltipOpacity": 0.88,
        "lockBackground": "rgba(0, 0, 0, 0.78)",
        "rofiBackground": "rgba(0, 0, 0, 0.76)",
        "rofiSurface": "rgba(20, 20, 20, 0.78)",
        "rofiSurfaceAlt": "rgba(42, 42, 42, 0.82)",
        "rofiAlternate": "rgba(28, 28, 28, 0.58)",
        "qmlSurface": "#a0181818", "qmlSurfaceAlt": "#b02a2a2a",
        "cursorTheme": "Bibata-Material-Grey", "iconTheme": "Adwaita",
    },
}

THEME_WALLPAPERS = {
    "Crimson": "crimson-megan-fox.jpg",
    "Matrix Green": "matrix-green.jpg",
    "DOS Blue": "dos-blue.jpg",
    "Gruvbox CRT": "gruvbox-crt.jpg",
    "Black & White": "black-white.jpg",
}


def apply_theme_wallpaper(name: str) -> None:
    state_file = STATE_DIR / "wallpaper-selections.json"
    try:
        selected = json.loads(state_file.read_text()).get(name)
    except (OSError, json.JSONDecodeError, AttributeError):
        selected = None
    path = Path(selected).expanduser() if selected else (HOME / ".local" / "share" / "anya-rice" / "wallpapers" / THEME_WALLPAPERS.get(name, ""))
    if not path.is_file():
        return
    if not path.is_file():
        return
    try:
        result = subprocess.run(
            ["hyprctl", "-j", "monitors"], capture_output=True, text=True, timeout=5, check=True
        )
        active_monitors = json.loads(result.stdout)
    except (OSError, subprocess.SubprocessError, json.JSONDecodeError):
        return
    for monitor in active_monitors:
        output = monitor.get("name")
        if not output or monitor.get("disabled"):
            continue
        subprocess.run(
            ["awww", "img", "-o", output, "--transition-type", "fade", "--transition-duration", "1.0", str(path)],
            capture_output=True, timeout=30,
        )


def atomic_write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, temp = tempfile.mkstemp(prefix=f".{path.name}.", dir=path.parent)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as stream:
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
        os.replace(temp, path)
    except Exception:
        try:
            os.unlink(temp)
        except OSError:
            pass
        raise


def read_theme_template(path: Path, name: str) -> str:
    """Keep generated palettes reversible by transforming a stable source copy."""
    TEMPLATE_DIR.mkdir(parents=True, exist_ok=True)
    template = TEMPLATE_DIR / name
    if not template.exists():
        atomic_write(template, path.read_text(encoding="utf-8"))
    return template.read_text(encoding="utf-8")


def grayscale_colors(text: str) -> str:
    def convert(match: re.Match[str]) -> str:
        kind = match.group(1).lower()
        channels = [int(match.group(index)) for index in (2, 3, 4)]
        gray = round(0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2])
        values = f"{gray}, {gray}, {gray}"
        if kind == "rgba":
            values += f", {match.group(5)}"
        return f"{kind}({values})"

    text = re.sub(
        r"\b(rgba?)\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)(?:\s*,\s*([0-9.]+))?\s*\)",
        convert,
        text,
        flags=re.IGNORECASE,
    )

    def convert_hex(match: re.Match[str]) -> str:
        value = match.group(1)
        red, green, blue = (int(value[index:index + 2], 16) for index in (0, 2, 4))
        gray = round(0.2126 * red + 0.7152 * green + 0.0722 * blue)
        return f"#{gray:02x}{gray:02x}{gray:02x}"

    return re.sub(r"#([0-9a-fA-F]{6})(?![0-9a-fA-F])", convert_hex, text)


def replace_rasi(text: str, key: str, value: str) -> str:
    pattern = re.compile(rf"(?m)^(\s*{re.escape(key)}\s*:\s*)([^;]*)(;)")
    return pattern.sub(rf"\g<1>{value}\g<3>", text)


def mix(left: str, right: str, amount: float) -> str:
    a = tuple(int(left[i:i + 2], 16) for i in (1, 3, 5))
    b = tuple(int(right[i:i + 2], 16) for i in (1, 3, 5))
    return "#" + "".join(f"{round(x + (y - x) * amount):02x}" for x, y in zip(a, b))


def grayscale_qml_colors(text: str) -> str:
    """Convert QML hex colors to neutral gray while preserving alpha bytes."""
    def convert(match: re.Match[str]) -> str:
        value = match.group(1).lower()
        alpha = value[:2] if len(value) == 8 else ""
        rgb = value[2:] if len(value) == 8 else value
        red, green, blue = (int(rgb[index:index + 2], 16) for index in (0, 2, 4))
        gray = round(0.2126 * red + 0.7152 * green + 0.0722 * blue)
        return f"#{alpha}{gray:02x}{gray:02x}{gray:02x}"

    return re.sub(r"#([0-9a-fA-F]{8}|[0-9a-fA-F]{6})(?![0-9a-fA-F])", convert, text)


def replace_qml_color(text: str, source: str, replacement: str) -> str:
    # Hex colors are tokens. Requiring a boundary prevents a short color from
    # corrupting a longer (already invalid) literal by replacing its prefix.
    pattern = rf"(?<![0-9a-fA-F]){re.escape(source)}(?![0-9a-fA-F])"
    return re.sub(pattern, lambda _match: replacement, text, flags=re.IGNORECASE)


def set_theme(name: str) -> None:
    if name not in THEMES:
        raise ValueError(f"Unknown theme: {name}")
    theme = THEMES[name]
    theme = {**theme, "name": name}
    atomic_write(THEME_FILE, json.dumps(theme, indent=2) + "\n")

    # Apply static retro wallpapers immediately. The listener observes the
    # theme state and keeps this image across workspace changes; Crimson
    # returns to its existing per-workspace rotation.
    apply_theme_wallpaper(name)

    hypr = CONFIG / "hypr"
    lua_lines = [
        f'  {key} = "{theme[field].lstrip("#")}",' for key, field in (
            ("accent", "accent"), ("accentDark", "accentDark"),
        )
    ]
    lua_lines.append(f'  id = "{theme["id"]}",')
    lua_lines.append(f'  cursorTheme = "{theme.get("cursorTheme", "Anya-Forger")}",')
    for field in ("activeOpacity", "inactiveOpacity"):
        if field in theme:
            lua_lines.append(f'  {field} = {theme[field]},')
    lua = "return {\n" + "\n".join(lua_lines) + "\n}\n"
    atomic_write(hypr / "rice-theme.lua", lua)
    conf = "\n".join(
        f"$rice{key} = rgb({value.lstrip('#')})" for key, value in (
            ("Accent", theme["accent"]), ("AccentLight", theme["accentLight"]),
            ("AccentDark", theme["accentDark"]), ("Foreground", theme["foreground"]),
        )
    ) + "\n"
    css = "\n".join(
        f"@define-color anya_{key} {theme[field]};" for key, field in (
            ("background", "background"), ("surface", "surface"),
            ("surface_alt", "surfaceAlt"), ("foreground", "foreground"),
            ("muted", "muted"), ("accent", "accent"),
            ("accent_light", "accentLight"), ("accent_dark", "accentDark"),
            ("yellow", "yellow"), ("green", "green"), ("blue", "blue"),
        )
    ) + "\n"
    if theme["opaque"]:
        css += "\n".join((
            f"@define-color anya_bar_background {theme['background']};",
            f"@define-color anya_pill_background {theme['surface']};",
            f"@define-color anya_hover_background {theme['surfaceAlt']};",
            f"@define-color anya_tooltip_background {theme['surface']};",
        )) + "\n"
    else:
        pill_opacity = theme.get("pillOpacity", 0.86)
        hover_opacity = theme.get("hoverOpacity", 0.94)
        tooltip_opacity = theme.get("tooltipOpacity", 0.98)
        css += "\n".join((
            "@define-color anya_bar_background transparent;",
            f"@define-color anya_pill_background alpha(@anya_surface, {pill_opacity});",
            f"@define-color anya_hover_background alpha(@anya_surface_alt, {hover_opacity});",
            f"@define-color anya_tooltip_background alpha(@anya_surface, {tooltip_opacity});",
        )) + "\n"
    atomic_write(CONFIG / "waybar" / "rice-theme.css", css)

    brain = "\n".join(
        f"@define-color anya_brain_{index} {mix(theme['accentDark'], theme['accentLight'], index / 9)};"
        for index in range(1, 9)
    )
    with (CONFIG / "waybar" / "rice-theme.css").open("a", encoding="utf-8") as stream:
        stream.write(brain + "\n")

    rofi_path = CONFIG / "rofi" / "anya-forger.rasi"
    rofi = rofi_path.read_text(encoding="utf-8")
    for key, value in {
        "background": theme["background"], "surface": theme.get("rofiSurface", theme["surface"]),
        "surface-alt": theme.get("rofiSurfaceAlt", theme["surfaceAlt"]), "foreground": theme["foreground"],
        "muted": theme["muted"], "accent": theme["accent"],
        "accent-deep": theme["accentDark"], "border-color": theme["accentDark"],
        "active-background": theme["surfaceAlt"], "urgent-background": theme["accentDark"],
        "alternate-normal-background": theme.get("rofiAlternate", theme["surfaceAlt"]),
        "alternate-normal-foreground": theme["foreground"],
        "normal-foreground": theme["foreground"],
        "selected-normal-background": theme["accentDark"],
        "selected-normal-foreground": theme["foreground"],
        "active-foreground": theme["accent"],
        "urgent-foreground": theme["foreground"],
        "selected-active-background": theme["accentDark"],
        "selected-urgent-background": theme["accentDark"],
        "selected-active-foreground": theme["foreground"],
        "selected-urgent-foreground": theme["foreground"],
    }.items():
        rofi = replace_rasi(rofi, key, value)
    rofi_background = theme.get("rofiBackground", theme["background"])
    rofi = re.sub(r"(?m)(background-color:\s*)rgba\([^;]+", rf"\g<1>{rofi_background}", rofi)
    atomic_write(rofi_path, rofi)

    # Keep widget surfaces solid for retro presets and glassy for transparent themes.
    waybar_path = CONFIG / "waybar" / "style.css"
    waybar = waybar_path.read_text(encoding="utf-8")
    if '@import url("rice-theme.css");' not in waybar:
        waybar = '@import url("rice-theme.css");\n' + waybar
    waybar = waybar.replace("rgba(20, 9, 14, 0.86)", "@anya_surface")
    waybar = waybar.replace("rgba(56, 20, 31, 0.94)", "@anya_surface_alt")
    waybar = waybar.replace("rgba(19, 8, 13, 0.98)", "@anya_surface")
    waybar = waybar.replace("rgba(190, 60, 83, 0.16)", "@anya_surface_alt")
    waybar = waybar.replace("rgba(210, 112, 132, 0.18)", "@anya_accent_dark")
    waybar = waybar.replace("rgba(210, 112, 132, 0.36)", "@anya_accent_dark")
    waybar = waybar.replace("rgba(223, 113, 136, 0.22)", "@anya_accent_dark")
    waybar = waybar.replace("rgba(231, 125, 145, 0.36)", "@anya_accent_dark")
    waybar = waybar.replace("rgba(255, 164, 182, 0.4)", "@anya_accent")
    waybar = waybar.replace("rgba(255, 180, 195, 0.55)", "@anya_accent")
    atomic_write(waybar_path, waybar)

    # GTK selections and Qt links use the same restrained accent.
    gtk = CONFIG / "gtk-3.0" / "gtk.css"
    gtk4 = CONFIG / "gtk-4.0" / "gtk.css"
    for path in (gtk, gtk4):
        text = path.read_text(encoding="utf-8")
        if '@import url("../waybar/rice-theme.css");' not in text:
            text = '@import url("../waybar/rice-theme.css");\n' + text
        atomic_write(path, text)

    cursor_theme = theme.get("cursorTheme", "Anya-Forger")
    icon_theme = theme.get("iconTheme", "AnyaCrimson")
    for settings in (CONFIG / "gtk-3.0/settings.ini", CONFIG / "gtk-4.0/settings.ini"):
        text = settings.read_text(encoding="utf-8")
        text = re.sub(r"(?m)^gtk-cursor-theme-name=.*$", f"gtk-cursor-theme-name={cursor_theme}", text)
        text = re.sub(r"(?m)^gtk-icon-theme-name=.*$", f"gtk-icon-theme-name={icon_theme}", text)
        atomic_write(settings, text)

    rofi_config = CONFIG / "rofi" / "config.rasi"
    config_text = rofi_config.read_text(encoding="utf-8")
    config_text = re.sub(
        r"(?m)^\s*show-icons:\s*(?:true|false);",
        f"    show-icons: {'false' if theme['id'] == 'black-white' else 'true'};",
        config_text,
    )
    atomic_write(rofi_config, config_text)

    kvantum = CONFIG / "Kvantum" / "AnyaCrimson" / "AnyaCrimson.kvconfig"
    text = kvantum.read_text(encoding="utf-8")
    text = re.sub(r"(?m)^highlight\.color=.*$", f"highlight.color={theme['accent']}", text)
    text = re.sub(r"(?m)^inactive\.highlight\.color=.*$", f"inactive.highlight.color={theme['accentDark']}", text)
    text = re.sub(r"(?m)^link\.color=.*$", f"link.color={theme['accentLight']}", text)
    for key, value in {
        "window.color": theme["surface"], "base.color": theme["background"],
        "alt.base.color": theme["surface"], "button.color": theme["surfaceAlt"],
        "light.color": theme["accentLight"], "mid.light.color": theme["surfaceAlt"],
        "mid.color": theme["background"], "link.visited.color": theme["accentDark"],
    }.items():
        text = re.sub(rf"(?m)^{re.escape(key)}=.*$", f"{key}={value}", text)
    atomic_write(kvantum, text)

    hyprlock = hypr / "hyprlock.conf"
    lock = read_theme_template(hyprlock, "hyprlock.conf")
    source = "source = ~/.config/hypr/rice-theme.conf"
    if source not in lock:
        lock = source + "\n" + lock
    for old, new in (
        ("rgb(138, 82, 97)", "$riceAccentDark"),
        ("rgb(217, 140, 160)", "$riceAccentLight"),
        ("rgb(201, 106, 128)", "$riceAccent"),
        ("rgba(12, 6, 9, 0.82)", "$riceBackground"),
    ):
        lock = lock.replace(old, new)
    if theme["opaque"]:
        conf += f"$riceBackground = rgb({theme['background'].lstrip('#')})\n"
    else:
        conf += f"$riceBackground = {theme.get('lockBackground', 'rgba(12, 6, 9, 0.82)')}\n"
    if theme["id"] == "black-white":
        lock = grayscale_colors(lock)
    atomic_write(hypr / "rice-theme.conf", conf)
    atomic_write(hyprlock, lock)

    # Recolor the existing Quickshell accents and replace glass panel surfaces
    # with solid theme surfaces for the retro presets.
    qml_candidates = {
        "accent": ["#df7188", "#e4788c", "#e793a5", "#f0a0b0", "#ff9cac", "#a96274", "#b85b6c", "#9e5664", "#9a5060", "#864656", "#a8455a"],
        "accentLight": ["#d98ca0", "#ffb6c4", "#ffc4ce", "#ffbdc9", "#ffd2da", "#c99aa6", "#c47a8c", "#c39ba6", "#ba9ca5", "#d8a0ad"],
        "accentDark": ["#9e4b61", "#9a5263", "#a36578", "#8b4d5d", "#8a5261", "#652c3b", "#55353e"],
        "muted": ["#b88794", "#8f747c", "#bd9aa4", "#b5a2a8", "#98838a", "#a68e96", "#a99299", "#aa9299", "#ae969e", "#b8979f", "#b99ca5", "#c39ba6", "#c2a8b2"],
        "foreground": ["#fff0f3", "#fff2f5", "#ffe8ee", "#f7ebef", "#f3e5e9", "#f1e3e7", "#f0e3e7", "#f0e5e8", "#ebdce0", "#eadbe0", "#e9d8dc", "#e8d7dc", "#e3d0d6", "#dfcbd1", "#e0cbd0", "#d8c2c8"],
    }
    surface_map = {
        "#f2190d13": "#f2190d13", "#ee1a0c11": "#ee1a0c11",
        "#cc13080d": "#cc13080d", "#30150d12": "#30150d12",
        "#50301c26": "#50301c26", "#665b3a46": "#665b3a46",
    }
    qml_surface = theme.get("qmlSurface", "#f2190d13")
    qml_surface_alt = theme.get("qmlSurfaceAlt", "#30150d12")
    if theme["id"] == "black-white":
        surface_map = {source: qml_surface for source in surface_map}
    surface_candidates = {
        "#251c1a", "#321a14", "#343034", "#371c15", "#381b14", "#382018",
        "#3c2117", "#3c2a30", "#3e2117", "#402319", "#422016", "#423931",
        "#43251a", "#493a30", "#4b3032", "#4c4930", "#4e4930", "#51404a",
        "#51414a", "#53402d", "#55311b", "#55351e", "#563c1e", "#57301f",
        "#5b2a20", "#5b4a52", "#603c1e", "#633d1e", "#633d20", "#68402a",
        "#6b3a24", "#705338", "#754553", "#766b70", "#79646c", "#72505b",
    }
    surface_alt_candidates = {
        "#3c2a30", "#423931", "#493a30", "#4b3032", "#4c4930", "#4e4930",
        "#51404a", "#51414a", "#53402d", "#55351e", "#563c1e", "#5b4a52",
        "#603c1e", "#633d1e", "#633d20", "#66535a", "#68402a", "#705338",
        "#754553", "#5b4a52",
    }
    surface_candidates.update(surface_map)
    surface_alt_candidates.update(surface_map)
    for preset in THEMES.values():
        surface_candidates.add(preset["background"])
        surface_candidates.add(preset["surface"])
        surface_alt_candidates.add(preset["surfaceAlt"])
    qml_files = (
        CONFIG / "quickshell/anya-headquarters/shell.qml",
        CONFIG / "quickshell/anya-notifications/shell.qml",
        CONFIG / "quickshell/anya-documentation-zone/shell.qml",
    )
    for path in qml_files:
        if not path.exists():
            continue
        qml = read_theme_template(path, f"{path.parent.name}.shell.qml")
        # Earlier versions replaced color prefixes and left trailing hex
        # digits (for example #30150d121b), which QML cannot parse.
        invalid_color = theme["surface"] if theme["opaque"] else qml_surface
        qml = re.sub(r"#[0-9a-fA-F]{9,}", invalid_color, qml)
        for role, candidates in qml_candidates.items():
            replacement = theme[role]
            for candidate in candidates:
                qml = replace_qml_color(qml, candidate, replacement)
            for preset in THEMES.values():
                qml = replace_qml_color(qml, preset[role], replacement)
        for candidate in surface_candidates:
            if theme["opaque"]:
                replacement = theme["surface"]
            else:
                replacement = surface_map.get(candidate, qml_surface)
            qml = replace_qml_color(qml, candidate, replacement)
        for candidate in surface_alt_candidates:
            qml = replace_qml_color(
                qml, candidate, theme["surfaceAlt"] if theme["opaque"] else qml_surface_alt
            )
        if theme["id"] == "black-white":
            qml = grayscale_qml_colors(qml)
        atomic_write(path, qml)

    shell_color = theme["accent"].lstrip("#")
    red, green, blue = (int(shell_color[index:index + 2], 16) for index in (0, 2, 4))
    atomic_write(STATE_DIR / "theme.sh", f"RICE_PROMPT_ACCENT=$'\\e[38;2;{red};{green};{blue}m'\nexport RICE_PROMPT_ACCENT\n")

    wezterm = HOME / ".wezterm.lua"
    if wezterm.exists():
        os.utime(wezterm, None)
    subprocess.run(["hyprctl", "reload"], capture_output=True, timeout=15)
    subprocess.run(["hyprctl", "setcursor", cursor_theme, "24"], capture_output=True, timeout=5)
    subprocess.run(["pkill", "-USR2", "-x", "waybar"], capture_output=True)
    subprocess.run(["wezterm", "cli", "reload-config"], capture_output=True, timeout=10)
    for config in ("anya-headquarters", "anya-notifications", "anya-documentation-zone"):
        subprocess.run(["qs", "kill", "-c", config], capture_output=True, timeout=5)
        subprocess.Popen(["qs", "-c", config, "--daemonize"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print(f"Rice theme: {name}")


def select() -> int:
    names = list(THEMES)
    result = subprocess.run(
        ["rofi", "-dmenu", "-i", "-p", "Rice theme", "-format", "s", "-theme", str(CONFIG / "rofi" / "anya-forger.rasi")],
        input="\n".join(names) + "\n", capture_output=True, text=True,
    )
    if result.returncode or not result.stdout.strip():
        return 0
    set_theme(result.stdout.strip())
    return 0


if __name__ == "__main__":
    if len(sys.argv) == 1 or sys.argv[1] == "select":
        raise SystemExit(select())
    if sys.argv[1] == "apply" and len(sys.argv) == 3:
        set_theme(sys.argv[2])
    else:
        raise SystemExit("Usage: rice-theme.py [select | apply THEME]")
