#!/usr/bin/env python3
"""Draws FLEX's dot-art muscle maps into assets/. See assets/README.md.

    pip install numpy pillow scipy
    python scripts/build-dot-art.py            # everything
    python scripts/build-dot-art.py run jump   # only these, for a quick look

Colors come from docs/DESIGN.md, and the Watch's standing map from BodyMap.swift.
"""
import json
import re
import sys
from collections import Counter
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "scripts" / "dotart"))
sys.dont_write_bytecode = True

import numpy as np  # noqa: E402
from PIL import Image, ImageChops, ImageColor, ImageDraw, ImageFont  # noqa: E402

import anatomy  # noqa: E402
from body import Body, camera, look, outlined  # noqa: E402
from scenes import A, EXERCISES, FIGURES, P, S, STORY  # noqa: E402

ASSETS = ROOT / "assets"
# Dots per body height. The Watch gets fewer, larger dots, because it is small.
DEVICES = {
    "iphone": dict(dots=170, points=280, scales=(2, 3), themes=("dark", "light"), catalog="MuscleMaps"),
    "watch": dict(dots=56, points=136, scales=(2,), themes=("dark",), catalog="MuscleMapsWatch"),
}
# iPhone dots, as in DotShade.swift: the radius as a share of the spacing, and the opacity, in the deepest shadow and in full light
SHADE = {"lit": ((0.32, 0.48), (0.54, 1.00)), "skin": ((0.24, 0.46), (0.24, 0.92))}
# The Watch has no light and shadow: too few dots, and less to draw.
WATCH_SHARE = {P: 0.45, S: 0.38, A: 0.32, "unused": 0.27, "body": 0.20}
GAP = 0.011  # around the body, free of equipment
EDGE = 0.0034  # half the width of the line around equipment
CABLE = 0.0032
# How solid equipment is: its fill, and its outline and cables. Faint in dark mode, so the body leads.
OPACITY = {"dark": (0.14, 0.42), "light": (1, 1)}
MARGIN = 0.03


def colors():
    text = (ROOT / "docs" / "DESIGN.md").read_text(encoding="utf-8")
    pairs = dict((n, (d, l)) for n, d, l in re.findall(r'^  ([\w-]+):\s*\["(#\w{6})", "(#\w{6})"\]', text, re.M))
    names = {P: "muscle-primary", S: "muscle-secondary", A: "muscle-auxiliary", "unused": "muscle-unused",
             "body": "muscle-body", "skin": "muscle-skin", "fill": "equipment", "edge": "equipment-edge", "background": "background"}
    return {theme: {k: pairs[n][i] for k, n in names.items()} for i, theme in enumerate(("dark", "light"))}


# ----------------------------------------------------------------- pictures

def original(side, dots, sex="male"):
    """The map FLEX already uses, read from the app's own source so the two cannot drift apart."""
    source = (ROOT / "Packages/FlexCore/Sources/FlexCore/BodyMap.swift").read_text(encoding="utf-8")

    def ovals(name):
        block = re.search(rf"let {name}.*?= \[\n(.*?)\n    \]", source, re.S)[1]
        found = []
        for line in block.splitlines():
            muscle = re.match(r"\s*Region\(\.(\w+),", line)
            if muscle and muscle[1] == "erectorSpinae":
                continue  # the Watch's body is too small to tell it from the lower back
            v = {k: float(n) for k, n in re.findall(r"(\w+): (-?[\d.]+)", line)}
            split = re.search(r"\), \.(\w+)\(([^)]*)\)\)", line)
            split = split and (split[1], [w.strip(" .") if w.strip().startswith(".") else float(w) for w in split[2].split(",")])
            found.append((muscle and muscle[1], v["x"], v["y"], v["radiusX"], v["radiusY"], np.radians(v.get("tilt", 0)), split))
        return found

    def place(oval, x, y):
        _, ox, oy, rx, ry, tilt, _ = oval
        dx, dy = x - ox, y - oy
        return (dx * np.cos(tilt) - dy * np.sin(tilt)) / rx, (dx * np.sin(tilt) + dy * np.cos(tilt)) / ry

    def inside(oval, x, y):
        across, along = place(oval, x, y)
        return across**2 + along**2 <= 1

    def name(oval, x, y):
        muscle, split, (across, along) = oval[0], oval[6], place(oval, x, y)
        if not split:
            return muscle
        kind, values = split
        if kind == "all":
            part = values[0]
        elif kind == "thirds":
            part = values[0 if across < -0.33 else 1 if across < 0.33 else 2]
        elif kind == "bands":
            part = values[2 if along < values[0] else 3 if along < values[1] else 4]
        else:
            part = values[1 if (along if kind == "along" else across) < values[0] else 2]
        return f"{muscle}.{part}"

    width = float(re.search(r"let width = ([\d.]+)", source)[1])
    if sex == "female":
        outline, muscles = ovals("femaleOutline"), ovals(f"female{side.capitalize()}Muscles")
    else:
        outline, muscles = ovals("outline"), ovals(side + "Muscles")
    # The lines on the abs, as in the app. Too few dots leave no room for them, and the Watch keeps its map.
    has_lines = side == "front" and dots >= 70
    rows = {int(float(n) * dots) for n in re.search(r"let abLines = \[(.*?)\]", source)[1].split(",")} if sex == "male" else ()
    navel = float(re.search(r"let femaleNavel = ([\d.]+)", source)[1]) if sex == "female" else 1
    side_line = {k: float(v) for k, v in re.findall(r"(\w+): ([\d.]+)", re.search(r"let femaleSide = \((.*?)\)", source)[1])}
    middle = 0 if dots >= 70 else 0.5  # whether a column runs down the middle
    half, step = int(width / 2 * dots + 1e-9), 1 / dots
    found = {}
    for row in range(dots):
        for column in range(-half, half + (middle == 0)):
            x, y = abs(column + middle) * step, (row + 0.5) * step
            muscle = next((name(m, x, y) for m in muscles if inside(m, x, y)), None)
            if has_lines and muscle and muscle.startswith("abdominals"):
                if (column == 0 and y < navel) or (row in rows and not muscle.endswith("obliques")):
                    continue
                line = side_line["x"] + side_line["bend"] * (y - side_line["y"]) ** 2
                if sex == "female" and side_line["top"] < y < side_line["bottom"] and abs(column) == round(line * dots):
                    muscle = None  # a tiny dot, for a soft line
            if muscle or any(inside(o, x, y) for o in outline):
                found[column, dots - 1 - row] = muscle
    return found


def flat(part, view):
    if part[0] == "group":
        return ("group", [flat(p, view) for p in part[1]])
    kind, points = part[0], np.array(part[1]) @ view.T
    return (kind, [(float(x), float(y)) for x, y, _ in points], *part[2:])


def observe(body, view, dots, shaded):
    """The dots of a posed body, and their light on iPhone."""
    return anatomy.look(body, view, 1 / dots) if shaded else (look(body, view, 1 / dots), None)


def flat_dots(seen):
    return {cell: muscle for cell, (muscle, _) in seen.items()}


def shade(level, light, theme):
    """The radius and opacity of an iPhone dot. Dark dots on a light page work the other way around: the strong ones are the shadow."""
    t = light / 9 if theme == "dark" else 1 - light / 9
    return [low + (high - low) * t for low, high in SHADE["lit" if level in (P, S, A) else "skin"]]


def picture(job):
    """One picture's dots and equipment, in body heights with y up."""
    name, device = job
    dots = DEVICES[device]["dots"]
    figure, _, frame = name.rpartition("-")
    sex = "female" if figure.startswith("female-") else "male"
    figure = figure.removeprefix("female-")
    shaded = device == "iphone"
    if figure == "stand":
        found = dict(behind=[], front=[], uses=FIGURES["classic"]["muscles"])
        if not shaded:
            return name, device, found | dict(dots=original(frame, dots, sex))
        seen, light = anatomy.standing(sex, frame)
        return name, device, found | dict(dots=flat_dots(seen), light=light)
    if figure in FIGURES or figure in STORY:
        scene = FIGURES.get(figure) or STORY[figure]
        body, view = Body(scene["pose"], sex), camera(*scene["views"][frame])
        seen, light = observe(body, view, dots, shaded)
        return name, device, dict(dots=flat_dots(seen) if shaded else outlined(seen), light=light, behind=[], front=[], uses=scene["muscles"])
    build, angle, uses = EXERCISES[figure]
    pose, parts, cables, held = build({"start": 0.0, "stop": 1.0}[frame])
    body, view = Body(pose, sex), camera(*angle)
    seen, light = observe(body, view, dots, shaded)

    def hidden(line):
        """Whether a cable passes behind the body. Its last bit is always inside the hand."""
        for t in np.linspace(0, 0.9, 60):
            x, y, depth = view @ (line[1][0] * (1 - t) + line[1][1] * t)
            there = seen.get((int(np.floor(x * dots)), int(np.floor(y * dots))))
            if there and there[1] > depth + 0.02:
                return True
        return False

    layers = dict(behind=[flat(p, view) for p in parts], front=[])
    for line in cables(body):
        layers["behind" if hidden(line) else "front"].append(flat(line, view))
    for part in held(body):
        x, y, depth = view @ np.mean(part[1], axis=0)
        there = seen.get((int(np.floor(x * dots)), int(np.floor(y * dots))))
        covered = part[0] == "round" and there and there[1] > depth + 0.035
        if not covered:
            layers["front"].append(flat(part, view))
    return name, device, dict(dots=flat_dots(seen) if shaded else outlined(seen), light=light, uses=uses, **layers)


# ----------------------------------------------------------------- drawing

def hull(points):
    points = sorted(set((round(x, 5), round(y, 5)) for x, y in points))
    if len(points) < 3:
        return points
    def half(ps):
        out = []
        for p in ps:
            while len(out) > 1 and (out[-1][0] - out[-2][0]) * (p[1] - out[-2][1]) <= (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0]):
                out.pop()
            out.append(p)
        return out[:-1]
    return half(points) + half(points[::-1])


def shape(part):
    """(outline points, radius): a hull, or a line with round ends."""
    kind, points = part[0], part[1]
    if kind == "solid":
        return hull(points), 0
    return points, part[2] if kind == "round" else CABLE


def single(parts):
    """(part, group number) for every shape, with groups taken apart."""
    return [(p, i) for i, part in enumerate(parts) for p in (part[1] if part[0] == "group" else [part])]


def bounds(pictures, dots):
    xs, ys = [], []
    for p in pictures:
        for c, r in p["dots"]:
            xs += [c / dots, (c + 1) / dots]
            ys += [r / dots, (r + 1) / dots]
        for part, _ in single(p["behind"] + p["front"]):
            points, radius = shape(part)
            xs += [x + d for x, _ in points for d in (-radius - EDGE, radius + EDGE)]
            ys += [y + d for _, y in points for d in (-radius - EDGE, radius + EDGE)]
    return min(xs) - MARGIN, min(ys) - MARGIN, max(xs) + MARGIN, max(ys) + MARGIN


def draw(p, box, device, theme, pixels, palette, uses=None):
    """`pixels` per body height."""
    dots, over = DEVICES[device]["dots"], 4
    scale = pixels * over
    size = [max(1, round((box[2 + i] - box[i]) * pixels)) * over for i in (0, 1)]
    at = lambda x, y: ((x - box[0]) * scale, (box[3] - y) * scale)
    color, uses = palette[theme], p["uses"] if uses is None else uses

    def circle(pen, x, y, radius, fill):
        cx, cy = at(x, y)
        radius *= scale
        pen.ellipse((cx - radius, cy - radius, cx + radius, cy + radius), fill=fill)

    def stamp(pen, part, grow, fill):
        points, radius = shape(part)
        radius += grow
        if len(points) > 2:
            pen.polygon([at(*q) for q in points], fill=fill)
            points = points + points[:1]
        if radius > 0:
            pen.line([at(*q) for q in points], fill=fill, width=max(1, round(radius * 2 * scale)))
            for q in points:
                circle(pen, *q, radius, fill)

    def equipment(parts):
        # Drawing here replaces what is below, so see-through parts never add up where they overlap.
        layer = Image.new("RGBA", size)
        pen = ImageDraw.Draw(layer)
        fill, edge = (ImageColor.getrgb(color[k]) + (round(255 * o),) for k, o in zip(("fill", "edge"), OPACITY[theme]))
        for part in parts:
            if part[0] == "line":
                stamp(pen, part, 0, edge)
                continue
            shapes = part[1] if part[0] == "group" else [part]
            for s in shapes:
                stamp(pen, s, EDGE, edge)
            for s in shapes:
                stamp(pen, s, 0, fill)
        return layer

    image = equipment(p["behind"])
    if p["behind"]:
        # Clear a gap around the body, so its dots never sit on the equipment.
        gap = Image.new("L", size, 255)
        pen = ImageDraw.Draw(gap)
        for c, r in p["dots"]:
            circle(pen, (c + 0.5) / dots, (r + 0.5) / dots, GAP if p.get("light") else 1.25 / dots, 0)
        image.putalpha(ImageChops.multiply(image.getchannel("A"), gap))
    pen = ImageDraw.Draw(image)
    for (c, r), muscle in p["dots"].items():
        level = "body" if muscle is None else uses.get(muscle, uses.get(muscle.partition(".")[0], "unused"))
        fill = color[level]
        if p.get("light"):
            radius, opacity = shade(level, p["light"][c, r], theme)
            fill = ImageColor.getrgb(color[level if level in (P, S, A) else "skin"]) + (round(255 * opacity),)
        else:
            radius = WATCH_SHARE[level]
        circle(pen, (c + 0.5) / dots, (r + 0.5) / dots, radius / dots, fill)
    if p["front"]:
        image.alpha_composite(equipment(p["front"]))
    # Shrink with the color weighted by opacity, so edges get no dark fringe.
    small = image.convert("RGBa").resize([n // over for n in size], Image.BOX).convert("RGBA")
    return small


def export(job):
    """Writes one image set, and returns its data for the JSON file."""
    names, pictures, device = job
    spec, palette = DEVICES[device], colors()
    dots = spec["dots"]
    # Start and stop share a frame, so the app can fade or step between them.
    box = bounds(pictures, dots)
    data = {}
    for name, p in zip(names, pictures):
        folder = ASSETS / f"{spec['catalog']}.xcassets" / f"{name}.imageset"
        folder.mkdir(parents=True, exist_ok=True)
        images = []
        for theme in spec["themes"]:
            for scale in spec["scales"]:
                file = f"{name}-{theme}@{scale}x.png"
                image = draw(p, box, device, theme, spec["points"] * scale, palette)
                image.quantize(96 if device == "watch" else 128, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).save(folder / file, optimize=True)
                entry = {"filename": file, "idiom": "watch" if device == "watch" else "universal", "scale": f"{scale}x"}
                if theme == "dark" and len(spec["themes"]) > 1:
                    entry["appearances"] = [{"appearance": "luminosity", "value": "dark"}]
                images.append(entry)
        info = {"author": "xcode", "version": 1}
        (folder / "Contents.json").write_text(json.dumps({"images": images, "info": info}, indent=2) + "\n", newline="\n")
        left, top = box[0], box[3]
        muscles = {}
        for (c, r), muscle in sorted(p["dots"].items(), key=lambda d: (-d[0][1], d[0][0])):
            muscles.setdefault(muscle or "body", []).extend(
                [round((c + 0.5) / dots - left, 4), round(top - (r + 0.5) / dots, 4)])
        def solid(parts):
            return [dict(radius=round(radius, 4), points=[round(v, 4) for x, y in points for v in (x - left, top - y)],
                         kind="cable" if part[0] == "line" else "solid", group=i)
                    for part, i in single(parts) for points, radius in [shape(part)]]
        light = {}
        if p.get("light"):
            for cell, muscle in sorted(p["dots"].items(), key=lambda d: (-d[0][1], d[0][0])):
                light.setdefault(muscle or "body", []).append(p["light"][cell])
        data[name] = dict(
            width=round(box[2] - box[0], 4), height=round(box[3] - box[1], 4), spacing=round(1 / dots, 6),
            uses=p["uses"], dots=muscles, **(dict(light=light) if light else {}), behind=solid(p["behind"]), front=solid(p["front"]))
    return device, data


def chart(file, theme, pixels=1150):
    """Every muscle and part by name, for telling them apart."""
    palette, dots = colors()[theme], DEVICES["iphone"]["dots"]
    spec = (ROOT / "docs" / "DESIGN.md").read_text(encoding="utf-8")
    grey = re.search(r'text-secondary:\s*\["(#\w+)", "(#\w+)"', spec)[1 if theme == "dark" else 2]
    white = re.search(r'\n  text:\s*\["(#\w+)", "(#\w+)"', spec)[1 if theme == "dark" else 2]
    labels = (ROOT / "Packages/FlexCore/Sources/FlexCore/Labels.swift").read_text(encoding="utf-8")
    titles = dict(re.findall(r'case \.(\w+): "([^"]+)"', labels))
    font = ImageFont.truetype(str(ROOT / "App/Fonts/InstrumentSans-Regular.ttf"), 25)
    page = Image.new("RGB", (2860, pixels + 120), palette["background"])
    pen = ImageDraw.Draw(page)
    shades = [palette[P], palette[S], palette[A]]
    for middle, side in ((690, "front"), (2110, "back")):
        seen, light = anatomy.standing("male", side)
        found = flat_dots(seen)
        size = Counter(m for m in found.values() if m)
        # A dot or two at the edge of a muscle that belongs to the other side needs no label.
        found = {cell: m if size[m] >= 24 else None for cell, m in found.items()}
        names = sorted({m for m in found.values() if m})
        spots = {}
        for n in names:
            # The biggest patch on the viewer's right for half of the labels, and on the left for the others
            spots[n] = {s: np.mean([(c + 0.5, r + 0.5) for (c, r), m in found.items() if m == n and (c >= 0) == (s > 0)], axis=0)
                        for s in (-1, 1)}
        order = sorted(names, key=lambda n: -spots[n][1][1])
        at = lambda c, r: (middle + c / dots * pixels, 60 + pixels - r / dots * pixels)
        # Neighbors get different shades, so their edges show.
        near = {n: {found.get((c + i, r + j)) for (c, r), m in found.items() if m == n
                    for i in (-1, 0, 1) for j in (-1, 0, 1)} - {n, None} for n in order}
        random, best = np.random.default_rng(1), None
        for _ in range(400):
            tones = {}
            for n in random.permutation(order):
                taken = [tones[m] for m in near[n] if m in tones]
                tones[n] = min(random.permutation(3), key=taken.count)
            clashes = sum(tones[a] == tones[b] for a in near for b in near[a])
            if best is None or clashes < best[0]:
                best = (clashes, tones)
        shade_of = best[1]
        for (c, r), m in found.items():
            x, y = at(c + 0.5, r + 0.5)
            radius, opacity = shade(P if m else "skin", light[c, r], theme)
            radius *= pixels / dots
            ink = ImageColor.getrgb(shades[shade_of[m]] if m else palette["skin"])
            under = ImageColor.getrgb(palette["background"])
            pen.ellipse((x - radius, y - radius, x + radius, y + radius), fill=tuple(round(a * opacity + b * (1 - opacity)) for a, b in zip(ink, under)))
        for s in (-1, 1):
            mine = order[::2] if s < 0 else order[1::2]
            ys, last = [], 0
            for n in mine:
                last = max(at(*spots[n][s])[1], last + 46)
                ys.append(last)
            over = max(0, ys[-1] - (pixels + 60))
            for i in range(len(ys) - 1, -1, -1):
                limit = (ys[i + 1] - 46) if i + 1 < len(ys) else ys[i] - over
                ys[i] = min(ys[i], limit)
            for n, y in zip(mine, ys):
                muscle, _, part = n.partition(".")
                title = titles.get(part or muscle, (part or muscle).capitalize())
                x, spot = middle + s * 345, at(*spots[n][s])
                pen.line([(x - s * 8, y), (x - s * 40, y), spot], fill=grey, width=2)
                pen.ellipse((spot[0] - 5, spot[1] - 5, spot[0] + 5, spot[1] + 5), fill=palette["background"], outline=white, width=2)
                pen.text((x, y), title, font=font, fill=white, anchor="lm" if s > 0 else "rm")
    file.parent.mkdir(parents=True, exist_ok=True)
    page.save(file, optimize=True)


def sheet(all_pictures, theme, device, names, file, across, pixels):
    palette = colors()
    cells = []
    for name in names:
        group = [n for n in names if n.rpartition("-")[0] == name.rpartition("-")[0]]
        box = bounds([all_pictures[n, device] for n in group], DEVICES[device]["dots"])
        cells.append(draw(all_pictures[name, device], box, device, theme, pixels, palette))
    wide, tall = max(c.width for c in cells) + 20, max(c.height for c in cells) + 20
    page = Image.new("RGB", (wide * across, tall * -(-len(cells) // across)), palette[theme]["background"])
    for i, cell in enumerate(cells):
        page.paste(cell, (i % across * wide + (wide - cell.width) // 2, i // across * tall + (tall - cell.height) // 2), cell)
    file.parent.mkdir(parents=True, exist_ok=True)
    page.save(file, optimize=True)


def shown(name, device):
    """The female body is only on the iPhone, because the Watch shows no muscle map that follows the profile."""
    return device == "iphone" or not (name.startswith("female-") or plain(name) in STORY)


def plain(name):
    """The figure or exercise, without the body or the side."""
    return name.rpartition("-")[0].removeprefix("female-")


def figure_data(name, p):
    """One figure in its own frame, for the app to draw. Each dot is its column, its row from the top, and its light from 0 to 9."""
    dots = DEVICES["iphone"]["dots"]
    # The standing map keeps the frame that the app always had for it.
    left, bottom, right, top = (-0.26, 0.0, 0.26, 1.0) if plain(name) == "stand" else bounds([p], dots)
    first, last = min(c for c, _ in p["dots"]), max(r for _, r in p["dots"])
    found = {}
    for (c, r), muscle in sorted(p["dots"].items(), key=lambda d: (-d[0][1], d[0][0])):
        found.setdefault(muscle or "body", []).extend([c - first, last - r, p["light"][c, r]])
    return dict(width=round(right - left, 4), height=round(top - bottom, 4), spacing=round(1 / dots, 6),
                x=round((first + 0.5) / dots - left, 5), y=round(top - (last + 0.5) / dots, 5), dots=found)


def main():
    wanted = sys.argv[1:]
    groups = [[f"{f}-front", f"{f}-back"] for f in ["stand", *FIGURES]] + [[f"{e}-start", f"{e}-stop"] for e in EXERCISES]
    groups += [[f"{f}-front", f"{f}-back"] for f in STORY]
    groups += [[f"female-{n}" for n in g] for g in groups]
    if wanted:
        groups = [g for g in groups if g[0].rpartition("-")[0].removeprefix("female-") in wanted]
    names = [n for g in groups for n in g]
    with ProcessPoolExecutor(6) as pool:
        made = {(n, d): p for n, d, p in pool.map(picture, [(n, d) for n in names for d in DEVICES if shown(n, d)])}
        if wanted:
            for device in DEVICES:
                sheet(made, "dark", device, [n for n in names if shown(n, device)], ROOT / "results" / f"dot-art-{device}.png", min(4, len(names)), 420)
            print("Look at results/dot-art-iphone.png and results/dot-art-watch.png")
            return
        # The app draws the story figures itself, so they get no picture files.
        stories = {n: figure_data(n, made[n, "iphone"]) for n in names if plain(n) in STORY}
        poses = {n: figure_data(n, made[n, "iphone"]) for n in names if plain(n) in ("stand", *FIGURES)}
        groups = [g for g in groups if plain(g[0]) not in STORY]
        jobs = [(g, [made[n, d] for n in g], d) for g in groups for d in DEVICES if shown(g[0], d)]
        data = {d: {} for d in DEVICES}
        for device, found in pool.map(export, jobs):
            data[device].update(found)
    for device, spec in DEVICES.items():
        catalog = ASSETS / f"{spec['catalog']}.xcassets"
        (catalog / "Contents.json").write_text(
            json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n", newline="\n")
        (ASSETS / "data").mkdir(exist_ok=True)
        (ASSETS / "data" / f"{spec['catalog']}.json").write_text(
            json.dumps(data[device], separators=(",", ":")) + "\n", newline="\n")
    # The app draws these itself, to light up the user's own muscles.
    (ROOT / "Packages/FlexCore/Sources/FlexCore/Resources/Poses.json").write_text(
        json.dumps(poses, separators=(",", ":")) + "\n", newline="\n")
    (ROOT / "Packages/FlexCore/Sources/FlexCore/Resources/StoryPoses.json").write_text(
        json.dumps(stories, separators=(",", ":")) + "\n", newline="\n")
    told, names = [n for n in names if n in stories], [n for n in names if n not in stories]
    sheet(made, "dark", "iphone", told, ASSETS / "previews" / "stories.png", 4, 340)
    figures = [n for n in names if n.rpartition("-")[0].removeprefix("female-") in ["stand", *FIGURES]]
    moves = [n for n in names if n not in figures]
    with ProcessPoolExecutor(6) as pool:
        previews = [pool.submit(sheet, made, "dark", "watch", [n for n in names if shown(n, "watch")], ASSETS / "previews" / "watch.png", 6, 272)]
        for theme in ("dark", "light"):
            previews += [
                pool.submit(chart, ASSETS / "previews" / f"muscles-{theme}.png", theme),
                pool.submit(sheet, made, theme, "iphone", figures, ASSETS / "previews" / f"figures-{theme}.png", 4, 420),
                pool.submit(sheet, made, theme, "iphone", moves, ASSETS / "previews" / f"exercises-{theme}.png", 4, 340),
            ]
        for preview in previews:
            preview.result()
    print(f"{len(names)} pictures for each device")


if __name__ == "__main__":
    main()
