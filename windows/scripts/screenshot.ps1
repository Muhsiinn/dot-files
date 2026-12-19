<#
.SYNOPSIS
    Screenshot helper mirroring hypr/scripts/screenshot.sh.
    Modes: region | full | window
    Saves full/window captures to ~/Pictures/Screenshots and copies to clipboard.
    Region mode launches Windows 11 Snipping Tool overlay (ms-screenclip:).
#>
param(
    [ValidateSet("region", "full", "window")]
    [string]$Mode = "region"
)

if ($Mode -eq "region") {
    Start-Process "ms-screenclip:"
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Enable Per-Monitor V2 DPI awareness so HiDPI laptop scaling (125%/150%) never crops captures.
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class WinScreenHelper {
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hWnd, out RECT rect);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] public static extern IntPtr SetProcessDpiAwarenessContext(IntPtr value);
}
"@
try { [WinScreenHelper]::SetProcessDpiAwarenessContext([IntPtr](-4)) | Out-Null }
catch { [WinScreenHelper]::SetProcessDPIAware() | Out-Null }

$dir = Join-Path $env:USERPROFILE "Pictures\Screenshots"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$file = Join-Path $dir ("{0:yyyy-MM-dd_HH-mm-ss}.png" -f (Get-Date))

if ($Mode -eq "full") {
    $bounds = [System.Windows.Forms.SystemInformation]::VirtualScreen
    $bmp = New-Object System.Drawing.Bitmap($bounds.Width, $bounds.Height)
    $graphics = [System.Drawing.Graphics]::FromImage($bmp)
    $graphics.CopyFromScreen($bounds.Left, $bounds.Top, 0, 0, $bounds.Size)
    $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
    [System.Windows.Forms.Clipboard]::SetImage($bmp)
    $graphics.Dispose()
    $bmp.Dispose()
}
elseif ($Mode -eq "window") {
    $hwnd = [WinScreenHelper]::GetForegroundWindow()
    $rect = New-Object WinScreenHelper+RECT
    [WinScreenHelper]::GetWindowRect($hwnd, [ref]$rect) | Out-Null
    $w = [Math]::Max(1, $rect.Right - $rect.Left)
    $h = [Math]::Max(1, $rect.Bottom - $rect.Top)
    $bmp = New-Object System.Drawing.Bitmap($w, $h)
    $graphics = [System.Drawing.Graphics]::FromImage($bmp)
    $graphics.CopyFromScreen($rect.Left, $rect.Top, 0, 0, $bmp.Size)
    $bmp.Save($file, [System.Drawing.Imaging.ImageFormat]::Png)
    [System.Windows.Forms.Clipboard]::SetImage($bmp)
    $graphics.Dispose()
    $bmp.Dispose()
}

Write-Output $file
