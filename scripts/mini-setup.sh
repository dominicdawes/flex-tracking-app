#!/bin/bash
# Run once on the Mac mini, after installing Xcode and Homebrew.
set -euo pipefail
[ "$(uname -m)" = arm64 ] || { echo "Xcode 27 needs an Apple silicon Mac."; exit 1; }
echo "macOS $(sw_vers -productVersion), $(( $(sysctl -n hw.memsize) / 1073741824 )) GB memory"
FREE=$(df -g / | awk 'NR==2 {print $4}')
echo "$FREE GB free disk"
[ "$FREE" -ge 40 ] || { echo "Free up space first: aim for 60 GB."; exit 1; }
sudo xcode-select -s /Applications/Xcode.app
sudo xcodebuild -license accept
xcodebuild -runFirstLaunch
xcodebuild -downloadPlatform iOS
xcodebuild -downloadPlatform watchOS
brew list xcodegen >/dev/null 2>&1 || brew install xcodegen
sudo pmset -a sleep 0 autorestart 1
xcodebuild -version
xcrun simctl list runtimes
