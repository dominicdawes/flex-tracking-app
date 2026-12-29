# Hybrid training: lifts, sprints and machine goals in one workout

**Proposed December 29, 2026. Not built, and not approved yet.** The five new workout types (hybrid, sport-specific, mobility, pilates, recovery) are built.

## The idea

**The set decides the screen, not the workout type.** A hybrid workout goes from squats to a fan bike and back, so a timer picked once for the whole workout is wrong half the time. Each planned set already says what it counts. FLEX reads that and shows the matching screen as the user moves on.

## What is missing today

| Today | Problem |
| --- | --- |
| A timed or distance set in a normal block is a number to type | There is no clock, so a hill sprint between lifts cannot be timed |
| "Target, such as 350 watts" is free text | FLEX cannot show it large, prefill it, or compare it with last time |
| A set counts reps, time or distance | 15 calories on a bike cannot be planned or logged |
| The easy part of an interval is a rest | "40 seconds easy at 120 watts" cannot be planned |
| Every new exercise starts at 3 × 8 reps, or the block's work time | The user changes a fan bike from reps every time |
| "Air Bike" in the library is a bicycle crunch. The air bike is called "Fan Bike". | A search for "air bike" or "assault bike" finds the wrong thing |

## A set gets two parts

1. **What ends it:** reps, time, distance or **calories** (new).
2. **What to hold** (optional, new): **watts**, for the hard part and for the easy part.

| Example | Ends at | Hold |
| --- | --- | --- |
| Fan bike sprint | 20 s | 400 W, then 40 s easy at 120 W |
| Rower for calories | 15 cal | none |
| Hill sprint | 60 m | none, goal time 9.5 s |
| Squat | 5 reps | 225 lb, as now |

Time, calories and average watts are logged as real numbers, so FLEX can show the last time, the best, and a chart.

**FLEX cannot read the bike or rower.** The user types the calories or watts from the machine's screen, in the rest after the effort. Reading a machine over Bluetooth is possible for some of them, but needs real hardware to test, so it is a 1.2 idea.

## The live screens

| The set | Screen | Main button |
| --- | --- | --- |
| Reps | The set list, as now | Check mark |
| One timed effort | **Sprint:** a 3-second count-in, then a large clock counting down | Start, then it ends by itself |
| Distance or calories | **Sprint:** the same count-in, then a clock counting **up**, with the goal and last time's result under it | Start, then Done |
| Hard and easy intervals | **Ring:** the ring that exists, in lime for hard and blue for easy, with the watts for that part in large numbers | Runs by itself |

- After each effort the rest starts, with one field: "Calories?" or "Average watts?". It holds the goal, so a match is one tap. Skipping it keeps the time.
- The user can always go back to the set list. Nothing starts a clock by itself.
- The Watch shows the same three screens. Starting and finishing a sprint from the wrist matters most there.

## The builder

Adding an exercise asks one question, **only when the exercise can be done more than one way** (bikes, rowers, runs, sleds, burpees). A bench press still goes straight in.

| Fan bike, choose one | Fills in |
| --- | --- |
| Last time (if there is one) | The same targets as the last workout |
| Hard and easy intervals | 8 rounds, 20 s hard and 40 s easy |
| Calories | 5 × 15 cal, 90 s rest |
| One steady effort | 20 min |

Then one card shows what matters for that choice, all editable: rounds, hard time, easy time, hard watts, easy watts. Each round can still be changed on its own page.

These numbers are starting values to edit, not coaching advice. Watts stay empty until the user types them or has a last time, because a good number depends on the person.

The choice comes from the exercise. The workout type only decides which choice comes first: intervals for HIIT, sprints and hybrid, and a steady effort for recovery.

## How it is built

| Part | Contents | Risk |
| --- | --- | --- |
| 1. Data | Calories and watts on planned and finished sets. Database version 12, tested from a real version 11 file. Backups, plan files, CSV and sync carry them. "Air Bike" becomes "Air Bike Crunch", and searches for "air bike" and "assault bike" find the Fan Bike. | Highest, because it changes saved data |
| 2. Builder | The question, the card, last time's targets | Low |
| 3. iPhone screens | Sprint screen, watts and easy part on the ring, one-tap logging | Medium: a set must survive a force-quit halfway |
| 4. Watch screens | The same on the wrist | Medium |

Old free-text goals stay as they are. FLEX does not guess numbers from them.

## Open questions for Dominic

1. Should calories and watts be typed after every round, or once at the end? This plan assumes every round, and skipping is always allowed.
2. Should an effort for calories have a time limit, such as 15 calories in 60 seconds?
