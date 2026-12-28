"""Builds the starter exercise library from free-exercise-db (public domain, Unlicense).

Usage: python scripts/build-library.py exercises.json
Get the input from https://github.com/yuhonas/free-exercise-db/blob/main/dist/exercises.json
Exercise ids come from the source ids, so running this again never changes them.
"""
import json
import pathlib
import sys
import uuid

NAMESPACE = uuid.UUID("5e0c1f7e-7a43-4d0e-9d0b-6f1c0a5b7f10")  # never change
EQUIPMENT = {
    "body only": "bodyweight", "barbell": "barbell", "e-z curl bar": "barbell",
    "dumbbell": "dumbbell", "cable": "machine", "machine": "machine", "bands": "band",
}
CATEGORY = {"strength": "bodybuilding", "stretching": "recovery"}
PATTERN = {"push": "push", "pull": "pull", "static": "hold"}
MUSCLE = {"lower back": "lowerBack", "middle back": "middleBack"}

source = json.loads(pathlib.Path(sys.argv[1]).read_text(encoding="utf-8"))
library = []
for item in source:
    primary = [MUSCLE.get(m, m) for m in dict.fromkeys(item["primaryMuscles"])]
    secondary = [MUSCLE.get(m, m) for m in dict.fromkeys(item["secondaryMuscles"])]
    library.append({
        "id": str(uuid.uuid5(NAMESPACE, item["id"])).upper(),
        "name": " ".join(item["name"].split()),
        "category": CATEGORY.get(item["category"], "athletic"),
        "pattern": PATTERN.get(item.get("force")),
        "defaultEquipment": EQUIPMENT.get(item.get("equipment"), "other"),
        "createdBy": "flex",
        "muscles": [{"muscle": m, "role": "primary"} for m in primary]
        + [{"muscle": m, "role": "secondary"} for m in secondary if m not in primary],
        "alternates": [],
    })
library.sort(key=lambda e: e["name"].lower())
assert len({e["id"] for e in library}) == len(library)
out = pathlib.Path(__file__).parent.parent / "Packages/FlexStore/Sources/FlexStore/Resources/exercises.json"
lines = ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in library)
out.write_text("[\n" + lines + "\n]\n", encoding="utf-8", newline="\n")
print(len(library), "exercises,", out.stat().st_size // 1024, "KB")
