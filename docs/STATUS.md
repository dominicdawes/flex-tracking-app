# Where FLEX stands

Written December 28, 2026, when development moved to a Mac. **Start here in a new Claude Code session,** then read `CLAUDE.md`, `HANDOFF.md` and [HARDWARE.md](HARDWARE.md).

Development is paused. Dominic decides what comes next.

## Branches

Each branch contains the ones above it. **`milestone-9d` has everything.** Check GitHub Actions for its newest build result.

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

The fix is the commit "Fix the photo button's label for Xcode". Pull requests for 7C to 9C need it too.

## Next steps

1. Get `milestone-9d` to pass its iPhone UI tests (see "The last iPhone run"). On a Mac, `scripts/sim.sh both` is much faster than waiting for GitHub.
2. Look at the pictures of every screen that is new since `milestone-5`. Nobody has seen most of them on a simulator yet.
3. Open the pull requests in the order above, with requirement IDs and pictures. Merge only when Dominic says so.
4. Run "Session 1" in [HARDWARE.md](HARDWARE.md) on a real iPhone and Apple Watch. It proves sync, sounds, alarms, Health and the Lock Screen.

## The last iPhone run

Commit `0defb41` on `milestone-9d`, December 28, 2026. It compiled, and the smoke test passed. 11 UI tests failed, and the speed test stopped early, so **there is no speed or memory result for this branch.**

**Fixed on December 29, 2026: opening Share closed FLEX** on iOS 26.5, for a workout and for a split. It never happened on iOS 27.3, so test Share on both. With the fix, both screens open in light, dark and the largest text size. Moving the text, picking a photo, Save to Photos and the share sheet work on an iOS 26.5 simulator. This was checked on a Mac with Xcode 27.3. GitHub has not run it yet, and no real iPhone has. See [DECISIONS.md](DECISIONS.md).

**May be a real bug**
- `testTheActiveRoutineShowsItsWeekAndMonth`: a tap on "Weeks ahead" on a routine's page opened nothing. Dash and Logs have the same button.
- The `iphone-plan-preview-dark` picture shows the Workouts tab, not the plan file, with a second tab bar behind the first.

**Probably the test, because the right screen was open**
- `testCorrectsAnOldWorkout`: the text was typed in front of the name ("fixedLeg day").
- `testLogsAWorkoutFromPaper`: the weight field had no keyboard focus yet.
- `testARuleSaysWhyAndARecordGetsAMedal` and `testBuildsAPlanThatRepeatsInOrder`: the steppers were on screen, but not under the name or type the test looks for.
- `testUsesThenModifiesAReadyMadePlan`: Back goes to "Ready-made plans", and the test expects Workouts.
- `testMusicPlaysDuringAWorkout`: the test ended up in "Pick an exercise" instead of the music sheet.
- `testAGymKeepsItsPlates`: the gym page was open, but without the field name the test looks for.
- `testStaysFastAndSmallWithUse`: it stopped in Profile, at a button that it could not find.

## Known problems


- **Sync still needs real devices.** On `milestone-9d` the paired simulator check passed: both Watch workouts reached the iPhone exactly once, and nothing was left waiting. They arrived late, only after both apps were opened again. Other runs lost the connection or never had one, which is a known weakness of simulators.
- On `milestone-5` and `milestone-6a`, the pictures named `iphone-health-*` show the Workouts tab. `milestone-9d` has the fix.
- `milestone-5` and `milestone-6a` passed every UI test but one: the same Apple Health bug, fixed there since. That fix has not been through a full build of its own.
- The Watch check on `milestone-5` failed once at 49 mm, in `testAnIntervalBlockRuns`. The swipe to the controls did not register, and the test does not try again. The same test passed at 40 mm, and at both sizes on `milestone-4c`. Let the test swipe again when "Done early" is missing.
- On the Training load page, the numbers on the left of the chart overlap the first bar.
- The picture `uitest-outside-island` shows no Dynamic Island. Check it on a real iPhone.
- Some speed rounds have one freeze of 5 to 22 seconds. In the two builds checked closely (`main` and `milestone-5`), the longest ones came while the UI test was reading the screen through accessibility ("Find the … Button"), not while FLEX was handling a tap. That points to the test on a busy Mac, but does not prove it. Settle it with Instruments on a real iPhone, and once with VoiceOver on, which reads screens the same way. The middle round, which decides, is under 1 second in both.

## Not built

| What | Why it waits |
| --- | --- |
| S3, connector for Claude and ChatGPT | Dominic must agree to how it works |
| S4, focus mode | Needs Apple's approval for Family Controls |
| Milestone 8, TestFlight | Needs the paid Apple Developer Program |
| A running workout shown on both devices | Needs real devices to get right |
| Import with a Hevy API key | A file does the same without a network call |

## Waiting for Dominic

- A real export file from Hevy and one from Strong
- A coach to read the season plans before 1.1 ships
- A Meta app ID for Instagram Stories, the TikTok app, the license, and the Apple Developer Program
- Kinder words for "overtrained" and "risk" in the training load labels

## Not in the repository

- The design reference images. They are in `flex-references.zip`, which Dominic copies by hand to `docs/references/`.
- The type checker used on Windows. A Mac does not need it.
