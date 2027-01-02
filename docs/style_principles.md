# FLEX style principles

How FLEX should feel, and why. Read this before you design or change a screen. [DESIGN.md](DESIGN.md) has the exact colors, sizes and components. If the two disagree, DESIGN.md is right about values and this file is right about intent.

These come from Dominic's feedback while testing FLEX in the gym. Add to them when a new round of feedback shows a pattern, not for a single screen.

## In one sentence

**Calm, dark and quick:** someone with a racing heart and one free hand should see what matters, tap once, and get back to the set.

## 1. One or two taps to anything common

- Starting a workout, logging a set, and creating a plan take one or two taps from the tab they belong to.
- A screen has one main button. It is lime, and nothing else competes with it.
- When several actions share a goal, put them behind that one button and ask there. **Create** and **START** both work this way.
- What people need less often goes in a small menu in the corner, not on the page.
- Never offer the same action twice on one screen.

## 2. Show enough, and hint at the rest

- The first block of a screen is fully visible when it opens. The second is about two thirds visible and cut off, so it is clear that there is more.
- A block shows a few good choices and **See all**. It is not the whole list.
- Overview first, details second. A plan opens with what it is and who it is for. Every exercise is one tap away.
- Mix what the user made, what they did last and what FLEX offers, so a screen is useful on the first day and on the hundredth.

## 3. Swipe sideways between things of the same kind

- Cards, filters, weeks, photo looks and exercises move sideways. Up and down is for reading on.
- Let the next card peek in at the edge. That is the best hint there is.
- If nothing can peek in, show the movement: the next one slides in a quarter of the way and springs back, three times at most. Stop as soon as the user swipes, and stop showing it once they know.
- Everything a swipe does can also be done with a tap or VoiceOver.

## 4. Menus that lie over the page

- A short choice opens over the page, not on a new screen. The page dims and blurs, so the user knows where they are and can tap outside to go back.
- The menu grows out of the button that opened it, and that button stays lit in its place.
- Thick white text straight on the dimmed page, with no box behind it. No more than five choices.
- Longer choices, such as stickers or a word from the dictionary, slide up as a sheet.

## 5. Slim controls

- To switch between two or three parts of a page, use words with a thin line below the picked one. No boxes.
- Filters are low pills in one row that scrolls.
- A value with a wide range, such as weight or rest time, turns on a ruler. A small count, such as reps, has − and +. Tapping the number always lets you type it.
- Slim is how it looks, never how it taps: every target is at least 44 points.

## 6. Motion that explains

Something moves only to show where it came from, where it went or what changed.

- **Open and close like an accordion.** The space grows and shrinks smoothly, and the rows below move along. Nothing jumps into place.
- **Fade in and fade out.** Nothing appears or vanishes at once. What scrolls under a header blurs into the dark, never in a hard line.
- **Forward goes left.** The old leaves to the left and the new comes from the right.
- **Fill smoothly.** A timer that fills the screen rises without steps.
- **Turn, don't swap.** An arrow that opens something rotates.
- **Celebrate rarely.** Fireworks are for a finished week, not for a finished set, and can be turned off.

| Movement | About how long | Feel |
| --- | --- | --- |
| Selection, a line under a tab | 0.25 s | Snappy |
| A row that opens or closes | 0.3 s | Ease in. What a set adds to the page comes after it has closed. |
| A menu over the page | 0.4 s in, 0.2 s out | A small bounce in, none out |
| From one exercise to the next | 0.2 s out, 0.35 s in | Ease |
| A hint | Three times, then never again | Spring |

Three rules without exceptions:

1. Motion never makes the user wait. A tap during an animation counts.
2. With Reduce Motion on, things fade or change at once.
3. If it is jerky on a real iPhone, it is not done. Fix it or leave it out.

## 7. Dark, quiet, one accent

- Grey-black with white text. Light mode is the same design, not a second one.
- **Lime means "go" or "done".** It is never decoration, so it always stands out.
- Warm colors mean effort, strain or danger, and always come with words.
- Cards are soft: round corners, a faint gradient, no hard borders.
- Leave space. When a screen feels full, take something away before making it smaller.

## 8. Type with two voices

- A serif for titles and large numbers, with the last word in italics: "Your *workouts*".
- A plain sans for everything else. Small grey sans labels separate the parts of a page.
- Numbers are the heroes of a workout. Make them large, and give small text around them room.

## 9. Words

- Short and plain, as a training partner would say it. No hype and no blame.
- Explain gym jargon where it stands, with an "i" or the dictionary.
- Say what happened and what to do next. Never only "Something went wrong".
- An empty screen says what will appear there and how to get it.

## 10. The body is the brand

- Muscles light up on a body made of dots, and that look carries over to stickers, story pictures and icons.
- The figures have no face, and wear gym clothes.
- Our own drawings only. Pictures of other apps are for direction, never to copy.

## 11. The Watch is not a small iPhone

- One thing at a time, readable at arm's length, with wide margins.
- The color of the whole screen tells the phase before the words do.
- Nothing important depends on a precise tap with a sweaty finger.

## 12. Respect

- Works offline. No account, no ads, no tracking.
- Ask for a permission when it is needed, and say why.
- Never lose what someone logged. Offer undo instead of "Are you sure?" where that is possible.
- Large text, VoiceOver, Reduce Motion and Reduce Transparency are part of the design, not a later check.

## Before you call a screen done

- [ ] Can I do the main thing in one or two taps?
- [ ] Is there exactly one lime button?
- [ ] Is it clear, without scrolling, that there is more?
- [ ] Does everything that appears, leaves or changes size do so smoothly?
- [ ] Is each tap target at least 44 points?
- [ ] Does it work in light, dark, at the largest text size and with Reduce Motion?
- [ ] Could I take something away?
