-- Window and workspace shortcuts. SUPER is the Windows key.
local mod = "SUPER"
local bin = (os.getenv("HOME") or "") .. "/.local/bin/"

-- Apps
hl.bind(mod .. " + Q",      hl.dsp.exec_cmd("kitty"))
hl.bind(mod .. " + Return", hl.dsp.exec_cmd("kitty"))
hl.bind(mod .. " + E",      hl.dsp.exec_cmd("thunar"))
hl.bind(mod .. " + B",      hl.dsp.exec_cmd("chromium"))
hl.bind(mod .. " + S",      hl.dsp.exec_cmd("gnome-software"))
hl.bind(mod .. " + Space",  hl.dsp.exec_cmd("pkill wofi || wofi --show drun"))
hl.bind(mod .. " + R",      hl.dsp.exec_cmd("pkill wofi || wofi --show drun"))
-- Tap the Windows key on its own to search apps
hl.bind("Super_L", hl.dsp.exec_cmd("pkill wofi || wofi --show drun"), { release = true })
hl.bind(mod .. " + A",      hl.dsp.exec_cmd(bin .. "sasy-panel"))

-- Window: close, fullscreen, maximise, float, pin, centre, split direction
hl.bind(mod .. " + C",         hl.dsp.window.close())
hl.bind(mod .. " + W",         hl.dsp.window.close())
hl.bind(mod .. " + F",         hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mod .. " + SHIFT + F", hl.dsp.window.fullscreen({ mode = "maximized" }))
hl.bind(mod .. " + V",         hl.dsp.window.float({ action = "toggle" }))
hl.bind(mod .. " + P",         hl.dsp.window.pin())
hl.bind(mod .. " + O",         hl.dsp.window.center())
hl.bind(mod .. " + J",         hl.dsp.layout("togglesplit"))
-- Minimise: the window goes to a hidden shelf. SUPER + SHIFT + N shows the shelf
hl.bind(mod .. " + N",         hl.dsp.window.move({ workspace = "special:min", follow = false }))
hl.bind(mod .. " + SHIFT + N", hl.dsp.workspace.toggle_special("min"))

-- Focus, move and resize with the arrow keys
for _, d in ipairs({ "left", "right", "up", "down" }) do
    hl.bind(mod .. " + " .. d,         hl.dsp.focus({ direction = d }))
    hl.bind(mod .. " + SHIFT + " .. d, hl.dsp.window.move({ direction = d }))
end
hl.bind(mod .. " + CTRL + right", hl.dsp.window.resize({ x = 40,  y = 0,   relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + left",  hl.dsp.window.resize({ x = -40, y = 0,   relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + down",  hl.dsp.window.resize({ x = 0,   y = 40,  relative = true }), { repeating = true })
hl.bind(mod .. " + CTRL + up",    hl.dsp.window.resize({ x = 0,   y = -40, relative = true }), { repeating = true })

-- Move and resize with the mouse: hold SUPER, drag with left or right button
hl.bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- Switch windows
hl.bind("ALT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
hl.bind("ALT + SHIFT + Tab", function()
    hl.dispatch(hl.dsp.window.cycle_next({ next = false }))
    hl.dispatch(hl.dsp.window.alter_zorder({ mode = "top" }))
end)
hl.bind(mod .. " + Tab", hl.dsp.exec_cmd(bin .. "sasy-windows"))

-- Tabs: group windows into one tabbed window
hl.bind(mod .. " + G",               hl.dsp.group.toggle())
hl.bind(mod .. " + bracketright",    hl.dsp.group.next())
hl.bind(mod .. " + bracketleft",     hl.dsp.group.prev())

-- Workspaces: SUPER + number switches, SUPER + SHIFT + number moves the window
for i = 1, 10 do
    local key = i % 10
    hl.bind(mod .. " + " .. key,         hl.dsp.focus({ workspace = i }))
    hl.bind(mod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end
hl.bind(mod .. " + Next",       hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + Prior",      hl.dsp.focus({ workspace = "e-1" }))
hl.bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Scratchpad: a hidden workspace you can pop up anywhere
hl.bind(mod .. " + grave",         hl.dsp.workspace.toggle_special("magic"))
hl.bind(mod .. " + SHIFT + grave", hl.dsp.window.move({ workspace = "special:magic" }))

-- Resize mode: SUPER + ALT + R, then arrows, Escape to leave
hl.bind(mod .. " + ALT + R", hl.dsp.submap("resize"))
hl.define_submap("resize", function()
    hl.bind("right",  hl.dsp.window.resize({ x = 30,  y = 0,   relative = true }), { repeating = true })
    hl.bind("left",   hl.dsp.window.resize({ x = -30, y = 0,   relative = true }), { repeating = true })
    hl.bind("down",   hl.dsp.window.resize({ x = 0,   y = 30,  relative = true }), { repeating = true })
    hl.bind("up",     hl.dsp.window.resize({ x = 0,   y = -30, relative = true }), { repeating = true })
    hl.bind("Escape", hl.dsp.submap("reset"))
    hl.bind("Return", hl.dsp.submap("reset"))
end)

-- Desktop: theme, glass style, screenshots, lock, power, help
hl.bind(mod .. " + T",         hl.dsp.exec_cmd(bin .. "sasy-theme toggle"))
hl.bind(mod .. " + L",         hl.dsp.exec_cmd("hyprlock"))
hl.bind(mod .. " + Escape",    hl.dsp.exec_cmd(bin .. "sasy-power"))
hl.bind(mod .. " + slash",     hl.dsp.exec_cmd(bin .. "sasy-keys"))
hl.bind(mod .. " + F1",        hl.dsp.exec_cmd(bin .. "sasy-keys"))
-- Key tester: SUPER + SHIFT + / shows what every key you press sends. All shortcuts are off while it is open.
hl.bind(mod .. " + SHIFT + slash", hl.dsp.exec_cmd(bin .. "sasy-keys test"))
hl.define_submap("keytest", function()
    hl.bind("SUPER + Escape", hl.dsp.exec_cmd(bin .. "sasy-keys close"))
end)
hl.bind("Print",               hl.dsp.exec_cmd(bin .. "sasy-shot full"))
hl.bind(mod .. " + SHIFT + S", hl.dsp.exec_cmd(bin .. "sasy-shot region"))
hl.bind(mod .. " + M",         hl.dsp.exec_cmd("command -v hyprshutdown >/dev/null 2>&1 && hyprshutdown || hyprctl dispatch 'hl.dsp.exit()'"))

local variants = { "kawase", "acrylic", "frost", "haze", "prism" }
local current = 1
hl.bind(mod .. " + SHIFT + G", function()
    current = current % #variants + 1
    hl.config({ ["decoration.blur.variant"] = variants[current] })
    hl.notification.create({ text = "Glass style: " .. variants[current], timeout = 1500, icon = "ok" })
end)
