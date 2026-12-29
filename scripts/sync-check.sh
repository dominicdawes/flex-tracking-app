#!/bin/bash
# Mac only. Pairs an iPhone and a Watch simulator, then checks that a plan
# reaches the Watch and that its workouts reach the iPhone exactly once.
# Apple's guaranteed queue (transferUserInfo) does not work in simulators, so
# only live messages and the plan are checked here. The queue needs real devices.
# Usage: scripts/sync-check.sh [results folder]
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p "${1:-build/results}/screenshots"
SHOTS="$(cd "${1:-build/results}/screenshots" && pwd)"
PHONE_APP=com.dominicdawes.flex
WATCH_APP=com.dominicdawes.flex.watchkitapp
SIGN=(-derivedDataPath build ARCHS=arm64 CODE_SIGNING_ALLOWED=NO)
[ -d FLEX.xcodeproj ] || xcodegen generate

# The first model of a kind that this Xcode can really run.
create() { # name, pattern
  local type id
  while read -r type; do
    id="$(xcrun simctl create "$1" "$type" 2>/dev/null || true)"
    if [ -n "$id" ]; then echo "$1: $type" >&2; echo "$id"; return; fi
  done < <(xcrun simctl list devicetypes | grep -E "$2" | grep -oE 'com\.apple\.CoreSimulator\.SimDeviceType\.[A-Za-z0-9-]+' | sort -r)
  echo "error: no simulator matches $2" >&2; return 1
}
PHONE="$(create "FLEX Sync iPhone" '^iPhone 1[67]')"
WATCH="$(create "FLEX Sync Watch" '\(49mm\)')"
trap 'xcrun simctl delete "$WATCH" "$PHONE" 2>/dev/null || true' EXIT
PAIR="$(xcrun simctl pair "$WATCH" "$PHONE")"
xcrun simctl boot "$PHONE"; xcrun simctl boot "$WATCH"
xcrun simctl pair_activate "$PAIR" 2>/dev/null || true

# For any simulator: Xcode does not always know a new one yet.
xcodebuild build -project FLEX.xcodeproj -scheme FLEX -destination "generic/platform=iOS Simulator" "${SIGN[@]}"
xcodebuild build-for-testing -project FLEX.xcodeproj -scheme FLEXWatch -destination "generic/platform=watchOS Simulator" "${SIGN[@]}"
xcrun simctl bootstatus "$PHONE" -b; xcrun simctl bootstatus "$WATCH" -b
xcrun simctl list pairs; xcrun simctl list devices | grep -E '^--|FLEX Sync'
xcrun simctl install "$PHONE" build/Build/Products/Debug-iphonesimulator/FLEX.app
xcrun simctl install "$WATCH" build/Build/Products/Debug-watchsimulator/FLEXWatch.app

# The iPhone runs as it does for a user, with the demo data as its own database.
xcrun simctl launch "$PHONE" "$PHONE_APP" -FLEXDemo NEW >/dev/null; sleep 30
xcrun simctl terminate "$PHONE" "$PHONE_APP" || true
xcrun simctl spawn "$PHONE" defaults write "$PHONE_APP" welcomeDone -bool YES
DATA="$(xcrun simctl get_app_container "$PHONE" "$PHONE_APP" data)"
DB="$DATA/Library/Application Support/Database/flex.sqlite"
mkdir -p "$(dirname "$DB")"; rm -f "$DB" "$DB-wal" "$DB-shm"
sqlite3 "$DATA/tmp/FLEXDemo/demo.sqlite" ".backup '$DB'"
open_phone() { xcrun simctl launch --terminate-running-process "$PHONE" "$PHONE_APP" -FLEXScreen "$1" >/dev/null; }
# Finished Watch workouts on the iPhone. Each one must have its set.
count() { sqlite3 -readonly "$DB" "SELECT COUNT(*) FROM session WHERE owner = 'watch' AND end IS NOT NULL
  AND (SELECT COUNT(*) FROM set_log JOIN session_exercise ON session_exercise.id = session_exercise_id
       JOIN session_block ON session_block.id = block_id WHERE session_id = session.id) = 1" 2>/dev/null || echo "?"; }
FAILED=0
expect() { # what, wanted, seconds
  local got
  for _ in $(seq "$3"); do got="$(count)"; [ "$got" = "$2" ] && break; sleep 1; done
  if [ "$got" = "$2" ]; then echo "SYNC OK: $1 ($got)"; else echo "error: $1: $got Watch workouts on the iPhone, not $2"; FAILED=1; fi
}
watch_test() {
  TEST_RUNNER_SHOTS_DIR="$SHOTS" xcodebuild test-without-building -project FLEX.xcodeproj -scheme FLEXWatch \
    -destination "id=$WATCH" -destination-timeout 180 "${SIGN[@]}" -only-testing:"FLEXWatchUITests/WatchSyncTests/$1" || FAILED=1
}
# Simulators sometimes take a while to tell the iPhone about the Watch app, and
# nothing is sent before that. Without this, a failure would say nothing about FLEX.
says_installed() { xcrun simctl spawn "$PHONE" log show --last 2m --style compact --predicate 'eventMessage CONTAINS "FLEX sync: paired"' 2>/dev/null | grep -q "installed true"; }
connect() {
  local try
  for try in 1 2 3 4; do
    open_phone logs
    for _ in 1 2 3 4 5 6; do sleep 5; says_installed && { echo "SYNC NOTE: the iPhone knows the Watch app, try $try"; return; }; done
    echo "SYNC NOTE: the iPhone does not know the Watch app yet, try $try"
    case "$try" in
      1) xcrun simctl launch "$WATCH" "$WATCH_APP" -FLEXDemo EMPTY -FLEXSync YES >/dev/null || true ;;
      2) xcrun simctl install "$WATCH" build/Build/Products/Debug-watchsimulator/FLEXWatch.app ;;
      3) xcrun simctl shutdown "$WATCH"; xcrun simctl boot "$WATCH"; xcrun simctl bootstatus "$WATCH" -b ;;
    esac
  done
  xcrun simctl list pairs
  echo "error: the simulators never connected, so sync was not tested. This is not a FLEX failure."; exit 1
}
connect
START="$(count)" # the demo has none
[ "$START" = 0 ] || { echo "error: the check must start with no Watch workouts, not $START"; exit 1; }

open_phone logs
watch_test testThePlanArrivesAndAWorkoutReturns
echo "SYNC NOTE: with both apps open, the iPhone has $(count) of 1 after the test"
xcrun simctl io "$PHONE" screenshot "$SHOTS/sync-iphone-1-logs.png" >/dev/null 2>&1 || true
open_phone session; sleep 15
xcrun simctl io "$PHONE" screenshot "$SHOTS/sync-iphone-2-workout.png" >/dev/null 2>&1 || true

xcrun simctl terminate "$PHONE" "$PHONE_APP" || true
watch_test testAWorkoutWhileTheIPhoneIsClosed
sleep 15
echo "SYNC NOTE: with FLEX closed on the iPhone, it has $(count) of 2 before it is opened again"
open_phone logs
open_watch() { xcrun simctl launch --terminate-running-process "$WATCH" "$WATCH_APP" -FLEXDemo KEEP -FLEXSync YES >/dev/null; }
# Simulators talk only while both apps are on screen, and the Watch app leaves it
# by itself. So it is opened again until both workouts are over, for 3 minutes.
for _ in $(seq 9); do open_watch; for _ in $(seq 20); do [ "$(count)" = 2 ] && break 2; sleep 1; done; done
expect "both workouts, once the simulators are connected" 2 1
for _ in 1 2 3; do open_watch; sleep 8; done
expect "still the same after opening the Watch app three more times" 2 1
xcrun simctl io "$PHONE" screenshot "$SHOTS/sync-iphone-3-both.png" >/dev/null 2>&1 || true
WATCH_DB="$(xcrun simctl get_app_container "$WATCH" "$WATCH_APP" data)/tmp/FLEXDemo/demo.sqlite"
sleep 10 # the answer to the last one
LEFT="$(sqlite3 -readonly "$WATCH_DB" "SELECT COUNT(*) FROM session WHERE owner = 'watch' AND id NOT IN (SELECT session_id FROM sync_receipt)")"
if [ "$LEFT" = 0 ]; then echo "SYNC OK: nothing waits on the Watch"; else echo "error: $LEFT workouts still wait on the Watch"; FAILED=1; fi
for device in "$PHONE" "$WATCH"; do
  xcrun simctl spawn "$device" log show --last 40m --style compact --predicate 'eventMessage CONTAINS "FLEX sync"' 2>/dev/null | tail -40 || true
done
exit "$FAILED"
