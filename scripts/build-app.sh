#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_NAME="MashDeck.app"
APP_DIR="$ROOT/build/app/$APP_NAME"
BIN="$ROOT/.build/release/controller-mapper"
INSTALL_APP=1

case "${1:-}" in
  --no-install|--skip-install)
    INSTALL_APP=0
    shift
    ;;
esac

VERSION="${MASHDECK_VERSION:-}"
if [[ -z "$VERSION" && -f "$ROOT/VERSION" ]]; then
  VERSION="$(cat "$ROOT/VERSION")"
fi
if [[ -z "$VERSION" && -n "${GITHUB_REF_NAME:-}" && "${GITHUB_REF_NAME}" == v* ]]; then
  VERSION="${GITHUB_REF_NAME#v}"
fi
VERSION="${VERSION:-0.0.0-dev}"

BUILD_NUMBER="${BUILD_NUMBER:-${GITHUB_RUN_NUMBER:-1}}"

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
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${BUILD_NUMBER}</string>
    <key>CFBundleIconFile</key>
    <string>MashDeck</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
PLIST

if [[ "$INSTALL_APP" -eq 1 ]]; then
  cp -R "$APP_DIR" /Applications/
  echo "Installed /Applications/$APP_NAME"
else
  echo "Built $APP_DIR"
fi
