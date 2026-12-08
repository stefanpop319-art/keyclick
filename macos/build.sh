#!/bin/zsh
# Builds KeyClick10FF.app in the project root: binary, Info.plist, icon, sounds, ad-hoc signature.
# Usage: macos/build.sh   (from anywhere)
set -euo pipefail

ROOT="${0:A:h:h}"
APP="$ROOT/KeyClick10FF.app"
CONTENTS="$APP/Contents"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Same floor as LSMinimumSystemVersion, so newer APIs fail to compile instead of crashing on 13.
TARGET="arm64-apple-macos13.0"

# Start clean so stale files can't linger in the bundle. Only the build output is removed.
rm -rf "$CONTENTS"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources/sounds"

echo "==> compile app"
swiftc -O -target "$TARGET" -o "$CONTENTS/MacOS/KeyClick10FF" "$ROOT"/macos/*.swift

echo "==> app icon"
swiftc -O -target "$TARGET" -o "$TMP/make-icon" "$ROOT/macos/icon/make-icon.swift"
"$TMP/make-icon" "$TMP/AppIcon.iconset"
iconutil -c icns -o "$CONTENTS/Resources/AppIcon.icns" "$TMP/AppIcon.iconset"

echo "==> assemble"
cp "$ROOT/macos/Info.plist" "$CONTENTS/Info.plist"
# Copy only: the source sounds/ folder is read, never written.
# The repo ships no sound files (see sounds/README.md); a build without them is just silent.
if [[ -d "$ROOT/sounds" ]]; then
  rsync -a "$ROOT/sounds/" "$CONTENTS/Resources/sounds/"
else
  echo "warning: no sounds/ folder, the app will build but stay silent (see sounds/README.md)"
fi

echo "==> sign"
# Ad-hoc signatures default to a cdhash requirement, so every rebuild looked like a new
# app to macOS and lost the Accessibility grant. Pin the designated requirement to the
# bundle id so one grant survives rebuilds.
codesign --force --sign - --requirements '=designated => identifier "com.stefan.keyclick10ff"' "$APP"
codesign --verify --strict "$APP"
echo "built $APP"
