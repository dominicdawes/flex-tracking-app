# FLEX dot art

FLEX's muscle maps as pictures and data. All of it is FLEX's own drawing. Look in `previews/` first.

| Folder | For | What is in it |
| --- | --- | --- |
| `MuscleMaps.xcassets` | iPhone | Each picture at 2x and 3x, dark and light. The iPhone picks the right one. The body is 280 points tall. |
| `MuscleMapsWatch.xcassets` | Apple Watch | Each picture at 2x, dark only. Fewer, larger dots, so they stay clear. The body is 136 points tall. |
| `data/*.json` | Drawing in code | Every dot with its muscle, so the app can light up any muscles. Also the equipment's shapes. |
| `stickers` | Stories, from 1.5 | Twelve 3D gym stickers, 900 by 900 pixels. Not in the app yet. |
| `previews` | People | Contact sheets, and `muscles-dark.png`, which names every muscle and part |

The pictures have clear backgrounds.

## Pictures

| Name | Endings | Shows |
| --- | --- | --- |
| `stand` | `-front`, `-back` | The original map, read from `BodyMap.swift` |
| `run`, `jump` | `-front`, `-back` | A runner in mid-stride, and a jump with both arms up |
| `classic` | `-front`, `-back` | The Greek and Roman statue pose: weight on one leg, one hand at the shoulder, the other palm out |
| Eleven exercises | `-start`, `-stop` | Cable, Smith machine and leg press exercises. Both pictures have the same frame, so the app can switch between them. |
| `female-` before any of these | The same | The female body. Only on iPhone. |

## Which one to use

- **Muscles that change**, such as a user's week: draw from the JSON.
- **Muscles that are always the same**, such as an exercise or a welcome screen: use the picture.

In the JSON, one unit is the body's height, measured from the picture's top left. `dots` lists x, y, x, y and so on for each muscle, named as in `Muscle`, or `muscle.part` for a part, as in `MusclePart`. `body` is not a muscle. `uses` can also name a part, which wins over its whole muscle. Draw `behind`, clear a circle 1.25 `spacing` in radius around every dot, draw the dots, then draw `front`. In dark mode, equipment is see-through: `docs/DESIGN.md` has the amounts. Shapes with the same `group` share one outline. A shape with two points, or a `radius`, is a line with round ends.

The app reads its copy of the poses from `Packages/FlexCore/Sources/FlexCore/Resources/Poses.json`, which the script also writes. The six figures of the muscle look on stories have no pictures here, because the app always draws them: `StoryPoses.json` beside it holds their dots, and `gear` in it is the barbell, sandbag or dumbbell. See them in [previews/stories.png](previews/stories.png).

## Making them again

Do not edit the pictures by hand. Change a pose in `scripts/dotart/scenes.py` or a color in `docs/DESIGN.md`, then run:

```sh
pip install numpy pillow
python scripts/build-dot-art.py run    # a quick look, in results/
python scripts/build-dot-art.py        # everything
```

## Stickers

A dumbbell, a kettlebell, a 45 lb plate and a Pilates ankle weight, each as `glass-`, `ore-` and `dots-`. See them in [previews/stickers.jpg](previews/stickers.jpg). [Blender](https://www.blender.org) renders them from shapes described in numbers. It is only a tool: the app does not need it.

```sh
blender -b --factory-startup -P scripts/stickers/render.py -- results/stickers
python scripts/stickers/dots.py results/stickers
```

The first command renders the glass and the ore, and finds where the dots go. The second draws the dots. Then copy the PNG files to `assets/stickers`.
