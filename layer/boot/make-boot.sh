#!/usr/bin/env bash
# Makes the Sasy start-up screen (Plymouth "script" theme in layer/boot/sasy, played by sasy/sasy.script) from the
# design he approved on 10 Dec (design/boot-design.qml: "SASY" in warm grainy colours, a soft glow behind, the
# Luma Spin loader). design/render.sh renders every layer from that very file, so preview and boot match.
# Sharp on any screen: three sets rendered at their real size, sasy/hd (1920x1080), sasy/qhd (2560x1440) and
# sasy/uhd (3840x2160); the script picks the closest one and fits it to the screen, centred.
# Rendering happens in a hidden virtual screen (nothing shows), ~4 minutes. No password needed;
# installing it is `./sasy-root.sh boot-screen`.
set -euo pipefail
cd "$(dirname "$0")"
export MAGICK_MEMORY_LIMIT=256MiB MAGICK_MAP_LIMIT=512MiB      # one picture at a time, never a memory spike
O=sasy
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
# box <files...>: one box (W H X Y) around everything visible in all of them, read one picture at a time
box() { magick identify -format "%@\n" "$@" 2>/dev/null | tr 'x+' '  ' | awk '
  $1 == 0 { next }                                   # an empty picture (the last ending frame) has no box
  { x1 = $3; y1 = $4; x2 = $3 + $1; y2 = $4 + $2
    if (!n || x1 < X1) X1 = x1; if (!n || y1 < Y1) Y1 = y1
    if (!n || x2 > X2) X2 = x2; if (!n || y2 > Y2) Y2 = y2; n++ }
  END { print X2 - X1, Y2 - Y1, X1, Y1 }'; }
crop() { magick mogrify -path "$1" -crop "$2" +repage -strip -define png:compression-level=9 "${@:3}"; }
PLACES=""
for set in "hd 1920 1080" "qhd 2560 1440" "uhd 3840 2160"; do
  read -r S W H <<< "$set"
  echo "Rendering $S ($W x $H) in a hidden screen ..."
  G=$(design/render.sh "$W" "$H" "$T/$S")
  num() { echo "$G" | grep -o "\"$1\":[0-9.]*" | cut -d: -f2; }
  [ "$(num W)" = "$W" ] && [ "$(num H)" = "$H" ] || { echo "the hidden screen was $(num W)x$(num H), not ${W}x$H" >&2; exit 1; }
  D="$O/$S"; rm -rf "$D"; mkdir -p "$D"
  # 1. the glow (opaque on black): crop to where there is light
  read -r BW BH GX GY < <(magick "$T/$S/glow-bright.png" -colorspace gray -threshold 0.4% -format "%w %h %X %Y\n" info: | tr -d '+')
  for g in glow glow-bright; do magick "$T/$S/$g.png" -alpha off -crop "${BW}x${BH}+${GX}+${GY}" +repage -strip -define png:compression-level=9 "$D/$g.png"; done
  # 2. the letters: one box per letter, big enough for its soft-focus version
  LX=(); LY=()
  for i in 0 1 2 3; do
    read -r BW BH X Y < <(box "$T/$S/L$i-sharp.png" "$T/$S/L$i-blur.png" "$T/$S/L$i-bright.png")
    crop "$D" "${BW}x${BH}+${X}+${Y}" "$T/$S/L$i-sharp.png" "$T/$S/L$i-blur.png" "$T/$S/L$i-bright.png"
    LX+=("$X"); LY+=("$Y")
  done
  # 3. the loader: one box for every frame of the loop and of its endings (frames are the loader's own box)
  read -r BW BH X Y < <(box "$T/$S"/loop-*.png "$T/$S"/end-*.png)
  crop "$D" "${BW}x${BH}+${X}+${Y}" "$T/$S"/loop-*.png "$T/$S"/end-*.png
  LDX=$(( $(num loaderX) + X )); LDY=$(( $(num loaderY) + Y ))
  # 4. the password field (only shown if the chip ever fails to unlock Home)
  u=$(awk "BEGIN { print $H / 1080 }")
  read -r EW EH ER SW < <(awk "BEGIN { printf \"%d %d %d %.1f\n\", 300*$u, 42*$u, 21*$u, 1.5*$u }")
  magick -size "${EW}x${EH}" xc:none -fill 'rgba(255,240,225,0.07)' -stroke 'rgba(255,214,176,0.55)' -strokewidth "$SW" \
    -draw "roundrectangle $SW,$SW $((EW - 2)),$((EH - 2)) $ER,$ER" -strip "$D/entry.png"
  BS=$(awk "BEGIN { printf \"%d\", 12*$u }"); BR=$(awk "BEGIN { printf \"%.1f\", 4*$u }")
  magick -size "${BS}x${BS}" xc:none -fill '#ffe9d2' -draw "circle $((BS / 2)),$((BS / 2)) $((BS / 2)),$(awk "BEGIN { print $BS / 2 - $BR }")" -strip "$D/bullet.png"
  # the sign-in screen starts on this same picture: its ink edges (left of S, right of Y, top, bottom) for its glide
  read -r IL IW IT IH < <(magick "$D/L0-sharp.png" -alpha extract -threshold 50% -format "%X %w %Y %h\n" -trim info: | tr -d '+')
  read -r YL YW < <(magick "$D/L3-sharp.png" -alpha extract -threshold 50% -format "%X %w\n" -trim info: | tr -d '+')
  JS+="    $S: { w: $W, h: $H, gx: $GX, gy: $GY, lx: [${LX[0]}, ${LX[1]}, ${LX[2]}, ${LX[3]}], ly: [${LY[0]}, ${LY[1]}, ${LY[2]}, ${LY[3]}], ink: [$IL, $((YL + YW)), $IT, $((IT + IH))] },\n"
  PLACES+="    if (set == \"$S/\") { glow.x = $GX; glow.y = $GY; lx[0] = ${LX[0]}; lx[1] = ${LX[1]}; lx[2] = ${LX[2]}; lx[3] = ${LX[3]}; "
  PLACES+="ly[0] = ${LY[0]}; ly[1] = ${LY[1]}; ly[2] = ${LY[2]}; ly[3] = ${LY[3]}; loader.x = $LDX; loader.y = $LDY; spread = $(num spreadStart); }\n"
  echo "  $S: $(ls "$D" | wc -l) pictures, $(du -sh "$D" | cut -f1)"
done
rm -f "$O"/*.png
# where everything sits in each set (written into the script between the markers)
awk -v places="$PLACES" '
  /^# >>> places/ { print; printf "fun places()\n{\n%s}\n", places; skip = 1; next }
  /^# <<< places/ { skip = 0 }
  !skip' "$O/sasy.script" > "$T/script" && cat "$T/script" > "$O/sasy.script"
sed -n '/^# >>> places/,/^# <<< places/p' "$O/sasy.script"
printf '// Written by layer/boot/make-boot.sh: where the start-up'"'"'s last picture sits, per picture set (pixels of that set).\n// lx/ly: each letter picture'"'"'s place; ink: [left of the S, right of the Y, top, bottom] inside the S / Y pictures.\n.pragma library\nvar sets = {\n%b};\n' "$JS" > ../sddm/sasy/places.js
echo "Done: $(du -sh "$O" | cut -f1) in all. Install: ./sasy-root.sh boot-screen"
