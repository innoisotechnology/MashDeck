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

REQUIRE_STABLE_SIGNING="${MASHDECK_REQUIRE_STABLE_SIGNING:-$INSTALL_APP}"
REQUIRE_DEVELOPER_ID="${MASHDECK_REQUIRE_DEVELOPER_ID:-0}"
SIGNING_IDENTITY="${MASHDECK_SIGNING_IDENTITY:-}"

if [[ -z "$SIGNING_IDENTITY" ]]; then
  if [[ "$REQUIRE_DEVELOPER_ID" == "1" ]]; then
    SIGNING_IDENTITY="$(
      /usr/bin/security find-identity -v -p codesigning 2>/dev/null \
        | /usr/bin/awk -F '"' '/Developer ID Application:/ { print $2; exit }'
    )"
  else
    SIGNING_IDENTITY="$(
      /usr/bin/security find-identity -v -p codesigning 2>/dev/null \
        | /usr/bin/awk -F '"' '/Apple Development:|Developer ID Application:/ { print $2; exit }'
    )"
  fi
fi

if [[ -z "$SIGNING_IDENTITY" ]]; then
  if [[ "$REQUIRE_STABLE_SIGNING" == "1" ]]; then
    echo "A stable code-signing identity is required for MashDeck." >&2
    echo "Set MASHDECK_SIGNING_IDENTITY to an Apple Development or Developer ID Application identity." >&2
    exit 1
  fi
  SIGNING_IDENTITY="-"
  SIGNING_MODE="adhoc"
  SIGNING_STABLE_PLIST="<false/>"
else
  if [[ "$REQUIRE_DEVELOPER_ID" == "1" && "$SIGNING_IDENTITY" != "Developer ID Application:"* ]]; then
    echo "Release builds require a Developer ID Application identity; got: $SIGNING_IDENTITY" >&2
    exit 1
  fi
  SIGNING_MODE="stable"
  SIGNING_STABLE_PLIST="<true/>"
fi

cd "$ROOT"

swift build -c release

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BIN" "$APP_DIR/Contents/MacOS/ControllerMapper"
cp assets/icon/MashDeck.icns "$APP_DIR/Contents/Resources/"
cp assets/icon/MashDeckMenuBar.png "$APP_DIR/Contents/Resources/"

cat <<PLIST > "$APP_DIR/Contents/Info.plist"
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
    <key>MashDeckSigningIdentity</key>
    <string>${SIGNING_IDENTITY}</string>
    <key>MashDeckSigningStable</key>
    ${SIGNING_STABLE_PLIST}
</dict>
</plist>
PLIST

# TCC binds Accessibility and Input Monitoring grants to the designated code
# requirement. A certificate-backed signature remains stable across rebuilds;
# an ad-hoc signature degenerates to an exact CDHash and invalidates grants.
CODESIGN_ARGS=(
  --force
  --deep
  --sign "$SIGNING_IDENTITY"
  --identifier com.innoiso.mashdeck
)
if [[ "$SIGNING_MODE" == "stable" ]]; then
  CODESIGN_ARGS+=(--options runtime --timestamp=none)
fi
/usr/bin/codesign "${CODESIGN_ARGS[@]}" "$APP_DIR"
/usr/bin/codesign --verify --deep --strict "$APP_DIR"

DESIGNATED_REQUIREMENT="$(/usr/bin/codesign -dr - "$APP_DIR" 2>&1)"
if [[ "$REQUIRE_STABLE_SIGNING" == "1" && "$DESIGNATED_REQUIREMENT" == *"designated => cdhash"* ]]; then
  echo "MashDeck was signed with an unstable CDHash-only requirement." >&2
  exit 1
fi
echo "Signed MashDeck with: $SIGNING_IDENTITY"
echo "$DESIGNATED_REQUIREMENT"

if [[ "$INSTALL_APP" -eq 1 ]]; then
  cp -R "$APP_DIR" /Applications/
  echo "Installed /Applications/$APP_NAME"
else
  echo "Built $APP_DIR"
fi
