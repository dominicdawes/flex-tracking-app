"""Puts the pictures of render.py into the app: python assets.py <folder of render.py>"""
import json, pathlib, sys
import numpy as np
from PIL import Image

source = pathlib.Path(sys.argv[1])
catalog = pathlib.Path(__file__).resolve().parents[2] / "assets" / "Plates.xcassets"
info = {"author": "xcode", "version": 1}
catalog.mkdir(exist_ok=True)
(catalog / "Contents.json").write_text(json.dumps({"info": info}, indent=2) + "\n")
for path in sorted([*source.glob("plate-*.png"), *source.glob("thin-*.png"), source / "bar.png"]):
    picture = Image.open(path).convert("RGBA")
    if path.stem == "bar":  # the shaft fades out to the left
        pixels = np.asarray(picture).astype(float)
        across = (np.arange(picture.width) / 160) - 3.8
        pixels[..., 3] *= np.clip((across + 2.15) / 0.9, 0, 1) ** 1.3
        picture = Image.fromarray(pixels.round().astype("uint8"))
    folder = catalog / f"barbell-{path.stem}.imageset"
    folder.mkdir(exist_ok=True)
    picture.save(folder / path.name, optimize=True)
    (folder / "Contents.json").write_text(json.dumps({"images": [{"filename": path.name, "idiom": "universal", "scale": "3x"}], "info": info}, indent=2) + "\n")
