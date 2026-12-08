#!/usr/bin/env bash
# Sasy = the end-4 desktop (illogical-impulse, https://github.com/end-4/dots-hyprland, GPL-3.0)
#        + the Sasy layer in this repo (layer/).
# Run from the repo:  git pull && ./sasy.sh
#   first run   : installs end-4 at the version below (asks for your password; its own installer
#                 backs up clashing config files), then adds the Sasy layer.
#   later runs  : updates end-4 only when the version below changed, then refreshes the Sasy layer.
#   ./sasy.sh --reinstall   runs the end-4 installer again.
#   ./sasy.sh --cleanup     after you have logged in to the new desktop once and it works: deletes the old
#                           Sasy files, programs and leftovers to free space (asks before each part).
set -eu
cd "$(dirname "$0")"
REPO="$(pwd)"
END4_URL="https://github.com/end-4/dots-hyprland.git"
END4_COMMIT="cbd6bd02f80547431d0e68b095f1d3ae4aeab201"   # tested with Hyprland 0.57.2
# Big things go on the system partition (/opt), not in /home.
SYS=/opt/sasy
BASE="$SYS/end4"
STAMP="$HOME/.local/share/sasy/end4-installed"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}"

say() { printf '\n== %s\n' "$*"; }

# Helper commands kept from Sasy: window buttons setup, app-search tidy.
helpers() {
  mkdir -p "$HOME/.local/bin" "$HOME/.local/lib/sasy/sasy/apps"
  cp "$REPO/home/.local/bin/sasy-setup-bars" "$REPO/home/.local/bin/sasy-tidy-apps" "$HOME/.local/bin/"
  cp "$REPO/home/.local/lib/sasy/sasy/__init__.py" "$HOME/.local/lib/sasy/sasy/"
  cp "$REPO/home/.local/lib/sasy/sasy/apps/__init__.py" "$REPO/home/.local/lib/sasy/sasy/apps/tidyapps.py" \
     "$HOME/.local/lib/sasy/sasy/apps/"
  chmod +x "$HOME/.local/bin/sasy-setup-bars" "$HOME/.local/bin/sasy-tidy-apps"
}

# Clean-up, only with --cleanup (run it after the new desktop worked once). Every part asks first.
ask() { read -r -p "$1 [y/N] " ans; [ "$ans" = y ] || [ "$ans" = Y ]; }
cleanup() {
  if [ ! -f "$STAMP" ]; then echo "end-4 is not installed yet. Run ./sasy.sh first, log in once, then --cleanup."; exit 1; fi
  OLD=(
    "$CONF/hypr/sasy" "$CONF/waybar" "$CONF/wofi" "$CONF/mako" "$CONF/sasy"
    "$HOME/.local/bin/sasy-dock" "$HOME/.local/bin/sasy-switch" "$HOME/.local/bin/sasy-fullbar"
    "$HOME/.local/bin/sasy-corner" "$HOME/.local/bin/sasy-notch" "$HOME/.local/bin/sasy-panel"
    "$HOME/.local/bin/sasy-keys" "$HOME/.local/bin/sasy-fn"
    "$HOME/.local/lib/sasy"
    "$HOME/.local/share/sasy-art" "$HOME/.local/share/sasy/art"
  )
  for d in "$HOME"/.config-backup-[0-9]*; do [ -e "$d" ] && OLD+=("$d"); done   # copies the old update.sh kept
  FOUND=()
  for p in "${OLD[@]}"; do [ -e "$p" ] && FOUND+=("$p"); done
  if [ "${#FOUND[@]}" -gt 0 ]; then
    say "Old Sasy files that end-4 replaces (they are not used any more):"
    du -sh "${FOUND[@]}" 2>/dev/null | sed 's#'"$HOME"'#~#'
    du -csh "${FOUND[@]}" 2>/dev/null | tail -1 | sed 's/total/in total/'
    if ask "Delete them for good?"; then
      rm -rf -- "${FOUND[@]}"
      helpers   # put back the two Sasy helpers that live in the deleted folders
      echo "deleted."
    else
      echo "kept."
    fi
  fi
  # Programs only the old desktop used (end-4 does not need them). pacman shows the size and asks again.
  UNUSED=()
  for pkg in waybar mako wofi hyprpaper; do pacman -Qq "$pkg" >/dev/null 2>&1 && UNUSED+=("$pkg"); done
  if [ "${#UNUSED[@]}" -gt 0 ]; then
    say "Programs only the old Sasy used: ${UNUSED[*]}"
    if ask "Uninstall them?"; then sudo pacman -Rns "${UNUSED[@]}" || echo "pacman kept them (something else needs them)."; fi
  fi

  # Build tools the end-4 install needed once and nothing uses now (only ones no other program needs).
  BUILD=()
  for pkg in $(pacman -Qdtq 2>/dev/null); do
    case "$pkg" in go|gtkmm3-docs|cli11|scdoc|vulkan-headers|fontforge|dart-sass|html2markdown|python-html2text|mm-common|extra-cmake-modules|*-debug) BUILD+=("$pkg");; esac
  done
  if [ "${#BUILD[@]}" -gt 0 ]; then
    say "Build tools left over from the install: ${BUILD[*]}"
    if ask "Uninstall them?"; then sudo pacman -Rns "${BUILD[@]}" || true; fi
  fi
  # Downloaded package files (about 1 GB after the install). Programs stay installed.
  say "Downloaded package files: $(du -sh /var/cache/pacman/pkg 2>/dev/null | cut -f1) (+ $(du -csh "$HOME/.cache/yay" "$SYS/cache" 2>/dev/null | tail -1 | cut -f1) AUR builds)"
  if ask "Delete them?"; then rm -rf "$HOME/.cache/yay" "$SYS/cache"; sudo pacman -Scc || true; fi
  [ -d "$HOME/ii-original-dots-backup" ] && echo "Your config from before end-4 is in ~/ii-original-dots-backup ($(du -sh "$HOME/ii-original-dots-backup" | cut -f1)). Delete it yourself when you no longer need it."
  say "Clean-up done."
}
if [ "${1:-}" = "--cleanup" ]; then cleanup; exit 0; fi

# 1. end-4 at the pinned version
if [ ! -w "$SYS" ]; then
  say "Making $SYS (on the system partition) for end-4's download and build files"
  sudo mkdir -p "$SYS" && sudo chown "$(id -u):$(id -g)" "$SYS"
fi
if [ ! -d "$BASE/.git" ]; then
  say "Downloading end-4"
  mkdir -p "$(dirname "$BASE")"
  git clone --filter=blob:none "$END4_URL" "$BASE"
fi
git -C "$BASE" fetch --quiet origin "$END4_COMMIT" 2>/dev/null || git -C "$BASE" fetch --quiet origin
git -C "$BASE" -c advice.detachedHead=false checkout --quiet --force "$END4_COMMIT"

if [ "${1:-}" = "--reinstall" ] || [ "$(cat "$STAMP" 2>/dev/null)" != "$END4_COMMIT" ]; then
  say "Installing end-4 (packages and config files). This takes a while; it asks for your password."
  # -f: no question per command. Your old config is still copied to ~/ii-original-dots-backup first.
  # --core: skip fish, fontconfig, plasma browser integration and misc files.
  # It first runs a normal system update (pacman -Syu): on Arch, installing new packages from an old
  # package list fails or half-upgrades the system.
  # Build files and download caches go to /opt too (yay, uv and its Python download).
  mkdir -p "$SYS/cache" "$SYS/uv-python"
  (cd "$BASE" && XDG_CACHE_HOME="$SYS/cache" UV_PYTHON_INSTALL_DIR="$SYS/uv-python" ./setup install -f --core)
  # The quickshell build leaves ~2.5 GB of source and object files in the end-4 folder; the program is installed.
  git -C "$BASE" clean -ffdxq   # -ff: also the downloaded quickshell source, which has its own .git
  mkdir -p "$(dirname "$STAMP")"
  echo "$END4_COMMIT" > "$STAMP"
fi

# 2. retire the old Sasy desktop pieces (end-4 has its own bar, dock, notifications and panels)
say "Stopping the old Sasy bar, dock and panels"
pkill -x waybar 2>/dev/null || true
pkill -x mako 2>/dev/null || true
for prog in sasy-dock sasy-switch sasy-fullbar sasy-corner sasy-notch sasy-panel; do
  pkill -f "^[^ ]*python[^ ]* $HOME/.local/bin/$prog( |\$)" 2>/dev/null || true
done

# 3. the Sasy layer
say "Adding the Sasy layer"
BACKUP="$HOME/.config-backup-sasy-$(date +%Y%m%d-%H%M%S)"
mkdir -p "$CONF/hypr/custom"
for f in "$REPO"/layer/hypr/custom/*.lua; do
  dst="$CONF/hypr/custom/$(basename "$f")"
  if [ -f "$dst" ] && [ "$(sha256sum < "$f")" != "$(sha256sum < "$dst")" ]; then
    mkdir -p "$BACKUP"; cp -a "$dst" "$BACKUP/"
  fi
  cp "$f" "$dst"
done
# Shell settings: Sasy's choices are merged over yours (dock on, neutral colours, NVIDIA model).
II="$CONF/illogical-impulse/config.json"
mkdir -p "$(dirname "$II")"
[ -s "$II" ] || echo '{}' > "$II"
tmp="$(mktemp)"
jq -s '.[0] * .[1]' "$II" "$REPO/layer/ii/sasy.json" > "$tmp" && mv "$tmp" "$II"
# Sasy shell parts (Dynamic Island): copy them in and add them to end-4's panel list.
QS="$CONF/quickshell/ii"
if [ -d "$QS" ] && [ -d "$REPO/layer/qs" ]; then
  cp -r "$REPO/layer/qs/." "$QS/"
  FAM="$QS/panelFamilies/IllogicalImpulseFamily.qml"
  # patch only when both anchor lines exist, so the file is never half-patched (that stops the whole shell)
  if ! grep -q "component: Island {}" "$FAM" && grep -q "^import qs.modules.ii.wallpaperSelector$" "$FAM" \
     && grep -q "^    PanelLoader { component: WallpaperSelector {} }$" "$FAM"; then
    sed -i 's/^import qs.modules.ii.wallpaperSelector$/&\nimport qs.modules.sasy.island/' "$FAM"
    sed -i 's/^    PanelLoader { component: WallpaperSelector {} }$/&\n    PanelLoader { component: Island {} }/' "$FAM"
  fi
  grep -q "component: Island {}" "$FAM" && grep -q "qs.modules.sasy.island" "$FAM" \
    || echo "warning: could not add the Dynamic Island to $FAM (end-4 file changed?)"
  # Dock: click the app you are using to minimise it, click again to bring it back.
  DOCKBTN="$QS/modules/ii/dock/DockAppButton.qml"
  if [ -f "$DOCKBTN" ] && ! grep -q "SasyDock.click" "$DOCKBTN" \
     && [ "$(grep -c '^import qs.services$' "$DOCKBTN")" = 1 ] && [ "$(grep -c '^    onClicked: {$' "$DOCKBTN")" = 1 ]; then
    sed -i -e 's/^import qs.services$/&\nimport qs.modules.sasy.dock/' \
           -e 's/^    onClicked: {$/&\n        if (SasyDock.click(root.appToplevel)) return;/' "$DOCKBTN"
  fi
  grep -q "SasyDock.click" "$DOCKBTN" 2>/dev/null && grep -q "qs.modules.sasy.dock" "$DOCKBTN" \
    || echo "warning: could not add the Sasy dock click to $DOCKBTN (end-4 file changed?)"
fi
helpers
python3 "$HOME/.local/bin/sasy-tidy-apps" | sed 's/^/apps: /' || true
[ -d "$BACKUP" ] && echo "old copies saved in $BACKUP"

# 4. apply
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
  hyprctl reload >/dev/null 2>&1 || true
  if err="$(hyprctl configerrors 2>/dev/null)" && [ -n "$err" ]; then
    printf 'Hyprland reports a config problem:\n%s\n' "$err"
  fi
  # restart the shell so new Sasy parts load (it only scans folders at start)
  if pgrep -x qs >/dev/null; then
    pkill -x qs; sleep 1; setsid -f qs -c ii >/dev/null 2>&1 || true
  fi
fi
say "Done. Log out and back in once so the new desktop starts cleanly."
echo "When it works, free space with:  ./sasy.sh --cleanup"
if command -v hyprpm >/dev/null && ! hyprpm list 2>/dev/null | grep -q hyprbars; then
  echo "tip: run  sasy-setup-bars  once to put minimise, fullscreen and close on every window"
fi
