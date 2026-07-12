#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST_DIR="$ROOT/build/release"

VERSION="${1:-${MASHDECK_VERSION:-}}"
if [[ -z "$VERSION" && -f "$ROOT/VERSION" ]]; then
  VERSION="$(cat "$ROOT/VERSION")"
fi
if [[ -z "$VERSION" && -n "${GITHUB_REF_NAME:-}" && "${GITHUB_REF_NAME}" == v* ]]; then
  VERSION="${GITHUB_REF_NAME#v}"
fi
if [[ -z "$VERSION" ]]; then
  echo "Version not set. Provide a version arg, set MASHDECK_VERSION, or add VERSION file." >&2
  exit 1
fi

BUILD_NUMBER="${BUILD_NUMBER:-${GITHUB_RUN_NUMBER:-1}}"

mkdir -p "$DIST_DIR"

INSTALL_APP=0 \
MASHDECK_REQUIRE_STABLE_SIGNING=1 \
MASHDECK_REQUIRE_DEVELOPER_ID="${MASHDECK_REQUIRE_DEVELOPER_ID:-1}" \
MASHDECK_VERSION="$VERSION" BUILD_NUMBER="$BUILD_NUMBER" \
  "$ROOT/scripts/build-app.sh" --skip-install

APP_DIR="$ROOT/build/app/MashDeck.app"
ZIP_PATH="$DIST_DIR/MashDeck-$VERSION.zip"
DMG_PATH="$DIST_DIR/MashDeck-$VERSION.dmg"

rm -f "$ZIP_PATH" "$DMG_PATH"

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

hdiutil create -volname "MashDeck" -srcfolder "$APP_DIR" -ov -format UDZO "$DMG_PATH"

echo "Release artifacts:"
echo "- $ZIP_PATH"
echo "- $DMG_PATH"
