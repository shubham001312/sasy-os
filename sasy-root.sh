#!/usr/bin/env bash
# Sasy steps that need your password (sudo). Run them one at a time:
# (password-free rules are named zz-* so they come after the "everything with a password" rule: in sudo the last match wins)
#   ./sasy-root.sh list          show the steps
#   ./sasy-root.sh <step>        run one step (each one says what it does and asks first)
set -eu
cd "$(dirname "$0")"
REPO="$(pwd)"
ask() { read -r -p "$1 [y/N] " a; [ "$a" = y ] || [ "$a" = Y ]; }
say() { printf '\n== %s\n' "$*"; }
pkgs() { sudo pacman -S --needed "$@"; }

step_drivers() {
  say "Drivers and hardware tools for the RTX 3050 and the ASUS TUF A15"
  echo "  nvidia-settings      NVIDIA control panel"
  echo "  libva-nvidia-driver  hardware video decoding (YouTube, films) on the GPU"
  echo "  vulkan-tools, nvtop  check Vulkan; live GPU use (like top)"
  echo "  btop                 live CPU, memory and disk use"
  echo "  fwupd                firmware updates for supported parts"
  echo "  asusctl              ASUS fan modes, keyboard light, battery charge limit"
  echo "  battery limit 80%    keeps the battery healthy when plugged in a lot (change: asusctl battery limit 100)"
  ask "Install and set up?" || return 0
  pkgs nvidia-settings libva-nvidia-driver vulkan-tools nvtop btop fwupd asusctl
  # nvidia-powerd (Dynamic Boost) is not supported on this laptop: it only logs "JPAC is not created" errors.
  sudo systemctl enable --now asusd.service || true
  asusctl battery limit 80 || echo "could not set the charge limit"
  echo "Log out and back in once so video decoding on the GPU is used."
}

step_adblock() {
  say "Sasy Ad Block: blocks ads and trackers in every app, with a switch in the control centre"
  echo "  - copies sasy-adblock to /usr/local/bin and lets only that command run without a password"
  echo "  - downloads the StevenBlack ad list (about 3 MB, kept in /opt/sasy/adblock)"
  echo "  - adds uBlock Origin Lite to Chromium (for ads that a list cannot block, like YouTube)"
  ask "Set it up and turn it on?" || return 0
  sudo install -m 755 -o root -g root "$REPO/system/sasy-adblock" /usr/local/bin/sasy-adblock
  tmp="$(mktemp)"
  echo "$USER ALL=(root) NOPASSWD: /usr/local/bin/sasy-adblock on, /usr/local/bin/sasy-adblock off, /usr/local/bin/sasy-adblock update" > "$tmp"
  if sudo visudo -cf "$tmp" >/dev/null; then
    sudo install -m 440 -o root -g root "$tmp" /etc/sudoers.d/zz-sasy-adblock
    sudo rm -f /etc/sudoers.d/sasy-adblock   # old name: it sorted before the "all with password" rule, which won
  else
    echo "sudoers rule failed its check, not installed"; rm -f "$tmp"; return 1
  fi
  rm -f "$tmp"
  sudo mkdir -p /opt/sasy/adblock
  sudo /usr/local/bin/sasy-adblock on
  echo "Restart Chromium once so it adds uBlock Origin Lite."
}

step_vpn() {
  say "VPN: Cloudflare WARP (free). The control centre already has its switch (cloud with a lock)."
  echo "  - installs cloudflare-warp-bin from the AUR with yay, starts its service"
  echo "  - registers this laptop: you must accept Cloudflare's terms when it asks"
  echo "  Note: WARP hides your traffic from the Wi-Fi/ISP; it is not for changing country."
  ask "Install it?" || return 0
  yay -S --needed cloudflare-warp-bin
  sudo systemctl enable --now warp-svc.service
  sleep 2
  warp-cli registration new || echo "registration did not finish; run: warp-cli registration new"
  echo "Turn it on or off from the control centre, or: warp-cli connect / warp-cli disconnect"
}

step_apps() {
  say "Everyday apps (about 110 MB)"
  echo "  mpv (video), gwenview (pictures), okular (PDF), ark (zip files), kcalc (calculator),"
  echo "  kate (notes and text), obs-studio (screen recording)"
  ask "Install?" || return 0
  pkgs mpv gwenview okular ark kcalc kate obs-studio
}

step_dev() {
  say "Coding and AI tools (about 880 MB)"
  echo "  code (VS Code, open-source build), github-cli (gh), nodejs and npm"
  echo "  Python: uv is already installed. For AI work, PyTorch from 'uv pip install torch' brings its"
  echo "  own CUDA, so the 4 GB system CUDA package is not needed."
  ask "Install?" || return 0
  pkgs code github-cli nodejs npm
  echo "Log in to GitHub with your personal account:  gh auth login"
}

step_security() {
  say "Security learning tools (about 340 MB), for your own machines and legal practice labs"
  echo "  nmap, wireshark-qt, openbsd-netcat, john, hashcat (+ opencl-nvidia to use the GPU),"
  echo "  sqlmap, gobuster, openvpn (TryHackMe and Hack The Box labs connect with OpenVPN)"
  echo "  Adds you to the 'wireshark' group so it can capture without root (log out and in after)."
  ask "Install?" || return 0
  pkgs nmap wireshark-qt openbsd-netcat john hashcat opencl-nvidia sqlmap gobuster openvpn
  sudo usermod -aG wireshark "$USER"
}

step_security_big() {
  say "Metasploit (about 490 MB). Optional: worth it once you reach exploitation lessons."
  ask "Install?" || return 0
  pkgs metasploit
}

step_nosleep() {
  say "Turn sleep off for the whole laptop (sleep never wakes on this NVIDIA laptop yet)"
  echo "  - the sleep key (Fn+F1), the lid and any Sleep button will not put the laptop to sleep,"
  echo "    also on the login screen and in Plasma. Closing the lid locks the screen instead."
  echo "  - undo later: sudo rm /etc/systemd/sleep.conf.d/sasy.conf /etc/systemd/logind.conf.d/sasy.conf"
  ask "Turn sleep off?" || return 0
  sudo mkdir -p /etc/systemd/sleep.conf.d /etc/systemd/logind.conf.d
  printf '[Sleep]\nAllowSuspend=no\nAllowHibernation=no\nAllowHybridSleep=no\nAllowSuspendThenHibernate=no\n' |
    sudo tee /etc/systemd/sleep.conf.d/sasy.conf >/dev/null
  printf '[Login]\nHandleSuspendKey=ignore\nHandleHibernateKey=ignore\nHandleLidSwitch=lock\nHandleLidSwitchExternalPower=lock\nHandleLidSwitchDocked=ignore\n' |
    sudo tee /etc/systemd/logind.conf.d/sasy.conf >/dev/null
  sudo systemctl kill -s HUP systemd-logind
  echo "Done. Sleep is off."
}

step_login() {
  say "Royal login screen (SDDM): Sasy Royal wallpaper"
  ask "Set it up?" || return 0
  sudo mkdir -p /etc/sddm.conf.d
  printf '[Theme]\nCurrent=breeze\nCursorTheme=breeze_cursors\n' | sudo tee /etc/sddm.conf.d/sasy.conf >/dev/null
  printf '[General]\nbackground=/opt/sasy/wallpapers/sasy-royal-v1.png\ntype=image\n' |
    sudo tee /usr/share/sddm/themes/breeze/theme.conf.user >/dev/null
  sudo systemctl disable --now nvidia-powerd 2>/dev/null || true   # unsupported here, only logs errors
  echo "Done. You will see it at the next restart. Sasy runs in \"Plasma (Wayland)\": pick it in the"
  echo "session menu (bottom left) if it is not chosen already."
}

step_hotspot() {
  say "Hotspot while on Wi-Fi (like Windows): share your connection without leaving your Wi-Fi"
  echo "  - installs hostapd and dnsmasq (the standard Linux hotspot tools, about 3 MB)"
  echo "  - sets your country for Wi-Fi (Linux blocks 5 GHz hotspots until it is set)"
  echo "  - copies sasy-ap0 to /usr/local/bin and lets only 'sasy-ap0 start' and 'sasy-ap0 stop' run without a password"
  echo "  - then the Hotspot switch in the control centre works"
  ask "Set it up?" || return 0
  pkgs hostapd dnsmasq iw
  local cc
  read -r -p "Your country, two letters (IN = India) [IN]: " cc
  cc="$(printf '%s' "${cc:-IN}" | tr '[:lower:]' '[:upper:]')"
  if printf '%s' "$cc" | grep -qx '[A-Z][A-Z]'; then
    echo "options cfg80211 ieee80211_regdom=$cc" | sudo tee /etc/modprobe.d/sasy-wifi-country.conf >/dev/null
    sudo iw reg set "$cc" || true
  else echo "not a country code; skipped"; fi
  sudo install -m 755 -o root -g root "$REPO/system/sasy-ap0" /usr/local/bin/sasy-ap0
  tmp="$(mktemp)"
  echo "$USER ALL=(root) NOPASSWD: /usr/local/bin/sasy-ap0 start, /usr/local/bin/sasy-ap0 stop" > "$tmp"
  if sudo visudo -cf "$tmp" >/dev/null; then
    sudo install -m 440 -o root -g root "$tmp" /etc/sudoers.d/zz-sasy-hotspot
    sudo rm -f /etc/sudoers.d/sasy-hotspot   # old name: it sorted before the "all with password" rule, which won
  else
    echo "sudoers rule failed its check, not installed"; rm -f "$tmp"; return 1
  fi
  rm -f "$tmp"
  if sudo test -f /etc/sudoers.d/sasy-adblock; then sudo mv /etc/sudoers.d/sasy-adblock /etc/sudoers.d/zz-sasy-adblock; fi
  sudo -n /usr/local/bin/sasy-ap0 stop >/dev/null 2>&1 && echo "Check: works without a password." || echo "Check failed: tell Claude."
  echo "Done. Turn it on from the control centre (Hotspot), or: sasy-hotspot on"
}
step_remove_old() {
  say "Remove the old Sasy desktop (Hyprland + end-4) for good; Sasy now runs on Plasma only"
  local list="hyprland hypridle hyprlock hyprpicker hyprpolkitagent hyprshot hyprsunset hyprpm hyprland-guiutils
    xdg-desktop-portal-hyprland illogical-impulse-audio illogical-impulse-backlight illogical-impulse-basic
    illogical-impulse-hyprland illogical-impulse-kde illogical-impulse-microtex-git illogical-impulse-microtex-git-debug
    illogical-impulse-portal illogical-impulse-python illogical-impulse-screencapture illogical-impulse-toolkit
    illogical-impulse-widgets aquamarine hyprcursor hyprgraphics hyprland-protocols hyprland-qt-support hyprlang
    hyprtoolkit hyprutils hyprwayland-scanner hyprwire"
  local inst=""
  for p in $list; do pacman -Qq "$p" >/dev/null 2>&1 && inst="$inst $p"; done
  [ -n "$inst" ] || { echo "Nothing left to remove."; return 0; }
  echo "  These packages go (about 110 MB), and Hyprland leaves the login screen:"
  echo "$inst" | fold -s -w 100 | sed 's/^/   /'
  echo "  Kept, because the new Sasy uses them: quickshell, the fonts and cursor, matugen, Plasma."
  echo "  Only these packages are removed (no automatic clean-up of others, so nothing Sasy needs can go)."
  ask "Remove them?" || return 0
  # shellcheck disable=SC2086
  sudo pacman -Rn $inst
  echo "Done. Packages nothing needs any more (look before removing): pacman -Qdt"
}
step_windows_to_home() {
  say "Make the Windows partition (p3 only) your new, encrypted /home (325 GB)"
  # The exact partition, by its unique ID (checked 8 Dec 2026), so no other partition can ever be touched.
  local id="5b18ab3c-4419-4ea3-9e2e-c1b44a566109"
  local part="/dev/disk/by-partuuid/$id"
  [ -e "$part" ] || { echo "Windows partition not found. Nothing changed."; return 0; }
  local dev; dev="$(readlink -f "$part")"
  local resume=no
  if [ "$(findmnt -no SOURCE /home)" = /dev/mapper/sasy-home ]; then echo "Already done (p3 is your encrypted home)."; return 0; fi
  if sudo cryptsetup isLuks "$dev" 2>/dev/null; then
    if sudo grep -q '^sasy-home ' /etc/crypttab 2>/dev/null; then echo "Already done (p3 is your encrypted home; restart to use it)."; return 0; fi
    resume=yes
    echo "  Windows is already erased and your home was copied, but /home was not switched yet. Finishing that now."
    echo "  (Nothing is erased in this run; it opens the new drive, syncs your latest changes, checks, then switches.)"
  fi
  if [ "$resume" = no ]; then
  echo "  This ERASES Windows C: ($dev, $(lsblk -dno SIZE "$dev")) and makes it your new /home, encrypted."
  echo "  - your current home is COPIED there; the old home partition (p7) stays untouched at /spare for now"
  echo "    (step spare-to-home adds it to your home afterwards: one ~395 GB home)"
  echo "  - from then on, start-up asks your Home password once (before the login screen)"
  echo "  - KEPT, not touched: p1 boot (GRUB), p2, p4 Windows recovery, p5 ASUS RESTORE, p6 MyASUS, p7, p8 /"
  echo "  - Windows back later: ASUS recovery or Microsoft's USB installer (licence stored in the firmware)"
  echo "  Close all apps first, and restart right after this step."
  # an emergency login must work, so a start-up problem can always be undone
  if sudo passwd -S root | awk '{exit !($2=="L" || $2=="NP")}'; then
    echo "  Safety first: the emergency (root) login has no password. Set one now (write it down):"
    sudo passwd root || { echo "Root password not set. Nothing changed."; return 1; }
  fi
  local typed
  read -r -p "Type ERASE WINDOWS to continue: " typed
  [ "$typed" = "ERASE WINDOWS" ] || { echo "Not confirmed. Nothing changed."; return 0; }
  # unmount and lock the unlocked BitLocker drive if it is open
  local holder
  for holder in $(lsblk -nro NAME,TYPE "$dev" | awk '$2=="crypt" {print $1}'); do
    sudo umount "/dev/mapper/$holder" 2>/dev/null || true
    sudo cryptsetup close "$holder" || { echo "Could not close the Windows drive; close apps using it and retry."; return 1; }
  done
  sudo umount "$dev" 2>/dev/null || true
  pkgs btrfs-progs
  sudo wipefs -a "$dev"
  echo "Now choose your Home password (you will type it twice; it is asked at every start-up)."
  sudo cryptsetup luksFormat --type luks2 --label "Sasy Home" "$dev"
  sudo cryptsetup open "$dev" sasy-home
  # Btrfs, so the old home partition (p7) can be added to it later (step spare-to-home) without moving anything
  sudo mkfs.btrfs -f -L Home /dev/mapper/sasy-home
  fi
  local mnt=/mnt/sasy-newhome
  if [ "$resume" = yes ] && [ ! -e /dev/mapper/sasy-home ]; then
    echo "Type your Home password to open the new drive:"
    sudo cryptsetup open "$dev" sasy-home
  fi
  # an earlier run may have stopped between "encrypt" and "make the filesystem"
  [ "$(sudo blkid -s TYPE -o value /dev/mapper/sasy-home)" = btrfs ] || sudo mkfs.btrfs -f -L Home /dev/mapper/sasy-home
  sudo mkdir -p "$mnt"
  findmnt -n "$mnt" >/dev/null || sudo mount /dev/mapper/sasy-home "$mnt"
  # caches in their own subvolume, so home snapshots (step backup) skip them and stay small
  sudo mkdir -p "$mnt/$USER"
  sudo btrfs subvolume show "$mnt/$USER/.cache" >/dev/null 2>&1 || sudo btrfs subvolume create "$mnt/$USER/.cache" >/dev/null
  echo "Copying your home (a few minutes; a second run only copies what changed)..."
  local rc=0
  sudo rsync -aHAXS --numeric-ids --delete --info=progress2 /home/ "$mnt"/ || rc=$?
  # 23/24 = a few files changed or vanished while copying (normal on a running desktop); the check below decides
  case "$rc" in 0|23|24) ;; *) echo "The copy failed (rsync $rc). /home was NOT switched."; sudo umount "$mnt"; sudo cryptsetup close sasy-home; return 1 ;; esac
  # complete? ask rsync what still differs (a file count is wrong here: ~/.cache is a separate Btrfs subvolume)
  local left; left="$(sudo rsync -aHAXSn --numeric-ids --delete --itemize-changes /home/ "$mnt"/ | grep -c '^[<>ch*]' || true)"
  if [ "$left" -gt 30 ]; then
    echo "The copy is not complete yet ($left items still differ). /home was NOT switched; your current home is unchanged."
    echo "Close all apps and run this step again: it continues where it stopped."
    sudo umount "$mnt"; sudo cryptsetup close sasy-home; return 1
  fi
  sudo umount "$mnt"; sudo rmdir "$mnt"
  sudo cryptsetup close sasy-home
  # switch: the encrypted drive becomes /home, the old one becomes /spare (both remembered in a backup)
  local luks; luks="$(sudo cryptsetup luksUUID "$dev")"
  sudo cp /etc/fstab /etc/fstab.before-sasy-home
  [ -f /etc/crypttab ] && sudo cp /etc/crypttab /etc/crypttab.before-sasy-home
  sudo grep -q '^sasy-home ' /etc/crypttab 2>/dev/null || echo "sasy-home UUID=$luks none luks" | sudo tee -a /etc/crypttab >/dev/null
  sudo awk 'BEGIN{OFS="\t"} !/^#/ && $2=="/home" {$2="/spare"; $4=$4",nofail"} {print}' /etc/fstab.before-sasy-home \
    | sudo tee /etc/fstab >/dev/null
  echo "/dev/mapper/sasy-home	/home	btrfs	rw,noatime,x-systemd.device-timeout=0	0 0" | sudo tee -a /etc/fstab >/dev/null
  sudo mkdir -p /spare
  sudo findmnt --verify --tab-file /etc/fstab >/dev/null 2>&1 || echo "note: findmnt reports something about fstab; tell Claude before restarting"
  sudo systemctl daemon-reload
  # mark p3 as a Linux partition (type and name only; its place and size do not change)
  local disk num
  disk="/dev/$(lsblk -no PKNAME "$dev")"; num="$(cat "/sys/class/block/$(basename "$dev")/partition")"
  sudo sfdisk --part-type "$disk" "$num" 0FC63DAF-8483-4772-8E79-3D69D8477DE4
  sudo sfdisk --part-label "$disk" "$num" "Sasy Home"
  sudo partprobe "$disk" 2>/dev/null || true
  sudo grub-mkconfig -o /boot/grub/grub.cfg >/dev/null 2>&1 || echo "note: could not refresh the start-up menu"
  echo "Done. Restart now. At start-up, type your Home password; then log in as usual."
  echo "If start-up ever stops with an error BEFORE you ran spare-to-home: log in at the emergency prompt with the"
  echo "root password and run:  cp /etc/fstab.before-sasy-home /etc/fstab; sed -i '/^sasy-home /d' /etc/crypttab; reboot"
  echo "That brings your old home back (it is untouched on p7 until spare-to-home)."
}
step_firewall() {
  say "Sasy firewall: blocks unasked connections coming in; everything going out always works"
  echo "  Always allowed in: replies to what you do, Wi-Fi setup, ping, KDE Connect, your hotspot's phones."
  echo "  On networks you mark as HOME, also from devices on that network: printers and casting, dev servers"
  echo "  (3000, 5173, 8000, 8080), Steam Remote Play and LAN games, and ports you add (sasy-firewall allow <port>)."
  echo "  On every other network (PUBLIC): those extras are blocked. New networks start as Public; switch in the"
  echo "  control centre (Network tile). Need everything open for a moment? sudo sasy-firewall off-for 30"
  echo "  Privacy: LLMNR off (spoofable name lookup), encrypted DNS when the server offers it, private IPv6 addresses."
  echo "  Undo: sudo systemctl disable --now sasy-firewall"
  ask "Turn it on?" || return 0
  sudo install -m 755 -o root -g root "$REPO/system/sasy-firewall" /usr/local/bin/sasy-firewall
  sudo install -m 644 -o root -g root "$REPO/system/sasy-firewall.service" /etc/systemd/system/sasy-firewall.service
  sudo install -m 755 -o root -g root "$REPO/system/90-sasy-firewall" /etc/NetworkManager/dispatcher.d/90-sasy-firewall
  sudo rm -f /etc/sasy/firewall.nft
  sudo mkdir -p /etc/systemd/resolved.conf.d /etc/NetworkManager/conf.d
  printf '[Resolve]\nLLMNR=no\nDNSOverTLS=opportunistic\n' | sudo tee /etc/systemd/resolved.conf.d/sasy.conf >/dev/null
  printf '[connection]\nipv6.ip6-privacy=2\n' | sudo tee /etc/NetworkManager/conf.d/sasy-privacy.conf >/dev/null
  local tmp; tmp="$(mktemp)"
  echo "$USER ALL=(root) NOPASSWD: /usr/local/bin/sasy-firewall status, /usr/local/bin/sasy-firewall home, /usr/local/bin/sasy-firewall public" > "$tmp"
  if sudo visudo -cf "$tmp" >/dev/null; then sudo install -m 440 -o root -g root "$tmp" /etc/sudoers.d/zz-sasy-firewall
  else echo "sudoers rule failed its check, not installed"; fi
  rm -f "$tmp"
  sudo systemctl daemon-reload
  sudo systemctl enable sasy-firewall.service
  sudo systemctl restart systemd-resolved
  if ask "Is the Wi-Fi you are on now your own home network (trusted)?"; then sudo /usr/local/bin/sasy-firewall home
  else sudo /usr/local/bin/sasy-firewall public; fi
  sudo systemctl start sasy-firewall.service
  sudo /usr/local/bin/sasy-firewall status
  if ping -c 1 -W 3 1.1.1.1 >/dev/null 2>&1; then echo "Check: internet still works."; else echo "Check: no ping reply; if the internet is broken run: sudo systemctl stop sasy-firewall, and tell Claude."; fi
}
step_tidy() {
  say "One of each app, and no service drives in Files"
  echo "  - removes Thunar (the second file manager; Files/Dolphin stays) and its 6 small helper packages"
  echo "  - hides the laptop's internal partitions (Windows, recovery, RESTORE, MyASUS, the old home) from Files."
  echo "    Hidden only, nothing on them is touched. USB sticks still show. Undo: delete /etc/udev/rules.d/99-sasy-hide-drives.rules"
  echo "  - cleans pacman's download cache every week, keeping the last 2 versions (keeps the system partition small)"
  ask "Do it?" || return 0
  if pacman -Qq thunar >/dev/null 2>&1; then sudo pacman -Rns thunar; fi
  # keep the 50 GB system partition lean: pacman keeps every old package forever otherwise (3.4 GB on 8 Dec)
  pkgs pacman-contrib
  echo "PACCACHE_ARGS='-k2'" | sudo tee /etc/conf.d/pacman-contrib >/dev/null
  sudo systemctl enable --now paccache.timer
  sudo paccache -rk2
  sudo install -m 644 -o root -g root "$REPO/system/99-sasy-hide-drives.rules" /etc/udev/rules.d/99-sasy-hide-drives.rules
  sudo udevadm control --reload
  sudo udevadm trigger --subsystem-match=block --action=change
  echo "Done. Reopen Files to see the clean list."
}
step_spare_to_home() {
  say "Add the old home partition (p7, 72 GB) to your home: one ~395 GB home"
  local id="483c1cff-b8b8-430f-9dec-ca341a8e96cb"           # p7, by its unique ID
  local part="/dev/disk/by-partuuid/$id" dev
  [ -e "$part" ] || { echo "p7 not found. Nothing changed."; return 0; }
  dev="$(readlink -f "$part")"
  # only after windows-to-home worked: /home must be the encrypted Btrfs home, and p7 must no longer be /home
  [ "$(findmnt -no FSTYPE /home)" = btrfs ] && findmnt -no SOURCE /home | grep -q sasy-home \
    || { echo "Run windows-to-home first and restart (your home must be on the new drive). Nothing changed."; return 1; }
  if findmnt -no SOURCE /home | grep -q "$(basename "$dev")"; then echo "p7 is still your home. Nothing changed."; return 1; fi
  if sudo btrfs filesystem show /home 2>/dev/null | grep -q 'sasy-home2'; then echo "Already done (p7 is part of your home)."; return 0; fi
  local resume=no
  if sudo cryptsetup isLuks "$dev" 2>/dev/null; then
    resume=yes
    echo "  p7 is already encrypted but not yet part of your home (an earlier run stopped). Finishing that now."
  else
    echo "  This ERASES the old copy of your home on p7 (your real home is on the new drive and is not touched)"
    echo "  and adds the 72 GB to your home. Use the SAME password as your Home drive, so start-up asks only once."
    echo "  KEPT, not touched: p1, p2, p4 recovery, p5 RESTORE, p6 MyASUS, p8 /, and your home's files."
    local typed
    read -r -p "Type ADD SPARE to continue: " typed
    [ "$typed" = "ADD SPARE" ] || { echo "Not confirmed. Nothing changed."; return 0; }
    sudo umount /spare 2>/dev/null || true
    sudo cp /etc/fstab /etc/fstab.before-sasy-spare
    sudo awk '!( !/^#/ && $2=="/spare" )' /etc/fstab.before-sasy-spare | sudo tee /etc/fstab >/dev/null
    sudo rmdir /spare 2>/dev/null || true
    sudo systemctl daemon-reload
    # luksFormat asks "Are you sure? (Type YES)" itself; nothing is wiped before you answer
    sudo cryptsetup luksFormat --type luks2 --label "Sasy Home 2" "$dev"
  fi
  [ -e /dev/mapper/sasy-home2 ] || sudo cryptsetup open "$dev" sasy-home2
  local luks; luks="$(sudo cryptsetup luksUUID "$dev")"
  sudo grep -q '^sasy-home2 ' /etc/crypttab || echo "sasy-home2 UUID=$luks none luks" | sudo tee -a /etc/crypttab >/dev/null
  # Btrfs swap files only work on a one-drive home: the page file (memory step) goes, compressed memory stays
  if [ -f /home/.swap/swapfile ]; then
    sudo swapoff /home/.swap/swapfile 2>/dev/null || true
    sudo sed -i '\#^/home/.swap/swapfile #d' /etc/fstab
    sudo btrfs subvolume delete /home/.swap
    echo "Note: the 16 GB page file was removed (Btrfs cannot keep one on two drives); compressed memory stays."
  fi
  sudo btrfs device add -f /dev/mapper/sasy-home2 /home
  sudo sfdisk --part-type "/dev/$(lsblk -no PKNAME "$dev")" "$(cat "/sys/class/block/$(basename "$dev")/partition")" 0FC63DAF-8483-4772-8E79-3D69D8477DE4
  sudo sfdisk --part-label "/dev/$(lsblk -no PKNAME "$dev")" "$(cat "/sys/class/block/$(basename "$dev")/partition")" "Sasy Home 2"
  # the old "bring the old home back" file no longer works (the old home is gone): put it out of the way
  [ -f /etc/fstab.before-sasy-home ] && sudo mv /etc/fstab.before-sasy-home /etc/fstab.old-home-gone
  df -h /home | tail -n 1
  echo "Done. Your home is now one drive of about 395 GB. Start-up asks your password once (same for both parts)."
}
step_backup() {
  say "Small automatic backups (after windows-to-home): home snapshots + daily system settings"
  [ "$(findmnt -no FSTYPE /home)" = btrfs ] || { echo "Run windows-to-home first (home must be Btrfs). Nothing changed."; return 1; }
  echo "  - home snapshots with snapper: every hour (keeps 6), daily (7), weekly (4); only changes take space;"
  echo "    caches are left out. Restore: open /home/.snapshots/<number>/snapshot in Files and copy back."
  echo "  - daily system backup: /etc and your app list into ~/.local/share/sasy/system-backup (a few MB, last 7)"
  echo "  - protects against mistakes and bad updates, not against the disk failing: copy important files off the laptop too"
  ask "Set it up?" || return 0
  pkgs snapper
  if ! sudo snapper list-configs 2>/dev/null | grep -q '^home '; then sudo snapper -c home create-config /home; fi
  sudo snapper -c home set-config TIMELINE_CREATE=yes TIMELINE_CLEANUP=yes TIMELINE_LIMIT_HOURLY=6 \
    TIMELINE_LIMIT_DAILY=7 TIMELINE_LIMIT_WEEKLY=4 TIMELINE_LIMIT_MONTHLY=0 TIMELINE_LIMIT_YEARLY=0 \
    NUMBER_LIMIT=10 "ALLOW_USERS=$USER" SYNC_ACL=yes
  sudo systemctl enable --now snapper-timeline.timer snapper-cleanup.timer
  sudo install -m 755 -o root -g root "$REPO/system/sasy-system-backup" /usr/local/bin/sasy-system-backup
  sudo install -m 644 -o root -g root "$REPO/system/sasy-system-backup.service" /etc/systemd/system/
  sudo install -m 644 -o root -g root "$REPO/system/sasy-system-backup.timer" /etc/systemd/system/
  sudo systemctl daemon-reload
  sudo systemctl enable --now sasy-system-backup.timer
  sudo systemctl start sasy-system-backup.service
  sudo snapper -c home create -d "first Sasy snapshot"
  snapper -c home list | tail -n 3
  ls -lh "$HOME/.local/share/sasy/system-backup" | tail -n 3
  echo "Done. Backups now run by themselves."
}
step_files() {
  say "Files add-ons (about 6 MB download)"
  echo "  - thumbnails for videos, PDFs and documents (ffmpegthumbs, kdegraphics-thumbnailers)"
  echo "  - Git status on code folders, and more Files plugins (dolphin-plugins)"
  echo "  - safe admin mode: right-click a system folder > Open as Administrator (kio-admin)"
  echo "  - disk map: see what fills your drive (filelight)"
  echo "  - Google Drive inside Files (kio-gdrive; sign in under Settings > Online Accounts)"
  echo "  - KDE Connect: send files to/from your phone, shared clipboard, phone notifications (install"
  echo "    KDE Connect on the phone). It needs ports 1714-1764 open on the firewall; we add that when we design it."
  ask "Install them?" || return 0
  pkgs ffmpegthumbs kdegraphics-thumbnailers dolphin-plugins kio-admin filelight kio-gdrive kaccounts-providers kdeconnect
  echo "Done. Close Files and open it again to see thumbnails and the new options."
}
step_protect() {
  say "Malware protection: download scanner, security-hole check, rootkit check (about 190 MB)"
  echo "  - ClamAV: every new file in Downloads is scanned (result in the island; threats go to quarantine in"
  echo "    ~/.local/share/sasy/quarantine); right-click > Scan for Viruses in Files; virus lists update daily."
  echo "    Light mode: no always-on scanner. Each scan loads the virus list first (about 20 seconds)."
  echo "  - arch-audit: weekly, tells you when an update fixes a known security hole in an installed app"
  echo "  - rkhunter: weekly rootkit check in the background; you only hear about NEW warnings"
  ask "Set it up?" || return 0
  pkgs clamav arch-audit rkhunter
  sudo systemctl stop clamav-freshclam.service 2>/dev/null || true
  echo "Downloading the virus lists (about 250 MB, once)..."
  sudo freshclam || echo "note: the first download failed; it retries by itself"
  sudo systemctl enable --now clamav-freshclam.service
  sudo install -m 755 -o root -g root "$REPO/system/sasy-rkhunter" /usr/local/bin/sasy-rkhunter
  sudo install -m 644 -o root -g root "$REPO/system/sasy-rkhunter.service" "$REPO/system/sasy-rkhunter.timer" /etc/systemd/system/
  sudo systemctl daemon-reload
  sudo rkhunter --propupd >/dev/null 2>&1 || true
  echo "First rootkit check (a minute or two; it sets the baseline)..."
  sudo /usr/local/bin/sasy-rkhunter baseline
  sudo systemctl enable --now sasy-rkhunter.timer
  cat /var/lib/sasy/rkhunter.status
  if ls /var/lib/clamav/*.c[lv]d >/dev/null 2>&1; then echo "Check: virus lists are installed."; else echo "Check: virus lists missing, tell Claude."; fi
  echo "Done. Test it: download any file; in about 25 seconds the island says \"Download is clean\"."
}
step_hardware() {
  say "Hardware extras: camera app, Wi-Fi country rules, check tools (about 15 MB)"
  echo "  - Kamoso: a camera app (your webcam's driver already works)"
  echo "  - wireless-regdb: the Wi-Fi country rules that were missing; sets your country so 5 GHz works fully"
  echo "  - usbutils, libva-utils: small tools the hardware check uses (USB list, GPU video decoding)"
  ask "Install them?" || return 0
  pkgs kamoso wireless-regdb usbutils libva-utils
  local cc
  read -r -p "Your country, two letters (IN = India) [IN]: " cc
  cc="$(printf '%s' "${cc:-IN}" | tr '[:lower:]' '[:upper:]')"
  if printf '%s' "$cc" | grep -qx '[A-Z][A-Z]'; then
    echo "WIRELESS_REGDOM=\"$cc\"" | sudo tee /etc/conf.d/wireless-regdom >/dev/null
    echo "options cfg80211 ieee80211_regdom=$cc" | sudo tee /etc/modprobe.d/sasy-wifi-country.conf >/dev/null
    sudo iw reg set "$cc" || true
  fi
  "$HOME/.local/bin/sasy-hardware" || true
  echo "The Wi-Fi country fully applies after the next restart."
}
step_store() {
  say "App store and runners: install and run every kind of app"
  echo "  - Discover: the app store (Flathub apps, installed for you on the big home drive); replaces the old"
  echo "    \"Software\" app (gnome-software), so there is one store"
  echo "  - Bottles (from Flathub): runs Windows programs (.exe, .msi); double-click one to open it there"
  echo "  - fuse2: lets AppImage files start directly; gamemode: games get full CPU/GPU priority"
  echo "  Already working without this step: sasy-get <name> (searches Arch, Flathub and AUR), and the start"
  echo "  menu's \"Install ...\" row."
  ask "Set it up?" || return 0
  pkgs discover flatpak-kcm fuse2 gamemode
  if pacman -Qq gnome-software >/dev/null 2>&1; then sudo pacman -Rns gnome-software || true; fi
  flatpak remote-add --user --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  echo "Installing Bottles (about 1.5 GB with its parts, into your home)..."
  flatpak install --user -y flathub com.usebottles.bottles || echo "note: Bottles did not install; try later: flatpak install --user flathub com.usebottles.bottles"
  # Bottles must be able to see the .exe you double-click (its sandbox only sees Downloads otherwise)
  flatpak override --user --filesystem=home com.usebottles.bottles 2>/dev/null || true
  echo
  echo "  Optional: Steam, for Windows games (Proton). It needs Arch's 32-bit library store (multilib) and a full"
  echo "  system update so the 32-bit NVIDIA parts match your driver (about 1 GB on the system drive; games go in home)."
  if ask "Install Steam too?"; then
    sudo sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' /etc/pacman.conf
    sudo pacman -Syu --needed steam lib32-nvidia-utils lib32-gamemode
  fi
  echo "Done. Open \"App Store\" from the start menu, or type an app name there and pick \"Install ...\"."
}
step_fixes() {
  say "Safety fixes from the code review (safe to run again)"
  echo "  1. Start-up waits for your Home password as long as you need (it gave up after 90 seconds, which"
  echo "     would drop you to an emergency prompt). One line in /etc/fstab changes; a copy is kept."
  echo "  2. The daily system backup becomes root-only: it holds password hashes and saved Wi-Fi passwords and was"
  echo "     readable in your home folder. Old home snapshots that contain it are deleted (they are hours old)."
  echo "  3. Firewall: after 'off-for', it returns to the rules of the network you are on at that moment."
  ask "Apply them?" || return 0
  if [ "$(findmnt -no SOURCE /home)" = /dev/mapper/sasy-home ] && ! grep -q '^/dev/mapper/sasy-home' /etc/fstab; then
    sudo cp /etc/fstab /etc/fstab.before-sasy-fixes
    sudo sed -i -E 's|^UUID=[0-9a-fA-F-]+[[:space:]]+/home[[:space:]]+btrfs[[:space:]]+[^[:space:]]+|/dev/mapper/sasy-home\t/home\tbtrfs\trw,noatime,x-systemd.device-timeout=0|' /etc/fstab
    if grep -q '^/dev/mapper/sasy-home[[:space:]]/home' /etc/fstab && sudo findmnt --verify --tab-file /etc/fstab >/dev/null 2>&1; then
      sudo systemctl daemon-reload; echo "Check: start-up now waits for the password."
    else
      sudo cp /etc/fstab.before-sasy-fixes /etc/fstab; echo "Check failed: /etc/fstab was put back unchanged. Tell Claude."
    fi
  else echo "Start-up wait: already fine."; fi
  if [ -f /usr/local/bin/sasy-system-backup ]; then
    sudo install -m 755 -o root -g root "$REPO/system/sasy-system-backup" /usr/local/bin/sasy-system-backup
    sudo systemctl start sasy-system-backup.service
    rm -f "$HOME/.local/share/sasy/system-backup"/etc-*.tar.zst
    if sudo snapper list-configs 2>/dev/null | grep -q '^home '; then
      local ids; ids="$(sudo snapper -c home list --columns number 2>/dev/null | grep -E '^ *[0-9]+' | tr -d ' ' | grep -vx 0 | paste -sd' ')"
      # shellcheck disable=SC2086
      [ -n "$ids" ] && sudo snapper -c home delete --sync $ids
      sudo snapper -c home create -d "after safety fixes"
    fi
    sudo ls -l /var/lib/sasy/system-backup | tail -n 2
  fi
  if [ -f /usr/local/bin/sasy-firewall ]; then
    sudo install -m 755 -o root -g root "$REPO/system/sasy-firewall" /usr/local/bin/sasy-firewall
    sudo /usr/local/bin/sasy-firewall apply >/dev/null && echo "Check: firewall updated."
  fi
  echo "Done."
}
# the Sasy start-up screen files (layer/boot/sasy, made by layer/boot/make-boot.sh) -> Plymouth, plus its ending
# helper and real pixels on big screens. Used by boot-screen (= boot-animation) and boot-look.
install_boot_theme() {
  local B="$REPO/layer/boot/sasy" f
  for f in sasy.plymouth sasy.script hd/loop-000.png qhd/loop-000.png uhd/loop-000.png; do
    [ -f "$B/$f" ] || { echo "The start-up pictures are missing ($f): run layer/boot/make-boot.sh first. Nothing changed."; return 1; }
  done
  grep -q '^fun places()$' "$B/sasy.script" || { echo "sasy.script has no places: run layer/boot/make-boot.sh first. Nothing changed."; return 1; }
  pkgs plymouth
  sudo rm -rf /usr/share/plymouth/themes/sasy
  sudo install -d /usr/share/plymouth/themes/sasy
  sudo cp -r "$B/." /usr/share/plymouth/themes/sasy/
  sudo chmod -R a+rX /usr/share/plymouth/themes/sasy
  # big screens: real pixels (Plymouth would otherwise draw everything twice as big on 4K, and blurry)
  sudo touch /etc/plymouth/plymouthd.conf
  sudo grep -q '^\[Daemon\]' /etc/plymouth/plymouthd.conf || printf '[Daemon]\n' | sudo tee -a /etc/plymouth/plymouthd.conf >/dev/null
  if sudo grep -q '^DeviceScale=' /etc/plymouth/plymouthd.conf; then sudo sed -i 's/^DeviceScale=.*/DeviceScale=1/' /etc/plymouth/plymouthd.conf
  else sudo sed -i '/^\[Daemon\]/a DeviceScale=1' /etc/plymouth/plymouthd.conf; fi
  # the ending: just before the password screen, the loader closes into one circle (~1 s; the old two-step
  # theme's ending took about the same)
  sudo install -d /opt/sasy /etc/systemd/system/plymouth-quit.service.d
  sudo tee /opt/sasy/plymouth-ending >/dev/null <<'PE'
#!/bin/sh
# Sasy: let the start-up screen play its ending before the password screen (run by plymouth-quit.service)
plymouth --ping 2>/dev/null || exit 0
plymouth update --status=sasy-ending
sleep 1.2
PE
  sudo chmod 755 /opt/sasy/plymouth-ending
  printf '[Service]\nExecStartPre=-/opt/sasy/plymouth-ending\n' | sudo tee /etc/systemd/system/plymouth-quit.service.d/sasy-ending.conf >/dev/null
  sudo systemctl daemon-reload
  sudo plymouth-set-default-theme sasy
}
step_boot_animation() {
  say "Start-up screen: SASY in warm colours, a soft glow and the Luma loader (the design you approved on 10 Dec)"
  echo "  From the power button to the password screen, and when shutting down. Sharp on any screen size. It follows"
  echo "  the real start-up; at the end the loader closes into one circle (about 1 s). If Home ever needs its"
  echo "  password, a calm field is shown on the same screen."
  echo "  What changes: plymouth in the start-up image (with the graphics driver); 'splash' and quiet words on the"
  echo "  kernel line; the boot menu is hidden (2 seconds; hold Esc right after the ASUS logo to see it)."
  echo "  Safety: today's working start-up image is kept as 'fallback' in the boot menu > Advanced options,"
  echo "  and copies of the changed files are kept (*.before-sasy-boot). Undo: ./sasy-root.sh boot-animation-undo"
  ask "Set it up?" || return 0
  install_boot_theme || return 1
  # safety net: the start-up image that works today stays available as the "fallback" boot entry
  [ -f /boot/initramfs-linux-fallback.img ] || sudo cp /boot/initramfs-linux.img /boot/initramfs-linux-fallback.img
  [ -f /etc/mkinitcpio.conf.before-sasy-boot ] || sudo cp /etc/mkinitcpio.conf /etc/mkinitcpio.conf.before-sasy-boot
  [ -f /etc/default/grub.before-sasy-boot ] || sudo cp /etc/default/grub /etc/default/grub.before-sasy-boot
  local conf_before; conf_before=$(mktemp); cp /etc/mkinitcpio.conf "$conf_before"
  if ! grep -Eq '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf; then
    if grep -Eq '^HOOKS=.*\bsystemd\b' /etc/mkinitcpio.conf; then sudo sed -i -E '/^HOOKS=/ s/\bsystemd\b/systemd plymouth/' /etc/mkinitcpio.conf
    else sudo sed -i -E '/^HOOKS=/ s/\budev\b/udev plymouth/' /etc/mkinitcpio.conf; fi
  fi
  grep -Eq '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf || { echo "Could not add plymouth to the start-up image settings. Nothing else changed."; return 1; }
  # the graphics driver must be in the start-up image so the screen can show early
  if grep -Eq '^MODULES=\(\)' /etc/mkinitcpio.conf; then
    sudo sed -i -E 's/^MODULES=\(\)/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' /etc/mkinitcpio.conf
  fi
  if ! sudo mkinitcpio -P; then
    echo "Building the start-up image failed. Putting the old settings back."
    sudo cp "$conf_before" /etc/mkinitcpio.conf
    sudo mkinitcpio -P || echo "IMPORTANT: rebuild failed too. Do NOT restart; tell Claude."
    return 1
  fi
  sudo lsinitcpio /boot/initramfs-linux.img | grep -q 'plymouth/themes/sasy/hd/loop-000.png' \
    && echo "Check: the new start-up screen is in the start-up image." || echo "Note: the pictures were not found in the start-up image."
  # kernel line: "splash" and no text (cursor, udev and status lines); quiet boot menu (no other system to look for)
  [ -f /etc/default/grub.before-sasy-boot ] || sudo cp /etc/default/grub /etc/default/grub.before-sasy-boot
  local w
  for w in splash vt.global_cursor_default=0 rd.udev.log_level=3 systemd.show_status=auto; do
    grep -Eq "^GRUB_CMDLINE_LINUX_DEFAULT=.*(\"| )${w//./\\.}(\"| )" /etc/default/grub || \
      sudo sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=\")([^\"]*)\"/\\1\\2 $w\"/" /etc/default/grub
  done
  sudo sed -i -E 's/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=2/; s/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=hidden/; s/^GRUB_DISABLE_OS_PROBER=.*/GRUB_DISABLE_OS_PROBER=true/' /etc/default/grub
  grep '^GRUB_CMDLINE_LINUX_DEFAULT=' /etc/default/grub
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  if sudo grep -q 'fallback' /boot/grub/grub.cfg; then echo "Check: the fallback entry is in the boot menu."; else echo "Note: no fallback entry was made."; fi
  echo "Done. Restart to see it."
  echo "If start-up ever hangs: hold Esc after the ASUS logo > Advanced options > the 'fallback initramfs' line."
  echo "Then run ./sasy-root.sh boot-animation-undo."
}
step_boot_polish() {
  say "Smoother start-up: one password, no text, no black flashes, your emblem as your picture"
  echo "  1. Home is unlocked by the laptop's security chip (TPM 2.0), so you type only your login password."
  echo "     Home stays encrypted: taken out of this laptop, the drive cannot be read. Your Home password keeps"
  echo "     working as a backup (it is asked if the chip ever says no, e.g. after a BIOS update)."
  echo "     You type your Home password once now, to allow the chip."
  echo "  2. No 'Loading Linux...' text and no blinking cursor at start-up."
  echo "  3. The login screen runs on Wayland like Sasy (no black flash when it starts), with your emblem as"
  echo "     your profile picture."
  echo "  Safety: copies of every changed file are kept (*.before-sasy-polish). Undo: ./sasy-root.sh boot-polish-undo"
  ask "Set it up?" || return 0
  # --- 1. the chip unlocks Home
  local line dev
  line=$(sudo awk '$1=="sasy-home"' /etc/crypttab)
  [ -n "$line" ] || { echo "sasy-home is not in /etc/crypttab. Nothing changed."; return 1; }
  dev=$(echo "$line" | awk '{print $2}'); case "$dev" in UUID=*) dev="/dev/disk/by-uuid/${dev#UUID=}";; esac
  [ -f /etc/crypttab.before-sasy-polish ] || sudo cp /etc/crypttab /etc/crypttab.before-sasy-polish
  if sudo cryptsetup luksDump "$dev" | grep -q 'systemd-tpm2'; then echo "The chip is already allowed."
  else
    echo "Type your Home (disk) password:"
    sudo systemd-cryptenroll --tpm2-device=auto --tpm2-pcrs=7 "$dev" || { echo "The chip could not be set up. Nothing else changed."; return 1; }
  fi
  sudo awk 'BEGIN{OFS="\t"} $1=="sasy-home" && $4 !~ /tpm2-device/ { if ($3=="") $3="none"; $4 = ($4=="" ? "tpm2-device=auto" : $4",tpm2-device=auto") } {print}' \
    /etc/crypttab | sudo tee /etc/crypttab.new >/dev/null && sudo mv /etc/crypttab.new /etc/crypttab
  sudo awk '$1=="sasy-home"' /etc/crypttab
  # --- 2. no text: the boot menu's "Loading Linux / initial ramdisk" lines, and kernel messages + cursor
  sudo install -d /opt/sasy
  sudo tee /opt/sasy/grub-quiet >/dev/null <<'GQ'
#!/bin/sh
# Sasy: the boot menu does not print "Loading Linux ..." (re-applied after grub updates by a pacman hook)
sed -i '/^[[:space:]]*echo[[:space:]].*echo "\$message" | grub_quote/d' /etc/grub.d/10_linux
GQ
  sudo chmod 755 /opt/sasy/grub-quiet
  [ -f /etc/grub.d/10_linux.before-sasy-polish ] || sudo cp /etc/grub.d/10_linux /etc/grub.d/10_linux.before-sasy-polish
  sudo /opt/sasy/grub-quiet
  sudo install -d /etc/pacman.d/hooks
  printf '[Trigger]\nOperation = Install\nOperation = Upgrade\nType = Package\nTarget = grub\n\n[Action]\nDescription = Sasy: quiet boot menu\nWhen = PostTransaction\nExec = /bin/sh -c "/opt/sasy/grub-quiet && grub-mkconfig -o /boot/grub/grub.cfg"\n' |
    sudo tee /etc/pacman.d/hooks/sasy-grub-quiet.hook >/dev/null
  [ -f /etc/default/grub.before-sasy-polish ] || sudo cp /etc/default/grub /etc/default/grub.before-sasy-polish
  for w in vt.global_cursor_default=0 rd.udev.log_level=3 systemd.show_status=auto; do
    grep -Eq "^GRUB_CMDLINE_LINUX_DEFAULT=.*${w//./\\.}" /etc/default/grub || \
      sudo sed -i -E "s/^(GRUB_CMDLINE_LINUX_DEFAULT=\")([^\"]*)\"/\\1\\2 $w\"/" /etc/default/grub
  done
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  sudo grep -c 'Loading Linux' /boot/grub/grub.cfg | sed 's/^/Loading lines left in the boot menu (should be 0): /'
  # --- 3. login screen on Wayland, with your picture
  [ -f /etc/sddm.conf.d/10-wayland.conf ] || printf '[General]\nDisplayServer=wayland\nGreeterEnvironment=QT_WAYLAND_SHELL_INTEGRATION=layer-shell\n\n[Wayland]\nCompositorCommand=kwin_wayland --drm --no-lockscreen --no-global-shortcuts --locale1\n' |
    sudo tee /etc/sddm.conf.d/10-wayland.conf >/dev/null
  if [ -f "$HOME/.local/share/sasy/avatar.png" ]; then
    sudo install -d /var/lib/AccountsService/icons /var/lib/AccountsService/users
    sudo install -m 644 "$HOME/.local/share/sasy/avatar.png" "/var/lib/AccountsService/icons/$USER"
    if sudo test -f "/var/lib/AccountsService/users/$USER" && sudo grep -q '^Icon=' "/var/lib/AccountsService/users/$USER"; then
      sudo sed -i "s|^Icon=.*|Icon=/var/lib/AccountsService/icons/$USER|" "/var/lib/AccountsService/users/$USER"
    elif sudo test -f "/var/lib/AccountsService/users/$USER"; then
      echo "Icon=/var/lib/AccountsService/icons/$USER" | sudo tee -a "/var/lib/AccountsService/users/$USER" >/dev/null
    else printf '[User]\nIcon=/var/lib/AccountsService/icons/%s\n' "$USER" | sudo tee "/var/lib/AccountsService/users/$USER" >/dev/null; fi
  fi
  echo "Done. Restart: no Home password this time, only your login password."
  echo "If the login screen does not appear: press Ctrl+Alt+F3, log in there, run ./sasy-root.sh boot-polish-undo"
}
step_boot_polish_undo() {
  say "Undo the smoother start-up (Home password asked again at start-up; login screen back on X11)"
  ask "Undo it?" || return 0
  [ -f /etc/crypttab.before-sasy-polish ] && sudo cp /etc/crypttab.before-sasy-polish /etc/crypttab
  local dev; dev=$(sudo awk '$1=="sasy-home"{print $2}' /etc/crypttab); case "$dev" in UUID=*) dev="/dev/disk/by-uuid/${dev#UUID=}";; esac
  [ -n "$dev" ] && sudo systemd-cryptenroll --wipe-slot=tpm2 "$dev"
  sudo rm -f /etc/sddm.conf.d/10-wayland.conf /etc/pacman.d/hooks/sasy-grub-quiet.hook
  [ -f /etc/grub.d/10_linux.before-sasy-polish ] && sudo cp /etc/grub.d/10_linux.before-sasy-polish /etc/grub.d/10_linux
  [ -f /etc/default/grub.before-sasy-polish ] && sudo cp /etc/default/grub.before-sasy-polish /etc/default/grub
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  echo "Done. Restart to get the old way back."
}
step_boot_look() {
  say "Update the start-up look: the SASY start-up screen, then the Sasy password screen"
  echo "  1. Start-up screen: SASY in warm colours, a soft glow and the Luma loader (follows the real loading)."
  echo "  2. Password screen: the Sasy theme (the emblem glides into place; your password charges a sword). NumLock on."
  echo "  Needs: ./sasy-root.sh boot-animation was done before. Undo of the password screen: ./sasy-root.sh boot-look-undo"
  ask "Set it up?" || return 0
  [ -f "$REPO/layer/sddm/sasy/emblem.png" ] || { echo "layer/sddm/sasy/emblem.png is missing. Nothing changed."; return 1; }
  # 1. start-up screen
  install_boot_theme || return 1
  sudo mkinitcpio -P || { echo "IMPORTANT: building the start-up image failed. Do NOT restart; tell Claude."; return 1; }
  # 2. password screen
  local len old
  old=$(sed -n 's/^passLength=//p' /usr/share/sddm/themes/sasy/theme.conf.user 2>/dev/null | head -1)
  echo
  echo "  The sword on the password screen can be FULL exactly at your password's last character."
  echo "  For that, type how many characters your login password has (only the number is kept, never the password)."
  echo "  Note: someone watching you type could then see the length. Press Enter alone to skip${old:+ (now: $old)}."
  read -r -p "  Number of characters: " len
  case "$len" in ''|*[!0-9]*) len="$old";; esac
  sudo rm -rf /usr/share/sddm/themes/sasy
  sudo mkdir -p /usr/share/sddm/themes/sasy
  sudo cp "$REPO"/layer/sddm/sasy/* /usr/share/sddm/themes/sasy/
  if [ -n "$len" ] && [ "$len" -gt 0 ] 2>/dev/null; then
    printf '[General]\npassLength=%s\n' "$len" | sudo tee /usr/share/sddm/themes/sasy/theme.conf.user >/dev/null
    echo "  The sword is full at $len characters."
  fi
  sudo chmod -R a+rX /usr/share/sddm/themes/sasy
  [ -f /etc/sddm.conf.d/sasy.conf.before-sasy-look ] || sudo cp /etc/sddm.conf.d/sasy.conf /etc/sddm.conf.d/sasy.conf.before-sasy-look 2>/dev/null || true
  printf '[Theme]\nCurrent=sasy\nCursorTheme=breeze_cursors\n' | sudo tee /etc/sddm.conf.d/sasy.conf >/dev/null
  printf '[General]\nNumlock=on\n' | sudo tee /etc/sddm.conf.d/20-numlock.conf >/dev/null     # NumLock on at the password screen
  echo "Done. Restart to see it."
  echo "If the password screen does not appear: Ctrl+Alt+F3, log in there, run ./sasy-root.sh boot-look-undo"
}
step_boot_look_undo() {
  say "Go back to the plain (Breeze) password screen"
  ask "Undo it?" || return 0
  printf '[Theme]\nCurrent=breeze\nCursorTheme=breeze_cursors\n' | sudo tee /etc/sddm.conf.d/sasy.conf >/dev/null
  echo "Done. The plain password screen is back at the next restart."
}
step_boot_animation_undo() {
  say "Remove the start-up screen and go back to the plain start-up"
  ask "Undo it?" || return 0
  # only what boot-animation added is taken back (an older undo restored whole files and lost boot-polish's lines)
  sudo sed -i -E '/^HOOKS=/ s/ plymouth\b//' /etc/mkinitcpio.conf
  sudo sed -i -E 's/^MODULES=\(nvidia nvidia_modeset nvidia_uvm nvidia_drm\)$/MODULES=()/' /etc/mkinitcpio.conf
  sudo sed -i -E '/^GRUB_CMDLINE_LINUX_DEFAULT=/ s/ splash\b//; s/^GRUB_TIMEOUT=.*/GRUB_TIMEOUT=5/; s/^GRUB_TIMEOUT_STYLE=.*/GRUB_TIMEOUT_STYLE=menu/' /etc/default/grub
  sudo rm -f /etc/systemd/system/plymouth-quit.service.d/sasy-ending.conf
  sudo systemctl daemon-reload
  sudo mkinitcpio -P
  sudo grub-mkconfig -o /boot/grub/grub.cfg
  echo "Done. The plain start-up is back (plymouth stays installed but unused)."
}
step_memory() {
  say "Memory like Windows: compressed memory + a page file, so a full memory slows apps down instead of freezing"
  echo "  1. compressed memory (zram, up to 8 GB): used first, fast, like Windows' memory compression"
  echo "  2. a 16 GB page file on your home drive (/home/.swap, encrypted with it, not in the snapshots)"
  echo "  3. Linux keeps the memory of running apps, so the screen does not stall when memory is full"
  echo "  Nothing closes your apps and there are no pop-ups. Undo: ./sasy-root.sh memory-undo"
  ask "Set it up?" || return 0
  pkgs zram-generator
  sudo tee /etc/systemd/zram-generator.conf >/dev/null <<'Z'
# Sasy memory: compressed swap in RAM, used before the page file
[zram0]
zram-size = min(ram / 2, 8192)
compression-algorithm = zstd
swap-priority = 100
Z
  # Arch wiki zram values; page-cluster 0 also suits the NVMe page file
  sudo tee /etc/sysctl.d/99-sasy-memory.conf >/dev/null <<'S'
# Sasy memory (zram first, then the page file)
vm.swappiness = 180
vm.watermark_boost_factor = 0
vm.watermark_scale_factor = 125
vm.page-cluster = 0
S
  # MGLRU: keep the last second of every app's working set in memory (stops the freeze when memory is full)
  echo 'w- /sys/kernel/mm/lru_gen/min_ttl_ms - - - - 1000' | sudo tee /etc/tmpfiles.d/sasy-memory.conf >/dev/null
  # the page file: its own Btrfs subvolume, so snapper's home snapshots skip it (an active swap file blocks them)
  if [ ! -f /home/.swap/swapfile ]; then
    [ -d /home/.swap ] || sudo btrfs subvolume create /home/.swap
    sudo btrfs filesystem mkswapfile --size 16g --uuid clear /home/.swap/swapfile
  fi
  grep -q '^/home/.swap/swapfile ' /etc/fstab || \
    echo '/home/.swap/swapfile none swap defaults,pri=10,nofail 0 0' | sudo tee -a /etc/fstab >/dev/null
  sudo systemctl daemon-reload
  sudo systemctl start systemd-zram-setup@zram0.service
  sudo swapon /home/.swap/swapfile 2>/dev/null || true
  sudo sysctl -q --system
  sudo systemd-tmpfiles --create /etc/tmpfiles.d/sasy-memory.conf
  echo; swapon --show; echo "kept-in-memory time: $(cat /sys/kernel/mm/lru_gen/min_ttl_ms) ms"
}
step_memory_undo() {
  say "Removing Sasy memory (compressed memory + page file)"
  ask "Undo it?" || return 0
  sudo swapoff /home/.swap/swapfile 2>/dev/null || true
  sudo sed -i '\#^/home/.swap/swapfile #d' /etc/fstab
  [ -d /home/.swap ] && sudo btrfs subvolume delete /home/.swap
  sudo swapoff /dev/zram0 2>/dev/null || true
  sudo systemctl stop systemd-zram-setup@zram0.service || true
  sudo rm -f /etc/systemd/zram-generator.conf /etc/sysctl.d/99-sasy-memory.conf /etc/tmpfiles.d/sasy-memory.conf
  sudo pacman -Rns --noconfirm zram-generator || true
  sudo sysctl -q -w vm.swappiness=60 vm.watermark_boost_factor=15000 vm.watermark_scale_factor=10 vm.page-cluster=3
  echo 0 | sudo tee /sys/kernel/mm/lru_gen/min_ttl_ms >/dev/null
  sudo systemctl daemon-reload
  echo "Done: no swap, normal memory settings."
}
step_keyboard() {
  say "Typing like a Mac: a held letter or number types once (no more \"ssssss\")"
  echo "  - Backspace, Delete, arrows, Space and symbols still repeat when held (after 0.5 s)"
  echo "  - copies two small keyboard files to /etc/xkb (KWin cannot read them from your home folder)"
  echo "  - switch it in Sasy Settings > Keyboard & Touchpad, or: sasy-typing letters repeat|norepeat"
  ask "Set it up?" || return 0
  sudo install -D -m 644 "$REPO/layer/xkb/rules/evdev" /etc/xkb/rules/evdev
  sudo install -D -m 644 "$REPO/layer/xkb/symbols/sasy" /etc/xkb/symbols/sasy
  "$HOME/.local/bin/sasy-typing" apply
  echo "Done. Log out and back in once (KWin only finds /etc/xkb when it starts); then a held letter types once."
}

step_keyboard_undo() {
  say "Removing the Sasy keyboard files (held letters repeat again)"
  ask "Undo it?" || return 0
  "$HOME/.local/bin/sasy-typing" letters repeat || true
  sudo rm -f /etc/xkb/rules/evdev /etc/xkb/symbols/sasy
  sudo rmdir /etc/xkb/rules /etc/xkb/symbols /etc/xkb 2>/dev/null || true
}

list() {
  cat <<'L'
Steps (run in this order, one at a time):
  1. ./sasy-root.sh drivers        GPU and ASUS tools, video decoding on the GPU, battery limit 80%
  2. ./sasy-root.sh adblock        built-in ad blocker + control-centre switch
  3. ./sasy-root.sh vpn            Cloudflare WARP VPN (switch already in the control centre)
  4. ./sasy-root.sh apps           everyday apps
  5. ./sasy-root.sh dev            coding and AI tools
  6. ./sasy-root.sh security       security learning tools
  7. ./sasy-root.sh security-big   Metasploit (optional, bigger)
  8. ./sasy-root.sh nosleep        turn sleep off everywhere (do this first: sleep never wakes)
  9. ./sasy-root.sh login          royal login screen
 10. ./sasy-root.sh hotspot        hotspot while staying on Wi-Fi (control-centre switch)
 11. ./sasy-root.sh remove-old     remove the old Hyprland Sasy packages for good
 12. ./sasy-root.sh windows-to-home  erase Windows C: (p3 only); it becomes your encrypted /home (325 GB)
 13. ./sasy-root.sh firewall       Sasy firewall: Home / Public networks, privacy settings
 14. ./sasy-root.sh tidy           remove the second file manager; hide internal drives from Files
 15. ./sasy-root.sh spare-to-home  after windows-to-home: add the old home (p7) to it, one ~395 GB home
 16. ./sasy-root.sh backup         after windows-to-home: small automatic backups (snapshots + system settings)
 17. ./sasy-root.sh files          Files add-ons: thumbnails, Git status, admin mode, disk map, Google Drive, KDE Connect
 18. ./sasy-root.sh protect        malware protection: download scanner, security-hole check, rootkit check
 19. ./sasy-root.sh hardware       camera app, Wi-Fi country rules, hardware check tools
 20. ./sasy-root.sh store          app store (Discover), Windows apps (Bottles), AppImage support, optional Steam
 21. ./sasy-root.sh fixes          safety fixes from the code review (start-up wait, private backups, firewall)
 22. ./sasy-root.sh boot-screen     Sasy start-up screen (SASY, glow, Luma loader) instead of a black screen (undo: boot-animation-undo)
 23. ./sasy-root.sh boot-polish     one password (the chip unlocks Home), no start-up text, Wayland login (undo: boot-polish-undo)
 24. ./sasy-root.sh boot-look       the start-up screen + the Sasy password screen, NumLock on (undo: boot-look-undo)
 25. ./sasy-root.sh memory          memory like Windows: compressed memory + 16 GB page file, no freezes (undo: memory-undo)
 26. ./sasy-root.sh keyboard        typing like a Mac: a held letter types once (undo: keyboard-undo)
L
}

case "${1:-list}" in
  list) list;;
  drivers) step_drivers;;
  adblock) step_adblock;;
  vpn) step_vpn;;
  apps) step_apps;;
  dev) step_dev;;
  security) step_security;;
  security-big) step_security_big;;
  nosleep) step_nosleep;;
  login) step_login;;
  hotspot) step_hotspot;;
  remove-old) step_remove_old;;
  windows-to-home) step_windows_to_home;;
  firewall) step_firewall;;
  tidy) step_tidy;;
  spare-to-home) step_spare_to_home;;
  backup) step_backup;;
  files) step_files;;
  protect) step_protect;;
  hardware) step_hardware;;
  store) step_store;;
  fixes) step_fixes;;
  boot-animation|boot-screen) step_boot_animation;;
  boot-polish) step_boot_polish;;
  boot-look) step_boot_look;;
  boot-look-undo) step_boot_look_undo;;
  boot-polish-undo) step_boot_polish_undo;;
  boot-animation-undo) step_boot_animation_undo;;
  memory) step_memory;;
  memory-undo) step_memory_undo;;
  keyboard) step_keyboard;;
  keyboard-undo) step_keyboard_undo;;
  *) list; exit 2;;
esac
