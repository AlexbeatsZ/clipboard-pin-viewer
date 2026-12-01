#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
source_app="$PWD/../artifacts/macos/Clipboard Pin Viewer.app"
destination="$HOME/Applications/Clipboard Pin Viewer.app"
label=com.alexbeats.clipboard-pin-viewer
agent="$HOME/Library/LaunchAgents/$label.plist"
domain="gui/$(id -u)"
[[ -x "$source_app/Contents/MacOS/ClipboardPinViewer" ]] || { echo 'Run bash macos/build.sh first' >&2; exit 1; }
# Never replace an executable still mapped by a resident process or discard open pins.
if pgrep -x ClipboardPinViewer >/dev/null; then
    echo 'Quit Clipboard Pin Viewer from its menu before updating, preserving any needed pins.' >&2
    exit 1
fi
mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents" "$HOME/Library/Logs/ClipboardPinViewer"
ditto "$source_app" "$destination"
codesign --verify --deep --strict "$destination"
# plutil handles paths containing spaces or XML characters correctly.
plutil -create xml1 "$agent"
plutil -insert Label -string "$label" "$agent"
plutil -insert ProgramArguments -json '[]' "$agent"
plutil -insert ProgramArguments.0 -string "$destination/Contents/MacOS/ClipboardPinViewer" "$agent"
plutil -insert RunAtLoad -bool true "$agent"
plutil -insert LimitLoadToSessionType -string Aqua "$agent"
plutil -insert ProcessType -string Interactive "$agent"
plutil -insert StandardOutPath -string "$HOME/Library/Logs/ClipboardPinViewer/stdout.log" "$agent"
plutil -insert StandardErrorPath -string "$HOME/Library/Logs/ClipboardPinViewer/stderr.log" "$agent"
plutil -lint "$agent"
launchctl bootout "$domain/$label" 2>/dev/null || true
launchctl enable "$domain/$label"
launchctl bootstrap "$domain" "$agent"
launchctl print "$domain/$label"
echo "Installed $destination and enabled launch at login."
