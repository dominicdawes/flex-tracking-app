#!/bin/bash
# Mac only. Run after scripts/sim.sh. Saves one picture per screen and theme,
# then the detail screens again at the largest text size.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/results}/screenshots"
TABS="dash workouts start logs music"
DETAILS="library exercise new-exercise workout workout-order block-types targets profile"
PHONE_SCREENS="${PHONE_SCREENS:-$TABS $DETAILS}"
LARGE_SCREENS="${LARGE_SCREENS:-workouts $DETAILS}"
WATCH_SCREENS="${WATCH_SCREENS:-today}"
WAIT="${WAIT:-4}"
source build/devices.env
mkdir -p "$OUT"
open_app() { # device, bundle, screen
  xcrun simctl launch --terminate-running-process "$1" "$2" -FLEXDemo YES -FLEXScreen "$3" >/dev/null
  sleep "$WAIT"
}
shoot() { # device, bundle, screen, file
  open_app "$1" "$2" "$3"
  xcrun simctl io "$1" screenshot "$OUT/$4.png"
  [ "$1" = "$PHONE" ] || return 0
  # A blank launch screen is about 70 KB and a drawn one is over 200 KB.
  for _ in 1 2 3 4 5; do
    [ "$(wc -c < "$OUT/$4.png")" -lt 120000 ] || return 0
    sleep 3
    xcrun simctl io "$1" screenshot "$OUT/$4.png"
  done
  echo "error: $4 is still blank" >&2
  return 1
}
phone_pass() { # name, appearance, text size, screens
  xcrun simctl ui "$PHONE" appearance "$2"
  xcrun simctl ui "$PHONE" content_size "$3"
  # The first launch after a change is slow and once left the Home Screen in the picture.
  open_app "$PHONE" com.dominicdawes.flex dash
  for s in $4; do shoot "$PHONE" com.dominicdawes.flex "$s" "iphone-$s-$1"; done
}
phone_pass light light large "$PHONE_SCREENS"
phone_pass dark dark large "$PHONE_SCREENS"
phone_pass largest-text dark accessibility-extra-extra-extra-large "$LARGE_SCREENS"
xcrun simctl ui "$PHONE" content_size large
for s in $WATCH_SCREENS; do shoot "$WATCH" com.dominicdawes.flex.watchkitapp "$s" "watch-$s"; done
