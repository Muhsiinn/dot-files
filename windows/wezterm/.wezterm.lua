-- WezTerm configuration for Windows 11 — ported from wezterm/.wezterm.lua
local wezterm = require("wezterm")

local home = os.getenv("USERPROFILE") or os.getenv("HOME") or ""
local theme_path = home .. "\\.config\\anya-rice\\theme.json"

local theme = {}
local theme_file = io.open(theme_path, "r")
if theme_file then
	local contents = theme_file:read("*a")
	theme_file:close()
	local ok, parsed = pcall(wezterm.json_parse, contents)
	if ok and type(parsed) == "table" then
		theme = parsed
	end
end

local function c(key, fallback)
	return theme[key] or fallback
end

local act = wezterm.action

-- Inside WezTerm, Alt mirrors Super so the same navigation muscle memory works
-- for terminal panes and tabs.
local keys = {
	-- Focus panes (Alt + H/J/K/L)
	{ key = "h", mods = "ALT", action = act.ActivatePaneDirection("Left") },
	{ key = "j", mods = "ALT", action = act.ActivatePaneDirection("Down") },
	{ key = "k", mods = "ALT", action = act.ActivatePaneDirection("Up") },
	{ key = "l", mods = "ALT", action = act.ActivatePaneDirection("Right") },

	-- Resize panes (Alt + Shift + H/J/K/L)
	{ key = "h", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Left", 5 }) },
	{ key = "j", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Down", 5 }) },
	{ key = "k", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Up", 5 }) },
	{ key = "l", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Right", 5 }) },

	-- Splits & zoom
	{ key = "Enter", mods = "ALT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
	{ key = "q", mods = "ALT", action = act.CloseCurrentPane({ confirm = true }) },
	{ key = "\\", mods = "ALT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
	{ key = "f", mods = "ALT", action = act.TogglePaneZoomState },

	-- App shortcuts inside terminal
	{ key = "e", mods = "ALT", action = act.SendString("yazi\r") },
	{ key = "b", mods = "ALT", action = act.SendString("Start-Process firefox\r") },
	{
		key = "Space",
		mods = "ALT",
		action = act.SendString(
			'Start-Process -WindowStyle Hidden pwsh -ArgumentList "-NoProfile","-File","$env:USERPROFILE\\.config\\anya-rice\\scripts\\launch-flow.ps1"\r'
		),
	},
}

return {
	-- Use PowerShell 7 on Windows 11.
	default_prog = { "pwsh.exe", "-NoLogo" },

	-- Prefer Iosevka Nerd Font Mono if installed; fall back to JetBrainsMono Nerd Font.
	font = wezterm.font_with_fallback({
		"Iosevka Nerd Font Mono",
		"JetBrainsMono Nerd Font",
		"Cascadia Mono",
	}),
	font_size = 14.5,
	window_background_opacity = theme.opaque and 1.0 or 0.85,
	enable_tab_bar = false,
	window_decorations = "RESIZE",
	window_padding = {
		left = 6,
		right = 6,
		top = 6,
		bottom = 6,
	},
	automatically_reload_config = true,
	keys = keys,
	colors = {
		foreground = c("foreground", "#f2f4f2"),
		background = c("background", "#030906"),
		split = c("accentDark", "#176b3a"),
		cursor_bg = c("accent", "#36d878"),
		cursor_fg = c("background", "#030906"),
		selection_bg = c("accentDark", "#176b3a"),
		selection_fg = c("foreground", "#f2f4f2"),
		ansi = {
			c("surface", "#09160e"),
			c("accentDark", "#176b3a"),
			c("green", "#70c987"),
			c("yellow", "#9cffbd"),
			c("blue", "#7cb69a"),
			c("accent", "#36d878"),
			c("blue", "#7cb69a"),
			c("foreground", "#f2f4f2"),
		},
		brights = {
			c("surfaceAlt", "#102319"),
			c("accent", "#36d878"),
			c("accentLight", "#9cffbd"),
			c("yellow", "#9cffbd"),
			c("blue", "#7cb69a"),
			c("accentLight", "#9cffbd"),
			c("green", "#70c987"),
			c("foreground", "#f2f4f2"),
		},
	},
}
