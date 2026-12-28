#!/bin/bash
# Mac only. Run after scripts/sim.sh. Runs the UI tests on the iPhone simulator.
# Usage: scripts/ui-test.sh [results folder]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "${1:-build/results}/screenshots"
SHOTS="$(cd "${1:-build/results}/screenshots" && pwd)"
source build/devices.env
xcrun simctl ui "$PHONE" appearance dark
xcrun simctl ui "$PHONE" content_size large
# xcodebuild passes TEST_RUNNER_ variables to the tests without the prefix.
TEST_RUNNER_SHOTS_DIR="$SHOTS" xcodebuild test -project FLEX.xcodeproj -scheme FLEX \
  -derivedDataPath build -destination "id=$PHONE" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO
