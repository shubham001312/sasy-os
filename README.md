# sasy-os

Sasy is the end-4 desktop ([illogical-impulse](https://github.com/end-4/dots-hyprland), GPL-3.0) for
Hyprland on Arch Linux, plus a small Sasy layer on top.

## Install or update

```bash
cd ~/sasy-os && git pull && ./sasy.sh
```

- First run: downloads end-4 at a tested version and runs its installer (asks for your password, takes a
  while). It first runs a normal system update. Space (measured in a test machine): about 7 GB free on
  the system partition during the install, about 4.5 GB used after it (about 3.7 GB after `--cleanup`);
  about 350 MB in home (the shell's Python files). Your old config is copied to
  `~/ii-original-dots-backup` first. Then it adds the Sasy layer.
- Later runs: only refresh the Sasy layer, unless the end-4 version in `sasy.sh` changed.
- Log out and back in after the first run. At the login screen do not pick the "UWSM" Hyprland entry
  (end-4's advice).

## Free space (after the new desktop worked once)

```bash
./sasy.sh --cleanup
```

It asks before each part: the old Sasy files, the old programs (waybar, mako, wofi, hyprpaper), build
tools left over from the install, and the downloaded package files.

## The Sasy layer (`layer/`)

- `layer/hypr/custom/*.lua`, copied to `~/.config/hypr/custom/`: highest refresh rate, no mouse jumps,
  window buttons.
- `layer/ii/sasy.json`, merged into `~/.config/illogical-impulse/config.json`: see-through glass panels, dock on, neutral colours
  (no yellow), an NVIDIA model for the AI sidebar.
- `layer/qs/`, copied into `~/.config/quickshell/ii/` and hooked into end-4's files by `sasy.sh`:
  - Dynamic Island: a black pill under the bar. It shows the playing song, grows into a player when
    you point at it, and opens for a few seconds when a notification arrives.
  - Dock: click the app you are using to minimise it; click it again to bring it back.
- Window buttons: run `sasy-setup-bars` once. It installs the hyprbars plugin (minimise, fullscreen and
  close on every window).
- `sasy-tidy-apps` hides app entries that cannot open.
