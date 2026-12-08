-- Sasy rules on top of end-4. (Windows open the normal end-4 way: full size, tiled.)

-- Liquid glass: end-4 only blurs shell parts that are at least 79% solid. Sasy makes them see-through
-- (layer/ii/sasy.json), so blur them down to 15%.
hl.layer_rule({ match = { namespace = "quickshell:.*" }, ignore_alpha = 0.15 })
-- Keep end-4's exceptions (wallpaper layer unblurred, tooltips and media pop-up drawn as they are).
hl.layer_rule({ match = { namespace = "quickshell:background" }, blur = false })
hl.layer_rule({ match = { namespace = "quickshell:popup" }, ignore_alpha = 1 })
hl.layer_rule({ match = { namespace = "quickshell:mediaControls" }, ignore_alpha = 1 })
hl.layer_rule({ match = { namespace = "quickshell:overlay" }, ignore_alpha = 1 })
