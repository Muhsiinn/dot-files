# Launches a quick scientific calculator REPL in WezTerm (mirrors Super+C)
if (Get-Command python -ErrorAction SilentlyContinue) {
    Start-Process wezterm-gui -ArgumentList @(
        "start", "--class", "anya-calc", "--",
        "python", "-i", "-c",
        "import math; from math import *; print('Anya Calc ready (math.* imported, Ctrl+Z Enter to quit)')"
    )
} else {
    Start-Process "calc.exe"
}
