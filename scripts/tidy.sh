#!/bin/bash
# Keeps the newest 8 test recordings and 8 downloaded screenshot folders, and deletes older ones.
# Only touches what FLEX's own test runs made. Usage: scripts/tidy.sh [--list]   (--list deletes nothing)
set -euo pipefail
cd "$(dirname "$0")/.."
KEEP=8
LIST="${1:-}"

drop() { # reads paths, one per line
  local path count=0
  while IFS= read -r path; do
    count=$((count + 1))
    if [ "$LIST" = "--list" ]; then echo "  $path"; else rm -rf -- "${path:?}"; fi
  done
  echo "$1: $count old"
}

# Folders named by scripts/get-shots.sh: MMDDYYYY_HHMM, and -<branch> when two share a minute.
if [ -d results/screenshots ]; then
  { ls -1td results/screenshots/[01][0-9][0-3][0-9]20[0-9][0-9]_[0-2][0-9][0-5][0-9]* 2>/dev/null || true; } |
    tail -n +$((KEEP + 1)) | drop "Screenshot folders"
fi

[ "$(uname)" = Darwin ] || exit 0
if pgrep -x xcodebuild >/dev/null; then echo "A build or test is running, so its recordings were left alone."; exit 0; fi

# xcodebuild makes one folder for each run from a finished build. The folder of
# the Xcode project itself has Build and info.plist, and is never touched.
DATA="$HOME/Library/Developer/Xcode/DerivedData"
for path in "$DATA"/FLEX-*; do
  if [ ! -d "$path/Logs/Test" ] || [ -e "$path/Build" ] || [ -e "$path/info.plist" ]; then continue; fi
  # The name says when the run started. A folder's own date can change later. A run without a recording counts as oldest.
  started="$(ls "$path/Logs/Test" | sed -nE 's/^Test-.*-([0-9.]+_[0-9-]+)-[-+].*\.xcresult$/\1/p' | sort | tail -1)"
  echo "${started:-0} $path"
done | sort -r | tail -n +$((KEEP + 1)) | cut -d" " -f2- | drop "Test recordings"

# Screen movies that stay behind in the simulators named FLEX. The recordings above hold their own copies.
xcrun simctl list devices | sed -nE 's/^ *FLEX .*\(([0-9A-F-]{36})\).*/\1/p' | while IFS= read -r device; do
  for folder in "$HOME/Library/Developer/CoreSimulator/Devices/$device/data/Containers/Data/InternalDaemon"/*/; do
    [ "$(plutil -extract MCMMetadataIdentifier raw "$folder.com.apple.mobile_container_manager.metadata.plist" 2>/dev/null)" = com.apple.testmanagerd ] || continue
    find "${folder}tmp/Attachments" -mindepth 1 -maxdepth 1 2>/dev/null || true
  done
done | drop "Simulator movies"
