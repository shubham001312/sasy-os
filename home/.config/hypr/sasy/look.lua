-- Look: liquid glass windows. Colours follow ~/.config/sasy/theme (dark or light).
local theme = "dark"
local ok, f = pcall(io.open, (os.getenv("HOME") or "") .. "/.config/sasy/theme", "r")
if ok and f then
    local s = f:read("l")
    f:close()
    if s and s:match("light") then theme = "light" end
end
local dark = theme == "dark"

hl.config({
    general = {
        gaps_in          = 6,
        gaps_out         = 14,
        border_size      = 1,
        resize_on_border = true,
        layout           = "dwindle",
        -- No coloured frame: one hairline the same for every window, just enough to separate glass from glass.
        col = {
            active_border   = dark and "rgba(ffffff24)" or "rgba(0000001a)",
            inactive_border = dark and "rgba(ffffff14)" or "rgba(00000010)",
        },
    },

    decoration = {
        rounding         = 18,
        rounding_power   = 3,
        -- Windows stay fully solid: a see-through window makes the GPU blur everything behind it.
        -- The window you are not using is dimmed a little instead, which costs nothing.
        active_opacity   = 1.0,
        inactive_opacity = 1.0,
        dim_inactive     = true,
        dim_strength     = 0.07,
        dim_special      = 0.3,

        shadow = {
            enabled      = true,
            range        = 24,
            render_power = 3,
            color        = dark and 0x73000000 or 0x40465a8c,
        },

        -- Liquid glass: a wide soft blur that keeps the colour of what is behind it (vibrancy),
        -- with a little grain so it reads as frosted glass, not as a grey smear.
        blur = {
            enabled           = true,
            size              = 8,
            passes            = 3,
            noise             = 0.018,
            contrast          = 0.95,
            brightness        = 0.9,
            vibrancy          = 0.32,
            vibrancy_darkness = 0.2,
            popups            = true,
            variant  = "kawase", -- fast blur. SUPER + SHIFT + G cycles heavier glass styles
        },

    },

    dwindle = {
        preserve_split = true,
    },

    misc = {
        force_default_wallpaper  = 0,
        disable_hyprland_logo    = true,
        disable_splash_rendering = true,
        focus_on_activate        = true,
    },

    ecosystem = {
        no_update_news  = true,
        no_donation_nag = true,
    },
})
