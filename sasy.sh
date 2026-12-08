#!/usr/bin/env bash
# Sasy (sasy.sh): copies the files in home/ into your home folder and restarts the bar.
# Run from the repo:  git pull && ./sasy.sh
# It installs no packages and deletes nothing. Files it replaces are saved first.
set -eu
cd "$(dirname "$0")"
BACKUP="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT
same() { [ "$(sha256sum < "$1")" = "$(sha256sum < "$2")" ]; } # sha256sum is in every Arch install; cmp is not
n=0
while IFS= read -r -d '' f; do
  rel="${f#home/}"
  dst="$HOME/$rel"
  src="$f"
  # The app search style names the home folder; point it at this one.
  if [ "$rel" = ".config/wofi/style.css" ] && [ "$HOME" != /home/sasy ]; then
    text="$(cat "$f")"
    printf '%s\n' "${text//\/home\/sasy\//"$HOME"/}" > "$TMP"
    src="$TMP"
  fi
  if [ -f "$dst" ] && same "$src" "$dst"; then continue; fi
  if [ -e "$dst" ]; then mkdir -p "$BACKUP/$(dirname "$rel")"; cp -a "$dst" "$BACKUP/$rel"; fi
  mkdir -p "$(dirname "$dst")"
  cp "$src" "$dst"
  echo "updated: $rel"
  n=$((n+1))
done < <(find home -type f -not -path '*/__pycache__/*' -print0)
chmod +x "$HOME"/.local/bin/sasy-* 2>/dev/null || true
[ "$n" -gt 0 ] && [ -d "$BACKUP" ] && echo "old copies saved in $BACKUP"
if [ "$n" -gt 0 ] && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  # Re-apply the current theme so restyled pop-ups, search and terminal pick up the new files.
  [ -x "$HOME/.local/bin/sasy-theme" ] && "$HOME/.local/bin/sasy-theme" apply >/dev/null 2>&1 || true
  makoctl reload >/dev/null 2>&1 || true
  pkill -x waybar || true
  # Only the running programs themselves, not an editor or a shell that merely names the file.
  for prog in sasy-dock sasy-switch sasy-fullbar sasy-corner sasy-notch; do
    pkill -f "^[^ ]*python[^ ]* $HOME/.local/bin/$prog( |\$)" || true
  done
  sleep 0.5
  setsid -f waybar >/dev/null 2>&1
  setsid -f "$HOME/.local/bin/sasy-dock" >/dev/null 2>&1
  setsid -f "$HOME/.local/bin/sasy-switch" daemon >/dev/null 2>&1
  for prog in sasy-fullbar sasy-corner sasy-notch; do
    setsid -f "$HOME/.local/bin/$prog" >/dev/null 2>&1
  done
  hyprctl reload >/dev/null 2>&1 || true
  if err="$(hyprctl configerrors 2>/dev/null)" && [ -n "$err" ]; then
    printf 'Hyprland reports a config problem:\n%s\n' "$err"
  fi
fi
echo "done: $n file(s) updated"
# Hide apps in the search that cannot open (it only writes small hide-files in ~/.local/share/applications).
python3 "$HOME/.local/bin/sasy-tidy-apps" | sed 's/^/apps: /' || true
if command -v hyprpm >/dev/null && ! hyprpm list 2>/dev/null | grep -q hyprbars; then
  echo "tip: run  sasy-setup-bars  once to put minimise, fullscreen and close on every window"
fi
