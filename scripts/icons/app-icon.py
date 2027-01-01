"""FLEX's temporary app icon: our own six-sided dumbbell, shown only by the light on it, from top left to bottom right.
Flat, with crisp edges. Run: app-icon.py <out folder>. Needs pillow."""
import json, os, sys
from PIL import Image, ImageDraw
N, K = 1024, 4
PLATES = [(-386, 56, 142), (-268, 80, 218), (108, 80, 218), (266, 56, 142)] # the near end first: where, how thick, how large


def place(u, v): # u runs along the handle, from bottom right to top left
    s = 2 ** -0.5
    return (512 - (u + v) * s) * K, (512 + (v - u) * s) * K


def hexagon(u, a, sides=(1, -1)):
    half = lambda k: [(u + k * 0.36 * a, -a / 2), (u + k * 0.36 * a, a / 2)]
    return [(u, -a)] + half(1) + [(u, a)] + half(-1)[::-1]


def mark():
    """What the light falls on, and the dark ends of the plates."""
    light, face = Image.new('L', (N * K, N * K)), Image.new('L', (N * K, N * K))
    l, f = ImageDraw.Draw(light), ImageDraw.Draw(face)
    def draw(points, lit):
        points = [place(*p) for p in points]
        l.polygon(points, fill=255 * lit); f.polygon(points, fill=255 * (1 - lit))
    for index in (3, 2, 1, 0): # the far end first
        u, thick, a = PLATES[index]
        if index == 1: # the handle goes behind this plate, and starts in front of the far one
            draw([(-200, -40), (150, -40), (150, 40), (-200, 40)], 1)
        near, far = hexagon(u, a), hexagon(u + thick, a)
        draw(near[:4] + far[:4][::-1], 1)
        draw(near, 0)
    return light, face


def flat(light, tile, color):
    image = Image.new('RGB', light.size, tile)
    image.paste(color, (0, 0), light)
    return image.resize((N, N), Image.LANCZOS)


def dots(light, face, tile=(5, 5, 7), step=27):
    """The same mark as a mesh of dots, like FLEX's bodies."""
    image = Image.new('RGB', light.size, tile); d = ImageDraw.Draw(image)
    cells = [m.resize((N // 4, N // 4), Image.BOX) for m in (light, face)] # how much of each place is lit
    for row in range(38):
        for column in range(38):
            x, y = 512 + (column - 18.5) * step, 512 + (row - 18.5) * step
            box = [int(v / 4) for v in (x - step / 2, y - step / 2, x + step / 2, y + step / 2)]
            lit, dark = (sum(m.crop(box).getdata()) / 255 / ((box[2] - box[0]) * (box[3] - box[1])) for m in cells)
            value = max(lit, 0.3 * dark)
            if value < 0.08: continue
            r, grey = step * (0.16 + 0.27 * value) * K, int(50 + 190 * value)
            d.ellipse([x * K - r, y * K - r, x * K + r, y * K + r], fill=(grey, grey, grey + 3))
    return image.resize((N, N), Image.LANCZOS)


def small(light, folder):
    """The mark alone, in any color, for a badge inside the app."""
    size = light.crop(light.getbbox()); side = max(size.size); square = Image.new('L', (side, side))
    square.paste(size, ((side - size.width) // 2, (side - size.height) // 2))
    picture = Image.new('LA', (144, 144), 0); picture.putalpha(square.resize((144, 144), Image.LANCZOS))
    os.makedirs(folder, exist_ok=True); picture.save(f'{folder}/icon.png', optimize=True)
    with open(f'{folder}/Contents.json', 'w') as file:
        json.dump({'images': [{'filename': 'icon.png', 'idiom': 'universal'}], 'info': {'author': 'xcode', 'version': 1}, 'properties': {'template-rendering-intent': 'template'}}, file, indent=2)


if __name__ == '__main__':
    light, face = mark()
    if sys.argv[1].endswith('.imageset'): # app-icon.py assets/Icons.xcassets/icon-flex.imageset
        small(light, sys.argv[1]); sys.exit()
    for name, tile, color in (('light', (245, 245, 247), (11, 11, 13)), ('dark', (11, 11, 13), (245, 245, 247)), ('lime', (200, 238, 92), (11, 11, 13))):
        flat(light, tile, color).save(f'{sys.argv[1]}/icon-{name}.png')
    dots(light, face).save(f'{sys.argv[1]}/icon-dots.png')
