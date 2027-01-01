"""Renders the 3D gym stickers. Run it with Blender, not with Python:

    blender -b --factory-startup -P scripts/stickers/render.py -- OUT [object ...] [--style glass|ore|dots] [--size 900] [--samples 160]

Every shape is modeled here, from nothing but numbers. Nothing is downloaded or traced.
"""
import argparse
import json
import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

ROOT = Path(__file__).resolve().parent.parent.parent
TAU = math.tau


# ----------------------------------------------------------------- shapes

def put(name, mesh):
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing


def turned(name, profile, steps=128):
    """Spins (radius, height) points around z."""
    mesh = bpy.data.meshes.new(name)
    rings, vertices, faces = [], [], []
    for radius, height in profile:
        if radius < 1e-6:
            rings.append([len(vertices)])
            vertices.append((0, 0, height))
        else:
            rings.append(list(range(len(vertices), len(vertices) + steps)))
            vertices += [(radius * math.cos(TAU * i / steps), radius * math.sin(TAU * i / steps), height) for i in range(steps)]
    closed = len(rings[0]) > 1 and len(rings[-1]) > 1  # a ring with a hole
    pairs = list(zip(rings, rings[1:])) + ([(rings[-1], rings[0])] if closed else [])
    for low, high in pairs:
        for i in range(steps):
            j = (i + 1) % steps
            if len(low) == 1:
                faces.append((low[0], high[j], high[i]))
            elif len(high) == 1:
                faces.append((low[i], low[j], high[0]))
            else:
                faces.append((low[i], low[j], high[j], high[i]))
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    return put(name, mesh)


def rounded(profile, radius=0.02, steps=5):
    """Rounds the corners of an open or closed profile."""
    out = []
    n = len(profile)
    for i, here in enumerate(profile):
        before, after = Vector(profile[i - 1]), Vector(profile[(i + 1) % n])
        here = Vector(here)
        if here.x < 1e-6:
            out.append(tuple(here))
            continue
        a, b = before - here, after - here
        r = min(radius, a.length * 0.45, b.length * 0.45)
        start, end = here + a.normalized() * r, here + b.normalized() * r
        for k in range(steps + 1):
            t = k / steps
            out.append(tuple(start * (1 - t) ** 2 + here * 2 * t * (1 - t) + end * t * t))
    return out


def tube(name, points, radius, ends=True):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions, curve.bevel_depth, curve.bevel_resolution, curve.resolution_u = "3D", 1, 12, 24
    curve.use_fill_caps = ends
    line = curve.splines.new("NURBS")
    line.points.add(len(points) - 1)
    for p, (place, r) in zip(line.points, [(q, radius) if not isinstance(q[0], tuple) else q for q in points]):
        p.co, p.radius = (*place, 1), r
    line.use_endpoint_u, line.order_u = True, 4
    thing = put(name, curve)
    return to_mesh(thing)


def to_mesh(thing):
    bpy.context.view_layer.update()
    mesh = bpy.data.meshes.new_from_object(thing.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    new = put(thing.name + "-mesh", mesh)
    new.matrix_world = thing.matrix_world.copy()
    bpy.data.objects.remove(thing)
    return new


def modify(thing, kind, **settings):
    modifier = thing.modifiers.new(kind, kind)
    for key, value in settings.items():
        setattr(modifier, key, value)
    return thing


def baked(thing):
    """Applies the modifiers and the place."""
    new = to_mesh(thing)
    new.data.transform(new.matrix_world)
    new.matrix_world.identity()
    return new


def cut(thing, other, how="DIFFERENCE"):
    modify(thing, "BOOLEAN", object=other, operation=how, solver="EXACT")
    new = baked(thing)
    bpy.data.objects.remove(other)
    return new


def merged(things, voxel, smooth=3):
    """One body without inner walls, so glass bends light once at each side."""
    bpy.ops.object.select_all(action="DESELECT")
    for thing in things:
        thing.select_set(True)
    bpy.context.view_layer.objects.active = things[0]
    bpy.ops.object.join()
    whole = bpy.context.view_layer.objects.active
    modify(whole, "REMESH", mode="VOXEL", voxel_size=voxel, use_smooth_shade=True)
    modify(whole, "SMOOTH", factor=0.5, iterations=smooth)
    return baked(whole)


def letters(text, size, depth):
    curve = bpy.data.curves.new("text", "FONT")
    curve.body, curve.size, curve.extrude, curve.bevel_depth, curve.bevel_resolution = text, size, depth, 0.004, 2
    curve.align_x, curve.align_y = "CENTER", "CENTER"
    curve.font = bpy.data.fonts.load(str(ROOT / "App/Fonts/InstrumentSans-Medium.ttf"))
    return to_mesh(put("text", curve))


# ---------------------------------------------------------------- objects
# About 2 units large, each with its own turn towards the camera.

def hexagon(x0, x1, radius, chamfer):
    """A six-sided head along x, with cut corners, as on a real hex dumbbell."""
    profile = [(x0, radius - chamfer), (x0 + chamfer, radius), (x1 - chamfer, radius), (x1, radius - chamfer)]
    mesh = bpy.data.meshes.new("head")
    vertices = [(x, r * math.cos(TAU * (i + 0.5) / 6), r * math.sin(TAU * (i + 0.5) / 6)) for x, r in profile for i in range(6)]
    faces = [(k * 6 + i, k * 6 + (i + 1) % 6, k * 6 + 6 + (i + 1) % 6, k * 6 + 6 + i) for k in range(3) for i in range(6)]
    faces += [tuple(range(5, -1, -1)), tuple(range(18, 24))]
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    head = put("head", mesh)
    modify(head, "BEVEL", width=0.035, segments=5, limit_method="ANGLE", angle_limit=0.3)
    return baked(head)


def dumbbell(style):
    parts = []
    for side in (-1, 1):
        head = hexagon(0.42, 1.08, 0.50, 0.10)
        head.rotation_euler = (0, 0, 0 if side > 0 else math.pi)
        parts.append(baked(head))
        collar = turned("collar", rounded([(0, 0), (0.21, 0), (0.21, 0.10), (0, 0.10)], 0.03))
        collar.rotation_euler, collar.location = (0, math.pi / 2, 0), (0.34 if side > 0 else -0.44, 0, 0)
        parts.append(baked(collar))
    grip = turned("grip", [(0, -0.5)] + [(0.105 + 0.028 * math.cos(z / 0.42 * math.pi / 2), z) for z in [k / 20 * 0.42 for k in range(-20, 21)]] + [(0, 0.5)])
    grip.rotation_euler = (0, math.pi / 2, 0)
    parts.append(baked(grip))
    return parts, (math.radians(24), math.radians(-14), math.radians(34))


def kettlebell(style):
    ball = [(0, -0.60)] + [(0.40, -0.60)] + [(0.70 * math.cos(a), 0.70 * math.sin(a)) for a in [math.radians(-52 + k * 4) for k in range(35)]] + [(0, 0.70)]
    body = turned("ball", ball)
    body["is_round"] = True
    handle = tube("handle", [((-0.36, 0, 0.42), 0.14), ((-0.44, 0, 0.72), 0.115), ((-0.47, 0, 1.02), 0.105), ((-0.30, 0, 1.24), 0.105),
                             ((0, 0, 1.25), 0.11), ((0.30, 0, 1.24), 0.105), ((0.47, 0, 1.02), 0.105), ((0.44, 0, 0.72), 0.115), ((0.36, 0, 0.42), 0.14)], 0.1)
    return [body, handle], (math.radians(12), math.radians(-6), math.radians(28))


def plate(style):
    """A 45 lb plate: a thick rim, a sunken face, a raised hub and raised letters."""
    half = [(0.115, 0.115), (0.30, 0.115), (0.34, 0.055), (0.76, 0.055), (0.80, 0.115), (0.985, 0.115), (1.0, 0.10)]
    profile = half + [(r, -z) for r, z in reversed(half)]
    disc = turned("plate", rounded(profile, 0.018, 4), 192)
    parts = [disc]
    for text, angle, size in (("45", 90, 0.42), ("LB", 270, 0.34)):
        word = letters(text, size, 0.040)
        word.location = (0, 0.548 * math.sin(math.radians(angle)), 0.066)
        word = baked(word)
        word["is_text"] = True
        parts.append(word)
    return parts, (math.radians(66), math.radians(-12), math.radians(30))


def bean(length, width, depth):
    """One soft weight of the wrist band: a long pill, rounder outside than inside."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=48, radius=1)
    thing = bpy.context.active_object
    for v in thing.data.vertices:
        x, y, z = v.co
        z = math.copysign(abs(z) ** 0.72, z)
        k = 1 - 0.06 * math.cos(40 * math.atan2(z, x)) * max(0, abs(z) - 0.75) * 4 * abs(x)  # soft gathers at the ends
        side = max(0.0, 1 - abs(z) ** 9) ** 0.5
        flat = (x * x + y * y) ** 0.5 or 1
        v.co = (x / flat * width * side * k, math.copysign(abs(y / flat) ** 0.75, y) * depth * side, z * length)
    return thing


def cuff(style):
    """The Pilates band: eight soft weights in a ring on a strap."""
    parts, ring = [], 0.66
    strap = turned("strap", rounded([(ring - 0.05, -0.40), (ring + 0.02, -0.40), (ring + 0.02, 0.40), (ring - 0.05, 0.40)], 0.015))
    for i in range(8):
        a = TAU * (i + 0.5) / 8
        one = bean(0.60, 0.235, 0.135)
        one.rotation_euler, one.location = (0, 0, a - math.pi / 2), (math.cos(a) * (ring + 0.10), math.sin(a) * (ring + 0.10), 0)
        parts.append(baked(one))
    strap["is_strap"] = True
    return parts + [strap], (math.radians(24), math.radians(8), math.radians(14))


# The next eleven are the objects of the pixel stickers. `is_soft` parts are frosted in glass and
# dark rubber in metal. `is_text` parts are symbols, rubbed bright in metal like the 45 on the plate.

def tagged(thing, tag):
    thing[tag] = True
    return thing


def soft(thing):
    return tagged(thing, "is_soft")


def mark(thing):
    return tagged(thing, "is_text")


def placed(thing, place=(0, 0, 0), turn=(0, 0, 0)):
    thing.location, thing.rotation_euler = place, turn
    return baked(thing)


def prism(outline, front, back, edge=0.02):
    """An outline of (x, z) points, from `front` to `back` along y. The camera looks along +y."""
    n, mesh = len(outline), bpy.data.meshes.new("prism")
    vertices = [(x, y, z) for y in (front, back) for x, z in outline]
    faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, n + i, n + (i + 1) % n, (i + 1) % n) for i in range(n)]
    mesh.from_pydata(vertices, [], faces)
    work = bmesh.new()
    work.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(work, faces=work.faces)
    work.to_mesh(mesh)
    work.free()
    thing = put("prism", mesh)
    if edge:
        modify(thing, "BEVEL", width=edge, segments=4, limit_method="ANGLE", angle_limit=0.5)
    return baked(thing)


def slab(x, z, width, height, front, back, corner=0.1, edge=0.02):
    """A rounded rectangle around (x, z)."""
    spots = []
    for sx, sz, start in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for k in range(13):
            a = math.radians(start + k * 7.5)
            spots.append((x + sx * (width / 2 - corner) + corner * math.cos(a), z + sz * (height / 2 - corner) + corner * math.sin(a)))
    return prism(spots, front, back, edge)


BOLT = [(0.10, 0.50), (-0.30, -0.08), (-0.04, -0.08), (-0.12, -0.50), (0.30, 0.10), (0.04, 0.10)]


def shape(points, size, x=0, z=0):
    return [(x + px * size, z + pz * size) for px, pz in points]


def drop():
    """Round below, pointed above."""
    return [(0.40 * math.sin(t) * math.sin(t / 2), 0.5 * math.cos(t)) for t in [TAU * k / 72 for k in range(72)]]


def heart():
    spots = []
    for k in range(64):
        t = TAU * k / 64
        spots.append((16 * math.sin(t) ** 3 / 34, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t) + 2) / 34))
    return spots


def ring(radius, wire, place=(0, 0, 0), turn=(0, 0, 0)):
    return placed(turned("ring", [(radius + wire * math.cos(TAU * k / 24), wire * math.sin(TAU * k / 24)) for k in range(24)]), place, turn)


def band(inner, outer, low, high, edge=0.015):
    return turned("band", rounded([(inner, low), (outer, low), (outer, high), (inner, high)], edge, 4))


def rod(start, end, profile):
    """A `turned` shape from one point to another. Its heights run from 0 to 1."""
    a, b = Vector(start), Vector(end)
    thing = turned("rod", [(r, z * (b - a).length) for r, z in profile])
    return placed(thing, a, (b - a).to_track_quat("Z", "Y").to_euler())


def ridged(radius, low, high, count, depth=0.02):
    """A cap with ridges for the fingers."""
    outline = []
    for k in range(count * 8):
        a = TAU * k / (count * 8)
        r = radius + depth * min(1, max(-1, 2.2 * math.cos(count * a)))
        outline.append((r * math.cos(a), r * math.sin(a)))
    return placed(prism(outline, -high, -low, 0.03), turn=(-math.pi / 2, 0, 0))


def lathe(points, radius=0.05, steps=6):
    return turned("lathe", rounded(points, radius, steps))


def curve(points, count=14):
    """A smooth outline through a few (radius, height) points."""
    spots = [points[0], *points, points[-1]]
    out = []
    for p0, p1, p2, p3 in zip(spots, spots[1:], spots[2:], spots[3:]):
        for k in range(count):
            t = k / count
            out.append(tuple(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3) for a, b, c, d in zip(p0, p1, p2, p3)))
    return out + [points[-1]]


def gym_bag(style):
    side = (0, math.pi / 2, 0)
    parts = [placed(lathe([(0, -0.92), (0.50, -0.92), (0.50, 0.92), (0, 0.92)], 0.09), turn=side)]
    for x in (-0.86, 0.86):
        parts.append(ring(0.495, 0.035, (x, 0, 0), side))
    for x in (-0.42, 0.42):
        parts.append(soft(placed(band(0.44, 0.545, -0.075, 0.075), (x, 0, 0), side)))
    for y in (-0.16, 0.16):
        path = [(-0.42, y * 2.2, 0.40), (-0.42, y * 1.7, 0.62), (-0.38, y, 0.86), (-0.22, y * 0.7, 0.99), (0, y * 0.6, 1.0),
                (0.22, y * 0.7, 0.99), (0.38, y, 0.86), (0.42, y * 1.7, 0.62), (0.42, y * 2.2, 0.40)]
        parts.append(tube("handle", path, 0.052))
    parts.append(soft(rod((-0.19, 0, 0.985), (0.19, 0, 0.985), [(0, 0), (0.15, 0.0), (0.165, 0.08), (0.165, 0.92), (0.15, 1.0), (0, 1)])))
    # The zip lies on the round front, a little above the middle.
    lean = math.radians(-32)
    parts.append(mark(placed(slab(0, 0, 0.52, 0.05, -0.535, -0.46, 0.024, 0.01), turn=(lean, 0, 0))))
    parts.append(mark(placed(slab(-0.22, -0.07, 0.07, 0.17, -0.56, -0.47, 0.03, 0.012), turn=(lean, 0, 0))))
    return parts, (math.radians(20), math.radians(8), math.radians(-34))


def stopwatch(style):
    front = (math.pi / 2, 0, 0)
    parts = [placed(turned("case", rounded([(0, -0.17), (0.74, -0.17), (0.84, -0.06), (0.84, 0.08), (0.76, 0.19), (0.66, 0.19), (0.62, 0.07), (0, 0.07)], 0.05, 6)), turn=front)]
    parts.append(soft(placed(lathe([(0, 0.0), (0.60, 0.0), (0.60, 0.10), (0, 0.10)], 0.015), turn=front)))
    for k in range(12):
        long = 0.13 if k % 3 == 0 else 0.07
        parts.append(mark(placed(slab(0, 0.55 - long / 2, 0.045, long, -0.125, -0.08, 0.02, 0.006), turn=(0, TAU * k / 12, 0))))
    hand = prism([(-0.055, -0.10), (0.055, -0.10), (0.03, 0.40), (-0.03, 0.40)], -0.165, -0.09, 0.012)
    parts += [mark(placed(hand, turn=(0, math.radians(35), 0))), mark(placed(lathe([(0, 0.08), (0.10, 0.08), (0.10, 0.19), (0, 0.19)], 0.025), turn=front))]
    parts.append(placed(lathe([(0, 0.78), (0.11, 0.78), (0.11, 0.97), (0, 0.97)], 0.01)))
    parts.append(soft(ridged(0.19, 0.95, 1.14, 12, 0.014)))
    for turn in (-45, 45):
        parts.append(placed(lathe([(0, 0.78), (0.065, 0.78), (0.065, 0.90), (0.12, 0.90), (0.12, 1.02), (0, 1.02)], 0.02), turn=(0, math.radians(turn), 0)))
    parts.append(ring(0.27, 0.038, (0, 0, 1.17), (math.pi / 2, 0, 0)))
    return parts, (math.radians(10), math.radians(10), math.radians(28))


def grip(start, end, radius, rings):
    """A handle with soft rings."""
    a, b = Vector(start), Vector(end)
    parts = [rod(a, b, [(0, 0), (radius * 0.72, 0), (radius * 0.95, 0.04), (radius, 0.10), (radius * 0.92, 0.5), (radius, 0.90), (radius * 0.95, 0.96), (radius * 0.72, 1), (0, 1)])]
    for t in rings:
        r = radius * 1.10
        parts.append(soft(rod(a + (b - a) * (t - 0.035), a + (b - a) * (t + 0.035), [(0, 0), (r * 0.9, 0), (r, 0.25), (r, 0.75), (r * 0.9, 1), (0, 1)])))
    return parts


def jump_rope(style):
    half = [(-0.56, -0.07, -0.42), (-0.50, -0.07, -0.25), (-0.36, -0.07, -0.04), (0.0, -0.07, 0.16), (0.40, -0.06, 0.38), (0.60, -0.04, 0.72), (0.50, -0.02, 1.04), (0.25, 0, 1.22)]
    path = half + [(0, 0, 1.26)] + [(-x, -y, z) for x, y, z in reversed(half)]
    parts = [tube("rope", path, 0.062)]
    for s in (-1, 1):
        parts += grip((s * 0.55, s * 0.07, -0.34), (s * 0.80, s * 0.07, -1.08), 0.135, (0.10, 0.36, 0.50, 0.64))
    return parts, (math.radians(10), math.radians(6), math.radians(24))


def punching_bag(style):
    parts = [lathe([(0, -1.15), (0.45, -1.15), (0.45, 0.40), (0, 0.40)], 0.10)]
    for z in (-0.92, 0.22):
        parts.append(soft(band(0.40, 0.475, z - 0.075, z + 0.075)))
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        x, y = math.cos(a), math.sin(a)
        parts.append(tube("strap", [(x * 0.42, y * 0.42, 0.20), (x * 0.43, y * 0.43, 0.40), (x * 0.33, y * 0.33, 0.60), (x * 0.14, y * 0.14, 0.80), (x * 0.03, y * 0.03, 0.88)], 0.042))
    parts += [lathe([(0, 0.80), (0.08, 0.80), (0.08, 0.95), (0, 0.95)], 0.02), ring(0.13, 0.035, (0, 0, 1.06), (math.pi / 2, 0, 0))]
    parts.append(mark(prism(shape(BOLT, 0.56, 0, -0.35), -0.50, -0.38, 0.015)))
    return parts, (math.radians(14), math.radians(9), math.radians(20))


def water_bottle(style):
    body = curve([(0.46, -0.98), (0.50, -0.90), (0.50, -0.30), (0.47, -0.10), (0.39, 0.08), (0.42, 0.28), (0.45, 0.42), (0.40, 0.52)])
    parts = [turned("bottle", [(0, -1.02), (0.40, -1.02)] + body + [(0.34, 0.56), (0, 0.56)])]
    parts.append(soft(ridged(0.45, 0.50, 0.70, 22, 0.014)))
    parts.append(turned("lid", [(0, 0.66), (0.40, 0.66)] + curve([(0.40, 0.70), (0.34, 0.80), (0.18, 0.85), (0.13, 0.90)]) + [(0.13, 0.96), (0, 0.96)]))
    parts.append(soft(lathe([(0, 0.92), (0.16, 0.92), (0.19, 1.00), (0.15, 1.13), (0, 1.13)], 0.04)))
    parts.append(mark(prism(shape(drop(), 0.62, 0, -0.46), -0.56, -0.43, 0.02)))
    return parts, (math.radians(14), math.radians(10), math.radians(18))


def supplement_tub(style):
    body = curve([(0.60, -0.80), (0.64, -0.72), (0.64, 0.28), (0.60, 0.40), (0.48, 0.48), (0.46, 0.54)])
    parts = [turned("tub", [(0, -0.84), (0.55, -0.84)] + body + [(0.46, 0.60), (0, 0.60)])]
    parts.append(ridged(0.56, 0.56, 0.86, 28, 0.018))
    parts.append(soft(band(0.58, 0.668, -0.58, 0.16)))
    parts.append(mark(prism(shape(BOLT, 0.58, 0, -0.21), -0.715, -0.60, 0.015)))
    return parts, (math.radians(20), math.radians(10), math.radians(20))


def energy_drink(style):
    body = curve([(0.42, -1.05), (0.46, -0.98), (0.46, -0.20), (0.44, -0.06), (0.31, 0.06), (0.37, 0.24), (0.385, 0.38), (0.34, 0.54), (0.22, 0.66), (0.20, 0.76)])
    parts = [turned("bottle", [(0, -1.09), (0.36, -1.09)] + body + [(0.20, 0.82), (0, 0.82)])]
    parts.append(ridged(0.245, 0.80, 1.02, 16, 0.014))
    parts.append(soft(band(0.40, 0.488, -0.86, -0.24)))
    parts.append(mark(prism(shape(BOLT, 0.50, 0, -0.55), -0.53, -0.41, 0.014)))
    return parts, (math.radians(14), math.radians(11), math.radians(18))


def hand_gripper(style):
    coil = []
    for k in range(91):  # two and a half turns
        a = math.pi - k / 90 * 5 * math.pi
        coil.append((0.29 * math.cos(a), -0.14 + 0.28 * k / 90, 0.72 + 0.29 * math.sin(a)))
    path = [(-0.46, -0.14, -0.25), (-0.40, -0.14, 0.10), (-0.32, -0.14, 0.45)] + coil + [(0.32, 0.14, 0.45), (0.40, 0.14, 0.10), (0.46, 0.14, -0.25)]
    parts = [tube("spring", path, 0.052)]
    for s in (-1, 1):
        parts += grip((s * 0.435, s * 0.14, -0.10), (s * 0.60, s * 0.14, -1.05), 0.165, (0.12, 0.24, 0.76, 0.88))
    return parts, (math.radians(10), math.radians(8), math.radians(30))


def body_scale(style):
    parts = [slab(0, 0, 1.70, 1.70, -0.11, 0.11, 0.22, 0.05)]
    cutter = slab(0, 0.52, 0.66, 0.30, -0.3, -0.05, 0.12, 0.0)
    parts[0] = cut(parts[0], cutter)
    # The mat leaves room for the window.
    mat = cut(slab(0, 0, 1.44, 1.44, -0.135, -0.08, 0.14, 0.014), slab(0, 0.52, 0.78, 0.42, -0.3, 0.1, 0.16, 0.0))
    parts.append(soft(mat))
    parts.append(soft(slab(0, 0.52, 0.62, 0.26, -0.065, -0.03, 0.10, 0.008)))  # behind the needle
    for i in range(7):
        for k in range(7):
            x, z = (i - 3) * 0.19, (k - 3) * 0.19
            if not (abs(x) < 0.46 and z > 0.22):
                parts.append(mark(placed(lathe([(0, 0.10), (0.034, 0.10), (0.034, 0.158), (0, 0.158)], 0.014, 4), (x, 0, z), (math.pi / 2, 0, 0))))
    for k in range(-2, 3):
        parts.append(mark(slab(k * 0.115, 0.60, 0.028, 0.08, -0.085, -0.03, 0.012, 0.004)))
    parts.append(mark(placed(prism([(-0.03, -0.14), (0.03, -0.14), (0.012, 0.12), (-0.012, 0.12)], -0.105, -0.03, 0.006), (0.04, 0, 0.53), (0, math.radians(14), 0))))
    return parts, (math.radians(8), math.radians(14), math.radians(24))


def phone(style):
    parts = [slab(0, 0, 1.02, 2.04, -0.10, 0.10, 0.20, 0.045)]
    screen = cut(slab(0, 0, 0.88, 1.90, -0.118, -0.07, 0.14, 0.012), slab(0, 0.93, 0.36, 0.20, -0.3, 0.1, 0.06, 0.0))
    parts.append(soft(screen))
    parts.append(mark(prism(shape(heart(), 0.66, 0, 0.10), -0.19, -0.10, 0.03)))
    beat = [(-0.40, 0.08), (-0.17, 0.08), (-0.11, 0.20), (-0.02, -0.07), (0.07, 0.25), (0.13, 0.08), (0.40, 0.08)]
    for (x0, z0), (x1, z1) in zip(beat, beat[1:]):
        parts.append(soft(rod((x0, -0.195, z0), (x1, -0.195, z1), [(0, -0.05), (0.022, 0), (0.022, 1), (0, 1.05)])))
    for k, width in enumerate((0.56, 0.38)):
        parts.append(mark(slab(0, -0.50 - k * 0.14, width, 0.06, -0.145, -0.10, 0.028, 0.008)))
    for z in (0.50, 0.24):
        parts.append(slab(0.515, z, 0.05, 0.20, -0.035, 0.035, 0.02, 0.01))
    return parts, (math.radians(6), math.radians(12), math.radians(30))


def calendar(style):
    parts = [slab(0, -0.08, 1.60, 1.50, -0.13, 0.13, 0.14, 0.04), slab(0, 0.52, 1.66, 0.42, -0.175, 0.16, 0.13, 0.035)]
    for x in (-0.42, 0.42):
        parts.append(ring(0.16, 0.045, (x, 0, 0.76), (0, math.pi / 2, 0)))
    for row in range(3):
        for column in range(4):
            x, z = (column - 1.5) * 0.345, 0.11 - row * 0.315
            cell = slab(x, z, 0.245, 0.225, -0.165, -0.10, 0.05, 0.014)
            parts.append(mark(cell) if (row, column) in ((0, 1), (0, 3), (1, 0), (1, 2)) else soft(cell))
    # A small one of our own dumbbells in the corner.
    lean = Euler((0.3, math.radians(-24), math.radians(18))).to_matrix().to_4x4()
    for part in dumbbell(style)[0]:
        for v in part.data.vertices:
            v.co = lean @ (v.co * 0.44) + Vector((0.60, -0.42, -0.72))
        parts.append(part)
    return parts, (math.radians(8), math.radians(10), math.radians(26))


OBJECTS = {"dumbbell": dumbbell, "kettlebell": kettlebell, "plate": plate, "ankle-weight": cuff, "gym-bag": gym_bag, "stopwatch": stopwatch, "jump-rope": jump_rope,
           "punching-bag": punching_bag, "water-bottle": water_bottle, "supplement-tub": supplement_tub, "energy-drink": energy_drink, "hand-gripper": hand_gripper,
           "body-scale": body_scale, "phone": phone, "calendar": calendar}
# The glass of these needs more smoothing than a shape with straight edges, and less than the kettlebell.
SMOOTH = {"gym-bag": 24, "jump-rope": 20, "punching-bag": 24, "water-bottle": 30, "supplement-tub": 14, "energy-drink": 24, "stopwatch": 14, "hand-gripper": 16}


# --------------------------------------------------------------- materials

def material(name):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")

    def node(kind, **settings):
        n = nodes.new(kind)
        for key, value in settings.items():
            if key.startswith("in_"):
                n.inputs[key[3:].replace("_", " ")].default_value = value
            else:
                setattr(n, key, value)
        return n
    return m, node, links, out


def glass(roughness=0.015, tint=(0.99, 0.91, 0.98)):
    """Grey lilac glass with a thin film, so it flashes pink, blue and amber like a soap bubble."""
    m, node, links, out = material("glass")
    shader = node("ShaderNodeBsdfPrincipled", in_Roughness=roughness, in_IOR=1.45)
    shader.inputs["Base Color"].default_value = (*tint, 1)
    shader.inputs["Transmission Weight"].default_value = 1
    # A faint glow of its own, so trapped light never turns black.
    shader.inputs["Emission Color"].default_value, shader.inputs["Emission Strength"].default_value = (0.62, 0.32, 0.66, 1), 0.04
    shader.inputs["Thin Film IOR"].default_value = 1.9
    noise = node("ShaderNodeTexNoise", in_Scale=0.6, in_Detail=0.0)
    film = node("ShaderNodeMapRange")
    film.inputs["To Min"].default_value, film.inputs["To Max"].default_value = 280, 600
    where = node("ShaderNodeTexCoord")
    links.new(where.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], film.inputs["Value"])
    # Only where light comes in. From the inside, Blender's film turns trapped light dark green.
    side, keep = node("ShaderNodeNewGeometry"), node("ShaderNodeMix", data_type="FLOAT", in_B=0.0)
    links.new(side.outputs["Backfacing"], keep.inputs["Factor"])
    links.new(film.outputs["Result"], keep.inputs["A"])
    links.new(keep.outputs["Result"], shader.inputs["Thin Film Thickness"])
    links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    fog = node("ShaderNodeVolumeAbsorption", in_Density=0.34)
    fog.inputs["Color"].default_value = (0.82, 0.53, 0.86, 1)
    links.new(fog.outputs["Volume"], out.inputs["Volume"])
    return m


def ore(polished=False):
    """Carbon grey ore, like pyrite without the gold: crumpled facets that glint, bright broken edges, dark pits."""
    m, node, links, out = material("ore")
    where = node("ShaderNodeTexCoord")

    def noise(scale, detail, roughness, distortion=0.0, stretch=None):
        n = node("ShaderNodeTexNoise", in_Scale=scale, in_Detail=detail, in_Roughness=roughness, in_Distortion=distortion)
        source = where.outputs["Object"]
        if stretch:
            squeeze = node("ShaderNodeMapping")
            squeeze.inputs["Scale"].default_value, squeeze.inputs["Rotation"].default_value = stretch, (0.5, 0.7, 0.3)
            links.new(source, squeeze.inputs["Vector"])
            source = squeeze.outputs["Vector"]
        links.new(source, n.inputs["Vector"])
        return n.outputs["Fac"]

    def spread(source, low, high, to_low=0.0, to_high=1.0):
        n = node("ShaderNodeMapRange")
        for key, value in (("From Min", low), ("From Max", high), ("To Min", to_low), ("To Max", to_high)):
            n.inputs[key].default_value = value
        links.new(source, n.inputs["Value"])
        return n.outputs["Result"]

    def total(kind, a, b):
        n = node("ShaderNodeMath", operation=kind)
        for k, v in enumerate((a, b)):
            if isinstance(v, float):
                n.inputs[k].default_value = v
            else:
                links.new(v, n.inputs[k])
        return n.outputs[0]

    crumple = noise(5.5, 12.0, 0.66, 0.35)
    streaks = noise(7.0, 8.0, 0.7, 0.0, (1.0, 1.0, 7.0))
    specks = noise(24.0, 5.0, 0.75)
    rocky = spread(noise(1.3, 3.0, 0.5), 0.44, 0.62)  # where the surface is broken, and where it is flat
    facets = node("ShaderNodeTexVoronoi", in_Scale=9.0, in_Detail=2.0, in_Roughness=0.55)
    links.new(where.outputs["Object"], facets.inputs["Vector"])

    shape = node("ShaderNodeNewGeometry")
    edges = spread(shape.outputs["Pointiness"], 0.52, 0.60)
    pits = spread(specks, 0.33, 0.43)
    tone = total("MULTIPLY", spread(crumple, 0.30, 0.68, 0.10, 0.34), spread(pits, 0, 1, 0.18, 1.0))
    tone = total("ADD", tone, total("MULTIPLY", edges, 0.45))
    color = node("ShaderNodeCombineColor")
    links.new(tone, color.inputs["Red"])
    links.new(tone, color.inputs["Green"])
    links.new(total("MULTIPLY", tone, 1.07), color.inputs["Blue"])
    shader = node("ShaderNodeBsdfPrincipled", in_Metallic=1.0)
    links.new(color.outputs["Color"], shader.inputs["Base Color"])
    links.new(spread(crumple, 0.35, 0.65, 0.30, 0.11), shader.inputs["Roughness"])

    normal = None
    for height, strength, distance in ((facets.outputs["Distance"], total("MULTIPLY", rocky, 0.8), 0.05), (crumple, total("ADD", total("MULTIPLY", rocky, 0.55), 0.42), 0.055),
                                       (streaks, 0.22, 0.02), (specks, 0.30, 0.012)):
        bump = node("ShaderNodeBump")
        bump.inputs["Distance"].default_value = distance
        if isinstance(strength, float):
            bump.inputs["Strength"].default_value = strength
        else:
            links.new(strength, bump.inputs["Strength"])
        links.new(height, bump.inputs["Height"])
        if normal:
            links.new(normal, bump.inputs["Normal"])
        normal = bump.outputs["Normal"]
    if polished:  # letters, rubbed bright by years of hands
        shader = node("ShaderNodeBsdfPrincipled", in_Metallic=1.0, in_Roughness=0.2)
        links.new(spread(crumple, 0.3, 0.7, 0.62, 0.92), shader.inputs["Base Color"])
        bump = node("ShaderNodeBump", in_Strength=0.18, in_Distance=0.02)
        links.new(crumple, bump.inputs["Height"])
        normal = bump.outputs["Normal"]
    links.new(normal, shader.inputs["Normal"])
    links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    return m


def plain(name, color, metallic, roughness):
    m, node, links, out = material(name)
    shader = node("ShaderNodeBsdfPrincipled", in_Metallic=metallic, in_Roughness=roughness)
    shader.inputs["Base Color"].default_value = (*color, 1)
    links.new(shader.outputs["BSDF"], out.inputs["Surface"])
    return m


def roughen(thing, voxel, amount):
    """Real dents in the outline, not only in the shading."""
    modify(thing, "REMESH", mode="VOXEL", voxel_size=voxel, use_smooth_shade=True)
    for size, strength in ((0.34, amount), (0.07, amount * 0.45)):
        texture = bpy.data.textures.new("dents", "CLOUDS")
        texture.noise_scale, texture.noise_depth = size, 4
        modify(thing, "DISPLACE", texture=texture, strength=strength, mid_level=0.5, texture_coords="LOCAL")
    return baked(thing)


# ------------------------------------------------------------------ studio

def panel(place, size, power, color=(1, 1, 1), target=(0, 0, 0), through=True):
    light = bpy.data.lights.new("panel", "AREA")
    light.shape, light.size, light.size_y, light.energy, light.color = "RECTANGLE", *size, power, color
    lamp = put("panel", light)
    lamp.location = place
    lamp.visible_transmission = through  # its back is black, which would show in glass
    lamp.rotation_euler = (Vector(target) - Vector(place)).to_track_quat("-Z", "Y").to_euler()


def studio(style):
    world = bpy.context.scene.world or bpy.data.worlds.new("world")
    bpy.context.scene.world = world
    world.use_nodes = True
    nodes, links = world.node_tree.nodes, world.node_tree.links
    nodes.clear()
    out, back = nodes.new("ShaderNodeOutputWorld"), nodes.new("ShaderNodeBackground")
    links.new(back.outputs[0], out.inputs[0])
    if style == "glass":
        # Soft bands of color all around, for the glass to bend.
        scale, distortion, detail, strength = 1.25, 0.8, 0.0, 0.95
        colors = [(0.0, (0.05, 0.03, 0.09)), (0.13, (0.22, 0.15, 0.32)), (0.25, (0.56, 0.42, 0.62)), (0.33, (0.35, 0.66, 0.95)), (0.38, (0.62, 0.58, 0.72)),
                  (0.49, (0.96, 0.93, 0.98)), (0.57, (0.93, 0.55, 0.78)), (0.64, (0.58, 0.44, 0.62)), (0.73, (0.98, 0.62, 0.42)), (0.77, (0.66, 0.52, 0.86)),
                  (0.88, (0.30, 0.20, 0.44)), (1.0, (0.07, 0.04, 0.12))]
        panel((-3.5, -3.0, 4.0), (1.4, 3.5), 300, through=False)
        panel((4.0, -1.0, 2.0), (0.7, 4.0), 240, (0.85, 0.90, 1), through=False)
        panel((0, 4.0, 1.0), (4.0, 1.0), 160, (1, 0.80, 0.92), through=False)
    else:
        # Metal looks like metal when bright streaks sit next to darkness.
        scale, distortion, detail, strength = 1.5, 0.6, 0.0, 1.0
        colors = [(0.0, (0.01, 0.01, 0.012)), (0.40, (0.05, 0.052, 0.058)), (0.62, (0.14, 0.145, 0.16)), (0.80, (0.70, 0.73, 0.77)), (1.0, (0.20, 0.21, 0.23))]
        panel((-3.6, -1.9, 4.2), (1.3, 2.4), 420, (1, 0.99, 0.97))
        panel((4.2, -1.0, 1.4), (0.7, 5.0), 230, (0.88, 0.93, 1))
        panel((0.4, -5.0, -2.4), (4.0, 0.7), 75, (0.92, 0.95, 1))
        panel((-1.5, 4.5, 2.5), (4.0, 1.0), 260, (0.9, 0.95, 1))
    where, turn = nodes.new("ShaderNodeTexCoord"), nodes.new("ShaderNodeMapping")
    turn.inputs["Rotation"].default_value = (0.5, 0.9, 0.2)
    clouds, contrast, ramp = nodes.new("ShaderNodeTexNoise"), nodes.new("ShaderNodeMapRange"), nodes.new("ShaderNodeValToRGB")
    clouds.inputs["Scale"].default_value, clouds.inputs["Distortion"].default_value, clouds.inputs["Detail"].default_value = scale, distortion, detail
    stops = ramp.color_ramp.elements
    stops[0].position, stops[0].color = colors[0][0], (*colors[0][1], 1)
    stops[1].position, stops[1].color = colors[-1][0], (*colors[-1][1], 1)
    for place, color in colors[1:-1]:
        stops.new(place).color = (*color, 1)
    links.new(where.outputs["Generated"], turn.inputs["Vector"])
    links.new(turn.outputs["Vector"], clouds.inputs["Vector"])
    contrast.inputs["From Min"].default_value, contrast.inputs["From Max"].default_value = 0.28, 0.72
    links.new(clouds.outputs["Fac"], contrast.inputs["Value"])
    links.new(contrast.outputs["Result"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], back.inputs["Color"])
    back.inputs["Strength"].default_value = strength


def camera(things, scene, fill=0.93):
    """Frames the object: a long lens, square, the same margin on every sticker."""
    lens = bpy.data.cameras.new("camera")
    lens.lens = 85
    eye = put("camera", lens)
    scene.camera = eye
    direction = Vector((0, -1, 0.16)).normalized()
    eye.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    basis = eye.rotation_euler.to_matrix()
    right, up = basis @ Vector((1, 0, 0)), basis @ Vector((0, 1, 0))
    corners = [v.co for t in things for v in t.data.vertices]
    middle, distance = Vector(), 9.0
    for _ in range(8):
        spots = []
        for p in corners[:: max(1, len(corners) // 20000)]:
            d = p - (middle + direction * distance)
            depth = -(d @ direction)
            spots.append((d @ right / depth, d @ up / depth))
        xs, ys = [s[0] for s in spots], [s[1] for s in spots]
        middle += right * (max(xs) + min(xs)) / 2 * distance + up * (max(ys) + min(ys)) / 2 * distance
        half = max(max(xs) - min(xs), max(ys) - min(ys)) / 2
        distance *= half / (18 / 85 * fill)
    eye.location = middle + direction * distance


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    return scene


def dress_mixed(parts, style, smooth):
    """For objects with soft parts and symbols: the body is one piece, and the others stay apart. Symbols in glass are a deeper violet."""
    gentle, marks = [p for p in parts if p.get("is_soft")], [p for p in parts if p.get("is_text")]
    body = merged([p for p in parts if not p.get("is_soft") and not p.get("is_text")], 0.0075, smooth if style == "glass" else 3)
    if style == "ore":
        body = roughen(body, 0.006, 0.007)
    for things, surface in (([body], glass() if style == "glass" else ore()), (gentle, glass(0.32) if style == "glass" else plain("rubber", (0.050, 0.050, 0.056), 0.0, 0.6)),
                            (marks, glass(0.05, (0.42, 0.16, 0.66)) if style == "glass" else ore(polished=True))):
        for t in things:
            t.data.materials.clear()
            t.data.materials.append(surface)
    return [body] + gentle + marks


def dress(parts, style):
    """Gives the parts their final surface."""
    strap = [p for p in parts if p.get("is_strap")]
    solid = [p for p in parts if not p.get("is_strap")]
    if style == "glass":
        # Glass shows every ripple on a round body, and one with straight edges has to keep them.
        smooth = 120 if solid[0].get("is_round") else 3
        whole = merged(solid, 0.0075, smooth) if not strap else None
        things = [whole] if whole else solid
        for t in things:
            t.data.materials.clear()
            t.data.materials.append(glass())
        for s in strap:
            s.data.materials.append(glass(0.32))
        return things + strap
    surface = ore()
    # The edges stay straight, with small chips. The surface itself is only in the shading.
    text = [p for p in solid if p.get("is_text")]
    solid = [p for p in solid if not p.get("is_text")]
    things = [roughen(merged(solid, 0.0075), 0.006, 0.007)] if not strap else [roughen(p, 0.0075, 0.007) for p in solid]
    for t in things:
        t.data.materials.clear()
        t.data.materials.append(surface)
    for t in text:
        t.data.materials.clear()
        t.data.materials.append(ore(polished=True))
    things += text
    for s in strap:
        s.data.materials.append(plain("strap", (0.050, 0.050, 0.056), 0.0, 0.6))
    return things + strap


def render(name, style, out, size, samples):
    random.seed(7)
    scene = reset()
    parts, turn = OBJECTS[name](style)
    mixed = any(p.get("is_soft") for p in parts)
    things = dress_mixed(parts, style, SMOOTH.get(name, 3)) if mixed else dress(parts, style)
    spin = Euler(turn).to_matrix().to_4x4()
    for t in things:
        t.data.transform(spin)
        t.data.polygons.foreach_set("use_smooth", [True] * len(t.data.polygons))
        if mixed and t is not things[0]:
            t.data.set_sharp_from_angle(angle=math.radians(25))  # flat faces stay flat beside their round edges
    studio(style)
    camera(things, scene)
    cycles = scene.cycles
    cycles.samples, cycles.use_denoising, cycles.max_bounces, cycles.transmission_bounces = samples, True, 40, 36
    cycles.caustics_refractive = cycles.caustics_reflective = style == "glass"
    # The glass shows the studio it bends. `see_through` then makes it a little see-through.
    cycles.film_transparent_glass = False
    cycles.sample_clamp_indirect = 8
    settings = bpy.context.preferences.addons["cycles"].preferences
    settings.compute_device_type = "METAL"
    settings.get_devices()
    for device in settings.devices:
        device.use = device.type == "METAL"
    cycles.device = "GPU"
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.image_settings.file_format, scene.render.image_settings.color_mode = "PNG", "RGBA"
    scene.view_settings.view_transform, scene.view_settings.look = "AgX", "AgX - Medium High Contrast" if style == "glass" else "AgX - High Contrast"
    scene.render.filepath = str(Path(out) / f"{style}-{name}.png")
    bpy.ops.render.render(write_still=True)
    if style == "glass":
        see_through(scene.render.filepath, 0.96)


def see_through(file, alpha):
    picture = bpy.data.images.load(file)
    picture.alpha_mode = "STRAIGHT"
    pixels = np.empty(len(picture.pixels), dtype=np.float32)
    picture.pixels.foreach_get(pixels)
    pixels[3::4] *= alpha
    picture.pixels.foreach_set(pixels)
    picture.file_format = "PNG"
    picture.save()


# --------------------------------------------------------------- dot clouds
# Rows of dots along each surface, as (place, direction away from the surface, is it an accent).

GAP = 0.042


def steps(a, b, gap=GAP):
    count = max(1, round(abs(b - a) / gap))
    return [a + (b - a) * i / count for i in range(count + 1)]


def spun_dots(profile, gap=GAP):
    """Rings of dots on a shape made by `turned`."""
    dots = []
    for (r0, z0), (r1, z1) in zip(profile, profile[1:]):
        long = math.hypot(r1 - r0, z1 - z0)
        if long < gap * 0.4:
            continue
        for t in steps(0, 1, gap / long)[:-1]:
            r, z = r0 + (r1 - r0) * t, z0 + (z1 - z0) * t
            count = max(1, round(TAU * r / gap))
            for i in range(count):
                a = TAU * i / count
                dots.append((Vector((r * math.cos(a), r * math.sin(a), z)), Vector(((z1 - z0) * math.cos(a), (z1 - z0) * math.sin(a), r0 - r1)).normalized(), False))
    return dots


def moved(dots, place=(0, 0, 0), turn=(0, 0, 0)):
    spin = Euler(turn).to_matrix()
    return [(spin @ p + Vector(place), spin @ n, accent) for p, n, accent in dots]


def dumbbell_dots():
    dots, inner = [], 0.50 * math.cos(math.pi / 6)
    half = 0.50 / 2
    for end in (-1, 1):
        for side in range(6):
            a = TAU * side / 6
            out, across = Vector((0, math.cos(a), math.sin(a))), Vector((0, -math.sin(a), math.cos(a)))
            for x in steps(0.46, 1.04):
                dots += [(out * inner + across * v + Vector((x * end, 0, 0)), out, False) for v in steps(-half + 0.02, half - 0.02)]
        for x, way in ((1.08, end), (0.42, -end)):
            for y in steps(-inner, inner):
                for z in steps(-0.5, 0.5):
                    if all(y * math.cos(TAU * k / 6) + z * math.sin(TAU * k / 6) < inner - 0.05 for k in range(6)):
                        dots.append((Vector((x * end, y, z)), Vector((way, 0, 0)), False))
    grip = spun_dots([(0.105 + 0.028 * math.cos(z / 0.42 * math.pi / 2), z) for z in steps(-0.40, 0.40)])
    dots += moved(grip, turn=(0, math.pi / 2, 0))
    for end in (-1, 1):  # the collars between the grip and the heads
        ring = [(p, n if p.xy.length > 0.2 else Vector((0, 0, -end)), a) for p, n, a in spun_dots([(0.135, 0), (0.21, 0), (0.21, 0.08)] if end > 0 else [(0.21, -0.08), (0.21, 0), (0.135, 0)])]
        dots += moved(ring, (0.34 * end, 0, 0), (0, math.pi / 2, 0))
    return dots


def kettlebell_dots():
    ball = spun_dots([(0.02, -0.60), (0.40, -0.60)] + [(0.70 * math.cos(a), 0.70 * math.sin(a)) for a in [math.radians(-58 + k * 3.45) for k in range(42)]])
    path = [Vector((0.40 * math.cos(a) * (1 + 0.16 * math.sin(a) ** 2), 0, 0.42 + 0.83 * max(0, math.sin(a)) ** 0.62)) for a in [math.pi * k / 200 for k in range(201)]]
    dots, gone = [], GAP
    for before, here in zip(path, path[1:]):
        gone += (here - before).length
        if gone < GAP:
            continue
        gone = 0
        along = (here - before).normalized()
        side = Vector((0, 1, 0))
        up = along.cross(side)
        dots += [(here + (side * math.cos(b) + up * math.sin(b)) * 0.107, side * math.cos(b) + up * math.sin(b), False) for b in [TAU * k / 16 for k in range(16)]]
    return ball + [d for d in dots if d[0].length > 0.70]


def plate_dots():
    half, gap = [(0.13, 0.115), (0.30, 0.115), (0.34, 0.055), (0.76, 0.055), (0.80, 0.115), (0.985, 0.115)], 0.036
    dots = spun_dots([(0.115, -0.10), (0.115, 0.10)], gap) + spun_dots([(1.0, 0.10), (1.0, -0.14)], gap)
    dots = [(p, (Vector((p.x, p.y, 0)) * (-1 if p.xy.length < 0.5 else 1)).normalized(), a) for p, _, a in dots]
    face = [(p, n if n.z > 0 else -n, a) for p, n, a in spun_dots(half, gap)]
    return dots + face + moved(face, turn=(math.pi, 0, 0))


def cuff_dots():
    def side(z):
        return max(0.0, 1 - abs(z) ** 9) ** 0.5

    # Rows at even steps along the outline, from end to end.
    line = [z / 2000 for z in range(-2000, 2001)]
    rows, gone = [], GAP
    for z0, z1 in zip(line, line[1:]):
        gone += math.hypot((z1 - z0) * 0.60, (side(z1) - side(z0)) * 0.20)
        if gone >= GAP * 0.94:
            rows.append(z1)
            gone = 0
    dots = []
    for i in range(8):
        a, one = TAU * (i + 0.5) / 8, []
        for z in rows:
            wide = side(z)
            ring = [Vector((math.cos(b) * 0.235 * wide, math.copysign(abs(math.sin(b)) ** 0.75, math.sin(b)) * 0.135 * wide, z * 0.60)) for b in [TAU * k / 400 for k in range(401)]]
            length = sum((q - p).length for p, q in zip(ring, ring[1:]))
            count = max(1, round(length / GAP))
            gone, k = 0, 0
            for p, q in zip(ring, ring[1:]):
                gone += (q - p).length
                if gone >= length * k / count and k < count:
                    k += 1
                    n = Vector((q.x / 0.235 ** 2, q.y / 0.135 ** 2, 14 * math.copysign(abs(z) ** 9, z)))
                    one.append((q, n.normalized(), False))
        dots += moved(one, (math.cos(a) * 0.76, math.sin(a) * 0.76, 0), (0, 0, a - math.pi / 2))
    strap = [(r, z) for r, z in [(0.61, -0.40), (0.61, 0.40)]]
    inside = [(p, -n, a) for p, n, a in spun_dots(strap)]
    return dots + inside + spun_dots([(0.68, -0.40), (0.68, 0.40)])


DOTS = {"dumbbell": dumbbell_dots, "kettlebell": kettlebell_dots, "plate": plate_dots, "ankle-weight": cuff_dots}


def letter_dots(gap=0.0235):
    """The raised 45 and LB, as finer dots in the accent color."""
    dots = []
    for text, angle, size in (("45", 90, 0.44), ("LB", 270, 0.36)):
        word = letters(text, size, 0.0)
        shape = BVHTree.FromObject(word, bpy.context.evaluated_depsgraph_get())
        for x in steps(-0.41, 0.41, gap):
            for y in steps(-0.26, 0.26, gap):
                if shape.ray_cast(Vector((x, y, 1)), Vector((0, 0, -1)))[0]:
                    dots.append((Vector((x, y + 0.545 * math.sin(math.radians(angle)), 0.089)), Vector((0, 0, 1)), True))
        bpy.data.objects.remove(word)
    return dots


def dot_cloud(name, out):
    """Writes the dots that the camera sees, for dots.py to draw: x and y from 0 to 1, light, accent."""
    scene = reset()
    parts, turn = OBJECTS[name]("dots")
    spin = Euler(turn).to_matrix()
    dots = DOTS[name]() + (letter_dots() if name == "plate" else [])
    if name == "plate":  # the letters take the place of the dots under them
        marks = [p for p, _, accent in dots if accent]
        near = KDTree(len(marks))
        for i, p in enumerate(marks):
            near.insert(p, i)
        near.balance()
        dots = [d for d in dots if d[2] or d[0].z < 0 or near.find(Vector((d[0].x, d[0].y, 0.089)))[2] > 0.06]
    for t in parts:
        t.data.transform(spin.to_4x4())
    bpy.context.view_layer.update()
    camera(parts, scene)
    eye = scene.camera
    bpy.context.view_layer.update()
    into = eye.matrix_world.inverted()
    trees = [BVHTree.FromObject(t, bpy.context.evaluated_depsgraph_get()) for t in parts]
    seen = []
    for place, normal, accent in dots:
        p, n = spin @ place, (spin @ normal).normalized()
        to = eye.location - p
        far = to.length
        to.normalize()
        facing = n @ to
        if facing < 0.04 or any((hit := tree.ray_cast(p + n * 0.045 + to * 0.02, to))[0] is not None for tree in trees):
            continue
        q = into @ p
        seen.append((0.5 + q.x / -q.z * 85 / 36, 0.5 - q.y / -q.z * 85 / 36, facing, far, accent))
    near, back = min(s[3] for s in seen), max(s[3] for s in seen)
    data = [[round(x, 5), round(y, 5), round(0.55 * facing + 0.45 * (back - far) / (back - near), 3), int(accent)] for x, y, facing, far, accent in seen]
    (Path(out) / f"dots-{name}.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")


def main():
    words = argparse.ArgumentParser()
    words.add_argument("out")
    words.add_argument("objects", nargs="*", default=list(OBJECTS))
    words.add_argument("--style", choices=("glass", "ore", "dots"), action="append")
    words.add_argument("--size", type=int, default=900)
    words.add_argument("--samples", type=int, default=160)
    a = words.parse_args(sys.argv[sys.argv.index("--") + 1:])
    for style in a.style or ("glass", "ore", "dots"):
        for name in a.objects or (DOTS if style == "dots" else OBJECTS):
            if style == "dots":
                dot_cloud(name, a.out)
            else:
                render(name, style, a.out, a.size, a.samples)


main()
