<#
.SYNOPSIS
    Wallpaper selector mirroring hypr/scripts/wallpaper-select.py (Super+Alt+Shift+W).
    Accepts a file path directly or opens a native file picker dialog.
#>
param(
    [string]$Path = ""
)

Add-Type -AssemblyName System.Windows.Forms

if (-not $Path) {
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = "Select Wallpaper"
    $dlg.Filter = "Images (*.jpg;*.jpeg;*.png;*.bmp;*.webp)|*.jpg;*.jpeg;*.png;*.bmp;*.webp|All files (*.*)|*.*"
    $defaultDir = Join-Path $env:USERPROFILE "Pictures"
    if (Test-Path (Join-Path $env:USERPROFILE "wallpapers")) {
        $defaultDir = Join-Path $env:USERPROFILE "wallpapers"
    }
    $dlg.InitialDirectory = $defaultDir
    if ($dlg.ShowDialog() -ne [System.Windows.Forms.DialogResult]::OK) {
        exit 0
    }
    $Path = $dlg.FileName
}

if (-not (Test-Path $Path)) {
    Write-Error "Wallpaper not found: $Path"
    exit 1
}

$fullPath = (Resolve-Path $Path).Path

Add-Type @"
using System.Runtime.InteropServices;
public class Wallpaper {
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int SystemParametersInfo(int uAction, int uParam, string lpvParam, int fuWinIni);
}
"@

# SPI_SETDESKWALLPAPER = 20, SPIF_UPDATEINIFILE | SPIF_SENDWININICHANGE = 3
[Wallpaper]::SystemParametersInfo(20, 0, $fullPath, 3) | Out-Null
