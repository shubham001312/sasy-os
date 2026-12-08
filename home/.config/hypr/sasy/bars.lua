-- A slim title bar on every window with minimise, fullscreen and close (needs the hyprbars plugin:
-- run `sasy-setup-bars` once). Without the plugin this file does nothing.
local ok_plugin = pcall(function() return hl.plugin.hyprbars.add_button end)
if not ok_plugin or not hl.plugin.hyprbars then return end

local theme = "dark"
local f = io.open((os.getenv("HOME") or "") .. "/.config/sasy/theme", "r")
if f then
    if (f:read("l") or ""):match("light") then theme = "light" end
    f:close()
end
local dark = theme == "dark"

hl.config({
    plugin = {
        hyprbars = {
            enabled                    = true,
            bar_height                 = 30,
            bar_color                  = dark and "rgba(15171ff2)" or "rgba(f6f6f8f2)",
            bar_blur                   = true,
            bar_title_enabled          = true,
            bar_text_font              = "Inter",
            bar_text_size              = 10,
            bar_text_weight            = "medium",
            bar_text_align             = "center",
            bar_buttons_alignment      = "right",
            bar_part_of_window         = true,
            bar_precedence_over_border = true,
            bar_padding                = 12,
            bar_button_padding         = 9,
            icon_on_hover              = true,
            inactive_button_color      = dark and "rgba(ffffff14)" or "rgba(0000000f)",
            on_double_click            = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" })']],
            col = { text = dark and "rgba(ffffffb3)" or "rgba(1a1c24b3)" },
        },
    },
})

-- Buttons are added right to left: close, fullscreen, minimise. Neutral grey dots; the symbol shows
-- when you point at one. No traffic-light colours.
local dot  = dark and "rgba(ffffff2e)" or "rgba(0000001f)"
local ink  = dark and "rgb(ffffff)" or "rgb(1a1c24)"
hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰖭",
    action = [[hyprctl dispatch 'hl.dsp.window.close()']] })
hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰊓",
    action = [[hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" })']] })
hl.plugin.hyprbars.add_button({ bg_color = dot, fg_color = ink, size = 14, icon = "󰖰",
    action = [[hyprctl dispatch 'hl.dsp.window.move({ workspace = "special:min", follow = false })']] })
