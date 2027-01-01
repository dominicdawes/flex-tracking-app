#!/bin/bash
# Downloads the latest screenshots for a branch to results/screenshots/MMDDYYYY_HHMM,
# named for when they were taken, in local 24-hour time. scripts/tidy.sh keeps the newest 8 folders.
# Usage: scripts/get-shots.sh [branch]
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="${1:-$(git branch --show-current)}"
# Not FETCH_HEAD: another download at the same time would change it.
RESULTS="refs/remotes/origin/ci-results/$BRANCH"
git fetch -q origin "+refs/heads/ci-results/$BRANCH:$RESULTS"
TAKEN="$(git log -1 --format=%cd --date=format-local:%m%d%Y_%H%M "$RESULTS")"
if [ -z "${DEST:-}" ]; then
  DEST="results/screenshots/$TAKEN"
  mkdir -p results/screenshots
  # Two builds can end in the same minute. Never mix their pictures in one folder.
  mkdir "$DEST" 2>/dev/null || DEST="$DEST-${BRANCH//\//-}"
fi
mkdir -p "$DEST/report"
git -c core.autocrlf=false archive "$RESULTS" | tar -x -C "$DEST/report" --exclude=FLEX.xcodeproj
if [ -d "$DEST/report/screenshots" ]; then
  mv -f "$DEST"/report/screenshots/*.png "$DEST/"
  rmdir "$DEST/report/screenshots"
fi
head -4 "$DEST/report/README.md"
ls "$DEST"
echo "Saved to $DEST"
scripts/tidy.sh || true
