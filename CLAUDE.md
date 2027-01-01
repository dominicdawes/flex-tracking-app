# FLEX

Native Swift app for iPhone and Apple Watch. Local storage only. No server, no accounts, no hosted AI.
Read docs/STATUS.md first: it says where work stopped, and what is proven.
Read docs/PRD.md for requirements (IDs like M6) and HANDOFF.md for architecture and testing.

## Commands
- Turn on the Git hooks, once per clone: `git config core.hooksPath .githooks`. Core tests then run before a commit that changes `Packages`, and core and database tests before every push. Do not skip them with `--no-verify` unless Dominic says so.
- Logic tests, on a Mac, on Linux or in Git Bash on Windows (the last two need Docker running): `scripts/test-core.sh`. Run one: `scripts/test-core.sh --filter <name>`
- Database tests: `PACKAGE=FlexStore scripts/test-core.sh`. Run both suites at the same time.
- Push to build both apps on GitHub's Macs. When the run ends: `scripts/get-shots.sh`, then open the PNGs in the new `results/screenshots/MMDDYYYY_HHMM` folder (local time, ignored by Git)
- The speed test runs on a second Mac. Its report: `scripts/get-shots.sh <branch>-speed`
- The Watch app is checked on a Mac of its own by `scripts/watch-check.sh`. Its pictures: `scripts/get-shots.sh <branch>-watch`
- `scripts/sync-check.sh` checks sync on a paired iPhone and Watch, on a third Mac. Results: `scripts/get-shots.sh <branch>-sync`
- `scripts/tidy.sh` keeps the newest 8 test recordings and 8 screenshot folders. The test and download scripts run it. `--list` shows what it would delete.
- Check run status: `gh api repos/{owner}/{repo}/actions/runs?branch=<branch>`
- Changing a timer: keep every row of [docs/TIMERS.md](docs/TIMERS.md) true, and add a row for a new case
- Smoke test: follow [docs/smoke_test.md](docs/smoke_test.md) on every Mac build once the live workout exists (Milestone 3C). Send Dominic its pictures.
- Track every check that needs a Mac or a real device in [docs/HARDWARE.md](docs/HARDWARE.md). Only tick what someone has seen work.
- On a Mac only: `scripts/sim.sh both`, then `scripts/screenshots.sh`

## Rules
- On Linux or Windows, you cannot build Apple targets. Never say one builds or a screen works until a run on a Mac shows it and you have looked at the screenshot.
- Every new screen gets a FLEXScreen name, demo data and an entry in scripts/screenshots.sh.
- Batch work before pushing, because each push starts a Mac build. Run the core tests first.
- Put logic in FlexCore, with tests. FlexCore imports Foundation only. No UIKit, SwiftUI, HealthKit or GRDB.
- Put Apple frameworks behind protocols, with a fake for tests.
- Follow "Rules that protect user data" in HANDOFF.md. Ask before breaking one.
- Follow docs/style_principles.md for how FLEX should feel, and docs/DESIGN.md for values. Use its color names, never a raw hex code.
- Give every control an accessibility label. UI tests and VoiceOver both use them.
- Check every Watch screen at 40 mm and 49 mm.
- Check every new screen in light and dark, at the largest text size, and with Reduce Motion on.
- Do not add a dependency, network call, analytics, login or server without asking.
- Do not copy code or media from openGym (AGPL-3.0, separately licensed media).
- Never commit secrets. Signing keys live only in GitHub Actions secrets.
- One milestone per branch. Name the requirement IDs in each pull request, with screenshots.
- Record decisions and surprises in docs/DECISIONS.md.
- Add every change a user would notice to CHANGELOG.md. Each milestone raises the minor version in project.yml. The last number is the build, such as 0.20.8 for build 8. Raise it for every install, and never start it over.

## Speed and memory
A seamless app matters most. Check this for every new screen, and before every pull request.
- **Main thread:** no database reads of whole tables, file work or long loops in a view's `body`, `init` or `onAppear`. Load in the background, then update in memory.
- **Lists:** use `List` or a lazy stack for anything that can grow. Rows get ready values and stable IDs. Never fetch, sort or filter inside a row.
- **Redraws:** cache costly results in `@State` with `onChange`. Keep `Canvas` and charts in small views without closures, so typing elsewhere does not redraw them.
- **Loops:** no `onChange` or `didSet` that changes the value it watches. Every timer and `Task` stops when its screen closes.
- **Leaks:** closures and tasks kept by a class capture `[weak self]`. Close every sheet and session object.
- **Tests:** add each new screen to `UITests/PerformanceTests.swift`. It fails on a freeze, growing memory or a leak in FLEX code. Read "Speed and memory" in the run's report.
- A simulator cannot measure real scrolling. Do not call a screen smooth on iPhone until Instruments shows it on a real one.
