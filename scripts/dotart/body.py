"""FLEX's dot-art body in 3D, so it can take any pose and be seen from any side.

The body is 1 unit tall and stands on y = 0. x is the body's left, y is up and
z is the way it faces. Its size and proportions follow BodyMap.swift. Every
shape is FLEX's own.
"""
import numpy as np

UPPER_ARM, FOREARM, THIGH, SHIN = 0.165, 0.138, 0.228, 0.215


def vec(*v):
    return np.array(v, float)


def unit(v):
    return v / (np.linalg.norm(v) + 1e-12)


def turn(yaw=0, pitch=0, roll=0):
    """Degrees. Positive yaw turns to the body's left, pitch leans forward, roll raises the left side."""
    y, p, r = np.radians([yaw, pitch, roll])
    ry = np.array([[np.cos(y), 0, np.sin(y)], [0, 1, 0], [-np.sin(y), 0, np.cos(y)]])
    rx = np.array([[1, 0, 0], [0, np.cos(p), -np.sin(p)], [0, np.sin(p), np.cos(p)]])
    rz = np.array([[np.cos(r), -np.sin(r), 0], [np.sin(r), np.cos(r), 0], [0, 0, 1]])
    return ry @ rx @ rz


def bend(root, target, upper, lower, pole):
    """Where the elbow or knee goes, and the point the hand or foot really reaches."""
    line = target - root
    reach = np.clip(np.linalg.norm(line), abs(upper - lower) + 0.004, upper + lower - 0.001)
    along = unit(line)
    side = unit(pole - along * (pole @ along))
    a = (upper**2 - lower**2 + reach**2) / (2 * reach)
    return root + along * a + side * np.sqrt(max(upper**2 - a**2, 0)), root + along * reach, side


def frame(along, front):
    """Columns: outward, along, front."""
    along = unit(along)
    front = unit(front - along * (front @ along))
    return np.column_stack([np.cross(along, front), along, front])


# How a muscle divides into parts. Each takes points inside its oval, from -1 to 1 on the oval's own axes.

def by(axis, *steps):
    """by("y", "low", 0, "high"): the first part up to the first line, and so on."""
    names, lines = steps[::2], steps[1::2]
    column = "xyz".index(axis.strip("-"))
    sign = -1 if axis[0] == "-" else 1
    return lambda q: [names[int(np.searchsorted(lines, sign * v))] for v in q[:, column]]


def outward(side):
    """The axis that points away from the body's middle, on the left (1) or right (-1)."""
    return "x" if side > 0 else "-x"


class Body:
    """The posed shapes: `skin` for the outline and `muscles` with their names."""

    def __init__(self, pose):
        self.skin, self.muscles, self.parts = [], [], []
        p = pose
        pelvis = vec(*p["pelvis"])
        hips = turn(*p.get("hips", (0, 0, 0)))
        ribs = turn(*p.get("ribs", (0, 0, 0)))
        look = turn(*p.get("head", p.get("ribs", (0, 0, 0))))
        waist = pelvis + hips @ vec(0, 0.085, 0)
        chest = waist + ribs @ vec(0, 0.112, 0)
        middle = frame(chest - pelvis, hips[:, 2] + ribs[:, 2])
        neck = chest + ribs @ vec(0, 0.128, -0.006)
        head = neck + look @ vec(0, 0.104, 0.012)
        self.chest, self.ribs, self.head, self.look = chest, ribs, head, look

        self.oval(None, head, look, (0.041, 0.057, 0.048))
        self.cone(None, neck - ribs @ vec(0, 0.02, 0), head - look @ vec(0, 0.03, 0.01), 0.029, 0.026)
        self.oval(None, chest, ribs, (0.096, 0.125, 0.058))
        self.oval(None, chest + ribs @ vec(0, 0.075, -0.004), ribs, (0.110, 0.045, 0.042))
        self.oval(None, waist, middle, (0.074, 0.100, 0.049))
        self.oval(None, pelvis, hips, (0.088, 0.066, 0.056))

        for s, name in ((1, "left"), (-1, "right")):
            on = lambda origin, axes, x, y, z: origin + axes @ vec(s * x, y, z)
            # Torso
            self.oval("chest", on(chest, ribs, 0.043, 0.054, 0.034), ribs @ turn(0, 0, s * 10), (0.047, 0.036, 0.032),
                      by("y", "lowerChest", 0.2, "upperChest"))
            self.oval("lats", on(chest, ribs, 0.058, -0.016, -0.038), ribs @ turn(0, 0, s * 14), (0.034, 0.076, 0.028))
            self.oval("middleBack", on(chest, ribs, 0.024, 0.014, -0.044), ribs, (0.027, 0.045, 0.022))
            self.oval("traps", on(chest, ribs, 0.024, 0.088, -0.034), ribs @ turn(0, 0, s * -20), (0.042, 0.042, 0.022),
                      by("y", "lowerTraps", 0.1, "upperTraps"))
            self.oval("rotatorCuff", on(chest, ribs, 0.074, 0.056, -0.036), ribs, (0.022, 0.022, 0.018))
            self.oval("serratus", on(chest, ribs, 0.078, -0.022, 0.012), ribs @ turn(0, 0, s * 20), (0.012, 0.030, 0.026))
            self.cone("traps", on(neck, ribs, 0.022, 0.030, -0.010), on(chest, ribs, 0.082, 0.108, -0.010), 0.013, 0.013, "upperTraps")
            self.cone("neck", on(neck, ribs, 0.012, 0.000, 0.010), on(neck, look, 0.018, 0.050, 0.004), 0.013, 0.012)
            self.oval("abdominals", on(waist, middle, 0.018, 0.024, 0.036), middle, (0.022, 0.082, 0.018),
                      by("y", "lowerAbs", -0.05, "upperAbs"))
            self.oval("abdominals", on(waist, middle, 0.070, 0.002, 0.000), middle, (0.010, 0.046, 0.034), "obliques")
            self.oval("lowerBack", on(waist, middle, 0.018, -0.002, -0.034), middle, (0.023, 0.054, 0.020))
            self.oval("glutes", on(pelvis, hips, 0.044, -0.018, -0.036), hips, (0.043, 0.046, 0.036),
                      by("y", "lowerGlutes", 0.25, "upperGlutes"))
            self.oval("hipFlexors", on(pelvis, hips, 0.050, 0.004, 0.036), hips @ turn(0, 0, s * -35), (0.017, 0.038, 0.022))
            self.oval("abductors", on(pelvis, hips, 0.078, 0.000, 0.004), hips, (0.018, 0.042, 0.028))

            # Arm
            shoulder = on(chest, ribs, 0.112, 0.092, -0.004)
            arm = p[name + "Hand"]
            goal = vec(*arm["at"])
            if arm.get("of") == "ribs":
                goal = chest + ribs @ goal
            elbow, wrist, back = bend(shoulder, goal, UPPER_ARM, FOREARM, vec(*arm["elbow"]))
            upper = frame(elbow - shoulder, -back)
            self.cone(None, shoulder, elbow, 0.027, 0.021)
            self.oval("shoulders", shoulder + upper[:, 1] * 0.022 + ribs[:, 0] * s * 0.008, upper, (0.033, 0.046, 0.036),
                      by("z", "rearDelts", -0.3, "sideDelts", 0.3, "frontDelts"))
            self.oval("biceps", shoulder + upper @ vec(0, 0.098, 0.011), upper, (0.021, 0.050, 0.020))
            self.oval("triceps", shoulder + upper @ vec(0, 0.090, -0.012), upper, (0.023, 0.055, 0.020),
                      by(outward(-s), "tricepsLongHead", 0, "tricepsOuterHead"))
            lower = frame(wrist - elbow, -back)
            self.cone(None, elbow, wrist, 0.021, 0.013)
            self.oval("forearms", elbow + lower[:, 1] * 0.054, lower, (0.023, 0.058, 0.023),
                      by("z", "wristExtensors", 0, "wristFlexors"))
            if arm.get("fist"):
                self.oval(None, wrist + lower[:, 1] * 0.020, lower, (0.019, 0.023, 0.019))
            else:
                hand = frame(vec(*arm["points"]) if "points" in arm else lower[:, 1], vec(*arm.get("palm", back)))
                self.oval(None, wrist + hand[:, 1] * 0.038, hand, (0.021, 0.042, 0.010))
                thumb = hand[:, 0] * arm.get("thumb", s)
                self.cone(None, wrist + hand[:, 1] * 0.012 + thumb * 0.010, wrist + hand[:, 1] * 0.042 + thumb * 0.036, 0.008, 0.007)
            grip = wrist + lower[:, 1] * 0.020
            setattr(self, name + "Grip", grip)

            # Leg
            hip = on(pelvis, hips, 0.054, -0.012, 0)
            leg = p[name + "Foot"]
            knee, ankle, front = bend(hip, vec(*leg["at"]), THIGH, SHIN, vec(*leg.get("knee", (0, 0, 1))))
            thigh = frame(knee - hip, front)
            # `frame` puts the outside of the left leg at -x, because the leg points down.
            out = -s
            self.cone(None, hip, knee, 0.048, 0.031)
            self.oval("quadriceps", hip + thigh @ vec(out * 0.008, 0.112, 0.020), thigh, (0.040, 0.094, 0.030),
                      by(outward(out), "innerQuads", -0.33, "middleQuads", 0.33, "outerQuads"))
            self.oval("hamstrings", hip + thigh @ vec(0, 0.126, -0.020), thigh, (0.036, 0.084, 0.029),
                      by(outward(out), "innerHamstrings", 0, "outerHamstrings"))
            self.oval("adductors", hip + thigh @ vec(out * -0.030, 0.070, 0.002), thigh, (0.018, 0.064, 0.026))
            shin = frame(ankle - knee, front)
            self.cone(None, knee, ankle, 0.030, 0.017)
            self.oval("calves", knee + shin @ vec(0, 0.072, -0.012), shin, (0.029, 0.066, 0.026),
                      by("y", "upperCalves", 0.25, "lowerCalves"))
            self.oval("tibialis", knee + shin @ vec(out * 0.009, 0.088, 0.014), shin, (0.012, 0.074, 0.013))
            toes = unit(vec(*leg.get("toes", (s * 0.18, -0.12, 1))))
            self.cone(None, ankle - toes * 0.016 + unit(ankle - knee) * 0.018, ankle + toes * 0.076 + unit(ankle - knee) * 0.022, 0.019, 0.013)
            setattr(self, name + "Ankle", ankle)
            setattr(self, name + "Toes", toes)

    def oval(self, muscle, center, axes, radii, part=None):
        self.add(muscle, ("oval", center, axes, vec(*radii)), part)

    def cone(self, muscle, a, b, r1, r2, part=None):
        self.add(muscle, ("cone", a, b, (r1, r2)), part)

    def add(self, muscle, shape, part):
        if muscle is None:
            self.skin.append((None, shape))
        else:
            self.muscles.append((muscle, shape))
            self.parts.append(part)


def distance(points, shape):
    kind, a, b, r = shape
    if kind == "oval":
        q = (points - a) @ b
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / r**2, axis=1)
        return np.where(k0 < 1e-6, -r.min(), k0 * (k0 - 1) / np.maximum(k1, 1e-9))
    line = b - a
    t = np.clip((points - a) @ line / (line @ line), 0, 1)
    return np.linalg.norm(points - a - t[:, None] * line, axis=1) - (r[0] + (r[1] - r[0]) * t)


def camera(yaw=0, pitch=0):
    """Rows: the screen's right, up, and toward the viewer. Yaw 0 looks at the front, 180 at the back."""
    y, p = np.radians([yaw, pitch])
    toward = vec(np.sin(y) * np.cos(p), np.sin(p), np.cos(y) * np.cos(p))
    right = vec(np.cos(y), 0, -np.sin(y))
    return np.array([right, np.cross(toward, right), toward])


def look(body, view, spacing):
    """The dots the camera sees: {(column, row): ("muscle" or "muscle.part", depth)}. Row 0 is centered half a dot above y = 0."""
    shapes = body.skin + body.muscles
    # A box around the figure on screen
    ends = np.array([s[1] for _, s in shapes]) @ view.T
    low, high = ends.min(0) - 0.14, ends.max(0) + 0.14
    columns = np.arange(np.floor(low[0] / spacing), np.ceil(high[0] / spacing))
    rows = np.arange(np.floor(low[1] / spacing), np.ceil(high[1] / spacing))
    grid = np.array([(c, r) for r in rows for c in columns])
    start = np.column_stack([(grid + 0.5) * spacing, np.full(len(grid), high[2])])
    depth = np.zeros(len(grid))
    active = np.arange(len(grid))
    hit = np.zeros(len(grid), bool)
    for _ in range(90):
        points = (start[active] - np.outer(depth[active], [0, 0, 1])) @ view
        near = np.min([distance(points, s) for _, s in shapes], axis=0)
        depth[active] += np.maximum(near * 0.8, 0.0004)
        done = near < 0.0008
        hit[active[done]] = True
        active = active[~done & (depth[active] < high[2] - low[2])]
        if not len(active):
            break
    seen = np.flatnonzero(hit)
    points = (start[seen] - np.outer(depth[seen], [0, 0, 1])) @ view
    reach = np.array([distance(points, s) for _, s in body.muscles])
    best = reach.argmin(0)
    names = np.full(len(seen), None, object)
    for index, ((muscle, shape), part) in enumerate(zip(body.muscles, body.parts)):
        mine = np.flatnonzero((best == index) & (reach[index] < 0.006))
        if callable(part) and len(mine):
            found = part((points[mine] - shape[1]) @ shape[2] / shape[3])
        else:
            found = [part] * len(mine)
        for i, name in zip(mine, found):
            names[i] = f"{muscle}.{name}" if name else muscle
    dots = {}
    for i, index in enumerate(seen):
        muscle = names[i]
        dots[tuple(int(v) for v in grid[index])] = (muscle, high[2] - depth[index])
    return dots


def outlined(dots, step=0.030):
    """Leaves out dots just behind a nearer limb, so an arm stands out from the chest."""
    kept = {}
    for (c, r), (muscle, depth) in dots.items():
        for dc, dr in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            near, far = dots.get((c + dc, r + dr)), dots.get((c - dc, r - dr))
            # A steep but smooth surface is not an edge: there, the depth also changes on the other side.
            if near and far and near[1] - depth > max(step, 2.2 * (depth - far[1])):
                break
        else:
            kept[c, r] = muscle
    return kept
