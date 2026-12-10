-- Docs: https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- Rule names must be unique: rules sharing a name merge into one.

local window_opacity = 0.7

-- Ignore client maximize requests (kitty) so new windows tile; Super+F still works.
hl.window_rule({
    name = "no-client-maximize",
    match = { class = ".*" },
    suppress_event = "maximize",
})

-- Layer rules
hl.layer_rule({
    match = { namespace = "rofi" },
    blur = true,
    ignore_alpha = 0.15,
})
-- The wallpaper clock's glass pane (quickshell/Desk.qml): only the pane is
-- opaque enough to blur, so the rest of that full-screen layer stays clear.
hl.layer_rule({
    match = { namespace = "quickshell-desk" },
    blur = true,
    ignore_alpha = 0.3,
})
-- Sticky notes on the wallpaper (quickshell/Notes.qml), frosted the same way.
hl.layer_rule({
    match = { namespace = "quickshell-notes" },
    blur = true,
    ignore_alpha = 0.3,
})
-- athena's briefing on the wallpaper (quickshell/Briefing.qml), the same.
hl.layer_rule({
    match = { namespace = "quickshell-briefing" },
    blur = true,
    ignore_alpha = 0.3,
})

-- Opacity for regular apps
hl.window_rule({
    name = "opacity-apps",
    match = {
        class = "^(kitty|herdr-app|xed|thunar|discord|codium|GeForceNOW|md.obsidian.Obsidian|Spotify|org.pulseaudio.pavucontrol|com.github.johnfactotum.Foliate)$",
    },
    opacity = window_opacity .. " override " .. window_opacity .. " override 1.0 override",
})

-- Float rules
hl.window_rule({
    name = "float-pavucontrol",
    match = { class = "^(pavucontrol)$" },
    float = true,
})

hl.window_rule({
    name = "float-nm-connection-editor",
    match = { class = "^(nm-connection-editor)$" },
    float = true,
})

hl.window_rule({
    name = "float-blueman-manager",
    match = { class = "^(blueman-manager)$" },
    float = true,
})

hl.window_rule({
    name = "float-open-file",
    match = { title = "^(Open File)$" },
    float = true,
})

hl.window_rule({
    name = "float-save-file",
    match = { title = "^(Save File)$" },
    float = true,
})
-- The game sizes itself for XWayland's primary screen (the laptop's); on the
-- external screen, or tiled at another size, its clicks miss.
hl.window_rule({
    name = "oxygen-not-included",
    match = { class = "^(OxygenNotIncluded)$" },
    monitor = "eDP-1",
    fullscreen = true,
})
