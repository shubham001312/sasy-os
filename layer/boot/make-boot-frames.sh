#!/usr/bin/env bash
# Makes the pictures for the Sasy start-up animation (Plymouth theme in layer/boot/sasy) from SasyMark.qml:
# your emblem with the blue flame aura; the sword charges with the REAL boot progress (60 progress-* frames, picked
# by Plymouth from how far start-up is: no loop), then the strike plays once (36 startup-animation-* frames).
# A small window flickers for a few seconds while it renders, so run this inside the desktop.
# Needs next to this script: emblem.png (your emblem, deep blue, transparent background), sword-mask.png and
# aura.frag.qsb (compiled from aura.frag with: /usr/lib/qt6/bin/qsb --qt6 -o aura.frag.qsb aura.frag).
# The emblem is someone else's artwork, so emblem.png, sword-mask.png and the frames are NOT in git (.gitignore).
# Also copies the animation into the after-login splash, so both always show the same design.
set -euo pipefail
cd "$(dirname "$0")"
[ -f emblem.png ] && [ -f sword-mask.png ] || { echo "emblem.png / sword-mask.png are missing (see the notes above)"; exit 1; }
rm -f sasy/throbber-*.png sasy/progress-*.png sasy/startup-animation-*.png sasy/watermark.png
/usr/lib/qt6/bin/qml render-frames.qml -- "$PWD/sasy"
# the screen scale makes the grabs larger than 520: bring them back, and keep the files small (blue palette)
for f in sasy/progress-*.png sasy/startup-animation-*.png; do
  magick "$f" -resize 520x520! -background black -alpha remove -alpha off -dither FloydSteinberg -colors 255 \
    -define png:compression-level=9 -strip "PNG8:$f"
done
SPLASH=../plasma/org.sasy.royal/contents/splash
cp SasyMark.qml Strike.qml emblem.png sword-mask.png aura.frag.qsb split.frag.qsb "$SPLASH/"
cp SasyMark.qml emblem.png sword-mask.png aura.frag.qsb ../sddm/sasy/
cd sasy
# the Home password prompt (shown on the same screen at start-up)
magick -size 340x46 xc:none -fill 'rgba(255,255,255,0.08)' -stroke 'rgba(127,168,255,0.65)' -strokewidth 1.5 \
  -draw 'roundrectangle 1,1 338,44 22,22' entry.png
magick -size 14x14 xc:none -fill '#e6edff' -draw 'circle 7,7 7,2' bullet.png
magick -size 40x46 xc:none -fill none -stroke '#7fa8ff' -strokewidth 4 -draw 'arc 9,3 31,31 180,360' \
  -draw 'line 9,17 9,22' -draw 'line 31,17 31,22' -fill '#7fa8ff' -stroke none -draw 'roundrectangle 4,20 36,44 6,6' lock.png
magick -size 28x28 xc:none -fill '#7fa8ff' -draw 'polygon 14,3 26,16 19,16 19,25 9,25 9,16 2,16' capslock.png
magick -size 28x20 xc:none -fill none -stroke '#7fa8ff' -strokewidth 2 -draw 'roundrectangle 1,1 26,18 4,4' keyboard.png
echo "frames: $(ls progress-*.png | wc -l) progress + $(ls startup-animation-*.png | wc -l) strike, $(du -sh . | cut -f1)"
