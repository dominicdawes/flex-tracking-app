# Where FLEX stands

Written December 28, 2026, when development moved to a Mac. **Start here in a new Claude Code session,** then read `CLAUDE.md`, `HANDOFF.md` and [HARDWARE.md](HARDWARE.md).

Development is paused. Dominic decides what comes next.

## Branches

Each branch contains the ones above it. **`milestone-9j` has everything.** Check GitHub Actions for its newest build result.

| Branch | What it adds | Compiled by Xcode | Pull request |
| --- | --- | --- | --- |
| `main` | Milestones 1 to 4C | Yes. iPhone and Watch checks passed, the paired sync check did not. | Merged, #1 to #13 |
| `milestone-4c` | Sync between iPhone and Watch (M15) | Yes. iPhone and Watch checks passed, the paired sync check did not. | #13, merged |
| `milestone-5` | Apple Health, Lock Screen card, widget, rest alarm (M8, M9, S5, S45, S60) | Yes | None yet |
| `milestone-6a` | Dash, charts, muscle maps, streaks, body weight goals (M3, M4, N1, S16, S40, S41, S46) | Yes | None yet |
| `milestone-6b` | Correcting past workouts, and the plan as a week, month and weeks ahead (N3, N4, S52, S54) | No | None yet |
| `milestone-7a` | Ready-made plans, programs, export, restore, erase (N6, N7, S10, S12, S44, S53, S56) | No | None yet |
| `milestone-7b` | Plan maker, moving sessions, gym weights (S11, S17, S30, S31, S37) | No | None yet |
| `milestone-7c` | Photo sharing, music (S13, S20, S21, N5) | **Fails.** Fixed on `milestone-9d`. | None yet |
| `milestone-10` | Import from Hevy, Strong and others (S8) | **Fails** for the same reason | None yet |
| `milestone-9a` | Progression rules, medals (S39, C2) | No | None yet |
| `milestone-9b` | Plan files, PDF, split pictures, strength balance (S42, S43, C3) | No | None yet |
| `milestone-9c` | Plans that build to a date (S2) | No | None yet |
| `milestone-9d` | Gym detection and reminder (S38), and the fix for the Share screen | **Yes.** Watch and paired sync checks passed. The last GitHub run had 11 failing iPhone UI tests. The two for Share are fixed since. | #14, merged with the Share crash. The fix needs a new one. |
| `milestone-9e` | Progress pictures and sprint times (C7) | Yes, on a Mac. GitHub has not run it yet. | None yet |
| `milestone-9f` | Several stickers on one story, each moved, resized and turned (S13) | Yes, on a Mac. GitHub has not run it yet. | None yet |
| `milestone-9g` | Watch screens for sprints, machines and stretches, breaks between blocks, a touch scale for effort, timers that survive stray taps (M6, M12, M15) | Yes, on a Mac, and on Dominic's iPhone and Watch. GitHub was still running it on December 29, 2026. | None yet |
| `milestone-9h` | A greeting on Dash, quick timers on the Start tab (C14), "Still training?" for forgotten workouts, a count before a Watch workout, a rest that scrolls to the effort scale (M6, M12), a camera with Front, Back and Both and looks to swipe (C12), a female body and denser dots on the muscle maps (S28), and sex in the welcome (S22). Since then: 3D muscle figures and parts of muscles (S59), story looks for metal, glass and location, and on the Watch the week, the streak, details before Start, effort faces and timers that fill the screen (S33, S46, M15) | Yes, on a Mac. This is 0.18.0 build 6. It is on Dominic's iPhone and Watch. The camera works on the iPhone since build 3. | None yet |
| `milestone-9i` | A warning when a muscle gets too much training, with Learn more (C15), interval and sprint timers on the Watch, tap to focus in the camera, the muscle row as a library filter, a description for exercises, timers that fill the screen smoothly, week capsules like the mock-up, exercise bookmarks (S61), shared stories in the month (C16), a streak celebration (S62), the START menu (S63) and more of Apple Health (M8) | Yes, on a Mac. This is 0.19.0 build 7. GitHub has not run it yet. | None yet |
| `milestone-9j` | Stickers on top of a look, 59 of them drawn, a look without text, favorite workouts (S13, C12, S64), who made a plan (S65), sharing one workout (S66), overview and details of a plan (S67), a dictionary (S68) and a new Workouts tab with ready-made workouts (S69). Two GitHub Macs for the iPhone tests. | Yes, on a Mac. This is 0.20.10. | None yet |

The fix is the commit "Fix the photo button's label for Xcode". Pull requests for 7C to 9C need it too.

## Handover on December 31, 2026

Development leaves the MacBook that everything since `milestone-9d` was built on. All branches are pushed. The next Mac starts here.

- **Build 6 is on Dominic's iPhone and Watch** since December 31, 2026. Nobody has reported on it yet. Its free signing **ends on January 5, 2027**, and only a Mac with Xcode can renew it, by installing again on both. After that FLEX does not open until it is installed again. Never delete the app from the iPhone, because the workouts are only there. Export them first (Profile).
- **Tests of build 6,** on the Mac, December 30 and 31, 2026: 318 core, 89 database and 65 iPhone UI tests passed, and 12 Watch UI tests on both sizes. The speed test passed before effort went to 1 to 10: longest wait 0.22 seconds, 88.5 to 89.8 MB, no leaks in FLEX code.
- **Tests of build 7 (0.19.0),** on the Mac, December 31, 2026: 327 core, 90 database and 68 iPhone UI tests passed, and 13 Watch UI tests on both sizes. The speed test passed: longest wait 0.21 seconds, no leaks in FLEX code.
- **Since then, also in 0.19.0:** bookmarks, shared pictures in the month, the START menu, the streak celebration, the activity grid in blocks and more of Apple Health. On the Mac, December 31, 2026: 331 core, 94 database and 74 iPhone UI tests passed, and 13 Watch UI tests on both sizes. The speed test, which also opens these screens, passed: longest wait 0.23 seconds, 90.2 to 91.5 MB, no leaks in FLEX code. The Apple Health part can only be proven on a real iPhone and Watch. After that, the light below the weight line got softer and the streak flame flickers under fireworks: all 74 iPhone UI tests passed again. **Nothing of 0.19 is on a device yet.** Dominic wants to say when.
- **Last changes in 0.19.0:** our own icons, a temporary app icon, a softer light below the weight line, a flickering flame with fireworks, and two turning dumbbells on the welcome page. On the Mac, December 31, 2026: 331 core tests, all 74 iPhone UI tests and all 13 Watch UI tests on 40 mm passed. On 49 mm, 12 passed and `testAnIntervalBlockRuns` crashed once at launch, in `UNUserNotificationCenter.current()`, right after the test tool installed the app. It passed all six repeats. The likely cause is the simulator, which had not registered the app yet. If a crash report from a real device shows the same line, move that call out of `FLEXWatchApp.init`. The speed test passed: longest wait 0.23 seconds, 89.3 to 91.3 MB, no leaks in FLEX code.
- **On Dominic's devices:** build 7 (0.19.0) was installed on the iPhone and the Watch over 0.18.0 on December 31, 2026. Both report the new version. What works there is still to be checked. The signing ends January 5, 2027.
- **Tests of 0.20.9 with the new Workouts tab,** on the Mac, January 1, 2027: 344 core and 97 database tests passed. All 79 iPhone UI tests passed on iOS 27.3 and on 26.5. In the full run on 26.5, the test runner (not FLEX) quit during five history tests while five simulators were starting. All five passed when run again on both 26.5 simulators. All 13 Watch tests passed on both sizes. The speed test passed: longest wait 0.24 seconds, 113.9 to 142.8 MB, no leaks in FLEX code. 0.20.9 is on Dominic's iPhone, not on the Watch, which could not be reached.
- **Tests of 0.20.10** (rulers for rest and weight, the new Lock Screen card, the soft edge under the live header), on the Mac, January 1, 2027: 349 core and 97 database tests and all 13 Watch UI tests on both sizes passed. The iPhone UI tests passed on iOS 27.3 and 26.5, after a fix to one test that looked for a set below the screen. The Lock Screen card changed once more after the full run, and its own tests passed again on both. It is on no device yet: Dominic wants to say when.
- **Speed test of 0.20.10** (`3e9556e`), on the Mac, January 1, 2027. The first run failed on memory by 0.7 MB (101.4 to 142.1 MB, 40 MB more is allowed). The second passed (101.5 to 138.3 MB). Both: longest wait 0.23 seconds in the middle round, no leaks in FLEX code.
- **What the memory growth is:** the second run was sampled every 90 seconds with `footprint`. Memory stayed at 100 to 109 MB for half an hour, rose by 33 MB between two samples, then stayed at 131 to 148 MB. In that step, memory FLEX had freed but iOS had not taken back went from 72 to 24 MB, and memory counted as in use went from 52 to 82 MB. So the system used freed memory again and began to count it; the two together did not grow. What FLEX itself holds grew by 2.6 MB in both runs. When the step comes is chance, which fits results from +1 to +41 MB in earlier runs. Which action sets it off is not known. The limit is unchanged.
- **The Watch fill of 0.20.10 is new.** On 0.20.8, Dominic still saw it move in steps on the real Watch. The system moves it now (`SteadyRise`), also with Reduce Motion on. In the simulator it moves a pixel at a time on both sizes, and all 14 Watch UI tests passed on both, with a new one for rising, pausing and going on. **Only the real Watch can prove it** (docs/HARDWARE.md). The iPhone code did not change, so its tests and the speed test were not run again.
- **The plate editor of 0.20.10 is new (S25):** a 3D bar, competition plates above 405 lb, and the two selectors for the bar and the side. On the Mac, January 1, 2027: 355 core tests passed. All iPhone UI tests passed on iOS 27.3 and 26.5, after fixes to two smoke tests: one tapped a checkbox under the header, and one depended on the list view that another test had left on. The Lock Screen card failed once in the full run, when six fast taps did nothing, and passed both repeats. The speed test passed: longest wait 0.23 seconds in the middle round, 100.1 to 101.8 MB, no leaks in FLEX code. **Smooth sliding on a real iPhone is not proven.**
- **On Dominic's devices:** 0.20.11 (`22bc088` with build number 11) is on the iPhone since January 2, 2027. The Watch could not be reached and still has 0.20.8. Dominic's video of January 1 shows that version: measured, the fill stands still for a second and jumps with the number. Nobody has seen `SteadyRise` on a real Watch yet.
- **On Dominic's devices, later on January 2, 2027:** 0.20.13 on the iPhone, 0.20.12 on the Watch.
- **Tests of 0.20.14** (START menu fans out, the round dumbbell, "Workout complete" in the header), on the Mac, January 2, 2027. All 15 Watch UI tests passed on 40 and 49 mm. The full iPhone suite on 0.20.13 had found the empty space under the last set again, on a busy Mac. After the fix, the tests of every changed screen passed on iOS 27.3 and 26.5, and `testTheLastSetCloses` also with every core of the Mac busy. `testLogsASetFromTheLockScreen` fails now and then while other simulators run, and passes alone.
- **Speed test of 0.20.14** (`9bc9f967`), on the Mac, January 2, 2027. Passed: longest wait 0.23 seconds in the middle round, memory 101.8 to 103.4 MB (40 MB more is allowed), no leaks in FLEX code.
- **Tests of 0.20.11,** on the Mac, January 2, 2027: 358 core tests passed. The iPhone UI tests passed on iOS 27.3 and 26.5, after a fix to `testFinishesTheWelcome`: each run adds to the saved weight, and one simulator had reached 800 lb, the end of the ruler.
- **After 0.20.11, on the Watch:** a tap on the "Ready", 3, 2, 1 count starts at once, and its ring uses `SteadyRise` too. In a recording of the simulator it empties evenly. All 15 Watch UI tests passed on 40 and 49 mm. `testAStretchChangesSides` failed once on 49 mm with four simulators running, and passed when repeated.
- **After 0.20.10: new cards for a rest and for a set, after two mockups by Dominic, and the logo on the Lock Screen and in the Dynamic Island** (S5), and room at the round corners there, January 1, 2027. 357 core tests passed. The card's own test passed on iOS 26.5 (iPhone 17) and 27.3 (18 Pro Max). It had failed twice on an earlier version, while three simulators were starting and the Mac's load was over 150: in one, every tap had counted but the card showed it too late. It is on the iPhone with 0.20.11.
- **GitHub's run of `9f77434`:** core, database, Watch and sync passed. Two test faults, none in FLEX. The speed test stopped without a result, because the library was still filtered to Back: the first tap on the filter most likely only stopped the scrolling list. The test now checks that a filter switched. And `testARuleSaysWhyAndARecordGetsAMedal` fails on Saturdays, which it already was on GitHub's clock: the demo's next workout is then a circuit, which has no rule. The test now picks the workout by name.
- **GitHub's run of `3e9556e`:** the core and database tests passed. The Mac jobs never started, because GitHub had no free Mac within 15 minutes.
- **Lock Screen test:** a run that breaks off leaves a card behind, and iOS can then start FLEX without the demo data. The next test run fails at its first step, and passes when repeated.
- **GitHub's third run of 9J** (`4c5af47`): core, database, sync and the speed test passed. One iPhone UI test failed, `testBuildsASupersetWithGrantRows`, because Xcode 26 could not tell whether a moving button can be touched. The test goes by the button's place now, and GitHub has not run that yet.
- **Tests of 0.20.9 before that,** on the Mac, January 1, 2027: 335 core, 96 database and all 76 iPhone UI tests passed, and all 13 Watch UI tests on 40 mm. On 49 mm, 12 passed and `testAStretchChangesSides` failed once, with five simulators running at the same time. The Watch showed "No workouts yet", so the simulator most likely opened FLEX without the test's launch arguments. It passed all five repeats alone.
- **GitHub's first run of 9J** (`53623a9`): the Watch and sync checks passed. Four iPhone UI tests failed, and two of them found a real fault on iOS 26.5, where the bar of a minimized workout ignored taps. It is fixed. The other two were too strict. The speed test timed out at its start on a busy Mac, and now waits for it to calm down. After the fixes, all 76 iPhone UI tests passed on the Mac, on iOS 26.5 and on 27.3. GitHub's second run (`9562624`): the speed test and the sync check passed (longest wait 1.24 seconds in the middle round, 152.9 to 163.9 MB, no leaks). Two iPhone UI tests failed, because Xcode 26 could not tell whether the row of body areas can be touched. They go by its place now. The Watch check did not run, because GitHub had no free Mac.
- **The speed test passed on 0.20.8,** January 1, 2027: longest wait 0.22 seconds in the middle round, no leaks in FLEX code. **Memory was close to its limit:** 92.9 to 132.2 MB, which is 39.3 MB more, and 40 is allowed. A run before it had 40.5 MB more and failed. Stickers are not the cause, and the real one is not known. It has not run on 0.20.9, which adds only small views.
- **On Dominic's devices:** 0.20.8 was installed on the iPhone and the Watch on January 1, 2027. Both report it.
- **Memory went from 88 to 121 MB in the speed test of 0.19.0** (up to 40 MB more is allowed). FLEX's own memory grew by only 1.7 MB. A second full run went from 88 to 99 MB, with one step of about 10 MB halfway and level before and after it, so memory does not climb with every round. What makes up the rest is not known for certain. Earlier runs did the same (+27 and +19 MB), others did not (+1 MB). The new screens, each opened 14 times in a row, stayed level after the third time.
- **Not seen yet:** a rest with a limit before a new activity (the blue should rise above the lime), and the new animations with Reduce Motion.
- **GitHub:** build 5 failed one Watch test at 49 mm, where a tap right after launch was lost. It could not be repeated in 24 launches. The tests try that tap once more now, so ask Dominic whether the Watch ever ignores a first tap. The iPhone run was canceled before it had a result.
- **Pages that slide in take no touches for about half a second,** so that a double tap cannot press the next button. A UI test must wait for it (`tapOnceStill`).
- **Open question:** may FLEX look up place names through Apple, only when the location look is picked? That is a network call, so not without a yes.
- **Open question:** should an exercise's description also show during a workout? It is left off, because Dominic had the workout's description taken off that screen.
- **Open question:** a map of gym pictures (C17) needs a place in the app, a yes to keeping places with workouts, and a yes to Apple's map, which uses the internet.
- **GitHub's iPhone run of 0.19.0** (`33dba30`) hit its limit of 140 minutes, so most UI tests never ran there. Its speed test did finish: no leaks, 145 to 160 MB, and a longest wait of 1.25 seconds in the middle round (the limit is 1.5). The speed test has a Mac of its own since 9J, with results in `ci-results/<branch>-speed`.
- **GitHub's Watch run of 0.19.0** (`33dba30`) failed 4 tests on both sizes, and the sync check passed. All four were faults in the tests. Three scrolled past a row whose place depends on the weekday, and failed the same way on a Mac with Friday's date. The fourth found one toolbar button several times on watchOS 26.5. Fixed: all 13 Watch tests passed on both sizes with Friday's date, on watchOS 27.3. GitHub's next run (`1807762`) passed all four, also on watchOS 26.5. It failed another test at one size, `testAnIntervalBlockRuns`, where a swipe was lost. That test swipes again since 9J.
- **Stickers (S13) are back** on `milestone-9j`, 0.20.9, before TestFlight. Dominic moved them up from 1.5 on December 31, 2026.
- **Later:** the dash timer in v2.

## Next steps

1. Look at the pictures of every screen that is new since `milestone-5`. Nobody has seen most of them on a simulator yet.
2. Open the pull requests in the order above, with requirement IDs and pictures. Merge only when Dominic says so.
3. Run "Session 1" in [HARDWARE.md](HARDWARE.md) on a real iPhone and Apple Watch. It proves sync, sounds, alarms, Health and the Lock Screen.

## The last iPhone run

Commit `0defb41` on `milestone-9d`, December 28, 2026. It compiled, and the smoke test passed. 11 UI tests failed, and the speed test stopped early, so **there is no speed or memory result for this branch.**

**Fixed on December 29, 2026: opening Share closed FLEX** on iOS 26.5, for a workout and for a split. It never happened on iOS 27.3, so test Share on both. With the fix, both screens open in light, dark and the largest text size. Moving the text, picking a photo, Save to Photos and the share sheet work on an iOS 26.5 simulator. This was checked on a Mac with Xcode 27.3. GitHub has not run it yet, and no real iPhone has. See [DECISIONS.md](DECISIONS.md).

**The other failing UI tests are fixed too** (December 29, 2026, on a Mac). Two were real faults in FLEX: controls whose name VoiceOver read twice, and text buttons that only took a tap on the words ("Weeks ahead", "Add set", "Add load", "Skip", "Set up later"). The rest were mistakes in the tests. The iPhone UI tests ran on iOS 26.5 and 27.3, 76 passes and 3 failures. The two tests behind those failures were corrected, and then passed in repeated runs on both.

**The speed test passed on `milestone-9f`** (December 29, 2026, on a Mac with nothing else running, iOS 27.3 simulator, Debug build). In five measured rounds of every screen, 31 minutes, the longest wait on the main thread was 0.25 seconds, memory went from 94 to 113 MB (up to 40 MB more is allowed), and there were no leaks in FLEX code. It says nothing about scrolling on a real iPhone. The test had stopped early three times before that. Each time the test was at fault: it did not scroll to a row, tapped the tab bar over a row, and could not choose between two Back buttons.

**All 53 iPhone UI tests passed on `milestone-9f`**, on iOS 26.5 and again on 27.3 (December 29, 2026, on a Mac). The speed test ran on its own.

**Still open**
- The `iphone-plan-preview-dark` picture showed the Workouts tab, not the plan file, with a second tab bar behind the first. This could not be repeated: on a Mac the plan file opened in 16 of 16 launches, on iOS 26.5 and 27.3. Nothing was changed for it. Look again in the next GitHub run.
- GitHub has not run any of this yet.

## Known problems


- **Sync still needs real devices.** On `milestone-9d` the paired simulator check passed: both Watch workouts reached the iPhone exactly once, and nothing was left waiting. They arrived late, only after both apps were opened again. Other runs lost the connection or never had one, which is a known weakness of simulators.
- On `milestone-5` and `milestone-6a`, the pictures named `iphone-health-*` show the Workouts tab. `milestone-9d` has the fix.
- `milestone-5` and `milestone-6a` passed every UI test but one: the same Apple Health bug, fixed there since. That fix has not been through a full build of its own.
- The Watch check on `milestone-5` failed once at 49 mm, in `testAnIntervalBlockRuns`. The swipe to the controls did not register, and the test does not try again. The same test passed at 40 mm, and at both sizes on `milestone-4c`. Let the test swipe again when "Done early" is missing.
- The picture `uitest-outside-island` shows no Dynamic Island. Check it on a real iPhone.
- Some speed rounds have one freeze of 5 to 22 seconds. In the two builds checked closely (`main` and `milestone-5`), the longest ones came while the UI test was reading the screen through accessibility ("Find the … Button"), not while FLEX was handling a tap. That points to the test on a busy Mac, but does not prove it. Settle it with Instruments on a real iPhone, and once with VoiceOver on, which reads screens the same way. The middle round, which decides, is under 1 second in both.

## Not built

| What | Why it waits |
| --- | --- |
| S3, connector for Claude and ChatGPT | In 1.2, see "Releases" in [PRD.md](PRD.md#releases) |
| One-tap Instagram and TikTok | In 1.2. They need a Meta app ID and a TikTok developer app. |
| S4, focus mode | In 1.2. How it works without far-reaching access is open. |
| Milestone 8, TestFlight | Needs the paid Apple Developer Program, which is on hold |
| A running workout shown on both devices | Needs real devices to get right |
| Import with a Hevy API key | A file does the same without a network call |

## Waiting for Dominic

- A coach to read the season plans before 1.1 ships
- The license and the Apple Developer Program
- For 1.2: a Meta app ID for Instagram Stories, a TikTok developer app, and how focus mode should work
- Kinder words for "overtrained" and "risk" in the training load labels

## Not in the repository

- The design reference images, which belong in `docs/references/`. They are in the folder "FLEX assets (from the Mac, 2026-12-31)" in Dominic's Google Drive, as `references-01` to `08`.
- In the same folder: the pictures Dominic sent, mockups and screenshots, the working scripts, and the stages of the 3D bodies. The finished bodies are in `scripts/dotart/bodies/`.
- The type checker used on Windows. A Mac does not need it.
