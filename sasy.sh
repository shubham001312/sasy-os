#!/usr/bin/env bash
# Sasy: Shubham's desktop on KDE Plasma. Sasy's own bar, dock, Dynamic Island, control centre, Launchpad,
# home clock, icons and colours, drawn by Quickshell (layer/plasma/shell) on top of Plasma's window manager.
# Run from the repo:  git pull && ./sasy.sh      (safe to run again; nothing here needs your password)
# Steps that need your password are in ./sasy-root.sh (drivers, ad block, vpn, hotspot, ...).
set -euo pipefail
cd "$(dirname "$0")"
REPO="$(pwd)"
say() { printf '\n== %s\n' "$*"; }

command -v plasmashell >/dev/null || { echo "KDE Plasma is not installed. Install it first: sudo pacman -S plasma-meta"; exit 1; }
command -v qs >/dev/null || { echo "Quickshell (qs) is not installed; the Sasy bar and dock need it."; exit 1; }

say "Sasy helpers (dark/light switch, hotspot, app list tidy)"
mkdir -p "$HOME/.local/bin" "$HOME/.local/lib/sasy/sasy/apps"
for f in sasy-theme sasy-hotspot sasy-tidy-apps sasy-scan sasy-get sasy-run sasy-hardware sasy-health sasy-issues sasy-avatar sasy-typing; do
  install -m 755 "$REPO/home/.local/bin/$f" "$HOME/.local/bin/$f"
done
cp "$REPO/home/.local/lib/sasy/sasy/__init__.py" "$HOME/.local/lib/sasy/sasy/"
cp "$REPO/home/.local/lib/sasy/sasy/apps/__init__.py" "$REPO/home/.local/lib/sasy/sasy/apps/tidyapps.py" \
   "$HOME/.local/lib/sasy/sasy/apps/"

cp "$REPO/home/.local/share/applications/sasy-settings.desktop" "$HOME/.local/share/applications/"
# NVIDIA: the Sasy shell and Chromium give freed graphics memory back at once (as NVIDIA does for KWin/Plasma)
mkdir -p "$HOME/.nv" && cp "$REPO/home/.nv/nvidia-application-profiles-rc" "$HOME/.nv/"
# double-click runner for downloaded apps (AppImage, Windows programs, Flatpak and package files)
sed "s|SASY_HOME|$HOME|" "$REPO/home/.local/share/applications/sasy-run.desktop" > "$HOME/.local/share/applications/sasy-run.desktop"
for m in $(sed -n 's/^MimeType=//p' "$REPO/home/.local/share/applications/sasy-run.desktop" | tr ';' ' '); do
  xdg-mime default sasy-run.desktop "$m" 2>/dev/null || true
done

# user services: the Sasy shell, virus scan of new downloads, weekly security check, app-list refresh
mkdir -p "$HOME/.config/systemd/user"
cp "$REPO/home/.config/systemd/user/"sasy-* "$HOME/.config/systemd/user/"
systemctl --user daemon-reload 2>/dev/null && systemctl --user enable --now sasy-scan-downloads.path sasy-security-weekly.timer sasy-tidy-apps.path >/dev/null 2>&1 || true
systemctl --user enable sasy-shell.service >/dev/null 2>&1 || true
systemctl --user enable --now sasy-health.service >/dev/null 2>&1 || true
systemctl --user enable sasy-power.service >/dev/null 2>&1 || true   # Performance when starting on the charger

say "Sasy look and shell for Plasma"
bash "$REPO/layer/plasma/sasy-plasma.sh"
python3 "$HOME/.local/bin/sasy-tidy-apps" | sed 's/^/apps: /' || true

# restart the Sasy shell so new parts load (Quickshell only scans its folder at start)
if [ "${XDG_CURRENT_DESKTOP:-}" = KDE ]; then
  for p in $(pgrep -x qs); do   # a copy started by hand (not the service) would run twice
    [ "$p" = "$(systemctl --user show -p MainPID --value sasy-shell.service)" ] && continue
    tr '\0' ' ' < "/proc/$p/cmdline" | grep -q 'sasy-shell' && kill "$p"
  done
  systemctl --user restart sasy-shell.service
  sleep 5
  if qs log -c sasy-shell 2>/dev/null | grep -q "Failed to load configuration"; then
    say "Finished with a problem: the Sasy shell did not load; see: qs log -c sasy-shell"; exit 1
  fi
fi
say "Done."
