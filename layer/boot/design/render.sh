#!/usr/bin/env bash
# render.sh <width> <height> <out-dir> [quick]: runs export.qml inside a hidden virtual screen of that size (scale 1),
# so nothing shows on the real screen and the desktop never slows. Used by ../make-boot.sh.
set -euo pipefail
cd "$(dirname "$0")"
W=$1 H=$2 Q=${4:-}
mkdir -p "$3"; OUT=$(realpath "$3")
# through ../../hidden-run.sh: software drawing at idle priority on 2 threads, stopped if the desktop has to wait
# (10 Dec: renders on the NVIDIA chip made his desktop lag). Slower than before, never felt.
../../hidden-run.sh sasy-boot-render "$W" "$H" "$OUT/log.txt" 7200 /usr/lib/qt6/bin/qml "$PWD/export.qml" -- $Q "$OUT" || true
G=$(grep -o 'qml: GEOM .*' "$OUT/log.txt" | cut -d' ' -f3-) || { echo "render $W x $H failed:" >&2; grep -i -E "error|qml:" "$OUT/log.txt" | tail -5 >&2; exit 1; }
echo "$G"
