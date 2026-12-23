#!/bin/sh
# Draws the icon again: the layers in Design/Blumey.icon, then the pictures for
# the website. Only needed after changing Sources/blumey-icon or icon.json.
set -eu
cd "$(dirname "$0")/.."

swift run -c release blumey-icon Design/Blumey.icon/Assets

# Icon Composer, which comes with Xcode, draws the layers as macOS does.
ictool="$(xcode-select -p)/../Applications/Icon Composer.app/Contents/Executables/ictool"
picture() { # file, appearance, pixels
    rm -f "Design/$1"
    "$ictool" Design/Blumey.icon --export-image --output-file "Design/$1" \
        --platform macOS --rendition "$2" --width "$3" --height "$3" --scale 1 >/dev/null
    [ -s "Design/$1" ] || { echo "Could not draw Design/$1" >&2; exit 1; }
    echo "Drew Design/$1"
}
picture icon.png Default 1024
picture icon-dark.png Dark 1024
picture favicon.png Default 64
