#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="VoiceDeck"
BUILD_DIR="build"
APP_DIR="$BUILD_DIR/$APP.app"

rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$BUILD_DIR/dmg"

# Build natively for Apple Silicon (M1/M2/M3/M4).
swift build -c release --arch arm64
BIN_DIR="$(swift build -c release --arch arm64 --show-bin-path)"
cp "$BIN_DIR/$APP" "$APP_DIR/Contents/MacOS/$APP"

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>VoiceDeck</string>
  <key>CFBundleDisplayName</key><string>VoiceDeck</string>
  <key>CFBundleIdentifier</key><string>com.example.voicedeck</string>
  <key>CFBundleExecutable</key><string>VoiceDeck</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSMicrophoneUsageDescription</key><string>VoiceDeck needs microphone access to record audio.</string>
</dict></plist>
PLIST

# Ad-hoc signing allows local testing; it is not Developer ID notarization.
codesign --force --deep --sign - "$APP_DIR"
cp -R "$APP_DIR" "$BUILD_DIR/dmg/"
ln -s /Applications "$BUILD_DIR/dmg/Applications"
hdiutil create -volname "$APP" -srcfolder "$BUILD_DIR/dmg" -ov -format UDZO "$BUILD_DIR/$APP.dmg"
echo "Created: $BUILD_DIR/$APP.dmg"
