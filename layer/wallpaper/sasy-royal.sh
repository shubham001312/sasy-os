#!/usr/bin/env bash
# Sasy Royal wallpaper: deep sapphire and indigo glow on near-black, with two faint silk lines.
# Made on the machine (no download). Usage: sasy-royal.sh OUT.png [WIDTHxHEIGHT]
set -eu
out="$1"; size="${2:-1920x1080}"
magick -size 192x108 xc:'#020309' \
  -fill '#122a7a' -draw 'ellipse 46,22 60,38 0,360' \
  -fill '#26105e' -draw 'ellipse 160,98 66,42 0,360' \
  -fill '#08365e' -draw 'ellipse 140,4 34,18 0,360' \
  -blur 0x26 -resize "$size!" \
  \( -size "$size" xc:none -fill none \
     -stroke '#9fb4ff' -strokewidth 3 -draw 'path "M -100,830 C 500,570 1100,1010 2020,530"' \
     -stroke '#b9a6ff' -strokewidth 2 -draw 'path "M -100,890 C 600,650 1200,1070 2020,610"' \
     -resize "$size!" -blur 0x5 -channel A -evaluate multiply 0.28 +channel \) -composite \
  -attenuate 0.05 +noise Uniform "$out"
