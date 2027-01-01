# Timer test matrix

What a user can do to the timers by accident, and what must happen. Row names are used in the tests.

Three rules keep the clocks right:

1. **A clock is a date, never a counter.** FLEX saves when a rest started. A missed tick, a closed app or a wrong turn cannot make it drift.
2. **One clock at a time.** A rest, an interval or a sprint. Starting one ends the other.
3. **Every clock has an end.** A rest without a limit stops at 30 minutes. A sprint or station that nobody stops ends at 6 hours.

Where a row is tested:

- **Core**: `Packages/FlexCore/Tests/FlexCoreTests/TimerTests.swift`, on every commit
- **iPhone**: `UITests/TimerTests.swift`
- **Watch**: `testTheRestSurvivesStrayTapsAndSwipes` in `UITestsWatch/WatchSmokeTests.swift`, at 40 mm and 49 mm

## Taps on the rest timer

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| R1 | Walks away during a rest that counts up | It stops at 30:00. The log gets 30 minutes at most. | Core |
| R2 | Taps +15 hundreds of times | Never more than 15 minutes left | Core |
| R3 | Taps −15 past zero | The rest ends once. The log keeps the time really rested. | Core |
| R4 | Taps Skip twice | The second tap does nothing, also not to the set behind it or on the page that follows | Core, iPhone, Watch |
| R5 | Taps Pause and Resume 200 times, or twice at once | No time is lost or gained | Core, iPhone |
| R6 | Picks a limit that has already passed | The rest ends. The log keeps the time really rested. | Core |
| R7 | Changes the limit of a paused rest | It stays paused | Core |
| R8 | Takes the limit away | It counts up from where it was | Core |
| R9 | Opens the ruler by accident and cancels | The rest runs on | iPhone |
| R10 | Gives a rest that counts up a limit, then takes it away | It counts down, then up again from the time really rested | iPhone |

## Taps on the sets

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| S1 | Ticks a set, then unticks it | Its rest ends | Core, iPhone |
| S2 | Ticks the next set during the rest | The rest closes and is saved, without the time of the set. A new rest starts. | Core, iPhone |
| S3 | Ticks several sets at once, after the fact | The rest between them is not known, so none is saved | Core |
| S4 | Finishes a block | A break starts. It counts up without a limit, and down with one. | Core |
| S5 | Unticks another set during a rest | The rest runs on | Core |
| S6 | Ticks every set at once | No clock is left | Core |
| S7 | Unticks and ticks the last set | No clock is left | Core |
| S8 | Ticks a set in the list while an interval runs | The interval runs on, and no rest starts next to it | Core |
| S9 | Deletes the set that the rest follows | The rest ends | Core |
| S10 | Removes the exercise whose interval runs | The interval ends | Core |
| S11 | Starts an interval block without sets | No clock starts, because it could never end | Core |
| S12 | Taps Done twice on the Watch | One set, and its rest is not skipped | Watch |

## Wrong turns

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| N1 | Looks at other exercises and comes back | The rest runs on | Core, iPhone |
| N2 | Opens a set that is done | "Up next" still names the next open set | Core |
| N3 | Picks another exercise to do next | "Up next" names it | Core |
| N4 | Changes the rest while looking at another block | The rest between sets changes, not the break | Core |
| N5 | Starts an interval during a rest | The rest ends and is saved | Core |
| N6 | Taps Start twice | The interval does not start over | Core |
| N7 | Starts a sprint during an interval | Nothing happens | Core |
| N8 | Minimizes the workout and opens every tab | The rest runs on | iPhone |
| N9 | Swipes to the controls, the exercises and past the last page | The rest runs on | Watch |
| N10 | Opens the effort screen and goes back | The rest runs on | Watch |

## Pausing, closing and coming back

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| C1 | Skips to the end of a block in a paused workout | The break waits until the workout goes on | Core |
| C2 | Closes FLEX for a second, an hour or a month | Everything that ended is caught up once, without a loop | Core |
| C3 | Comes back after the whole block ended | A break with a limit is over. One without a limit counts, to 30 minutes at most. | Core |
| C4 | Opens a workout whose set is gone | A clock without its set is dropped | Core |
| C5 | Never stops a sprint | Its clock ends at 6 hours | Core |
| C6 | Never finishes a station | Its clock ends at 6 hours | Core |
| C7 | Updates FLEX during a rest | The old rest opens | Core |
| C8 | Goes to the Home Screen and back | The rest shows the right time | iPhone, Watch |
| C9 | Force-quits and opens FLEX again | The rest shows the right time | iPhone, Watch |
| C10 | Changes the phone's clock | The rest shows the same time as before | Core |

## Quick timers on the Start tab

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| Q1 | Closes the screen while a clock runs | The clock stops | iPhone |
| Q2 | Pauses intervals | The time stands still until Resume | Core, iPhone |
| Q3 | Taps Stop during 3, 2, 1 | No time is saved | Core, iPhone |
| Q4 | Opens a workout while a quick timer runs | The quick timer stops | Not yet |

## A forgotten workout

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| F1 | Touches nothing for 15 minutes | FLEX asks "Still training?" | Core, iPhone, Watch |
| F2 | Taps Keep training, or changes anything | It asks again after another 15 quiet minutes | Core, iPhone, Watch |
| F3 | Does not answer for 30 minutes, or comes back the next day | The workout is saved up to its last set | Core, iPhone |
| F4 | Taps Don't ask again | No question. It ends after 3 quiet hours. | Core |
| F5 | Pauses the workout | It is left alone | Core |
| F6 | Runs a timed exercise, or rests with a limit | The 15 minutes start when that ends | Core |
| F7 | Leaves a sprint clock running | It counts as training for 2 hours, then FLEX asks | Core |
| F8 | Never logs a set | The workout is paused, not deleted | Core |
| F9 | Pauses after the last set, then forgets it | The later pause is left out | Core |

## Everything at once

| Row | What the user does | What must happen | Tested |
| --- | --- | --- | --- |
| M | Taps anything at any time: 300 workouts of 200 random taps, waits, pauses, force-quits and clock changes | Never two clocks, never a clock in a paused workout, never a rest without its set, never a loop | Core |

## Not covered yet

- **On real devices:** the wrist down for a whole rest, a phone call, Low Power Mode and an empty battery. See `HARDWARE.md`.
- A workout runs on one device at a time. The iPhone and the Watch never share a running clock, so they cannot disagree.
