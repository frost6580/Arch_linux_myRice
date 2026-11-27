-- Your own changes. Loaded after the defaults in hyprland/env.lua; never overwritten.

-- Japanese input (fcitx5 + Mozc). GTK uses Wayland text-input-v3 directly, so GTK_IM_MODULE is left unset.
hl.env("XMODIFIERS", "@im=fcitx")
hl.env("QT_IM_MODULE", "fcitx")
hl.env("QT_IM_MODULES", "wayland;fcitx;ibus")
hl.env("SDL_IM_MODULE", "fcitx")
