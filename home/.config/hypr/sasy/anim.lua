-- Animations. Short and springy: things should feel like they answer the key press, not perform.
-- speed is in tenths of a second (beziers only). Springs settle on their own.
hl.config({ animations = { enabled = true } })

hl.curve("glide",  { type = "bezier", points = { {0.22, 1}, {0.36, 1} } })   -- fast start, soft stop
hl.curve("linear", { type = "bezier", points = { {0, 0},    {1, 1}    } })
hl.curve("quick",  { type = "spring", mass = 1, stiffness = 300, damping = 28 }) -- tiny overshoot
hl.curve("soft",   { type = "spring", mass = 1, stiffness = 180, damping = 24 }) -- no visible bounce

hl.animation({ leaf = "global",           enabled = true, speed = 4,   bezier = "glide" })
hl.animation({ leaf = "windows",          enabled = true, speed = 4,   spring = "quick" })
hl.animation({ leaf = "windowsIn",        enabled = true, speed = 4,   spring = "quick", style = "popin 90%" })
hl.animation({ leaf = "windowsOut",       enabled = true, speed = 1.6, bezier = "glide", style = "popin 94%" })
hl.animation({ leaf = "windowsMove",      enabled = true, speed = 4,   spring = "quick" })
hl.animation({ leaf = "fade",             enabled = true, speed = 2,   bezier = "glide" })
hl.animation({ leaf = "border",           enabled = true, speed = 3,   bezier = "glide" })
hl.animation({ leaf = "layers",           enabled = true, speed = 3,   spring = "quick", style = "slide" })
hl.animation({ leaf = "layersOut",        enabled = true, speed = 1.5, bezier = "glide", style = "fade" })
hl.animation({ leaf = "workspaces",       enabled = true, speed = 4,   spring = "soft",  style = "slide" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4,   spring = "soft",  style = "slidevert" })
hl.animation({ leaf = "zoomFactor",       enabled = true, speed = 5,   bezier = "glide" })
