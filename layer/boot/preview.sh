#!/usr/bin/env bash
# Plays the Sasy start-up screen with the REAL Plymouth program, full screen in a window, from the files in
# layer/boot/sasy (what ./sasy-root.sh boot-screen would install). No password, nothing is installed:
#   layer/boot/preview.sh            replay of a real start-up (about 5.5 s, like this laptop), then the ending
#   layer/boot/preview.sh 10         the same, stretched over 10 s
# How: a private mount namespace puts layer/boot/sasy where Plymouth looks for the theme (only for this run),
# and Plymouth's x11 renderer draws into a window instead of the screen. Esc does not close it: it ends by itself.
set -euo pipefail
cd "$(dirname "$0")"
SECS=${1:-5.5}
[ -f sasy/hd/loop-000.png ] || { echo "No pictures yet: run layer/boot/make-boot.sh first."; exit 1; }
command -v plymouthd >/dev/null || { echo "plymouth is not installed."; exit 1; }
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
DUR=/var/lib/plymouth/boot-duration
[ -r "$DUR" ] || { printf '0.200:Mounting file systems\n0.500:Starting services\n0.900:Reached graphical target\n' > "$T/dur"; DUR="$T/dur"; }
cat > "$T/inner.sh" <<'IN'
#!/bin/sh
# runs as "root" inside its own user + mount namespace (unshare -rm), with a terminal (script)
THEME=$1 T=$2 SECS=$3 DUR=$4
mount --bind "$THEME" /usr/share/plymouth/themes/sasy
plymouthd --no-daemon --debug-file="$T/ply.log" --pid-file="$T/ply.pid" \
  --kernel-command-line="splash plymouth.renderer=x11 plymouth.force-scale=1" --tty="$(tty)" &
sleep 1; plymouth show-splash; sleep 0.2
prev=0
while IFS=: read -r f s; do
  sleep "$(echo "($f - $prev) * $SECS" | bc -l)"; prev=$f; plymouth update --status="$s"
done < "$DUR"
plymouth update --status=sasy-ending; sleep 1.2
plymouth quit
IN
chmod +x "$T/inner.sh"
unshare -rm script -qfc "$T/inner.sh '$PWD/sasy' '$T' '$SECS' '$DUR'" /dev/null > /dev/null
grep -i -E "script.*error|parse error|undefined|could not load" "$T/ply.log" | head -5 || true
