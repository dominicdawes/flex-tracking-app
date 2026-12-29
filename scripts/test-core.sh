#!/bin/bash
# Runs a package's tests: with Xcode's Swift on a Mac, or in Docker on Linux and
# in Git Bash on Windows.
# Usage: scripts/test-core.sh [swift test options]
# PACKAGE=FlexStore also works, but downloads GRDB and SQLite, so it needs a network.
set -euo pipefail
cd "$(dirname "$0")/.."
PACKAGE="${PACKAGE:-FlexCore}"
if [ "$(uname -s)" = Darwin ]; then exec swift test --package-path "Packages/$PACKAGE" "$@"; fi
if ! docker info >/dev/null 2>&1; then
  if ! command -v dockerd >/dev/null; then
    echo "Docker is not running. Start Docker Desktop, then try again." >&2
    exit 1
  fi
  (nohup dockerd >/tmp/dockerd.log 2>&1 &)
  sleep 8
fi
ROOT="$(pwd -W 2>/dev/null || pwd)" # Git Bash needs the Windows path
export MSYS_NO_PATHCONV=1
IMAGE=swift:6.3-noble
NETWORK=none
if [ "$PACKAGE" != FlexCore ]; then
  # GRDB needs SQLite's headers. Docker caches this image after the first run.
  IMAGE=flex-swift-sqlite
  NETWORK=bridge
  docker build -q -t "$IMAGE" - >/dev/null <<'EOF'
FROM swift:6.3-noble
RUN apt-get update -qq && apt-get install -yqq libsqlite3-dev
EOF
fi
# Build files live in a Docker volume, which is much faster than a Windows folder.
docker run --rm --network "$NETWORK" -v "$ROOT/Packages":/w -v "flex-build-$PACKAGE":/build \
  -w "/w/$PACKAGE" "$IMAGE" swift test --scratch-path /build "$@"
