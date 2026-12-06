-- Screens: the laptop plus an external screen (the Dell or the LG ultrawide),
-- left of the laptop by default. Workspaces 1-5 belong to the
-- laptop, 6-10 to the external screen.

local function read(path)
    local f = io.open(path)
    if not f then return nil end
    local v = f:read("l")
    f:close()
    return v
end

-- Width/scale must be a whole number, or Hyprland rejects the scale.
local hostname = read("/etc/hostname")
local laptop, laptopScale, externals = "eDP-1", 1.25, { "HDMI-A-1" }
if hostname == "janus" then
    -- Each Framework USB-C port gives the screen a different DP-n name.
    laptop, laptopScale = "eDP-2", 1.6
    externals = { "DP-1", "DP-2", "DP-3", "DP-4", "HDMI-A-1" }
end

-- The connected external screen, or the first candidate when none is (or at
-- startup, before outputs are known).
local function connectedExternal()
    local ok, monitors = pcall(hl.get_monitors)
    if ok and monitors then
        for _, m in ipairs(monitors) do
            for _, name in ipairs(externals) do
                if m.name == name then return name end
            end
        end
    end
    return externals[1]
end
local external = connectedExternal()

-- Set by scripts/screen-position-menu.sh (Super + P).
local positions = { left = "auto-left", right = "auto-right", above = "auto-up", below = "auto-down" }
local stateDir = os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")
local externalPosition = positions[read(stateDir .. "/hypr/external-position") or ""] or positions.left

-- Plain "auto" puts a reconnecting screen after the others and flips the
-- order; "auto-<side>" keeps the external screen on its side of the laptop
-- whatever its size.
hl.monitor({ output = laptop, mode = "preferred", position = "0x0", scale = laptopScale })
for _, name in ipairs(externals) do
    hl.monitor({ output = name, mode = "preferred", position = externalPosition, scale = 1 })
end
-- janus-vm. Wildcard outputs are ignored by the Lua API, and without a
-- rule Hyprland picks scale 2 here.
hl.monitor({ output = "Virtual-1", mode = "preferred", position = "auto", scale = 1 })

local function home(ws)
    return ws <= 5 and laptop or external
end

-- A rule only places a workspace when it is created; a missing screen's
-- workspaces open on the screen in use.
for ws = 1, 10 do
    hl.workspace_rule({ workspace = tostring(ws), monitor = home(ws), default = (ws == 1 or ws == 6) })
end

-- When a screen comes back, Hyprland leaves its workspaces where they went,
-- and hyprpaper doesn't paint the new output.
hl.on("monitor.added", function()
    external = connectedExternal()
    local present = {}
    for _, m in ipairs(hl.get_monitors()) do
        present[m.name] = true
    end
    for _, w in ipairs(hl.get_workspaces()) do
        local target = w.id >= 1 and w.id <= 10 and home(w.id)
        if target and present[target] and w.monitor and w.monitor.name ~= target then
            hl.dispatch(hl.dsp.workspace.move({ workspace = w.id, monitor = target }))
        end
    end
    hl.exec_cmd(os.getenv("HOME") .. "/.config/hypr/scripts/wallpaper-apply.sh")
end)
