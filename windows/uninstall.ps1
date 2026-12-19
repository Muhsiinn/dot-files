<#
.SYNOPSIS
    Reverts startup shortcuts, Windows key / snap / PrintScreen registry tweaks,
    and restores the always-visible Windows taskbar made by install.ps1.
    Leaves your installed apps and personal config backups untouched.
#>
param(
    [switch]$KeepTaskbarHidden
)

$ErrorActionPreference = "Stop"

Write-Host "==> Removing Startup shortcuts" -ForegroundColor Cyan
$startupDir = [Environment]::GetFolderPath("Startup")
foreach ($name in @("GlazeWM.lnk", "FlowLauncher.lnk", "AnyaSuperKeys.lnk")) {
    $p = Join-Path $startupDir $name
    if (Test-Path $p) {
        Remove-Item -Path $p -Force
        Write-Host "    [OK] Removed $name" -ForegroundColor Green
    }
}

Write-Host "`n==> Restoring default Windows key, PrintScreen & Aero Snap behavior" -ForegroundColor Cyan
$setupScript = Join-Path $PSScriptRoot "scripts\setup-super-keys.ps1"
if (Test-Path $setupScript) {
    & $setupScript -Restore
}

if (-not $KeepTaskbarHidden) {
    Write-Host "`n==> Restoring always-visible Windows taskbar (primary + secondary monitors)" -ForegroundColor Cyan
    $taskbarScript = Join-Path $PSScriptRoot "scripts\toggle-taskbar.ps1"
    if (Test-Path $taskbarScript) {
        & $taskbarScript -Show
    }
}

Write-Host "`nDone. Sign out/in (or reboot) to fully restore default Windows shortcuts." -ForegroundColor Yellow
