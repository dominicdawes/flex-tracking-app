"""Draws the dot clouds that render.py and find_dots.py found: python scripts/stickers/dots.py FOLDER [size]"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw

LIME = (197, 236, 93)  # muscle-primary in docs/DESIGN.md
OVER = 4


def draw(dots, size):
    """Only dots, like the muscle figures: a photo stays visible between them, and a little through the faint ones."""
    wide = size * OVER
    picture = Image.new("RGBA", (wide, wide), (255, 255, 255, 0))
    ink = ImageDraw.Draw(picture)
    for x, y, light, accent, *own in sorted(dots, key=lambda d: d[2]):  # some bring their own radius
        light = min(1, max(0, light))
        faint = 0.24 if own else 0.5  # the mesh pictures get their shape from light and dark alone
        x, y, radius = x * wide, y * wide, (own[0] if own else (0.0026 if accent else 0.0022) + 0.0032 * light) * wide
        ink.ellipse((x - radius, y - radius, x + radius, y + radius), fill=(*(LIME if accent else (255, 255, 255)), 255 if accent else round(255 * (faint + (1 - faint) * light))))
    return picture.convert("RGBa").resize((size, size), Image.BOX).convert("RGBA")


folder, size = Path(sys.argv[1]), int(sys.argv[2]) if len(sys.argv) > 2 else 900
for file in sorted(folder.glob("dots-*.json")):
    draw(json.loads(file.read_text()), size).save(file.with_suffix(".png"), optimize=True)
