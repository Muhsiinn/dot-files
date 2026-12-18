-- Hyprland 0.55+ Lua configuration

local riceTheme = dofile(os.getenv("HOME") .. "/.config/hypr/rice-theme.lua")

local mainMod = "SUPER"
local terminal = "wezterm"
local browser = "firefox"
local launcher = "rofi -show launch"

-- Keep both displays at native preferred mode; reduce only laptop UI scaling.
hl.monitor({ output = "eDP-1", mode = "preferred", position = "auto", scale = 1 })

-- Environment
-- Cursor theme follows the selected rice palette; the monochrome preset uses
-- Adwaita's neutral cursor, while the other palettes keep Anya-Forger.
hl.env("XCURSOR_SIZE", "24")
hl.env("XCURSOR_THEME", riceTheme.cursorTheme or "Anya-Forger")
hl.env("HYPRCURSOR_THEME", riceTheme.cursorTheme or "Anya-Forger")
hl.env("HYPRCURSOR_SIZE", "24")
hl.env("XCURSOR_PATH", os.getenv("HOME") .. "/.local/share/icons:" .. os.getenv("HOME") .. "/.icons:/usr/share/icons")
hl.env("QT_QPA_PLATFORM", "wayland;xcb")
-- There is no plasma-integration under Hyprland, so without a platform theme
-- Qt apps fall back to the light default palette: black text on Kvantum's
-- dark backgrounds (invisible labels). The GTK3 theme is dark and gives Qt a
-- white-on-dark palette, which Kvantum then paints with the crimson art.
hl.env("QT_QPA_PLATFORMTHEME", "gtk3")

-- Appearance
hl.config({
	general = {
		gaps_in = 1,
		gaps_out = 5,
		border_size = 2,
		layout = "dwindle",
		col = {
			active_border = {
				colors = { "rgba(" .. riceTheme.accent .. "ff)", "rgba(" .. riceTheme.accentDark .. "ff)" },
				angle = 45,
			},
			inactive_border = "rgba(6b4b55aa)",
		},
	},

	decoration = {
		rounding = 5,
		active_opacity = riceTheme.activeOpacity or 1.0,
		inactive_opacity = riceTheme.inactiveOpacity or 1.0,
		shadow = {
			enabled = true,
			range = 4,
			render_power = 3,
			color = 0xee000000,
		},
		blur = {
			enabled = true,
			size = 4,
			passes = 1,
			new_optimizations = true,
			xray = true,
		},
	},

	input = {
		kb_layout = "us",
		follow_mouse = 1,
		touchpad = {
			natural_scroll = false,
		},
	},

	dwindle = {
		preserve_split = true,
	},

	animations = {
		enabled = true,
	},
})

-- Startup applications
hl.on("hyprland.start", function()
	hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/startup-wallpaper.sh")
	hl.exec_cmd("waybar -c ~/.config/waybar/config.jsonc -s ~/.config/waybar/style.css")
	hl.exec_cmd("sh -c 'command -v qs >/dev/null 2>&1 && qs -c anya-headquarters --no-duplicate'")
	hl.exec_cmd("sh -c 'command -v qs >/dev/null 2>&1 && qs -c anya-notifications --no-duplicate'")
	hl.exec_cmd("python3 " .. os.getenv("HOME") .. "/.config/waybar/scripts/anya-infiltrations.py")
	-- wifi-watch disabled: it powered Wi-Fi down whenever Ethernet was plugged in,
	-- which broke the Wi-Fi + hotspot controls in quick settings.
	hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")

	-- With getty autologin, Hyprland starts without a password prompt.
	-- The Anya lock screen keeps the desktop behind a password.
	hl.exec_cmd("sh -c '[ -f /etc/systemd/system/getty@tty1.service.d/autologin.conf ] && command -v hyprlock >/dev/null 2>&1 && hyprlock'")
end)

-- Use compositor blur only for the dedicated translucent quick-settings layer.
hl.layer_rule({
	match = { namespace = "crimson-quicksettings" },
	blur = true,
	ignore_alpha = 0.22,
})

hl.layer_rule({
	match = { namespace = "waybar" },
	blur = true,
	ignore_alpha = 0.65,
})

-- Slight glow behind the Anya notification popups.
hl.layer_rule({
	match = { namespace = "anya-notifications" },
	blur = true,
	ignore_alpha = 0.22,
})

-- Glass blur behind the todo/dashboard panel, matching the terminal.
hl.layer_rule({
	match = { namespace = "anya-documentation-zone" },
	blur = true,
	ignore_alpha = 0.3,
})

-- Fullscreen video and presentations stay crisp.
hl.window_rule({
	match = { class = "^(firefox)$", fullscreen = true },
	no_blur = true,
})

-- Dolphin: a hint of glass over the blurred wallpaper. The Kvantum theme
-- paints opaque backgrounds so file labels stay readable; the light
-- compositor opacity here is what gives it depth. For full glass, raise
-- the transparency in ~/.config/Kvantum/AnyaCrimson/AnyaCrimson.kvconfig.
hl.window_rule({
	match = { class = "^(dolphin|org\\.kde\\.dolphin)$" },
	no_blur = false,
	opacity = riceTheme.id == "black-white"
		and string.format("%.2f %.2f", riceTheme.activeOpacity, riceTheme.inactiveOpacity)
		or "0.97 0.93",
})


-- Applications
hl.bind(mainMod .. " + RETURN", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd(launcher))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser))
hl.bind("SUPER + ALT + W", hl.dsp.exec_cmd("python3 ~/.config/hypr/scripts/rice-theme.py select"))
hl.bind("SUPER + ALT + SHIFT + W", hl.dsp.exec_cmd("python3 ~/.config/hypr/scripts/wallpaper-select.py"))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd("wezterm start -- yazi"))

-- Window controls
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + T", function()
	local window = hl.get_active_window()
	if window == nil then
		return
	end

	if window.floating then
		hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
		return
	end

	local monitor = hl.get_active_monitor()
	local width = monitor and math.floor(monitor.width * 0.38) or 700
	local height = monitor and math.floor(monitor.height * 0.50) or 500
	hl.dispatch(hl.dsp.window.float({ action = "set" }))
	hl.dispatch(hl.dsp.window.resize({ x = width, y = height, relative = false }))
	hl.dispatch(hl.dsp.window.center())
end)
hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen())
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd("~/.config/hypr/scripts/power-menu.sh"))

-- Focus: Vim-style H/J/K/L
hl.bind(mainMod .. " + H", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + J", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + K", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + L", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + CTRL + H", hl.dsp.window.resize({ x = -40, y = 0, relative = true }))
hl.bind("SUPER + CTRL + J", hl.dsp.window.resize({ x = 0, y = 40, relative = true }))
hl.bind("SUPER + CTRL + K", hl.dsp.window.resize({ x = 0, y = -40, relative = true }))
hl.bind("SUPER + CTRL + L", hl.dsp.window.resize({ x = 40, y = 0, relative = true }))
hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "l" }))
hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "d" }))
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "u" }))
hl.bind("SUPER + SHIFT + L", hl.dsp.window.move({ direction = "r" }))

-- Workspaces 1–10 and move windows with Super+Shift
for i = 1, 10 do
	local key = i == 10 and "0" or tostring(i)
	-- Switch workspace on the current monitor
	hl.bind(
		mainMod .. " + " .. key,
		hl.dsp.focus({
			workspace = tostring(i),
			on_current_monitor = true,
		})
	)

	-- Move the active window to another workspace
	hl.bind(
		mainMod .. " + SHIFT + " .. key,
		hl.dsp.window.move({
			workspace = tostring(i),
		})
	)
end
-- Audio controls
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"))
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"))
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"))

-- Brightness controls
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd("brightnessctl set 5%+"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd("brightnessctl set 5%-"))

-- Lock screen
hl.bind("SUPER + ALT + L", hl.dsp.exec_cmd("hyprlock"))

-- Night light (warm screen for reading with lights off). Requires: hyprsunset
-- Toggle on/off; adjust temperature by editing NIGHT_LIGHT_TEMP in the script.
hl.bind("SUPER + ALT + N", hl.dsp.exec_cmd("~/.config/hypr/scripts/night-light.sh toggle"))

-- SCREEN SHOT
hl.bind("SUPER + SHIFT + S", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh region"))
hl.bind("PRINT", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh full"))
hl.bind("SUPER + PRINT", hl.dsp.exec_cmd("~/.config/hypr/scripts/screenshot.sh window"))

-- Clipboard history (cliphist.service records selections in the background).
hl.bind("SUPER + V", hl.dsp.exec_cmd("~/.config/rofi/scripts/clipboard.sh"))

-- Anya Forger rofi helpers
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("~/.config/rofi/scripts/brain-capture.sh"))
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd("rofi -show web"))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd("rofi -show calc"))
hl.bind(mainMod .. " + SHIFT + SLASH", hl.dsp.exec_cmd("~/.config/rofi/scripts/show-keybindings.sh"))

-- Anya Forger Headquarters panel
hl.bind("SUPER + SHIFT + SPACE", hl.dsp.exec_cmd("~/.config/waybar/quick-settings.sh"))

-- HyprMod GUI overrides (monitor mode, animation tweaks, etc.) — loaded last
-- so its settings win over defaults but don't clobber rice-critical values.
dofile(os.getenv("HOME") .. "/.config/hypr/hyprland-gui.lua")

-- ===========================================================================
-- GAMING PERFORMANCE (added by gaming-optimize) — safe & reversible.
-- To revert: delete this block, or restore
-- ~/.local/share/gaming-optimize/hyprland.lua.orig
-- ===========================================================================
hl.config({
	debug = {
		-- Only repaint on damage. Lower desktop/idle power, no effect in-game.
		-- (Moved from misc:vfr to debug:vfr in newer Hyprland.)
		-- Render on demand while idle instead of continuously repainting at 144 Hz.
		vfr = true,
	},
	misc = {
		-- Adaptive sync (VRR) for fullscreen games only, so the desktop
		-- never flickers and the game gets tear-free, low-latency motion.
		vrr = 2,
	},
})

-- Optional: absolute-lowest input latency by allowing tearing in fullscreen
-- games. Uncomment ONLY if you prefer latency over a perfect image.
-- hl.config({ general = { allow_tearing = true } })
-- hl.window_rule({ match = { fullscreen = true }, immediate = true })
-- ===========================================================================

-- tbtw optional shortcuts (Super+Alt+R to start, Super+Alt+Shift+R to pause/resume)
hl.bind("SUPER + ALT + R", hl.dsp.exec_cmd("~/.config/waybar/scripts/tbtw-click.sh start"))
hl.bind("SUPER + ALT + SHIFT + R", hl.dsp.exec_cmd("tbtw toggle"))
hl.bind("SUPER + ALT + X", hl.dsp.exec_cmd("tbtw stop"))
hl.bind("SUPER + ALT + I", hl.dsp.exec_cmd("notify-send 'tbtw' \"$(tbtw status)\""))
