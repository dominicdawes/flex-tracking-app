# Milestone 3: data model, creation flows and live workout

From Dominic's addendum of December 27, 2026. Requirement IDs are in [PRD.md](PRD.md). The work is large, so it ships as three branches, in this order.

| Part | Builds | Covers | Done when |
| --- | --- | --- | --- |
| 3A | Full data model, including gyms, and the welcome flow | S18, S19, S22 | A real version 1 database upgrades with nothing lost. A UI test finishes the welcome, and another skips it. |
| 3B | Workout and routine creation flows, with gym and machine picking | S23, S24, S26, S28, S47, S49, S51 | A UI test builds "Planet Fitness PPL6", creating a workout on the way, and drags a day to another weekday |
| 3C | Live workout with both timer modes, plates and the large weight display | M5–M7, M12, M13, N2, S7, S9, S14, S25, S27, S32–S36, S48, S50 | A workout survives a force-quit, every block type runs correctly, and the [smoke test](smoke_test.md) passes with its pictures sent |

## 1. Data model

**New** marks what version 1 of the database lacked. It arrives in one forward-only migration, tested from a real version 1 file.

### Shared by exercises, workouts, routines and programs

| Field | Notes |
| --- | --- |
| id, name | |
| createdBy (**new**) | `flex` or `user`. Replaces the exercise's custom flag. Later, imported packs can add a third value. |
| visibility (**new**; not on exercises) | `private` (default) or `shareable`. See "Public" under Open questions. |

### Exercise

| Field | Notes |
| --- | --- |
| muscles | Join table with a primary, secondary or auxiliary role (auxiliary is **new**). Auxiliary muscles count for a quarter of the volume, a starting value. |
| alternates | Join table of exercise IDs, best first |
| category, movement, default equipment, archived date | |
| previous weight used | **Looked up, not stored:** the newest logged sets of this exercise in history, on the same machine if there are any. A stored copy could disagree with history after an edit or a past workout. |

### Workout

| Field | Notes |
| --- | --- |
| type (**new**) | Lifting, HIIT, sprints or circuit. Sets the suggested blocks and the timer mode. |
| gym (**new**) | Where it is usually done. Can be changed when starting. |
| notes | |
| blocks → exercises → planned sets | Exercises live inside blocks, so "exercises included" is read from them |

### Gym and machines (**new**)

| Object | Fields | Notes |
| --- | --- | --- |
| Gym | name | Such as "Home Planet Fitness" or "College Gym" |
| Machine | brand, name, unloaded weight | Entered once by the user, such as "Matrix Leg Press, 75 lb" |
| Gym machine | gym, exercise, machine | Which machine the user picks for this exercise at this gym |

### History

Every finished set is its own row, and rows are never replaced by plan edits.

| Table | Holds |
| --- | --- |
| Session | Workout, start, end, pauses, time zone, gym, session RPE, notes |
| Session exercise | Exercise, machine and its unloaded weight that day, muscles, targets, note |
| Set | Weight, unit, how it was entered (plates, bar, machine), reps or time or distance, RPE, set type, rest, time finished, note |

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
2. **Gym,** optional. Picks from saved gyms or adds one.
3. **Type:** lifting, HIIT, sprints or circuit
4. **Blocks:** Add block, with a menu of block types. The workout type decides which ones come first.
5. **Exercises:** Add exercise, inside each block
6. **Rest,** optional for each block. Off by default for lifting, which counts up from the last set. HIIT, sprint and circuit blocks start with a set rest.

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

## 4. Gyms that learn (S26)

A gym owns its machines. An exercise belongs to no gym, so "Shoulder Press" stays one exercise everywhere. Set machines in My gyms, on the exercise, or during a workout.

1. A workout has a usual gym. START offers to change it for the day.
2. The first time the user does a machine exercise at a gym, FLEX asks which machine it is, and its unloaded weight if they know it. They can skip this.
3. Next time at that gym, the machine and its unloaded weight are already filled in. At another gym, that gym's machine comes up instead.
4. "Last time" shows the same machine first. If there is none, it shows the newest from any machine and says which.
5. **Progress over time** covers the exercise on every machine, using combined resistance (selected weight plus unloaded weight), with a filter for one machine.

Combined resistance makes machines easier to compare, but not equal: pulleys, levers and sled angles differ between brands. Charts mark each change of machine, and a new machine never counts as a record by itself.

## 5. Weight entry in a live workout

### Large weight (S27)

- **Large:** what the user set, such as **145 lb** on the pin or the plates loaded
- **Small and grey, underneath:** the combined resistance, such as "220 lb with the machine". Hidden when the unloaded weight is unknown or zero.
- For a barbell, the large number includes the bar, because that is how lifters say it. The small text shows the bar and plates.

### Plates (S25)

- A **Weight ↔ Plates** switch on the set row. FLEX remembers the choice for each exercise.
- Plates mode has − and + for each size, and does the math. Both sides load together, with an option for one side.
- **lb:** 45, 35, 25, 10, 5 and 2.5. **kg:** 20, 15, 10 and 5, plus 25, 2.5 and 1.25, which most kg gyms also have.
- Switching from weight to plates fills in the fewest plates that fit, and says so when the exact weight cannot be made.
- Offered for barbells and plate-loaded machines, not for dumbbells or pin machines.

## 6. Additions from the feature list

From Dominic's second list of December 27, 2026. None of it changes 3A.

### In 3B

- **Tiny body map (S28)** on every workout card, and on exercise rows. FLEX works it out in the background and keeps it, so scrolling never waits for it.
- **Backup exercise (S9):** each exercise in a workout can name one, for when the machine is taken.
- **Warm-up, drop and rest-pause sets,** picked from the set's menu. Rest-pause is a new set type.
- **Pyramids** set reps and rest for each set.

### In 3C

| Area | What it does |
| --- | --- |
| Today's session (N2) | Sits at the top of START when a routine or program is active. On a rest day, START shows the next session and its day. |
| Menus (S32) | One menu per exercise: Alt, note, history, reorder, remove. The set number opens the set's menu: type, copy, note, delete. A setting keeps these as visible buttons. |
| View (S32) | Cards show one exercise at a time. List shows them all. |
| Progress bar (S32) | Completed sets out of planned sets, with the session's volume at the end, updated on every set |
| Effort (S33) | RPE, RIR or hidden. Always stored as RPE. |
| Swipe (S34) | Left deletes with Undo, right copies. VoiceOver gets the same two actions. |
| Rest wheel (M12) | Any time up to 15 minutes, or no timer |
| Bodyweight (S35) | Reps only. "Add load" opens the weight field. |
| Per side (S35) | One row holds left and right reps. Volume counts both. |
| Loud gyms (S36) | Screen stays awake while a workout runs and sleeps normally when it is paused or finished. The flash is off by default. |
| Alt (S9) | Swaps in the backup in one tap and keeps the sets and reps |
| Exercise strip (S32) | Numbered circles across the top. The current one has a ring, and each fills as its sets are done. |
| Bands (S50) | Chips under the set, one per band the user owns, each with its color and name. Several can be picked. |

**Bar types (S25):** barbell, EZ bar, trap bar, Smith machine and plate-loaded machines, each with its own weight that the user can change. Smith machine bars vary, so FLEX asks once for each gym.

Each gym's plates, dumbbells and stacks (S37) come in Milestone 7. Until then, plate math assumes every plate size is available.

## 7. Circuits and intervals (S48, S49)

Dominic's references 52 and 53 set the fields, not the look. The builder keeps FLEX's own style.

| Field | Choices | In the data model |
| --- | --- | --- |
| Name, activity | Text, and the Apple Health workout type | Name exists. Activity is **new**. |
| Stations | Exercise, with time, reps or distance | Exists |
| Station target | Free text, such as "350 watts" | **New** |
| Sets | Rounds of the whole list | Exists |
| Order | Rotating: one set of each, then repeat. Grouped: all sets of one, then the next. | **New** |
| Shuffle | Off, once at the start, or every round | **New** |
| Rest between stations | Time or none | Exists |
| Rest between rounds | Time or none. Replaces the station rest there. | **New** |
| Warm-up, cool-down | Time or none | **New** |
| Start delay | Off, 3, 5, 10 seconds or the user's own | **New** |
| Alerts | Sound, spoken names, haptics, and a warning before each change | **New,** one setting for the whole app. Arrives with the timer in 3C. |

New block fields arrive in the 3B database migration. The timeline at the bottom shows every phase in order, with the total time. It says "about" when a station has reps instead of time.

**The running screen (3C):** a ring empties as the phase runs. Inside it are the phase and the time left. Below it are the station, its target with − and +, and "Then" with the next station. Pause, Done and Skip sit at the bottom, and the round and mute are at the top. Done ends a station early or finishes one with reps. All times come from saved dates, so the ring is right after a lock or force-quit.

## 8. Quick add and home pages

- **Quick add (S47):** the exercise page's main button is **Add to workout**. It opens a sheet with the live workout first, then saved workouts, then New workout. A short message confirms it, with Undo.
- **Exercise page:** also shows the user's best and last time once there is history.
- **Routine page (S51):** arrives in 3B with the user's own routines. Presets use the same page in Milestone 7. With no photo, the header is the muscle map of the whole week. FLEX shows no difficulty level, because it is not for beginners.

## Open questions for Dominic

- **Public:** FLEX has no server or accounts, so there is nowhere to publish a public workout. "Shareable" lets the user send one to someone as a file, or add it to a community pack (C1). Is that enough?
