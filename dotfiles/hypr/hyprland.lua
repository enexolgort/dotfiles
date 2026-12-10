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

-- Springs settle by physics, so a window opening or moving keeps the speed it
-- was given instead of easing to a stop on a fixed curve.
hl.curve("easeOutQuint", { type = "bezier", points = { {0.23, 1},  {0.32, 1} } })
hl.curve("almostLinear", { type = "bezier", points = { {0.5, 0.5}, {0.75, 1} } })
hl.curve("quick",        { type = "bezier", points = { {0.15, 0},  {0.1, 1} } })
hl.curve("linear",       { type = "bezier", points = { {0, 0},     {1, 1} } })
hl.curve("smooth",       { type = "spring", mass = 1, stiffness = 71.2633, dampening = 15.8273644 })
hl.curve("snappy",       { type = "spring", mass = 1, stiffness = 150, dampening = 18 }) -- slight overshoot

-- Quickshell's layers (bar, menus, OSD) animate themselves in QML, so the
-- layer leaves stay a plain short fade.
hl.animation({ leaf = "global",           enabled = true, speed = 10,  bezier = "default" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4,   spring = "snappy",      style = "popin 85%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 1.5, bezier = "linear",      style = "popin 85%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4.5, spring = "smooth" })
hl.animation({ leaf = "fadeIn",           enabled = true, speed = 1.7, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",          enabled = true, speed = 1.5, bezier = "almostLinear" })
hl.animation({ leaf = "fade",             enabled = true, speed = 3,   bezier = "quick" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3.8, bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4.5, spring = "smooth",      style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4,   spring = "smooth",      style = "slidefadevert 20%" })
hl.animation({ leaf = "zoomFactor",       enabled = true, speed = 7,   bezier = "quick" })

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
