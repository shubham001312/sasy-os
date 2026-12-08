-- Sasy layer on top of end-4 (illogical-impulse). Loaded after end-4's own settings, so these win.

-- Screen: always the highest refresh rate the panel offers (144 Hz on the TUF A15), not "preferred",
-- which some laptops report as 60 Hz.
hl.monitor({ output = "", mode = "highrr", position = "auto", scale = 1, vrr = 2 })

hl.config({
    -- The pointer stays where you put it: focusing a window never moves the mouse.
    cursor = { no_warps = true, persistent_warps = false },
    -- Liquid glass: a softer, deeper, brighter frost behind the bar, dock and panels.
    decoration = {
        blur = {
            size = 14, passes = 4, brightness = 1.05, contrast = 1.0, noise = 0.02,
            vibrancy = 0.35, vibrancy_darkness = 0.3, popups = true, popups_ignorealpha = 0.2,
        },
    },
})

-- Minimise / fullscreen / close on every window (hyprbars plugin; run `sasy-setup-bars` once).
-- Without the plugin this part does nothing.
local ok = pcall(function() return hl.plugin.hyprbars.add_button end)
if ok and hl.plugin.hyprbars then
    hl.config({
        plugin = {
            hyprbars = {
                enabled                    = true,
                bar_height                 = 28,
                bar_color                  = "rgba(1c1b1fe6)",
                bar_blur                   = true,
                bar_title_enabled          = true,
                bar_text_size              = 10,
                bar_text_align             = "center",
                bar_buttons_alignment      = "right",
                bar_part_of_window         = true,
                bar_precedence_over_border = true,
                bar_padding                = 12,
                bar_button_padding         = 9,
                icon_on_hover              = true,
                inactive_button_color      = "rgba(ffffff14)",
                on_double_click            = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
                col = { text = "rgba(ffffffb3)" },
            },
        },
    })
    local dot, ink = "rgba(ffffff2e)", "rgb(ffffff)"
    hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰖭",
        action = [[hyprctl dispatch 'hl.dsp.window.close()']] })
    hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰊓",
        action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })']] })
    hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰖰",
        action = [[hyprctl dispatch 'hl.dsp.window.move({ workspace = "special:min", follow = false })']] })
end
