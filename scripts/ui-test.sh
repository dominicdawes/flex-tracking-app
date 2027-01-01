#!/bin/bash
# Mac only. Run after scripts/sim.sh. Runs the UI tests on the iPhone simulator.
# Usage: scripts/ui-test.sh [results folder] [all|tests|speed]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "${1:-build/results}/screenshots"
SHOTS="$(cd "${1:-build/results}/screenshots" && pwd)"
source build/devices.env
xcrun simctl ui "$PHONE" appearance dark
xcrun simctl ui "$PHONE" content_size large
PERF="$(dirname "$SHOTS")/perf"
rm -rf "$PERF"; mkdir -p "$PERF"

# The speed test asks for a memory reading by writing <name>.ask, then waits for
# <name>.done, which holds the megabytes in use and the leaks in FLEX's own code.
measure() {
  local pid name
  while sleep 1; do
    if [ -f "$PERF/profile.ask" ] && [ ! -f "$PERF/profile.txt" ]; then
      pid="$(xcrun simctl spawn "$PHONE" launchctl list | awk '/com\.dominicdawes\.flex\[/ {print $1; exit}')" || true
      sample "$pid" 150 5 > "$PERF/profile.txt" 2>&1 || true
    fi
    for name in before after; do
      if [ ! -f "$PERF/$name.ask" ] || [ -f "$PERF/$name.done" ]; then continue; fi
      pid="$(xcrun simctl spawn "$PHONE" launchctl list | awk '/com\.dominicdawes\.flex\[/ {print $1; exit}')" || true
      leaks "$pid" > "$PERF/$name-leaks.txt" 2>&1 || true # exits 1 when it finds any
      awk '/Physical footprint:/ && !mb { v = $3; mb = v + 0; if (v ~ /K/) mb /= 1024; if (v ~ /G/) mb *= 1024 }
           /LEAK/ && /FLEX/ { n++ } END { print mb + 0, n + 0 }' "$PERF/$name-leaks.txt" > "$PERF/$name.tmp"
      mv "$PERF/$name.tmp" "$PERF/$name.done"
    done
  done
}
measure & MEASURE=$!
# How busy the Mac is, to tell its stalls from the app's.
while sleep 5; do echo "$(date +%s) $(sysctl -n vm.loadavg)"; done > "$PERF/load.txt" & LOAD=$!
trap 'kill "$MEASURE" "$LOAD" 2>/dev/null || true' EXIT

# xcodebuild passes TEST_RUNNER_ variables to the tests without the prefix.
run() {
  TEST_RUNNER_SHOTS_DIR="$SHOTS" TEST_RUNNER_PERF_DIR="$PERF" xcodebuild test -project FLEX.xcodeproj -scheme FLEX \
    -derivedDataPath build -destination "id=$PHONE" ARCHS=arm64 ${SIGN:-CODE_SIGNING_ALLOWED=NO} "$@"
}
# The smoke test comes first, so its pictures are there even if the long speed test is cut off.
FAILED=0
PART="${2:-all}"
if [ "$PART" != speed ]; then
  run -only-testing:FLEXUITests/SmokeTests || FAILED=1
  run -skip-testing:FLEXUITests/SmokeTests -skip-testing:FLEXUITests/PerformanceTests || FAILED=1
fi
# A simulator that has just started floods the Mac with work for some minutes, and the speed test would measure that.
if [ "$PART" = speed ]; then
  for _ in $(seq 60); do
    if sysctl -n vm.loadavg | awk '{ exit !($2 < 12) }'; then break; fi
    sleep 10
  done
  echo "Load before the speed test: $(sysctl -n vm.loadavg)"
fi
if [ "$PART" != tests ]; then run -only-testing:FLEXUITests/PerformanceTests || FAILED=1; fi
scripts/tidy.sh || true # a failed cleanup never fails the tests
exit "$FAILED"
