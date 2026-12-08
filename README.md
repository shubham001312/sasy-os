# sasy-os

Liquid-glass Hyprland desktop for Arch Linux.

- `home/` holds the config files, laid out as they sit in your home folder.
- Update the laptop: `git pull && ./update.sh`

What is in it: the bar, app search, pop-ups, the shortcut guide (Win + /), the dock (`sasy-dock`,
pinned apps in `~/.config/sasy/dock.txt`) and the Alt + Tab window cards (`sasy-switch`).

Window buttons: run `sasy-setup-bars` once (asks for your password). It installs the official
hyprbars plugin, which puts a slim bar with minimise, fullscreen and close on every window.
In fullscreen the bar and dock are covered and a thin strip at the top-right keeps those three buttons.

`update.sh` only copies changed files (old copies are backed up) and restarts the bar.
First-time setup still uses `sasy-setup-v2.sh` (not in this repo yet).
