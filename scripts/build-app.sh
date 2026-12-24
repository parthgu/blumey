#!/bin/sh
# Builds build/Blumey.app, with the screensaver inside, signed for use on this
# Mac only. release.sh sets the four values below to make one for everybody.
set -eu
cd "$(dirname "$0")/.."
out="${BLUMEY_OUT:-build}"
version="${BLUMEY_VERSION:-0.1.0}"
build="${BLUMEY_BUILD:-1}"
sign_as="${BLUMEY_SIGN_AS:--}"

swift build -c release --product BlumeyApp
swift build -c release --product BlumeySaver
swift build -c release --product blumey-render
products="$(swift build -c release --show-bin-path)"
app="$out/Blumey.app"
saver="$app/Contents/PlugIns/Blumey.saver"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$saver/Contents/MacOS" "$saver/Contents/Resources"
cp "$products/BlumeyApp" "$app/Contents/MacOS/Blumey"
cp "$products/libBlumeySaver.dylib" "$saver/Contents/MacOS/Blumey"
# Debugging notes name folders on the Mac that built it. Function names stay, so
# crash reports can still be read.
strip -S "$app/Contents/MacOS/Blumey" "$saver/Contents/MacOS/Blumey"
# The icon: layers for macOS 26 and later, ordinary pictures for macOS 14 and 15.
# Full paths, because actool hands the work to a helper that stays running in
# whichever folder it was first used from.
icon_log="$(xcrun actool "$PWD/Design/Blumey.icon" --compile "$PWD/$app/Contents/Resources" --app-icon Blumey \
    --platform macosx --minimum-deployment-target 14.0 --output-partial-info-plist "$PWD/$out/icon.plist" \
    --errors --warnings --output-format human-readable-text 2>&1)" || { echo "$icon_log" >&2; exit 1; }
# actool can report success without making anything.
for made in Assets.car Blumey.icns; do
    [ -s "$app/Contents/Resources/$made" ] || { echo "$icon_log" >&2; echo "No $made was made" >&2; exit 1; }
done
rm -f "$out/icon.plist"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Blumey</string>
    <key>CFBundleIconFile</key><string>Blumey</string>
    <key>CFBundleIconName</key><string>Blumey</string>
    <key>CFBundleIdentifier</key><string>app.blumey.Blumey</string>
    <key>CFBundleName</key><string>Blumey</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$build</string>
    <key>CFBundleURLTypes</key>
    <array><dict>
        <key>CFBundleURLName</key><string>app.blumey.seed</string>
        <key>CFBundleURLSchemes</key><array><string>blumey</string></array>
    </dict></array>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSMultipleInstancesProhibited</key><true/>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSDesktopFolderUsageDescription</key><string>Blumey keeps a copy of your current wallpaper, so it can put it back.</string>
    <key>NSDocumentsFolderUsageDescription</key><string>Blumey keeps a copy of your current wallpaper, so it can put it back.</string>
    <key>NSDownloadsFolderUsageDescription</key><string>Blumey keeps a copy of your current wallpaper, so it can put it back.</string>
</dict>
</plist>
PLIST
cat > "$saver/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Blumey</string>
    <key>CFBundleIdentifier</key><string>app.blumey.Screensaver</string>
    <key>CFBundleName</key><string>Blumey</string>
    <key>CFBundlePackageType</key><string>BNDL</string>
    <key>CFBundleShortVersionString</key><string>$version</string>
    <key>CFBundleVersion</key><string>$build</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSPrincipalClass</key><string>BlumeySaverView</string>
</dict>
</plist>
PLIST
# The picture System Settings shows for it, in the two sizes it looks for.
"$products/blumey-render" blumey "$saver/Contents/Resources/thumbnail.png" --time 0 --size 90x58 --grain 0
"$products/blumey-render" blumey "$saver/Contents/Resources/thumbnail@2x.png" --time 0 --size 180x116 --grain 0
# From the inside out. The hardened runtime is what Apple asks for, so every
# build has it. Only a real certificate can have Apple's time stamp.
if [ "$sign_as" = - ]; then stamp=--timestamp=none; else stamp=--timestamp; fi
for part in "$saver" "$app"; do
    codesign --force --options runtime "$stamp" --sign "$sign_as" "$part"
done
echo "Built $app"
