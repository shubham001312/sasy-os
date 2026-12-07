-- Fn row and laptop keys. Each one calls ~/.local/bin/sasy-fn, which also shows a small pop-up.
-- To see what a key sends, run `wev` in a terminal and press it.
local fn = (os.getenv("HOME") or "") .. "/.local/bin/sasy-fn "
local held = { locked = true, repeating = true }
local once = { locked = true }

hl.bind("XF86AudioRaiseVolume",  hl.dsp.exec_cmd(fn .. "vol-up"),     held)
hl.bind("XF86AudioLowerVolume",  hl.dsp.exec_cmd(fn .. "vol-down"),   held)
hl.bind("XF86AudioMute",         hl.dsp.exec_cmd(fn .. "vol-mute"),   once)
hl.bind("XF86AudioMicMute",      hl.dsp.exec_cmd(fn .. "mic-mute"),   once)
hl.bind("XF86MonBrightnessUp",   hl.dsp.exec_cmd(fn .. "bright-up"),  held)
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(fn .. "bright-down"), held)
hl.bind("XF86KbdBrightnessUp",   hl.dsp.exec_cmd(fn .. "kbd-up"),     once)
hl.bind("XF86KbdBrightnessDown", hl.dsp.exec_cmd(fn .. "kbd-down"),   once)
hl.bind("XF86Launch4",           hl.dsp.exec_cmd(fn .. "perf"),       once) -- Fn + F5 fan / performance
hl.bind("XF86Launch3",           hl.dsp.exec_cmd(fn .. "kbd-cycle"),  once) -- Aura key
hl.bind("XF86TouchpadToggle",    hl.dsp.exec_cmd(fn .. "touchpad"),   once)

-- Keys that are the same on every ASUS laptop
hl.bind("XF86SelectiveScreenshot", hl.dsp.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/sasy-shot region"), once) -- Fn + F6 snip
hl.bind("XF86RFKill",              hl.dsp.exec_cmd(fn .. "airplane-key"), once) -- Fn + F12: Linux flips the radios, this shows the result
hl.bind("XF86Launch1",             hl.dsp.exec_cmd((os.getenv("HOME") or "") .. "/.local/bin/sasy-panel"), once)
hl.bind("XF86Calculator",          hl.dsp.exec_cmd("gnome-calculator"), once)

-- The same actions without Fn, in case a key is not passed through
hl.bind("SUPER + F5",  hl.dsp.exec_cmd(fn .. "perf"))
hl.bind("SUPER + F4",  hl.dsp.exec_cmd(fn .. "kbd-cycle"))

hl.bind("XF86AudioPlay",  hl.dsp.exec_cmd("playerctl play-pause"), once)
hl.bind("XF86AudioPause", hl.dsp.exec_cmd("playerctl play-pause"), once)
hl.bind("XF86AudioNext",  hl.dsp.exec_cmd("playerctl next"),       once)
hl.bind("XF86AudioPrev",  hl.dsp.exec_cmd("playerctl previous"),   once)
