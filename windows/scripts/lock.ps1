# Safely locks Windows even when DisableLockWorkstation=1 is enabled
# so that Win+L can be used as "focus right" in GlazeWM.
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\System"
$hadOverride = $false

try {
    if (Test-Path $regPath) {
        $val = (Get-ItemProperty -Path $regPath -Name "DisableLockWorkstation" -ErrorAction SilentlyContinue).DisableLockWorkstation
        if ($val -eq 1) {
            $hadOverride = $true
            Set-ItemProperty -Path $regPath -Name "DisableLockWorkstation" -Value 0 -Type DWord -Force
            Start-Sleep -Milliseconds 150
        }
    }
    & rundll32.exe user32.dll,LockWorkStation
}
finally {
    if ($hadOverride) {
        Start-Sleep -Seconds 2
        Set-ItemProperty -Path $regPath -Name "DisableLockWorkstation" -Value 1 -Type DWord -Force
    }
}
