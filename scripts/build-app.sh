#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MashDeck.app"
APP_DIR="$ROOT/build/app/$APP_NAME"
BIN="$ROOT/.build/release/controller-mapper"

cd "$ROOT"

swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN" "$APP_DIR/Contents/MacOS/ControllerMapper"
cp assets/icon/MashDeck.icns "$APP_DIR/Contents/Resources/"
cp assets/icon/MashDeckMenuBar.png "$APP_DIR/Contents/Resources/"

cat <<'PLIST' > "$APP_DIR/Contents/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDisplayName</key>
    <string>MashDeck</string>
    <key>CFBundleExecutable</key>
    <string>ControllerMapper</string>
    <key>CFBundleIdentifier</key>
    <string>com.innoiso.mashdeck</string>
    <key>CFBundleName</key>
    <string>MashDeck</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.2.0</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>CFBundleIconFile</key>
    <string>MashDeck</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

cp -R "$APP_DIR" /Applications/

echo "Installed /Applications/$APP_NAME"
