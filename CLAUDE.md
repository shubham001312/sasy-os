# Sasy OS: notes for Claude

You are running on Shubham's own laptop (ASUS TUF A15 FA506NCR, NVIDIA, 1920x1080@144Hz, Arch Linux, user `sasy`).
Sasy is his personal desktop: KDE Plasma 6.8 (KWin) with Sasy's own shell on top, drawn by Quickshell.
The old Hyprland + end-4 Sasy was removed on 8 Dec 2026 (his choice: Plasma for reliability, "this will be the only one").

## How to talk to him
- Short, simple words, the point first, step by step.
- Never say something works unless you checked it on this laptop. Say "not tested" otherwise.
- If he says something wrong, say so first, kindly.

## Hard rules
- Personal accounts only. Nothing from this project goes to any work GitHub or work email.
- Never format, delete or resize the disk partitions p1, p2, p4, p5, p6, p8 (and p7 except via spare-to-home) (p1 = shared EFI with GRUB, p4 = Windows
  recovery, p5 = ASUS RESTORE, p6 = MyASUS: kept on purpose so he can go back). Only exception, his decision on
  8 Dec 2026: p3 (Windows C:, BitLocker) becomes his encrypted /home (LUKS2 "sasy-home", password at start-up), done
  by HIM via `./sasy-root.sh windows-to-home`; his current home is copied there and p7 stays untouched as /spare
  (fallback: /etc/fstab.before-sasy-home). He deleted the copied Windows files himself (his choice, 8 Dec).
  Home is Btrfs so `./sasy-root.sh spare-to-home` can then wipe p7 (his choice) and `btrfs device add` it (LUKS
  "sasy-home2", same password: systemd reuses it) -> one ~395 GB home. So p7 is formatted too, by that step only.
  Backups (`./sasy-root.sh backup`, small, his wish): snapper home snapshots (6 hourly/7 daily/4 weekly, ~/.cache is
  its own subvolume so it is skipped, no btrfs quotas: they slow things) + daily /etc + app list (sasy-system-backup.timer).
- Never commit tokens or passwords. `SASY-HANDOFF.md` is ignored by git; keep it that way.
- The system partition p8 (50 GB) holds only the OS. Downloads, projects, node_modules, caches and games go in
  /home (the big drive once windows-to-home is done). npm global prefix is ~/.local; Flatpaks with --user; pacman
  cache auto-cleaned (paccache -k2, tidy step). Small Sasy system files stay in /opt/sasy. Keep installs lean.
- Colours: no yellow. Calm, premium, Sasy's own look (not a Mac copy, no Mac icons). Sasy Royal wallpaper,
  sapphire/indigo, frosted glass bar and dock, smooth but light spring animation. Performance and reliability first.
- Steps needing his password are in `./sasy-root.sh`; never run them without him. Never pass `--accept-tos` to warp-cli.
- Screenshots for checking: KWin ScreenShot2 CaptureArea, only small strips (bar, dock, control centre). A full
  shot once caught his sign-in page.

## How it is put together
- `./sasy.sh` (no password): copies helpers (`sasy-theme`, `sasy-hotspot`, `sasy-tidy-apps`), runs
  `layer/plasma/sasy-plasma.sh`, restarts the Sasy shell. `./sasy-root.sh <step>` for password steps
  (drivers, adblock, vpn, apps, dev, security, nosleep, login, hotspot, remove-old).
- `layer/plasma/sasy-plasma.sh`: "Sasy Royal" global theme (wallpaper only, no Plasma panels), MaterialYou colour
  schemes (`layer/plasma/color-schemes`, made from the wallpaper), Darkly windows (18 px, buttons right), Sasy icons,
  fonts, scale 1.25, light animations, glass kitty (`sasy-glass.conf`), scrolling, 5 workspaces, Krohnkite tiling
  (/opt/sasy/kwin), no-sleep power settings, lock-screen wallpaper, the Sasy shell autostart.
- `layer/plasma/shell/` -> `~/.config/quickshell/sasy-shell` (`qs -c sasy-shell`). Theme.qml holds the tokens
  (dark + light via `pick()`, follows `~/.config/sasy/theme`). Parts: Bar (auto-hide, workspaces with app icons and
  a "+" when all are used, clock pill, status pill), Dock (pins in `~/.config/sasy/dock.json`, click minimise/restore,
  drag to reorder/unpin, right-click menu with app actions, hover window previews via KWin CaptureWindow), Island
  (music, screenshots, copies via `wl-paste --watch island/clip.sh` (never shows passwords), Bluetooth, charging),
  HomeClock, ControlCenter (IPC `cc`, Super+N; Edit mode saved in `~/.config/sasy/control-centre.json`; pages
  wifi/bluetooth/sound/hotspot; volume to 200% with a reset to 100% on output change; DND = Notifs.dnd, keeps pop-ups out of the island), Launchpad (Super+Space), Screenshot (own picker via KWin ScreenShot2).
- The shell is the user service `sasy-shell.service` (clean session env, Restart=on-failure). After adding a file
  (Quickshell only scans its folder at start): `systemctl --user restart sasy-shell`. NEVER start it with
  `setsid qs` from a Claude shell: apps launched from the dock/start menu then inherit Claude's environment.
  All app launches go through Bridge.launch(entry): Terminal=true apps run as `kitty -e <command>` (Quickshell's
  execute() ignores runInTerminal).
  `sasy-tidy-apps` re-runs by itself when apps are installed/removed (sasy-tidy-apps.path); stale renamed entries
  (App Store pointed at the removed gnome-software) were why "apps did not open" on 8 Dec.
  Live reloads after many edits can leave IPC stuck ("Not ready"); a clean restart fixes it.
- KWin gives Quickshell no workspaces/windows, so `shell/bridge/bridge.py` owns org.sasy.Bridge and loads
  `kwin-bridge.js` through KWin's Scripting D-Bus API; commands run as one-shot KWin scripts. 0% CPU idle.
- Keys: .desktop "_launch" shortcuts did NOT fire (tested 8 Dec), so Sasy keys are registerShortcut() calls in
  kwin-bridge.js -> Bridge.Key -> Bridge.qml: Print / Super+Shift+S screenshot, Alt+Print full shot, Pause =
  play/pause, Super+N, Super+Space, Super+Enter (kitty; Krohnkite's "Set master" moved off it), Super+E.
  Super+1..9 workspaces. Alt+F4 ("Sasy Close"): close the active window, or the Sasy power menu (PowerMenu.qml:
  Lock, Log out, Restart, Shut down; no Sleep) on the empty desktop. Tapping the Windows key alone opens the Sasy start
  menu (StartMenu.qml: Spotlight-style search: Top Hit + typed-ahead completion (Tab/Right), apps + 64 settings pages
  (bridge/settings.py) + Sasy actions + files (baloosearch6) + calculator + web; typo/acronym matching; learns from
  ~/.config/sasy/search-history.json. Pinned = dock pins + suggestions, "Recommended" = recent files via
  bridge/recent.py) via registerShortcut("Meta") in kwin-bridge.js (Plasma 6 ignores kwinrc ModifierOnlyShortcuts;
  plasmashell's "activate application launcher" had to let go of Meta). Alt+F1 too. KRunner (Alt+Space) is off. Touchpad: bridge/gestures.py (started by Bridge.qml, reads
  only the touchpad) does 3 fingers up = KWin Overview, 3 fingers down = Show Desktop, via kglobalaccel invokeShortcut. His keyboard: Fn+Delete = Insert, Fn+Home = End; Fn does not change Pause or PrtSc.
- Dark/light: `sasy-theme dark|light|toggle` (control-centre "Dark Mode"): Plasma colours, GTK Breeze(-Dark),
  icons Sasy / Sasy-Light (same tiles, `layer/icons`, made by make-sasy-icons.py; downloaded apps keep their own
  logos because the theme looks in hicolor first), the Sasy shell. The terminal stays dark in both (his choice).
- ASUS: control-centre tile + page "asus" (asusctl via asusd, no password): profile Quiet/Balanced/Performance,
  fans Auto/Max cooling (custom curves on all three profiles; tested 8 Dec, --default restores), battery limit
  60/80/100 + oneshot, keyboard aura static/breathe/pulse/rainbow with Sasy colours (no yellow), panel_overdrive.
  Not available on this model: nv_dynamic_boost, nv_temp_target, ppt_* (asusctl armoury list).
- Notifications: Sasy owns org.freedesktop.Notifications (Notifs.qml singleton, Quickshell NotificationServer); nobody
  else did after Plasma's panels were removed. New ones pop in the island ("notif" event: icon/picture, title, text,
  ×; click = default action); the control centre lists Sasy's own history (30, newest first). Quickshell closes
  default-timeout notifications after a few seconds with reason Dismissed, so only CloseRequested removes from the list.
- Files (Dolphin): solid (darklyrc TransparentDolphinView=false, sidebar 100), icon grid 64/preview 96, previews on,
  folders first, tabs remembered; sidebar = Home, Desktop, Documents, Projects, Music, Videos, Downloads, Pictures,
  Trash, Recent Files (Network/Search For/Tags hidden). Right-click: Quick Look (QuickLook.qml, IPC quicklook
  open|close: image, PDF page via pdftoppm, video frame via ffmpeg, text), Open in VS Code, Set as Wallpaper
  (layer/plasma/servicemenus). Add-ons via `./sasy-root.sh files` (thumbnails, dolphin-plugins, kio-admin, filelight,
  kio-gdrive, kdeconnect: firewall must open 1714-1764 for KDE Connect).
- Level pop-up: island "osd" event for volume/mute (Pipewire signals), mic mute, brightness (gdbus monitor
  org.kde.ScreenBrightness -> brightnessctl -m); skipped while the control centre is open (Theme.panelOpen) and
  during notif/shot events. Plasma's own OSD is off (plasmarc [OSD] Enabled=false).
- No typing beeps: kaccessrc Bell SystemBell=false, kitty enable_audio_bell no.
- Code review of 9 Dec (Sonnet-class job; 20 findings, fixed): crypttab guards need sudo; /home mounts as
  /dev/mapper/sasy-home with x-systemd.device-timeout=0 (by-UUID gave up after 90 s); spare-to-home resumes;
  system backups are root-only in /var/lib/sasy/system-backup (they hold shadow + Wi-Fi keys); firewall off-for
  resumes with `auto`; sasy-run never calls xdg-open (loop); sasy-scan reports scanner errors and uses -cnewer;
  bridge.py reads stdin with os.read (bursts); Alt+F4 on a Sasy panel sends Key "dismiss"; Notifs passes list
  entries (not raw objects) and follows in-place updates; Dock.items only changes with the app set; Quick Look
  reads 200 KB max; file links via Bridge.fileUrl(). Live-laptop part: `./sasy-root.sh fixes`.
- Bar: logo = start menu (right-click power), title click = Overview, clock = CalendarPop, battery = ASUS page,
  tooltips (root.hoverTip), status pill shows notifications count/DND/hotspot/public/mic/volume; scroll on the left
  half = brightness (brightnessctl, Events.level -> island), right half and pill = volume.
- Night Light: KWin only follows kwinrc [NightColor] when written with `kwriteconfig6 --notify` (plain write +
  reconfigure left the button and the real state out of sync, found 9 Dec); the real state is read from D-Bus
  org.kde.KWin /org/kde/KWin/NightLight `enabled`. Control-centre page "night": warmth 6000-2500 K, Mode DarkLight
  = only sunset to sunrise. Whether the tint is visible on his NVIDIA screen is still his to confirm.
- Mode switching: ThemeSwitch.qml (Events.themeToggle / IPC `theme toggle`) grows a circle in the new mode's colour,
  sun <-> moon, runs sasy-theme behind it. Events.info(icon, title, sub) = short island pop-up for switches (DND,
  caffeine, night light, game mode, auto-arrange, ASUS profile).
- Auto-arrange (Krohnkite) is OFF by default since 9 Dec (resized windows snapped back); control-centre tile "tiling".
- Krohnkite: tiledWindowsLayer/floatedWindowsLayer = 1 (Normal). Its default 0 sets keepBelow on tiled windows, so
  Alt+Tab/dock picks stayed under floating ones (found 8 Dec). Note: Quickshell layer surfaces show up in KWin scripts
  as normalWindow=true (skipSwitcher=true), so filter on skipSwitcher/skipTaskbar when testing window stacks.
- Tidy: `./sasy-root.sh tidy` removes Thunar (Dolphin is the one file manager) and hides p2-p7 from Files via
  system/99-sasy-hide-drives.rules (UDISKS_IGNORE by PARTUUID; hidden only). KWrite hidden (Kate = Text Editor).
- Security (8 Dec): firewall = `./sasy-root.sh firewall` -> /usr/local/bin/sasy-firewall (system/sasy-firewall, makes
  table inet sasy_firewall; input drop; always: established, lo, icmp, DHCP, KDE Connect 1714-1764, hotspot ap0;
  HOME networks add LAN-only mDNS/SSDP, dev ports 3000/5173/8000/8080, Steam, LAN games, `allow <port>`; PUBLIC = no
  extras; new networks start Public; NM dispatcher 90-sasy-firewall switches per connection UUID; control-centre tile
  "network"; `off-for <min>` opens it for a while). Output is never filtered (his wish: never stop him). LLMNR off,
  DNSOverTLS opportunistic, IPv6 privacy addresses. Auto-lock 10 min.
  Secure Boot off and / + /home unencrypted (his choice to leave). Signing-in folders .azure/.claude/.codex/.gemini were
  deleted from ~/Windows-Backup; other secrets there (.ssh, .kaggle, .cloudflared, tokens) wait for his decision.
- Malware protection (`./sasy-root.sh protect`): ClamAV in light mode (no clamd: 1 GB RAM). `sasy-scan downloads` runs
  from the user unit sasy-scan-downloads.path (PathChanged=~/Downloads), `sasy-scan file` from Files' right-click,
  results via notify-send (island), quarantine ~/.local/share/sasy/quarantine. Weekly: arch-audit -u (user timer
  sasy-security-weekly) + rkhunter (root timer sasy-rkhunter, only NEW warnings above the setup baseline are reported).
- Apps: `sasy-get <name>` (one search over Arch repos, Flathub --user, AUR via yay; you pick; AUR asks first), start
  menu row "Install ..." and action "App Store" (Discover, `./sasy-root.sh store`: also Bottles flatpak for .exe,
  fuse2, gamemode, optional Steam = multilib + full -Syu). `sasy-run` is the default handler for AppImage (moved to
  ~/Applications + launcher), .exe/.msi (Bottles), flatpak files, .deb/.rpm (searches instead); scripts never auto-run.
- Hardware: `sasy-hardware` (report; `--notify` runs weekly from sasy-scan weekly; start menu "Check Hardware &
  Drivers"): GPU, camera, sound, Wi-Fi + regdb, Bluetooth, asusd, devices without a driver, missing firmware, fwupd.
  `./sasy-root.sh hardware` adds kamoso, wireless-regdb (was missing: country 00), usbutils, libva-utils.
- sudoers rules are `/etc/sudoers.d/zz-*` (a later "ALL with password" rule otherwise wins).

## Status (8 Dec 2026)
Hardware: Ryzen 7 7435HS has NO built-in GPU, so the RTX 3050 (nvidia-open) drives everything. Only s2idle sleep.
SLEEP NEVER WAKES (two hangs on 8 Dec 2026), so sleep is off system-wide (`./sasy-root.sh nosleep`); the lid locks.
Test any sleep fix only while he is at the laptop. Wi-Fi card RTL8852BE can run Wi-Fi + hotspot together on one channel
(`sasy-hotspot` -> root `sasy-ap0 start/stop`: __ap interface + hostapd + dnsmasq + nftables NAT, because NetworkManager
needs a second managed interface, which the card refuses with EBUSY; country must be set for 5 GHz; settings in
~/.config/sasy/hotspot.conf, mode 600; needs `./sasy-root.sh hotspot`). WORKS (8 Dec, his phone joined, on ch 149 next to
his Wi-Fi). Status must check /proc/<pid>, not kill -0 (hostapd runs as root). Ad Block: `system/sasy-adblock` + control-centre switch.

## Still to build (his wish list)
1. Sasy lock screen: Plasma 6.8 ignores custom lock screens (tested 8 Dec: theme and --shell packages both ignored;
   KDE keeps it locked down for security). Only its wallpaper is Sasy. Do not override the system shell package.
3. Widgets he can add, hide and customise.
4. Alarm, digital wellbeing (screen-time).
5. Sasy AI with NVIDIA as the default AI option.
