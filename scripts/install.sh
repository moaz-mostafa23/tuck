#!/bin/bash
# Builds Tuck, signs it and installs it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
bin="$(swift build -c release --show-bin-path)/Tuck"

app=build/Tuck.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/Tuck"

[ -f build/Tuck.icns ] && [ build/Tuck.icns -nt scripts/icon.swift ] || {
  swift scripts/icon.swift build/Tuck.iconset
  iconutil -c icns build/Tuck.iconset -o build/Tuck.icns
}
cp build/Tuck.icns "$app/Contents/Resources/Tuck.icns"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>me.moaz.tuck</string>
  <key>CFBundleName</key><string>Tuck</string>
  <key>CFBundleExecutable</key><string>Tuck</string>
  <key>CFBundleIconFile</key><string>Tuck</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>26.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

# A stable signature keeps the Accessibility permission across rebuilds; ad-hoc signing loses it each time.
identity="$(security find-identity -v -p codesigning | awk '/^ *1\)/ {print $2}')"
[ -n "$identity" ] || echo "No signing identity: macOS will ask for Accessibility again after every build."
codesign --force --sign "${identity:--}" "$app"

pkill -x Tuck && sleep 0.5 || true
mkdir -p ~/Applications
rm -rf ~/Applications/Tuck.app
cp -R "$app" ~/Applications/Tuck.app
echo "Installed ~/Applications/Tuck.app"
