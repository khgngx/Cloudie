#!/usr/bin/env bash
# Builds a release binary and wraps it in Cloudie.app (menu-bar-only, no Dock icon).
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN="$(swift build -c release --show-bin-path)/Cloudie"

APP="build/Cloudie.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp "$BIN" "$APP/Contents/MacOS/Cloudie"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key><string>Cloudie</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIdentifier</key><string>dev.cloudie.app</string>
    <key>CFBundleName</key><string>Cloudie</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <!-- Antigravity's language server is plain HTTP on 127.0.0.1; this exempts only local hosts. -->
    <key>NSAppTransportSecurity</key>
    <dict><key>NSAllowsLocalNetworking</key><true/></dict>
</dict>
</plist>
PLIST

# Sign with a stable identity when one exists. An ad-hoc signature changes with every build, so
# macOS treats each build as a new app and asks again for the Keychain item Claude Code stores.
# A fixed certificate keeps the app's identity, so "Always Allow" survives rebuilds.
# Local only: distribution still needs a Developer ID certificate and notarization.
IDENTITY="${CLOUDIE_SIGN_IDENTITY:-Cloudie Local Signing}"
if security find-identity -p codesigning | grep -q "\"$IDENTITY\""; then
    codesign --force --sign "$IDENTITY" --identifier dev.cloudie.app "$APP"
    echo "Signed with \"$IDENTITY\""
else
    codesign --force --sign - "$APP"
    echo "No \"$IDENTITY\" certificate found: ad-hoc signed (Keychain will ask again after each build)"
fi
echo "Built $APP"
