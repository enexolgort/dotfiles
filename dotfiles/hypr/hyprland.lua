-- Docs: https://wiki.hypr.land/Configuring/Start/

require("monitors")
---- MY PROGRAMS ----

mainMod    = "SUPER"
terminal   = "kitty"
menu       = "qs ipc call menu apps || rofi -show drun" -- quickshell/Menu.qml
fileManager = "thunar"
browser    = "brave"


---- AUTOSTART ----

-- hl.exec_cmd() runs immediately, so autostart goes in hyprland.start.

hl.on("hyprland.start", function()
    hl.exec_cmd("~/.config/hypr/scripts/bar.sh start") -- quickshell
    -- Kept for its pairing agent; its tray icon is off (home-desktop.nix).
    hl.exec_cmd("blueman-applet")
    hl.exec_cmd("solaar --window=hide")
    hl.exec_cmd("wl-paste --type text --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd("hypridle")
    hl.exec_cmd("~/.config/hypr/scripts/obs-stream.mjs daemon")

    hl.exec_cmd("~/.config/hypr/scripts/wallpaper.sh")
end)

---- ENVIRONMENT VARIABLES ----

-- Posy only ships 32/48/64/96/128 px; other sizes get blurry.
hl.env("XCURSOR_THEME", "Posy_Cursor")
hl.env("XCURSOR_SIZE", "32")
hl.env("QT_QPA_PLATFORM", "wayland")
hl.env("MOZ_ENABLE_WAYLAND", "1")

---- INPUT ----

hl.config({
    input = {
        kb_layout = "fr,us,latam",
        follow_mouse = 1,
        sensitivity = 0.5,
        touchpad = {
            natural_scroll = false,
            tap_to_click = true,
        },
    },
})

hl.gesture({
    fingers = 4,
    direction = "horizontal",
    action = "workspace",
})

---- LOOK AND FEEL ----

hl.config({
    general = {
        gaps_in = 3,
        gaps_out = 5,
        border_size = 0,
        resize_on_border = true,
        allow_tearing = false,
        layout = "dwindle",
    },
    decoration = {
        rounding = 8,
        blur = {
            enabled = true,
            size = 5,
            passes = 1,
            vibrancy = 0.2,
        },
        shadow = {
            enabled = true,
            range = 12,
            render_power = 3,
        },
    },
    animations = {
        enabled = true,
    },
})

hl.curve("easeOut", { type = "bezier", points = { {0.05, 0.9}, {0.1, 1.0} } })

hl.animation({ leaf = "windows",    enabled = true, speed = 5, bezier = "easeOut" })
hl.animation({ leaf = "windowsOut", enabled = true, speed = 5, bezier = "easeOut" })
hl.animation({ leaf = "border",     enabled = true, speed = 5, bezier = "default" })
hl.animation({ leaf = "fade",       enabled = true, speed = 4, bezier = "default" })
hl.animation({ leaf = "workspaces", enabled = true, speed = 5, bezier = "default" })

-- LAYOUT
hl.config({
    dwindle = { preserve_split = true },
})
hl.config({
    master = { new_status = "master" },
})

-- MISC
hl.config({
    misc = {
        disable_hyprland_logo = true,
        disable_splash_rendering = true,
        -- If the lock screen (quickshell/Lock.qml) crashes, the session stays
        -- locked; this lets a restarted bar or hyprlock take the lock back.
        allow_session_lock_restore = true,
    },
})

---- SPLIT-OUT FILES ----

require("keybinds")
require("rules")
