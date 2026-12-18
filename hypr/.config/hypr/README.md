# Anya rice — quick guide

Everything here is meant to be discoverable from the desktop. If you only
remember one shortcut, remember `Super + Shift + /` (keybindings) and
`Super + Space` (apps).

## The shortcuts you will actually use

| Keys | Action |
| --- | --- |
| `Super + Return` | Terminal (WezTerm) |
| `Super + Space` | Apps / web search (`-y` YouTube, `-w` Wikipedia, `-b` Books) |
| `Super + C` | **Scientific calculator** (also in the app list and the waybar) |
| `Super + V` | Clipboard history |
| `Super + Shift + N` | Quick capture to today’s brain dump |
| `Super + Shift + W` | Web search picker |
| `Super + Tab` | Window switcher |
| `Super + Ctrl + H/J/K/L` | Resize the active window |
| `Super + Shift + H/J/K/L` | Move the active window |
| `Super + Shift + /` | Searchable keybindings |
| `Super + Shift + Space` | Quick settings (Wi-Fi, Bluetooth, audio, display, power) |
| `Super + M` | Power menu (lock / log out / suspend / reboot / shut down) |
| `Super + Alt + L` | Lock screen |
| `Super + Alt + W` | Choose the desktop color theme |
| `Super + Shift + S` | Screenshot a region |
| `Print` | Screenshot the whole screen |
| `Super + Print` | Screenshot the active window |

Screenshots go to `~/Pictures/Screenshots`, are copied to the clipboard, and
show a notification.

Volume, microphone mute, and brightness keys now use the crimson SwayOSD
overlay. To paste something from clipboard history, press `Super + V`.

## Calculator

The calculator is a normal Rofi mode, so it behaves like any other launcher:

- Type an expression and press Enter. The answer is copied automatically.
- `ans` is the previous answer; history is kept in `~/.cache/rofi/calc`.
- Trigonometry uses **degrees** by default. `sinr` / `cosr` / `tanr` use radians.
- `log` is the natural log; `log10`, `log2`, `logb(x, base)` are available.
- `Scientific functions`, `Constants`, and `History` are menu rows inside it.

Examples:

```text
2^10
sin(45) + sqrt(16)
50%
5!
factor(360)
deriv("x^2", 3)
integrate("sin(x)", 0, pi)
matmul([[1,2],[3,4]], [[5,6],[7,8]])
mean([2, 4, 6])
```

From a terminal: `~/.config/rofi/scripts/calc.py --eval "integrate(\"sin(x)\",0,pi)"`

`qalc` (Qalculate) is also installed for terminal work. Rofi deliberately keeps
the Anya calculator as the only calculator mode so `Super + C` is never
ambiguous; `rofi-calc` is not exposed as a second Rofi mode.

## Where things live

| Path | What |
| --- | --- |
| `~/.config/hypr/hyprland.lua` | Main Hyprland config (Lua) |
| `~/.config/hypr/hyprland-gui.lua` | HyprMod overrides (no monitor block) |
| `~/.config/hypr/scripts/` | Wallpaper, screenshots, power menu |
| `~/.config/hypr/hypridle.conf` | Idle: lock, screen off, suspend |
| `~/.config/swayosd/` | OSD config and crimson styling |
| `~/.config/rofi/scripts/clipboard.sh` | Clipboard history picker |
| `~/.config/waybar/config.jsonc` | Bar modules |
| `~/.config/waybar/style.css` | Bar styling |
| `~/.config/rofi/config.rasi` | Rofi modes |
| `~/.config/rofi/anya-forger.rasi` | Rofi theme |
| `~/.config/quickshell/` | Quick settings + notifications |
| `~/.config/.archive/` | Timestamped backups from this polish pass |

## Small maintenance commands

```bash
hyprctl reload                 # apply hyprland.lua edits
hyprctl configerrors           # show Lua/config problems (empty = good)
pkill -USR2 -x waybar          # reload the bar config/style
python3 ~/.config/rofi/scripts/keybindings.py   # text version of the cheat sheet
systemctl --user status hypridle cliphist swayosd-server
cliphist wipe                  # clear clipboard history
```

## Wallpapers

\`~/.config/hypr/startup-wallpaper.sh\` starts the wallpaper manager. Wallpapers
stay fixed across workspaces. Crimson defaults to the Megan Fox image at
\`~/.local/share/anya-rice/wallpapers/crimson-megan-fox.jpg\`; retro themes keep
their own defaults. Use \`Super + Alt + W\` to choose a palette and
\`Super + Alt + Shift + W\` to choose a wallpaper for the active palette. The
manual choice persists when switching workspaces and themes.
## Services

- **hypridle** locks after 5 minutes, turns the panel off at 5.5 minutes, and
  suspends at 30 minutes. Manual locking still works and never starts a second
  lock screen.
- **cliphist** records clipboard history in the background. `Super + V` opens
  the picker; `cliphist wipe` clears it.
- **SwayOSD** shows the themed overlay for volume, mic mute, and brightness.
  Volume is capped at 100% and brightness at 5%.
- **qalc** is available in the terminal; the Rofi calculator remains the Anya
  one described above.

All three services are enabled at login and run as systemd user services, so
they do not depend on Hyprland's startup commands and will not be duplicated.

## Markdown reading

In Yazi, press `Enter` on a Markdown file to read it in Glow. Press `O` to
choose another opener, such as Neovim or the default Obsidian app.
