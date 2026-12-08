-- Blur and animation for the bar, launcher and notifications, plus a few window rules.
hl.layer_rule({ name = "bar-glass",      match = { namespace = "waybar" },        blur = true, ignore_alpha = 0.1 })
hl.layer_rule({ name = "launcher-glass", match = { namespace = "wofi" },          blur = true, ignore_alpha = 0.1, dim_around = true, animation = "popin 85%" })
hl.layer_rule({ name = "panel-glass",    match = { namespace = "sasy-panel" },    blur = true, ignore_alpha = 0.1, animation = "fade" })
hl.layer_rule({ name = "keys-glass",     match = { namespace = "sasy-keys" },     blur = true, ignore_alpha = 0.1, dim_around = true, animation = "popin 92%" })
hl.layer_rule({ name = "dock-glass",     match = { namespace = "sasy-dock" },     blur = true, ignore_alpha = 0.1, animation = "slide" })
hl.layer_rule({ name = "switch-glass",   match = { namespace = "sasy-switch" },   blur = true, ignore_alpha = 0.1, dim_around = true, animation = "popin 94%" })
hl.layer_rule({ name = "fullbar-glass",  match = { namespace = "sasy-fullbar" },  blur = true, ignore_alpha = 0.1, animation = "fade" })
hl.layer_rule({ name = "notch-glass",    match = { namespace = "sasy-notch" },    blur = true, ignore_alpha = 0.1 })
hl.layer_rule({ name = "notify-glass",   match = { namespace = "notifications" }, blur = true, ignore_alpha = 0.1, animation = "slide" })

hl.window_rule({
    name  = "suppress-maximize-events",
    match = { class = ".*" },
    suppress_event = "maximize",
})

hl.window_rule({
    name  = "float-volume-control",
    match = { class = ".*pavucontrol.*" },
    float = true,
})

-- Windows open floating at a comfortable size in the middle, like on a Mac, so the desktop stays usable.
-- Win + V puts a window back into the tiled layout (and out again).
hl.window_rule({
    name   = "float-by-default",
    match  = { class = ".*" },
    float  = true,
    size   = "monitor_w*0.62 monitor_h*0.72",
    center = true,
})
