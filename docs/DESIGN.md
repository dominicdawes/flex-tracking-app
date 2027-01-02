---
name: FLEX
description: Clean, refined grey-black. White text, one pale lime accent.
colors:            # [dark, light]
  background:       ["#0B0A0C", "#F7F6F8"]
  background-end:   ["#2D2528", "#ECEAEE"]
  surface:          ["#1C1A1E", "#FFFFFF"]
  surface-end:      ["#26232A", "#F7F6F8"]
  surface-raised:   ["#2C2A2E", "#ECEAEE"]
  surface-selected: ["#504F52", "#D9D6DC"]
  border:           ["#3B393E", "#D9D6DC"]
  text:             ["#FFFFFF", "#0B0A0C"]
  text-secondary:   ["#A9A7AC", "#5C5A5E"]
  accent:           ["#C5EC5D", "#C5EC5D"]
  on-accent:        ["#0B0A0C", "#0B0A0C"]
  accent-text:      ["#C5EC5D", "#4B6600"]
  muscle-primary:   ["#C5EC5D", "#4B6600"]
  muscle-secondary: ["#8FB03A", "#67851C"]
  muscle-auxiliary: ["#5C7326", "#87A83A"]
  muscle-skin:      ["#DEDBE2", "#47444D"]
  muscle-unused:    ["#8C8992", "#A9A6AE"]
  muscle-body:      ["#6E6B73", "#A9A6AE"]
  dot-off:          ["#504F52", "#A9A6AE"]
  equipment:        ["#D9D6DC", "#ECEAEE"]
  equipment-edge:   ["#A9A7AC", "#5C5A5E"]
  strain-high:      ["#FF9F43", "#C25700"]
  strain-over:      ["#FF4D3D", "#C81E1E"]
  warning:          ["#FFB340", "#FFB340"]
  on-warning:       ["#0B0A0C", "#0B0A0C"]
  warning-text:     ["#FFB340", "#8A5300"]
  error:            ["#DF2626", "#DF2626"]
  on-error:         ["#FFFFFF", "#FFFFFF"]
  error-text:       ["#FF7A7A", "#B91C1C"]
  info-text:        ["#8AB4FF", "#1F5FBF"]
  effort:           ["#7DB0FF", "#3CCBFF", "#30DFCB", "#6DE88C", "#B4F04E", "#FFD73F", "#FFAF1F", "#FF8248", "#FF6459", "#FF64A0"] # Watch faces, RPE 1 to 10
spacing: { xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32 }
typography:
  display: { family: Instrument Serif, size: 42 }
  title: { family: Instrument Sans, weight: 500, size: 20 }
  body: { family: Instrument Sans, weight: 400, size: 17 }
radius: { small: 8, card: 16, sheet: 28, pill: 999 }
---

# FLEX design

How FLEX should feel, and why, is in [style_principles.md](style_principles.md). This file has the values.

Dark mode is the main design. Light mode uses the same names with the second value. Screens use these names, never a raw hex code. The code copy is `Packages/FlexCore/Sources/FlexCore/Palette.swift`, and its tests check that text is readable in both themes.

## Color

| Use | Token |
| --- | --- |
| Screen | `background`, fading to `background-end` in the bottom 40% |
| Card, list group | `surface` at the top left, fading to `surface-end` |
| Field, chip, secondary button | `surface-raised` |
| Selected segment or chip | `surface-selected`, with `text` |
| Titles, body, numbers | `text`. Serif italics are the same color for now. |
| Labels, units, hints | `text-secondary` |

**Lime means "go" or "done".** Use it for the START button, the main button on a screen, completed sets, increases, trained days in the calendar and grid, streaks, primary muscles, and check or record badges. Keep it off body text and decoration, so it always stands out.

**Lime on white cannot be read.** Fill with `accent` and put `on-accent` on top, in both themes. For lime text, icons, lines and calendar marks, use `accent-text`, which turns olive in light mode.

## Buttons

| Kind | Fill | Text | Use |
| --- | --- | --- | --- |
| Primary | `accent` | `on-accent` | One per screen: Start, Save, Create |
| Secondary | `surface-raised` | `text` | Add exercise, Add block |
| Quiet | None | `text` | Cancel, Close |
| Destructive | None, or `error` in a confirmation | `error-text`, or `on-error` | Delete, Erase. Always confirm. |
| Disabled | `surface-raised` | `text-secondary` | Say nearby what is missing |

Buttons are pills at least 50 points tall. Every other tap target is at least 44 × 44.

**Floating bars.** The tab bar, the rest timer and the minimized workout are pills that float over the screen (`floating()`): `surface-raised` at 98%, a `border` line and a soft shadow, or solid with Reduce Transparency on. In dark mode START has a soft `accent` glow, and nothing else glows. Screens in a tab use `tabBarRoom()` so their last row can scroll clear of the bar.

**Collapsing header.** On Workouts, Start, Logs, Exercise, Routine, Workout done and the workout pages, the large serif title scrolls away with the page. A small sans title then fades in at the top (`collapsingHeader()`): one word, or the name of the exercise or routine. What scrolls under it blurs and fades out, using the system's soft scroll edge effect with a fade to `background`. The buttons beside it stay in place. With Reduce Motion on, the small title appears at once.

## Messages

| Kind | Color | Icon | Example |
| --- | --- | --- | --- |
| Success | `accent-text` | `checkmark.circle.fill` | "Workout saved" |
| Warning | `warning-text`, or a `warning` banner | `exclamationmark.triangle.fill` | "Your streak ends tonight" |
| Error | `error-text`, or an `error` banner | `xmark.octagon.fill` | "This file could not be read" |
| Info | `info-text` | `info.circle.fill` | "Estimates are starting values" |

A field with an error gets an `error` border and a sentence under it that says how to fix it. Color is never the only signal: add an icon, a word or a shape.

## Type

Two families, both free under the SIL Open Font License. The files are in `App/Fonts`, and the styles are in `App/Design/Fonts.swift`.

- **Instrument Serif** is only for screen titles, timers and large display numbers. Titles end in an italic word: "Your *workouts*".
- **Instrument Sans** is for everything else, in Regular and Medium. SemiBold is only for `flexMenu`. No bold.

| Style | Font | Size | Use |
| --- | --- | --- | --- |
| `flexDisplay`, `flexDisplayItalic` | Serif, Serif Italic | 42 | Screen titles |
| Display number (from Milestone 3) | Serif | 56 and up | Timers, scores, main stats |
| `flexTitle` | Sans Medium | 20 | Cards, sections |
| `flexMenu` | Sans SemiBold | 20 | Choices over a dimmed page, iPhone only |
| `flexHeadline` | Sans Medium | 17 | Buttons, row titles |
| `flexBody` | Sans Regular | 17 | Default text |
| `flexSubheadline`, `flexFootnote`, `flexCaption` | Sans Regular | 15, 13, 12 | Details, units, hints |

Sizes grow with Dynamic Type. Numbers in tables and set rows use `monospacedDigit`. Instrument Serif has no fixed-width digits, so a running timer must give each digit its own equal-width slot, or it will jitter.

**Weight in a live set:** the selected weight is a display number in `text`. The combined resistance sits under it as `flexFootnote` in `text-secondary`: "220 lb with the machine".

## Live workout

- **Quiet by default:** a set row shows its number, weight, reps and effort. Everything else is in a menu. The set number is a 44 × 44 button, and looks like one.
- **Card and list view:** same rows and colors in both, so switching never hides data.
- **Progress bar:** `accent` on `surface-raised`, with live volume at its right end in `flexFootnote`.
- **Swipe:** Delete uses `error` with a trash icon. Copy uses `surface-raised`. Undo stays on screen for 5 seconds.
- **Rest flash:** one slow fade to `accent` and back, at most twice. Never a strobe. With Reduce Motion on, a still `accent` banner replaces it.

**Set row.** Number, weight, reps, effort, then a circle to complete the set. The weight is a ruler under its number (`MarkRuler`, the same as for a rest), and reps have − and +. Tapping either number opens the number keypad. The plates for each side are written under the weight: "25 + 2.5 + 1.25 per side". A completed row fades and its circle fills with `accent`.

**Bands.** Chips under the row, each with a colored dot and the color's name. Dot colors are the user's own bands, not theme colors. The picked chip uses `surface-selected` and an `accent-text` border.

**Ring timer.** One ring about two thirds of the screen wide, with `flexNumber` digits in equal slots.

| Phase | Ring | Label |
| --- | --- | --- |
| Work | `accent-text` | Work |
| Rest | `info-text` | Rest |
| Warm-up, cool-down, get ready | `text-secondary` | Its name |
| Last 3 seconds | `warning-text` | The phase name |

The screen itself stays grey-black instead of filling with color, so lime still means "go". The timeline uses the same colors. With Reduce Motion on, the ring steps once a second.

**Timer sounds.** Three short beeps, 3, 2 and 1 seconds before each change. Then a ding, and a voice says the exercise or "Rest". The beep and the ding are FLEX's own (`Tone`), and play even on silent, over the user's music. The voice is the iPhone's. Each part has a switch in Profile, and Mute on the ring stops them all for one workout. A tap or vibration goes with each, so nothing depends on hearing.

**Effort scale.** Whole numbers from 1 to 10. A half from an older workout stays as it was. The number and sentence always show with the color.

| RPE | RIR | Token | Sentence |
| --- | --- | --- | --- |
| 1 to 3 | 7 or more | `text-secondary` | "Easy, many reps left" |
| 4 to 6 | 4 to 6 | `text-secondary` | "Moderate, four or more reps left" |
| 7 | 3 | `muscle-secondary` | "Three more reps possible" |
| 8 | 2 | `accent-text` | "Two more reps possible" |
| 9 | 1 | `strain-high` | "One more rep possible" |
| 10 | 0 | `strain-over` | "Nothing left" |

## Calendar and tracker

- **Trained day:** filled `accent` circle or square, with the date in `on-accent`. In the light-mode grid, use `accent-text`.
- **Today:** `accent-text` ring.
- **Day with a shared story (C16):** the picture fills the day under a 35% black veil, with the date and icon in white. The outline stays. Today gets a thicker `accent` outline.
- **Planned day:** dashed ring in `text-secondary`. A moved session leaves no mark on its old day.
- **First column:** Monday or Sunday, as the user chose.
- **Rest or empty day:** `surface-raised`.
- **Week complete:** check mark in an `accent` circle at the end of the row.
- **Streak page (S46):** a large flame in FLEX's own drawing, the number of weeks in `flexNumber`, and this week's seven days below. Done days are `accent` circles with a check. Freezes use `info-text` and a snowflake, never lime.
- **Streak celebration (S62):** the same flame fills in 0.9 seconds and bounces once, the number rolls up by one, and a ring, 70 dots and four fireworks in `accent`, `info-text`, `warning-text` and `text` fly for 3.6 seconds. The flame flickers for as long as the page is open: its tips sway and go out, its bottom stays still. The flame on Dash never moves. With Reduce Motion it all stands still from the start.
- **Body weight line (S40):** a light of `text` that hangs from the line and follows its shape, from 18% to nothing. It is gone after 28% of the chart's height, or 60% on the small card, so the bottom stays empty.
- **START menu (S63):** a vertical list over the page, which shows through at 5%. Labels on the left, 56-point circles above START, the next workout in `accent` nearest to the thumb. START becomes a close button in the same place. The circles start as a pile on START and fan out upwards in 0.4 seconds while they fade in. Closing takes them back in 0.28. With Reduce Motion they only fade.
- **Rest ruler (M12):** a sheet over the lower half of a live workout. The limit in large serif digits, the time rested so far in `info-text`, and a ruler that slides under a fixed `accent-text` needle. A tick is 5 seconds, a long one 30, and ticks already rested are blue. It fades out to both sides, always stops on a tick and gives a light tap for each. When the needle is before the time rested, the button says **End rest**.
- **Soft edge:** in a live workout, a list that scrolls under the header blurs and fades into the background over 52 points (`SoftEdge`), never in a hard line. It comes only after the first 8 points, so a name at the top stays sharp. With Reduce Transparency it only fades.
- **Plates (S25):** the total in `flexSet` on the left, "115 lb / side" and the bar on the right. Below it, one end of the bar on `background`, drawn from Dominic's 3D model: a plate slides on from the end in 0.42 seconds. When an inner plate changes, the ones outside of it come off first. With Reduce Motion, plates appear in place. Then three plates in a row, each with a ring in its color (`Palette.plate`), − and + of 44 points, and the count. A size that is on has a light `accent` tint and a lime +. **Reset** empties the bar. Below the plates: "Bar 45 lb" and "Plates go on both sides", two menus in lime with up and down arrows. Plate colors follow gyms: red, blue, gold, green, violet, silver and grey from heavy to light. Up to 405 lb they are normal plates, above it thin ones with a wide steel middle.
- **Weight ruler (M6):** a mark is the next weight that is there: 5 lb or 2.5 kg, this gym’s dumbbells, or the pins of a machine. Long marks with a number are every 25 lb or 10 kg. The large number follows the finger, and the set follows when the ruler pauses. A typed weight can stand between two marks. Plates mode keeps its − and + for each size.
- **Lock Screen card and Dynamic Island (S5):** FLEX’s dumbbell (`FlexLogo`, 16 points, in `text`) opens the top line. Before a set, the card follows Dominic’s mockup: "SET 2 OF 3" in `accent-text` after the logo, the workout’s clock on the right, the name with the next-exercise button, then the weight and the reps in 42-point serif digits over their controls, a lime check as high as − and + that logs the set, and a 6-point bar, with 11 points of room, for each set of the exercise (or each warm-up): done at 50%, this one in full `accent-text`. The ruler stands between its − and +. iOS gives these cards taps only, so it cannot be dragged: a tap on the left or right marks moves it 4 steps. There is no keypad. Plates are changed in FLEX. The Dynamic Island has the same parts a little lower, without the bars. A rest follows Dominic’s mockup: the logo and the workout’s name, "Set 2 logged" with an `accent-text` check, the time in 56-point serif digits beside "RESTING" in `info-text`, −15s and +15s, a thin `info-text` bar that empties, then "Next: Set 3 of 3", its weight and reps, and **Start set** on 28% `info-text`, which ends the rest. When another exercise follows, its name takes the place of the set. A rest without a limit has no bar and no ±15. The card stays under 160 points, where iOS cuts it off. In the Dynamic Island, everything stays 10 points in from the sides, because its round corners cut into letters and buttons.
- **Create menu (S69):** the page blurs by 8 points under 84% black, in light mode too. The Create card stays lit in its place and its arrow turns 90 degrees to point down. Three choices in white `flexMenu` text, centered and with no box behind them, drop out from behind it. With Reduce Motion they only fade, and with Reduce Transparency nothing blurs.
- **Opening (S70):** always on `background` in its dark value, also in light mode, because iOS’s launch screen cannot know the theme picked in FLEX. The logo, 84 points, stands still until 0.45 seconds after iOS has brought FLEX to the front, because iOS then takes 0.3 seconds to fade out the same picture. Then the name in 84-point serif italics, as on a story, slides out from under it in 0.5 seconds and both end up centered. 0.2 seconds later it fades into the app in 0.3. A tap ends it. A running workout skips it. With Reduce Motion, the logo with its name fades in and nothing moves. `FlexIntro` draws it with Core Animation, so loading cannot make it stutter.
- **Streak in danger:** `warning`, with a graphic. Never only a color change.

## Muscle map

The body is drawn from dots in FLEX's own shapes. It has no face, so each view is labeled **Front** or **Back** underneath, in small `text-secondary` type. A written list always goes with the picture.

There are two bodies, male and female, picked by the sex in Profile, also in the poses and exercise pictures. On iPhone they are sculpted figures with real muscle shapes, in gym clothes: very short shorts for the man, and a gym bra and full briefs for the woman, whose hair is in a bun. Neither has a face, only a lighter edge around a dark middle. Clothes are darker than skin, with a dark line at the hem. The Watch and the tiny map have simpler bodies.

**Light and shadow, on iPhone only.** All dots of a kind share one color. Light from the upper left sets how strong each is, in ten steps: mostly its opacity, and a little its size. So the eye sees skin, ribs and abs from a distance, neither solid nor faint. A body has 170 dots from head to foot. On a light page the dots are dark, so the strong ones are the shadow instead of the light. `DotShade` in FlexCore holds the numbers. The Watch and the tiny map stay flat, with one size for each level.

**Exercise map: which muscles it uses.** A brighter color means more.

| Level | Token | Dark | Light | Dot radius, share of the spacing | Opacity |
| --- | --- | --- | --- | --- | --- |
| Primary | `muscle-primary` | `#C5EC5D` | `#4B6600` | 0.32 to 0.48 | 54 to 100% |
| Secondary | `muscle-secondary` | `#8FB03A` | `#67851C` | 0.32 to 0.48 | 54 to 100% |
| Auxiliary (stabilizers) | `muscle-auxiliary` | `#5C7326` | `#87A83A` | 0.32 to 0.48 | 54 to 100% |
| The rest of the body, on iPhone | `muscle-skin` | `#DEDBE2` | `#47444D` | 0.24 to 0.46 | 24 to 92% |
| Not used, on the tiny map and the Watch | `muscle-unused` | `#8C8992` | `#A9A6AE` | One size | 100% |
| The body around the muscles, there | `muscle-body` | `#6E6B73` | `#A9A6AE` | One size, smaller | 100% |

**Tiny map** (S1, S28). Front and back side by side on workout cards and exercise rows, about 44 points tall. It has fewer, larger dots, without light and shadow: 45 to a body in rows, and 70 where it is 112 points tall. The Watch has 56. It drops the Front and Back labels. VoiceOver reads the top muscles. On a workout, the level comes from each muscle's share of the volume.

**Parts** (S59). 22 muscles, and ten of them divide into parts. When an exercise names parts, only their dots light up, and the rest of that muscle stays like the body. In the editor, the muscles are behind a row of cards to swipe through, one for each area of the body (`MuscleGroup`), with a close-up of the map. One card is open at a time, with the `accent-text` outline, and says what is picked in it. In a group with one divided muscle, such as the core, the parts show right away, as chips below the muscles. Back, arms and legs show the parts of a muscle once it is picked. `surface-selected` and a check mark mean picked. The first chip is the whole muscle, such as "Deltoids (general)", and is picked until the user picks a part. [muscles-dark.png](../assets/previews/muscles-dark.png) names them all. The tiny map shows them too.

**Map modes** (M4, Milestone 6). A segmented control switches between Volume, Recovery and Untrained. Volume uses the limes above. Recovery is the strain map below. Untrained marks muscles with no work in the chosen period with a `text` outline and lists them by name.

**Strain map: how tired each muscle is** (Milestone 6). It uses the same limes while a muscle is within its normal range, then turns warm.

| State | Token | Dark | Light |
| --- | --- | --- | --- |
| Fresh to worked | `muscle-auxiliary`, then `muscle-secondary`, then `muscle-primary` | Limes above | Limes above |
| High strain | `strain-high` (orange) | `#FF9F43` | `#C25700` |
| Overtrained | `strain-over` (red) | `#FF4D3D` | `#C81E1E` |

**Too much training (C15):** only a muscle far above its usual week turns red, on Dash and the Volume map. It pulses slowly and never flashes. A sentence and **Learn more** are right below it.

Orange and red mean strain or effort here, never an app error. Name the state in words beside the map, because some people cannot tell lime from orange.

## Plan calendar

Weeks stacked in one list that opens on this week. Each header has the dates, "Week 3 of 8", the phase, and sessions done out of planned. Each day is a row with the date and a workout card.

- **Today:** the date in an `accent` circle, with `on-accent`.
- **Done:** a check on the card. **Missed:** `text-secondary`, with no red.
- **Active rest and rest days:** one quiet line, so the week keeps its shape.
- **Two dumbbells:** the one with six sides is the FLEX logo: app icon, opening, Lock Screen card, Dynamic Island, "by the FLEX team" and stories. The round one is an icon inside the app: the Workouts tab (lines, and solid when picked), the START menu, and lifting in the calendar and on the Watch. Never swap them.
- **Icons for kinds of training:** `FlexIcon`, on a grid of 48. The body takes the color of the text beside it. The dot, or the dumbbell's handle, is `accent-text`. In the month and in the Watch's week, where lime means done, the whole icon has one color.
- **Workout type:** an icon and a word, not a color stripe, because lime and orange already have meanings here.
- A routine repeats, so it shows the next 4 weeks. A program shows every week and marks its target date.

It opens from the routine or program page, the next session on Dash, and Logs.

## Routine and program page

A tall header with the user's photo or the week's muscle map, fading into `background`. Then the name in the display style, the description, three facts in a row (days a week, usual length, gym), the week's schedule, and its workouts. Start is the one primary button, and stays at the bottom.

## Week strip and month view

For S54, in Milestone 6. Seven upright capsules in one row, each with a small weekday letter above the date.

- **Done:** `accent-text` outline and a small check. **Planned:** dashed `text-secondary` outline. **Rest:** `border` outline.
- **Today:** filled with `accent`, with `on-accent`. **Selected day:** `surface-selected`.
- Two sessions on one day split the outline in half.
- Each capsule is at least 44 points wide, or the row scrolls at the largest text sizes.
- The month view uses the same marks, plus a workout type icon for each day. Color is never the only signal, so VoiceOver reads "Monday 3, Push day, done".

## Dot-art poses

For S58. Four figures, each from the front and back, in the muscle map's dots and colors. The files and how to make more are in [assets/README.md](../assets/README.md). The app draws the poses from `Poses.json` in FlexCore, to light up the user’s own muscles (`PoseView`), and shows the exercises as pictures (`ExercisePictures`).

The muscle look on a story has six figures of its own (`StoryFigures`), turned 15 degrees, or as far as a pose needs to be clear. They lie on any photo, so the body is `text` at 75% instead of grey, times the opacity of the light, and has no outline. The photo shows through. Auxiliary muscles use `muscle-secondary` at 80%.

| Figure | Use |
| --- | --- |
| Standing | Every muscle map and the tiny map, because it shows the most muscle |
| Running | Cardio, circuits and intervals |
| Jumping | Personal records, streaks, a finished workout |
| Classical statue: weight on one leg, one hand at the shoulder, the other palm out | Welcome, Profile, routines and programs, empty screens |

**Equipment** is solid, never dots, so the body stands out. It uses `equipment` with a thin `equipment-edge` line. In dark mode it is a whisper: the fill at 14% and the line and cables at 42%. In light mode both are full strength. A small gap keeps the body's dots off it.

## Dot-art dumbbell

For S55. Two 3D dumbbells with six-sided heads, one standing and one lying behind it, after a picture from Dominic (December 31, 2026). The dots sit on a fixed grid. Dark rubber has small, faint dots, and edges, steel caps and handles have large, bright ones, from `dot-off` up to `text`. Each turns slowly around its own handle, only while it is on screen, and stands still with Reduce Motion on. File 75 is openGym's, so take the idea and never the drawing.

The line that says what a disabled Continue waits for stands 24 points above it.

Goal pills below it: `surface-raised`, or `text` with a `background` label when picked. Lime stays on Continue.

## Workout details page

For S57. The same layout as the routine page: art at the top fading into `background`, a small label such as "Finished December 28", the serif name, a small muscle map, facts in a row, then every set. The art is dot art picked by workout type. The user's own photo can replace it in Milestone 7.

## Profile

For S56, in Milestone 7. "Your *profile*", left-aligned in the display style, with the collapsing header. Two tabs under it, **You** and **Settings**: `text` with a 2-point `text` underline for the open one, `text-secondary` for the other.

## Stat cards

For Dash and Logs, in Milestone 6. Two across. A label, one large number with a small grey unit, the time span, then a small chart or row of dots. Lime only marks an increase or a trained day. An empty card says what it needs, such as "3 more workouts".

## Promo pictures

For the App Store, in Milestone 8. Motion-blurred training photos with short, bold lines. Use only photos Dominic took or licensed. They stay out of loading screens, because FLEX should open too fast to need one.

## Watch

Black background, one thing at a time, and numbers readable at arm's length.

- **Before:** the kind of workout, its name, three cards (time, sets, effort last time), the last time, and a large Start. Below it: the timeline as a thin bar and the exercises.
- **This week:** one capsule a day, swiped sideways. Lime is done, a lime ring is today, a blue ring is planned, grey is rest. Each shows the kind of workout: a dumbbell, a runner, a yoga pose for active rest, a moon for rest, and below it a tick or a play sign. The one in the middle is largest, its neighbors have 78% of its size, and the next ones are slivers. Below it, as a second page: the streak in weeks, the seven days as dots, and the workouts still to go.
- **Set recorded:** after Done, a tick and "Set 1 recorded" come from the right, stay for about a second and leave to the left. The next page then comes from the right. On the iPhone the same words take the place of the progress bar, and the card turns when the exercise changes. With Reduce Motion they only fade (`SetTurn`).
- **Timed work and intervals:** the phase color rises in the same way, so the screen is the progress bar. Only a stretch has a ring, and a sprint over a distance has no end to fill up to. It rises without steps, and so does the ring of a stretch, also with Reduce Motion on. With the wrist down, it moves once a second.
- **Intervals:** heart rate, a very large countdown in the phase color, the phase name, then set and round counts.
- **Lifting:** exercise, weight and reps for the Digital Crown, and Done.
- **Rest:** the info blue rises from the bottom, with round corners at its top, and fills the screen when the rest is over, with the countdown in large serif digits. The last three seconds turn amber. Below it: the next set, "Rate" with a down chevron, and **Next**. Between two activities there is room for "Turn dial to rate".
- **Rate:** a second screen below the rest, opened by the Crown, a swipe up or a tap. A round face that shows how the set felt (each effort always has the same one, and some look left, some right, some straight ahead), the number with one word, the reps that were left, and the scale: one flat row of ten steps in four groups (1 to 3, 4 to 6, 7 and 8, 9 and 10), with a dot for each, round corners at both ends and a white marker that fills its step and touches the edges of its group. Each step has its own color (`Palette.effort`), which fades from the top of the screen down to black. A grey face waits for an answer. The rest clock shrinks into the top left corner in place of the heart rate, and a chevron beside the face leads back. Two dots beside the Crown show which of the two you see.
- **Margins:** content uses the height up to the page dots, and keeps about 14 points from the sides on the largest Watch (`TallPage`), like Apple's Workout app.
- **Buttons page:** each button has a bright symbol on 22% of the same color: `accent-text` to finish, `warning-text` to pause, `info-text` for the rest and `error-text` to stop. The rest are `surface-selected`.
- **Nothing logged:** Finish says "No workout detected", with Resume and Discard.
- **Between two activities:** the page splits. Rest above, and what comes next below, in full lime for sprints and machines and in grey for stretches.
- **Ready, sprint and count-in:** lime fills the page before the start. While the clock counts up, the page is black with a lime edge. Stretches use a white ring and no lime.
- **Long titles** stay on one line, fade out on the right, slide past slowly twice and then rest. Never an endless loop. With Reduce Motion they take two lines.
- **The number the Crown changes** has a lime outline and lime digits. Tapping another number picks it. A swipe up or down on it changes it too, and fast turns count more.
- Three pages: buttons on the left, the workout in the middle, every exercise on the right.
- Pause, Skip and Lock are one swipe away, so a sleeve cannot press them.
- Check every screen at 40 mm and at 49 mm.

## Motion

Numbers roll like a combination lock. Rows that open use `Fold`, which grows and shrinks on every frame, so a list never jumps. Sheets and selections use the system spring. With Reduce Motion on, values change without movement.

## Parked ideas

Not planned. Ask Dominic before building one.

- **Load screen in motion:** an athlete with motion blur and one large serif line at the bottom, after files 68 and 82–90. Those photos are not free to use. Dominic's own twenty-five in `assets/loading-screens` are, once the logos in them are removed. A version drawn from FLEX's own dot runner needs no photo. iOS allows only a still picture while an app starts, so any movement would come after it, and must never make the user wait.
- **Shimmer on the floating bar:** a soft gradient that moves from left to right across the tab bar and the round button, as in Oura (file 72). Dominic is not sure it fits FLEX. If it comes back, it must stay still with Reduce Motion on and cost nothing while the user scrolls.

## Where the values come from

Measured from Dominic's references: the lime from the Sensia screens, and the greys and gradients from the Lift Card and dashboard screens (files 01, 17, 26, 27, 28 and 33 in `docs/references/`). The error red comes from file 37. The fonts were matched by eye: the serif to file 01, and the sans to files 06 and 07. Warning, info and the light theme were chosen to match and to pass WCAG AA contrast.
