#!/bin/bash
# Publishes results/ to the ci-results/<branch> branch, replacing the last run.
# Usage: scripts/ci-report.sh <results folder> <branch> <commit> <status>
set -euo pipefail
cd "$(dirname "$0")/.."
OUT="$(cd "$1" && pwd)"; BRANCH="$2"; COMMIT="$3"; STATUS="$4"
REMOTE="$(git remote get-url origin)"
AUTH="$(git config --get-regexp '^http\..*\.extraheader$' | head -1 || true)"
{
  echo "# FLEX results: $BRANCH"
  echo
  echo "Status: **$STATUS** · Commit: \`$COMMIT\` · $(date -u '+%Y-%m-%d %H:%M UTC')"
  errors="$(cat "$OUT"/*.log 2>/dev/null | grep -E 'error:|failed' | sort -u | awk 'NR <= 40' || true)"
  if [ -n "$errors" ]; then
    echo; echo '## Errors'; echo; echo '```text'
    echo "$errors"
    echo '```'
  fi
  if [ -f "$OUT/perf/summary.txt" ]; then
    echo; echo '## Speed and memory'; echo; echo '```text'; cat "$OUT/perf/summary.txt"; echo '```'
  fi
  if [ -d "$OUT/stuck" ]; then
    echo; echo '## Slow to appear'; echo; for f in "$OUT"/stuck/*; do echo "- ${f##*/}"; done
  fi
  echo; echo '## Screenshots'; echo
  found=0
  for f in "$OUT"/screenshots/*.png; do
    [ -e "$f" ] || continue
    found=1; n="$(basename "$f" .png)"
    echo "<img src=\"screenshots/$n.png\" alt=\"$n\" title=\"$n\" width=\"220\">"
  done
  [ "$found" = 1 ] || echo 'None were taken in this run.'
} > "$OUT/README.md"
[ ! -d FLEX.xcodeproj ] || cp -R FLEX.xcodeproj "$OUT/"
for log in "$OUT"/*.log; do
  [ -e "$log" ] || continue
  tail -c 200000 "$log" > "$OUT/log.tmp" && mv "$OUT/log.tmp" "$log"
done
cd "$OUT"
rm -rf .git
git init -q -b results
if [ -n "$AUTH" ]; then git config "${AUTH%% *}" "${AUTH#* }"; fi
git add -Af .
git -c user.name=flex-ci -c user.email=flex-ci@users.noreply.github.com commit -qm "Results for $COMMIT"
git push -qf "$REMOTE" "HEAD:refs/heads/ci-results/$BRANCH"
