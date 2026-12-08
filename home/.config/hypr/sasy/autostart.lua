-- Programs started once when Hyprland starts.
local bin = (os.getenv("HOME") or "") .. "/.local/bin/"
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd(bin .. "sasy-dock")
    hl.exec_cmd(bin .. "sasy-switch daemon")
    hl.exec_cmd(bin .. "sasy-fullbar")
    hl.exec_cmd(bin .. "sasy-corner")
    hl.exec_cmd(bin .. "sasy-notch")
    -- load the window title bars if `sasy-setup-bars` was run, then re-read the config so they get styled
    hl.exec_cmd("sh -c 'hyprpm reload -n >/dev/null 2>&1 && hyprctl reload >/dev/null'")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd(bin .. "sasy-theme apply")
end)
