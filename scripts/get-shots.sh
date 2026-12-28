#!/bin/bash
# Downloads the latest screenshots for a branch to results/screenshots/MMDDYYYY_HHMM,
# named for when they were taken, in local 24-hour time. Older folders are kept.
# Usage: scripts/get-shots.sh [branch]
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="${1:-$(git branch --show-current)}"
git fetch -q origin "ci-results/$BRANCH"
TAKEN="$(git log -1 --format=%cd --date=format-local:%m%d%Y_%H%M FETCH_HEAD)"
DEST="${DEST:-results/screenshots/$TAKEN}"
mkdir -p "$DEST/report"
git -c core.autocrlf=false archive FETCH_HEAD | tar -x -C "$DEST/report" --exclude=FLEX.xcodeproj
if [ -d "$DEST/report/screenshots" ]; then
  mv -f "$DEST"/report/screenshots/*.png "$DEST/"
  rmdir "$DEST/report/screenshots"
fi
head -4 "$DEST/report/README.md"
ls "$DEST"
echo "Saved to $DEST"
