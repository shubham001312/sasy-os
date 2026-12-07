#!/usr/bin/env bash
# Sasy update: copies the files in home/ into your home folder and restarts the bar.
# Run from the repo:  git pull && ./update.sh
# It installs no packages and deletes nothing. Files it replaces are saved first.
set -eu
cd "$(dirname "$0")"
BACKUP="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
n=0
while IFS= read -r -d '' f; do
  rel="${f#home/}"
  dst="$HOME/$rel"
  if [ -f "$dst" ] && cmp -s "$f" "$dst"; then continue; fi
  if [ -e "$dst" ]; then mkdir -p "$BACKUP/$(dirname "$rel")"; cp -a "$dst" "$BACKUP/$rel"; fi
  mkdir -p "$(dirname "$dst")"
  cp "$f" "$dst"
  echo "updated: $rel"
  n=$((n+1))
done < <(find home -type f -print0)
chmod +x "$HOME"/.local/bin/sasy-* 2>/dev/null || true
[ "$n" -gt 0 ] && [ -d "$BACKUP" ] && echo "old copies saved in $BACKUP"
if [ "$n" -gt 0 ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  pkill -x waybar || true; sleep 0.5
  setsid -f waybar >/dev/null 2>&1
  hyprctl reload >/dev/null 2>&1 || true
fi
echo "done: $n file(s) updated"
