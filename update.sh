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
  src="$f"
  # The app search style names the home folder; point it at this one.
  if [ "$rel" = ".config/wofi/style.css" ] && [ "$HOME" != /home/sasy ]; then
    src="$(mktemp)"; sed "s#/home/sasy/#$HOME/#" "$f" > "$src"
  fi
  if [ -f "$dst" ] && cmp -s "$src" "$dst"; then continue; fi
  if [ -e "$dst" ]; then mkdir -p "$BACKUP/$(dirname "$rel")"; cp -a "$dst" "$BACKUP/$rel"; fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  echo "updated: $rel"
  n=$((n+1))
done < <(find home -type f -print0)
chmod +x "$HOME"/.local/bin/sasy-* 2>/dev/null || true
[ "$n" -gt 0 ] && [ -d "$BACKUP" ] && echo "old copies saved in $BACKUP"
if [ "$n" -gt 0 ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  # Re-apply the current theme so restyled pop-ups, search and terminal pick up the new files.
  [ -x "$HOME/.local/bin/sasy-theme" ] && "$HOME/.local/bin/sasy-theme" apply >/dev/null 2>&1 || true
  makoctl reload >/dev/null 2>&1 || true
  pkill -x waybar || true
  pkill -f "$HOME/.local/bin/sasy-dock" || true
  pkill -f "$HOME/.local/bin/sasy-switch" || true
  sleep 0.5
  setsid -f waybar >/dev/null 2>&1
  setsid -f "$HOME/.local/bin/sasy-dock" >/dev/null 2>&1
  setsid -f "$HOME/.local/bin/sasy-switch" daemon >/dev/null 2>&1
  hyprctl reload >/dev/null 2>&1 || true
  err="$(hyprctl configerrors 2>/dev/null)"
  [ -n "$err" ] && printf 'Hyprland reports a config problem:\n%s\n' "$err"
fi
echo "done: $n file(s) updated"
