-- Your own changes. Loaded after the defaults in hyprland/rules.lua; never overwritten.

-- Every window except terminals: 0.9 opacity (active / inactive).
hl.window_rule({ name = "crystal-all-glass", match = { class = ".*" }, opacity = "0.9 0.9" })
-- Terminals keep their own background_opacity: keep Hyprland from stacking more on top.
hl.window_rule({ name = "crystal-kitty-own", match = { class = "^(kitty|foot|Alacritty|alacritty|org.wezfurlong.wezterm|com.mitchellh.ghostty|org.kde.konsole|xterm)$" }, opacity = "1.0 1.0" })

-- Glass bar: frost the wallpaper behind the shell's translucent pills (bar, dock).
hl.layer_rule({ match = { namespace = "^(quickshell|sekaipop-dock)$" }, blur = true, ignore_alpha = 0.15 })

-- Crystal glass phone (quick.glass): frost the desktop behind the phone's see-through screen.
hl.layer_rule({ match = { namespace = "^sekaipop-quickpanel$" }, blur = true, ignore_alpha = 0.2 })
