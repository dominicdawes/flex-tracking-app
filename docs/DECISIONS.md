# Decisions and surprises

Newest milestone first. Where this file and `HANDOFF.md` disagree, this file is right.

## Milestone 9I: training load, and timers on the Watch (December 31, 2026)

| Decision or surprise | Reason |
| --- | --- |
| A muscle gets too much at 1.5 times its usual week, from 10 sets up, while it is still tired, and with four weeks of history (C15) | The same comparison as the overall load. "Very tired" alone is every good session, and a warning after each would be ignored. The numbers are in `TrainingSettings` and are starting values. |
| When only the total is too much, no muscle turns red | FLEX does not know which one is to blame, so the card only says it in words |
| Red goes from full to half strength and back in 3.5 seconds. It stands still with Reduce Motion. | Asked for in C15: a slow pulse, never a flash |
| An area in the library finds main muscles only. The Muscle filter still finds helping muscles too. | Otherwise "Arms" would list every press and row |
| The Watch timers use notifications with the wrist down, not a workout session | A session would show up in Apple Health and the rings, and these timers log nothing. A tap may come a little late, which only a real Watch can show. |
| An exercise has a description, database version 14. The backup format stays 11. | Dominic: to describe the motion and tempo. Like `profile.sex`, an older FLEX skips a field it does not know. A shared plan file carries it, as it does a workout's description. |
| Leaving a running Watch timer ends it | As on the iPhone: no clock runs on unseen |
| Tap to focus stays until the picture changes a lot, then the camera follows by itself again | As in Apple's camera. It replaces "No tap to focus yet" below. |
| The bar and its plates are 15 pictures of Dominic's Blender model, which the app moves, not live 3D | The camera of the model has no perspective, so a moved picture is exact. It costs 1.2 MB and no 3D engine in the middle of a workout. The numbers on the plates are written by the app, so a gym's 55 or 1 lb plate is right too. |
| Plates are thin above 405 lb in total, or when the normal ones do not fit | Dominic: no longer bar for heavy lifters, and up to 1,000 lb. That is ten 45s, a 25 and a 2.5 on each side. Past the end of the bar, plates move closer together. |
| The plates of the model are lit brighter than in Dominic's mock-up | There the numbers could hardly be read |
| The 35 lb, the red and all competition plates were made from the model by a script | The model has 45, 25, 10, 5 and 2.5. Kilogram plates use the same pictures: 25 is red, 20 blue, 15 gold, 10 green. |
| The fill of a Watch timer, and the ring of a stretch, is one long animation that the system runs (`SteadyRise`). It also rises without steps with Reduce Motion on. With the wrist down it moves once a second. | Dominic saw steps on the real Watch with 0.20.8, twice after it was called smooth. It was drawn 30 times a second, which looked right on a simulator. Why the Watch did not is not proven: Reduce Motion made it step, and a Watch may hold back redraws. The new way depends on neither. It is a clock, not decoration. |
| The week's capsules had no size steps in build 6 | SwiftUI's scroll transition only changes what is partly off the screen. Now their size follows the distance from the middle. |
| FLEX keeps one shared picture for each workout, in the database (version 15). A new one replaces the old. | Dominic: the month should show what you posted, like Instagram's archive. In the database, a backup, a restore and an erase handle it by themselves. A photo and its small copy take about 0.3 MB. |
| Saving to Photos counts as shared, and so does any app in the share sheet | iOS does not say whether a post went up. Most stories go through Photos, because one-tap Instagram waits for 1.2. |
| The kept copy never shows the location look | The location must stay out of exports (Privacy in the PRD) |
| The backup format is 13 now | An older FLEX would drop the shared pictures without a word. It says the file is too new instead. |
| Pictures from before 0.19 are not in the month | Nothing was kept of them |
| Real files of database versions 13 and 14 are in the upgrade tests | Version 13 is on Dominic's iPhone |
| The mini map on a workout's page is the sculpted body, standing, 148 points tall instead of 112 | Dominic: the new body, in a neutral pose. The 44-point maps in lists keep the flat one, because the sculpted dots would be too small to see there. |
| Each capsule shows the kind of workout, and a tick or a play sign below it | Dominic liked the icons for weights, sprints and active rest. The Watch looks the kind up by itself, so sync did not change. |
| "Days trained" was the number of all time, over any month | Dominic saw "3 days trained" over an empty January. It now counts the days on screen, out of how many there are. Days still to come do not count in the grid, and a day at the edge of a month's page that belongs to another month does not either. |
| The activity grid turns in blocks of 13 weeks, not by free scrolling | Dominic: the count must match what is on screen. Weeks instead of calendar months, so that every column is full and the newest block always ends today. It goes back to the first workout, and at least a year. |
| VoiceOver sees the grid as one element that reads the block on screen. Swiping up or down turns it. | The blocks beside it exist too, and hiding them one by one did not work. A UI test found it. |
| The weight of a live set is a ruler instead of − and + (M6), and reps keep − and + | Dominic asked for it on January 1, 2027. Weights cover a wide range, reps do not. Tapping the number still opens the keypad. The Watch keeps the Digital Crown. |
| The Lock Screen card has the weight ruler and − reps +, worked by taps, and a rest card has neither (S5) | Dominic asked for it on January 1, 2027. iOS does not pass drags to a Live Activity. |
| Before a set, the card drops the workout’s name and does not repeat the weight and reps (S5) | Dominic asked for more room between the ruler and the text on January 1, 2027. The card is as tall as iOS allows, and both numbers are already on it. VoiceOver still reads everything. |
| A weight or rep tap on the Lock Screen does not wait for the alarms to be set again (S5) | One of two quick taps got lost on iOS 26.5, because iOS ignores a button while its last tap still runs. Changing a weight does not move an alarm. iOS still drops about one tap in ten in a simulator (7 of 60 on both 26.5 and 27.3) before FLEX hears of it. Every tap that reached FLEX counted, in about 12 ms. Redrawing the card only after the taps paused did not help (3 and 9 of 60), so it redraws at once. |
| A ruler replaces the wheel for a rest’s limit, and a rest that counts up has a **Limit** button (M12) | Dominic’s idea from another app, January 1, 2027. It sets the whole rest, not what is left, because the limit also counts for the other sets of the block. FLEX keeps its own colors and digits. |
| The light below a line is only on body weight | Asked for there. Other line charts can turn it on with `isFilled`. |
| Kinds of training have FLEX's own icons: a solid body or a square-cut thing, with a lime dot. The dumbbell has a lime handle instead. Buttons keep Apple's symbols, and so do widgets and activities without a drawing. | Dominic likes the neon dot as our mark, and picked version C of the dumbbell. The people follow the way Apple draws bodies, in our own drawings, because Apple's may not be changed or used outside its terms. Drawn by `scripts/icons/icons.py`. |
| FLEX has a temporary app icon: a six-sided dumbbell shown only by the light on it, from top left to bottom right, black on white, and white on black in dark mode. The Watch has the white one. It is drawn by `scripts/icons/app-icon.py`. | Dominic asked for a 3D shape like some pictures, but flat, with crisp edges and no glow or shadow. An official one comes later. Their mark is another designer's, so ours is a drawing of our own. |
| The flame flickers and four fireworks go off on the streak page. The flame on Dash stands still. | Dominic asked whether it flickers or has fireworks. Dash is open often, so it stays calm there. |
| The streak page comes once a week, after the workout that finishes the week (S62). More workouts that week do not bring it back. | A FLEX streak counts weeks, so that is the moment it goes up |
| It is on until the user turns it off, and offers that itself the first time | Dominic wants a switch in Settings for people who do not care for it |
| A workout finished on the Watch does not bring the page on the iPhone yet | It would appear hours later, when FLEX opens. Dominic can ask for one on the Watch. |
| START opens a menu instead of a tab. The Start page is one tap further, under "Choose another workout". | Dominic: next workout, progress picture and the timers in one place. The page is still needed for the gym and the other workouts. Dash's own link still opens it. |
| The menu has no timers during a workout | One clock at a time, as on the Start page |
| Apple Health gets active energy, distance (walking and running, cycling, rowing, swimming), effort, body weight and body fat (M8) | Dominic's list from another app. A distance comes from the logged sets, and only when the watch or phone did not measure it itself, so no meter counts twice. |
| FLEX does not ask Apple Health for the waist | FLEX has no waist measurement, and Apple expects an app to ask only for what it uses |
| Effort in Apple Health is the workout's own RPE, linked to the workout | Apple's effort score is also 1 to 10. A workout without an RPE gets none. |
| Body weight is saved under the entry's own id, with its time as the version | A correction on the same day replaces the number there instead of adding one |

## Milestone 9H: greetings and quick timers (December 29, 2026)

| Decision or surprise | Reason |
| --- | --- |
| **Build 2 crashed on Dominic's iPhone as the camera opened.** The preview was turned upright on the camera's queue, which laid out our `PreviewView` there, and Swift stops code of the main thread that runs elsewhere. Now everything on the screen changes on the main thread, and the view overrides no layout. | A simulator has no camera, so no test could see it. The crash report named the line. Camera code counts as proven only on a real iPhone. |
| Every workout in Logs has **Post to story** too | Dominic: after the crash there was no way back to the post |
| The iPhone's bodies had 105 dots from head to foot, not 84 (now 170, see below), and small ones have 70 and 45, not 56 and 36. The poses and exercise pictures too. The Watch keeps 56. | Dominic asked for 25% more, on the iPhone only |
| The lines on the abs are dots left out. Male: the middle column and three rows. Female: the middle column down to the navel, and a faint curve of tiny dots on each side. Not on the smallest map or the Watch. | Dominic: lines of empty space, and a softer midsection for her, after photos of "pilates abs" that are not in this repo. At 56 dots there is no room for them. |
| The female body is slim and athletic: hips narrower than the male body's, slim lats, long legs that taper, and a small soft curve at the hip. In 2D (`BodyMap.swift`) and 3D (`body.py`). | Dominic: the first one was "bottom heavy and stocky, like a power lifter", and the next still had a big "lat spread". Their reference photos are not in this repo. |
| Sex is optional, has two answers, and sits on the name page: "Tell me about yourself". Without an answer the map shows the male body, as before. | Dominic. It only picks the body on the muscle maps and which body fat ranges come first. It never leaves the iPhone, except in a backup the user makes. |
| The poses and the exercise pictures come in both bodies too, named `female-…`. The Watch has only the male ones. | Dominic. The Watch does not know the profile. |
| Database version 13 adds `profile.sex`. The backup format stays 11. | An older FLEX skips a field it does not know |
| In the welcome, the scroll view's bottom edge sits 40 points above the buttons (`safeAreaPadding`) | Dominic: the keyboard left the name half hidden behind Continue. SwiftUI moves the typed field to that edge by itself; scrolling there in code was overridden. |
| "Workout complete" is only a sign, and goes when the user adds a set | Dominic: it signals, and must not end anything |
| Dash greets by the time of day: morning from 5, afternoon from 12, evening from 17, night from 21. Two or three words, 8 phrases for each. | Dominic asked for a whimsical title. The small title stays "Dashboard". |
| Greetings are drawn by weight. A picked goal counts 4 times. Pilates counts double for women, and lifting 1.5 times for men. Never below 1. Every second greeting is still the plain hello. | Dominic: someone who picked Pilates should see "Pilatesmaxxing" more often. Sex only adds, so a goal counts whoever picks it, and nobody is shut out. |
| Stories have a location look: the gym's name and coordinates, in a thin frame. The user swipes to it, so no story shows a place by itself. | Dominic: "a classic story overlay". A post is public, so it must be a choice each time. |
| The coordinates have two decimals, about a kilometer | Four would show the building, and some people train at home |
| The place is the workout's own gym, if FLEX has it saved. If not, where the phone is, but only within 2 hours after the workout. | A post from Logs days later would otherwise show the user's home |
| The name is the one the user gave the gym. FLEX does not look up places. | That needs a network call, and Dominic has not decided on one |
| The muscle look picks its pose by plain rules, in `StoryPose`: first what the user called the workout, then how its blocks run, then the names of the exercises that were done | Dominic: conditional logic, not AI. An unclear workout gets the statue. |
| One Olympic lift in three makes it a clean, and one cardio exercise in three makes it hybrid. Fewer change nothing. | A warm-up on the treadmill is still a lifting day |
| Story figures are 180 points per body height, up from 170, with near-white dots. A lunge is drawn at the same scale, so it is lower than the statue. Pilates puts its two sides above each other. | Dominic: first 20% larger, then 12% smaller again, and easy to see on a photo |
| Figures turn 15 degrees. The runner and the lunge turn 30, the warrior 45, and Pilates 15 from its side. | Dominic: the first 35 to 50 degrees were too much. At 15, one leg of a stride hides the other, and two warriors do not fit next to each other. |
| The other screens keep their poses | Dominic asked for the overlay only |
| The welcome ends with a question about the location | Dominic. It gives iOS's permission only. Finding the gym stays off until it is turned on under My gyms. |
| Three new goals: hybrid training, Pilates, mobility and recovery. The backup format goes to 12. | The weights need an answer to go by. An older FLEX cannot read the new goals, and now says so. |
| The greeting changes after 10 minutes away, or when today's workout gets done. Never while someone looks at it. | A title that changes by itself draws the eye away from the numbers |
| The interval and sprint timers log nothing, and closing them stops the clock | Dominic: not a workout, at least for now. A hidden clock could beep during something else. |
| Opening a workout stops a quick timer | One clock at a time, as in [TIMERS.md](TIMERS.md) |
| Sprint times stay until the user clears them | They are not in the logs, so a stray tap on Close must not lose them |
| Next for photos: a camera with Front, Back and Both, then a swipe sideways through ready-made looks | Dominic's direction, with mockups. The camera has no border, a small white shutter, and its controls on top of the picture. Swiping comes first. Swiping between looks is built, and the photo stays a card there. The camera is not built yet. |
| Stickers are hidden until 1.5, not deleted. `ShareView.hasStickers` brings them back. | Dominic. Milestone 9F had already built them. |
| Changed December 31, 2026: stickers come back in the next milestone, before TestFlight, not in 1.5. | Dominic. |
| The story figures are a see-through veil of dots, without an outline | Dominic: the first version was too faint, and the solid one with a black edge hid the photo |
| On iPhone, the bodies are sculpted figures with real muscle shapes, not ovals, and have 170 dots from head to foot. Light sets mostly the opacity of a dot, hardly its size. | Dominic: ovals lack "the proper muscle insertions". Dominic made pictures of an ideal man and woman with ChatGPT, and their proportions, density and shading are the target. |
| The shape starts from Blender Studio's Human Base Meshes (CC0), fitted to those pictures | Any pose needs a 3D body. CC0 has no conditions. Dominic's pictures themselves are not in the repository, but the light on the skin was measured from them. |
| Short shorts, a gym bra and full briefs, a bun, and no face | Dominic: it is for social media, and the first faces were "creepy" |
| The exercise editor shows areas of the body in one row, and only the open one lists its muscles. | Dominic: the list of 22 pushed the category, equipment and movement off the screen. |
| Erector spinae is a muscle, apart from lower back and traps. Starter exercises on a device learn it, unless the user changed their muscles. Past workouts keep the muscles they had. The Watch's pictures leave it out. | Dominic: it leads in deadlifts and back extensions, and matters for cleans. History is a copy, so it never changes. |
| The chest has a middle part, and the glutes are named medius and maximus. "(general)" is a choice of its own for a muscle with parts. | Dominic's list of muscles that must light up. Not everyone knows which part an exercise favors. |
| Every finger has three joints, forearms roll along their whole length, and elbows stop at 48 degrees | Dominic asked about mangled wrists. The first version did twist one flat, and pinched fully bent elbows. |
| The large muscle map comes from the same 3D body as the poses. The Watch and the small maps on cards keep the flat ovals. | Light needs a surface. Dominic: less to draw on the Watch. |
| The light is worked out by `scripts/build-dot-art.py`, not in the app | The iPhone draws one path for each color and step of light, about 40 at most |
| On a light page, strong dots are the shadow | The dots are dark there. Otherwise the body looks like a negative. |
| "Post to story" shows the camera first, and Share only once there is a picture. In Logs, closing the camera goes back to the workout. After a workout, it still leads to the numbers without a photo. | Dominic: the empty story before the camera looked like a mistake |
| On the Watch, the clock of a rest shrinks when the text below needs two lines. At 40 mm the name stays on one line. | Found on Dominic's Watch: with Reduce Motion, a long name wraps instead of sliding, and it touched the clock. The `rest-next` screen now shows this case. |
| The 3D stickers come in glass, ore and dots. They are finished pictures, not 3D models in the app. | Dominic's three styles. Pictures cost no drawing time on the iPhone. |
| The glass is nearly solid, pink and lilac, with flashes of grey, blue and amber | Dominic. Clear glass gets lost on a photo, and plain pink does not look iridescent. |
| The ore is a dark carbon grey that shines, but stays rough | Dominic, after a dull steel and a smooth silver |
| After 15 quiet minutes FLEX asks "Still training?". After 30 without an answer, the workout ends at its last set. | Dominic, as in Apple's Workout app |
| The question can be turned off for one workout. It then still ends, after 3 quiet hours. | Dominic asked for the mute, for long workouts. The 3 hours are our addition: without them, a muted workout could run all night again. |
| Every change to the workout counts as an answer. A pause, a timed interval and a rest with a limit are not quiet. A clock only the user can stop, such as a long run, counts for 2 hours. | Nobody should have to answer in the middle of a set |
| A forgotten workout without any set is paused, not deleted | It has no last set to end at, and FLEX does not throw data away by itself |
| iOS stops a closed FLEX, so the workout really ends when FLEX opens again. The log is the same. | The notification with the three buttons comes on time either way |
| The heart rate average stops at the last set too | Half an hour on a couch would lower it |
| The Watch ignores touches and the Crown while watchOS covers FLEX, half a second after, and 2 seconds after a workout starts (4 the first time) | Dominic: the tap that closed the hint for the buttons also moved the workout on. The hint belongs to watchOS. Apple has no setting for how long it stays. |
| FLEX tells watchOS what the Action button does only once, not at every workout | That is the likely reason for the hint. Not proven yet: it needs the real Ultra 2. A press still does the next step, because "start today's workout" does that while one runs. |
| The mockups are not in this repo | They show Dominic's own photos, and the repo is public |
| A workout on the Watch opens with "Ready", 3, 2, 1. The workout itself runs from the tap, so its time includes those 4 seconds. | Dominic, as in Apple's Workout app. If the workout waited for the count, a wrist that drops at once could keep it from starting. |
| The opening waits for the scene to be active, not for its first layout. START has no white ring on its own page. | Dominic's recording of 0.20.12 shows the name sliding while iOS still fades its launch screen: a fast iPhone lays out the page long before that. Measured in the simulator: the fade starts when the scene becomes active and takes 0.3 seconds. He asked for START to look the same on every page. |
| Surprise: a `List` that gets a new row keeps the old height of a row that is closing | The last set of a workout kept the space of its controls, because "Workout complete" came at the same moment. Waiting 0.4 seconds was not enough on a busy Mac, so the sign now folds open in the header, outside the list. An empty section for it in the list took 34 points. `testTheLastSetCloses` measures it. |
| The logo keeps its six-sided dumbbell. Icons inside the app use a round one of our own. | Dominic, January 2, 2027, after a picture with both. He first picked the round one for everything, then took that back. |
| The START menu fans out from START instead of fading in where it stands. | Dominic, after a recording of another app. Only the movement follows it. |
| A tap anywhere on that count starts the workout at once. Touches are ignored for half a second after it. | Dominic asked for the tap. Without the wait, a double tap could finish the first set. |
| The iPhone has no count | Dominic showed it on the Watch. Sprints on both already count in. |
| On the Watch, Finish without a logged set says "No workout detected", at any time, with Resume and Discard. | Dominic, after Strava's message. There was never anything to save, but the Watch did not say so. |
| After Done, "Set 1 recorded" shows for 1.2 seconds. Then the next page or exercise slides in from the right, on both devices. | Dominic lost track in supersets of whether a tap counted, because only the title changed. The set is saved at the tap, not after the message. |
| The Watch moves its pages by hand (`SlideIn`) instead of with a SwiftUI transition | On a page of a `TabView` on watchOS 26, transitions do nothing. Video frames from the simulator showed a hard cut. |
| Effort on the Watch is a face with its own color for each step, and one flat scale | Dominic, after Apple's effort screen and a stress app. The faces are drawn in code, so no one else's artwork is used. Dominic drew up their expressions: turned to either side, with sweat and a breath. |
| On the Watch, the color of a rest or an interval rises until the time is met. It used to drain. | Dominic: the screen itself is the progress bar |
| Effort is 1 to 10 in whole steps, in groups of 3, 3, 2 and 2, on both devices. It was 6 to 10 with halves. Saved halves stay. | Dominic: "the standard 10 point scale that Apple did". Training load still counts anything up to 6 the same. |
| The Watch's buttons are a bright symbol on 22% of its own color | Dominic chose it over pastel fills with dark symbols, from pictures of both |
| The streak on the Watch counts weeks, like on the iPhone | The reference counted days. A daily streak would punish rest (S46). |
| The plan for the Watch now holds this week's workouts and the streak, as an optional part | The Watch only has the last time of each workout. An older app on either side still works, and the Watch then shows no week. |
| Under 15 seconds without a set, Finish drops the workout. Up to a minute, or with a set, it asks. | Dominic: not kept under 15 seconds, a question from 30 seconds to a minute. We closed the gap between 15 and 30 with the question, and a logged set is never dropped without one. |
| The rest and the effort are one scroll on the Watch, moved by one number from 0 to 1 | Dominic: the effort scale flashed onto the screen after a burst of taps on the wrist. Two pages swapped places, and each click of the Crown gave a tap. |
| The Crown rates only after the scroll stood still for a moment. Turning back before anything is rated scrolls back. | The end of the same turn must not rate the set |
| Colors on the Watch buttons: lime ends or goes on, amber pauses, blue is about the rest, red throws away. The rest are grey. | Dominic asked for color coding in our theme. Symbols and words still say the same. |
| The finish screen has two buttons: Post to story takes two thirds in lime, Save takes a third in grey. Both save the workout. | Dominic wants to encourage posting. Saving comes first, so closing the story never costs a workout. At the largest text sizes they stack. |
| Post to story opens the camera at once. Closing it still leaves the numbers to share. | As in Instagram and TikTok. After a "no" to the camera, FLEX goes to the numbers and does not ask again. |
| The camera is our own, because Apple's camera screen cannot use two cameras or change its buttons. Progress pictures keep Apple's. | Dominic: edge to edge, a small white shutter, the controls on top of the picture |
| Both is the first choice where the iPhone supports it (until 0.20.9: the camera now always opens on Front). The others hide it. | It is what sets the camera apart. Two cameras share what the iPhone can carry, so their pictures are smaller than from one, but still enough for a story. |
| A selfie is saved mirrored, as it looked on the screen | A picture that flips after the tap looks wrong to the one in it |
| The small picture can be dragged, and always ends flush with the left or right side. The controls, as one column, fade to the other side. | Dominic, as in FaceTime |
| The story shows the small picture on the side and near the height the user chose, but never over the numbers | What you see is what you post, and the numbers stay readable |
| Quick zooms are the lenses of the iPhone, plus 1 and 2. With two cameras at once there can be fewer. | Dominic asked for whatever the iPhone allows. Two cameras with every lens can be more than the iPhone can carry, and FLEX then uses the main lens. |
| No tap to focus yet (added in 9I) | The camera focuses by itself |
| "Recents" holds only workouts that were done. The rest are under "Other workouts", or "Your workouts" when none was done yet. | Dominic asked for the heading "Recents". Under it, a workout nobody has done would be wrong. |

## Milestone 9G: the Watch follows the activity (December 29, 2026)

| Decision or surprise | Reason |
| --- | --- |
| The set decides the screen, not the workout type | A squat day can end with sprints, and a hybrid day can hold only lifts |
| Watts and calories are asked for after every round, and skipping is allowed. The goal is filled in, but is only saved once the user saves it or turns the Crown. | FLEX must not record a number nobody saw on the machine |
| A break between blocks counts up, unless the user set a limit in the builder. Then it counts down and dings. It belongs to the block before it and replaces the set's own rest. | Dominic: most people do not care, and strict lifters set a limit. |
| Without a limit, the workout's length counts on 2 minutes for a break. No log ever gets that number. | It is a guess. Logs only hold the rest that was taken. |
| Fast turns and swipes count up to eight times, slow ones and a change of direction one by one. Effort never speeds up. | Dominic: the Crown alone was slow. The scale for effort only has eight steps. |
| A swipe changes only the highlighted number | A finger that starts on another number should not change this one |
| Effort has its own screen below the rest | Dominic: "Turn to rate" was unclear, and the space was too small to touch |
| "Next" is on the rest screen | It was only in the controls, one swipe away, and Dominic could not find it |
| A rest is recorded when the user goes straight on, also one that counts up, minus the time of the set just done | It was dropped before, because it included that set. Dominic wants it for later analytics. Set lengths by reps are a guess, so this rest is too. The time each set ended is exact and was always saved. |
| Every clock ends by itself: a rest without a limit at 30 minutes, a sprint or station at 6 hours | Nothing else would stop them, and a night of "rest" would spoil the averages. `TIMERS.md` has every case. |
| Sets ticked right after each other save no rest between them | They were done earlier, so the real rest is not known. A 0 would look like a fact. |
| The rest itself remembers that it is a break | Looking at another exercise turned a rest into a break, and the wheel then changed the wrong number |
| Surprise: a random "monkey" user found an interval clock that never ended | Every set of its block had been deleted, so it had no phase to finish |
| A lifted row is cut to a rounded shape. No line around it. | iOS paints a black square behind it. A line showed on the empty place it left, and not on the row. |
| Titles slide twice and stop | Dominic: no endless scrolling. With Reduce Motion they take two lines. |
| The large map keeps 84 dots to a body. The small one has 56, or 36 in rows. | More dots than that blur into a grey shape at 44 points |
| `muscle-unused` is brighter in dark mode, with `muscle-body` beside it. `dot-off` keeps the old grey. | Charts and streaks used the same grey for "nothing here", which should stay quiet |
| Surprise: `TimelineView(.explicit([start]))` hands over a start in the future at once | The 3, 2, 1 was skipped until a date in the past came first |

## Air bike and bicycle crunch (December 29, 2026)

| Decision | Reason |
| --- | --- |
| The crunch called "Air Bike" is now "Bicycle Crunch". The machine stays "Fan Bike", and searches and imports also find it as air, assault or echo bike. | Dominic: the air or fan bike is equipment, the bicycle crunch is an exercise |
| FLEX renames the crunch on devices that already have it, but only if it is still called "Air Bike" | Starter exercises are otherwise never touched, so that the user's own names survive. Finished workouts keep the name they were saved with. |
| Hybrid training is designed for the Watch first, in [HYBRID.md](HYBRID.md). The Watch part is built in Milestone 9G. | Dominic: the Watch must show the change of activity, and work without the phone |

## Release scope: 1.0 to v2 (December 29, 2026)

Dominic's decision. The scope is under "Releases" in [PRD.md](PRD.md#releases).

| Decision | Reason |
| --- | --- |
| File import stays visible | Dominic would hide it unless the format could be tested without a Hevy subscription. It can: on December 29, 2026 FLEX read public sample files from the openweight project, two of them named as real exports. For the five files counted separately, workouts, sets, reps and volume all matched. The samples are not in this repo. The tests use made-up files with the same columns. No export from an account of our own has been tried. |
| 1.0 and 1.1 are what works offline inside FLEX. Connections to other apps and services wait for 1.2, after testing on real hardware. | The core has to be proven in a gym first |
| Progress pictures (C7) move from 2.0 to 1.1 | They stay on the iPhone and need no service. Built in Milestone 9E. |
| Focus mode (S4) is in 1.2. It was dropped earlier the same day. | **How is still open.** Blocking other apps needs Family Controls and Apple's approval, and Dominic wants as little access as possible. Using the iPhone's own Focus would avoid that. Ask before building. |
| The connector for Claude and ChatGPT (S3) is in 1.2, AI coaching in v2 | The connector only reads a file that the user exports |
| The share sheet stays in the app before 1.2 | It is Apple's own, already works, and needs no account. Only Save to Photos has to pass on a real iPhone. |
| Every permission stays optional, and is asked for only when its feature is first used | The same reason |
| The Apple Developer Program is on hold | Dominic will say when. Until then FLEX installs from Xcode, for 7 days at a time. |
| Checks on a real iPhone and Watch: Dominic has both ready | Ask when a build is ready for "Session 1" in `docs/HARDWARE.md` |

## Milestone 9J: stickers on a look (January 1, 2027)

| Decision | Reason |
| --- | --- |
| Stickers go on top of the look, and keep their place while the looks slide by | Posting stays quick. Stickers are an extra. |
| They have a screen of their own, with **Done** | A swipe there moves a sticker, not the look |
| Dotted stickers are only dots, without a dark backing or a shadow | Dominic: they should act like the muscle figures, with the photo between the dots. On a very bright photo they fade, as the figures do. |
| A look without text | On a selfie with the face at the bottom, every other look covers it |
| The row shows small copies of the drawings | Twelve large ones would take about 34 MB of memory |
| All stickers are in one sheet that slides up, with a plain heading above each style and Pixel first. The short row of workout stickers comes before them, or 59 drawings would push it out of sight. | Dominic, after Instagram. Tabs hid most of them. |
| A tap adds a sticker and closes the sheet | The next thing anyone does is drag it |
| The pixel stickers are drawn in code (`scripts/stickers/pixels.py`) | Dominic's references show the twelve objects and the style. They look like other people's work, so nothing is traced or converted. |
| The objects of the pixel stickers also come in glass and metal. Straps, grips and labels are frosted glass or dark rubber, and symbols are violet glass or bright metal. | Dominic asked for them in the same look. Clear symbols on clear glass could not be read. Every shape is modeled from numbers, as the first four are. |
| Dominic's thirteen mesh pictures are dotted stickers too, redrawn from the place, size and light of each dot | The pictures have a black background, and a photo has to show between the dots. The data is 0.3 MB, so the large originals can stay out of GitHub. |
| The last number of a version is the build number: 0.20.8 is build 8, and 0.21 starts at the next build | Dominic wants one number that says exactly what is on a device |
| The story camera opens on Front every time, and remembers nothing | Dominic, after using it on the iPhone |
| Who made a plan is one quiet line under its title, not a capsule (S65) | Dominic. A capsule looks like a button, and there is nothing to open. |
| A plan from someone else's file says “Shared with me”, without a name (database version 17) | Dominic. The file holds no name, on purpose. A changed copy still says it, because most of it is someone else's work. Plans added before 0.20.9 show the user's name. |
| A plan's page has **Overview** and **Details**, as two words with a line | Dominic, after another app. All four kinds of plan pages have it, so that they work the same. The switch is right below the description, and the figures are smaller, so that it shows without scrolling. |
| The dictionary's words are FLEX's own | The idea and the list of terms came from another app's screenshots. Its sentences and pictures were not copied. |
| The Workouts tab is one Create card and two blocks (S69) | Dominic drew it on January 1, 2027. The first block must be whole on the opening screen and the second about two thirds visible, cut off by the tab bar, so it is clear that there is more below. Plans therefore move sideways, and taller iPhones show one more workout. There is no second create button inside a block. |
| Ready-made single workouts live in the app, each with a fixed id | They enter the database only when the user starts, edits or likes one, so the list of saved workouts stays the user's own, and one is never saved twice. |
| "Recently added" follows the order of the database rows | A change keeps a row's place, so this needs no new column. |
| An open set folds with its own layout (`Fold`), not with an `if` | A `List` gives a row its new height in one step, which looked jerky on Dominic's iPhone. |
| [style_principles.md](style_principles.md) records why, DESIGN.md records values | Dominic asked for the design philosophy in one place on January 1, 2027. |
| The Share screen hints at its looks by moving, three times each time it opens, until the user has swiped on three posts | Dominic, after another app: people did not see that they can swipe. A reminder that never ends gets in the way of someone who posts often. With Reduce Motion, only the label shows. |
| The bar of a minimized workout has `zIndex(1)` | On iOS 26.5, every tap on it went to the page below after any tab was tapped. Not on 27.3. Found by GitHub's run, which uses 26.5, and repeated on the Mac. Ten ways were tried: only this one and a `contentShape` on the whole stack helped, and that one could also block touches beside the bars. Run the iPhone tests on iOS 26.5 on the Mac too, before a push. |
| The speed test on GitHub waits up to 10 minutes for a calm Mac | It has a Mac of its own since 9J, so it began right after the simulator started, at a load of 222, and its first look at the screen timed out |
| A real file of database version 16 is in the upgrade tests | Version 16 is on Dominic's iPhone and Watch |
| Edit, the heart and share stand in one column on a workout's page, always in sight | Dominic drew it. The heart and share scroll away with the picture, so they never cover the words below. |
| A file with one workout has format version 4, and others stay at 3 | An older FLEX says that the file is too new, and still opens the rest |
| Workout stickers leave out what the look already says | The same numbers twice help nobody |
| Favorite workouts have a red heart, and exercises keep their bookmark (S64, database version 16) | Dominic asked for the heart. The Watch already uses this red for the heart rate. |
| Saving a workout never changes its heart | A draft can be older than the heart. Without this, finishing the draft would undo it. |
| Editing a ready-made favorite makes the copy a favorite too. Other copies and shared plans start without a heart. | The page changes to the copy, and its heart would seem to vanish |
| A real file of database version 15 is in the upgrade tests | Version 15 is on Dominic's iPhone |

## Milestone 9F: several stickers on one picture (December 29, 2026)

| Decision or surprise | Reason |
| --- | --- |
| One gesture covers the whole picture, not one on each sticker | A pinch needs two fingers, and a small sticker has no room for both. The first finger picks the sticker. A pinch that starts beside them changes the last one picked. |
| Buttons add and take away stickers, in place of a picker | Several can be on at once. Each shows a check mark, so color is not the only signal. |
| The name is a sticker of its own | Every overlay used to repeat it. |
| Starting places leave room for name, muscles, top lifts and stats together | A record starts where the muscles do, so those two overlap until one is moved. |
| VoiceOver gets actions to move, size and turn | It cannot pinch or twist. |
| Demo workouts now tie each set to its planned set | They did not, so the demo wrongly said "3 misses in a row". |
| Git hooks run the core tests before a commit, and the database tests too before a push | They take seconds, and GitHub only checks after a push. They live in `.githooks`, and each clone turns them on once. They test the files in the folder, not only the staged ones. |
| The speed test scrolls to rows in Profile | The new Progress pictures row pushed "My gyms" below the edge, and a list only makes the rows it shows. |

## Milestone 9E: progress pictures (December 29, 2026)

| Decision | Reason |
| --- | --- |
| Pictures are in the database, not in files beside it | Saving, restoring and erasing then handle an entry and its picture together, or not at all |
| FLEX keeps a copy of at most 1,600 points on its long side, and a small one for lists | A photo can be 48 million dots. The copy is sharp on an iPhone and keeps the export small. |
| The copy holds none of the photo's own data | It could tell where the photo was taken. Only the date is read, so an old photo lands on the right day. |
| "Everything" includes the pictures, and the page says so. Spreadsheets and plan files never do. | One file must restore all of FLEX (M16), but the user should know before sending it to someone |
| Pictures do not go to the Watch | It has no use for them |
| They open from Profile, not from Dash | Dash is on screen in a gym, where others can see it |
| Sprint times use fixed distances | Times are only comparable over the same distance |

## Milestone 9D: gym detection and reminder (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Gym places are in one file on the iPhone, not in the database | The PRD keeps location out of exports. A file also keeps it out of backups, plan files and the Watch. |
| The user saves a place by tapping "I am here now" at the gym | Searching an address would send it to Apple's map service. |
| FLEX takes one location when it opens, and nothing keeps running | Detection only matters when starting a workout, and costs almost no battery this way. |
| The reminder needs the "Always" permission. Finding the gym does not. | iOS then opens FLEX when the user arrives, so FLEX can check whether they trained today. Apple's location notification needs less, but cannot do that check. |
| The gym the user picks by hand stays until they walk into another gym | FLEX would otherwise undo their choice each time it opens. |
| Two gyms close together: the nearest wins. A fix worse than 200 m changes nothing. | Indoor locations are often rough. |
| A workout started on the Watch keeps the workout's own gym | The place never leaves the iPhone. Sending only the current gym is possible later. |

### The Share crash (December 29, 2026)

- `GeometryReader` can report no size on its first layout. `ShareView` divided the drag by it, and 0 / 0 is NaN, which passes through `min` and `max`. iOS 26.5 then closed FLEX with "view origin is invalid: (nan, …)". Now nothing is divided before there is a size, and `ShareSpot` ignores a move that is not a number.
- iOS 27.3 did not crash with the same build. **Test on the oldest iOS as well as the newest.** On a Mac: `xcodebuild -downloadPlatform iOS -buildVersion 26.5`.
- The simulator wrote no crash report. The reason was only in the app's output: `xcrun simctl launch --console-pty`.
- Two core tests failed by accident, not because of the app. The season plan test only passed near GMT. The plan file test looked for "4400" and found it in a random id, about 4 times in 1,000 runs.

### Searching notes (December 29, 2026)

- M13 asks for searchable notes. It was left for Milestone 4 and then forgotten, so it is built here. Only the notes of finished workouts are searched, because that is where a user looks back.
- It is a page of its own behind a button in Logs. A search field in Logs would push the large title down.
- Every note is read again after a pause in typing, in the background. SQLite only ignores case for English letters, so Swift compares the words. The newest 100 are shown.

## Milestone 9C: plans that build to a date (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Weeks are filled backward: taper, peak, build, then base | Rule 17 in docs/Program_periodization.md. A short plan loses its base first. |
| The last week has half the sets at the same weight, and two free days before the event | Rule 14, the best-supported part of the research. |
| Plans of 9 weeks or more get one light week before the build | Rule 12. |
| 4 to 16 weeks | Shorter leaves no time to build, and longer needs more than one peak. |
| The base and build use progression rules (S39) | FLEX has no targets in percent of a max yet, so weights grow from what was lifted. |
| The wrestling and bodybuilding plans say what they leave out | Weight cuts can be dangerous, and FLEX gives no advice on them. |
| A season plan's routines are on its program's page, not in the list of routines | Five extra routines and twenty workouts would bury the user's own. |
| **A coach should read these plans before 1.1 ships** | The exercises and sets are common practice, written by Claude, and nobody has trained them. |

## Milestone 9B: plan files, split pictures and strength balance (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Plan files end in `.flexplan` and hold JSON | A tap in Messages, Mail or Files opens FLEX. |
| No weights, gyms, machines, dates or history in a plan file | Those are personal, and someone else's weights are no use. |
| Everything in a received file is checked and cut to size, and gets new ids | A file can come from anyone. It can never replace a workout or exercise you have. |
| Exercises match by id, then by name. Others become your own. | Two FLEX users share the starter library, but not the exercises they made. |
| A PDF is black on white, on letter or A4 by region | It is for paper. |
| Ratios: Thibaudeau from his article on T-Nation's forum, ATG from Ben Patrick's own newsletter | Both are the author's own words. |
| Poliquin's numbers come from a blog that quotes him, and FLEX says so | His own article is no longer online. Other sites give other numbers, such as 64% or 66% for one lift. |
| No dips or pull-ups in the ratios | The published ratios count body weight, and FLEX logs only the added weight. |
| ATG's targets for several reps are turned into a max with FLEX's own formula | It makes 100% for 6 reps comparable with any set. |
| "Around the target" is within 5% | An estimated max is no more exact than that. |

## Milestone 9A: progression rules and medals (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Targets are worked out when a workout starts, and saved with it | The plan stays as the user wrote it. History shows what was asked and why. |
| An exercise's rule wins over the routine's | One lift can climb slower than the rest. |
| Only the same machine counts, and the same workout or the same planned reps | A light day must not follow a heavy day. Squats on day A and day B share their progress. |
| A skipped set is a miss | Missed reps never add weight. |
| A new weight is rounded up to one that exists, and a deload down | Rounding down would turn "+5 lb" into nothing on a 15 lb pin stack. |
| Intervals and circuits have no rules | They run on a clock. |
| The Watch gets the last three workouts of each exercise with a rule | It then finds the same stall as the iPhone. A test compares both. |
| Medals show on the iPhone only | The Watch knows a few workouts, so its records would be wrong. |
| The first time gives no medals | Everything would be a record. |
| The first workout after an import follows no rule | Old apps do not say what was planned, only what was done. |

## Milestone 10: import (December 28, 2026)

It was built before Milestones 8 and 9 because it needs no hardware. They need real use and the paid developer program.

| Decision | Reason |
| --- | --- |
| FLEX finds the old app from the column names | Picking the wrong app then does no harm. The picker only shows how to export. |
| The formats come from public sample files, not from openGym | The rule in CLAUDE.md. **No real export of Dominic's has been tried yet.** |
| One bad line refuses the whole file, and names the line | Half a history looks complete, and nobody would notice. |
| Each workout gets an ID made from the old app, its date and its name | The same file twice adds nothing, and a newer export adds only what is new. |
| Workouts on a day that already has one stay out, with a switch | Many people use two apps for a while. The preview says how many. |
| A name matches only when every word fits, or from a list of 100 common names | A wrong match would mix two exercises in every chart. Close ones are offered, never chosen. |
| Unknown names become the user's own exercises, without muscles | Nothing is lost. The user can add muscles later, but old workouts keep none. |
| Weights stay as the old app wrote them | FLEX does not guess whether a dumbbell weight was for one hand or both. The totals match the old app this way. |
| "3/4/2026" follows the rest of the file, then the iPhone's region | A day above 12 anywhere in the file settles it. |
| Workouts without a length get 2.5 minutes for each set | The file gives none, and charts need an end. |
| Undo stays available until the workouts are gone | Problems often show up days later. It is not in the export file, so a restored iPhone cannot undo older imports. |
| The Hevy API key is not built yet | It is a network call and needs a Hevy Pro account to test. The file does the same. |

## Milestone 7C: photo sharing and music (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Instagram's direct button stays hidden until `FLEXMetaAppID` in project.yml has an ID | Meta requires one, and only Dominic can make it. Until then, Instagram is in the share sheet. |
| TikTok goes through the share sheet | Its Share Kit is a dependency and needs a TikTok developer account. Dominic has not decided on either. |
| Strava saves the picture, copies a caption and opens Strava | Strava takes no picture from other apps. The handoff plans it this way. |
| The shared picture is drawn new, at 1080 × 1920 | It cannot carry the photo's place or other hidden data. |
| A shared picture never shows the gym or the notes | A post is public. |
| A record is a better estimated max than in every earlier workout. The first time is not one | Otherwise a new exercise would always be a record. |
| The camera is the iPhone's own screen | It has flash, flip and zoom, and works with VoiceOver. A custom one can come later if Dominic wants it. |
| Music uses the MediaPlayer framework, not MusicKit | It controls the Music app without a developer token or a network call of FLEX's own. |
| FLEX asks about Apple Music only when the user taps Connect | Nobody else should see the question. |
| The split overlay waits for C3 | C3 is about sharing splits, in a later release. |

## Milestone 7B: flexible plans and gym weights (December 28, 2026)

| Decision | Reason |
| --- | --- |
| A rotation has no dates, so it has no weeks ahead | Its next workout waits until it is done. Any date would be a guess. |
| A workout done out of turn carries the rotation on from there | It is the simplest rule, and nothing is done twice in a row. |
| A rotation asks for sessions a week | The streak needs a weekly goal, and a rotation has no weekdays to count. |
| Moving a session is saved apart from the routine | The weekly plan stays the same, and Reset only has to drop the move. |
| A session can also be moved from a menu | Dragging does not work with VoiceOver, or to a day that is off the screen. |
| A move stops counting when its workout leaves the routine | Otherwise a deleted day would come back. |
| The plan generator is a fixed list, best exercise first | It works offline and always gives the same answer. Every exercise is in the library, and a test checks it. |
| A generated plan is ordinary workouts | The user can change all of it. Discarding the routine deletes the ones nothing else uses. |
| Sizes are typed as text, such as "5-50 by 5, 60" | One field covers even and uneven steps. Adding 20 sizes one by one would be slow. |
| Only suggestions are changed to what a gym has | What the user typed or lifted is never changed. |
| The Watch gets two weeks of dates with their workouts | Moves and the next program week now reach it early. This removes the limit from 7A, where the Watch could show last week's routine. |
| Exports are now format 7, the database version 8 | New fields for rotations, moves, gear and equipment. A real version 7 database is a test. |

## Milestone 7A: plans, programs and your data (December 28, 2026)

Milestone 7 is three branches: 7A (N6, N7, S10, S12, S44, S53, S56), 7B (S11, S17, S30, S31, S37) and 7C (N5, S13, S20, S21), which mostly needs real hardware.

| Decision | Reason |
| --- | --- |
| Ready-made plans live in the app's code, not in the database | Nothing the user does can change one. "Use this plan" saves an ordinary routine. |
| Changing a ready-made routine or workout makes the Adjusted copy first | This covers Edit, Modify and "Add to workout". A single function makes the copy, so no screen can skip it. |
| An Adjusted copy takes over when the original was in use, also in a running program | Someone who changes today's plan wants to train the changed one. |
| A user's own routine that holds a ready-made workout switches to the changed copy | Otherwise their change would not show in their routine. |
| The plans' sets and reps are our own starting points | The names are common property. The French Contrast plan follows the ranges in Program_periodization.md. |
| Nine exercises joined the library, such as Wall Ball, Ski Erg and Sled Pull | Hyrox and French Contrast need most of them. Diverging Seated Row, Cable Lunge and Torso Rotation Machine come from Dominic's gym photos. |
| A program stores its dates at noon | At midnight, a flight west would move the start to the day before. |
| A week without a phase is saved as `general` | The database needs a value. No screen shows the word. Exports are now format 6. |
| The Watch gets the routine of the program's current week | It changes when FLEX opens or wakes on the iPhone. If neither happens after a week ends, the Watch shows last week's routine until then. |
| After an erase, FLEX keeps the random IDs of workouts that came from the Watch | The Watch would send them all back otherwise. An ID says nothing about the workout. |
| A restore keeps no such IDs | The Watch may hold newer workouts than the backup, and should send them. |
| Exports leave out heart rates, and say so | Rule 9 in the handoff: Health data stays out of exports. |
| Spreadsheet text that starts like a formula gets an apostrophe | A note such as `=1+1` would run in Excel. |
| Restore and erase wait until the running workout is finished | Both replace the database under it. |

## Milestone 6B: calendar and past workouts (December 28, 2026)

| Decision | Reason |
| --- | --- |
| Days before today show only what was done, never what was planned | The routine may have been another one then. A guess would look like a missed day. |
| Moving a workout moves its sets and pauses with it, and a new length scales them | Fatigue and heart rate use the time of each set. |
| A workout from paper starts with the plan's sets and last time's weights | Changing a few numbers is quicker than typing them all. Nothing is saved until Save. |
| Corrections and workouts from paper are not sent to Apple Health | FLEX saves each workout there once, when it is finished. Dominic can ask for more later. |
| A finished workout can be deleted, after a warning | Needed when one was logged twice. The PRD does not ask for it. |
| A corrected Watch workout keeps the iPhone's version | Its revision goes up, so an older copy from the Watch is ignored. |
| The calendar already reads programs ("Week 3 of 8") | Nothing can create one until Milestone 7. It is tested in FlexCore only. |
| Dragging a session to another day (S30) waits for Milestone 7 | The handoff puts it there. |

## Milestone 6A: Dash, charts and streaks (December 28, 2026)

Milestone 6 is two branches: 6A (M3, M4, N1, S16, S40, S41, S46) and 6B (N3, N4, S52, S54).

| Decision | Reason |
| --- | --- |
| Each week keeps the goal it had | Making a harder routine active would otherwise break a streak that was earned. Goals are stored on the profile from this version on. Older weeks use the first stored goal. |
| Without an active routine, the goal is 3 sessions a week, and can be changed on the streak page | The PRD ties the streak to the plan, but not everyone has one. |
| Several sessions on one day all count | A routine can plan two in a day. |
| "In danger" means every day left is needed | The PRD does not give a time. This leaves one last chance each day. |
| The widget gets the streak's parts, not a finished text | It works out later days by itself, so the warning comes even if FLEX is not opened. |
| Body weight is optional everywhere | Percentages of body weight hide until there is one. |
| "Untrained" ignores muscles that only got light help | Otherwise a muscle that is never trained directly would look recent. |
| Muscle charts end today, in blocks of 7 days | Calendar weeks would show a low last bar every Monday. |
| Totals and best lifts are added up in SQL | With ten years of history (2,500 sessions) each takes under 0.1 seconds on Linux. |
| Schema 7 adds two columns to `profile` | Both may be empty, so exports from older versions still open. A version 6 database and export are kept as tests. |
| Apple's Swift Charts | It is part of iOS, so it is not a new dependency. |

## Milestone 5: Apple Health, Lock Screen, alarm and widgets (December 28, 2026)

| Decision | Reason |
| --- | --- |
| The iPhone uses Apple's workout session, like the Watch | [Apple allows it on iPhone from iOS 26](https://developer.apple.com/documentation/healthkit/hkworkoutsession). It gives one Health workout, live heart rate from AirPods Pro 3 or a strap, and keeps FLEX running so the Lock Screen follows a circuit. |
| Only with Apple Health turned on in FLEX | The user decides. Without it everything else works, and iOS puts FLEX to sleep as before. |
| The Lock Screen card holds dates and what comes next, never seconds | iOS runs the clocks while FLEX sleeps, and draws the card again when the timer ends |
| Asleep, the card knows one step ahead | Enough for a rest. In a circuit without Apple Health it shows the next station and then waits until FLEX wakes up. |
| Each Lock Screen button carries the set it was drawn for | A second tap, or one on an old card, does nothing |
| A card the user swipes away does not come back in that workout | They closed it on purpose |
| The rest alarm is a plain alarm at a fixed time | AlarmKit's own countdown would put a second FLEX card on the Lock Screen. Still to be checked on a real iPhone. |
| With FLEX open, the alarm is cancelled 1.5 seconds before it rings | FLEX beeps and dings itself then |
| Alarm or notification, never both. If iOS refuses the alarm, the notification comes. | One rest, one alert |
| FLEX reads Apple Health when a page opens and saves nothing of it | Rule 9. Body weight from Health is shown, not copied into the weight chart. |
| Workouts from FLEX and its Watch app are left out of "Workouts from other apps" | Rule 8 |
| FLEX cannot see that reading was refused | Apple hides it on purpose. The page says where to look. |
| The Mac now signs simulator builds for itself | The App Group and Apple Health need a signature. It uses no Apple account, and falls back to an unsigned build. |

## Milestone 4C: sync (December 28, 2026)

| Decision | Reason |
| --- | --- |
| The iPhone always sends the whole plan, never a change to it | A lost, late or repeated plan then does no harm. The next one replaces it. Each has a number, and the Watch ignores lower ones. |
| The plan's number follows the clock | An iPhone that goes back to an older backup would otherwise count from a lower number, and the Watch would ignore it |
| The Watch sends a finished workout again until the iPhone confirms it | The iPhone saves first and answers second. The same workout twice is saved once, by its UUID and revision. |
| The iPhone keeps a receipt of every workout from the Watch, also after the user deletes it | A late copy must not bring back a deleted workout |
| The iPhone decides what is confirmed. Each plan lists the receipts, and the Watch follows them. | After an older backup, the Watch sends the missing workouts again, if it still has them |
| A plan never touches a running workout, or one that waits on the Watch | Nobody should lose a set because of an edit on the iPhone |
| A session that points to a deleted workout, exercise, gym or machine drops the link and keeps its copy of the names and weights | It could not be saved before. Rule 1: history is a copy. |
| The weight unit and effort scale follow the iPhone | One answer for both devices |
| The Watch keeps the last workout with each exercise and machine, and removes the rest | It shows "last time", and stays small |
| Heart rate travels with the workout, without the single readings, into a file outside backups and exports | Rule 9 |
| The sync logic is in FlexStore behind `DeviceLink` | Tests can lose, repeat, delay and reorder messages without Apple devices |
| **A running workout is not shown on the other device yet** | M15 asks that the workout reaches the iPhone. Mirroring a live one (rule 5) needs real devices to get right. |
| **Apple's guaranteed queue cannot be tested here** | [Apple says simulators do not support it](https://developer.apple.com/documentation/watchconnectivity/wcsession/transferuserinfo(_:)). The paired simulators check live messages and the plan. The queue needs Dominic's devices. |

## Milestone 4B: the Watch app (December 28, 2026)

| Decision | Reason |
| --- | --- |
| The iPhone and the Watch run a workout with the same `LiveModel`, now in `Shared` | Saving on tap, timers and clock changes are the hardest part. One copy means one set of bugs and fixes. |
| The Watch has its own database, without the starter library | A workout must work with the iPhone out of reach. The Watch only needs the exercises in its plan, and opens faster. |
| **The plan reaches a real Watch only with 4C (sync).** Without it a real Watch shows "No workouts yet". Pictures and tests use demo data. | One part per pull request |
| The Crown reports steps, not a value | A number that changes for another reason then cannot set off the Crown |
| Lock stops the Crown and the numbers. Done still works. | Dominic asked for a lock against stray Crown turns. Unlocking before every set would be worse than the problem. |
| Rest is rated with the Crown while it runs | People know how hard a set was right after it |
| The Watch taps the wrist and makes no beeps | M15 asks for haptics. The iPhone already beeps, and two devices beeping apart would confuse. |
| Heart rate is kept for each set in a file of its own, outside backups, exports and the database | Rule 9. A set runs from the end of the last rest to Done, at most three minutes, so a long break does not count. |
| Heart rate is optional. Without permission everything else works, and notifications take over when the wrist goes down. | Apple does not tell an app that reading was refused |
| The Watch saves its workout to Apple Health with the session's own id | Apple's workout session needs an end, and the id prevents doubles (rule 8). The iPhone still writes nothing until Milestone 5. |
| The live workout's menu is a view of its own with plain values | On the Mac build of `main`, a tap on "Stop block" was lost while the menu stayed open. Rebuilding an open menu is the likely cause, not a proven one. |
| The Watch has a GitHub Mac of its own, and results in `ci-results/<branch>-watch` | Two simulators on one Mac were slow. The iPhone job also ends sooner. |

## Milestone 4A: history and dot art (December 28, 2026)

Milestone 4 is built in three parts, each with its own pull request: 4A is the iPhone pages and art, 4B the Watch app, 4C the sync.

| Decision | Reason |
| --- | --- |
| Tapping a saved workout opens its page, not the editor. Edit is a button there. | S57. Looking at a plan and starting it are more common than changing it. |
| Tapping a day in the grid opens its workout, or a list when there are several. Empty days do nothing. | S15 says a tap opens the day |
| Squares in the grid are smaller than 44 points. The list below has a full-size row for every workout. | A year does not fit otherwise. Opening the wrong day costs one tap back. |
| The runner shows for cardio, intervals, circuits and Hyrox, the statue for everything else, and the jump on Workout done | Follows "Dot-art poses" in DESIGN.md |
| Poses are drawn from data, so they light up the muscles of that workout. Exercise pictures are image files. | The first change with each workout, and the second never do |
| Exercise pictures are matched by the library's exact names, and only where the picture really shows the exercise | A near match could teach the wrong movement. The diverging row, cable lunge and torso rotation have no library exercise yet, so their pictures wait. |
| Demo history is made relative to today | The grid would otherwise look emptier in every later build |
| The first day of the week starts as the iPhone's region has it. Regions that start on Saturday get Sunday. | S29 offers Monday or Sunday |
| A workout page for programs waits for S53 (Milestone 7) | There are no program pages yet |
| The iPhone app asks for no app icon until there is one | A picture catalog makes Xcode look for an icon named AppIcon, and the build fails without it. Found on the first Mac build of 4A. |
| FLEX supports Apple Watch Series 6 and later, and Ultra 1 and later. The minimum stays watchOS 26. | Dominic has an Ultra 2 and asked for these. watchOS 27 drops Series 6 to 8, SE 2 and the first Ultra, so nothing in FLEX may need watchOS 27. |
| Watch screens are checked at 40 mm and at 49 mm | 40 mm is the smallest supported screen (Series 6 and SE), and 49 mm is the Ultra. No simulator is needed for each model. |
| AlarmKit rest alarms (S60) join Milestone 5, next to the Live Activity | Dominic agreed. Notifications stay quiet on silent, and [Apple says an alarm overrides silent mode and Focus](https://developer.apple.com/documentation/alarmkit/scheduling-an-alarm-with-alarmkit). It needs its own permission. AlarmKit shows countdowns in a Live Activity of its own, so Milestone 5 must first test that this does not double up with S5. |
| Workouts from Reels and TikToks are tracked as C11, with no release | Dominic's idea for a mature product. It needs an AI model that FLEX does not host. |

## Milestone 3C: the live workout (December 27, 2026)

| Decision | Reason |
| --- | --- |
| A set is saved to the database first, and only then shown as done | A set must never look finished and then be lost |
| Timers and rings hold dates, never ticks. FLEX works out what to show when it is asked. | They are right after a lock, a force-quit, midnight or a new time zone |
| The clock, the rest and the ring pause together | One Pause should stop everything |
| Typed numbers, the rest and the ring of a running workout are one JSON draft. Sets are normal rows. | The draft can be lost without losing a set |
| The plan's weight comes first. If the user changed the last set, that weight carries on, unless the plan changes weight from set to set. | A pyramid would otherwise be overwritten |
| Supersets rest once a round, and nothing follows the last set | Matches how they are trained |
| The rest saved with a set is what was taken, never more than the timer | Someone who forgets the timer has not rested 40 minutes |
| A phase that ends while FLEX is closed counts as done. A skipped one does not. | The clock ran, so the user most likely trained |
| Swapping an exercise keeps sets already done under the old one, and starts weights fresh | A weight for one exercise says nothing about another |
| Undo after a delete puts back that set only | Restoring the whole workout would lose a set logged in the meantime |
| Every machine offers plates | FLEX cannot tell a pin machine from a plate-loaded one yet. The choice is remembered. |
| Plate math uses the fewest plates, so 60 is 35 + 25. Every size is assumed to be there until S37. | Fewer plates to carry |
| `-FLEXDemo NEW` and `KEEP` put demo data in a file | The smoke test must force-quit and reopen the same data |
| Picking another machine corrects sets that are typed but not done. Done sets stay as logged. | A machine with 75 lb of its own must count, but history must not change by itself |
| A band keeps whether it helps or adds weight, even with no known resistance | Otherwise an assisted pull-up would read as a harder one |
| Plates that cannot make a weight exactly leave the weight alone and warn | 187 lb must not silently become 185 |
| If saving fails when a timer ends, FLEX tries again after 20 seconds | Trying at once would never stop on a full phone |
| A session copies its Apple Health activity from the workout | Deleting the workout must not lose it |
| An exercise has a usual machine and a bar. A machine picked at the current gym comes first, then the plan's, then the usual one. | Set it once, and change it only where a gym differs |
| A machine belongs to a gym, and an exercise belongs to none. Another gym's machine never fills in by itself. | The same exercise can be a 15 lb Hammer at one gym and a 25 lb Matrix at the next, and both must be logged right |
| Changing the gym during a workout only changes machines for exercises with no sets yet | What was logged stays as it was |
| The bar set on an exercise wins over the bar used last time | The user's setting should not be undone by one odd day |
| A training barbell starts at 35 lb or 15 kg, and a hex bar at 60 lb or 25 kg. Both can be typed. | Common weights, but bars vary |
| **Left for later:** search in notes (Milestone 4), bar weights for each gym and alternates that know your equipment (Milestone 7), and planned effort | They need the Logs tab or gym equipment |
| Database version 4 adds reps for the left side and the session's activity. It is tested from a real version 3 file. | "Rules that protect user data" |

### Timers and the phone's clock (December 28, 2026)

- **Timers save UTC dates, not ticks.** So time zones, daylight saving, a lock and a force-quit never change them.
- **The last tick is saved too.** While FLEX is in memory, it compares the phone's clock with one that nobody can set. If they differ by more than 2 seconds, every running clock moves with the phone's. After a restart, only a clock set back can be noticed: a later time looks the same as time that has passed.
- **Done just after a phase runs out ends only that phase.** Before, it also ended the rest that had just begun.
- **No ding for a change that happened over 3 seconds ago,** because the phone's own alert told the user then.
- **A rest ends when no sets are left,** and resuming a rest resumes a paused workout.
- **Checked against Apple's documentation.** `TimelineView` draws from dates. `UNTimeIntervalNotificationTrigger` is the one Apple names for timers. `ContinuousClock` runs on during sleep, but only counts within one launch, so it is never saved. FLEX saves and stops its own timer when it goes to the background, and listens for `NSSystemClockDidChange`.
- **Later:** the Live Activity (S5, Milestone 5) shows the countdown on the Lock Screen with `Text(timerInterval:)`. AlarmKit sounds the end of a rest on silent and in a Focus (S60, also Milestone 5).
- Demo data uses silent alerts, so UI tests never run the sound player.

## Milestone 3B: creating workouts and routines (December 27, 2026)

| Decision | Reason |
| --- | --- |
| Creating a workout stays on one page, in the order name, gym, type, blocks, exercises, rest. A routine asks one step at a time. | A workout goes back and forth between its parts. A routine is a list of days, so steps fit. |
| FCT blocks keep a set rest of 3 minutes. Other lifting blocks start with none. | The long rest is what makes it FCT. |
| Dragging a day moves the days in between over by one, rest days included | It matches how lists reorder on iPhone, and keeps a split's order |
| Unfinished work is saved in its own database table, and left out of exports | An export should hold finished plans. One unfinished workout and one routine are kept, and never replaced without asking. |
| Usual length is a guess: 3 seconds a rep, 40 seconds for a set with no numbers, 90 seconds of rest with no timer. It says "about". | There are no past sessions yet. 3C replaces it with real ones. |
| Muscle map levels on a workout: 60% of the hardest-worked muscle is strong, 30% medium, 10% light | Starting values, in `TrainingSettings` |
| Block options are one JSON column | They are only read as a whole |
| **Moved to 3C:** the alerts setting (sound, spoken names, haptics) and the routine page's Start button | Both need the live workout |
| **Moved to Milestone 7:** a photo on the routine page | Ready-made plans bring pictures. Until then the header is the week's muscle map. |
| Database version 3 is tested from real version 1 and version 2 files | "Rules that protect user data" |

## Milestone 3

| Decision | Reason |
| --- | --- |
| The machine picked at the current gym wins over the one in the plan | The same workout then works at any gym (S26). |
| A database rule blocks two active schedules across routines and programs | Streaks and alerts need one clear answer. |
| Version 1 exports are upgraded before they are read | A test checks that upgrading the file and upgrading the database give identical data. |
| History import (S8) moves to Milestone 10, after 1.0 | Dominic asked for it far off. It needs real export files from each app to test with. |
| Dominic's second feature list became S28–S45, C9 and C10, and extended M2, M4, M6–M8, M12, M15, N2, N3, N7, S1, S5, S8, S9, S25, C2 and C7 | Bullets that matched a requirement were merged into it. Milestones are a first proposal. |
| No server that Dominic hosts or pays for. iCloud, iCloud Keychain and the user's own Claude or ChatGPT are fine. | Dominic will not pay for hosting a free app. Sync becomes iCloud sync (C10). Passkeys and the admin dashboard are dropped, because both need a server. |
| The welcome can be left at any step with "Set up later" | One tap to Dash keeps M1 true. |
| Body fat pictures use one neutral figure, with ranges for men and women | The same look sits about eight points higher for women. A starting value. |
| Exercise demos, animated or pictures, wait until after the MVP (C9) | Dominic: a good feature, but only nice to have. |
| Import may call Hevy with a key the user pastes (S8, Milestone 10) | Dominic approved CSV, JSON and API key as the three ways in. |
| Health Connect and the Android notification shade are left out | FLEX has no Android app. Apple Health and the Live Activity do the same jobs. |
| Effort is stored as RPE, even when the user sees RIR | One stored scale keeps fatigue and charts consistent. |
| References 41–54 became S46–S51 and additions to M15, S25, S30, S32 and S34 | Dominic's images of December 27, 2026. |
| Streaks stay weekly, with freezes earned and never sold | Dominic wants them gamified. The reference counts days, which would punish rest days. |
| A simple program builder joins 1.0 in Milestone 7 (S53) | Dominic approved it. Without it, a user could not make a plan such as an 8-week camp until 2.0. |
| Interval screens keep the grey-black background | The references fill the screen with color. In FLEX the ring carries the phase, so lime keeps its meaning. |
| Deleting a workout removes its days from routines | An empty day means active rest, which the user did not choose. |

- `contentMargins` with `scrollPosition(id:anchor: .center)` puts the first position off by the margin. The weight ruler pointed at 171 while the number said 178.5, and every test passed. The ruler now uses padding and exact offsets, and a UI test drags it a known distance.
- Passing a method straight to a `Binding` (`set: switchUnit`) crashes the Swift compiler in Xcode 26.6. The log shows a stack dump and no error line. Use a closure.

## Milestone 2

| Decision | Reason |
| --- | --- |
| Grey-black theme, white text, pale lime accent `#C5EC5D` | Dominic's choice. The rules are in [DESIGN.md](DESIGN.md). |
| In light mode, lime is only a fill. Lime text and icons turn olive, `#4B6600`. | Lime text cannot be read on white. |
| Instrument Serif for titles, timers and large numbers. Instrument Sans for the rest. | Dominic's choice of style, from the Sensia and workout card references. Both are free to ship in an app. |
| Screenshots download to `results/screenshots/MMDDYYYY_HHMM`, not a temp folder | Dominic wants to see when they were taken. Older sets are kept, and Git ignores the folder. |
| Every run checks for freezes, growing memory and leaks | Dominic: a seamless app is paramount. The test fails on a freeze over 1 second, 40 MB of growth, or any leak in FLEX code. The limits are loose because GitHub's simulators are slow, and get tighter on the Mac mini and a real iPhone. |
| S15–S21 join version 1.0 | Dominic approved all seven ideas from the references. Dominic placed the welcome screens (S18, S19) in Milestone 3, the grid (S15) in 4 and the streak widget (S16) in 6. The rest are in 7. |
| The welcome screens can be skipped | M1 says FLEX opens to Dash with no sign-in, so S18 and S19 must never block it. |
| Milestone 3 is split into 3A, 3B and 3C | Dominic's addendum added the full data model and three creation flows. See [MILESTONE-3.md](MILESTONE-3.md). |
| An exercise's previous weight is looked up, not stored | A stored copy could disagree with history. |
| Programs point to routines for their days and exercises | Copying the same fields into both would let them drift apart. |
| The Apple Health step of the welcome waits for Milestone 5 | FLEX cannot use the permission before then, and Apple expects apps to ask only for what they use. |
| The starter library is read again only when its file changes | Later launches open the database in about 0.03 s instead of about 0.7 s for a first launch, measured on the laptop. |
| FLEX has its own tab bar: a floating pill with START as a round button beside it | Dominic: floating menus are very important, with Robinhood as the example. The system bar cannot show START this way. The rest timer and the minimized workout float the same way. The pills are nearly solid, and fully solid with Reduce Transparency, so text stays readable. |
| On Workouts, Start, Exercise, Routine and Workout done, the large title gives way to a small one, and content blurs out under it | Dominic asked for it, because buttons ran into the clock, and chose the pages. It uses the system's own scroll edge effect. Pages with only a small title stay as they are. Dash, Logs and Music get it when they have content to scroll. |
| The workout details page (S57) and dot-art dumbbell (S55) are in Milestone 4, the week strip (S54) in 6 and the two-part Profile (S56) in 7 | Dominic asked for the details page in Milestone 4 or 5. The strip shares its data with the plan calendar in 6, and program weeks reach it with the builder in 7. Profile gets its tabs when it has settings to fill them. |
| Timers beep at 3, 2 and 1, then ding and say what comes next, all on by default. The beeps and ding play on silent too. | Dominic asked for both. iOS mutes its own system sounds on silent, so FLEX makes its own tones in code. On a locked phone iOS plays only one alert sound at each change, because FLEX is asleep. |
| "Change order" shows blocks first, then each block's exercises | iOS lists cannot drag whole sections, and one place for every handle is easier to find. |
| UI tests use demo data. One test uses the real database. | Each run starts the same, and saving to disk is still checked. |
| Screenshots add a pass at the largest text size | CLAUDE.md asks for this check, and nobody has a Mac to do it by hand. |
| The Watch simulator starts only after all iPhone checks | Stopping it early put a "Simulator Sync Stalled" alert over every iPhone picture. The iPhone checks also get the whole Mac. |
| The speed test fails when the longest freeze of a typical round (the middle of 5) reaches 1.5 seconds | A freeze in FLEX comes back every round. In one run a step that took 4.5 seconds in six rounds took 42 in the other, which was the Mac. The report still shows every round, where the app spends its time, and how busy the Mac was. This replaces "3 freezes over 1 second, or any over 4". |
| FLEX draws its own dot-art body | It matches the reference style and needs no dependency. |
| New poses come from a small 3D body in `scripts/dotart`, not from drawings | Any pose and angle then gets the right muscles, with no other artist's work. It could also make moving demos (C9). |
| Hip flexors, rotator cuff, serratus and tibialis are muscles of their own. Lower abs, wrist flexors and 21 others are parts of a muscle. | Dominic asked for finer and overlooked muscles. The first four belong to no muscle on the old list. Parts never count on their own, so old history and new history still add up. |
| Starter exercises get parts only where the name is clear, such as Hanging Leg Raise | Guessing for 897 exercises would be wrong too often. Users can set the rest. |
| Equipment is a faint solid behind the body in dark mode | Dominic: solid with a thin outline, then more see-through, so the muscles lead. |

- Until December 28, 2026 the freeze monitor cut every wait off at 5 seconds, so reports of a "5 second" freeze were too low. Joined up, some lasted 10 to 24 seconds. They hit a different step in each build while the Mac's load was climbing to between 80 and 180, and the steps compared took their usual time in other rounds. The monitor now records waits of up to 2 minutes in full.
- Blank launch pictures come from an overloaded Mac, not a freeze in FLEX. During one, the Mac's load was 194 and FLEX's main thread was idle.

## Milestone 1

The PRD and handoff left these open. Each is a starting choice that is easy to change.

| Topic | Decision | Reason |
| --- | --- | --- |
| Large and small muscles | Large: chest, lats, middle back, lower back, glutes, quadriceps, hamstrings. The rest are small. | The PRD gives two fade rates but does not list the muscles. |
| Fatigue for secondary muscles | Half, the same as volume | The PRD only states this for volume. |
| Fatigue outside RPE 6–10 | An RPE below 6 counts as 6 | The PRD's scale starts at 6. |
| Session load with no RPE at all | RPE 7.25 | It gives the same effort as the PRD's 0.75 for a set with no RPE. |
| Assisted bodyweight sets | Stored as a negative load and count as zero volume | Real volume needs body weight on that day. Revisit with body weight in Milestone 6. |
| Dumbbells | Entered per hand. The total counts both hands, or one for single-arm work. | Keeps volume comparable with a barbell. |
| Calendar day | Each session keeps its time zone and local day | Travel and daylight saving never move a past workout to another day. |
| Dates | Whole milliseconds, in the database and in exports | Export then restore is exact. |
| Export file | One JSON file with a format version. A file from a later version is refused. | Restoring half of an unknown format could lose data. |
| Restore | Replaces everything in one transaction | A bad file changes nothing. |
| Starter library | 897 exercises from free-exercise-db, without its instructions or photos. Built by `scripts/build-library.py`. | FLEX does not teach beginners, and draws its own muscle maps. |
| Movement pattern | Push, pull or hold | It is all the source data has. Alt suggestions may need finer patterns in Milestone 3. |

- Saving a template rewrites its rows, so its positions are spaced again on each save. One-row drags arrive with the workout builder in Milestone 2.
- `FlexStore.save(Session)` rewrites the whole session. During a live workout, use `log` for sets.
- v1 is the first database version, so there is no older file to migrate yet. Save a real v1 file as a test fixture before writing v2.
- In a debug build on Linux, the 2,500-session test exported in 2.6 seconds and restored in 9.7.

## Milestone 0

### Phase 1 checks

| Check | Result on December 27, 2026 |
| --- | --- |
| Xcode 27 on GitHub | **Works.** The first run built both apps and the widget with Xcode 27.2. The `xcode-27` image has Xcode 27.0–27.3 with iOS and watchOS 27.0 and 27.2 simulators. Its default is 27.1. |
| Device names | `iPhone 17` works. `Apple Watch Series 11 (46mm)` is not, so the default is now `Apple Watch Series 12 (46mm)`, which works. |
| Results branch | **Works.** The workflow published 11 screenshots and the build log, and `get-shots.sh` downloaded them. `get-shots.ps1` passed on Windows against a throwaway local repository. No failed build has tested the error report yet. |
| Run time | The first Mac job took 16 minutes, mostly waiting for simulators to start. It also waited 5 minutes for a Mac. The second run was cancelled after 15 minutes because no `xcode-27` Mac was free, and its rerun waited just as long. |
| Everyday builds | Now on `macos-26` with Xcode 26.6, the newest that machine has. This also tests the oldest iOS that FLEX supports. App Store uploads need Xcode 27 from April 2027, so that job must use `xcode-27`. |
| GRDB in the cloud | GRDB 7.12.1 downloads, builds and passes a test in Docker on the Windows laptop. Not yet tried in Claude's cloud environment. |
| Paired simulators | Not tested. Sending messages needs the sync code from Milestone 4. |

Runner contents come from [GitHub's image list](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md), image 20261216.0451.1.

### Changes to the handoff's starter files

| File | Change | Reason |
| --- | --- | --- |
| `ci.yml` | Build on `macos-26` with Xcode 26.6, not `xcode-27` | See "Everyday builds" above. The first run passed on Xcode 27.2. |
| `ci.yml` | Test FlexCore and FlexStore in parallel jobs | GRDB works on Linux, so database tests need no Mac. |
| `sim.sh` | Watch Series 12, and `ARCHS=arm64` | See the check above. A generic simulator build otherwise also compiles for Intel. |
| `sim.sh` | Start both simulators while the build runs, and build the Watch app once | The iPhone build already includes the Watch app. |
| `ci.yml` | Skip builds when only documents change | Saves Mac time. |
| `test-core.sh` | Works in Git Bash on Windows, can test FlexStore, and keeps build files in a Docker volume | Git Bash rewrote the container paths. Building in a Windows folder was several times slower. |
| `get-shots.sh`, `get-shots.ps1` | Turn off `core.autocrlf` for the download | Windows changed line endings, including in the Xcode project. |
| `ci-report.sh` | `awk` instead of `head` | `head` can end the pipe early, which `pipefail` treats as a failure. |
| `project.yml` | iPhone only. All targets share one version number. | FLEX has no iPad version, and Apple requires the versions to match. |
| `tasks.json` | The logic test task uses Docker on Windows | Swift is not installed on the laptop. |
| `.gitattributes` | New file: LF line endings everywhere | Shell scripts with Windows endings do not run. |

### Notes

- XcodeGen writes each `Info.plist` and `.entitlements` file, so they are ignored by Git. Commit them when the mini replaces `project.yml`.
- `FLEXDemo` is parsed but does nothing until there is data to show.
- The tab bar is the system one. The large START button and profile picture arrive in Milestone 2.
