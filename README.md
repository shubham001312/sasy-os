# sasy-os

Sasy is a personal desktop for Arch Linux: KDE Plasma underneath (windows, Wi-Fi, sound, settings) and Sasy's
own interface on top, drawn with [Quickshell](https://quickshell.org).

## Install or update

```bash
cd ~/sasy-os && git pull && ./sasy.sh
```

Needs KDE Plasma 6 and Quickshell. No password needed; safe to run again. Log in with "Plasma (Wayland)".

## Steps that need your password

```bash
./sasy-root.sh list     # drivers, adblock, vpn, apps, dev, security, nosleep, login, hotspot, remove-old
```

## What you get

- **Bar**: frosted glass, auto-hides; workspaces with app icons (a "+" adds one when all are used), clock,
  quick tools, battery, Wi-Fi and Bluetooth.
- **Dock**: frosted glass; click an app to open, minimise or bring it back; drag to reorder, drag up to remove,
  drop apps from the Launchpad; right-click for the app's actions; rest on an app to see its windows.
- **Dynamic Island**: music, screenshots, copies (text, links, colours, images, files), Bluetooth, charging.
- **Control centre** (Super+N): Wi-Fi, Bluetooth, sound output and app volumes (volume up to 200%), hotspot, Do Not
  Disturb, dark/light mode, night light, power mode, game mode and more; arrange it with the pencil button.
- **Launchpad** (Super+Space), **screenshots** (PrtSc, Super+Shift+S; Alt+PrtSc for the whole screen),
  home clock, Sasy icons, Sasy Royal wallpaper.

## Layout of this folder

- `sasy.sh`, `sasy-root.sh`: install.
- `layer/plasma/`: Plasma settings (`sasy-plasma.sh`), the Sasy global theme, colour schemes, and `shell/` (the
  Sasy interface: bar, dock, island, control centre, Launchpad, screenshot tool, KWin bridge).
- `layer/icons/`: Sasy icon themes (dark and light) and the script that makes them.
- `layer/wallpaper/`: draws the Sasy Royal wallpaper.
- `home/.local/bin/`: `sasy-theme` (dark/light), `sasy-hotspot`, `sasy-tidy-apps`.
- `system/`: helpers installed by `sasy-root.sh` (ad block, hotspot interface).
