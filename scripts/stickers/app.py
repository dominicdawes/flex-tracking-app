"""Puts the finished stickers into the app, cut to their edges, with a small copy for the row: python scripts/stickers/app.py"""
import json
from pathlib import Path

from PIL import Image

root = Path(__file__).resolve().parents[2] / "assets"
info = {"author": "xcode", "version": 1}


def write(file, data):
    file.parent.mkdir(parents=True, exist_ok=True)
    file.write_text(json.dumps(data, indent=2) + "\n")


write(root / "Stickers.xcassets/Contents.json", {"info": info})
for file in sorted((root / "stickers").glob("*.png")):
    art = Image.open(file).convert("RGBA")
    is_pixel = file.stem.startswith("pixel-")
    art = art.crop(art.getbbox())
    side = max(art.size)
    square = Image.new("RGBA", (side, side), (255, 255, 255, 0))
    square.paste(art, ((side - art.width) // 2, (side - art.height) // 2))
    for name, size in ((file.stem, 840), (f"{file.stem}-small", 180)):
        folder = root / f"Stickers.xcassets/sticker-{name}.imageset"
        write(folder / "Contents.json", {"images": [{"filename": f"{name}.png", "idiom": "universal"}], "info": info})
        # Pixel art stays as it is in large, so that every square keeps its sharp edges.
        picture = square if is_pixel and size > 200 else square.convert("RGBa").resize((size, size), Image.BOX if is_pixel else Image.LANCZOS)
        picture.convert("RGBA").save(folder / f"{name}.png", optimize=True)
