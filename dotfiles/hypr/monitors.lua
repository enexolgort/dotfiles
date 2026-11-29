-- Screens: the laptop on the left, an external screen (the Dell or the LG
-- ultrawide, both on HDMI-A-1) to its right. Workspaces 1-5 belong to the
-- laptop, 6-10 to the external screen.

local laptop = "eDP-1"
local external = "HDMI-A-1"

local function read(path)
    local f = io.open(path)
    if not f then return nil end
    local v = f:read("l")
    f:close()
    return v
end

-- Width/scale must be a whole number, or Hyprland rejects the scale.
local hostname = read("/etc/hostname")
local laptopWidth, laptopScale = 1920, 1.25
if hostname == "janus" then
    laptopWidth, laptopScale = 2560, 1.6
end

-- Fixed positions: with "auto", a screen that reconnects lands after the
-- others and the order flips. The external screen starts at the laptop's
-- logical width.
hl.monitor({ output = laptop, mode = "preferred", position = "0x0", scale = laptopScale })
hl.monitor({ output = external, mode = "preferred", position = math.floor(laptopWidth / laptopScale) .. "x0", scale = 1 })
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
