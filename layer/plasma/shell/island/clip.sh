#!/bin/sh
# Run by `wl-paste --watch` on every copy. Prints one short line for the Dynamic Island.
# Passwords (marked by password managers) are never printed, only "secret".
exec 0</dev/null
t=$(wl-paste --list-types 2>/dev/null) || exit 0
case "$t" in
  *x-kde-passwordManagerHint*) echo secret; exit 0 ;;
  *application/x-kde-onlyReplaceEmpty*) exit 0 ;;   # Plasma putting back an old copy, not a new one
esac
has() { printf '%s\n' "$t" | grep -qx "$1"; }
dir="${XDG_RUNTIME_DIR:-/tmp}"
if has image/png; then
  rm -f "$dir"/sasy-clip-*.png
  f="$dir/sasy-clip-$(date +%s%N).png"
  wl-paste -n -t image/png > "$f" 2>/dev/null && echo "image $f"
elif has text/uri-list; then
  u=$(wl-paste -n -t text/uri-list 2>/dev/null | tr -d '\r' | grep -v '^#')
  n=$(printf '%s\n' "$u" | grep -c .)
  first=$(printf '%s\n' "$u" | head -n 1)
  echo "files $n $(basename "$first" | sed 's/%20/ /g')"
elif printf '%s\n' "$t" | grep -q '^text/plain\|^UTF8_STRING$\|^TEXT$'; then
  echo "text $(wl-paste -n 2>/dev/null | head -c 400 | tr '\n\t\r' '   ' | cut -c1-200)"
fi
