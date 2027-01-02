# FLEX product requirements

Dec 27, 2026 · @Dominic Dawes

FLEX is a native iPhone and Apple Watch training log for experienced lifters and athletes. It keeps all data on the user’s devices, needs no account, and has no FLEX server.

## Users and goals

FLEX is for people who already know how to train and are tired of logging in Notes or Excel: former athletes, intermediate and advanced lifters, and self-motivated athletes. It does not teach beginners or coach them through a session.

It covers bodybuilding, sport-specific work (basketball, football, Hyrox, sprint shuttles) and timed formats: HIIT, tempo sprints, Tabata, AMRAP, EMOM and French Contrast Training (FCT).

Version 1.0 succeeds if:

- Logging a repeat set takes two taps or fewer, and changing its weight or reps never leaves the live workout screen.
- A workout never loses a logged set, including after a crash, a dead Watch or no signal.
- Every must-have works in airplane mode, except music streaming and posting to other apps.
- You use FLEX for four straight weeks of your own training without going back to Notes or Excel.

## Decisions and assumptions

The brief left these points open, or a platform limit forced a choice. Each row is the reading this PRD uses; change any that are wrong.

| Topic | What FLEX does | Why |
| --- | --- | --- |
| Apple Watch | A companion app that logs sets, runs timers and reads heart rate is a must-have for 1.0. | The brief asks for an iPhone and Watch app, but the must-have list names only iOS. |
| Apple Health and Strava | Apple Health read and write is a must-have. Strava sync is a could-have. Sharing an image for Strava is in 1.0. | Both appear in more than one priority group. |
| Strava posting | 1.0 saves the image and opens Strava, where the user attaches it. A later release uploads the workout with its sets, reps and weights. | [Strava’s upload format](https://developers.strava.com/docs/uploads/) takes strength sets but no photos, and a [developer forum thread](https://communityhub.strava.com/developers-api-7/how-to-upload-a-photo-to-an-activity-13044) says photo upload is closed to ordinary apps. |
| TikTok | FLEX hands the image to TikTok, and the user picks Story or post there. | [TikTok’s Share Kit guide](https://developers.tiktok.com/docs/en/share-kit-ios-quickstart-v2) covers photos but does not mention Stories. |
| AI through MCP | A small open-source FLEX connector runs on the user’s own computer and reads a file the user exports. FLEX hosts nothing. | [Claude’s custom connectors](https://support.claude.com/en/articles/11175166-about-custom-connectors-using-remote-mcp) need a public web address, which a phone-only app does not have. |
| Spotify | The Music tab controls Apple Music. Spotify and Audible get open-app shortcuts. Full Spotify control stays in personal builds. | A new Spotify app is limited to [five approved users](https://developer.spotify.com/blog/2026-02-06-update-on-developer-access-and-platform-security). |
| Log out | The profile has export and erase instead of log out. | There are no accounts. |
| One active routine | Starting a program makes its current week the one active schedule. Any standalone routine becomes inactive. | The brief allows one active routine and also has programs. |
| Periodized plans | Ready-made plans ship in 1.1. A simple program builder (S53) is in 1.0. The periodization wizard waits for 2.0. | The brief lists the first as should-have and the second as version 2. |
| Community exercise library | Shared exercise packs are files in the public GitHub repository, imported by hand. | A central library would need a server. |
| Backup | Export and restore is added as a must-have. | With no cloud, a lost phone would otherwise mean lost history. |
| Minimum versions | iOS 26 and watchOS 26. That covers Apple Watch Series 6 and later, every Ultra, and SE 2 and later. | iOS 26 brings [live workout sessions to iPhone](https://developer.apple.com/videos/play/wwdc2025/322) and [Apple’s on-device model](https://deployedwork.com/writing/apple-foundation-models-primer). |

## Releases

Version 1.0 is every must-have, the five tabs, and the should-haves that shape the live workout. IDs refer to the requirements below.

| Release | Contents |
| --- | --- |
| 1.0 | M1–M16, N1–N7, S1 muscle heatmaps, S5 Live Activity, S6 themes, S7 number animation, S9 Alt button, S10–S12 routine builder and Adjusted presets, S13 photo sharing, S14 increase during a live workout, S15 activity grid, S16 streak-in-danger widget, S17 equipment checklist, S18 body weight picker, S19 body fat picker, S20 in-app camera, S21 more music shortcuts, S22–S24 welcome and creation flows, S25 plates, S26 gyms, S27 large weight display, S28–S36 workout maps, schedules and set logging, S37 gym equipment, S40 body weight goal, S41 lifting totals, S44 CSV export, S45 heart rate without a Watch, S46 streak page, S47 quick add, S48 ring timer, S49 circuit options, S50 bands, S51 routine and program page, S52 plan calendar, S53 simple program builder, S54 week strip and month view, S55 dot-art dumbbell, S56 two-part Profile, S57 workout details page, S58 dot-art poses, S59 muscle parts, S60 rest alarm, S61 exercise bookmarks |
| 1.1 | S2 ready-made periodized plans, S38 gym detection and reminder, S39 progression rules, S42 strength balance, S43 plan files and PDF, C2 PR medals, C3 split sharing, C7 progress pictures, C12 camera and looks to swipe, C14 quick timers, C15 training load card, C16 shared stories in the month, file import (part of S8), and stickers the user drags, turns and sizes on a photo (part of S13). The stickers are in since Milestone 9J, with 24 gym drawings. |
| 1.2, after testing on real hardware | S3 connector for Claude and ChatGPT, S4 focus mode, a one-tap Instagram Story through a Meta app ID (S13), a one-tap TikTok post or Story (S13), full testing of the audio apps and their connections (N5, S21), C9 larger library with demos, C1 exercise packs, C4 Strava workout upload, C5 readiness score, C10 iCloud sync |
| 2.0 (v2) | C6 Workouts Wrapped, C8 periodization builder with automatic suggestions, AI coaching, S8 data from Hevy, Strava, WHOOP and others, C11 workout from a Reel or TikTok, C13 40-yard dash timer |
| 3.0 (v3) | C18 community workouts and routines, free or for a small subscription |

### Where the line is

Dominic's decision, December 29, 2026.

- **1.0 and 1.1 are everything that works offline, inside FLEX:** onboarding, building workouts, timers, logs, calendars, Dash, progress pictures kept in FLEX's own data on the iPhone, and sync with the Watch. The story screen and its overlays belong here too. For now its one supported result is a picture saved to Photos.
- **1.2 is what connects FLEX to other apps and services.** It starts once 1.0 and 1.1 have been tested on Dominic's own iPhone and Watch.

### What v2 means

**v2 is the mature app, after the first TestFlight release** (the one that needs the $99 Apple Developer Program). Decided December 29, 2026.

| Before v2 | Where it stands |
| --- | --- |
| A workout photo as a story post | Built (S13, S20). Save to Photos is what 1.0 promises. The share sheet is there too. One-tap Instagram and TikTok are in 1.2. |
| Stickers on the story: overlays to place on the photo | Built (Milestones 9F and 9J). They go on top of the look (C12) the user swiped to: 59 gym drawings in four styles, stats, top lifts, muscles and a record. Each can be moved, resized and turned. |
| Export all data as JSON, to the iPhone or Google Drive | Built (M16), through the share sheet: Save to Files, or Google Drive when its app is installed. Saving to Drive has not been tried. FLEX never connects to Google itself. |
| Other extras | Added here as Dominic picks them |

| v2 | Note |
| --- | --- |
| Workouts from TikTok or a Reel, read by an AI model (C11) | Was "Someday" |
| AI coaching | The connector it builds on (S3) is in 1.2 |
| Data from other apps: Hevy, Strava, WHOOP and others (S8) | Was 1.2. File import from Hevy, Strong, FitNotes, Fitbod and CSV is already built, and stays visible (see [DECISIONS.md](DECISIONS.md)). Strava's rules, as the PRD notes, keep its data away from AI. |
| Advanced periodization programs, where FLEX suggests progressions and weight increases by itself (C8) | Not to be built yet. The research is in [Program_periodization.md](Program_periodization.md). Ready-made dated plans (S2) and the progression rules a user picks (S39) are already built, and v2 builds on them. |
| 40-yard dash timer (C13): the Watch starts it, passing the iPhone stops it | Research below |

#### 40-yard dash timer

Researched December 29, 2026. Nothing is built or tried.

- **Start:** the Watch can feel the first movement. Apple's [CMBatchedSensorManager](https://developer.apple.com/documentation/coremotion/cmbatchedsensormanager) reads motion 200 times a second on Series 8, Ultra and later.
- **Stop by distance:** [Nearby Interaction](https://developer.apple.com/documentation/nearbyinteraction) measures the distance between Watch and iPhone while both apps are open. One study found an average error [under 20 cm](https://arxiv.org/abs/2303.11220). How often it updates, and how much a body in between disturbs it, needs a test on real devices.
- **Stop by camera:** the iPhone stands at the finish line and sees the runner cross. A study of the Photo Finish app found [errors of about 0.01 seconds, 0.09 at worst](https://www.mdpi.com/1424-8220/24/20/6719).
- **By hand** is [about 0.3 seconds too fast](https://pubmed.ncbi.nlm.nih.gov/20072055/), so a timer that starts and stops itself is worth having.
- **First choice:** start on the Watch, stop with the camera. Try stopping by distance next to it.

**Not planned:** fitness instructors, celebrity routines, 90-day or 6-week transformation plans, running or marathon plans, an Android app, a social feed, accounts, an admin dashboard, any server that Dominic hosts or pays for, or an AI assistant that FLEX hosts or pays for.

### What v3 means

Dominic's idea, January 1, 2027. **v3 opens FLEX to a community** (C18): members share workouts, routines and insights, and others subscribe for free or for a small fee. Nothing is designed or built yet.

It changes decisions that hold until then, so these come first:

- **Accounts and a server.** FLEX has neither today. Publishing and subscribing need both, and the rest of the app must keep working without them.
- **Payments.** Apple usually requires In-App Purchase for digital content, and keeps a share. Check its rules again then. Paying members out needs its own service, taxes and terms.
- **Safety.** Apple requires a way to report, block and remove what users publish. Health claims need rules too.
- **What is already there.** Plan files (S43), “who made it” (S65) and the two blocks of the Workouts tab (S69) are where shared plans would show up.

## Screens

A floating pill at the bottom holds four tabs in this order: Dash, Workouts, Logs, Music. START is a round lime button beside it. The profile picture sits at the top right of every tab.

| Screen | What it holds |
| --- | --- |
| Dash | Streak, most recent lift, next session, sets and volume by muscle, weekly muscle map, overall training load |
| Workouts | One Create card, a row of routines and programs, and a short list of own and ready-made workouts (S69). The exercise library and the dictionary are in a menu. |
| START | “Today’s session” first when a routine or program is active, or the date of the next session on a rest day. Then the five most recent workouts, then an empty workout. A smaller “Log a past workout” button sits below. |
| Live workout | Elapsed time with pause and stop, progress bar with live volume, current block, set rows (weight, reps, RPE or RIR), last time’s numbers, rest timer, Alt, notes, reorder. Card or list view. |
| Finish | Summary, new records, workout note, save to Apple Health, share |
| Logs | History list, ring-style calendar, streak detail, per-exercise history and progress charts, body weight, sets and volume by muscle, weekly muscle load, GitHub-style activity grid |
| Music | Apple Music player and playlists, open-app shortcuts for Spotify, Audible and other audio apps the user picks |
| Profile and settings | Name and photo, units, theme, first day of the week, effort scale, workout screen buttons, gyms and their equipment, machine weights, body weight and goal, body fat estimate, Apple Health access, import, export, erase all data |

**Apple Watch:** pick today’s workout, see the current exercise and target, change weight and reps with the Digital Crown, complete a set, run the rest timer with haptics, and see heart rate and elapsed time. Building and editing workouts stays on iPhone.

**First launch:** a short welcome for name and sex, height, weight, body fat, goals, Apple Health and location (S22). Every step can be skipped, and nothing needs an account.

**Outside the app:** a Home Screen widget with a GitHub-style daily training grid, a widget that warns when a streak is in danger, and a Lock Screen Live Activity with elapsed time, set number, weight, reps and rest countdown.

## Requirements

Each requirement is done when its check passes on a real device or, where noted in the handoff, in a simulator. Until the Mac mini is updated after January 4, 2027, screens are checked by simulator screenshots from GitHub’s Macs and stay unconfirmed until tried live.

### Must-have

| ID | Requirement | Done when |
| --- | --- | --- |
| M1 | Native iOS app in Swift and SwiftUI | It launches offline to Dash with no sign-in. |
| M2 | Personal exercise library that can be extended | The user can search, add, edit and archive exercises, browse them by tapping a muscle on a body map, and filter to the equipment they own. Archiving keeps history. |
| M3 | Weight improvement over time | Each exercise charts top set, estimated one-rep max and volume by day, week, month and year. |
| M4 | Fatigue per muscle group over time | A muscle map switches between three views: where volume went, what is still recovering, and what has gone untrained. A chart shows any muscle’s past 12 weeks. |
| M5 | Workout timer | Start, pause, resume and stop survive locking the phone and force-quitting the app. It handles gym rest periods, and intervals for HIIT, sprint and circuit blocks. |
| M6 | Fast set logging | Set number, weight, reps and RPE are editable in one row. The next set prefills from the last one, and a new workout prefills from last time. Sets can be warm-up, working, drop or rest-pause. Planks, hangs and carries log time, with distance and load if used. |
| M7 | Workout builders | Users can build straight sets, supersets, tri-sets, giant sets, pyramids (each set with its own reps and rest), circuits, HIIT, Tabata, EMOM, AMRAP, tempo sprints, Hyrox and FCT. Each runs with the right order and timer. |
| M8 | Apple Health read and write | A finished workout appears once in Apple Health. It carries active energy, distance and effort. Body weight and body fat typed into FLEX are saved there too. Body weight, body fat, active energy, heart rate for each set, steps and past workouts can be read, and the app still works if access is refused. |
| M9 | Daily grid widget | The Home Screen grid updates after a workout and matches the calendar. |
| M10 | Machine weight memory | Each machine stores its own starting weight, so a Life Fitness leg press and a Hammer Strength leg press can differ. Changing it does not alter past logs. |
| M11 | Drag to reorder | Edit mode shows three-bar handles for exercises and blocks, in templates and live workouts. |
| M12 | Rest timer | It has −15 s, +15 s, pause, resume and skip, and alerts when the phone is locked. A ruler sets any rest up to 15 minutes, or none, also while a rest counts up. |
| M13 | Notes | Notes attach to a workout, exercise or set, are searchable, and are included in exports. |
| M14 | Custom exercises | The user can create “Grant Rows”, pick muscles on a map, choose a category (bodybuilding, athletic, sport-specific, PT/recovery) and see suggested alternates. |
| M15 | Apple Watch companion | A full workout can be logged on the Watch with the iPhone out of reach, and later appears once on the iPhone. The Watch also takes RPE or RIR, fills the screen with the rest countdown, records heart rate for each set, has a Lock button against stray Digital Crown turns, and offers watch face complications. |
| M16 | Export and restore | One export file restores all FLEX data on a new phone. |

### Core screens

| ID | Requirement | Done when |
| --- | --- | --- |
| N1 | Dash | Every card listed under Screens shows real data, or a useful empty state. |
| N2 | START | A scheduled or recent workout starts in two taps from any tab. Today’s session comes first. On a rest day, START says when the next one is. |
| N3 | Log or correct a past workout | The user logs a workout done on paper, edits any saved one, or moves it to the right date. Stats and records recalculate from the corrected history. |
| N4 | Logs | List, calendar and exercise history agree on the same totals. |
| N5 | Music | Apple Music plays, pauses and skips without leaving a live workout. |
| N6 | Profile | Settings, export and erase work without an account. |
| N7 | Presets | PPL, Upper/Lower, full body, 5×5, FCT, HIIT and Hyrox templates can be used as they are, or loaded as ordinary routines that the user can edit. |

### Should-have

| ID | Requirement | Done when |
| --- | --- | --- |
| S1 | Exercise muscle heatmap | Every exercise shows primary and secondary muscles, front and back. Exercise rows carry a tiny version. |
| S2 | Ready-made periodized plans | Plans for Hyrox, powerlifting, wrestling, bodybuilding and dunk training place phases and a peak week before a chosen date. |
| S3 | Claude and ChatGPT access through MCP | An assistant can answer questions from an export and propose a workout, which is added only after the user approves it in FLEX. |
| S4 | Focus mode | **Version 1.2. How it works is open, see [DECISIONS.md](DECISIONS.md).** Chosen apps are blocked during a workout and unblocked when it ends or after a safety limit. |
| S5 | Lock Screen Live Activity | Time, set number, weight, reps and rest are correct while the phone is locked. The user can log a set, skip the rest or go to the next exercise without opening FLEX. Before a set, taps on a ruler change the weight, and − and + change the reps. A rest shows the logged set, its timer with a bar, −15 s, +15 s, what comes next, and **Start set**, which ends the rest. |
| S6 | Dark and light themes | Every screen works in both and follows the system by default. |
| S7 | Number animation | Weight and rep digits roll like a combination lock, and stay still when Reduce Motion is on. |
| S8 | History import | Files from Hevy and Strong import first, then FitNotes, Anneal, Fitbod, JEFIT and StrongLifts, plus any CSV with a date, an exercise and a weight or reps. The user sees a preview, checks the unit, fixes exercise matches, and can undo. Importing the same file twice adds nothing. The way in is Profile picture > scroll down > “Import from another app”. |
| S9 | Alt button | In a live workout, one tap swaps in the backup exercise planned for that slot and keeps its sets and reps. With no backup planned, FLEX offers alternates for the same muscles and pattern, using available equipment. |
| S10 | “Adjusted” presets | A modified preset is saved as a copy, such as “PPL Adjusted”, and the original is unchanged. |
| S11 | Generated routines | The routine flow (S24) also offers a split and builds a full plan from it, which the user can change before finishing. |
| S12 | Modify from the card menu | The three-dot menu on a routine card has Modify, which creates an Adjusted copy. |
| S13 | Photo sharing | The user takes or picks a photo, adds workout charts, and sends it to Instagram Stories, TikTok, Strava or the share sheet. |
| S14 | Increase during a live workout | Each completed set shows its change from the same set the last time the user did this same workout, such as “+10 lb”. The long-term view of each exercise is M3, in Logs. |
| S15 | Activity grid in the app | Logs shows a GitHub-style grid of training days, 13 weeks at a time, with the count of the days on screen. It matches the calendar and the M9 widget, and tapping a day opens it. |
| S16 | Streak-in-danger widget | The Home Screen widget changes its picture and words when the weekly streak will be lost without another session, and changes back after one. |
| S17 | Equipment checklist | The routine builder asks what equipment the user has. Generated plans and Alt (S9) then use only that equipment. The answer can be changed in Profile. |
| S18 | Body weight picker | A ruler-style picker sets the first body weight, in lb or kg, during a short welcome that can be skipped. |
| S19 | Body fat picker | The user picks the closest picture from rough ranges, or types a number. It is optional, dated, labeled as an estimate and never used as medical advice. |
| S20 | In-app camera | The user takes a photo inside FLEX, adds an overlay and sends it with S13 to an Instagram or TikTok Story. Without camera access, the photo picker still works. |
| S21 | More music shortcuts | The user chooses which audio apps appear in the Music tab, such as YouTube Music, TIDAL, SoundCloud, Pocket Casts and Overcast. Each one opens its app. |
| S22 | Welcome flow | Name and sex, height, weight, body fat, goals, Apple Health and location, one step at a time. Each step can be skipped, and FLEX then opens to Dash. |
| S23 | Workout creation flow | The user names a workout, picks a type (lifting, hybrid training, sport-specific, HIIT, sprints, circuit, mobility, pilates or recovery), and adds blocks, exercises and optional rest. With no set rest, a clock counts up. |
| S24 | Routine creation flow | The user names a routine, picks weekdays, and fills each day with a saved or new workout, or leaves it as active rest. Saving a new workout moves on to the next day. Days can be rearranged by dragging. |
| S25 | Plates | In a live set, the user can switch from weight to plates and tap − or + for each plate size. FLEX does the math in lb or kg for a barbell, EZ bar, trap bar, Smith machine or plate-loaded machine, including the bar or machine’s own weight. Each exercise loads plates per side, on a single stack, or not at all. One end of the bar is drawn with the plates on it, and a plate slides on and off. Above 405 lb they are thin competition plates, so 1,000 lb fits on the same bar. A barbell exercise has its own bar, set on its page: standard, training, hex or EZ, or a typed weight. |
| S26 | Gyms that learn | Each workout can have a gym. FLEX remembers which machine the user picks for each exercise at each gym, with its unloaded weight, and fills it in next time. Progress for an exercise covers all its machines. A gym owns its machines, and the exercise stays generic: Shoulder Press can be a 15 lb Hammer at one gym and a 25 lb Matrix at the next, and each session records the gym, machine and unloaded weight used. Machines can be set in three places: My gyms in Profile, the exercise (its page or Edit), and a live workout, where the gym can change too. |
| S27 | Large weight display | A live set shows the selected weight large, and the combined resistance with the machine's own weight small and grey. |
| S28 | Workout muscle map | The iPhone shows a male or a female body, by the sex in Profile. Every workout and session carries a tiny body map of the muscles it works, weighted by volume. Leg day is clear before it is opened. |
| S29 | First day of the week | The user picks Monday or Sunday. Calendar, grid, weekly totals and streaks all follow it. |
| S30 | Move a session | The user moves one session to another day, and the weekly plan stays the same. The user drags it in the plan calendar (S52), where each week has a reset. |
| S31 | Rotation | A routine can repeat in order (A, B, C, A) with no weekdays. The next session is always the next one not done, however the week went. |
| S32 | Quiet workout screen | Each exercise has one menu, and the set number opens that set’s menu. A numbered strip jumps between exercises, with Previous and Next below. The user picks card or list view, and a setting shows the buttons all the time instead. A progress bar ends in the session’s live volume. |
| S33 | Effort as RPE or RIR | The user picks RPE, RIR or neither. Each level has a color and a plain sentence, such as “One more rep possible”. |
| S34 | Swipe a set | Swiping right shows Copy at the left edge. Swiping left shows Delete at the right edge, with Undo. Both are also in the set’s menu. |
| S35 | Bodyweight and per-side sets | Bodyweight exercises ask only for reps, with optional added load such as a dip belt. Lunges and single-arm work log reps per side. |
| S36 | Alerts for loud gyms | The screen stays awake during a workout. An optional flash marks the end of a rest. |
| S37 | Equipment at each gym | Each gym keeps its own bars, plates, dumbbells and machine weight stacks, including uneven steps. Plate math and suggested weights use only what is there. |
| S38 | Gym detection and reminder | With location allowed, FLEX switches to the gym the user walked into. A separate reminder to start, off by default, comes at most once a day and never after training. Gym locations stay on the phone. |
| S39 | Progression rules | A routine or exercise can use a rule from “Progression rules” below. Every target says why it is that number. |
| S40 | Body weight goal | The body weight chart shows a goal line, the weekly rate, and an optional range to lose, gain or hold. |
| S41 | Lifting totals | The user sees each lift as a percentage of body weight, and the total weight they have ever lifted. |
| S42 | Strength balance | Estimated maxes are compared as ratios, using the published Poliquin, Thibaudeau and ATG targets, with the source named. |
| S43 | Plan files and PDF | A routine or program can be sent as a small file that another FLEX user can add, or printed as a PDF. |
| S44 | Spreadsheet export | Workouts and body data export as CSV, beside the full JSON export (M16). |
| S45 | Heart rate without a Watch | AirPods Pro 3 supply heart rate during an iPhone workout. |
| S46 | Streak page | Tapping the streak opens a page with the count, this week’s days, what is still needed, and streak freezes. The rules are under “Training calculations”. |
| S47 | Quick add | Any exercise can be added to a workout from its own page. The user picks a saved workout, the live one or a new one, and FLEX puts it in a new block with last time’s sets. |
| S48 | Ring timer | Interval blocks show a large ring with the time left, the phase, round, station and what comes next, with Pause, Done and Skip. |
| S49 | Circuit options | A circuit or interval block sets time or reps for each station, sets, order, shuffle, rest between stations and rounds, warm-up, cool-down, start delay and alerts. The full list is in [MILESTONE-3.md](MILESTONE-3.md). A timeline shows the phases and the total time. |
| S50 | Bands | The user keeps a list of their bands by color and resistance, and picks one or more for each set. A band can add resistance or help with the movement, as in a pull-up. |
| S51 | Routine and program page | Each routine and program has a home page: picture or muscle map, description, days a week, usual length, gym, schedule and workouts, with Start, Edit and Make active. |
| S52 | Plan calendar | The weeks ahead for the active routine or program, one row per day with its workout. A program, such as an 8-week preseason camp, shows every week to the end, with its week number and phase. It is for looking first. Moving a session (S30) happens here too. |
| S53 | Simple program builder | The user names a program, sets a start date and number of weeks, and picks a saved routine for each week. One routine can fill several weeks at once. A phase for each week and a target date are optional. Making it active follows the one-schedule rule. |
| S54 | Week strip and month view | Under the title of the active routine or program, seven upright capsules show the weekday letter and date. Each outline shows done, planned or rest. Tapping a day shows its workout, with Edit. Swiping left or right changes the week, and a multi-week program shows “Week 3 of 8”. A calendar button switches between this list view and a color-coded month. Both use the same data as S52. |
| S55 | Dot-art dumbbell | The welcome flow shows a pair of slowly turning 3D dumbbells drawn from dots, in the style of the muscle map. Goals are pills that the user taps to pick, as many as they like. With Reduce Motion on, the dumbbells stay still. |
| S56 | Two-part Profile | Profile has a left-aligned serif title and two tabs. **You** holds body stats and goals. **Settings** holds units, theme, live workout options, import, export, connectors such as Claude and ChatGPT (S3), the privacy policy and “Erase all data”. Each item appears when its feature is ready. |
| S57 | Workout details page | A saved or finished workout opens on dot art, then its serif name, a small muscle map and the details below. A finished one shows what was logged, and a planned one shows the plan. Programs get the same page with S53, including start and end dates. This is the look for S51 too. |
| S58 | Dot-art poses | The muscle map also comes running, jumping and in the classical statue pose, from the front and back, and the whole app uses them. Machine and cable exercises show the body at start and stop beside faint, solid equipment. iPhone and Apple Watch each get their own size. |
| S59 | Muscle parts | The map also shows often overlooked muscles: hip flexors, rotator cuff, serratus, tibialis and erector spinae. The user finds muscles in a row of areas, such as back or arms, with small maps. In an exercise, the user can narrow a muscle to its parts, such as upper abs, lower abs or obliques, or wrist flexors or extensors. Only those parts light up. "General", such as "Deltoids (general)", lights up all of them, for users who do not know which part works most. Volume and fatigue still count for the whole muscle. |
| S60 | Rest alarm | When rest ends on a locked iPhone, a real alarm shows and sounds, even on silent or in a Focus. The user turns it on and gives permission once. Without permission, the ordinary notification still comes. Skipping, pausing or changing the rest changes the alarm too, and no alarm is left after the workout. |
| S61 | Exercise bookmarks | A bookmark beside every exercise in the library and on its page. **Bookmarks** is the first filter, and works together with the others and the search, also when picking an exercise for a workout. |
| S62 | Streak celebration | After the workout that finishes the week, a page shows the flame filling up and flickering, fireworks and the new number of weeks. It comes before the story, stands still with Reduce Motion, and a switch in Settings turns it off. iPhone only. |
| S63 | START menu | START opens the next workout, another workout, a progress picture and the two quick timers, each in one tap. While a workout runs, it leads back to it. |
| S64 | Favorite workouts | A heart on a saved workout's page. Favorites have a small heart in the list, and **Favorites** above the saved workouts shows only those. A backup keeps them, and a shared plan leaves them out. |
| S65 | Who made it | Under the title of a workout, routine, program or ready-made plan: “by” and the user's name from Profile, or FLEX's mark and “by FLEX team”. One from someone else's file says “Shared with me”. A changed copy of a ready-made plan is the user's. |
| S66 | Share one workout | On a saved workout's page, as a file for another FLEX user or as a PDF, without weights, gyms or history. Edit, favorite and share stand in one column. |
| S67 | Overview and details of a plan | The page of a program, routine or ready-made plan keeps its figures, name and description on top. Below are two words to tap, with a line under the picked one. Overview comes first: the facts, who it is for, the phases and the split of the week. Details has the exercises, weeks, progression and calendar. |
| S68 | Dictionary | Gym words in plain language, in eight groups: foundational, combinations, intensity, volume, tempo, intervals, effort and planning. Every kind of block and set in FLEX is in it. It opens from the Workouts tab and from a workout's or plan's page, and a block's “i” opens its own word. |
| S69 | Workouts tab in two blocks | One large **Create** card asks for a workout, a routine or a program. Below it is a sideways row of routines and programs: the one in use, the user’s own with the newest first, then ready-made ones. Then a short list of workouts that mixes those just made, done last, added last and favorites with ready-made single workouts, with filters for recent, favorites and five kinds. On opening, the first block is whole on the screen and about two thirds of the second show. **See all** opens every one. The exercise library, the dictionary and adding from a file are in a menu beside Profile. |
| S70 | Opening | When FLEX starts, its name slides out from under the logo, then both fade into the app. It takes about 1.5 seconds, a tap ends it, and it does not play again when the user comes back to FLEX or when a workout is running. |

### Could-have

| ID | Requirement | Note |
| --- | --- | --- |
| C1 | Community exercise packs | Files from the public repository, never a FLEX service |
| C2 | PR medals | Automatic for new weight, rep, estimated max and volume records, shown during the workout as they happen |
| C3 | Share splits and completed workouts | Uses the S13 share screen with a split layout |
| C4 | Strava workout upload | Sends sets, reps and weights. Never reads Strava data. |
| C5 | Fatigue, recovery and readiness score | Uses Apple Health data only, including what WHOOP and others write there |
| C6 | Workouts Wrapped | Version 2.0 or later |
| C7 | Progress pictures | Physique, dunk progress and sprint times on a timeline, with a before-and-after slider. Pictures stay in FLEX's own data on the iPhone. Version 1.1 |
| C8 | Periodization builder | Plans phases of building, loading, peaking and deloading toward a date, on top of S53. See “Mature programs” below. Version 2.0 or later |
| C9 | Larger library with demos | A nice-to-have after the MVP. Goal: over 5,600 exercises, each with an animation or a picture. Needs a source whose license lets FLEX ship it. |
| C10 | iCloud sync | Optional. Keeps the user's Apple devices in step through their own iCloud. No FLEX account or server. See “iCloud sync” below. |
| C12 | Camera with Front, Back and Both, and looks to swipe | The camera fills the screen edge to edge, with a small white shutter and the controls on top of the picture. The user takes a photo with either camera, or both at once with one inside the other, and taps the small one to swap them. It always opens on Front. Then they swipe sideways between looks: volume, location, top lifts, sets, muscles, at a glance, only the name. Both cameras at once needs an iPhone that supports it; the others hide that choice. The muscle look shows the front and back, turned a little, in a pose that fits the workout: statue, sprint, clean, hybrid, Pilates or stretch. Built in Milestone 9H. The photo stays a card while the user swipes. Both cameras at once work on Dominic's iPhone. The first look nudges sideways three times, so that the user sees there are more. |
| C13 | 40-yard dash timer | Starts with the first movement of the Watch, and stops when the runner reaches the iPhone. For v2. |
| C14 | Quick timers | An interval timer and a sprint timer on the Start tab. They log nothing. Built in Milestone 9H, and on the Watch in 9I. |
| C15 | A training load card that explains itself | When a muscle or the overall training load is too high, the muscle map on Dash marks it in red, with one sentence and a **Learn more** button. That opens what FLEX saw, how it worked it out, and what to do, such as an easier day. Reference: Dominic liked the "Major signs" card of the Oura app. It builds on M4 and the training load states below. The red pulses slowly and never flashes, and stands still with Reduce Motion. It is about training, not a diagnosis. Built in Milestone 9I. |
| C16 | Shared stories in the month | FLEX keeps the picture that the user shares of a workout. In Logs, the month shows it small on its day, like the archive of Instagram stories. The workout's page shows it too, opens it large, and can remove it. iPhone only, and only in the month view. Version 1.1 |
| C17 | Where you worked out | A map with the shared gym pictures of a year, such as "12 in Philadelphia". Dominic likes it and has no place for it in the app yet. It needs two decisions first: FLEX would have to keep places with workouts, which it does not do today, and Apple's map loads its tiles from the internet. The story of a gym with a saved place could be a start. No version yet |
| C11 | Workout from a Reel or TikTok | Pie in the sky, for a mature product, with no release yet. From Instagram or TikTok, the user shares a workout video or a vlog to FLEX. A multimodal AI model reads the captions, speech and movements, and drafts a workout with exercises, sets, reps and rests. The user checks and edits it before it is saved. **To settle first:** the share usually passes only a link, not the video, and the apps' rules on reading the video. The AI must run on the iPhone or on the user's own Claude or ChatGPT, because FLEX hosts none. |
| C18 | Community workouts and routines | Members publish their workouts, routines and what they learned from them, for free or for a small fee, and others subscribe to a member. For v3. |

## Data model

Plans and logs are separate. Starting a workout copies the plan into a session, so later edits to a template or machine never change history.

| Object | What it is | Key rules |
| --- | --- | --- |
| Profile | The user, on this device only | Has name, height, goals, and dated body weight and body fat entries |
| Program | A multi-week plan that builds to a peak, such as “Hyrox Chicago 2027 prep” | Has a start date, phases, weeks and an optional target date. Each week points to a routine. |
| Routine | A static split, such as PPL6 or Upper/Lower | Runs on weekdays, where each day has a workout or active rest, or as a rotation in order (S31). Only one schedule, routine or program, is active at a time. |
| Workout | A one-day template | Has a type and ordered blocks |
| Block | One or more exercises done together | Has a type (superset, pyramid, EMOM and so on) and its own timing |
| Exercise | A single movement | Has muscles, category, equipment and alternates |
| Equipment | A bar, machine, dumbbell or band | Machines store brand and starting weight |
| Gym | A place the user trains | Remembers the machine picked for each exercise there, its bars, plates, dumbbells and stacks (S37), and an optional location (S38) |
| Session | A workout that was done | Has start, end, pauses, notes and source device |
| Set log | One completed set | Stores weight, unit, reps or time or distance, RPE, set type, rest, side (S35) and heart rate if available |

**Weight entry:** the total is bar + plates + machine starting weight. Dumbbells are entered per hand. Bodyweight work shows no weight unless the user adds or subtracts load. Bands store their label and an optional estimated resistance, which adds to the total, or takes from it when the band assists. A band with no resistance entered never counts as weight. FLEX keeps the unit the user typed, so 135 lb never becomes 134.9 lb.

Exercises, workouts, routines and programs record who created them: FLEX or the user. Workouts, routines and programs are private unless the user makes them shareable. The full field list is in [MILESTONE-3.md](MILESTONE-3.md). Fields for S28 and later arrive with the milestone that builds them, each in its own database migration.

**Effort** is always stored as RPE. RIR is a display choice: RPE = 10 − RIR.

## Training calculations

The numbers below are starting values, not validated science. They must be easy to change, explained in the app, and never described as medical advice.

- **Estimated one-rep max:** Epley, weight × (1 + reps ÷ 30), for sets of 1–12 reps. A single counts as its own weight.
- **Volume:** total weight × reps, excluding warm-ups. Primary muscles get full credit, secondary muscles get half and auxiliary muscles get a quarter.
- **Workout muscle map (S28):** each muscle’s sets × reps × weight, with the same credits, compared with the hardest-worked muscle in that workout. A template uses last time’s weights. Sets with no weight, such as planks, count as an average set of that workout. If nothing has a weight, FLEX counts sets.
- **Muscle fatigue:** each working set adds load based on RPE, from 0.5 at RPE 6 to 1.3 at RPE 10. Sets with no RPE count as 0.75. Load fades by half every 48 hours for large muscles and every 36 hours for small ones.
- **Session load:** minutes × session RPE. If the user skips session RPE, FLEX uses the average set RPE.
- **Streaks:** weekly by default, counted when the planned number of sessions is met, so rest days do not break them. A rotation has no weekdays, so the user sets how many sessions a week to aim for. A moved session still counts.
- **Streak freezes (S46):** the user earns one for every 4 weeks in a row, and can hold 2. A missed week uses one by itself, and the page says so. Freezes are never sold. Streaks stay weekly even though the reference counts days, because a daily streak would punish rest.

**Overall training load** compares the past 7 days with the past 28 days, both as daily averages. FLEX checks the rows from top to bottom and shows the first match.

| State | Rule |
| --- | --- |
| Building baseline | Fewer than 28 days of history |
| Overtrained | Ratio above 1.5 for 7 days in a row |
| Overtraining risk | Ratio above 1.3 |
| Detrained | Ratio below 0.6, or no session for 14 days |
| Peaking | Ratio 0.6 to below 0.9, with the 28-day load at 90% or more of the user’s 12-week high |
| Rising | Ratio 1.05 to 1.3 |
| Building | Everything else |

### Mature programs

The direction for C8, after the simple builder (S53) and ready-made plans (S2). The goal can be a competition, a preseason or a physique contest.

- **Setup:** goal, target date, days a week, and muscles or lifts to emphasize, grow or maintain
- **Recommended loads:** weight, sets and effort for each phase, worked out from the user's own estimated maxes and history
- **Adjusting:** optional ratings of joint pain, soreness, pump and volume, together with logged performance, change the next week. FLEX shows each change and its reason, and the user approves it.
- **Analysis:** sets, volume and estimated max for each muscle and lift by week, planned against done, with the deload marked
- **Customizing:** every phase, week, day and number can be changed

FLEX takes structure from published methods, not from another app's plans. The research is in [Program_periodization.md](Program_periodization.md).

### Progression rules

These drive S39. The user picks one for a whole routine or a single exercise. The step size, rep range and deload can all be changed.

| Rule | Next target |
| --- | --- |
| Linear | Add weight after every set hits its reps |
| Greyskull LP | The last set is as many reps as possible. Add weight when it reaches the target, and a bigger step when it doubles it. |
| Double | Add reps up to the top of a visible range, then add weight and return to the bottom |
| Triple | Add reps, then sets, then weight |
| Time | Add seconds, for planks, hangs and carries |

- Missed reps never add weight.
- Three misses in a row at one weight count as a stall, and FLEX suggests a 10% deload.
- Suggested weights must be possible with the equipment at that gym (S37).
- Each target explains itself, such as “+5 lb: you hit 3 × 8 last time”. The user can always change it.

## AI

All AI is optional, and every feature works without it.

- **On the device:** Apple’s on-device model can summarize notes, tag an ache to a muscle, and turn typed text into a draft workout. It hides itself on phones without Apple Intelligence.
- **Bring your own assistant:** the FLEX connector runs on the user’s computer inside Claude Desktop or the ChatGPT desktop app. It reads a FLEX export and writes a proposed plan file.
- **Approval:** FLEX shows a proposed plan as a before-and-after preview. Nothing changes until the user taps Add.
- **On a phone:** the Claude and ChatGPT mobile apps cannot reach the connector without a public server. There, the user shares a text summary and opens the plan file that comes back.
- **Limits:** Strava data never goes to an assistant, because [Strava’s policy as summarized here](https://appsforstrava.com/blog/strava-developer-program-changes-2026) bars it. Apple Health data is left out of exports unless the user turns it on.

## Sharing

Sharing is the only social feature. The user takes a photo, picks one or more overlays (name, stats, top lifts, muscle map, personal record or split), moves, resizes and turns each, and chooses where to send it.

| Destination | What happens | Needs |
| --- | --- | --- |
| Instagram Story | Opens the Story editor with the image loaded | A free Meta app ID, [required since January 2023](https://developers.facebook.com/documentation/instagram-platform/sharing-to-stories) |
| TikTok | Opens TikTok with the image, where the user picks Story or post | A TikTok developer app and a website link that returns to FLEX |
| Strava | Saves the image, copies a caption and opens Strava | Nothing in 1.0 |
| Anything else | Opens the iOS share sheet | Nothing |

## Music

The Music tab plays and controls Apple Music for subscribers. Spotify and Audible open in their own apps, because iOS gives FLEX no general way to control another app’s audio.

Full Spotify control can be built for your own phone behind a developer switch. It cannot ship publicly while Spotify’s five-user limit applies.

## Import and exercise content

- **openGym:** the project you described is [openGym](https://github.com/DuarteSantos8/openGym). Its [import guide](https://github.com/DuarteSantos8/openGym/blob/main/docs/DATA_IMPORTS.md) covers Strong, Hevy (file or paid API key), FitNotes, Fitbod, JEFIT, StrongLifts, Gravl, Liftosaur, Liftoff, Anneal, Strava activities and Apple Health body weight. It does not mention Ladder.
- **License:** openGym’s code is AGPL-3.0, and its exercise media is licensed for openGym only. FLEX writes its own importers and copies neither.
- **What to learn from it:** detect the app from the file, turn unknown names into the user's own exercises so nothing is lost, remember each match for next time, skip days that already have a workout, and refuse a damaged file instead of importing half of it. Write FLEX's version from sample files, never from openGym's code.
- **Hevy API key:** a second way in for Hevy Pro users, approved by Dominic. It is FLEX’s only network call of its own, and runs only when the user pastes a key. The key goes only to Hevy, is used once and is never saved.
- **Import flow (S8):** Profile picture > scroll down > **Import from another app**. Then: pick the old app, see how to export from it, choose a CSV file, a JSON file or an API key (only the ways that app supports), check the preview, unit and exercise matches, import, and see a summary with Undo.
- **Body weight:** read straight from Apple Health (M8), so no Health export file is needed.
- **Ladder:** no export format was found. FLEX offers a general CSV template instead until a real Ladder file is available.
- **Starting library:** [free-exercise-db](https://github.com/yuhonas/free-exercise-db) has more than 800 exercises with muscles under the public-domain Unlicense. FLEX uses its text and draws its own muscle maps. FLEX has 897 exercises today, with no pictures or animations. C9 needs another source, because openGym’s demos are licensed for openGym only.

## iCloud sync

**For a release after 1.0.** FLEX never needs a server that Dominic runs or pays for. Sync uses the user's own iCloud account instead (C10).

| Piece | Spec |
| --- | --- |
| Sign-in | None. The iPhone is already signed in to iCloud, so FLEX needs no passkey, password or account. |
| Where data lives | On each device, and in the user's private iCloud storage. Dominic cannot see it, and it counts against the user's storage, not his. |
| Turning it on | Off until the user turns it on in Profile. Everything works without it. |
| Two devices editing at once | Changes merge field by field, and neither overwrites the other |
| Keys the user saves | iCloud Keychain, such as a key for their own Claude or ChatGPT |
| iPhone and Watch | Already sync directly, without iCloud (M15) |

It needs the paid Apple Developer Program, and the question below about Apple's iCloud health rule must be settled first.

## Privacy and quality

- FLEX has no accounts, analytics, ads or tracking, and makes no network calls of its own. The one exception is a Hevy import with an API key (S8), which the user starts. iCloud sync (C10) runs through Apple, only for people who turn it on.
- The welcome asks for the location, and it can be refused. It is used only for the location look of a story (C12), gym detection and the gym reminder (S38). It never enters an export, and leaves the phone only in a picture that the user shares with that look. The copy that FLEX keeps for the month (C16) leaves the location look out.
- Apple Health values are read when needed. Any local copy is kept out of device backups, because [Apple’s rule 5.1.3](https://developer.apple.com/APP-store/review/guidelines/) bars storing personal health information in iCloud.
- FLEX never writes to iCloud unless the user turns on sync (C10). The user chooses where an export goes.
- Sending data to an outside AI needs a clear consent screen, under Apple’s rule 5.1.2.
- Logged sets are saved the moment they are tapped, and a relaunch returns to the live workout.
- **FLEX feels seamless.** Tabs switch and screens open without a visible wait, and lists scroll without stutter. No freeze lasts over 250 ms on a real iPhone, and memory does not keep growing with use. Each milestone is checked for freezes, endless loops and leaks.
- Charts and lists stay smooth with 10 years of history, tested with 2,500 sessions and 60,000 sets.
- VoiceOver, Dynamic Type and Reduce Motion are supported, and color is never the only signal.

## Open questions

- [ ] **Exercise demos (C9), after the MVP:** use pictures or animations? Buy a licensed set, commission one, or have FLEX animate its own dot-art body for the most-used exercises?
- [ ] Which open-source license should FLEX use? This decides whether openGym code could ever be reused.
- [ ] Will you pay for the Apple Developer Program ($99 a year)? TestFlight and the App Store need it. The Mac mini can install FLEX on your own iPhone without it, for 7 days at a time.
- [x] Which Apple Watch? Dominic has an Ultra 2. FLEX supports Series 6 and later, Ultra and later, and SE 2 and later. The smallest screen is 40 mm.
- [ ] Do you have a real Hevy, Strong or Ladder export to test imports with?
- [ ] Do ordinary workout logs count as “personal health information” under Apple’s iCloud rule? [A developer asked a similar question](https://developer.apple.com/forums/thread/844159) and Apple had not replied. Decide before adding any iCloud feature.
- [ ] Has Apple approved the Family Controls permission that focus mode (S4) needs? [Distribution requires a request](https://developer.apple.com/documentation/xcode/configuring-family-controls.md), so send it early.

Linked pages were opened on December 27, 2026. Strava and Spotify rules changed during 2026, so check them again before building those features.
