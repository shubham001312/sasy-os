-- Sasy desktop: main Hyprland config. Each part lives in ~/.config/hypr/sasy/
hl.monitor({ output = "", mode = "preferred", position = "auto", scale = 1, vrr = 2 })

hl.env("XCURSOR_SIZE", "24")
hl.env("HYPRCURSOR_SIZE", "24")

require("sasy/look")       -- glass, colours, shadows (follows light/dark theme)
require("sasy/anim")       -- animation curves and springs
require("sasy/input")      -- keyboard, touchpad, gestures
require("sasy/binds")      -- window and workspace shortcuts
require("sasy/fnkeys")     -- Fn row: volume, brightness, keyboard light, performance
require("sasy/rules")      -- blur and animation rules for bar, launcher, notifications
require("sasy/bars")       -- title bar with buttons on every window (hyprbars plugin)
require("sasy/autostart")  -- programs started with Hyprland
