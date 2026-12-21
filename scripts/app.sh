#!/bin/bash
# Builds and signs Sotto.app, in the folder given as $1 or else the project folder
set -euo pipefail

# Constants
PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT_DIR="${1:-$PROJECT_DIR}"
BUILD_DIR="${SOTTO_BUILD_DIR:-$PROJECT_DIR/.build}"
INFO_PLIST="$PROJECT_DIR/Resources/Info.plist"
ICON="$PROJECT_DIR/Resources/AppIcon.png"
ICONSET="$(mktemp -d)/AppIcon.iconset"
APP="$OUTPUT_DIR/Sotto.app"

# Read the identifier that macOS ties the Microphone and Accessibility permissions to
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$INFO_PLIST")"

# Compile a release build
cd "$PROJECT_DIR"
swift build -c release --product Sotto --scratch-path "$BUILD_DIR"
BIN_DIR="$(swift build -c release --scratch-path "$BUILD_DIR" --show-bin-path)"

# Assemble the bundle from scratch, so no stale files survive
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Sotto" "$APP/Contents/MacOS/Sotto"
cp "$INFO_PLIST" "$APP/Contents/Info.plist"

# Scale the icon to each size macOS asks for, at standard and Retina resolution
mkdir "$ICONSET"
for size in 16 32 128 256 512; do
    sips -z "$size" "$size" "$ICON" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    sips -z "$((size * 2))" "$((size * 2))" "$ICON" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

# Pack the sizes into the bundle's icon file
iconutil --convert icns "$ICONSET" --output "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$(dirname "$ICONSET")"

# Sign ad hoc, with a requirement that matches every rebuild so permissions stay granted
codesign --force --sign - --identifier "$BUNDLE_ID" \
    --requirements "=designated => identifier \"$BUNDLE_ID\"" "$APP"
codesign --verify --strict "$APP"
printf 'Built %s\n' "$APP"
