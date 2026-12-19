<#
.SYNOPSIS
    Configures Windows Registry settings so Left Windows key works smoothly as Super.
.PARAMETER Restore
    Reverts the registry tweaks back to Windows defaults.
.PARAMETER DisableAllWindowsHotkeys
    Also sets NoWinKeys=1 (optional; stops Explorer Win+E/R/M/etc. completely).
#>
param(
    [switch]$Restore,
    [switch]$DisableAllWindowsHotkeys,
    [switch]$SkipDisableWinL
)

$ErrorActionPreference = "Stop"

$sysPolicy      = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System"
$explorerPolicy = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"
$clipboardKey   = "HKCU:\Software\Microsoft\Clipboard"
$keyboardKey    = "HKCU:\Control Panel\Keyboard"
$desktopKey     = "HKCU:\Control Panel\Desktop"

if ($Restore) {
    Write-Host "Restoring default Windows key & snap behavior..." -ForegroundColor Cyan
    if (Test-Path $sysPolicy) {
        Remove-ItemProperty -Path $sysPolicy -Name "DisableLockWorkstation" -ErrorAction SilentlyContinue
    }
    if (Test-Path $explorerPolicy) {
        Remove-ItemProperty -Path $explorerPolicy -Name "NoWinKeys" -ErrorAction SilentlyContinue
    }
    if (Test-Path $keyboardKey) {
        Set-ItemProperty -Path $keyboardKey -Name "PrintScreenKeyForSnippingEnabled" -Value 1 -Type DWord -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path $desktopKey) {
        Set-ItemProperty -Path $desktopKey -Name "WindowArrangementActive" -Value "1" -Force -ErrorAction SilentlyContinue
    }
    Write-Host "Done. Sign out/in (or reboot) for all Windows defaults to fully restore." -ForegroundColor Green
    exit 0
}

# Enable native Windows 11 Clipboard History (so Win+V works like Super+V on Arch).
if (-not (Test-Path $clipboardKey)) {
    New-Item -Path $clipboardKey -Force | Out-Null
}
New-ItemProperty -Path $clipboardKey -Name "EnableClipboardHistory" -Value 1 -PropertyType DWord -Force | Out-Null
Write-Host "[OK] Enabled Windows 11 Clipboard History (Super+V)" -ForegroundColor Green

# Disable hardcoded Win+L LockWorkstation so GlazeWM can use Win+L to focus right.
# Use Win+Alt+L (lock.ps1) to lock your laptop instead.
if (-not $SkipDisableWinL) {
    try {
        if (-not (Test-Path $sysPolicy)) {
            New-Item -Path $sysPolicy -Force | Out-Null
        }
        New-ItemProperty -Path $sysPolicy -Name "DisableLockWorkstation" -Value 1 -PropertyType DWord -Force | Out-Null
        Write-Host "[OK] Disabled native Win+L lock so GlazeWM can use Win+L for focus right (use Win+Alt+L to lock)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Could not set DisableLockWorkstation (try running as Administrator): $_"
    }
}

# Stop Windows 11 from hijacking the Print Screen key for Snipping Tool
# so GlazeWM's `print_screen` binding runs screenshot.ps1 cleanly.
if (Test-Path $keyboardKey) {
    New-ItemProperty -Path $keyboardKey -Name "PrintScreenKeyForSnippingEnabled" -Value 0 -PropertyType DWord -Force | Out-Null
    Write-Host "[OK] Disabled native PrintScreen -> Snipping Tool hijack (GlazeWM handles Print)" -ForegroundColor Green
}

# Disable Windows Aero Snap / Snap Assist so edge-dragging never fights GlazeWM tiling.
if (Test-Path $desktopKey) {
    Set-ItemProperty -Path $desktopKey -Name "WindowArrangementActive" -Value "0" -Force -ErrorAction SilentlyContinue
    Write-Host "[OK] Disabled Windows Aero Snap (prevents tiling conflicts with GlazeWM)" -ForegroundColor Green
}

# Optional: disable remaining Windows Explorer Win+<key> shortcuts.
# Note: NoWinKeys=1 also disables Win+V Clipboard History.
if ($DisableAllWindowsHotkeys) {
    try {
        if (-not (Test-Path $explorerPolicy)) {
            New-Item -Path $explorerPolicy -Force | Out-Null
        }
        New-ItemProperty -Path $explorerPolicy -Name "NoWinKeys" -Value 1 -PropertyType DWord -Force | Out-Null
        Write-Host "[OK] Set NoWinKeys=1 (note: this also disables native Win+V Clipboard History)" -ForegroundColor Green
    }
    catch {
        Write-Warning "Could not set NoWinKeys (try running as Administrator): $_"
    }
}

Write-Host "Note: DisableLockWorkstation takes effect immediately; sign out/in for Aero Snap & PrintScreen changes." -ForegroundColor Yellow
