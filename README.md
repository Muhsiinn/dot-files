# Dotfiles

Personal Linux desktop and terminal configuration, arranged as GNU Stow packages.

## Packages

- `hypr`: Hyprland, idle/lock, theme helpers and wallpaper scripts
- `waybar`: status bar, network controls and helper scripts (includes custom image assets)
- `rofi`: launcher, calculator and related scripts
- `nvim`: LazyVim configuration
- `yazi`, `swayosd`, `mpv`, `fastfetch`, `wezterm`, `tmux`, `Xresources`

## Install

On an Arch based system with GNU Stow installed, clone this repository and run from its root:

```sh
stow hypr waybar rofi nvim yazi swayosd mpv fastfetch wezterm tmux Xresources
```

