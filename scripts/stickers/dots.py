"""Draws the dot clouds that render.py found: python scripts/stickers/dots.py FOLDER [size]"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageOps

LIME = (197, 236, 93)  # muscle-primary in docs/DESIGN.md
OVER = 4


def draw(dots, size):
    wide = size * OVER
    back, front = Image.new("L", (wide, wide)), Image.new("RGBA", (wide, wide))
    pen, ink = ImageDraw.Draw(back), ImageDraw.Draw(front)

    def circle(tool, x, y, radius, fill):
        x, y, radius = x * wide, y * wide, radius * wide
        tool.ellipse((x - radius, y - radius, x + radius, y + radius), fill=fill)

    for x, y, light, _ in dots:
        circle(pen, x, y, 0.0125, 255)
    # Close the small holes between dots, but not the real ones, such as in a handle.
    edge, reach = round(size * 0.04), round(size * 0.012) * 2 + 1
    small = ImageOps.expand(back.resize((size, size), Image.BOX), edge)
    small = small.filter(ImageFilter.MaxFilter(reach)).filter(ImageFilter.MinFilter(reach)).point(lambda v: 255 if v > 127 else 0)
    holes = small.point(lambda v: 0 if v > 127 else 255)
    ImageDraw.floodfill(holes, (0, 0), 0)
    large = holes.filter(ImageFilter.MinFilter(reach * 2 + 1)).filter(ImageFilter.MaxFilter(reach * 2 + 9))
    small = ImageChops.lighter(small, ImageChops.subtract(holes.filter(ImageFilter.MaxFilter(5)), large))
    small = ImageOps.crop(small.filter(ImageFilter.GaussianBlur(size / 500)), edge).point(lambda v: v * 150 // 255)
    for x, y, light, accent in sorted(dots, key=lambda d: d[2]):
        shade = round(95 + 160 * min(1, max(0, light) * 1.15))
        color = tuple(round(c * (0.55 + 0.45 * light)) for c in LIME) if accent else (shade, shade, min(255, shade + 3))
        circle(ink, x, y, (0.0022 if accent else 0.0018) + 0.0032 * light, (*color, 255))
    picture = Image.new("RGBA", (size, size), (8, 8, 10, 0))
    picture.putalpha(small)
    picture.alpha_composite(front.convert("RGBa").resize((size, size), Image.BOX).convert("RGBA"))
    return picture


folder, size = Path(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 900
for file in sorted(folder.glob("dots-*.json")):
    draw(json.loads(file.read_text()), size).save(file.with_suffix(".png"), optimize=True)
