-- Sasy: load the window-button plugin if it was set up with `sasy-setup-bars`.
hl.on("hyprland.start", function()
    hl.exec_cmd("sh -c 'hyprpm reload -n >/dev/null 2>&1 && hyprctl reload >/dev/null'")
end)
