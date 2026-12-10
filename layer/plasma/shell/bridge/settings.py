#!/usr/bin/env python3
# Plasma's settings pages for the Sasy search: one JSON list [{"id", "name", "desc"}].
# Names are friendly ("Display & Monitor", not "kcm_kscreen"); the description helps matching.
# Opening one: systemsettings <id>. Reads only.
import json, subprocess

NAMES = {
    "kcm_access": "Accessibility", "kcm_activities": "Activities", "kcm_animations": "Animations",
    "kcm_autostart": "Autostart", "kcm_baloofile": "File Search", "kcm_bluetooth": "Bluetooth",
    "kcm_cellular_network": "Mobile Network", "kcm_clock": "Date & Time", "kcm_colors": "Colours",
    "kcm_componentchooser": "Default Apps", "kcm_cursortheme": "Cursors", "kcm_desktoppaths": "Folders",
    "kcm_desktoptheme": "Plasma Style", "kcm_device_automounter": "Removable Storage",
    "kcm_feedback": "Feedback", "kcm_filetypes": "File Associations", "kcm_fontinst": "Font Management",
    "kcm_fonts": "Fonts", "kcm_gamecontroller": "Game Controller", "kcm_icons": "Icons",
    "kcm_kaccounts": "Online Accounts", "kcm_kded": "Background Services", "kcm_keyboard": "Keyboard",
    "kcm_keys": "Shortcuts", "kcm_kscreen": "Display & Monitor", "kcm_kwin_effects": "Desktop Effects",
    "kcm_kwin_scripts": "KWin Scripts", "kcm_kwin_virtualdesktops": "Virtual Desktops",
    "kcm_kwindecoration": "Window Decorations", "kcm_kwinoptions": "Window Behaviour",
    "kcm_kwinrules": "Window Rules", "kcm_kwinscreenedges": "Screen Edges", "kcm_kwintabbox": "Task Switcher",
    "kcm_kwintouchscreen": "Touch Screen Gestures", "kcm_kwinxwayland": "Legacy X11 Apps",
    "kcm_landingpage": "Quick Settings", "kcm_lookandfeel": "Global Theme", "kcm_mobile_hotspot": "Hotspot",
    "kcm_mobile_power": "Power (mobile)", "kcm_mobile_wifi": "Wi-Fi (mobile)", "kcm_mobile_wired": "Wired (mobile)",
    "kcm_mouse": "Mouse", "kcm_netpref": "Connection Preferences", "kcm_networkmanagement": "Wi-Fi & Network",
    "kcm_nightlight": "Night Light", "kcm_nighttime": "Day-Night Cycle", "kcm_notifications": "Notifications",
    "kcm_plasmasearch": "Plasma Search", "kcm_powerdevilprofilesconfig": "Power Management",
    "kcm_proxy": "Proxy", "kcm_pulseaudio": "Sound", "kcm_qtquicksettings": "Plasma Renderer",
    "kcm_recentFiles": "Recent Files", "kcm_regionandlang": "Region & Language",
    "kcm_screenlocker": "Screen Locking", "kcm_smserver": "Session", "kcm_solid_actions": "Device Actions",
    "kcm_soundtheme": "System Sounds", "kcm_spellchecking": "Spell Check", "kcm_splashscreen": "Splash Screen",
    "kcm_style": "Application Style", "kcm_tablet": "Drawing Tablet", "kcm_touchpad": "Touchpad",
    "kcm_touchscreen": "Touchscreen", "kcm_users": "Users", "kcm_virtualkeyboard": "Virtual Keyboard",
    "kcm_wallpaper": "Wallpaper", "kcm_webshortcuts": "Web Search Keywords", "kcm_workspace": "General Behaviour",
    "kcm_app-permissions": "App Permissions", "kcm_updates": "Updates",
}
# a Material symbol and a Sasy colour for each page, so no two look the same
ICONS = {
    "kcm_access": ("accessibility_new", "sapphire"), "kcm_activities": ("workspaces", "indigo"),
    "kcm_animations": ("animation", "violet"), "kcm_autostart": ("rocket_launch", "coral"),
    "kcm_baloofile": ("manage_search", "teal"), "kcm_bluetooth": ("bluetooth", "sapphire"),
    "kcm_clock": ("schedule", "indigo"), "kcm_colors": ("palette", "rose"),
    "kcm_componentchooser": ("apps", "sapphire"), "kcm_cursortheme": ("arrow_selector_tool", "slate"),
    "kcm_desktoppaths": ("folder_special", "sapphire"), "kcm_desktoptheme": ("style", "violet"),
    "kcm_device_automounter": ("usb", "slate"), "kcm_feedback": ("feedback", "teal"),
    "kcm_filetypes": ("file_open", "indigo"), "kcm_fontinst": ("font_download", "slate"),
    "kcm_fonts": ("text_fields", "slate"), "kcm_gamecontroller": ("sports_esports", "violet"),
    "kcm_icons": ("category", "rose"), "kcm_kaccounts": ("account_circle", "sapphire"),
    "kcm_kded": ("settings_applications", "slate"), "kcm_keyboard": ("keyboard", "indigo"),
    "kcm_keys": ("keyboard_command_key", "indigo"), "kcm_kscreen": ("monitor", "sapphire"),
    "kcm_kwin_effects": ("auto_awesome", "violet"), "kcm_kwin_scripts": ("code", "slate"),
    "kcm_kwin_virtualdesktops": ("view_carousel", "indigo"), "kcm_kwindecoration": ("web_asset", "violet"),
    "kcm_kwinoptions": ("select_window", "indigo"), "kcm_kwinrules": ("rule", "slate"),
    "kcm_kwinscreenedges": ("border_outer", "teal"), "kcm_kwintabbox": ("tab", "indigo"),
    "kcm_kwintouchscreen": ("swipe", "teal"), "kcm_kwinxwayland": ("history", "slate"),
    "kcm_landingpage": ("tune", "sapphire"), "kcm_lookandfeel": ("format_paint", "rose"),
    "kcm_mouse": ("mouse", "slate"), "kcm_netpref": ("lan", "teal"),
    "kcm_networkmanagement": ("wifi", "sapphire"), "kcm_nightlight": ("nightlight", "coral"),
    "kcm_nighttime": ("wb_twilight", "coral"), "kcm_notifications": ("notifications", "rose"),
    "kcm_plasmasearch": ("search", "teal"), "kcm_powerdevilprofilesconfig": ("battery_charging_full", "emerald"),
    "kcm_proxy": ("vpn_lock", "slate"), "kcm_pulseaudio": ("volume_up", "rose"),
    "kcm_qtquicksettings": ("developer_board", "slate"), "kcm_recentFiles": ("history", "teal"),
    "kcm_regionandlang": ("language", "emerald"), "kcm_screenlocker": ("lock", "indigo"),
    "kcm_smserver": ("logout", "slate"), "kcm_solid_actions": ("devices_other", "slate"),
    "kcm_soundtheme": ("music_note", "rose"), "kcm_spellchecking": ("spellcheck", "emerald"),
    "kcm_splashscreen": ("hourglass_top", "violet"), "kcm_style": ("widgets", "violet"),
    "kcm_tablet": ("draw", "teal"), "kcm_touchpad": ("touchpad_mouse", "slate"),
    "kcm_touchscreen": ("touch_app", "teal"), "kcm_users": ("group", "sapphire"),
    "kcm_virtualkeyboard": ("keyboard_alt", "indigo"), "kcm_wallpaper": ("wallpaper", "rose"),
    "kcm_webshortcuts": ("travel_explore", "teal"), "kcm_workspace": ("desktop_windows", "sapphire"),
    "kcm_app-permissions": ("verified_user", "emerald"), "kcm_updates": ("system_update_alt", "emerald"),
}
# the mobile pages do not work on a laptop
SKIP = {"kcm_mobile_power", "kcm_mobile_wifi", "kcm_mobile_wired", "kcm_mobile_hotspot", "kcm_cellular_network"}

out = []
try:
    text = subprocess.run(["kcmshell6", "--list"], capture_output=True, text=True, timeout=10).stdout
except (OSError, subprocess.TimeoutExpired):
    text = ""
for line in text.splitlines():
    if " - " not in line or not line.startswith("kcm"):
        continue
    kid, desc = line.split(" - ", 1)
    kid = kid.strip()
    if kid in SKIP:
        continue
    name = NAMES.get(kid) or kid.removeprefix("kcm_").replace("_", " ").title()
    sym, colour = ICONS.get(kid, ("settings", "slate"))
    out.append({"id": kid, "name": name, "desc": desc.strip(), "sym": sym, "colour": colour})
print(json.dumps(out))
