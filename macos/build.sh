#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
identity="Local Development Code Signing"
app="$PWD/../artifacts/macos/Clipboard Pin Viewer.app"
swift build -c release
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/ClipboardPinViewer "$app/Contents/MacOS/ClipboardPinViewer"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.alexbeats.clipboard-pin-viewer</string>
<key>CFBundleExecutable</key><string>ClipboardPinViewer</string>
<key>CFBundleName</key><string>Clipboard Pin Viewer</string>
<key>CFBundleDisplayName</key><string>Clipboard Pin Viewer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>200</string>
<key>CFBundleIconFile</key><string>app-icon</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
iconset="$PWD/.build/app-icon.iconset"
mkdir -p "$iconset"
sips -s format png ../assets/app-icon.ico --out "$PWD/.build/icon-source.png" >/dev/null
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$PWD/.build/icon-source.png" --out "$iconset/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" "$PWD/.build/icon-source.png" --out "$iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$iconset" -o "$app/Contents/Resources/app-icon.icns"
codesign --force --options runtime --sign "$identity" --identifier com.alexbeats.clipboard-pin-viewer "$app"
codesign --verify --deep --strict "$app"
requirement=$(codesign -d -r- "$app" 2>&1)
echo "$requirement"
[[ "$requirement" == *"certificate leaf"* ]] || { echo 'Missing fixed certificate requirement' >&2; exit 1; }
ditto -c -k --sequesterRsrc --keepParent "$app" "$PWD/../artifacts/ClipboardPinViewer-macos-arm64.zip"
echo "Built $app"
