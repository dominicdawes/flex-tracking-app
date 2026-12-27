#!/bin/bash
# Mac only. Run after scripts/sim.sh. Saves one picture per screen and theme.
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="${1:-build/results}/screenshots"
PHONE_SCREENS="${PHONE_SCREENS:-dash workouts start logs music}"
WATCH_SCREENS="${WATCH_SCREENS:-today}"
WAIT="${WAIT:-4}"
source build/devices.env
mkdir -p "$OUT"
shoot() { # device, bundle, screen, file
  xcrun simctl launch --terminate-running-process "$1" "$2" -FLEXDemo YES -FLEXScreen "$3" >/dev/null
  sleep "$WAIT"
  xcrun simctl io "$1" screenshot "$OUT/$4.png"
}
for theme in light dark; do
  xcrun simctl ui "$PHONE" appearance "$theme"
  for s in $PHONE_SCREENS; do shoot "$PHONE" com.dominicdawes.flex "$s" "iphone-$s-$theme"; done
done
for s in $WATCH_SCREENS; do shoot "$WATCH" com.dominicdawes.flex.watchkitapp "$s" "watch-$s"; done
