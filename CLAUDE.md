# Sasy OS: notes for Claude

You are running on Shubham's own laptop (ASUS TUF A15, NVIDIA, 1920x1080@144Hz, Arch Linux, user `sasy`).
Sasy is his personal desktop: Hyprland 0.57.2 (Lua config) with end-4's illogical-impulse (Quickshell) as the base and a small Sasy layer on top.

## How to talk to him
- Short, simple words, the point first, step by step.
- Never say something works unless you checked it on this laptop. Say "not tested" otherwise.
- If he says something wrong, say so first, kindly.

## Hard rules
- Personal accounts only. Nothing from this project goes to any work GitHub or work email.
- Never format, delete or resize the disk partitions (p1 to p6).
- Never commit tokens or passwords. `SASY-HANDOFF.md` is ignored by git; keep it that way.
- Big files go on the system partition (`/opt/sasy`), not in home (home is small).
- Colours: no yellow. Apple-like, calm, premium. Liquid-glass (see-through, blurred) look.

## How it is put together
- `./sasy.sh` installs end-4 (pinned commit, kept in `/opt/sasy/end4`) once, then adds the Sasy layer on every run.
  `./sasy.sh --cleanup` frees space after the desktop works (asks before each part).
- `layer/hypr/custom/*.lua` -> `~/.config/hypr/custom/` (144Hz, glass blur, window buttons, layer rules).
- `layer/ii/sasy.json` -> merged into `~/.config/illogical-impulse/config.json` (glass, dock, neutral colours, NVIDIA AI model).
- `layer/qs/` -> copied into `~/.config/quickshell/ii/`; `sasy.sh` patches two end-4 files to hook them in:
  - `modules/sasy/island/Island.qml`: Dynamic Island (music pill, hover player, notification pop).
  - `modules/sasy/dock/SasyDock.qml`: dock click minimises the focused app to `special:min`, next click restores it.
  The patches are all-or-nothing on purpose: a half-patched QML file stops the whole shell from loading.
- Quickshell only scans folders at start: after adding a new module, restart it with `pkill -x qs; setsid -f qs -c ii`.
- Send shell commands from a terminal like `hyprctl dispatch 'hl.dsp.global("quickshell:sidebarRightToggle")'` (Lua syntax).

## Status (8 Dec 2026)
Done and tested in a test machine, NOT yet on this laptop: install, glass look, wallpaper change, Dynamic Island, dock minimise.
Not tested anywhere: real Wi-Fi, 144Hz smoothness, hyprbars window buttons (`sasy-setup-bars`), NVIDIA AI.
Known problem: after sleep the laptop did not wake with a key press; the power button worked.
Check for an NVIDIA black-screen-after-resume problem.

## Still to build (his wish list)
1. Check the window buttons (minimise, fullscreen, close) and the fullscreen strip.
2. Sasy branding (top-left icon, welcome text).
3. Apple-like bar tweaks.
4. Widgets he can add, hide and customise.
5. Alarm (end-4 has a timer), digital wellbeing (screen-time).
6. Sasy AI with NVIDIA as the default AI option.
7. Make sure notes, recorder, calculator, lock screen and settings are easy to reach.
