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
  warning:          ["#FFB340", "#FFB340"]
  on-warning:       ["#0B0A0C", "#0B0A0C"]
  warning-text:     ["#FFB340", "#8A5300"]
  error:            ["#DF2626", "#DF2626"]
  on-error:         ["#FFFFFF", "#FFFFFF"]
  error-text:       ["#FF7A7A", "#B91C1C"]
  info-text:        ["#8AB4FF", "#1F5FBF"]
spacing: { xs: 4, sm: 8, md: 12, lg: 16, xl: 24, xxl: 32 }
radius: { small: 8, card: 16, sheet: 28, pill: 999 }
---

# FLEX design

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

## Messages

| Kind | Color | Icon | Example |
| --- | --- | --- | --- |
| Success | `accent-text` | `checkmark.circle.fill` | "Workout saved" |
| Warning | `warning-text`, or a `warning` banner | `exclamationmark.triangle.fill` | "Your streak ends tonight" |
| Error | `error-text`, or an `error` banner | `xmark.octagon.fill` | "This file could not be read" |
| Info | `info-text` | `info.circle.fill` | "Estimates are starting values" |

A field with an error gets an `error` border and a sentence under it that says how to fix it. Color is never the only signal: add an icon, a word or a shape.

## Type

| Style | Font | Use |
| --- | --- | --- |
| Display | Large title. San Francisco, with one word in New York italic. | Screen titles: "Your *workouts*" |
| Title | Title 3, semibold | Cards, sections |
| Number | San Francisco with fixed-width digits | Weight, reps, timers |
| Body | Body | Everything else |
| Label | Caption or footnote, `text-secondary` | Units, hints |

Both fonts come with iOS. Always use text styles, so Dynamic Type works.

## Calendar and tracker

- **Trained day:** filled `accent` circle or square, with the date in `on-accent`. In the light-mode grid, use `accent-text`.
- **Today:** `accent-text` ring.
- **Planned day:** dashed ring in `text-secondary`.
- **Rest or empty day:** `surface-raised`.
- **Week complete:** check mark in an `accent` circle at the end of the row.
- **Streak in danger:** `warning`, with a graphic. Never only a color change.

## Muscle map

The body is drawn from dots in FLEX's own shapes. Untrained areas are small dots in `border`. Trained muscles use `accent-text`: bigger dots mean more. Primary muscles are full strength, and secondary muscles are smaller and fainter. A written list always goes with the picture.

## Motion

Numbers roll like a combination lock. Sheets and selections use the system spring. With Reduce Motion on, values change without movement.

## Where the values come from

Measured from Dominic's references: the lime from the Sensia screens, and the greys and gradients from the Lift Card and dashboard screens (files 01, 17, 26, 27, 28 and 33 in `docs/references/`). The error red comes from file 37. Warning, info and the light theme were chosen to match and to pass WCAG AA contrast.
