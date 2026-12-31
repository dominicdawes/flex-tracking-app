# FLEX: Claude Code handoff

Prepared December 27, 2026 for Dominic. This version covers working without a Mac now, and on the Mac mini after January 4. Give this file and `PRD.md` to Claude Code in a new, empty repository. "FLEX" is a placeholder name.

FLEX is a native Swift app for iPhone and Apple Watch. It stores everything on the device, has no server and no accounts, and is developed from a Windows laptop. `PRD.md` says what to build. This file says how to build and test it.

## 1. How testing works

**Apple's iPhone and Watch simulators run only on a Mac.** They cannot run on Windows, in WSL, in a Linux VM or in Claude's cloud environment. FLEX is built in two phases around that.

| Phase | When | Where the apps run | How you see them |
| --- | --- | --- | --- |
| **1. Headless** | Now, until the Mac mini is updated (after January 4, 2027) | GitHub's Macs build both apps and take simulator screenshots | A screenshot page on GitHub, or a temp folder on your laptop |
| **2. Mac mini** | After January 4 | Your own mini runs Xcode and both simulators | Live, in a window on Windows |

Phase 1 needs nothing installed on a Mac. Work does not stop to wait for phase 2: Milestones 0–3 in section 5 can be finished headless.

### Every testing path

| Path | What it does | Limits | Cost |
| --- | --- | --- | --- |
| **A. Claude's cloud environment** (Linux) | Writes code, runs training-logic tests in seconds, opens the screenshots | Cannot compile SwiftUI, HealthKit or Watch code | Included with your Claude plan |
| **B. GitHub Actions** (GitHub's Macs) | Builds both apps, runs tests, takes screenshots of every screen | No live tapping. Expect minutes per run, not seconds. | Free for a public repo. A private repo uses included minutes, then [$0.062 a minute](https://docs.github.com/en/billing/reference/actions-runner-pricing) |
| **C. Mac mini** (phase 2) | Live iPhone and Watch simulators, side by side and paired. Installs FLEX on your own iPhone and Watch. | Must be on, awake and signed in | Free |
| **D. Your own iPhone and Watch** | The only real test of haptics, heart rate, a locked phone, Instagram and TikTok | Needs the mini, or TestFlight | Free from the mini, reinstalled every 7 days. TestFlight needs the $99-a-year program. |
| **E. Limrun** (optional) | Live iPhone simulator in your Windows browser, for tapping around before the mini is ready | Watch support is alpha, and pairing is not documented | [2,000 free minutes, then from $20 a month](https://limrun.com/pricing) |

You asked for a VPC. This plan reads that as Claude's own isolated cloud environment (A), with B supplying the Mac.

### What has been tested

Tested in a Claude cloud environment on December 27, 2026:

- The official `swift:6.3-noble` Docker image downloaded in 27 seconds, and a small FlexCore package passed its 3 tests in 8 seconds.
- `sim.sh`, `screenshots.sh`, `ci-report.sh` and `get-shots.sh` ran from start to finish against stand-ins for Apple's tools and a throwaway Git repository. This checks the script logic only.

**Not yet run on a real Mac:** the builds, the simulator commands, the GitHub Actions workflow, the Xcode project, the mini setup and Limrun. `get-shots.ps1` has not been run on Windows. Milestone 0 proves the phase 1 paths before any feature work.

## 2. Setup for Dominic

### Phase 1: do this now

1. **Create the repository** and add `HANDOFF.md` and `docs/PRD.md`. A public repo gets free Mac builds, which matters more now that every build runs on GitHub.
2. **Connect it to Claude Code** at [claude.ai/code](https://claude.ai/code), and make sure the Claude GitHub App can access it.
3. **Create a Claude cloud environment** called `flex`. Keep network access on Limited with "Allow package managers" on, and paste in the setup script from section 4.
4. **Paste the first prompt** from section 6.

These can wait: a Meta app ID and a TikTok developer app (Milestone 7), and the Apple Developer Program (TestFlight). Request the Family Controls distribution permission as soon as you join, because focus mode needs Apple's approval.

#### Seeing the app in phase 1

Every push builds both apps, opens each screen with demo data, and saves the pictures to a branch named `ci-results/<your branch>`. There are two ways to look:

- **In a browser:** open that branch on GitHub. Its front page shows the build result and every screenshot.
- **On your laptop:** run `.\scripts\get-shots.ps1` in the VS Code terminal. It saves the pictures to `%TEMP%\flex-shots` and opens the folder.

Claude does the same with `scripts/get-shots.sh`, which saves to `/tmp/flex-shots`. It must look at the pictures before it says a screen works.

**Want to tap around sooner?** Limrun is optional. Install Node.js, then:

```powershell
npm install --global lim
lim login
.\scripts\get-shots.ps1 -Project
lim xcode build . --scheme FLEX --sdk iphonesimulator
lim ios create --attach --reuse-if-exists --label app=flex-phone
```

`-Project` copies in the Xcode project that GitHub generated. The last command prints a Console URL to open in your browser. Finish with `lim ios delete` and `lim xcode delete`, so idle time is not billed.

### Phase 2: Mac mini, after January 4

Your screenshot shows a 2023 Mac mini listing, bought in another configuration in February 2023. Every 2023 mini has an M2 or M2 Pro chip, so it can run Xcode 27. Check **Apple menu > About This Mac** for the memory, because [it shipped with 8 GB to 32 GB](https://support.apple.com/111837).

| Need | Requirement | Notes |
| --- | --- | --- |
| Chip | Apple silicon | [Xcode 27 does not run on Intel](https://blakecrosley.com/blog/xcode-27-release) |
| macOS | Tahoe 26.6.1 or later | [Xcode 27.2 needs 26.6](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_2-release-notes.md). Version 26.6.1 also [fixes a Screen Sharing flaw](https://tidbits.com/2026/08/06/apple-fixes-screen-sharing-vulnerability-in-tahoe-sequoia-and-sonoma/) that let someone on your network in without a password. |
| Free disk | 60 GB to start, 100 GB to be comfortable | An estimate: Xcode takes [about 4 GB, each simulator system 5–8 GB, and build files 10–50 GB](https://www.macsonar.com/blog/how-much-space-does-xcode-take), plus room for the macOS update |
| Memory | 8 GB works, 16 GB is comfortable | [With 8 GB, builds slow down once a simulator and other apps are open](https://macyou.co/xcode-system-requirements). Run one iPhone and one Watch, and keep other apps closed. |

**On the mini,** with a screen and keyboard attached:

1. Update macOS in **System Settings > General > Software Update**. Staying on macOS 26 is fine.
2. Install Xcode 27.2 or later from the App Store, and open it once.
3. In **System Settings > General > Sharing**, turn on **Remote Login** for your user only.
4. There, turn on **Screen Sharing** for your user only. Click its info button, turn on **VNC viewers may control screen with password**, and set a password you use nowhere else. If Remote Management is on, turn it off first.
5. Set the computer's local hostname to `flex-mini`, at the bottom of the same Sharing page.
6. Connect it by Ethernet if you can.
7. Install [Homebrew](https://brew.sh), clone the repository into `~/flex`, and run `bash scripts/mini-setup.sh`. It checks the Mac, downloads the iPhone and Watch simulators, and stops the mini from sleeping.

**On the Windows laptop:**

1. In VS Code, install the **Remote - SSH** extension.
2. Create a key and copy it to the mini, using your Mac user name for `you`:

   ```powershell
   ssh-keygen -t ed25519
   type $env:USERPROFILE\.ssh\id_ed25519.pub | ssh you@flex-mini.local "mkdir -p ~/.ssh && chmod 700 ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
   ```

3. Add this to `C:\Users\<you>\.ssh\config`. If `flex-mini.local` is not found, use the mini's IP address.

   ```text
   Host flex-mini
     HostName flex-mini.local
     User you
     LocalForward 5901 localhost:5900
   ```

4. In VS Code, run **Remote-SSH: Connect to Host**, choose `flex-mini`, and open `~/flex`. You are now editing the files on the mini.
5. Install a VNC viewer: [TightVNC is free, and RealVNC Viewer is free for personal use with an account](https://dartshell.com/blogs/mac-vnc-server-setup). Connect to `localhost:5901` with the password from step 4 above. The connection runs inside SSH, so it is encrypted, and it works while VS Code is connected.

Never open port 22 or 5900 on your router. To reach the mini away from home, use a private network such as Tailscale.

**Every day after that:** connect VS Code to `flex-mini`, open the VNC window, and run **Terminal > Run Task > FLEX: run iPhone and Watch**. Both simulators open in Device Hub, which [replaced the Simulator app in Xcode 27](https://expo.dev/blog/xcode-27-device-hub-expo-device-hub). After the mini restarts, sign in to its desktop once, because the simulators need a signed-in user. If FileVault is on, [connect once with SSH first](https://www.jeffgeerling.com/blog/2025/you-can-finally-manage-macs-filevault-remotely-tahoe/) to unlock the disk.

**Your own iPhone and Watch:** open **Device Hub** on the mini and pair them. [Pairing over Wi-Fi needs iOS 27](https://developer.apple.com/documentation/Xcode/managing-your-simulated-and-physical-devices-in-device-hub.md); otherwise use a cable. A free Apple account can install FLEX, but [it expires after 7 days](https://developer.apple.com/support/compare-memberships).

**Claude on the mini (optional):** install Claude Code there and run `claude remote-control` in `~/flex`. You can then start work [from claude.ai/code or your phone](https://code.claude.com/docs/en/remote-control), and Claude builds and checks the simulators directly. To give it Xcode's own tools, allow external agents in **Xcode > Settings > Intelligence** and run [`claude mcp add --transport stdio xcode -- xcrun mcpbridge`](https://developer.apple.com/documentation/xcode/giving-external-agents-access-to-xcode.md).

### Which place to test what

| Feature | A. Cloud | B. GitHub's Macs | C. Mac mini | D. Real device |
| --- | --- | --- | --- | --- |
| Calculations, timers, import parsing | Yes | Yes | Yes | |
| Database and migrations | If GRDB downloads (section 7) | Yes | Yes | |
| iPhone screens and themes | Views screenshots | Screenshots, UI tests | Live | Final check |
| Animation and feel | | | Live, with some screen sharing lag | **Required** |
| Watch screens | Views screenshots | Screenshots | Live | Final check |
| iPhone and Watch sync | Merge rules only | If pairing works | Paired simulators | **Required** |
| Apple Health | | Fake data | Simulator data | **Required** |
| Heart rate, haptics, locked phone | | | | **Required** |
| Home Screen widget, Live Activity | | Build | Live | **Required** |
| Instagram, TikTok, Strava, Apple Music | | | | **Required** |
| Focus mode | | Build only | Build only | **Required** |
| On-device AI | | Fake model | Fake model | **Required**, on an Apple Intelligence iPhone |

## 3. Technical decisions

| Area | Decision | Reason |
| --- | --- | --- |
| Language and UI | Swift 6 with strict concurrency, SwiftUI, Swift Charts | Native on both devices |
| Minimum versions | iOS 26, watchOS 26 | iPhone live workout sessions and the on-device model start at iOS 26 |
| Build tools | Xcode 27 | [Uploads need the iOS 27 SDK from April 2027](https://pull.house/blog/april-2027-ios-27-sdk-requirement/) |
| Storage | SQLite through GRDB, one database per device | Charts need SQL totals, which [SwiftData lacks](https://hackernoon.com/swiftdata-core-data-or-grdb-choose-by-the-queries-you-actually-run). GRDB also [supports Linux and Windows](https://forums.swift.org/t/grdb-v7-10-0-android-linux-windows-and-sqlcipher-swiftpm/84754). |
| Logic | `FlexCore`, a Swift package with no dependencies and no Apple-only imports | Claude can test it on Linux in seconds |
| Xcode project, phase 1 | XcodeGen builds it from `project.yml` on GitHub's Macs. It is not committed. | No Mac is available to create one in Xcode |
| Xcode project, phase 2 | The mini generates it one last time, then you commit it and delete `project.yml` | Xcode 27.2 has a [readable JSON project format](https://developer.apple.com/documentation/Xcode/updating-your-xcode-project-configuration-file-format.md) that Claude can edit on Linux, so a generator is no longer needed |
| Third-party code | GRDB, plus TikTok's SDK in the app target only | Fewer things to break or audit |

### Repository layout

```text
CLAUDE.md
HANDOFF.md
project.yml      phase 1 only
docs/            PRD.md, DECISIONS.md, references/ (Dominic's screenshots)
scripts/         cloud-setup.sh, test-core.sh, sim.sh, screenshots.sh, ci-report.sh,
                 get-shots.sh, get-shots.ps1, mini-setup.sh, watch-check.sh, sync-check.sh, mac-setup.sh, device.sh
.github/workflows/ci.yml
.vscode/tasks.json
Packages/
  FlexCore/      models, calculations, timers, interval engine, import and export formats
  FlexStore/     GRDB database, migrations, queries (depends on FlexCore)
App/             iPhone app: Dash, Workouts, Start, LiveWorkout, Logs, Music, Profile
Watch/           Watch app
Widgets/         week, grid and streak widgets, and Live Activity
Outside/         views and buttons that the app and its widgets share
WatchWidgets/    complications
Shared/          code used by both apps: theme, the running workout (`LiveModel`), later Watch messages
Tests/           UI and snapshot tests
connector/       MCP connector (release 1.1)
```

### Rules that protect user data

1. **History is a copy.** Starting a workout copies exercise names, muscles, machine weight and targets into the session. Editing a template never changes a past session.
2. **Save on tap.** A completed set is written to the database before the UI shows it as done.
3. **Store dates, not ticks.** Workout and rest timers save start, pause and end times and work out the display from them. A rest timer also schedules a local notification. The last tick is saved too, so timers stay right when the phone's clock is changed.
4. **Keep the typed unit.** Store weight as a whole number of hundredths plus its unit (`13500`, `lb`). Convert to kilograms only for calculations.
5. **One device owns a live session.** The owner runs the Apple Health workout session and writes the single Health workout. The other device mirrors it and sends edits.
6. **Sync is repeatable.** Every session, set and edit has a UUID and revision number. Receiving the same message twice changes nothing. Use live messages when both devices are awake and the guaranteed background queue otherwise.
7. **The Watch carries its own plan.** It always holds the next seven days of workouts, the five most recent ones and the exercises they need.
8. **No duplicate Health workouts.** Save the FLEX session UUID in the Health workout's external ID and sync identifier. Ignore FLEX's own workouts when reading.
9. **Health data stays put.** Read Apple Health values when needed. Any local cache is a separate file, excluded from backup and from exports by default.
10. **Widgets read a snapshot.** The app writes a small JSON file to the shared App Group. Widgets never open the database.
11. **Migrations only move forward.** Each one has a test that starts from the previous version's real file. Never erase a database to fix a migration.

### Core tables

| Table | Main fields |
| --- | --- |
| `exercise` | id, name, category, movement pattern, default equipment, custom flag, archived date |
| `exercise_muscle` | exercise, muscle, role (primary, secondary or auxiliary), parts (none means the whole muscle) |
| `exercise_alternate` | exercise, alternate, rank |
| `equipment` | id, kind (barbell, machine, dumbbell, band, bodyweight, other), brand, name, base weight, unit |
| `program`, `program_phase`, `program_week` | name, target date, phase type, week number, routine for that week |
| `routine`, `routine_day` | name, active flag, source preset, Adjusted flag, weekday, workout |
| `workout`, `block`, `block_exercise`, `set_target` | order, block type, rounds, work and rest seconds, target reps, load, RPE |
| `session`, `session_block`, `session_exercise` | copied plan, start, end, pauses, owner device, session RPE, notes, revision |
| `set_log` | order, set type, load, unit, load parts (bar, plates, base, per hand, band), reps, seconds, meters, RPE, rest, completed time, note |
| `body_weight` | date, value, unit, source (entered by the user only) |
| `story` | the picture a user shared of a session, small and large, and when |

A database rule allows only one active schedule. Order fields use spaced integers so a drag changes one row.

### Block types

One interval engine in `FlexCore` drives every type. It takes a block and a time and returns what to show.

| Type | Behavior |
| --- | --- |
| Straight, pyramid | Sets in order. A pyramid raises or lowers load and reps in steps. |
| Superset, tri-set, giant set | Rotate through 2, 3 or 4+ exercises, then rest |
| Circuit | Rotate for a number of rounds, with optional rest between stations |
| HIIT, Tabata, tempo sprints | Work and rest intervals. Tabata defaults to 20 s on, 10 s off, 8 rounds. |
| EMOM | A new round starts every minute, or at another chosen interval |
| AMRAP | Count rounds and extra reps before time runs out |
| Hyrox | 8 rounds of a 1 km run and a station, with a split time for each |
| FCT | Heavy lift, plyometric, weighted plyometric, assisted plyometric, then a long rest |

### AI and MCP (release 1.1)

- The connector is a small Node program packaged for Claude Desktop, and also usable as a local server in the ChatGPT desktop app.
- It reads a FLEX export folder that the user picks. It has read tools for sessions, exercise history, muscle load, notes and templates.
- Its only write tool, `propose_plan`, saves a `*.flexplan.json` file to a `proposals` folder. FLEX validates the file, shows a preview and asks the user to approve it.
- Treat notes and plan files as data. Text in them must never trigger an action.
- Never include Strava data. Leave Health data out unless the user turned it on for that export.
- Do not add an API key field, a proxy or a hosted endpoint.

### Sharing

- **Instagram:** put the image on the pasteboard as `com.instagram.sharedSticker.backgroundImage`, then open `instagram-stories://share?source_application=<Meta app ID>`. Add `instagram-stories` to `LSApplicationQueriesSchemes`. Export at 1080 × 1920.
- **TikTok:** save the image to Photos, then send its identifier through Share Kit. If TikTok is missing or not set up, use the share sheet.
- **Strava:** save to Photos, copy the caption, open Strava. Before building the later upload feature, solve sign-in: check whether it needs a client secret, which an open-source app cannot hide.
- Remove location data from every shared photo. The location look (C12) is only words on the picture, and only when the user picks it.

## 4. Starter files

Create these in Milestone 0. Correct them where the real tools disagree, and record the change in `docs/DECISIONS.md`.

### `scripts/cloud-setup.sh`

Paste this into the cloud environment's setup script field as well.

```bash
#!/bin/bash
if ! docker info >/dev/null 2>&1; then
  (nohup dockerd >/tmp/dockerd.log 2>&1 &)
  sleep 8
fi
timeout 200 docker pull swift:6.3-noble || true
exit 0
```

### `scripts/test-core.sh`

```bash
#!/bin/bash
# Runs FlexCore's tests on Linux. Needs no Mac and no network once the image is present.
set -euo pipefail
cd "$(dirname "$0")/.."
if ! docker info >/dev/null 2>&1; then
  (nohup dockerd >/tmp/dockerd.log 2>&1 &)
  sleep 8
fi
docker run --rm --network none -v "$PWD/Packages/FlexCore":/w -w /w swift:6.3-noble swift test "$@"
```

### `scripts/sim.sh`

GitHub's Macs and the mini both use this script.

```bash
#!/bin/bash
# Mac only. Builds FLEX and starts it on simulators. Usage: scripts/sim.sh [phone|watch|both]
set -euo pipefail
cd "$(dirname "$0")/.."
WHAT="${1:-both}"
PHONE_TYPE="${PHONE_TYPE:-iPhone 17}"
WATCH_TYPE="${WATCH_TYPE:-Apple Watch Series 11 (46mm)}"
PRODUCTS="build/Build/Products"

find_device() { xcrun simctl list devices available | grep -F "    $1 (" | grep -oE '[0-9A-F-]{36}' | head -1 || true; }
ensure_device() { # name, type
  local id; id="$(find_device "$1")"
  [ -n "$id" ] || id="$(xcrun simctl create "$1" "$2")"
  echo "$id"
}
build() { # scheme, platform
  xcodebuild build -project FLEX.xcodeproj -scheme "$1" -derivedDataPath build \
    -destination "generic/platform=$2 Simulator" CODE_SIGNING_ALLOWED=NO
}

[ -d FLEX.xcodeproj ] || xcodegen generate
mkdir -p build
PHONE="$(ensure_device "FLEX iPhone" "$PHONE_TYPE")"
WATCH="$(ensure_device "FLEX Watch" "$WATCH_TYPE")"
xcrun simctl pair "$WATCH" "$PHONE" >/dev/null 2>&1 || true # already paired
printf 'PHONE=%s\nWATCH=%s\n' "$PHONE" "$WATCH" > build/devices.env

if [ "$WHAT" != watch ]; then
  build FLEX iOS
  xcrun simctl bootstatus "$PHONE" -b
  xcrun simctl install "$PHONE" "$PRODUCTS/Debug-iphonesimulator/FLEX.app"
  xcrun simctl launch "$PHONE" com.dominicdawes.flex
fi
if [ "$WHAT" != phone ]; then
  build FLEXWatch watchOS
  xcrun simctl bootstatus "$WATCH" -b
  xcrun simctl install "$WATCH" "$PRODUCTS/Debug-watchsimulator/FLEXWatch.app"
  xcrun simctl launch "$WATCH" com.dominicdawes.flex.watchkitapp
fi
[ -n "${CI:-}" ] || open -a DeviceHub
```

### `scripts/screenshots.sh`

The apps read `FLEXDemo` and `FLEXScreen` as launch arguments, in debug builds only. `FLEXDemo` loads fixed sample data into a temporary database. `FLEXScreen` opens one screen. Add each new screen to the lists.

```bash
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
```

### `scripts/ci-report.sh`

```bash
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
  if [ -f "$OUT/build.log" ] && grep -qE 'error:|failed' "$OUT/build.log"; then
    echo; echo '## Errors'; echo; echo '```text'
    grep -E 'error:|failed' "$OUT/build.log" | sort -u | head -40
    echo '```'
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
if [ -f "$OUT/build.log" ]; then tail -c 200000 "$OUT/build.log" > "$OUT/log.tmp" && mv "$OUT/log.tmp" "$OUT/build.log"; fi
cd "$OUT"
rm -rf .git
git init -q -b results
if [ -n "$AUTH" ]; then git config "${AUTH%% *}" "${AUTH#* }"; fi
git add -Af .
git -c user.name=flex-ci -c user.email=flex-ci@users.noreply.github.com commit -qm "Results for $COMMIT"
git push -qf "$REMOTE" "HEAD:refs/heads/ci-results/$BRANCH"
```

### `scripts/get-shots.sh` (for Claude)

```bash
#!/bin/bash
# Downloads the latest results for a branch into a temp folder.
set -euo pipefail
cd "$(dirname "$0")/.."
BRANCH="${1:-$(git branch --show-current)}"
DEST="${DEST:-/tmp/flex-shots}"
git fetch -q origin "ci-results/$BRANCH"
rm -rf "$DEST"; mkdir -p "$DEST"
git archive FETCH_HEAD | tar -x -C "$DEST"
head -4 "$DEST/README.md"
ls "$DEST/screenshots" 2>/dev/null || true
echo "Saved to $DEST"
```

### `scripts/get-shots.ps1` (for Windows)

```powershell
# Downloads the latest results for a branch into %TEMP%\flex-shots and opens the folder.
param([string]$Branch = (git branch --show-current), [switch]$Project)
$ErrorActionPreference = "Stop"
$dest = Join-Path $env:TEMP "flex-shots"
$zip = "$dest.zip"
git fetch origin "ci-results/$Branch"
if ($LASTEXITCODE -ne 0) { throw "No results yet for $Branch" }
git archive --format=zip -o $zip FETCH_HEAD
if (Test-Path $dest) { Remove-Item $dest -Recurse -Force }
Expand-Archive $zip $dest
if ($Project) {
  if (Test-Path FLEX.xcodeproj) { Remove-Item FLEX.xcodeproj -Recurse -Force }
  Copy-Item (Join-Path $dest "FLEX.xcodeproj") . -Recurse
}
Invoke-Item $dest
```

### `scripts/mini-setup.sh` (phase 2)

```bash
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
```

### `Packages/FlexCore/Package.swift`

```swift
// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlexCore",
    platforms: [.iOS(.v18), .watchOS(.v11), .macOS(.v15)],
    products: [.library(name: "FlexCore", targets: ["FlexCore"])],
    targets: [
        .target(name: "FlexCore"),
        .testTarget(name: "FlexCoreTests", dependencies: ["FlexCore"]),
    ]
)
```

The platform values are the newest that tools version 6.0 knows. The app targets set the real minimum of 26.

### `project.yml` (phase 1 only)

```yaml
name: FLEX
options:
  bundleIdPrefix: com.dominicdawes
  deploymentTarget: { iOS: "26.0", watchOS: "26.0" }
settings:
  base:
    SWIFT_VERSION: "6.0"
    MARKETING_VERSION: "0.1.0"
    CURRENT_PROJECT_VERSION: "1"
packages:
  FlexCore: { path: Packages/FlexCore }
  FlexStore: { path: Packages/FlexStore }
targets:
  FLEX:
    type: application
    platform: iOS
    sources: [App, Shared]
    settings:
      base: { PRODUCT_BUNDLE_IDENTIFIER: com.dominicdawes.flex }
    info:
      path: App/Info.plist
      properties:
        UILaunchScreen: {}
        NSSupportsLiveActivities: true
        NSHealthShareUsageDescription: FLEX reads body weight, heart rate and workouts to show your progress.
        NSHealthUpdateUsageDescription: FLEX saves your finished workouts to Apple Health.
        LSApplicationQueriesSchemes: [instagram-stories]
    entitlements:
      path: App/FLEX.entitlements
      properties:
        com.apple.developer.healthkit: true
        com.apple.security.application-groups: [group.com.dominicdawes.flex]
    dependencies:
      - package: FlexCore
      - package: FlexStore
      - target: FLEXWatch
      - target: FLEXWidgets
  FLEXWatch:
    type: application
    platform: watchOS
    sources: [Watch, Shared]
    settings:
      base: { PRODUCT_BUNDLE_IDENTIFIER: com.dominicdawes.flex.watchkitapp }
    info:
      path: Watch/Info.plist
      properties:
        WKApplication: true
        WKCompanionAppBundleIdentifier: com.dominicdawes.flex
        WKBackgroundModes: [workout-processing]
        NSHealthShareUsageDescription: FLEX reads heart rate during workouts.
        NSHealthUpdateUsageDescription: FLEX saves your finished workouts to Apple Health.
    entitlements:
      path: Watch/FLEXWatch.entitlements
      properties:
        com.apple.developer.healthkit: true
    dependencies:
      - package: FlexCore
      - package: FlexStore
  FLEXWidgets:
    type: app-extension
    platform: iOS
    sources: [Widgets]
    settings:
      base: { PRODUCT_BUNDLE_IDENTIFIER: com.dominicdawes.flex.widgets }
    info:
      path: Widgets/Info.plist
      properties:
        NSExtension: { NSExtensionPointIdentifier: com.apple.widgetkit-extension }
    entitlements:
      path: Widgets/FLEXWidgets.entitlements
      properties:
        com.apple.security.application-groups: [group.com.dominicdawes.flex]
    dependencies:
      - package: FlexCore
schemes:
  FLEX:
    build: { targets: { FLEX: all } }
  FLEXWatch:
    build: { targets: { FLEXWatch: all } }
```

Add test targets once the empty apps build. Put `FLEX.xcodeproj`, `build/` and `results/` in `.gitignore`.

**When the mini is ready,** replace this file:

1. Run `xcodegen generate` on the mini and open the project in Xcode.
2. Convert each source folder with **Convert to Folder**, so new files need no project change.
3. Choose **JSON** as the project format in the File inspector.
4. Check that both apps build, commit `FLEX.xcodeproj`, remove it from `.gitignore`, and delete `project.yml`. The scripts then use the committed project.

### `.github/workflows/ci.yml`

```yaml
name: CI
on:
  push:
    branches-ignore: ["ci-results/**"]
permissions:
  contents: write
concurrency:
  group: ci-${{ github.ref }}
  cancel-in-progress: true
jobs:
  core:
    runs-on: ubuntu-latest
    container: swift:6.3-noble
    steps:
      - uses: actions/checkout@v4
      - run: swift test --package-path Packages/FlexCore
  apple:
    needs: core
    runs-on: xcode-27
    timeout-minutes: 45
    steps:
      - uses: actions/checkout@v4
      - run: xcodebuild -version && xcrun simctl list runtimes
      - name: Generate the project
        run: |
          mkdir -p results
          if [ ! -d FLEX.xcodeproj ]; then
            brew install xcodegen
            xcodegen generate
          fi
      - name: Build both apps and start them
        run: |
          set -o pipefail
          bash scripts/sim.sh both 2>&1 | tee results/build.log
      - name: Take screenshots
        run: bash scripts/screenshots.sh results
      - name: Publish results
        if: ${{ !cancelled() }}
        env:
          BRANCH: ${{ github.ref_name }}
          STATUS: ${{ job.status }}
        run: bash scripts/ci-report.sh results "$BRANCH" "$GITHUB_SHA" "$STATUS"
```

`xcode-27` is a [GitHub runner label](https://docs.github.com/en/actions/reference/runners/github-hosted-runners). If it is unavailable, use `macos-26` and select Xcode 27. If a simulator system is missing, add `xcodebuild -downloadPlatform watchOS`.

Results go to a branch because Claude's cloud environment may be unable to download GitHub's logs and artifacts, which are served from another host. It can fetch a branch. Each run replaces the last one, so the repository does not fill up with pictures. In a public repo, anyone can see them, so screenshots use demo data only.

Add test steps for `FLEX` and `FLEXWatch` as soon as those test targets exist, writing to the same `build.log`.

### `.vscode/tasks.json`

```json
{
  "version": "2.0.0",
  "tasks": [
    { "label": "FLEX: get screenshots (Windows)", "type": "shell",
      "command": "powershell -ExecutionPolicy Bypass -File scripts/get-shots.ps1", "problemMatcher": [] },
    { "label": "FLEX: run iPhone and Watch (mini)", "type": "shell",
      "command": "bash scripts/sim.sh both", "problemMatcher": [] },
    { "label": "FLEX: run iPhone (mini)", "type": "shell",
      "command": "bash scripts/sim.sh phone", "problemMatcher": [] },
    { "label": "FLEX: run Watch (mini)", "type": "shell",
      "command": "bash scripts/sim.sh watch", "problemMatcher": [] },
    { "label": "FLEX: test logic (mini or Windows)", "type": "shell",
      "command": "swift test --package-path Packages/FlexCore", "problemMatcher": [] }
  ]
}
```

### `CLAUDE.md`

```markdown
# FLEX

Native Swift app for iPhone and Apple Watch. Local storage only. No server, no accounts, no hosted AI.
Read docs/PRD.md for requirements (IDs like M6) and HANDOFF.md for architecture and testing.

## Commands
- Logic tests, on Linux: `scripts/test-core.sh`. Run one: `scripts/test-core.sh --filter <name>`
- Push to build both apps on GitHub's Macs. When the run ends: `scripts/get-shots.sh`, then open the PNGs in /tmp/flex-shots
- Check run status: `gh api repos/{owner}/{repo}/actions/runs?branch=<branch>`
- On a Mac only: `scripts/sim.sh both`, then `scripts/screenshots.sh`

## Rules
- If `uname` says Linux, you cannot build Apple targets. Never say one builds or a screen works until a run on a Mac shows it and you have looked at the screenshot.
- Every new screen gets a FLEXScreen name, demo data and an entry in scripts/screenshots.sh.
- Batch work before pushing, because each push starts a Mac build. Run the core tests first.
- Put logic in FlexCore, with tests. FlexCore imports Foundation only. No UIKit, SwiftUI, HealthKit or GRDB.
- Put Apple frameworks behind protocols, with a fake for tests.
- Follow "Rules that protect user data" in HANDOFF.md. Ask before breaking one.
- Give every control an accessibility label. UI tests and VoiceOver both use them.
- Check every new screen in light and dark, at the largest text size, and with Reduce Motion on.
- Do not add a dependency, network call, analytics, login or server without asking.
- Do not copy code or media from openGym (AGPL-3.0, separately licensed media).
- Never commit secrets. Signing keys live only in GitHub Actions secrets.
- One milestone per branch. Name the requirement IDs in each pull request, with screenshots.
- Record decisions and surprises in docs/DECISIONS.md.
```

## 5. Build plan

Finish each milestone before starting the next. Milestones 0–3 can be done in phase 1, with screenshots and automated tests. Dominic then tries them live once the mini is ready. If the mini is late, keep going: Milestone 4 can start with the Watch screens.

| # | Build | Covers | Done when |
| --- | --- | --- | --- |
| 0 | Empty iPhone app, Watch app and widget, plus the phase 1 testing paths | M1 | Core tests pass in the cloud, GitHub builds both apps, and Dominic sees screenshots of both |
| 1 | Models, database, starter library, calculations, export and restore | M2, M10, M16 | A 2,500-session test database loads, and export then restore gives identical data |
| 2 | Tab bar, theme, exercise library, custom exercises, muscle map, workout builder | M7 (building), M11, M14, S1, S6 | A UI test builds a superset workout with "Grant Rows", and screenshots show each step |
| 3 | Full data model and welcome flow (3A), workout and routine creation (3B), then the live workout on iPhone (3C): timer, set rows, rest timer, notes, Alt, interval engine. Details in docs/MILESTONE-3.md. | M5–M7, M12, M13, N2, S7, S9, S14, S18, S19, S22–S28, S32–S36, S47–S51 | Each part passes its check in docs/MILESTONE-3.md. A workout survives a force-quit, and every block type runs correctly. |
| Mini | Phase 2 setup from section 2, at any point after January 4 | | Both simulators run live from Windows, the project is committed as JSON, Dominic has tried Milestones 0–3 by hand, and Instruments shows no hangs, hitches or leaks on his iPhone |
| 4 | Workout details page, dot-art poses across the app, muscle parts, dot-art dumbbell in the welcome flow, activity grid in Logs, then the Watch app and sync, first on paired simulators, then on Dominic's devices | M15, S15, S29, S55, S57, S58, S59 | A finished workout opens on its own page. A Watch-only workout reaches the iPhone once and fills in its day on the grid |
| 5 | Apple Health, Live Activity, rest alarm (AlarmKit) and grid widget | M8, M9, S5, S45, S60 | One workout appears in Health, the Lock Screen stays correct on a real phone, and the rest alarm sounds on a silent, locked one |
| 6 | Dash, Logs, charts, calendar, fatigue, training load, streak-in-danger widget, log a past workout | M3, M4, N1, N3, N4, S16, S40, S41, S46, S52, S54 | Totals match across every screen |
| 7 | Presets, generated routines, simple program builder, Adjusted copies, equipment checklist, camera and photo sharing, music, profile | N5–N7, S10–S13, S17, S20, S21, S30, S31, S37, S44, S53, S56 | An 8-week program shows every week in the plan calendar, and Dominic posts a workout photo to an Instagram Story from his own iPhone |
| 8 | TestFlight, accessibility, speed, privacy text and four weeks of real use | PRD success goals | Version 1.0 is ready for App Review |
| 9 | Release 1.1 features, in the order of the PRD table | S2–S4, S38, S39, S42, S43, C2, C3 | Each requirement passes its check in the PRD |
| 10 | Bring history from old apps: Hevy and Strong first, then others and any CSV | S8 | A real Hevy export and a real Strong export import with the same totals as the old app, a second import adds nothing, and undo removes it all |

After 1.0, follow the release table in the PRD. Create the `program` tables in Milestone 1 even though ready-made plans arrive in 1.1.

**TestFlight from Windows:** a GitHub Actions job archives and uploads the app with an App Store Connect API key and Apple's automatic signing. Keep the key in GitHub Actions secrets, never in Claude's environment. Run this job only when Dominic starts it.

### Tests that must exist

- Estimated max, volume, fatigue and training load, including every boundary in the PRD's state table.
- Timers across pause, midnight, a daylight saving change and a time zone change.
- Each block type from start to finish, including skipped sets.
- Watch messages arriving twice, late and out of order.
- Pounds and kilograms round trips, with no drift.
- Machine weight changes that leave old sessions alone.
- Import files with bad rows, other languages, duplicate workouts and unknown exercises.
- Hostile text in notes and plan files.

## 6. First prompt for Claude Code

```text
Read HANDOFF.md, docs/PRD.md and CLAUDE.md if it exists. Do Milestone 0 only.

Create the starter files, an iPhone app with five empty tabs, a Watch app with one
screen, and an empty grid widget. I have no Mac until after
January 4, so prove the phase 1 paths in this order:
1. scripts/test-core.sh in this environment
2. GitHub Actions building both apps
3. Screenshots of all five iPhone tabs, light and dark, and the Watch screen,
   published to the ci-results branch. Download them and look at each one.

Answer the phase 1 checks in section 7 and write the results in docs/DECISIONS.md.
If a command in the handoff is wrong, fix it and note the change. Do not start
Milestone 1. Finish with a pull request that links the results branch and gives the
exact commands I should run on Windows.
```

Add your screenshots to `docs/references/` and say what you like about each one: layout, color, motion or a specific control.

## 7. Checks

**Phase 1, in Milestone 0:**

- [ ] **Xcode 27 on GitHub.** Does the `xcode-27` runner work, and does it include Watch simulators?
- [ ] **Device names.** Do `iPhone 17` and `Apple Watch Series 11 (46mm)` exist there? If not, set `PHONE_TYPE` and `WATCH_TYPE` from `xcrun simctl list devicetypes`.
- [ ] **Results branch.** Can the workflow push it, and does it give Claude enough to fix a failed build alone?
- [ ] **Run time.** How many minutes does one run take? On a private repo, multiply by $0.062 once the included minutes run out.
- [ ] **GRDB in the cloud.** Can Claude's environment download GRDB? GitHub access there is limited to connected repositories. If it fails, test `FlexStore` on GitHub's Macs. `FlexCore` is unaffected.
- [ ] **Paired simulators.** Can the iPhone and Watch exchange messages on GitHub's Macs? If not, test sync on the mini.

**Phase 2, on the mini:**

- [ ] **Memory and disk.** Do both simulators and a build fit without heavy slowdown?
- [ ] **Screen sharing.** Is it smooth enough to judge layout and taps from Windows?
- [ ] **Free Apple account.** [Apple's list of capabilities](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) allows Apple Health and App Groups without the paid program. Confirm it on your iPhone.

Everything that waits for a Mac or a device is in [docs/HARDWARE.md](docs/HARDWARE.md).

## 8. Known risks

| Risk | Plan |
| --- | --- |
| No live Mac until after January 4 | Keep logic in FlexCore, and check every screen by screenshot. If stuck, use Limrun, or rent a Mac from [about $1 an hour](https://revyl.com/compare/cloud-mac-services-compared/). |
| Screenshots hide problems with motion and touch | Treat Milestones 2 and 3 as unconfirmed until Dominic tries them on the mini |
| The mini is slow or runs out of space | One iPhone and one Watch simulator at a time. Delete `build/` and old simulator systems. |
| Watch sync loses or doubles sets | One owner, UUIDs, repeatable messages, and real-device tests in Milestone 4 |
| Apple refuses the Family Controls permission | Ship 1.1 without app blocking and suggest an iOS Focus instead |
| Strava, Spotify or TikTok change their rules | Each is optional and isolated. The share sheet always works. |
| Open-source license conflicts | Choose the license before accepting outside code, and list every asset's source |
