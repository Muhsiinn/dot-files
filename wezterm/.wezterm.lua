local wezterm = require("wezterm")

local theme = {}
local theme_file = io.open(os.getenv("HOME") .. "/.config/anya-rice/theme.json", "r")
if theme_file then
	local contents = theme_file:read("*a")
	theme_file:close()
	local ok, parsed = pcall(wezterm.json_parse, contents)
	if ok and type(parsed) == "table" then theme = parsed end
end
local c = function(key, fallback) return theme[key] or fallback end

local act = wezterm.action

-- Inside WezTerm, Alt mirrors Hyprland's Super key so the same navigation
-- muscle memory works for terminal panes and tabs.
local keys = {
	-- Hyprland's Super+H/J/K/L focus bindings, scoped to terminal panes.
	{ key = "h", mods = "ALT", action = act.ActivatePaneDirection("Left") },
	{ key = "j", mods = "ALT", action = act.ActivatePaneDirection("Down") },
	{ key = "k", mods = "ALT", action = act.ActivatePaneDirection("Up") },
	{ key = "l", mods = "ALT", action = act.ActivatePaneDirection("Right") },
	-- Hyprland's Super+Shift+H/J/K/L window-move keys resize the focused pane.
	{ key = "h", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Left", 5 }) },
	{ key = "j", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Down", 5 }) },
	{ key = "k", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Up", 5 }) },
	{ key = "l", mods = "ALT|SHIFT", action = act.AdjustPaneSize({ "Right", 5 }) },

	-- Tmux-style side-by-side split; the new pane inherits this pane's directory.
	{ key = "Enter", mods = "ALT", action = act.SplitHorizontal({ domain = "CurrentPaneDomain" }) },
	{ key = "q", mods = "ALT", action = act.CloseCurrentPane({ confirm = true }) },
	{ key = "\\", mods = "ALT", action = act.SplitVertical({ domain = "CurrentPaneDomain" }) },
	{ key = "f", mods = "ALT", action = act.TogglePaneZoomState },

	-- Match Hyprland's app shortcuts, opening them in the current pane.
	{ key = "Space", mods = "ALT", action = act.SendString("rofi -show launch\n") },
	{ key = "b", mods = "ALT", action = act.SendString("firefox\n") },
	{ key = "e", mods = "ALT", action = act.SendString("yazi\n") },
}

return {
	font = wezterm.font("Iosevka Nerd Font Mono"),
	-- Equivalent to pressing Ctrl+Plus twice from previous size (12 -> 14.5)
	font_size = 16.5,
	window_background_opacity = theme.opaque and 1.0 or 0.8,
	enable_tab_bar = false,
	keys = keys,
	colors = {
		foreground = c("foreground", "#f2e9ec"),
		background = c("background", "#13080d"),
		split = c("accentDark", "#683043"),
		cursor_bg = c("accent", "#e4788c"),
		cursor_fg = c("background", "#190a0e"),
		selection_bg = c("accentDark", "#683043"),
		selection_fg = c("foreground", "#fff1f4"),
		ansi = { c("surface", "#211218"), c("accentDark", "#b9445b"), c("green", "#9d6c78"), c("yellow", "#c18c78"), c("blue", "#9a6e89"), c("accent", "#aa6680"), c("blue", "#8f7b8a"), c("foreground", "#d7c7cb") },
		brights = { c("surfaceAlt", "#5c424a"), c("accent", "#ed7188"), c("accentLight", "#c98591"), c("yellow", "#e0ad96"), c("blue", "#bd8fa8"), c("accentLight", "#d27d96"), c("green", "#b8a1ad"), c("foreground", "#f7edf0") },
	},
}
