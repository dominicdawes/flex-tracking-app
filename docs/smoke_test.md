# Smoke test: one live workout, start to finish

Dominic asked for this on December 27, 2026. It proves that the main path works: start a workout, log sets, handle rest, enter weight.

**Status:** written in Milestone 3C as `UITests/SmokeTests.swift`. It counts as passing only after a Mac run passes and its pictures have been looked at.

## When

- On every Mac build from Milestone 3C on, as `UITests/SmokeTests.swift`. A failed step fails the build.
- It uses the stock workout **Push and pull**. `-FLEXDemo NEW` puts fresh demo data in a file, and `-FLEXDemo KEEP` opens the same file after the force-quit.
- Its first set is a warm-up, so the two finished sets are "Warm-up 1" and "Set 1".
- `testAnIntervalBlockRuns` also runs a circuit on the ring timer, with pictures named `smoke-ring-`.

## Steps

Each step checks the screen, then saves a picture. Tap every control by its accessibility label.

| # | Do | Check | Picture |
| --- | --- | --- | --- |
| 1 | Start the stock workout | The live workout opens and its clock runs | `smoke-1-started` |
| 2 | Tap the weight on the first set. Type an absolute weight, 135 lb | The set shows 135 lb | `smoke-2-weight` |
| 3 | Tap the set's done checkbox | The set is marked done, and rest starts | `smoke-3-set-done` |
| 4 | Tap Pause on the rest timer. Wait 3 seconds | The time stays the same | `smoke-4-rest-paused` |
| 5 | Tap Resume | The time moves again | |
| 6 | Tap Skip on the rest timer | Rest ends, and the next set is ready | `smoke-5-rest-skipped` |
| 7 | On the next set, switch from Weight to Plates. Add one 45 lb and one 10 lb plate per side to the 45 lb bar | The plates and the total, 155 lb, are shown | `smoke-6-plates` |
| 8 | Switch back to Weight | It still says 155 lb | `smoke-7-plates-as-weight` |
| 9 | Tap the done checkbox, then skip the rest | Two sets are done | `smoke-8-two-sets` |
| 10 | Force-quit and reopen FLEX | Both sets and their weights are still there | `smoke-9-reopened` |
| 11 | Finish the workout | The summary shows two sets | `smoke-10-finished` |

The stock workout needs a set rest on its first block, so that Pause and Skip are shown.

## On the Watch

`UITestsWatch/WatchSmokeTests.swift` does the same on a 40 mm and a 49 mm Watch, with pictures named `watchtest-<size>-`. Start, change weight and reps with the Crown, Done, rate the set, pause, skip, lock, force-quit, reopen and finish. A second test runs a circuit.

## After every run

1. Fetch the pictures with `scripts/get-shots.sh`, and the Watch's with `scripts/get-shots.sh <branch>-watch`.
2. Open every `uitest-smoke-` picture. A passing test does not prove that a screen looks right.
3. Send all of them to Dominic, in order, and say what passed or failed.
