; AutoHotkey v2 helper for Windows 11 Arch-like Super key experience
; Optional: GlazeWM already intercepts lwin+<key> bindings directly.
; This script handles extras that GlazeWM doesn't do natively.
#Requires AutoHotkey v2.0
#SingleInstance Force

; Uncomment the line below if you want a bare tap on the Windows key to open
; Flow Launcher (like Rofi) instead of the Windows Start Menu.
; ~LWin Up:: {
;     if (A_PriorKey = "LWin") {
;         Send("{vkE8}") ; cancel Start Menu
;         Run('pwsh -NoProfile -WindowStyle Hidden -File "' EnvGet("USERPROFILE") '\.config\anya-rice\scripts\launch-flow.ps1"', , "Hide")
;     }
; }

; Always-on-top toggle (handy for floating windows) with Super + Alt + T
#!t:: {
    try {
        WinSetAlwaysOnTop(-1, "A")
    }
}
