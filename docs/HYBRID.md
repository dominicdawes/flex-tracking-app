# Hybrid training: lifts, sprints and machine goals in one workout

**Approved December 29, 2026. The Watch screens and the data are built in Milestone 9G** (parts 1 to 3 below). The builder question and the iPhone screens (parts 4 and 5) are not built yet. The five new workout types (hybrid, sport-specific, mobility, pilates, recovery) are built, and the crunch that was called "Air Bike" is now "Bicycle Crunch".

**The Watch leads.** Nobody holds a phone during a sprint. Every step below works on the wrist alone, and the iPhone shows the same workout for those who want it.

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

## On the Watch

![Eight Watch screens: heavy squat, activity change, ready, sprint, recover, bike intervals, bike result, mobility](images/hybrid-watch.png)

A drawing, not the running app.

| Moment | What the wrist shows | What it feels like |
| --- | --- | --- |
| Last squat set | The lifting screen: weight, reps, effort, Done | One tap, as now |
| **Activity change** | The rest keeps counting in the top half. The lower half fills with the next activity: icon, name, goal. | A pattern of its own, used for nothing else |
| **Ready** | The whole screen turns lime: round, goal, best, Start | None. It waits for the user. |
| Count-in | 3, 2, 1 | A tap each second, a long one for go |
| **Sprint** | One huge clock, a lime edge, Pause and Done | Taps in the last three seconds if it is timed |
| **Recover** | Blue that drains, the result just made, rounds left, falling heart rate | Taps in the last three seconds, then Ready again |
| Hard and easy | The same draining screen, lime for Hard and blue for Easy, with the watts to hold | A long tap at each change |
| Mobility | A calm ring without lime, the side, what comes next | A tap to change sides |
| Back to lifting | The activity change again, with the barbell icon | The same pattern |

### Rules

- **Activity decides the look:** dark with number cells is lifting, full color with one clock is effort, a ring is mobility. The color is never the only sign: the word, the icon and the layout change too.
- **The change shows only when the activity changes.** Squats to bench keeps the normal rest.
- **A sprint never starts by itself**, because the user may still be walking to the hill. "Start each round when the rest ends" is a switch, off by default. Hard and easy intervals run by themselves after Start.
- **The time is saved the moment the effort ends.** Everything typed afterwards is a correction, so nothing is lost if the user walks off.

### Without the phone

| The user wants to | On the wrist |
| --- | --- |
| Start or finish a round | The big button, double tap (finger and thumb), or the Action button on an Ultra |
| Pause | The round button beside it, or Action and side button together on an Ultra |
| Change the distance, time, calories or watts | The Crown or a swipe up or down on Ready, for this round or all that are left |
| Correct a result | Tap it on Recover |
| Rate the effort | Turn the Crown, swipe up or tap "Rate". A second screen has a large scale to touch. |
| Skip the rest, or a round | "Go now", or Skip on the left page |
| Do one round more or fewer, redo the last one | The left page |
| Do the bike before the hill, or go back to squats | The right page, as now |
| Block sleeves, sweat and rain | Lock on the left page: the Crown and swipes on the numbers do nothing. The buttons still work. |

Double tap needs a Series 9, an Ultra 2 or newer. The Action button needs an Ultra, and the user must choose FLEX for it once in the Watch's Settings. Both are extras: every step also has a button on the screen. Apple allows [one double-tap action per screen](https://developer.apple.com/documentation/watchos-apps/enabling-double-tap) and [one next action for the Action button](https://developer.apple.com/documentation/appintents/actionbuttonarticle), which fits, because each screen here has one main button.

### Must hold up

- **Wrist down:** Apple's workout session, which FLEX already uses, keeps the clock and the taps going. The dimmed screen shows the clock without tenths and without the full lime.
- **Force-quit or empty battery:** the start time is saved when the sprint starts, so opening FLEX again returns to the running clock.
- **40 mm:** the clock and the main button stay full size. The best time goes first when there is no room.
- Reduce Motion stops the draining and rolling. VoiceOver says the activity change aloud.

FLEX times a distance sprint, but does not measure it: the user presses Done at the line. GPS is too coarse for 60 m, and would need the location permission.

## On the iPhone

The same moments in the same colors: the set list for reps, a sprint screen for one effort, and the ring that exists for hard and easy parts, now with watts. After an effort, one field asks for calories or watts and holds the goal, so a match is one tap.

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
| 1. Watch, with today's data | Activity change, Ready, count-in, Sprint, Recover for sets by time or distance. Pause, redo, more or fewer rounds. Mobility ring. | Medium: a sprint must survive a force-quit halfway |
| 2. Data | Calories and watts on planned and finished sets. Database version 12, tested from a real version 11 file. Backups, plan files, CSV and sync carry them. | Highest, because it changes saved data |
| 3. Watch, watts and calories | Hard and easy with watts, the bike result, double tap, the Action button | Medium: the Action button needs the real Ultra |
| 4. Builder | The question, the card, last time's targets | Low |
| 5. iPhone screens | Sprint screen, watts on the ring, one-tap logging | Low |

Part 1 comes first because squats to hill sprints needs no new kind of number, so it can be tried in a real workout before any saved data changes.

Old free-text goals stay as they are. FLEX does not guess numbers from them.

## Open questions for Dominic

1. Should calories and watts be typed after every round, or once at the end? This plan assumes every round, and skipping is always allowed.
2. Should an effort for calories have a time limit, such as 15 calories in 60 seconds?
