#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DEST="/Applications/SimBar.app"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "Error: xcodebuild not found. Install Xcode from the Mac App Store first." >&2
  exit 1
fi

if ! xcrun simctl help >/dev/null 2>&1; then
  echo "Error: xcrun simctl is unavailable. Make sure Xcode Command Line Tools are selected (xcode-select -s)." >&2
  exit 1
fi

BUILD_DIR="$(mktemp -d "${TMPDIR:-/tmp}/simbar-build.XXXXXX")"
trap 'rm -rf "$BUILD_DIR"' EXIT

echo "Building SimBar (Release)..."
xcodebuild \
  -project "$ROOT_DIR/SimBar.xcodeproj" \
  -scheme SimBar \
  -configuration Release \
  -derivedDataPath "$BUILD_DIR" \
  CODE_SIGN_IDENTITY="-" \
  build >/dev/null

BUILT_APP="$BUILD_DIR/Build/Products/Release/SimBar.app"
if [ ! -d "$BUILT_APP" ]; then
  echo "Error: Build succeeded but SimBar.app was not found." >&2
  exit 1
fi

echo "Installing to $APP_DEST..."
pkill -x SimBar >/dev/null 2>&1 || true
rm -rf "$APP_DEST"
cp -R "$BUILT_APP" "$APP_DEST"

echo "Launching SimBar..."
open "$APP_DEST"
echo "Done! Look for the iPhone icon in your macOS menu bar."
