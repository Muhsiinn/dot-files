<#
.SYNOPSIS
    Installs and configures the Windows 11 equivalent of this Arch/Hyprland dotfiles setup.
.DESCRIPTION
    1. Installs Windows equivalents via winget (GlazeWM, YASB, Flow Launcher, WezTerm,
       Neovim, Yazi, mpv, Fastfetch, AutoHotkey v2, JetBrainsMono Nerd Font, CLI tools).
    2. Deploys Windows-adapted configs + reuses shared nvim, yazi theme, mpv scripts,
       fastfetch artwork, and weather.py from this repository.
    3. Configures the Left Windows key as your Super key (including Win+L focus right
       via DisableLockWorkstation=1, with Win+Alt+L for locking via lock.ps1).
    4. Applies the active rice theme (default: Matrix Green) and registers startup shortcuts.
.EXAMPLE
    # Full install (recommended, run in PowerShell 7 or Windows PowerShell):
    powershell -ExecutionPolicy Bypass -File .\install.ps1

    # Configs only (skip winget installs):
    .\install.ps1 -SkipApps

    # Keep default Win+L lock behavior:
    .\install.ps1 -SkipSuperKeys

    # Keep the bottom Windows taskbar always visible:
    .\install.ps1 -KeepTaskbar

    # Choose a different starting palette:
    .\install.ps1 -Theme "Crimson"
#>
[CmdletBinding()]
param(
    [switch]$SkipApps,
    [switch]$SkipSuperKeys,
    [switch]$DisableAllWindowsHotkeys,
    [switch]$NoStartup,
    [switch]$KeepTaskbar,
    [ValidateSet("Crimson", "Matrix Green", "DOS Blue", "Gruvbox CRT", "Black & White")]
    [string]$Theme = "Matrix Green"
)

$ErrorActionPreference = "Stop"

$WinDir  = $PSScriptRoot
$RepoDir = Split-Path $WinDir -Parent
$HomeDir = $env:USERPROFILE
$Timestamp = Get-Date -Format "yyyyMMdd-HHmmss"

function Write-Step {
    param([string]$Message)
    Write-Host "`n==> $Message" -ForegroundColor Green
}

function Write-Ok {
    param([string]$Message)
    Write-Host "    [OK] $Message" -ForegroundColor DarkGreen
}

function Write-Warn {
    param([string]$Message)
    Write-Host "    [!]  $Message" -ForegroundColor Yellow
}

function Backup-IfExists {
    param([string]$Path)
    if (Test-Path $Path) {
        $backup = "$Path.bak-$Timestamp"
        Move-Item -Path $Path -Destination $backup -Force
        Write-Ok "Backed up existing $Path -> $backup"
    }
}

function Copy-ConfigFile {
    param([string]$Source, [string]$Destination)
    if (-not (Test-Path $Source)) {
        Write-Warn "Missing source file: $Source"
        return
    }
    $parent = Split-Path $Destination -Parent
    New-Item -ItemType Directory -Force -Path $parent | Out-Null
    Copy-Item -Path $Source -Destination $Destination -Force
    Write-Ok "Installed $Destination"
}

function New-StartupShortcut {
    param(
        [string]$Name,
        [string]$TargetPath,
        [string]$Arguments = ""
    )
    $startupDir = [Environment]::GetFolderPath("Startup")
    $lnkPath = Join-Path $startupDir "$Name.lnk"
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($lnkPath)
    $sc.TargetPath = $TargetPath
    if ($Arguments) { $sc.Arguments = $Arguments }
    $sc.WorkingDirectory = $HomeDir
    $sc.Save()
    Write-Ok "Startup shortcut created: $Name"
}

Write-Host "=====================================================" -ForegroundColor Cyan
Write-Host "  Anya Dotfiles — Windows 11 Installer" -ForegroundColor Cyan
Write-Host "  Repo:  $RepoDir" -ForegroundColor Cyan
Write-Host "  Theme: $Theme" -ForegroundColor Cyan
Write-Host "=====================================================" -ForegroundColor Cyan

# ---------------------------------------------------------------------------
# 1. Install packages with winget
# ---------------------------------------------------------------------------
if (-not $SkipApps) {
    Write-Step "Installing Windows equivalents via winget"
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        throw "winget was not found. Install 'App Installer' from the Microsoft Store or re-run with -SkipApps."
    }

    $packages = @(
        @{ Id = "Microsoft.PowerShell";         Name = "PowerShell 7 (pwsh)" },
        @{ Id = "glzr-io.glazewm";              Name = "GlazeWM (Hyprland equivalent)" },
        @{ Id = "AmN.yasb";                     Name = "YASB (Waybar equivalent)" },
        @{ Id = "Flow-Launcher.Flow-Launcher";  Name = "Flow Launcher (Rofi equivalent)" },
        @{ Id = "wez.wezterm";                  Name = "WezTerm" },
        @{ Id = "Neovim.Neovim";                Name = "Neovim" },
        @{ Id = "sxyazi.yazi";                  Name = "Yazi" },
        @{ Id = "shinchiro.mpv";                Name = "mpv" },
        @{ Id = "Fastfetch-cli.Fastfetch";      Name = "Fastfetch" },
        @{ Id = "AutoHotkey.AutoHotkey";        Name = "AutoHotkey v2" },
        @{ Id = "DEVCOM.JetBrainsMonoNerdFont"; Name = "JetBrainsMono Nerd Font" },
        @{ Id = "Mozilla.Firefox";              Name = "Firefox" },
        @{ Id = "Git.Git";                      Name = "Git" },
        @{ Id = "BurntSushi.ripgrep.MSVC";      Name = "ripgrep" },
        @{ Id = "sharkdp.fd";                   Name = "fd" },
        @{ Id = "junegunn.fzf";                 Name = "fzf" },
        @{ Id = "jqlang.jq";                    Name = "jq" },
        @{ Id = "charmbracelet.glow";           Name = "glow" },
        @{ Id = "zig.zig";                      Name = "zig (C compiler for Neovim treesitter)" },
        @{ Id = "Python.Python.3.12";           Name = "Python 3.12" }
    )

    foreach ($pkg in $packages) {
        Write-Host "    -> Installing $($pkg.Name) ($($pkg.Id))..." -ForegroundColor Gray
        winget install --id $pkg.Id --exact --silent --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne -1978335189) {
            # -1978335189 (0x8A15002B) = already installed / no applicable update
            Write-Warn "winget returned exit code $LASTEXITCODE for $($pkg.Id) (continuing)"
        }
    }

    # Refresh PATH in the current session so newly installed tools are discoverable.
    $env:Path = [System.Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [System.Environment]::GetEnvironmentVariable("Path", "User")
}
else {
    Write-Step "Skipping package installation (-SkipApps)"
}

# ---------------------------------------------------------------------------
# 2. Deploy shared rice scripts + theme state
# ---------------------------------------------------------------------------
Write-Step "Deploying Anya Rice theme & helper scripts"
$riceDir = Join-Path $HomeDir ".config\anya-rice"
$riceScriptsDir = Join-Path $riceDir "scripts"
New-Item -ItemType Directory -Force -Path $riceScriptsDir | Out-Null

Copy-Item -Path (Join-Path $WinDir "scripts\*") -Destination $riceScriptsDir -Force
Copy-ConfigFile -Source (Join-Path $WinDir "theme\theme.json") -Destination (Join-Path $riceDir "theme.json")

# Reuse pure-stdlib Open-Meteo weather script from the Linux Waybar config.
$waybarWeather = Join-Path $RepoDir "waybar\.config\waybar\scripts\weather.py"
if (Test-Path $waybarWeather) {
    Copy-ConfigFile -Source $waybarWeather -Destination (Join-Path $riceScriptsDir "weather.py")
}

# Copy AutoHotkey helper script.
Copy-ConfigFile -Source (Join-Path $WinDir "ahk\super-keys.ahk") -Destination (Join-Path $riceDir "super-keys.ahk")

# ---------------------------------------------------------------------------
# 3. Deploy GlazeWM (Hyprland replacement)
# ---------------------------------------------------------------------------
Write-Step "Configuring GlazeWM"
$glazeTarget = Join-Path $HomeDir ".glzr\glazewm\config.yaml"
Backup-IfExists -Path $glazeTarget
Copy-ConfigFile -Source (Join-Path $WinDir "glazewm\config.yaml") -Destination $glazeTarget

# ---------------------------------------------------------------------------
# 4. Deploy YASB (Waybar replacement)
# ---------------------------------------------------------------------------
Write-Step "Configuring YASB"
$yasbDir = Join-Path $HomeDir ".config\yasb"
New-Item -ItemType Directory -Force -Path $yasbDir | Out-Null
Copy-ConfigFile -Source (Join-Path $WinDir "yasb\config.yaml") -Destination (Join-Path $yasbDir "config.yaml")
Copy-ConfigFile -Source (Join-Path $WinDir "yasb\styles.css") -Destination (Join-Path $yasbDir "styles.css")
Copy-ConfigFile -Source (Join-Path $WinDir "yasb\rice-theme.css") -Destination (Join-Path $yasbDir "rice-theme.css")

# ---------------------------------------------------------------------------
# 5. Deploy Flow Launcher custom theme (Rofi replacement)
# ---------------------------------------------------------------------------
Write-Step "Configuring Flow Launcher theme"
$flowThemeDir = Join-Path $env:APPDATA "FlowLauncher\Themes"
New-Item -ItemType Directory -Force -Path $flowThemeDir | Out-Null
Copy-ConfigFile -Source (Join-Path $WinDir "flow-launcher\AnyaRice.xaml") -Destination (Join-Path $flowThemeDir "AnyaRice.xaml")
Write-Ok "In Flow Launcher Settings -> General -> Theme, select 'AnyaRice'"

# ---------------------------------------------------------------------------
# 6. Deploy WezTerm
# ---------------------------------------------------------------------------
Write-Step "Configuring WezTerm"
$wezTarget = Join-Path $HomeDir ".wezterm.lua"
Backup-IfExists -Path $wezTarget
Copy-ConfigFile -Source (Join-Path $WinDir "wezterm\.wezterm.lua") -Destination $wezTarget

# ---------------------------------------------------------------------------
# 7. Deploy Neovim (reuses exact LazyVim config from repo!)
# ---------------------------------------------------------------------------
Write-Step "Configuring Neovim (LazyVim)"
$nvimSrc = Join-Path $RepoDir "nvim\.config\nvim"
$nvimDst = Join-Path $env:LOCALAPPDATA "nvim"
if (Test-Path $nvimSrc) {
    Backup-IfExists -Path $nvimDst
    New-Item -ItemType Directory -Force -Path $nvimDst | Out-Null
    Copy-Item -Path (Join-Path $nvimSrc "*") -Destination $nvimDst -Recurse -Force
    Write-Ok "Copied LazyVim config -> $nvimDst"
} else {
    Write-Warn "Could not find repo nvim config at $nvimSrc"
}

# ---------------------------------------------------------------------------
# 8. Deploy Yazi (Windows openers + shared theme.toml)
# ---------------------------------------------------------------------------
Write-Step "Configuring Yazi"
$yaziDst = Join-Path $env:APPDATA "yazi\config"
New-Item -ItemType Directory -Force -Path $yaziDst | Out-Null
Copy-ConfigFile -Source (Join-Path $WinDir "yazi\yazi.toml") -Destination (Join-Path $yaziDst "yazi.toml")
$yaziThemeSrc = Join-Path $RepoDir "yazi\.config\yazi\theme.toml"
if (Test-Path $yaziThemeSrc) {
    Copy-ConfigFile -Source $yaziThemeSrc -Destination (Join-Path $yaziDst "theme.toml")
}

# ---------------------------------------------------------------------------
# 9. Deploy mpv (Windows config + shared skip.lua script)
# ---------------------------------------------------------------------------
Write-Step "Configuring mpv"
$mpvDst = Join-Path $env:APPDATA "mpv"
New-Item -ItemType Directory -Force -Path (Join-Path $mpvDst "scripts") | Out-Null
Copy-ConfigFile -Source (Join-Path $WinDir "mpv\mpv.conf") -Destination (Join-Path $mpvDst "mpv.conf")
$mpvSkipSrc = Join-Path $RepoDir "mpv\.config\mpv\scripts\skip.lua"
if (Test-Path $mpvSkipSrc) {
    Copy-ConfigFile -Source $mpvSkipSrc -Destination (Join-Path $mpvDst "scripts\skip.lua")
}

# ---------------------------------------------------------------------------
# 10. Deploy Fastfetch (Windows config + artwork)
# ---------------------------------------------------------------------------
Write-Step "Configuring Fastfetch"
$ffDst = Join-Path $HomeDir ".config\fastfetch"
New-Item -ItemType Directory -Force -Path $ffDst | Out-Null
Copy-ConfigFile -Source (Join-Path $WinDir "fastfetch\config.jsonc") -Destination (Join-Path $ffDst "config.jsonc")
$ffSrc = Join-Path $RepoDir "fastfetch\.config\fastfetch"
if (Test-Path $ffSrc) {
    Get-ChildItem -Path $ffSrc -File | Where-Object { $_.Extension -in ".png", ".jpg", ".jpeg", ".webp" } | ForEach-Object {
        Copy-Item -Path $_.FullName -Destination (Join-Path $ffDst $_.Name) -Force
    }
    Write-Ok "Copied Fastfetch images -> $ffDst"
}

# ---------------------------------------------------------------------------
# 11. Apply selected rice theme across all configs
# ---------------------------------------------------------------------------
Write-Step "Applying theme '$Theme'"
$riceThemeScript = Join-Path $riceScriptsDir "rice-theme.ps1"
& $riceThemeScript $Theme
Write-Ok "Theme '$Theme' applied to theme.json, GlazeWM, YASB, Flow Launcher, WezTerm, Neovim"

# ---------------------------------------------------------------------------
# 12. Configure Windows key as Super key
# ---------------------------------------------------------------------------
if (-not $SkipSuperKeys) {
    Write-Step "Configuring Left Windows key as Super key"
    $superParams = @{}
    if ($DisableAllWindowsHotkeys) { $superParams["DisableAllWindowsHotkeys"] = $true }
    & (Join-Path $riceScriptsDir "setup-super-keys.ps1") @superParams
}
else {
    Write-Step "Skipping Windows key registry tweaks (-SkipSuperKeys)"
}

# ---------------------------------------------------------------------------
# 13. Auto-hide Windows 11 generic taskbar + clean clutter (use -KeepTaskbar to skip)
# ---------------------------------------------------------------------------
if (-not $KeepTaskbar) {
    Write-Step "Auto-hiding Windows 11 taskbar and removing clutter buttons"
    & (Join-Path $riceScriptsDir "toggle-taskbar.ps1") -Hide -CleanButtons
}
else {
    Write-Step "Keeping Windows taskbar visible (-KeepTaskbar)"
}

# ---------------------------------------------------------------------------
# 14. Register Startup shortcuts (GlazeWM starts YASB automatically)
# ---------------------------------------------------------------------------
if (-not $NoStartup) {
    Write-Step "Registering Startup shortcuts"
    $glazeCmd = Get-Command glazewm -ErrorAction SilentlyContinue
    if ($glazeCmd) {
        New-StartupShortcut -Name "GlazeWM" -TargetPath $glazeCmd.Source
    } else {
        Write-Warn "glazewm.exe not found in PATH yet; start it once from the Start Menu or re-run with -SkipApps after restarting your shell."
    }

    $flowExe = Join-Path $env:LOCALAPPDATA "FlowLauncher\Flow.Launcher.exe"
    if (Test-Path $flowExe) {
        New-StartupShortcut -Name "FlowLauncher" -TargetPath $flowExe
    }

    $ahkCmd = (Get-Command AutoHotkey64.exe -ErrorAction SilentlyContinue)
    if (-not $ahkCmd -and (Test-Path "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe")) {
        $ahkPath = "$env:ProgramFiles\AutoHotkey\v2\AutoHotkey64.exe"
    } elseif ($ahkCmd) {
        $ahkPath = $ahkCmd.Source
    } else {
        $ahkPath = $null
    }
    if ($ahkPath) {
        New-StartupShortcut -Name "AnyaSuperKeys" -TargetPath $ahkPath -Arguments "`"$(Join-Path $riceDir 'super-keys.ahk')`""
    }
}

# ---------------------------------------------------------------------------
# 15. Final notes & sanity checks
# ---------------------------------------------------------------------------
if (-not (Get-Command pwsh -ErrorAction SilentlyContinue)) {
    Write-Warn "pwsh (PowerShell 7) is not in PATH yet. Restart your terminal or install Microsoft.PowerShell so GlazeWM/YASB script hotkeys work."
}

Write-Step "Installation complete!"
Write-Host @"

Next steps:
  1. Sign out and sign back in (or reboot) so Aero Snap, PrintScreen, and Startup apps apply cleanly.
  2. Open Flow Launcher -> Settings -> General -> Theme -> choose 'AnyaRice'.
  3. (Optional) In Flow Launcher -> Settings -> Hotkeys, change its global Alt+Space hotkey
     if you want to avoid colliding with WezTerm's Alt+Space (Super+Space opens Flow Launcher).
  4. Launch GlazeWM now by running:  glazewm
  5. Press  Super + Alt + B    anytime to toggle the Windows taskbar (auto-hide / show).
  6. Press  Super + Shift + /  anytime to see all keybindings.
  7. Press  Super + Alt + W    to switch between all 5 rice themes live.
  8. Note on Iosevka Nerd Font: if you want exact Iosevka glyphs (WezTerm falls back to
     JetBrainsMono Nerd Font automatically), run:
       scoop bucket add nerd-fonts; scoop install Iosevka-NF

To revert Windows key tweaks, taskbar auto-hide, Aero Snap, PrintScreen & startup shortcuts:
  .\uninstall.ps1
"@ -ForegroundColor Cyan
