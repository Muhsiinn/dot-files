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

Review package-specific paths and hardware names before enabling the desktop packages. The Hyprland and Waybar setup expects a Wayland session and supporting programs such as Hyprland, Waybar, Rofi, Quickshell, NetworkManager or iwd, PipeWire, and the scripts' command line dependencies. Not every optional panel/configuration referenced by the personal setup is included here.

## Windows 11

A Windows 11 port using **GlazeWM**, **YASB**, **Flow Launcher**, **WezTerm**, **Neovim**, **Yazi**, **mpv**, and **Fastfetch** (with the Left Windows key as Super) lives in [`windows/`](windows/README.md). Run `windows/install.ps1` in PowerShell to install and configure everything.

## Before publishing

This repository intentionally omits browser profiles, credentials, application state, shell history, SSH/AWS data, and the global Git identity/config. The files are still tailored to one desktop and include custom artwork. Review the files and image rights before making the repository public.
