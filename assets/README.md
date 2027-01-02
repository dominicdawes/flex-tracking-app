# FLEX dot art

FLEX's muscle maps as pictures and data. All of it is FLEX's own drawing, except `dot-mesh-art` and `loading-screens`, which Dominic supplied. Look in `previews/` first.

| Folder | For | What is in it |
| --- | --- | --- |
| `MuscleMaps.xcassets` | iPhone | Each picture at 2x and 3x, dark and light. The iPhone picks the right one. The body is 280 points tall. |
| `MuscleMapsWatch.xcassets` | Apple Watch | Each picture at 2x, dark only. Fewer, larger dots, so they stay clear. The body is 136 points tall. |
| `data/*.json` | Drawing in code | Every dot with its muscle, so the app can light up any muscles. Also the equipment's shapes. |
| `stickers` | Stories | 34 3D gym stickers, 900 by 900 pixels, thirteen redrawn from `dot-mesh-art`, and twelve in pixel art (`pixel-`, 54 squares wide), drawn by `scripts/stickers/pixels.py`. The app uses the copies in `Stickers.xcassets`. |
| `dot-mesh-art` | Screens, stories and marketing | Thirteen objects from Dominic (December 31, 2026), 1254 by 1254 pixels on black: `body-scale`, `calendar-dumbbell`, `energy-drink`, `gym-bag`, `hand-gripper`, `hex-dumbbell`, `jump-rope`, `kettlebell`, `phone-heart-rate`, `punching-bag`, `stopwatch`, `supplement-tub` and `water-bottle`. The app has them as dotted stickers, redrawn without the black. These originals are not in Git, to save space: they are in Dominic's Google Drive, folder "gym app". |
| `loading-screens` | Load screens and marketing | Nineteen photo-style pictures of training from Dominic (`01` to `14` on December 31, 2026, `15` to `19` on January 1, 2027), original or made with AI, 9:16: `02` to `12` at 1449 by 2576 pixels, `01` at 941 by 1672, `13` and `14` at 756 by 1344, `15`, `16` and `19` at 1449 by 2576, `17` and `18` at 941 by 1672. `15` to `18` are Pilates and floor work, `19` is a runner at rest. Not in the app yet, and not in Git: they are in the same Drive folder. Before one goes public, remove the brand names and logos: clear in `18` ("Balanced Body" on the reformer), `03` ("Runnit", and a Yonex logo on the shorts) and `05` (three stripes on the shoe, like Adidas), and small marks in `04` (shorts), `08` and `16` (mat), `19` (sock) and `14` (label and yellow marks on the rowing machines). `02` has a printed shirt. |
| `AppIcon.xcassets`, `Icons.xcassets` | Both apps | The app icon and the icons for kinds of training. Drawn by `scripts/icons`. |
| `previews` | People | Contact sheets, and `muscles-dark.png`, which names every muscle and part |

The pictures have clear backgrounds, except `dot-mesh-art` and `loading-screens`.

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

In the JSON, one unit is the body's height, measured from the picture's top left. `dots` lists x, y, x, y and so on for each muscle, named as in `Muscle`, or `muscle.part` for a part, as in `MusclePart`. `body` is not a muscle. `uses` can also name a part, which wins over its whole muscle. `light` has a number from 0 to 9 for each dot, in the same order, on iPhone only: 0 is the deepest shadow. Draw `behind`, clear a circle around every dot (0.012 in radius on iPhone, 1.25 `spacing` on the Watch), draw the dots, then draw `front`. In dark mode, equipment is see-through: `docs/DESIGN.md` has the amounts. Shapes with the same `group` share one outline. A shape with two points, or a `radius`, is a line with round ends.

The app reads its copy of the poses from `Packages/FlexCore/Sources/FlexCore/Resources/Poses.json`, which the script also writes, with the standing map. To stay small, it lists column, row and light for each dot, in whole numbers. `x` and `y` say where the first column and the top row are. The six figures of the muscle look on stories have no pictures here, because the app always draws them: `StoryPoses.json` beside it holds their dots, and `gear` in it is the barbell, sandbag or dumbbell. See them in [previews/stories.png](previews/stories.png).

## Making them again

Do not edit the pictures by hand. Change a pose in `scripts/dotart/scenes.py` or a color in `docs/DESIGN.md`, then run:

```sh
pip install numpy pillow scipy
python scripts/build-dot-art.py run    # a quick look, in results/
python scripts/build-dot-art.py        # everything
```

## The iPhone's bodies

`scripts/dotart/bodies` holds a man and a woman, and `scripts/dotart/anatomy.py` poses and lights them. The shape comes from [Blender Studio's Human Base Meshes](https://www.blender.org/download/demo), version 1.4.1, which are CC0, so free for any use. It was fitted to Dominic's own reference pictures, which also gave the light on the skin. The borders of the muscles were traced by hand. The faces were smoothed away. This was done once, and the steps for it are not in the repository, so keep these two files.

The Watch has too few dots for that. It keeps the simple shapes in `scripts/dotart/body.py`.

## Stickers

A dumbbell, a kettlebell, a 45 lb plate and a Pilates ankle weight, each as `glass-`, `ore-` and `dots-`. The eleven other objects of the pixel stickers, such as a gym bag and a stopwatch, come in glass and ore. See them in [previews/stickers.jpg](previews/stickers.jpg). [Blender](https://www.blender.org) renders them from shapes described in numbers. It is only a tool: the app does not need it.

```sh
blender -b --factory-startup -P scripts/stickers/render.py -- results/stickers
python scripts/stickers/dots.py results/stickers
python scripts/stickers/app.py
```

The first command renders the glass and the ore, and finds where the dots go. The second draws the dots, with nothing between them. Copy the PNG files to `assets/stickers`. The third then puts them into the app (`Stickers.xcassets`), with a small copy of each. The places of the dots are also kept in `scripts/stickers/dots`, so `dots.py` works without Blender. Thirteen of them come from the pictures in `dot-mesh-art`: `find_dots.py` finds each dot's place, size and light.

## Bar and plates

`Plates.xcassets` holds the bar, seven plates and seven thin competition plates for the plate editor (S25). They come from Dominic's Blender model, `barbell_loading.blend`, which is not in Git. [render.py](../scripts/barbell/render.py) makes the plates that the model lacks, renders all of them and can save a Blender file with the competition plates. [assets.py](../scripts/barbell/assets.py) puts the pictures into the app.

```sh
blender --factory-startup --disable-autoexec -b barbell_loading.blend -P scripts/barbell/render.py -- <out> barbell_competition.blend
python scripts/barbell/assets.py <out>
```
