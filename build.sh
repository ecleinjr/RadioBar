#!/bin/bash
# Builds RadioBar.app and installs it into ~/Applications
set -euo pipefail
cd "$(dirname "$0")"

APP="build/RadioBar.app"
rm -rf build && mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Universal binary (Apple Silicon + Intel)
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 Sources/main.swift -o "build/RadioBar-$arch" \
    -target $arch-apple-macos13.0 \
    -framework AppKit -framework AVFoundation -framework MediaPlayer -framework ServiceManagement
done
lipo -create build/RadioBar-arm64 build/RadioBar-x86_64 -output "$APP/Contents/MacOS/RadioBar"
rm build/RadioBar-arm64 build/RadioBar-x86_64

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>RadioBar</string>
  <key>CFBundleDisplayName</key><string>RadioBar</string>
  <key>CFBundleIdentifier</key><string>com.ecleinjr.radiobar</string>
  <key>CFBundleExecutable</key><string>RadioBar</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSAppTransportSecurity</key>
  <dict><key>NSAllowsArbitraryLoads</key><true/></dict>
</dict>
</plist>
PLIST

codesign --force --sign - "$APP"

mkdir -p "$HOME/Applications"
pkill -x RadioBar 2>/dev/null || true
rm -rf "$HOME/Applications/RadioBar.app"
cp -R "$APP" "$HOME/Applications/"
echo "Installed to $HOME/Applications/RadioBar.app"

# Shareable zip (ditto preserves the bundle + signature)
ditto -c -k --keepParent "$APP" build/RadioBar.zip
echo "Shareable zip: $(pwd)/build/RadioBar.zip"
