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
| Periodized plans | Ready-made plans ship in 1.1. The build-your-own periodization wizard waits for 2.0. | The brief lists the first as should-have and the second as version 2. |
| Community exercise library | Shared exercise packs are files in the public GitHub repository, imported by hand. | A central library would need a server. |
| Backup | Export and restore is added as a must-have. | With no cloud, a lost phone would otherwise mean lost history. |
| Minimum versions | iOS 26 and watchOS 26. | iOS 26 brings [live workout sessions to iPhone](https://developer.apple.com/videos/play/wwdc2025/322) and [Apple’s on-device model](https://deployedwork.com/writing/apple-foundation-models-primer). |

## Releases

Version 1.0 is every must-have, the five tabs, and the should-haves that shape the live workout. IDs refer to the requirements below.

| Release | Contents |
| --- | --- |
| 1.0 | M1–M16, N1–N7, S1 muscle heatmaps, S5 Live Activity, S6 themes, S7 number animation, S9 Alt button, S10–S12 routine builder and Adjusted presets, S13 photo sharing, S14 increase during a live workout, S15 activity grid, S16 streak-in-danger widget, S17 equipment checklist, S18 body weight picker, S19 body fat picker, S20 in-app camera, S21 more music shortcuts, S22–S24 welcome and creation flows, S25 plates, S26 gyms, S27 large weight display |
| 1.1 | S2 ready-made periodized plans, S3 FLEX connector for Claude and ChatGPT, S4 focus mode, C2 PR medals, C3 split sharing |
| 1.2 | S8 history import (Milestone 10), C1 exercise packs, C4 Strava workout upload, C5 readiness score |
| 2.0 | C6 Workouts Wrapped, C7 progress pictures, C8 periodization builder |

**Not planned:** fitness instructors, celebrity routines, 90-day or 6-week transformation plans, running or marathon plans, an Android app, a social feed, accounts, a FLEX server, or an AI assistant that FLEX hosts or pays for.

## Screens

The bottom bar has five tabs in this order: Dash, Workouts, START, Logs, Music. START is the large center button. The profile picture sits at the top right of every tab.

| Screen | What it holds |
| --- | --- |
| Dash | Streak, most recent lift, next session, sets and volume by muscle, weekly muscle map, overall training load |
| Workouts | Create Workout, Add Exercise, active routine or program, preset templates (PPL, Upper/Lower, HIIT and more), “Adjusted” copies |
| START | Next scheduled session first, then the five most recent workouts, then an empty workout. A smaller “Log a past workout” button sits below. |
| Live workout | Elapsed time with pause and stop, current block, set rows (weight, reps, RPE), last time’s numbers, rest timer, Alt, notes, reorder |
| Finish | Summary, new records, workout note, save to Apple Health, share |
| Logs | History list, ring-style calendar, streak detail, per-exercise history and progress charts, body weight, sets and volume by muscle, weekly muscle load, GitHub-style activity grid |
| Music | Apple Music player and playlists, open-app shortcuts for Spotify, Audible and other audio apps the user picks |
| Profile and settings | Name and photo, units, theme, available equipment, machine weights, body weight, body fat estimate, Apple Health access, import, export, erase all data |

**Apple Watch:** pick today’s workout, see the current exercise and target, change weight and reps with the Digital Crown, complete a set, run the rest timer with haptics, and see heart rate and elapsed time. Building and editing workouts stays on iPhone.

**First launch:** a short welcome for name, height, weight, body fat, goals and Apple Health (S22). Every step can be skipped, and nothing needs an account.

**Outside the app:** a Home Screen widget with a GitHub-style daily training grid, a widget that warns when a streak is in danger, and a Lock Screen Live Activity with elapsed time, set number, weight, reps and rest countdown.

## Requirements

Each requirement is done when its check passes on a real device or, where noted in the handoff, in a simulator. Until the Mac mini is updated after January 4, 2027, screens are checked by simulator screenshots from GitHub’s Macs and stay unconfirmed until tried live.

### Must-have

| ID | Requirement | Done when |
| --- | --- | --- |
| M1 | Native iOS app in Swift and SwiftUI | It launches offline to Dash with no sign-in. |
| M2 | Personal exercise library that can be extended | The user can search, filter, add, edit and archive exercises. Archiving keeps history. |
| M3 | Weight improvement over time | Each exercise charts top set, estimated one-rep max and volume by day, week, month and year. |
| M4 | Fatigue per muscle group over time | A muscle map shows fatigue now, and a chart shows any muscle’s past 12 weeks. |
| M5 | Workout timer | Start, pause, resume and stop survive locking the phone and force-quitting the app. It handles gym rest periods, and intervals for HIIT, sprint and circuit blocks. |
| M6 | Fast set logging | Set number, weight, reps and RPE are editable in one row. The next set prefills from the last one. |
| M7 | Workout builders | Users can build straight sets, supersets, tri-sets, giant sets, pyramids, circuits, HIIT, Tabata, EMOM, AMRAP, tempo sprints, Hyrox and FCT. Each runs with the right order and timer. |
| M8 | Apple Health read and write | A finished workout appears once in Apple Health. Body weight, heart rate and past workouts can be read, and the app still works if access is refused. |
| M9 | Daily grid widget | The Home Screen grid updates after a workout and matches the calendar. |
| M10 | Machine weight memory | Each machine stores its own starting weight, so a Life Fitness leg press and a Hammer Strength leg press can differ. Changing it does not alter past logs. |
| M11 | Drag to reorder | Edit mode shows three-bar handles for exercises and blocks, in templates and live workouts. |
| M12 | Rest timer | It has −15 s, +15 s, pause, resume and skip, and alerts when the phone is locked. |
| M13 | Notes | Notes attach to a workout, exercise or set, are searchable, and are included in exports. |
| M14 | Custom exercises | The user can create “Grant Rows”, pick muscles on a map, choose a category (bodybuilding, athletic, sport-specific, PT/recovery) and see suggested alternates. |
| M15 | Apple Watch companion | A full workout can be logged on the Watch with the iPhone out of reach, and later appears once on the iPhone. |
| M16 | Export and restore | One export file restores all FLEX data on a new phone. |

### Core screens

| ID | Requirement | Done when |
| --- | --- | --- |
| N1 | Dash | Every card listed under Screens shows real data, or a useful empty state. |
| N2 | START | A scheduled or recent workout starts in two taps from any tab. |
| N3 | Log a past workout | The user sets a date and duration, and stats recalculate for that date. |
| N4 | Logs | List, calendar and exercise history agree on the same totals. |
| N5 | Music | Apple Music plays, pauses and skips without leaving a live workout. |
| N6 | Profile | Settings, export and erase work without an account. |
| N7 | Presets | PPL, Upper/Lower, full body, HIIT and Hyrox templates can be used as they are or modified. |

### Should-have

| ID | Requirement | Done when |
| --- | --- | --- |
| S1 | Exercise muscle heatmap | Every exercise shows primary and secondary muscles, front and back. |
| S2 | Ready-made periodized plans | Plans for Hyrox, powerlifting, wrestling, bodybuilding and dunk training place phases and a peak week before a chosen date. |
| S3 | Claude and ChatGPT access through MCP | An assistant can answer questions from an export and propose a workout, which is added only after the user approves it in FLEX. |
| S4 | Focus mode | Chosen apps are blocked during a workout and unblocked when it ends or after a safety limit. |
| S5 | Lock Screen Live Activity | Time, set number, weight, reps and rest are correct while the phone is locked. |
| S6 | Dark and light themes | Every screen works in both and follows the system by default. |
| S7 | Number animation | Weight and rep digits roll like a combination lock, and stay still when Reduce Motion is on. |
| S8 | History import | Files from Hevy and Strong import first, then Fitbod, FitNotes, JEFIT and StrongLifts, plus any CSV with a date, an exercise and a weight or reps. The user sees a preview, checks the unit, fixes exercise matches, and can undo. Importing the same file twice adds nothing. |
| S9 | Alt button | In a live workout, one tap offers alternates for the same muscles and pattern, using available equipment. |
| S10 | “Adjusted” presets | A modified preset is saved as a copy, such as “PPL Adjusted”, and the original is unchanged. |
| S11 | Generated routines | The routine flow (S24) also offers a split and builds a full plan from it, which the user can change before finishing. |
| S12 | Modify from the card menu | The three-dot menu on a routine card has Modify, which creates an Adjusted copy. |
| S13 | Photo sharing | The user takes or picks a photo, adds workout charts, and sends it to Instagram Stories, TikTok, Strava or the share sheet. |
| S14 | Increase during a live workout | Each completed set shows its change from the same set the last time the user did this same workout, such as “+10 lb”. The long-term view of each exercise is M3, in Logs. |
| S15 | Activity grid in the app | Logs shows a GitHub-style grid of training days. It matches the calendar and the M9 widget, and tapping a day opens it. |
| S16 | Streak-in-danger widget | The Home Screen widget changes its picture and words when the weekly streak will be lost without another session, and changes back after one. |
| S17 | Equipment checklist | The routine builder asks what equipment the user has. Generated plans and Alt (S9) then use only that equipment. The answer can be changed in Profile. |
| S18 | Body weight picker | A ruler-style picker sets the first body weight, in lb or kg, during a short welcome that can be skipped. |
| S19 | Body fat picker | The user picks the closest picture from rough ranges, or types a number. It is optional, dated, labeled as an estimate and never used as medical advice. |
| S20 | In-app camera | The user takes a photo inside FLEX, adds an overlay and sends it with S13 to an Instagram or TikTok Story. Without camera access, the photo picker still works. |
| S21 | More music shortcuts | The user chooses which audio apps appear in the Music tab, such as YouTube Music, TIDAL, SoundCloud, Pocket Casts and Overcast. Each one opens its app. |
| S22 | Welcome flow | Name, height, weight, body fat, goals and Apple Health, one step at a time. Each step can be skipped, and FLEX then opens to Dash. |
| S23 | Workout creation flow | The user names a workout, picks a type (lifting, HIIT, sprints or circuit), and adds blocks, exercises and optional rest. With no set rest, a clock counts up. |
| S24 | Routine creation flow | The user names a routine, picks weekdays, and fills each day with a saved or new workout, or leaves it as active rest. Saving a new workout moves on to the next day. Days can be rearranged by dragging. |
| S25 | Plates | In a live set, the user can switch from weight to plates and tap − or + for each plate size. FLEX does the math in lb or kg. |
| S26 | Gyms that learn | Each workout can have a gym. FLEX remembers which machine the user picks for each exercise at each gym, with its unloaded weight, and fills it in next time. Progress for an exercise covers all its machines. |
| S27 | Large weight display | A live set shows the selected weight large, and the combined resistance with the machine's own weight small and grey. |

### Could-have

| ID | Requirement | Note |
| --- | --- | --- |
| C1 | Community exercise packs | Files from the public repository, never a FLEX service |
| C2 | PR medals | Automatic for new weight, rep, estimated max and volume records |
| C3 | Share splits and completed workouts | Uses the S13 share screen with a split layout |
| C4 | Strava workout upload | Sends sets, reps and weights. Never reads Strava data. |
| C5 | Fatigue, recovery and readiness score | Uses Apple Health data only, including what WHOOP and others write there |
| C6 | Workouts Wrapped | Version 2.0 or later |
| C7 | Progress pictures | Physique, dunk progress and sprint times, version 2.0 or later |
| C8 | Periodization builder | Version 2.0 or later |

## Data model

Plans and logs are separate. Starting a workout copies the plan into a session, so later edits to a template or machine never change history.

| Object | What it is | Key rules |
| --- | --- | --- |
| Profile | The user, on this device only | Has name, height, goals, and dated body weight and body fat entries |
| Program | A multi-week plan that builds to a peak, such as “Hyrox Chicago 2027 prep” | Has a start date, phases, weeks and an optional target date. Each week points to a routine. |
| Routine | A static weekly split, such as PPL6 or Upper/Lower | Each day has a workout or active rest. Only one schedule, routine or program, is active at a time. |
| Workout | A one-day template | Has a type and ordered blocks |
| Block | One or more exercises done together | Has a type (superset, pyramid, EMOM and so on) and its own timing |
| Exercise | A single movement | Has muscles, category, equipment and alternates |
| Equipment | A bar, machine, dumbbell or band | Machines store brand and starting weight |
| Gym | A place the user trains | Remembers the machine picked for each exercise there |
| Session | A workout that was done | Has start, end, pauses, notes and source device |
| Set log | One completed set | Stores weight, unit, reps or time or distance, RPE, set type and rest |

**Weight entry:** the total is bar + plates + machine starting weight. Dumbbells are entered per hand. Bodyweight work can add or subtract load. Bands store their label and an optional estimated resistance. FLEX keeps the unit the user typed, so 135 lb never becomes 134.9 lb.

Exercises, workouts, routines and programs record who created them: FLEX or the user. Workouts, routines and programs are private unless the user makes them shareable. The full field list is in [MILESTONE-3.md](MILESTONE-3.md).

## Training calculations

The numbers below are starting values, not validated science. They must be easy to change, explained in the app, and never described as medical advice.

- **Estimated one-rep max:** Epley, weight × (1 + reps ÷ 30), for sets of 1–12 reps. A single counts as its own weight.
- **Volume:** total weight × reps, excluding warm-ups. Primary muscles get full credit, secondary muscles get half and auxiliary muscles get a quarter.
- **Muscle fatigue:** each working set adds load based on RPE, from 0.5 at RPE 6 to 1.3 at RPE 10. Sets with no RPE count as 0.75. Load fades by half every 48 hours for large muscles and every 36 hours for small ones.
- **Session load:** minutes × session RPE. If the user skips session RPE, FLEX uses the average set RPE.
- **Streaks:** weekly by default, counted when the planned number of sessions is met, so rest days do not break them.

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

## AI

All AI is optional, and every feature works without it.

- **On the device:** Apple’s on-device model can summarize notes, tag an ache to a muscle, and turn typed text into a draft workout. It hides itself on phones without Apple Intelligence.
- **Bring your own assistant:** the FLEX connector runs on the user’s computer inside Claude Desktop or the ChatGPT desktop app. It reads a FLEX export and writes a proposed plan file.
- **Approval:** FLEX shows a proposed plan as a before-and-after preview. Nothing changes until the user taps Add.
- **On a phone:** the Claude and ChatGPT mobile apps cannot reach the connector without a public server. There, the user shares a text summary and opens the plan file that comes back.
- **Limits:** Strava data never goes to an assistant, because [Strava’s policy as summarized here](https://appsforstrava.com/blog/strava-developer-program-changes-2026) bars it. Apple Health data is left out of exports unless the user turns it on.

## Sharing

Sharing is the only social feature. The user takes a photo, picks a chart overlay (top lifts, volume, muscle map, personal record or split), moves it, and chooses where to send it.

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
- **Hevy API key:** left out, because FLEX makes no network calls. The CSV file has the workouts.
- **Ladder:** no export format was found. FLEX offers a general CSV template instead until a real Ladder file is available.
- **Starting library:** [free-exercise-db](https://github.com/yuhonas/free-exercise-db) has more than 800 exercises with muscles under the public-domain Unlicense. FLEX uses its text and draws its own muscle maps.

## Privacy and quality

- FLEX has no accounts, analytics, ads or tracking, and makes no network calls of its own.
- Apple Health values are read when needed. Any local copy is kept out of device backups, because [Apple’s rule 5.1.3](https://developer.apple.com/APP-store/review/guidelines/) bars storing personal health information in iCloud.
- FLEX never writes to iCloud by itself. The user chooses where an export goes.
- Sending data to an outside AI needs a clear consent screen, under Apple’s rule 5.1.2.
- Logged sets are saved the moment they are tapped, and a relaunch returns to the live workout.
- **FLEX feels seamless.** Tabs switch and screens open without a visible wait, and lists scroll without stutter. No freeze lasts over 250 ms on a real iPhone, and memory does not keep growing with use. Each milestone is checked for freezes, endless loops and leaks.
- Charts and lists stay smooth with 10 years of history, tested with 2,500 sessions and 60,000 sets.
- VoiceOver, Dynamic Type and Reduce Motion are supported, and color is never the only signal.

## Open questions

- [ ] Which open-source license should FLEX use? This decides whether openGym code could ever be reused.
- [ ] Will you pay for the Apple Developer Program ($99 a year)? TestFlight and the App Store need it. The Mac mini can install FLEX on your own iPhone without it, for 7 days at a time.
- [ ] Which Apple Watch model do you have, if any? It sets the smallest screen to design for.
- [ ] Do you have a real Hevy, Strong or Ladder export to test imports with?
- [ ] Do ordinary workout logs count as “personal health information” under Apple’s iCloud rule? [A developer asked a similar question](https://developer.apple.com/forums/thread/844159) and Apple had not replied. Decide before adding any iCloud feature.
- [ ] Has Apple approved the Family Controls permission that focus mode (S4) needs? [Distribution requires a request](https://developer.apple.com/documentation/xcode/configuring-family-controls.md), so send it early.

Linked pages were opened on December 27, 2026. Strava and Spotify rules changed during 2026, so check them again before building those features.
