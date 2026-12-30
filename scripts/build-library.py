"""Builds the starter exercise library from free-exercise-db (public domain, Unlicense).

Usage: python scripts/build-library.py exercises.json
Get the input from https://github.com/yuhonas/free-exercise-db/blob/main/dist/exercises.json
Exercise ids come from the source ids, so running this again never changes them.
"""
import json
import pathlib
import re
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

# Parts that an exercise's name makes clear: (words in the name, muscle, part). The first match wins.
PARTS = [
    (r"oblique|side bend|side bridge|side jackknife|russian twist|twist", "abdominals", ["obliques"]),
    (r"reverse crunch|leg raise|knee raise|leg pull-in|hip raise|leg-hip|flutter", "abdominals", ["lowerAbs"]),
    (r"crunch", "abdominals", ["upperAbs"]),
    # Hands high works the lower chest, and feet high the upper chest.
    (r"incline push-up|decline(?!.*push-up)", "chest", ["lowerChest"]),
    (r"decline push-up|incline", "chest", ["upperChest"]),
    (r"rear delt|rear lateral|reverse fly|reverse flyes|bent over.*lateral|face pull", "shoulders", ["rearDelts"]),
    (r"side laterals to front raise", "shoulders", ["frontDelts", "sideDelts"]),
    (r"front .*raise", "shoulders", ["frontDelts"]),
    (r"lateral raise|side lateral|side raise", "shoulders", ["sideDelts"]),
    (r"reverse wrist|palms-down.*wrist|palms down.*wrist", "forearms", ["wristExtensors"]),
    (r"wrist curl", "forearms", ["wristFlexors"]),
    (r"shrug", "traps", ["upperTraps"]),
    (r"seated.*calf raise", "calves", ["lowerCalves"]),
    (r"standing.*calf", "calves", ["upperCalves"]),
    (r"overhead.*triceps|triceps.*overhead|french press", "triceps", ["tricepsLongHead"]),
]
# Muscles that the source has no name for. They take the place of the source's own primary muscle.
OVERLOOKED = [
    (r"^(?!.*fly).*(external|internal) rotation|cuban press", "rotatorCuff"),
    (r"hip flexor|psoas", "hipFlexors"),
    (r"anterior tibialis", "tibialis"),
    (r"serratus|push-up plus", "serratus"),
]

# The source has no erector spinae either. They hold the spine in every hinge: (words in the name, role).
SPINE = [
    (r"clean grip|sledgehammer|balance|stretch|glute ham", None),
    (r"dead ?lift|hyperextension|good morning|superman|rack pull|atlas stone", "primary"),
    (r"\bcleans?\b|snatch|swing|pull through|keg load|sandbag load|tire flip|stiff legs|bent over .*row|high pull\b", "secondary"),
]


def uses(name, primary, secondary):
    lower = name.lower()
    for words, muscle in OVERLOOKED:
        if re.search(words, lower):
            primary, secondary = [muscle], [m for m in dict.fromkeys(primary + secondary) if m != muscle]
    spine = next((role for words, role in SPINE if re.search(words, lower)), None)
    if spine == "primary":
        primary = primary + ["erectorSpinae"]
    elif spine:
        secondary = secondary + ["erectorSpinae"]
    found = []
    for muscle, role in [(m, "primary") for m in primary] + [(m, "secondary") for m in secondary if m not in primary]:
        use = {"muscle": muscle, "role": role}
        parts = next((p for words, m, p in PARTS if m == muscle and role == "primary" and re.search(words, lower)), None)
        if parts:
            use["parts"] = parts
        found.append(use)
    return found


# FLEX's own additions, which the source lacks. Ids come from the names, so never rename the first field.
EXTRA = [
    ("Wall Ball", "athletic", "push", "other", ["quadriceps", "shoulders"], ["glutes", "triceps", "abdominals"]),
    ("Ski Erg", "athletic", "pull", "machine", ["lats"], ["triceps", "abdominals", "shoulders"]),
    ("Sled Pull", "athletic", "pull", "other", ["middleBack", "hamstrings"], ["biceps", "forearms", "glutes"]),
    ("Burpee Broad Jump", "athletic", "push", "bodyweight", ["quadriceps"], ["chest", "glutes", "calves", "shoulders", "triceps"]),
    ("Sandbag Lunge", "athletic", "push", "other", ["quadriceps", "glutes"], ["hamstrings", "abdominals"]),
    ("Band-Assisted Jump", "athletic", "push", "band", ["quadriceps"], ["calves", "glutes"]),
    ("Diverging Seated Row", "bodybuilding", "pull", "machine", ["middleBack", "lats"], ["biceps", "shoulders"]),
    ("Cable Lunge", "bodybuilding", "push", "machine", ["quadriceps", "glutes"], ["hamstrings"]),
    ("Torso Rotation Machine", "bodybuilding", "pull", "machine", ["abdominals"], ["lowerBack"]),
]
# Names in the source that mislead. FlexStore.renamedStarters fixes them on devices that have the old name.
RENAMED = {"Air Bike": "Bicycle Crunch"}  # an air bike is a machine, which the library calls Fan Bike
PART_OF_EXTRA = {"Torso Rotation Machine": ["obliques"]}


def extras():
    for name, category, pattern, equipment, primary, secondary in EXTRA:
        muscles = uses(name, primary, secondary)
        if name in PART_OF_EXTRA:
            muscles[0]["parts"] = PART_OF_EXTRA[name]
        yield {
            "id": str(uuid.uuid5(NAMESPACE, "flex:" + name)).upper(), "name": name, "category": category, "pattern": pattern,
            "defaultEquipment": equipment, "createdBy": "flex", "muscles": muscles, "alternates": [],
        }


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
        "muscles": uses(" ".join(item["name"].split()), primary, secondary),
        "alternates": [],
    })
library += extras()
for item in library:
    item["name"] = RENAMED.get(item["name"], item["name"])
library.sort(key=lambda e: e["name"].lower())
assert len({e["id"] for e in library}) == len(library)
out = pathlib.Path(__file__).parent.parent / "Packages/FlexStore/Sources/FlexStore/Resources/exercises.json"
lines = ",\n".join(json.dumps(e, ensure_ascii=False, separators=(",", ":")) for e in library)
out.write_text("[\n" + lines + "\n]\n", encoding="utf-8", newline="\n")
print(len(library), "exercises,", out.stat().st_size // 1024, "KB")
