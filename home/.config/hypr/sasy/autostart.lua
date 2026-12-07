-- Programs started once when Hyprland starts.
local bin = (os.getenv("HOME") or "") .. "/.local/bin/"
hl.on("hyprland.start", function()
    hl.exec_cmd("hyprpaper")
    hl.exec_cmd("waybar")
    hl.exec_cmd("mako")
    hl.exec_cmd(bin .. "sasy-dock")
    hl.exec_cmd(bin .. "sasy-switch daemon")
    hl.exec_cmd("systemctl --user start hyprpolkitagent")
    hl.exec_cmd(bin .. "sasy-theme apply")
end)
