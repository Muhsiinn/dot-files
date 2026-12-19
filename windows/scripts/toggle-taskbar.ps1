<#
.SYNOPSIS
    Hides (auto-hide) or restores the generic Windows 11 taskbar across
    both the primary monitor (StuckRects3) and secondary monitors (MMStuckRects3),
    and optionally hides clutter buttons (Widgets, Task View, Search, Copilot).
.EXAMPLE
    .\toggle-taskbar.ps1 -Hide
    .\toggle-taskbar.ps1 -Show
    .\toggle-taskbar.ps1 -Toggle
    .\toggle-taskbar.ps1 -Hide -CleanButtons
#>
param(
    [switch]$Hide,
    [switch]$Show,
    [switch]$Toggle,
    [switch]$CleanButtons
)

$ErrorActionPreference = "Stop"

function Set-AutoHideByte {
    param([string]$RegPath, [string]$ValueName, [int]$Mode)
    # Mode: 3 = auto-hide, 2 = always show
    if (-not (Test-Path $RegPath)) { return $null }
    $prop = Get-ItemProperty -Path $RegPath -Name $ValueName -ErrorAction SilentlyContinue
    if (-not $prop) { return $null }
    $bytes = [byte[]]$prop.$ValueName
    if ($bytes.Length -lt 9) { return $null }
    $bytes[8] = [byte]$Mode
    Set-ItemProperty -Path $RegPath -Name $ValueName -Value $bytes -Type Binary
    return $true
}

$primaryPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3"
$multiPath   = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\MMStuckRects3"

$targetMode = 3 # default: auto-hide
if ($Show) {
    $targetMode = 2
}
elseif ($Hide) {
    $targetMode = 3
}
else {
    # Toggle (or default when no flag given)
    if (Test-Path $primaryPath) {
        $cur = (Get-ItemProperty -Path $primaryPath -Name "Settings" -ErrorAction SilentlyContinue).Settings
        if ($cur -and $cur.Length -ge 9 -and $cur[8] -eq 3) {
            $targetMode = 2
        } else {
            $targetMode = 3
        }
    }
}

# Primary monitor taskbar
$changed = Set-AutoHideByte -RegPath $primaryPath -ValueName "Settings" -Mode $targetMode

# Secondary / multi-monitor taskbars
if (Test-Path $multiPath) {
    $multiProps = (Get-ItemProperty -Path $multiPath).PSObject.Properties |
        Where-Object { $_.Name -notlike "PS*" -and $_.Value -is [byte[]] }
    foreach ($p in $multiProps) {
        Set-AutoHideByte -RegPath $multiPath -ValueName $p.Name -Mode $targetMode | Out-Null
    }
}

# Optional: strip Windows 11 taskbar clutter (Search box, Task View, Widgets, Copilot)
if ($CleanButtons) {
    $adv = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced"
    $search = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search"
    if (Test-Path $adv) {
        Set-ItemProperty -Path $adv -Name "ShowTaskViewButton" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $adv -Name "TaskbarDa"          -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $adv -Name "ShowCopilotButton"  -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $adv -Name "TaskbarMn"          -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
    }
    if (Test-Path $search) {
        Set-ItemProperty -Path $search -Name "SearchboxTaskbarMode" -Value 0 -Type DWord -Force -ErrorAction SilentlyContinue
    }
    Write-Host "[OK] Cleaned Windows 11 taskbar clutter buttons" -ForegroundColor Green
}

# Restart Explorer cleanly so taskbar state applies immediately
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 600
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) {
    Start-Process explorer.exe
}

# Redraw GlazeWM so tiled windows reclaim/respect the new work area
if (Get-Command glazewm -ErrorAction SilentlyContinue) {
    Start-Sleep -Milliseconds 800
    Start-Process glazewm -ArgumentList "command", "wm-redraw" -WindowStyle Hidden -ErrorAction SilentlyContinue
}

$stateLabel = if ($targetMode -eq 3) { "auto-hidden" } else { "visible" }
Write-Host "[OK] Windows taskbar is now $stateLabel" -ForegroundColor Green
