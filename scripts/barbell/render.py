"""Draws the bar and the plates for the plate editor (S25) from Dominic's Blender model.

blender --factory-startup --disable-autoexec -b barbell_loading.blend -P render.py -- <out folder> [<new .blend>]

The camera has no perspective, so every plate is one picture that the app moves
along the bar. The model has no 35 lb plate, no red one and no thin competition
plates: they are made here. Numbers are drawn by the app, for any size a gym has.
"""
import math, sys
import bpy
from mathutils import Vector

out, *rest = sys.argv[sys.argv.index("--") + 1:]
PIXELS = 160  # for each unit of the model
LIGHT = 0.42  # the lamps of the model are for a darker kind of picture
scene = bpy.context.scene
camera = scene.camera
toward = camera.matrix_world.to_3x3() @ Vector((0, 0, 1))

# name: (model it comes from, radius, width, width of the competition plate, color)
PLATES = {
    "red": ("45", 1.24, 0.35, 0.190, (0.36, 0.055, 0.05)),
    "blue": ("45", 1.24, 0.35, 0.190, None),
    "gold": ("45", 1.12, 0.30, 0.165, (0.42, 0.25, 0.05)),
    "lime": ("25", 0.99, 0.25, 0.140, None),
    "violet": ("10", 0.77, 0.18, 0.100, None),
    "silver": ("5", 0.59, 0.13, 0.075, None),
    "gray": ("2.5", 0.46, 0.10, 0.060, None),
}


def hide(thing, off=True):
    thing.hide_render = off
    thing.hide_viewport = off


for o in bpy.data.objects:
    if o.name.startswith("Plate assembly") or (o.parent and o.parent.name.startswith("Plate assembly")):
        o.animation_data_clear()
        if o.type == "EMPTY":
            o.location = (0, 0, 0)
    if o.type == "LIGHT":
        o.data.energy *= LIGHT
bar = [o for o in bpy.data.objects if o.type == "MESH" and o.parent is None]


def tinted(material, color, name):
    new = material.copy()
    new.name = name
    node = next(n for n in new.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    if color:
        node.inputs["Base Color"].default_value = (*color, 1)
        new.diffuse_color = (*color, 1)
    return new


def regular(name):
    """A copy of a plate of the model, in another size or color when it needs one."""
    source, radius, width, _, color = PLATES[name]
    parts = []
    parent = next(o for o in bpy.data.objects if o.name.startswith(f"Plate assembly {source} "))
    for old in parent.children:
        if old.type != "MESH":
            continue
        new = old.copy()
        new.data = old.data.copy()
        new.parent = None
        new.name = f"{name} {old.name}"
        scene.collection.objects.link(new)
        if old.name.startswith("Cast plate"):
            reach = max(math.hypot(v.co.y, v.co.z) for v in new.data.vertices)
            thick = max(v.co.x for v in new.data.vertices)
            for v in new.data.vertices:
                r = math.hypot(v.co.y, v.co.z)
                if r > 0.3:  # the hole stays as wide as the sleeve
                    k = (0.3 + (r - 0.3) * (radius - 0.3) / (reach - 0.3)) / r
                    v.co.y *= k
                    v.co.z *= k
                v.co.x *= width / thick
            if color:
                for i, m in enumerate(new.data.materials):
                    if m.name.startswith("Plate"):
                        new.data.materials[i] = tinted(m, color, f"{m.name} {name}")
        else:
            for v in new.data.vertices:
                v.co.x += width - PLATES[name][2] if not color else width - 0.35
        parts.append(new)
    return parts


def turned(name, profile, materials):
    """A shape from a line of (x, radius, material), turned around the bar."""
    steps = 160
    verts, faces, kinds = [], [], []
    for x, r, _ in profile:
        verts += [(x, r * math.cos(2 * math.pi * i / steps), r * math.sin(2 * math.pi * i / steps)) for i in range(steps)]
    rings = len(profile)
    for k in range(rings):
        nxt = (k + 1) % rings
        for i in range(steps):
            j = (i + 1) % steps
            faces.append((k * steps + i, k * steps + j, nxt * steps + j, nxt * steps + i))
            kinds.append(profile[k][2])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    for m in materials:
        mesh.materials.append(m)
    mesh.polygons.foreach_set("material_index", kinds)
    mesh.update()
    thing = bpy.data.objects.new(name, mesh)
    scene.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.select_all(action="DESELECT")
    thing.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(32))
    return thing


def competition(name):
    """Thin calibrated steel: a narrow lip, a flat face and a wide steel middle."""
    source, r, _, w, color = PLATES[name]
    paint = tinted(bpy.data.materials[f"Plate {source}"], color, f"Competition {name}")
    edge = min(0.022, w * 0.25)
    low = w * 0.62  # the face lies a little lower than the lip
    hub = min(0.40, r * 0.55)
    profile = [
        (0, 0.20, 0), (0, r - edge, 1), (edge * 0.3, r - edge * 0.3, 1), (edge, r, 1),
        (w - edge, r, 1), (w - edge * 0.3, r - edge * 0.3, 1), (w, r - edge, 1),
        (w, r - 0.075, 1), (low, r - 0.105, 1), (low, hub + 0.035, 1), (low, hub + 0.03, 0),
        (w - 0.006, hub, 0), (w + 0.006, hub - 0.02, 0), (w + 0.006, 0.225, 0), (w - 0.004, 0.20, 0),
    ]
    return [turned(f"Competition plate {name}", profile, [bpy.data.materials["Machined edge"], paint])]


scene.render.engine = "BLENDER_EEVEE"
scene.eevee.taa_render_samples = 64
scene.render.film_transparent = True
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"


def shoot(name, things, width, height, middle=(0.0, 0.0)):
    for o in bpy.data.objects:
        if o.type != "LIGHT" and o is not camera:
            hide(o, o not in things)
    right = camera.matrix_world.to_3x3() @ Vector((1, 0, 0))
    up = camera.matrix_world.to_3x3() @ Vector((0, 1, 0))
    camera.location = toward * 15 + right * middle[0] + up * middle[1]
    scene.render.resolution_x, scene.render.resolution_y = round(width * PIXELS), round(height * PIXELS)
    scene.render.resolution_percentage = 100
    camera.data.ortho_scale = max(width, height)
    scene.render.filepath = f"{out}/{name}.png"
    bpy.ops.render.render(write_still=True)


lamps = [o for o in bpy.data.objects if o.type == "LIGHT"]
for lamp in lamps:  # bare steel is darker than paint
    lamp.data.energy *= 1.5
shoot("bar", bar, 7.6, 3.05)
for lamp in lamps:
    lamp.data.energy /= 1.5
sets = {}
for name in PLATES:
    for kind, make in (("plate", regular), ("thin", competition)):
        sets[kind, name] = make(name)
        shoot(f"{kind}-{name}", sets[kind, name], 2.9, 2.9)

if rest:
    # 1,000 lb: the thin plates on the bar, for the Blender file.
    shown, x = list(bar), 0.035
    for name in ["blue"] * 10 + ["lime", "gray"]:
        for part in sets["thin", name]:
            copy = part.copy()
            copy.location.x = x
            scene.collection.objects.link(copy)
            shown.append(copy)
        x += PLATES[name][3] + 0.012
    shoot("thousand", shown, 7.6, 3.05)
    print("ENDS AT", x)
    bpy.ops.wm.save_as_mainfile(filepath=rest[0], compress=True)
