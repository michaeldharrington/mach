#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release
BIN=$(swift build -c release --show-bin-path)/Mach
APP="Mach.app"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN" "$APP/Contents/MacOS/Mach"

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Mach</string>
  <key>CFBundleIdentifier</key><string>com.michaeldharrington.mach</string>
  <key>CFBundleExecutable</key><string>Mach</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
</dict>
</plist>
PLIST

# Code-sign with the sandbox entitlements. Prefer a Developer ID identity if one
# is installed (so Launch at Login registers reliably); otherwise fall back to
# an ad-hoc signature, which is enough to run the app on this machine.
IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null \
  | grep -o '"Developer ID Application: [^"]*"' | head -1 | tr -d '"' || true)
if [ -z "$IDENTITY" ]; then
  IDENTITY="-"
  echo "No Developer ID cert found — signing ad-hoc (Launch at Login may not register)."
else
  echo "Signing with: $IDENTITY"
fi

codesign --force --options runtime \
  --entitlements Mach.entitlements \
  --sign "$IDENTITY" \
  "$APP"

codesign --verify --verbose "$APP"
echo "Built and signed $APP"
