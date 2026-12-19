# Windows 11 Setup (Arch / Hyprland Port)

This folder ports your Arch + Hyprland + Waybar + Rofi setup in this repo to Windows 11 using the closest native equivalents, with the **Left Windows key (`lwin`) as your Super key**.

## Arch → Windows 11 Mapping

| Arch / Linux | Windows 11 Equivalent | Notes |
|---|---|---|
| **Hyprland** (dwindle, gaps 1/5, borders, focus-follows-mouse, workspaces 1–10) | **GlazeWM v3** (`glzr-io.glazewm`) | Config at `%USERPROFILE%\.glzr\glazewm\config.yaml`, `lwin` as Super |
| **Waybar** (34px top bar, workspaces, clock, weather, CPU/RAM/net/BT/vol/bat/tray) | **YASB** (`AmN.yasb`) | Config + CSS at `%USERPROFILE%\.config\yasb\`, reuses your `weather.py` |
| **Rofi** (`launch`, `web`, `power-menu`, `keybindings`, `calc`) | **Flow Launcher** + WPF/PowerShell scripts | Custom `AnyaRice.xaml` theme matching all 5 palettes |
| **WezTerm** | **WezTerm** (`wez.wezterm`) | Same Alt pane bindings, reads `%USERPROFILE%\.config\anya-rice\theme.json` |
| **Neovim (LazyVim)** | **Neovim** (`Neovim.Neovim`) | Reuses `../nvim/.config/nvim` directly |
| **Yazi** | **Yazi** (`sxyazi.yazi`) | Windows openers (`start ""`, `nvim "%1"`) + shared `theme.toml` |
| **mpv** | **mpv** (`shinchiro.mpv`) | `gpu-api=d3d11` + shared `scripts/skip.lua` |
| **Fastfetch** | **Fastfetch** (`Fastfetch-cli.Fastfetch`) | Reuses `brain.png` and module list |
| **cliphist** (`Super+V`) | **Windows 11 Clipboard History** | Enabled automatically in registry |
| **hyprsunset** (`Super+Alt+N`) | **`night-light.ps1`** | Toggles Windows 11 Night Light |
| **grim + slurp** | **`screenshot.ps1`** | Region (`ms-screenclip:`), full screen, active window → `~/Pictures/Screenshots` |
| **hyprlock** | **`lock.ps1`** (`Super+Alt+L`) | Works even when `Win+L` is remapped to focus right |
| **rice-theme.py** | **`rice-theme.ps1`** (`Super+Alt+W`) | Live-switches all 5 palettes (`Crimson`, `Matrix Green`, `DOS Blue`, `Gruvbox CRT`, `Black & White`) |

## Install

Clone this repo on Windows 11, open **PowerShell** inside `dotfiles-github\windows`, and run:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

### Useful Installer Flags

| Flag | Effect |
|---|---|
| `-SkipApps` | Only copy configs/scripts/themes (skip `winget` installs) |
| `-SkipSuperKeys` | Leave native `Win+L` lock untouched |
| `-DisableAllWindowsHotkeys` | Also set `NoWinKeys=1` if Windows Explorer intercepts any `Win+<key>` |
| `-NoStartup` | Don't add GlazeWM / Flow Launcher / AutoHotkey to Startup |
| `-KeepTaskbar` | Keep the bottom Windows taskbar always visible (by default it is auto-hidden across all monitors and clutter buttons are cleaned) |
| `-Theme "Crimson"` | Pick initial palette (`Crimson`, `Matrix Green`, `DOS Blue`, `Gruvbox CRT`, `Black & White`) |

## Taskbar & Windows 11 Collision Fixes

By default, `install.ps1` eliminates every common collision between Windows 11 and an Arch-style tiling setup:

- **Generic Windows taskbar auto-hidden (all monitors):** `scripts/toggle-taskbar.ps1 -Hide -CleanButtons` sets auto-hide on both `StuckRects3` (primary) and `MMStuckRects3` (secondary displays) and hides Widgets, Search box, Task View, Copilot, and Chat buttons. Press **`Super + Alt + B`** anytime to toggle it back.
- **`Win + L` (Lock screen hijack):** `DisableLockWorkstation = 1` frees **`Win + L`** for **focus right** (takes effect immediately). Note that this also hides Lock from `Ctrl+Alt+Del` — use **`Win + Alt + L`** (or Power Menu on `Win + M`) to lock safely via `scripts/lock.ps1`.
- **`Print` (Snipping Tool hijack):** Sets `PrintScreenKeyForSnippingEnabled = 0` so GlazeWM's `Print` binding runs `scripts/screenshot.ps1 full` without Windows hijacking it.
- **Aero Snap / Snap Assist:** Sets `WindowArrangementActive = 0` so edge-dragging never fights GlazeWM tiling.
- **Windows 11 system flyouts:** GlazeWM `window_rules` ignores `StartMenuExperienceHost`, `SearchHost`, `ShellExperienceHost`, `TextInputHost` (Clipboard History / Emoji picker), `LockApp`, `ScreenClippingHost`, `SnippingTool`, `Flow.Launcher`, and `yasb`.
- **`Win + V` Clipboard History:** Intentionally left unbound in GlazeWM and enabled in the registry (`EnableClipboardHistory = 1`). Note: if you pass `-DisableAllWindowsHotkeys` (`NoWinKeys = 1`), Windows also disables `Win + V`.
- **HiDPI laptop screenshots:** `scripts/screenshot.ps1` enables Per-Monitor V2 DPI awareness so 125%/150% scaling never crops screenshots.
- **UTF-8 without BOM:** `rice-theme.ps1` writes all JSON/YAML/CSS/XAML without a BOM so PowerShell 5.1 never breaks WezTerm, GlazeWM, Neovim, or Python.
- **No duplicate YASB bars:** GlazeWM clears any stale `yasb.exe` before starting it.
- **Flow Launcher `Alt + Space`:** WezTerm uses `Alt + Space` to toggle Flow Launcher; consider disabling or changing Flow Launcher's own global `Alt + Space` hotkey if you ever want Windows' window system menu back.

## Keybindings

| Keybinding | Action |
|---|---|
| `Super + Enter` | Open WezTerm |
| `Super + Space` | Open Flow Launcher |
| `Super + B` | Open Firefox |
| `Super + E` | Open Yazi in WezTerm |
| `Super + C` | Open Python scientific calculator in WezTerm |
| `Super + Q` | Close focused window |
| `Super + T` | Toggle floating (centered) |
| `Super + F` | Toggle fullscreen |
| `Super + M` | Power Menu (Lock, Log out, Suspend, Reboot, Shut down) |
| `Super + H / J / K / L` | Focus window left / down / up / right |
| `Super + Shift + H / J / K / L` | Move window left / down / up / right |
| `Super + Ctrl + H / J / K / L` | Resize window by 40px |
| `Super + Alt + V` | Toggle tiling split direction |
| `Super + 1..0` | Switch to workspace 1..10 |
| `Super + Shift + 1..0` | Move active window to workspace 1..10 |
| `Super + V` | Clipboard history (Windows 11 native) |
| `Super + Shift + S` | Region screenshot (Snipping Tool) |
| `Print` | Full screen screenshot → `~/Pictures/Screenshots` + clipboard |
| `Super + Print` | Active window screenshot → `~/Pictures/Screenshots` + clipboard |
| `Super + Alt + L` | Lock screen |
| `Super + Alt + N` | Toggle Night Light |
| `Super + Alt + W` | Switch Rice Theme (5 palettes) |
| `Super + Alt + Shift + W` | Select Wallpaper |
| `Super + Alt + B` | Toggle Windows taskbar (auto-hide / show) |
| `Super + Alt + T` | Toggle Always-on-Top (AutoHotkey helper) |
| `Super + Shift + /` | Keybindings cheat sheet |
| `Super + Ctrl + Shift + R` | Reload GlazeWM config |
| `Super + Ctrl + Shift + E` | Exit GlazeWM |

Inside **WezTerm**, `Alt` mirrors `Super` (`Alt+H/J/K/L`, `Alt+Shift+H/J/K/L`, `Alt+Enter`, `Alt+\`, `Alt+Q`, `Alt+F`, `Alt+E`, `Alt+B`, `Alt+Space`).

## Optional Extras

- **Iosevka Nerd Font** (not on WinGet yet): install via Scoop (`scoop bucket add nerd-fonts; scoop install Iosevka-NF`). WezTerm automatically falls back to `JetBrainsMono Nerd Font` until then.
- **Bare Windows key tap → Flow Launcher**: uncomment the `~LWin Up::` block in `%USERPROFILE%\.config\anya-rice\super-keys.ahk`.
- **Flow Launcher theme**: open Flow Launcher → Settings → General → Theme → select **`AnyaRice`**.
- bind alt space as Flawlancher binding
## Uninstall / Revert

```powershell
.\uninstall.ps1                    # removes startup shortcuts, restores Win+L, PrintScreen, Aero Snap & taskbar
.\uninstall.ps1 -KeepTaskbarHidden # keep the taskbar auto-hidden
```
