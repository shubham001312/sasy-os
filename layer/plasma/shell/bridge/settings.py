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
    out.append({"id": kid, "name": name, "desc": desc.strip()})
print(json.dumps(out))
