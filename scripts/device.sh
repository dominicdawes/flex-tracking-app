#!/bin/bash
# Mac only. Builds FLEX and installs it on a connected iPhone, with its Watch app.
# Run it from Xcode once first, so that a signing certificate exists.
# Installing over an older FLEX keeps its data. Deleting FLEX does not.
# Usage: bash scripts/device.sh          TEAM=ABCDE12345 picks another team.
set -euo pipefail
cd "$(dirname "$0")/.."
TEAM="${TEAM:-$(security find-certificate -c "Apple Development" -p 2>/dev/null | openssl x509 -noout -subject -nameopt multiline 2>/dev/null | awk '/organizationalUnitName/ {print $3; exit}' || true)}"
[ -n "$TEAM" ] || { echo "error: no certificate yet. Run FLEX from Xcode once." >&2; exit 1; }
[ -d FLEX.xcodeproj ] || xcodegen generate
xcodebuild build -project FLEX.xcodeproj -scheme FLEX -derivedDataPath build -destination "generic/platform=iOS" \
  -allowProvisioningUpdates DEVELOPMENT_TEAM="$TEAM" CODE_SIGN_STYLE=Automatic
xcrun devicectl list devices
DEVICE="${DEVICE:-$(xcrun devicectl list devices 2>/dev/null | grep -i iphone | grep -oE '[0-9A-F]{8}-[0-9A-F-]{16,}' | head -1 || true)}"
[ -n "$DEVICE" ] || { echo "error: no iPhone found. Connect it by cable and tap Trust." >&2; exit 1; }
xcrun devicectl device install app --device "$DEVICE" build/Build/Products/Debug-iphoneos/FLEX.app
echo "Installed. The Watch app follows by itself, or from the Watch app on the iPhone."
