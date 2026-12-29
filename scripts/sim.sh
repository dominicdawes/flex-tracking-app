#!/bin/bash
# Mac only. Builds FLEX and starts it on simulators. Usage: scripts/sim.sh [phone|watch|both]
set -euo pipefail
cd "$(dirname "$0")/.."
WHAT="${1:-both}"
PHONE_TYPE="${PHONE_TYPE:-iPhone 17}"
WATCH_TYPE="${WATCH_TYPE:-Apple Watch Series 12 (46mm)}"
PRODUCTS="build/Build/Products"

find_device() { xcrun simctl list devices available | grep -F "    $1 (" | grep -oE '[0-9A-F-]{36}' | head -1 || true; }
ensure_device() { # name, type
  local id; id="$(find_device "$1")"
  [ -n "$id" ] || id="$(xcrun simctl create "$1" "$2")"
  echo "$id"
}
build() { # scheme, platform
  local sign
  # Signed for this Mac only, so the simulator allows the App Group and Apple Health.
  # Without a signature everything else still works.
  for sign in "CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=-" "CODE_SIGNING_ALLOWED=NO"; do
    # shellcheck disable=SC2086
    if xcodebuild build -project FLEX.xcodeproj -scheme "$1" -derivedDataPath build \
      -destination "generic/platform=$2 Simulator" ARCHS=arm64 $sign; then
      echo "SIGN=\"$sign\"" >> build/devices.env
      return 0
    fi
    echo "warning: $1 did not build with $sign"
  done
  return 1
}

[ -d FLEX.xcodeproj ] || xcodegen generate
mkdir -p build
PHONE="$(ensure_device "FLEX iPhone" "$PHONE_TYPE")"
WATCH="$(ensure_device "FLEX Watch" "$WATCH_TYPE")"
xcrun simctl pair "$WATCH" "$PHONE" >/dev/null 2>&1 || true # already paired
printf 'PHONE=%s\nWATCH=%s\n' "$PHONE" "$WATCH" > build/devices.env

# Starting a new simulator takes minutes, so do it while the build runs.
[ "$WHAT" = watch ] || xcrun simctl boot "$PHONE" 2>/dev/null || true # already on
[ "$WHAT" = phone ] || xcrun simctl boot "$WATCH" 2>/dev/null || true

if [ "$WHAT" != watch ]; then
  build FLEX iOS
  xcrun simctl bootstatus "$PHONE" -b
  xcrun simctl install "$PHONE" "$PRODUCTS/Debug-iphonesimulator/FLEX.app"
  xcrun simctl launch "$PHONE" com.dominicdawes.flex
fi
if [ "$WHAT" != phone ]; then
  [ "$WHAT" = both ] || build FLEXWatch watchOS # the iPhone build includes the Watch app
  xcrun simctl bootstatus "$WATCH" -b
  xcrun simctl install "$WATCH" "$PRODUCTS/Debug-watchsimulator/FLEXWatch.app"
  xcrun simctl launch "$WATCH" com.dominicdawes.flex.watchkitapp
fi
xcrun simctl list pairs
[ -n "${CI:-}" ] || open -a DeviceHub
