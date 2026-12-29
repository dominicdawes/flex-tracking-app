#!/bin/bash
# Gets a Mac ready to build FLEX, including a borrowed one. It changes no sleep
# or sharing settings. Install Xcode and open it once before running this.
# Usage: bash scripts/mac-setup.sh
set -euo pipefail
cd "$(dirname "$0")/.."
fail() { echo "error: $1" >&2; exit 1; }
[ "$(uname -m)" = arm64 ] || fail "FLEX needs a Mac with an Apple chip."
echo "macOS $(sw_vers -productVersion), $(( $(sysctl -n hw.memsize) / 1073741824 )) GB memory, $(df -g / | awk 'NR==2 {print $4}') GB free"
XCODE="$(ls -d /Applications/Xcode*.app 2>/dev/null | sort -V | tail -1 || true)"
[ -n "$XCODE" ] || fail "Install Xcode first, then run this again."
export DEVELOPER_DIR="$XCODE/Contents/Developer"
xcodebuild -version
if [ "$(xcode-select -p 2>/dev/null)" != "$DEVELOPER_DIR" ]; then
  echo "The Mac's password is needed to choose this Xcode and accept its license."
  sudo xcode-select -s "$DEVELOPER_DIR"
fi
xcodebuild -checkFirstLaunchStatus || sudo xcodebuild -runFirstLaunch
# Simulators are several GB each. A real device needs the platform too.
for platform in iOS watchOS; do
  xcrun simctl list runtimes | grep -q "^$platform " || xcodebuild -downloadPlatform "$platform"
done
if ! command -v xcodegen >/dev/null; then
  if command -v brew >/dev/null; then
    brew install xcodegen
  else
    # Without Homebrew, take a release straight from its GitHub page.
    curl -fsSL -o /tmp/xcodegen.zip https://github.com/yonaskolb/XcodeGen/releases/latest/download/xcodegen.zip
    rm -rf /tmp/xcodegen && unzip -q /tmp/xcodegen.zip -d /tmp && export PATH="/tmp/xcodegen/bin:$PATH"
  fi
fi
xcodegen generate
git config core.hooksPath .githooks # tests before each commit and push
echo "Ready. Next: open FLEX.xcodeproj and follow docs/HARDWARE.md from step 3."
