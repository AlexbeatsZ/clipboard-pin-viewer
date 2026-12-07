#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
identity="Local Development Code Signing"
app="$PWD/../artifacts/macos/Clipboard Pin Viewer.app"
swift build -c release
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp .build/release/ClipboardPinViewer "$app/Contents/MacOS/ClipboardPinViewer"
# SwiftPM's generated Bundle.module accessor also checks the app's Resources.
ditto .build/release/ClipboardPinViewer_ClipboardPinViewer.bundle "$app/Contents/Resources/ClipboardPinViewer_ClipboardPinViewer.bundle"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>com.alexbeats.clipboard-pin-viewer</string>
<key>CFBundleExecutable</key><string>ClipboardPinViewer</string>
<key>CFBundleName</key><string>Clipboard Pin Viewer</string>
<key>CFBundleDisplayName</key><string>Clipboard Pin Viewer</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.4.1</string>
<key>CFBundleVersion</key><string>401</string>
<key>CFBundleIconFile</key><string>app-icon</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
</dict></plist>
PLIST
cp ../assets/app-icon.icns "$app/Contents/Resources/app-icon.icns"
codesign --force --options runtime --sign "$identity" --identifier com.alexbeats.clipboard-pin-viewer "$app"
codesign --verify --deep --strict "$app"
requirement=$(codesign -d -r- "$app" 2>&1)
echo "$requirement"
[[ "$requirement" == *"certificate leaf"* ]] || { echo 'Missing fixed certificate requirement' >&2; exit 1; }
ditto -c -k --sequesterRsrc --keepParent "$app" "$PWD/../artifacts/ClipboardPinViewer-macos-arm64.zip"
echo "Built $app"
