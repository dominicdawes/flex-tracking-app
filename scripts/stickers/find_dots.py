"""Finds the dots in Dominic's mesh pictures, white on black, for dots.py to draw: python scripts/stickers/find_dots.py OUT PICTURE=NAME ...

Each dot becomes x and y from 0 to 1, light, accent and radius. Needs SciPy.
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage


def find(picture):
    light = np.asarray(Image.open(picture).convert("RGB")).max(2).astype(float)
    size = light.shape[0]
    # The edge of a dot is where its light is half gone.
    inside = (light > 24) & (light > 0.5 * ndimage.maximum_filter(light, 5))
    deep = ndimage.distance_transform_edt(inside)
    smooth = ndimage.gaussian_filter(deep, 1)
    peaks, count = ndimage.label((smooth == ndimage.maximum_filter(smooth, 9)) & (deep > 1.2))
    dots = []
    for y, x in ndimage.center_of_mass(smooth, peaks, range(1, count + 1)):
        r = float(deep[max(0, round(y) - 2):round(y) + 3, max(0, round(x) - 2):round(x) + 3].max())
        # The middle of the whole dot is more exact than its deepest pixel.
        top, left = max(0, round(y - r - 1)), max(0, round(x - r - 1))
        part = inside[top:round(y + r + 2), left:round(x + r + 2)]
        rows, columns = np.nonzero(part)
        near = np.hypot(rows + top - y, columns + left - x) <= r + 1
        cy, cx = rows[near].mean() + top, columns[near].mean() + left
        glow = np.median(light[max(0, round(cy - r / 2)):round(cy + r / 2) + 1, max(0, round(cx - r / 2)):round(cx + r / 2) + 1])
        wide = min(r + 0.3, max(1.5, (near.sum() / np.pi) ** 0.5))
        dots.append([round((cx + 0.5) / size, 5), round((cy + 0.5) / size, 5), round(float(min(1, max(0, (glow - 50) / 190))), 3), 0, round(wide / size, 5)])
    return dots


out = Path(sys.argv[1])
for pair in sys.argv[2:]:
    picture, name = pair.rsplit("=", 1)
    dots = find(picture)
    (out / f"dots-{name}.json").write_text(json.dumps(dots, separators=(",", ":")) + "\n")
    print(name, len(dots))
