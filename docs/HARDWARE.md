# What needs a Mac or a real device

Simulators on GitHub build and check most of FLEX. This page lists what they cannot prove. Tick an item only after someone has seen it work, and add the date.

**Do not call a milestone finished while it has open "Blocks" items here.**

## Milestones

| Milestone | Can be built without hardware | Blocked until a device check |
| --- | --- | --- |
| 3 Live workout | Yes, merged | Sounds on silent, vibration, scrolling, timers on a locked phone |
| 4 Watch and sync | Yes. Simulators cannot prove sync: they often do not connect, and one of two workouts never left the Watch. | Digital Crown feel, wrist taps, real heart rate, sync out of range |
| 5 Health, Lock Screen, alarm, widget | Yes | Alarm on a silent locked phone, one workout in Health, the Lock Screen over a whole workout |
| 6 Dash, charts, calendar, load | **Yes, all of it** | Only smooth scrolling |
| 7 Presets, programs, camera, photo sharing, music | 7A and 7B yes. 7C is built, but only a real iPhone can prove it. | Camera and Save to Photos. Instagram, TikTok and the audio apps wait for 1.2. |
| 8 TestFlight and four weeks of use | No | All of it. Needs the paid Apple Developer Program. |
| 9 Release 1.1 | 9A (progression rules, medals), 9B (plan files, PDF, split pictures, strength balance) and 9C (plans that build to a date) are built. 9D (gym detection and reminder) is built. 9E (progress pictures) is built. | Gym detection needs a walk into a gym. On-device AI needs an Apple Intelligence iPhone. |
| 10 Import from Hevy and Strong | **Yes, all of it.** Built. | Public sample files import correctly. An export from a real account is still untried, and waits until someone has one |

## Session 1: the borrowed Mac

In order of value, so stopping early still helps. About an hour once FLEX is installed.

**With the iPhone (cable)**

- [ ] FLEX installs and opens. *Blocks everything below.*
- [ ] Start a workout, lock the phone, wait for the rest to end: an alert comes at the right second. *Blocks 3*
- [ ] Beeps, ding and voice play with the silent switch on, over music. *Blocks 3*
- [ ] Scroll Workouts, Logs and the exercise library quickly. Note anything that stutters. *Blocks 3*
- [ ] Rest alarm (S60): on silent, locked, and once more in a Focus. No alarm is left after the workout. *Blocks 5*
- [ ] Opening (S70): the logo does not jump or double when FLEX starts, and the name slides out smoothly (new timing in 0.20.13: with 0.20.12, Dominic saw two logos). iOS may keep an old launch screen until the iPhone restarts.
- [ ] The FLEX logo shows on the Lock Screen card and in the small and the open Dynamic Island, and no corner cuts into text or buttons. iOS leaves out pictures it finds too large, which a simulator may not show.
- [ ] Lock Screen card (S5): right weight, set and rest through a whole workout. Log a set and skip a rest from it. Tap + on the weight six times fast: do all six count, and does the card follow within about a second? Simulators drop about one tap in ten and take up to 4 seconds. *Blocks 5*
- [ ] Only one FLEX card shows on the Lock Screen when a rest alarm is also set. *Blocks 5*
- [ ] The streak widget changes at midnight, and after a workout. *Blocks 6*
- [ ] Scroll Dash, and drag a finger over a chart: nothing stutters. *Blocks 6*
- [ ] Connect Apple Health. A finished workout shows up there once. *Blocks 5*
- [ ] In 0.19, iOS asks once for the new Health permissions, when a workout starts or Apple Health opens in Settings. Say yes on the iPhone and the Watch. The next workout has active energy and its effort in the Health app, and a run or a row has its distance once. *0.19*
- [ ] Type a body weight and a body fat. Both are in the Health app, and a correction on the same day replaces them. *0.19*
- [ ] Finish the workout that completes a week. The streak page appears, the iPhone vibrates, and **Post to story** opens after it. *0.19*
- [ ] START, then **Progress picture**, opens the camera. *0.19*
- [ ] Refuse Apple Health in Settings. FLEX still works. *Blocks 5*
- [ ] The grid widget on the Home Screen changes after a workout. *Blocks 5*
- [ ] With Apple Health on, run a circuit with the phone locked: the card follows every station. *Blocks 5*
- [ ] Close FLEX in the app switcher, then log a set on the Lock Screen. It is there when FLEX opens. *Blocks 5*

- [ ] Export everything to Files, and open a spreadsheet export in Numbers. *Blocks 7*
- [ ] Drag a session to another day in the weeks ahead, while the list also scrolls. *Blocks 7*
- [ ] Take a photo in Share, move the text, and save it to Photos. *Blocks 7*
- [ ] Refuse the camera: picking a photo still works. *Blocks 7*
- [ ] Send a plan to another iPhone with AirDrop. A tap on the file opens FLEX and shows the plan. *Blocks 9*
- [ ] In Profile > My gyms, turn on both location switches and save a gym's place. Walk away at least 300 m, close FLEX, and come back: one reminder comes, and Start shows that gym. *Blocks 9*
- [ ] In Profile > Progress pictures, take a photo, pick an older one, and compare them. The older one gets its own date. *Blocks 9*
- [ ] Refuse location, then allow only "While Using": FLEX says what is missing, and everything else works. *Blocks 9*
- [ ] Import a real Hevy or Strong export from Files. The totals match the old app, a second import adds nothing, and Undo takes all of it out. *Blocks 10*
- [ ] Erase all data, then restore that export: everything is back. **Keep the export until you have checked.** *Blocks 7*

**With the Ultra 2**

- [ ] The Watch app installs, and your workouts arrive from the iPhone. *Blocks 4*
- [ ] Turning the Crown changes weight one step at a time, and Lock stops it. *Blocks 4*
- [ ] Taps on the wrist for the last three seconds of a rest, with the wrist down. *Blocks 4*
- [ ] Heart rate shows, and each set keeps its average. *Blocks 4*
- [ ] Turn off Bluetooth and Wi-Fi on the iPhone, finish a Watch workout, turn them on again: it arrives once. *Blocks 4*
- [ ] A Watch workout is in Apple Health once, not twice. *Blocks 4 and 5*
- [ ] Add the complication to a watch face. *Blocks 4*
- [ ] Move a session on the iPhone: the Watch shows it on the new day. *Blocks 7*
- [ ] After an erase on the iPhone, the Watch clears its workouts and sends none back. *Blocks 7*

**On the Mac**

- [ ] Instruments: no hangs, hitches or leaks on the iPhone. `CLAUDE.md` does not allow calling a screen smooth before this.

## Release 1.2: other apps and services

Not needed for Session 1. These start once everything above has passed.

- [ ] Post a workout photo to an Instagram Story. The direct button needs a Meta app ID first. *Blocks 1.2*
- [ ] Strava: the picture is in Photos, the caption can be pasted, and Strava opens. *Blocks 1.2*
- [ ] Apple Music: connect, then play, pause and skip during a workout. A playlist starts. *Blocks 1.2*
- [ ] Every audio app you have opens from the Music tab. *Blocks 1.2*
- [ ] Post a workout photo to TikTok with one tap. Needs a TikTok developer app first. *Blocks 1.2*

## Milestone 9G, on the Watch

Only the real Ultra 2 can show these. Use a workout with squats, then hill sprints, a fan bike and a stretch.

- [ ] Double tap of finger and thumb presses the main button: Next, Start, Done, Go now
- [ ] The Action button starts today's workout, then goes to the next step. Choose FLEX first in the Watch's **Settings > Action Button > Workout**.
- [ ] The taps on the wrist feel different for "go", "rest is over" and "new activity"
- [ ] A sprint keeps its time with the wrist down
- [ ] A fast turn of the Crown and a fast swipe move the weight fast, and a slow one goes step by step
- [ ] Sliding over the effort bars does not turn the page
- [ ] A rest without a limit counts up with the wrist down, and one with a limit taps the wrist when it ends
- [ ] The hint for the Action button and the Crown comes once, not at every workout. The tap that closes it changes nothing. The Action button still does the next step in the second workout, started by touch.
- [x] The camera for stories opens without closing FLEX. It crashed here before 0.18. Dominic took a story with Both on December 30, 2026.
- [ ] The camera for stories: Front, Back and Both show a live picture that is upright, and fills the screen
- [ ] Both: one tap takes the two pictures, and the small one swaps them before and after
- [ ] Each quick zoom does what it says, with one camera and with both. The small picture drags smoothly.
- [ ] The flash, the timer and the volume buttons work, and the camera comes back after a phone call or another app
- [ ] Nothing gets hot or slow after a minute with both cameras on
- [ ] The location look: Apple's question comes after "Add your location", then the right gym and coordinates show. A workout from days ago shows no place, unless its gym has one saved.
- [ ] The rest scrolls smoothly to the effort scale with the Digital Crown, without a burst of taps, and the clock stays at the top. Then each click rates.
- [ ] "Ready", 3, 2, 1 taps the wrist at every number. Drop your wrist during the count: the workout runs anyway.
- [ ] A tap on the count starts at once, and a double tap does not finish the first set. The ring empties without steps (after 0.20.11).
- [ ] A workout discarded within a minute leaves nothing in Apple Health
- [ ] After 15 quiet minutes with the iPhone locked, "Still training?" comes, and each of its three buttons works. The same on the Watch with the wrist down.
- [ ] A workout that FLEX ended at its last set has the same end in Apple Health
- [ ] After a phone call, Low Power Mode or an empty battery, the rest shows the right time ([TIMERS.md](TIMERS.md))
- [ ] A long title slides twice, then rests

## Milestone 9J (0.20)

- [ ] Stickers: one finger drags the sticker it touches, and two fingers size and turn it, without stutter
- [ ] A story with stickers looks the same in Instagram or Photos as on the Share screen
- [ ] Send one workout from the iPhone to another one with FLEX. It opens there and says “Shared with me”
- [ ] The camera opens on the front camera each time
- [ ] The update from 0.20.8 keeps every workout and favorite, on the iPhone and the Watch

## Milestone 9I (0.19)

- [ ] Story camera: a tap focuses on the tapped place, with the front and the back camera, also with both at once and at 0.5× and 2×
- [ ] Watch interval timer: it taps at each change with the wrist up, and with the wrist down
- [ ] Watch sprint timer: "Go" is felt with the wrist down, and the time is right
- [ ] Plates slide on and off the bar smoothly on a real iPhone, also with quick taps and above 405 lb
- [ ] The color of a rest and of a timed interval rises without steps on a real Watch, and the battery lasts as before. *It still moved in steps on 0.20.8. Try 0.20.10 or later, with a short interval such as 5 seconds.*
- [ ] Share a story to Instagram from the share sheet. It shows on its day in the month, and closing the sheet without sending keeps nothing.
- [ ] The update from build 6 keeps every workout
- [ ] The red muscle and **Learn more** on Dash, once a real week is far above the usual one
- [x] The week and the streak arrive on a real Watch (Dominic's photo of build 6, December 31, 2026)

## Later

- [ ] VoiceOver through one whole workout, on both devices
- [ ] Watch at its largest text size
- [ ] AirPods Pro 3 heart rate during an iPhone workout (S45). Needs those AirPods.
- [ ] A new iPhone restored from a backup still syncs with the Watch

## Setting up a borrowed Mac

It needs an Apple chip, macOS 26.6 or later, an administrator password and about 60 GB free. **The downloads are the slow part,** so start with Xcode.

1. Install Xcode from the App Store or [developer.apple.com/download](https://developer.apple.com/download/applications/). Open it once and accept the license.
2. In Terminal:

   ```bash
   git clone -b milestone-9d https://github.com/dominicdawes/flex-tracking-app.git ~/flex
   cd ~/flex && bash scripts/mac-setup.sh
   ```

3. In Xcode, open **Settings > Accounts** and add **your own** Apple account, not the owner's. This does not sign the Mac in to your iCloud.
4. Connect the iPhone by cable and tap **Trust**. On the iPhone, turn on **Settings > Privacy & Security > Developer Mode**, and do the same on the Watch. Both restart.
5. Open `FLEX.xcodeproj`. For each target, choose your team under **Signing & Capabilities** once, so Xcode makes a certificate. Pick your iPhone at the top and press **Run**.
6. The first time, the iPhone asks you to trust the developer in **Settings > General > VPN & Device Management**.
7. After that, `bash scripts/device.sh` builds and installs in one step.

FLEX stops opening after 7 days with a free account. **Do not delete it to fix that,** because deleting it deletes your workouts. Install it again over the old one.

**Before giving the Mac back:** remove your account in Xcode's settings, then delete `~/flex`, `~/Library/Developer/Xcode/DerivedData` and any reference images you copied.
