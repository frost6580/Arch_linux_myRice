-- Your own changes. Loaded after the defaults in hyprland/execs.lua; never overwritten.

-- Japanese input method
hl.on("hyprland.start", function()
    hl.exec_cmd("fcitx5 -d --replace")
end)

-- Bluetooth starts OFF at login (bluez powers it on by itself at boot). Turn it on from the phone when needed.
hl.on("hyprland.start", function()
    hl.exec_cmd("sleep 3 && bluetoothctl power off")
end)

-- Pause apps on workspaces that are out of sight (CPU 0, memory goes cold); resumed when shown.
-- Terminals, music/call apps and anything playing sound are never paused. See the script's header.
hl.on("hyprland.start", function()
    hl.exec_cmd("python3 ~/.config/hypr/scripts/ws-freeze.py")
end)
