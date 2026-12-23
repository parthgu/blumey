#!/bin/sh
# Builds build/Blumey.app, with the screensaver inside, signed for use on this
# Mac only.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --product BlumeyApp
swift build -c release --product BlumeySaver
swift build -c release --product blumey-render
products="$(swift build -c release --show-bin-path)"
app=build/Blumey.app
saver="$app/Contents/Resources/Blumey.saver"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$saver/Contents/MacOS" "$saver/Contents/Resources"
cp "$products/BlumeyApp" "$app/Contents/MacOS/Blumey"
cp "$products/libBlumeySaver.dylib" "$saver/Contents/MacOS/Blumey"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Blumey</string>
    <key>CFBundleIdentifier</key><string>app.blumey.Blumey</string>
    <key>CFBundleName</key><string>Blumey</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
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
cat > "$saver/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Blumey</string>
    <key>CFBundleIdentifier</key><string>app.blumey.Screensaver</string>
    <key>CFBundleName</key><string>Blumey</string>
    <key>CFBundlePackageType</key><string>BNDL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>NSPrincipalClass</key><string>BlumeySaverView</string>
</dict>
</plist>
PLIST
# The picture System Settings shows for it, in the two sizes it looks for.
"$products/blumey-render" blumey "$saver/Contents/Resources/thumbnail.png" --time 0 --size 90x58 --grain 0
"$products/blumey-render" blumey "$saver/Contents/Resources/thumbnail@2x.png" --time 0 --size 180x116 --grain 0
codesign --force --sign - "$saver"
codesign --force --sign - "$app"
echo "Built $app"
