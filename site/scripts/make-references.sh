#!/bin/sh
# Draws the frames that src/gradient/still.test.ts compares with, using the app's
# own renderer. Run it again after changing the motion, the shader or the colours.
set -eu
cd "$(dirname "$0")/../.."
swift build --product blumey-render
render="$(swift build --show-bin-path)/blumey-render"
out=site/test/references
rm -f "$out"/*.png

frame() {
  seed=$1 file=$2 time=$3 size=$4
  shift 4
  "$render" "$seed" "$out/$file.png" --time "$time" --size "$size" --grain 0 "$@"
}
frame ada ada 1798000000 160x100
frame ada ada-later 1798000030.5 160x100
frame ada ada-tall 1798000000 90x195
frame blumey blumey 0 160x100
frame borrow borrow 1797984000 160x100
frame 12/23/2026 date 1798000000 160x100
frame "日本語 🌊" unicode 1798000000 160x100
frame "someone@example.com" email 1798000000 800x120
frame ada ada-vivid 1798000000 160x100 --tone 0.8 --flow 0.3
frame 12/23/2026 date-pale 1798000000 160x100 --tone -1 --flow 2 --speed 3
