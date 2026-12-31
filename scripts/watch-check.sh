#!/bin/bash
# Mac only. Builds the Watch app, then takes pictures and runs the smoke test on
# the smallest and the largest screen that FLEX supports, one at a time.
# Usage: scripts/watch-check.sh [results folder]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "${1:-build/results}/screenshots"
SHOTS="$(cd "${1:-build/results}/screenshots" && pwd)"
SCREENS="${SCREENS:-today week streak before starting lifting rest rest-next scrolling rating handover ready count sprint recover bike hard result easy stretch holding interval controls exercises finish quiet complications quick-intervals quick-work quick-sprints quick-run}"
APP=com.dominicdawes.flex.watchkitapp
[ -d FLEX.xcodeproj ] || xcodegen generate

# Every model of a size. Xcode also lists models that this watchOS cannot run on.
types_of() { xcrun simctl list devicetypes | grep -F "($1)" | grep -oE 'com\.apple\.CoreSimulator\.SimDeviceType\.[A-Za-z0-9-]+' || true; }
start() { # size
  local id type
  id="$(xcrun simctl list devices available | grep -F "    FLEX Watch $1 (" | grep -oE '[0-9A-F-]{36}' | head -1 || true)"
  for type in $(types_of "$1"); do
    [ -z "$id" ] || break
    id="$(xcrun simctl create "FLEX Watch $1" "$type" 2>/dev/null || true)"
    [ -z "$id" ] || echo "Watch $1: $type" >&2
  done
  [ -n "$id" ] || { echo "error: no simulator with a $1 screen" >&2; return 1; }
  xcrun simctl boot "$id" 2>/dev/null || true # already on
  echo "$id"
}

SMALL="$(start 40mm)"
xcodebuild build-for-testing -project FLEX.xcodeproj -scheme FLEXWatch -derivedDataPath build \
  -destination "id=$SMALL" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO
FAILED=0
check() { # device, size
  xcrun simctl bootstatus "$1" -b
  xcrun simctl install "$1" build/Build/Products/Debug-watchsimulator/FLEXWatch.app
  xcrun simctl launch "$1" "$APP" -FLEXDemo YES >/dev/null; sleep 20 # the first launch is slow
  for s in $SCREENS; do
    xcrun simctl launch --terminate-running-process "$1" "$APP" -FLEXDemo YES -FLEXScreen "$s" >/dev/null
    sleep "${WAIT:-8}"
    xcrun simctl io "$1" screenshot "$SHOTS/watch-$2-$s.png" >/dev/null 2>&1
  done
  TEST_RUNNER_SHOTS_DIR="$SHOTS" TEST_RUNNER_SIZE="$2" xcodebuild test-without-building -project FLEX.xcodeproj -scheme FLEXWatch \
    -derivedDataPath build -destination "id=$1" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO \
    -skip-testing:FLEXWatchUITests/WatchSyncTests || FAILED=1 # that one needs an iPhone: scripts/sync-check.sh
  xcrun simctl shutdown "$1" || true
}
check "$SMALL" 40mm
LARGE="$(start 49mm)"
check "$LARGE" 49mm
exit "$FAILED"
