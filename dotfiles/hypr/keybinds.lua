-- Docs: https://wiki.hypr.land/Configuring/Basics/Binds/
--       https://wiki.hypr.land/Configuring/Basics/Dispatchers/

local home = os.getenv("HOME")

-- Launchers
hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(terminal))
hl.bind(mainMod .. " + D", hl.dsp.exec_cmd(menu))
hl.bind(mainMod .. " + E", hl.dsp.exec_cmd(fileManager))
hl.bind(mainMod .. " + B", hl.dsp.exec_cmd(browser))
hl.bind(mainMod .. " + C", hl.dsp.exec_cmd(terminal .. " --class claude -e claude")) -- Claude Code in kitty

hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + L", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/lock.sh"))
hl.bind(mainMod .. " + SHIFT + L", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screen-timeout-menu.sh"))
hl.bind(mainMod .. " + P", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/screen-position-menu.sh"))
-- Power menu (quickshell/Power.qml)
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/power-menu.sh"))
hl.bind(mainMod .. " + W", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/wallpaper-menu.sh"))
hl.bind(mainMod .. " + T", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/theme-menu.sh"))
hl.bind(mainMod .. " + Tab", hl.dsp.exec_cmd("qs ipc call overview toggle")) -- Workspace overview
hl.bind(mainMod .. " + K", hl.dsp.exec_cmd("qs ipc call focus toggle")) -- Productivity dashboard
hl.bind(mainMod .. " + J", hl.dsp.exec_cmd("qs ipc call notes add")) -- Sticky note on the wallpaper
hl.bind(mainMod .. " + SHIFT + C", hl.dsp.exec_cmd("qs ipc call colors pick")) -- Colour picker
-- Window switcher (quickshell/Switcher.qml); letting go of Alt switches.
hl.bind("ALT + Tab", hl.dsp.exec_cmd("qs ipc call switcher next"))
hl.bind("ALT + SHIFT + Tab", hl.dsp.exec_cmd("qs ipc call switcher prev"))
hl.bind(mainMod .. " + R", hl.dsp.exec_cmd("qs ipc call search toggle")) -- Search: apps, files, hosts, Jellyfin, maths
hl.bind(mainMod .. " + SHIFT + K", hl.dsp.exec_cmd("qs ipc call focus timer")) -- Start/pause the focus timer

hl.bind(mainMod .. " + F", hl.dsp.window.fullscreen({ mode = 0 }))

hl.bind(mainMod .. " + O", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/opacity.sh"))

-- OBS scene switcher, mic mute (state in the bar, via hypr/scripts/obs-stream.mjs)
hl.bind(mainMod .. " + G", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/obs-scene-menu.sh"))
hl.bind(mainMod .. " + M", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/obs-stream.mjs mic"))
-- Stream cockpit (quickshell/Cockpit.qml); OBS has no browser docks on Wayland.
hl.bind(mainMod .. " + SHIFT + G", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/stream-cockpit.sh"))

-- Hide/show the bar (quickshell).
hl.bind(mainMod .. " + SHIFT + W", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/bar.sh toggle"))

-- Screenshots
-- The bar's studio (quickshell/Studio.qml); plain grim when the bar isn't running.
hl.bind("Print", hl.dsp.exec_cmd('qs ipc call studio toggle || grim -g "$(slurp)" ' .. home .. '/Pictures/$(date +%s).png'))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.exec_cmd('qs ipc call studio shot region || grim -g "$(slurp)" ' .. home .. '/Pictures/$(date +%s).png'))
hl.bind(mainMod .. " + Delete", hl.dsp.exec_cmd("qs ipc call studio shot screen || grim " .. home .. "/Pictures/$(date +%s).png"))
hl.bind(mainMod .. " + SHIFT + R", hl.dsp.exec_cmd("qs ipc call studio record region")) -- again to stop
hl.bind(mainMod .. " + X", hl.dsp.exec_cmd("pkill -x wayscriber || wayscriber --active")) -- Draw on screen; again to close

-- Clipboard
-- The bar's clipboard panel; the plain menu when the bar isn't running.
hl.bind(mainMod .. " + V", hl.dsp.exec_cmd("qs ipc call clipboard toggle || cliphist list | " .. home .. "/.config/quickshell/scripts/qmenu.sh -p Clipboard -display-columns 2 | cliphist decode | wl-copy"))

-- Keyboard layout
hl.bind(mainMod .. " + Z", hl.dsp.exec_cmd("hyprctl switchxkblayout current next"))

-- WiFi / audio / bluetooth controllers
hl.bind(mainMod .. " + N", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/wifi-menu.sh"))
hl.bind(mainMod .. " + SHIFT + N", hl.dsp.exec_cmd("nm-connection-editor"))
hl.bind(mainMod .. " + A", hl.dsp.exec_cmd("pavucontrol"))
hl.bind(mainMod .. " + SHIFT + B", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/bluetooth-menu.sh"))

-- Homelab
-- Ask athena's local model (quickshell/Ask.qml); Shift sends the selected text along.
hl.bind(mainMod .. " + I", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/ask-athena.sh"))
hl.bind(mainMod .. " + SHIFT + I", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/ask-athena.sh --selection"))
hl.bind(mainMod .. " + S", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/ssh-menu.sh"))
hl.bind(mainMod .. " + H", hl.dsp.exec_cmd(home .. "/.config/hypr/scripts/keybinds-menu.sh")) -- Keyboard shortcuts

-- Toggle window Center and rezise
hl.bind(mainMod .. " + Space", function()
    hl.dispatch(hl.dsp.window.float({ action = "toggle" }))

    local w = hl.get_active_window()
    if w ~= nil and w.floating then
        local mon = hl.get_active_monitor()
        if mon ~= nil then
            local target_w = math.floor(mon.width * 0.6)
            local target_h = math.floor(mon.height * 0.6)

            -- absolute resize (relative = false), not a delta
            hl.dispatch(hl.dsp.window.resize({ x = target_w, y = target_h, relative = false }))

            local mon_x = mon.x or 0
            local mon_y = mon.y or 0
            local target_x = mon_x + math.floor((mon.width - target_w) / 2)
            local target_y = mon_y + math.floor((mon.height - target_h) / 2)

            -- absolute move to the centered position
            hl.dispatch(hl.dsp.window.move({ x = target_x, y = target_y, relative = false }))
        end
    end
end)

hl.bind(mainMod .. " + SHIFT + E", hl.dsp.exit())

-- Focus with the arrow keys
hl.bind(mainMod .. " + left", hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. " + down", hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. " + up", hl.dsp.focus({ direction = "up" }))
hl.bind(mainMod .. " + right", hl.dsp.focus({ direction = "right" }))

-- Move active window within the layout
hl.bind(mainMod .. " + SHIFT + left", hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT + down", hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT + up", hl.dsp.window.move({ direction = "up" }))
hl.bind(mainMod .. " + SHIFT + right", hl.dsp.window.move({ direction = "right" }))

-- Resize active window by pixel delta, repeating while held.
-- TODO: x/y param names unconfirmed; check with hyprctl eval.
hl.bind(mainMod .. " + CTRL + left", hl.dsp.window.resize({ x = -40, y = 0 }), { repeating = true })
hl.bind(mainMod .. " + CTRL + right", hl.dsp.window.resize({ x = 40, y = 0 }), { repeating = true })
hl.bind(mainMod .. " + CTRL + up", hl.dsp.window.resize({ x = 0, y = -40 }), { repeating = true })
hl.bind(mainMod .. " + CTRL + down", hl.dsp.window.resize({ x = 0, y = 40 }), { repeating = true })

-- Workspaces 1-10 (+SHIFT to move). Bound by keycode (10-19, the number
-- row) because on AZERTY those keys don't produce "1".."0" without Shift.
for i = 1, 10 do
    local code = "code:" .. (9 + i) -- 1 -> code:10 ... 10 (key 0) -> code:19
    hl.bind(mainMod .. " + " .. code, hl.dsp.focus({ workspace = i }))
    hl.bind(mainMod .. " + SHIFT + " .. code, hl.dsp.window.move({ workspace = i }))
end

-- Mouse move/resize
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Media keys. The bar's OSD (quickshell/Osd.qml) shows volume and mute by
-- itself; brightness goes through quickshell/scripts/osd.sh to show it.
hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+"), { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"), { locked = true, repeating = true })
hl.bind("XF86AudioMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"), { locked = true })
hl.bind("XF86AudioMicMute", hl.dsp.exec_cmd("wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle"), { locked = true })

hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/osd.sh brightness 5%+"), { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(home .. "/.config/quickshell/scripts/osd.sh brightness 5%-"), { locked = true, repeating = true })

hl.bind("XF86AudioPlay", hl.dsp.exec_cmd("playerctl play-pause"), { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd("playerctl next"), { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd("playerctl previous"), { locked = true })