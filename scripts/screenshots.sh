#!/bin/bash
# Mac only. Run after scripts/sim.sh. Saves one picture per screen and theme,
# then the detail screens again at the largest text size.
# Set PHONE_SCREENS, LARGE_SCREENS or WATCH_SCREENS to "" to skip that part.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/results}/screenshots"
DETAILS="launch dictionary dictionary-tempo dictionary-term create-menu all-workouts on-demand presets preset preset-details program program-details program-builder plan-maker rotation equipment share share-place share-muscles share-stickers story-camera music-apps live-music live-quiet live-forgotten season-plan season-plan-details strength-balance share-split plan-preview progression import import-preview progress-pictures progress-new progress-compare settings your-data edit-session logs-month story search-notes plan-calendar greeting start-menu streak streak-win muscles muscles-female training-load load-warning load-advice body-weight weight-goal lifts welcome-name welcome-height welcome-weight welcome-body-fat welcome-goals welcome-health welcome-location library exercise exercise-art exercise-machine exercise-bar bar my-gyms gym quick-add new-exercise workout-page session workout workout-order block-types block-options targets machine gyms routine routine-details routine-name routine-days routine-fill routine-week routine-finish profile health outside start quick-intervals quick-sprints live live-list live-plates live-thousand live-rest live-limit live-complete live-last live-minimized interval finish"
PHONE_SCREENS="${PHONE_SCREENS-dash workouts logs music $DETAILS}"
LARGE_SCREENS="${LARGE_SCREENS-dash workouts logs $DETAILS}"
WATCH_SCREENS="${WATCH_SCREENS-today}"
WAIT="${WAIT:-4}"
source build/devices.env
mkdir -p "$OUT"
FAILED=0
open_app() { # device, bundle, screen
  xcrun simctl launch --terminate-running-process "$1" "$2" -FLEXDemo YES -FLEXScreen "$3" >/dev/null
  sleep "$WAIT"
}
is_blank() { [ "$(wc -c < "$1")" -lt 120000 ]; } # an empty launch screen is about 70 KB
shoot() { # device, bundle, screen, file
  local try pid
  for try in 1 2 3; do
    open_app "$1" "$2" "$3"
    for _ in 1 2 3 4; do
      xcrun simctl io "$1" screenshot "$OUT/$4.png" >/dev/null 2>&1
      if [ "$1" != "$PHONE" ] || [ "$3" = launch ] || ! is_blank "$OUT/$4.png"; then return 0; fi
      sleep 3
    done
    # Record what the app was doing, to tell a freeze in FLEX from a slow simulator.
    mkdir -p "$OUT/../stuck"
    pid="$(xcrun simctl spawn "$1" launchctl list | awk -v b="$2[" 'index($0, b) {print $1; exit}')" || true
    { echo "load: $(uptime)"; sample "$pid" 2 2>&1; } > "$OUT/../stuck/$4-$try.txt" || true
    echo "warning: $4 was still blank after 15 seconds, try $try"
  done
  echo "error: $4 never appeared" >&2
  FAILED=1
}
phone_pass() { # name, appearance, text size, screens
  [ -n "$4" ] || return 0
  xcrun simctl ui "$PHONE" appearance "$2"
  xcrun simctl ui "$PHONE" content_size "$3"
  # The first launch after a change is slow and once left the Home Screen in the picture.
  open_app "$PHONE" com.dominicdawes.flex dash
  for s in $4; do shoot "$PHONE" com.dominicdawes.flex "$s" "iphone-$s-$1"; done
}
for s in $WATCH_SCREENS; do shoot "$WATCH" com.dominicdawes.flex.watchkitapp "$s" "watch-$s"; done
phone_pass light light large "$PHONE_SCREENS"
phone_pass dark dark large "$PHONE_SCREENS"
phone_pass largest-text dark accessibility-extra-extra-extra-large "$LARGE_SCREENS"
[ -z "$PHONE_SCREENS$LARGE_SCREENS" ] || xcrun simctl ui "$PHONE" content_size large
exit "$FAILED"
