<#
.SYNOPSIS
    Night Light helper mirroring hypr/scripts/night-light.sh (Super+Alt+N).
    Toggles Windows 11 Night Light via the CloudStore registry state (or opens
    Night Light settings as a clean fallback if Windows format changes).
#>
param(
    [ValidateSet("toggle", "on", "off", "settings")]
    [string]$Action = "toggle"
)

if ($Action -eq "settings") {
    Start-Process "ms-settings:nightlight"
    exit 0
}

$keyPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default`$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate"

function Get-NightLightEnabled {
    if (-not (Test-Path $keyPath)) { return $null }
    $data = (Get-ItemProperty -Path $keyPath -Name "Data" -ErrorAction SilentlyContinue).Data
    if (-not $data -or $data.Length -lt 19) { return $null }
    return ($data[18] -eq 0x15)
}

function Set-NightLightEnabled {
    param([bool]$Enable)
    if (-not (Test-Path $keyPath)) {
        Start-Process "ms-settings:nightlight"
        return
    }
    $data = (Get-ItemProperty -Path $keyPath -Name "Data").Data
    if (-not $data -or $data.Length -lt 25) {
        Start-Process "ms-settings:nightlight"
        return
    }
    $isOn = ($data[18] -eq 0x15)
    if ($isOn -eq $Enable) { return }

    [byte[]]$newData = $null
    if ($Enable) {
        $newData = New-Object byte[] ($data.Length + 2)
        [Array]::Copy($data, 0, $newData, 0, 18)
        $newData[18] = 0x15
        [Array]::Copy($data, 19, $newData, 21, $data.Length - 19)
        $newData[19] = 0x10
        $newData[20] = 0x00
    } else {
        $newData = New-Object byte[] ($data.Length - 2)
        [Array]::Copy($data, 0, $newData, 0, 18)
        $newData[18] = 0x13
        [Array]::Copy($data, 21, $newData, 19, $data.Length - 21)
    }

    # Increment modification timestamp bytes (10..14) so Windows applies the change immediately.
    for ($i = 10; $i -lt 15; $i++) {
        if ($newData[$i] -ne 0xff) {
            $newData[$i]++
            break
        }
    }

    Set-ItemProperty -Path $keyPath -Name "Data" -Value $newData -Type Binary
}

try {
    $current = Get-NightLightEnabled
    if ($null -eq $current) {
        Start-Process "ms-settings:nightlight"
        exit 0
    }
    switch ($Action) {
        "toggle" { Set-NightLightEnabled -Enable (-not $current) }
        "on"     { Set-NightLightEnabled -Enable $true }
        "off"    { Set-NightLightEnabled -Enable $false }
    }
}
catch {
    Start-Process "ms-settings:nightlight"
}
