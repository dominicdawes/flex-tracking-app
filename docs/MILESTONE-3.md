# Milestone 3: data model, creation flows and live workout

From Dominic's addendum of December 27, 2026. Requirement IDs are in [PRD.md](PRD.md). The work is large, so it ships as three branches, in this order.

| Part | Builds | Covers | Done when |
| --- | --- | --- | --- |
| 3A | Full data model, welcome flow | S18, S19, S22 | A real version 1 database upgrades with nothing lost. A UI test finishes the welcome, and another skips it. |
| 3B | Workout and routine creation flows | S23, S24 | A UI test builds "Planet Fitness PPL6", creating a workout on the way, and drags a day to another weekday |
| 3C | Live workout with both timer modes | M5–M7, M12, M13, N2, S7, S9, S14 | A workout survives a force-quit, and every block type runs correctly |

## 1. Data model

**New** marks what version 1 of the database lacks. It arrives in one forward-only migration, tested from a real version 1 file.

### Shared by exercises, workouts, routines and programs

| Field | Notes |
| --- | --- |
| id, name | |
| createdBy (**new**) | `flex` or `user`. Replaces the exercise's custom flag. Later, imported packs can add a third value. |
| visibility (**new**; not on exercises) | `private` (default) or `shareable`. See "Public" under Open questions. |

### Exercise

| Field | Notes |
| --- | --- |
| muscles | Join table with primary or secondary role |
| alternates | Join table of exercise IDs, best first |
| category, movement, default equipment, archived date | |
| previous weight used | **Looked up, not stored:** the newest logged set of this exercise. A stored copy could disagree with history after an edit or a past workout. |

### Workout

| Field | Notes |
| --- | --- |
| type (**new**) | Lifting, HIIT, sprints or circuit. Sets the suggested blocks and the timer mode. |
| notes | |
| blocks → exercises → planned sets | Exercises live inside blocks, so "exercises included" is read from them |

### Routine: a fixed weekly split

| Field | Notes |
| --- | --- |
| description (**new**) | |
| isActive | |
| parent | Preset it came from, such as PPL or Upper/Lower. Empty for the user's own idea. |
| days | Weekday plus a workout, or no workout for **active rest** (**new**). A weekday that is not listed is a full rest day. |

### Program: a longer plan that builds to a peak

| Field | Notes |
| --- | --- |
| description, isActive, parent, start date (**new**) | |
| target date | The event to peak for |
| phases | Base, build, peak, taper or recovery. The current phase comes from the start date. |
| weeks in each phase | Each week points to a routine, which supplies its days, workouts and exercises |

A program reuses routines instead of copying their fields. **Only one schedule is active at a time,** across routines and programs together. It decides the next workout, alerts and streaks. Active rest days never count as missed.

### Profile (**new**)

| Field | Notes |
| --- | --- |
| name, height, goals | One row. Goals: build muscle, get stronger, lose fat, improve conditioning, train for a sport, stay healthy. Several can be picked. |
| body weight | Dated entries, already in version 1 |
| body fat | Dated entries, marked as estimates |

## 2. Flows

### Welcome (S22)

1. Name
2. Height
3. Weight (S18)
4. Body fat, from rough pictures or a typed number (S19)
5. Goals
6. Apple Health: what FLEX reads and writes, then **Connect** or **Not now**. This step stays hidden until Milestone 5, when FLEX can use the permission.
7. FLEX opens

There is no login. Each step has Skip, and every answer can be changed in Profile. Quitting halfway returns to the same step.

### Create a workout (S23)

1. **Name,** such as "Planet Fitness Upper (version A)"
2. **Type:** lifting, HIIT, sprints or circuit
3. **Blocks:** Add block, with a menu of block types. The workout type decides which ones come first.
4. **Exercises:** Add exercise, inside each block
5. **Rest,** optional for each block. Off by default for lifting, which counts up from the last set. HIIT, sprint and circuit blocks start with a set rest.

### Create a routine (S24)

1. **Name,** such as "Planet Fitness PPL6"
2. **Days:** pick from S, M, T, W, Th, F, Sa
3. **Fill each day in order.** Choose a saved workout, create a new one, or leave it empty for active rest. Deleting the day makes it a full rest day.
4. **New workout** opens the workout flow. Saving it assigns it to that day, then moves on to the next one: finish Monday, then set up Tuesday.
5. **Rearrange:** drag workout cards between weekdays with three-bar handles
6. **Finish,** and choose whether to make it the active schedule

The draft is saved after every step, so quitting never loses it. Generated plans (S11) and the equipment checklist (S17) join this flow in Milestone 7.

## 3. Session timer

| Mode | Used by | What it does |
| --- | --- | --- |
| Gym | Straight sets, pyramid, superset, tri-set, giant set, FCT | Elapsed workout time. Rest counts **up** after each set by default. If the block has a set rest, it counts **down** with −15 s, +15 s, pause, skip and an alert. |
| Interval | HIIT, Tabata, sprints, circuit, EMOM, AMRAP, Hyrox | Runs the block: work, rest, round and station, with sound and haptics at each change. Pause and skip work at any point. |

- The **block** picks the mode, so a lifting workout can end with a Tabata finisher. The workout type only picks the starting blocks.
- A circuit with no work time counts up, and the user taps when each station is done.
- Both modes store dates, not ticks. They stay right through a locked screen, a force-quit or a call.
- One engine in FlexCore drives both, tested without a screen.

## Open questions for Dominic

- **Public:** FLEX has no server or accounts, so there is nowhere to publish a public workout. "Shareable" lets the user send one to someone as a file, or add it to a community pack (C1). Is that enough?
