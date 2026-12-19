# Opens / toggles Flow Launcher (rofi replacement for Super+Space)
$candidates = @(
    (Join-Path $env:LOCALAPPDATA "FlowLauncher\Flow.Launcher.exe"),
    (Join-Path $env:ProgramFiles "FlowLauncher\Flow.Launcher.exe")
)

foreach ($exe in $candidates) {
    if (Test-Path $exe) {
        Start-Process $exe
        exit 0
    }
}

# Fallback: send Alt+Space or open Windows search if Flow Launcher isn't installed yet.
$wshell = New-Object -ComObject WScript.Shell
$wshell.SendKeys("% ")
