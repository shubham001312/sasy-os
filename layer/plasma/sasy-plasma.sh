#!/usr/bin/env bash
# Sasy for KDE Plasma: Sasy colours, icons, windows, keys, wallpaper and the Sasy shell. Safe to run again.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
command -v plasmashell >/dev/null && command -v kwriteconfig6 >/dev/null || { echo "Plasma is not installed; skipped"; exit 0; }
W="kwriteconfig6 --file"
DATA="$HOME/.local/share"

# 1. Sasy global theme (wallpaper, no Plasma panels: the Sasy shell draws bar and dock)
LNF="$DATA/plasma/look-and-feel/org.sasy.royal"
rm -rf "$LNF"; mkdir -p "$(dirname "$LNF")" "$DATA/sasy"
cp -r "$HERE/org.sasy.royal" "$LNF"
cp "$HERE/sasy-logo.svg" "$DATA/sasy/sasy-logo.svg"
sed -i -e "s#SASY_HOME#$HOME#" "$LNF/contents/layouts/org.kde.plasma.desktop-layout.js"
# the Sasy dock's pinned apps (first run only; the dock keeps this file up to date)
mkdir -p "$HOME/.config/sasy"
[ -s "$HOME/.config/sasy/dock.json" ] ||
  printf '{\n "pinnedApps": ["org.kde.dolphin", "chromium", "kitty", "systemsettings"]\n}\n' > "$HOME/.config/sasy/dock.json"
$W kdeglobals --group KDE --key LookAndFeelPackage org.sasy.royal
# after login: no splash animation (his choice, 9 Dec: too heavy); the desktop shows as soon as it is ready
$W ksplashrc --group KSplash --key Engine none
$W ksplashrc --group KSplash --key Theme None

# 2. sleep never wakes on this laptop: Plasma must never sleep by itself.
#    Lid closed = lock the screen. Idle = screen off, no sleep.
for p in AC Battery LowBattery; do
  $W powerdevilrc --group "$p" --group SuspendAndShutdown --key AutoSuspendAction 0
  $W powerdevilrc --group "$p" --group SuspendAndShutdown --key LidAction 32
  $W powerdevilrc --group "$p" --group SuspendAndShutdown --key PowerButtonAction 16
done
mkdir -p "$HOME/.config/autostart"
cat > "$HOME/.config/autostart/sasy-no-sleep.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Sasy: no sleep (NVIDIA does not wake yet)
Exec=systemd-inhibit --what=sleep:handle-lid-switch:handle-suspend-key:handle-hibernate-key --who=Sasy --why="NVIDIA does not wake from sleep yet" --mode=block sleep infinity
OnlyShowIn=KDE;
X-KDE-autostart-phase=1
EOF

# 3. Sasy look, not a Mac copy (his choice, 8 Dec 2026): Sasy's own MaterialYou colours (made from the wallpaper
#    by end-4's kde-material-you-colors), Plasma's default style (follows those colours), Darkly windows with
#    Sasy's 18 px rounding, buttons on the right. Removes the WhiteSur (Mac) parts if an older run added them.
rm -rf "$DATA/plasma/desktoptheme/WhiteSurLiquid-dark" "$DATA/aurorae/themes/WhiteSurLiquid-dark" \
       "$DATA/color-schemes/WhiteSurLiquidDark.colors" /opt/sasy/themes/WhiteSur-kde \
       "$DATA/icons/WhiteSur" "$DATA/icons/WhiteSur-dark" /opt/sasy/icons
$W plasmarc --group Theme --key name default
# Sasy's colour schemes (made from the Sasy Royal wallpaper) ship with the project
mkdir -p "$DATA/color-schemes" && cp "$HERE/color-schemes/"*.colors "$DATA/color-schemes/"
MODE="$(cat "$HOME/.config/sasy/theme" 2>/dev/null || echo dark)"          # dark / light, set by sasy-theme
if [ "$MODE" = light ]; then SCHEME=MaterialYouLight; ICONS=Sasy-Light; else SCHEME=MaterialYouDark; ICONS=Sasy; fi
$W kdeglobals --group General --key ColorScheme "$SCHEME"
if [ "${XDG_CURRENT_DESKTOP:-}" = KDE ]; then plasma-apply-colorscheme "$SCHEME" >/dev/null 2>&1 || true; fi
$W kwinrc --group org.kde.kdecoration2 --key library org.kde.darkly
$W kwinrc --group org.kde.kdecoration2 --key theme Darkly
$W kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft ""
$W kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
$W kwinrc --group org.kde.kdecoration2 --key BorderSize None
# a window opened from the terminal or another app (link, file, app) comes to the front, like on Windows/macOS
# (KWin's default "Low" focus stealing prevention kept them behind on Wayland; his wish, 9 Dec)
$W kwinrc --group Windows --key FocusStealingPreventionLevel 0
$W kwinrc --group org.kde.kdecoration2 --key BorderSizeAuto false
for g in Common Windeco; do
  $W darklyrc --group $g --key CornerRadius 18
  $W darklyrc --group $g --key RoundedCorners true
  $W darklyrc --group $g --key OutlineEnabled false
done

# window buttons on the right for GTK apps and Chromium too (minimise, maximise, close)
for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do
  [ -f "$f" ] && sed -i 's/^gtk-decoration-layout=.*/gtk-decoration-layout=:minimize,maximize,close/' "$f"
done
command -v gsettings >/dev/null && gsettings set org.gnome.desktop.wm.preferences button-layout ':minimize,maximize,close' 2>/dev/null || true

# terminal apps (btop, vim, ...) open in kitty: Plasma looks for Konsole otherwise
$W kdeglobals --group General --key TerminalApplication kitty
$W kdeglobals --group General --key TerminalService kitty.desktop

# 3b. fonts, icons, cursor: Google Sans Flex, Breeze icons, Bibata cursor (all as on Sasy)
F="-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
$W kdeglobals --group General --key font "Google Sans Flex,10,$F"
$W kdeglobals --group General --key menuFont "Google Sans Flex,10,$F"
$W kdeglobals --group General --key toolBarFont "Google Sans Flex,9,$F"
$W kdeglobals --group General --key smallestReadableFont "Google Sans Flex,8,$F"
$W kdeglobals --group WM --key activeFont "Google Sans Flex,10,-1,5,500,0,0,0,0,0,0,0,0,0,0,1"
$W kdeglobals --group General --key fixed "JetBrainsMono Nerd Font,10,$F"
# icons: KDE Breeze (dark), the same icons Sasy shows
# Sasy icons: system apps get Sasy tiles, downloaded apps keep their own logos (layer/icons/make-sasy-icons.py)
mkdir -p "$DATA/icons" && rm -rf "$DATA/icons/Sasy" "$DATA/icons/Sasy-Light"
cp -r "$HERE/../icons/Sasy" "$HERE/../icons/Sasy-Light" "$DATA/icons/"     # Sasy-Light: same tiles, light Breeze small icons
# the terminal keeps its own dark colours in light mode too (his choice); remove old auto themes
rm -f "$HOME/.config/kitty/dark-theme.auto.conf" "$HOME/.config/kitty/light-theme.auto.conf"
$W kdeglobals --group Icons --key Theme "$ICONS"
[ "${XDG_CURRENT_DESKTOP:-}" = KDE ] && [ -x /usr/lib/plasma-changeicons ] && /usr/lib/plasma-changeicons "$ICONS" >/dev/null 2>&1 || true
$W kcminputrc --group Mouse --key cursorTheme Bibata-Modern-Classic
$W kcminputrc --group Mouse --key cursorSize 24
$W kcminputrc --group Keyboard --key NumLock 0          # NumLock on at start-up (0 = on), also on the lock screen
# screen: 1.25 scale and adaptive refresh, only while Plasma runs (kscreen keeps it)
if [ "${XDG_CURRENT_DESKTOP:-}" = KDE ] && command -v kscreen-doctor >/dev/null; then
  kscreen-doctor output.eDP-1.scale.1.25 output.eDP-1.vrrpolicy.automatic >/dev/null 2>&1 || true
fi

# 4. animation: light and quick (he found Magic Lamp and glide too much). Fade/scale open-close, slide between
#    desktops, half the stock duration, lighter blur so the NVIDIA GPU does less work per frame.
$W kwinrc --group Plugins --key magiclampEnabled false
$W kwinrc --group Plugins --key squashEnabled false
$W kwinrc --group Plugins --key glideEnabled false
$W kwinrc --group Plugins --key scaleEnabled true
$W kwinrc --group Plugins --key blurEnabled true
$W kwinrc --group Plugins --key contrastEnabled true
$W kwinrc --group Plugins --key slideEnabled true
$W kwinrc --group Plugins --key dimscreenEnabled true
$W kwinrc --group Effect-blur --key BlurStrength 7
$W kwinrc --group Effect-blur --key NoiseStrength 0
$W kdeglobals --group KDE --key AnimationDurationFactor 0.5

# 4b. glass windows: KDE apps get see-through menus, toolbars, tabs and Files sidebar (blurred by KWin);
#     the terminal gets glass
for k in MenuOpacity MenuBarOpacity ToolBarOpacity TabBarOpacity; do $W darklyrc --group Style --key $k 72; done
$W darklyrc --group Style --key DolphinSidebarOpacity 100
$W darklyrc --group Style --key TransparentDolphinView false
KD="$HOME/.config/kitty"
if [ -f "$KD/kitty.conf" ]; then
  printf '# Sasy: glass terminal, no beep\nbackground_opacity 0.86\nbackground_blur 1\nenable_audio_bell no\n' > "$KD/sasy-glass.conf"
  rm -f "$KD/sasy-KDE.conf" "$KD/sasy-Hyprland.conf"
  sed -i '/^# Sasy: per-desktop extras/d; /^include sasy-\${XDG_CURRENT_DESKTOP}.conf$/d' "$KD/kitty.conf"
  grep -q '^include sasy-glass.conf' "$KD/kitty.conf" || printf '\n# Sasy: glass terminal\ninclude sasy-glass.conf\n' >> "$KD/kitty.conf"
fi

# 4c. scrolling and keys like Sasy: touchpad natural (content follows fingers), mouse wheel normal
$W kcminputrc --group Libinput --group 1267 --group 12410 --group "ELAN1203:00 04F3:307A Touchpad" --key NaturalScroll true
$W kcminputrc --group Libinput --group 7119 --group 2208 --group "HID 1bcf:08a0 Mouse" --key NaturalScroll false
# held keys repeat after 500 ms (was 250: accidental "ssss"); his choices kept in ~/.config/sasy/typing
"$HOME/.local/bin/sasy-typing" apply || true
$W kcminputrc --group Keyboard --key RepeatRate 35
# tapping Super does nothing (your choice on Sasy too)
$W kwinrc --group ModifierOnlyShortcuts --key Meta ""

# 5. keys, same as Sasy. Alt+Space = search (KRunner, already the default), Super+Space = Launchpad.
K="kglobalshortcutsrc"
# Plasma's own volume/brightness box off: the Dynamic Island shows the level instead
$W plasmarc --group OSD --key Enabled false
# no beeps while typing (the system bell); notification sounds stay
$W kaccessrc --group Bell --key SystemBell false
$W kaccessrc --group Bell --key VisibleBell false
# Files (Dolphin): solid, a clean icon grid with previews, folders first, tabs remembered, free space shown;
# right-click Quick Look / Open in VS Code / Set as Wallpaper (servicemenus/)
$W dolphinrc --group General --key GlobalViewProps true
$W dolphinrc --group General --key RememberOpenedTabs true
$W dolphinrc --group General --key ShowZoomSlider false
$W dolphinrc --group General --key ShowSpaceInfo true
$W dolphinrc --group General --key BrowseThroughArchives true
$W dolphinrc --group IconsMode --key IconSize 64
$W dolphinrc --group IconsMode --key PreviewSize 96
$W dolphinrc --group IconsMode --key MaximumTextLines 2
mkdir -p "$DATA/dolphin/view_properties/global" "$DATA/kio/servicemenus"
printf '[Dolphin]\nPreviewsShown=true\nSortFoldersFirst=true\nSortRole=text\nViewMode=1\nVersion=4\n\n[Settings]\nHiddenFilesShown=false\n' \
  > "$DATA/dolphin/view_properties/global/.directory"
install -m 755 "$HERE/servicemenus/"*.desktop "$DATA/kio/servicemenus/"
sed -i "s|SASY_HOME|$HOME|" "$DATA/kio/servicemenus/sasy-scan.desktop"
# Alt+Tab: most recently used first, minimised windows last, the picked window previewed while you hold Alt
$W kwinrc --group TabBox --key SwitchingMode 0
$W kwinrc --group TabBox --key OrderMinimizedMode 1
$W kwinrc --group TabBox --key HighlightWindows true
# Alt+Space / Alt+F2 (KRunner) off: the Windows key opens the Sasy start menu with its own search
$W $K --group services --group org.kde.krunner.desktop --key _launch none
# tapping the Windows key alone opens the Sasy start menu: a KWin-script shortcut (kwin-bridge.js), so Plasma's own
# launcher (gone with its panels) must let go of the key
$W kwinrc --group ModifierOnlyShortcuts --key Meta --delete
$W $K --group plasmashell --key "activate application launcher" "none,Meta\tAlt+F1,Activate Application Launcher"
# Alt+F4 is Sasy's (close the window, or the power menu on the empty desktop), not KWin's plain "Close Window"
$W $K --group kwin --key "Window Close" "none,Alt+F4,Close Window"
$W $K --group kwin --key "Sasy Close" "Alt+F4,Alt+F4,Sasy: Close window, or power menu"
# Super+Enter opens the terminal (Sasy), not Krohnkite's "Set master"
$W $K --group kwin --key KrohnkiteSetMaster "none,Meta+Return,Krohnkite: Set master"
$W $K --group kwin --key "Sasy Terminal" "Meta+Return,Meta+Return,Sasy: Terminal (kitty)"
$W $K --group kwin --key "Window Minimize" "Meta+Z,Meta+PgDown,Minimize Window"
$W $K --group kwin --key "Window Maximize" "Meta+D,Meta+PgUp,Maximize Window"
$W $K --group kwin --key "Show Desktop" "none,Meta+D,Peek at Desktop"
$W $K --group kwin --key "Window Fullscreen" "Meta+F,none,Make Window Fullscreen"
$W $K --group kwin --key "Window Close" "Meta+Q	Alt+F4,Alt+F4,Close Window"
$W $K --group plasmashell --key "manage activities" "none,Meta+Q,Show Activity Switcher"

# 6. lock screen with the Sasy Royal wallpaper
# the Sasy Royal wallpaper, as on Sasy
[ -f /opt/sasy/wallpapers/sasy-royal-v1.png ] || bash "$HERE/../wallpaper/sasy-royal.sh" >/dev/null
WP="file:///opt/sasy/wallpapers/sasy-royal-v1.png"
$W kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "$WP"
$W kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "$WP"
# lock by itself after 10 minutes idle (password needed); Caffeine in the control centre pauses this
$W kscreenlockerrc --group Daemon --key Autolock true
$W kscreenlockerrc --group Daemon --key Timeout 10
$W kscreenlockerrc --group Daemon --key LockGrace 5
$W kscreenlockerrc --group Daemon --key RequirePassword true

# 8. auto-arrange windows: Krohnkite tiling script (github.com/anametologin/krohnkite, MIT, pinned + checksum)
KK=/opt/sasy/kwin/krohnkite-0.9.9.2.kwinscript
KK_SHA=42f7f66531d366c74b5fc860381da3517ccb4cdccd1f80c122fcab6e9a8fcf7e
if [ ! -f "$KK" ]; then
  mkdir -p "$(dirname "$KK")"
  curl -fsLo "$KK.part" https://github.com/anametologin/krohnkite/releases/download/0.9.9.2/krohnkite-0.9.9.2_1d7fd74.kwinscript \
    && mv "$KK.part" "$KK" || { rm -f "$KK.part"; echo "warning: could not download Krohnkite"; }
fi
if [ -f "$KK" ] && echo "$KK_SHA  $KK" | sha256sum -c --quiet -; then
  kpackagetool6 --type KWin/Script -u "$KK" >/dev/null 2>&1 || kpackagetool6 --type KWin/Script -i "$KK" >/dev/null
  # off by default (his choice, 9 Dec: windows keep the size he gives them); the control centre's
  # "Auto-arrange" switch turns it on. An existing choice is kept.
  [ -n "$(kreadconfig6 --file kwinrc --group Plugins --key krohnkiteEnabled)" ] || $W kwinrc --group Plugins --key krohnkiteEnabled false
  for k in screenGapLeft screenGapRight screenGapTop screenGapBottom screenGapBetween; do
    $W kwinrc --group Script-krohnkite --key $k 10
  done
  # keep these floating: island, dialogs, small tools
  $W kwinrc --group Script-krohnkite --key ignoreClass "krunner,yakuake,spectacle,kded5,xwaylandvideobridge,plasmashell,ksplashqml,org.kde.plasmashell,org.kde.polkit-kde-authentication-agent-1,org.kde.kruler,kruler,kwin_wayland,ksmserver-logout-greeter,quickshell,org.quickshell"
  $W kwinrc --group Script-krohnkite --key floatingClass "org.kde.kcalc,org.pulseaudio.pavucontrol,nm-connection-editor,blueman-manager,xdg-desktop-portal-kde,org.kde.ark"
  # tiled and floating windows on the normal layer: Krohnkite's default puts tiled windows on the bottom
  # layer ("keep below"), so a window you switch to with Alt+Tab or the dock stayed under any floating one
  $W kwinrc --group Script-krohnkite --key tiledWindowsLayer 1
  $W kwinrc --group Script-krohnkite --key floatedWindowsLayer 1
else
  echo "warning: Krohnkite file is missing or changed; auto-arrange not set up"
fi

# 7. Sasy shell for Plasma: Dynamic Island, home clock, control centre (stand-alone Quickshell config)
QD="$HOME/.config/quickshell/sasy-shell"
mkdir -p "$QD"
cp -r "$HERE/shell/." "$QD/"
rm -rf "$QD/live" "$QD/LiveWallpaper.qml" "$QD/Welcome.qml" "$HOME/.config/sasy/wallpaper"   # removed 9 Dec (his choice)
rm -rf "$HOME/.config/quickshell/sasy-island" "$HOME/.config/autostart/sasy-island.desktop"   # old name
# the shell runs as a user service (sasy-shell.service, installed by sasy.sh): clean session environment for the
# apps it starts, and it restarts by itself if it ever crashes. The old autostart entry goes.
rm -f "$HOME/.config/autostart/sasy-shell.desktop"
mkdir -p "$DATA/applications"
cat > "$DATA/applications/sasy-control-centre.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Control Centre
Comment=Wi-Fi, Bluetooth, VPN, Ad Block, sound and brightness
Icon=preferences-system-symbolic
Exec=qs -c sasy-shell ipc call cc toggle
OnlyShowIn=KDE;
EOF
cat > "$DATA/applications/sasy-launchpad.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Launchpad
Comment=All your apps
Icon=view-app-grid
Exec=qs -c sasy-shell ipc call launchpad toggle
NoDisplay=true
OnlyShowIn=KDE;
EOF
cat > "$DATA/applications/sasy-screenshot.desktop" <<'EOF'
[Desktop Entry]
Type=Application
Name=Screenshot
Comment=Drag over an area to capture it
Icon=accessories-screenshot
Exec=qs -c sasy-shell ipc call screenshot region
NoDisplay=true
OnlyShowIn=KDE;
EOF

# 7b. five workspaces like Sasy (more with the bar's "+"): Super+1..9 switches (the dock's Super+number shortcuts are turned off)
# at least 5; more added with the bar's "+" are kept
[ "$(kreadconfig6 --file kwinrc --group Desktops --key Number --default 1)" -ge 5 ] || $W kwinrc --group Desktops --key Number 5
$W kwinrc --group Desktops --key Rows 1
for i in 1 2 3 4 5 6 7 8 9; do
  $W $K --group kwin --key "Switch to Desktop $i" "Meta+$i,Ctrl+F$i,Switch to Desktop $i"
  $W $K --group plasmashell --key "activate task manager entry $i" "none,Meta+$i,Activate Task Manager Entry $i"
done

# 7c. the Sasy shell draws the bar and dock, so Plasma's own panels go (once; you can add panels back later)
BAR_VER=4
BAR_MARK="$DATA/sasy/plasma-bar-version"
if [ "$(cat "$BAR_MARK" 2>/dev/null)" != "$BAR_VER" ] && command -v qdbus6 >/dev/null \
   && qdbus6 org.kde.plasmashell /PlasmaShell >/dev/null 2>&1; then
  if qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \
       'panels().forEach(function (p) { p.remove(); });' >/dev/null; then
    echo "$BAR_VER" > "$BAR_MARK"
  else echo "warning: could not remove the Plasma panels"; fi
fi

echo "Plasma: Sasy Royal look ready (it shows the next time you log in to Plasma)"

# ---- Sasy OS logo and his profile picture: his emblem (layer/boot/emblem.png, local only)
if [ -f "$HERE/../boot/emblem.png" ]; then
  EMB="$(cd "$HERE/../boot" && pwd)/emblem.png"
  mkdir -p ~/.local/share/sasy
  [ -f ~/.local/share/sasy/avatar.png ] || magick "$EMB" -resize 512x512 ~/.local/share/sasy/avatar.png   # (the real one is made from his original picture; this is only a stand-in)
  [ -f ~/.local/share/sasy/logo.png ] || magick "$EMB" -trim +repage -resize 256x256 ~/.local/share/sasy/logo.png
  # his real picture is set with sasy-avatar (~/.face.icon links to the system file): never overwrite it
  [ -e ~/.face.icon ] || [ -L ~/.face.icon ] || cp ~/.local/share/sasy/avatar.png ~/.face.icon
  [ -e ~/.face ] || ln -sf .face.icon ~/.face
  kwriteconfig6 --file kcm-about-distrorc --group General --key Name "Sasy OS"
  kwriteconfig6 --file kcm-about-distrorc --group General --key LogoPath "$HOME/.local/share/sasy/logo.png"
fi
