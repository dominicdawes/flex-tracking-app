#!/bin/bash
# Downloads the latest results for a branch into a temp folder.
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="${1:-$(git branch --show-current)}"
DEST="${DEST:-/tmp/flex-shots}"
git fetch -q origin "ci-results/$BRANCH"
rm -rf "$DEST"; mkdir -p "$DEST"
git -c core.autocrlf=false archive FETCH_HEAD | tar -x -C "$DEST"
head -4 "$DEST/README.md"
ls "$DEST/screenshots" 2>/dev/null || true
echo "Saved to $DEST"
