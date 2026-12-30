"""The iPhone's bodies: a sculpted man and woman in gym clothes, in any pose, from any side.

`bodies/male.npz` and `female.npz` hold the skin: its shape, how it follows the
bones, the light and shadow on it, which muscle is under it, and the clothes.
assets/README.md says where they come from. The Watch keeps the simple shapes in
body.py, because it has too few dots for light and shadow.
"""
from functools import lru_cache
from pathlib import Path

import numpy as np
import scipy.ndimage as nd
import scipy.sparse as sp

from body import bend, distance, turn, unit, vec

np.seterr(all="ignore")  # Apple's matrix code warns about numbers it never uses

FINE = 5  # points across a dot
LIGHT = unit(vec(-0.26, 0.50, 0.82))  # from the viewer's upper left
BUN, BUN_SIZE = vec(0, 0.977, -0.030), 0.027


def finer(points, faces):
    """Splits every face in four and rounds the surface (Catmull-Clark). Works on any number of columns."""
    n, m = len(points), len(faces)
    middles = points[faces].mean(1)
    edges = np.concatenate([faces[:, [i, (i + 1) % 4]] for i in range(4)])
    pairs, where, uses = np.unique(np.sort(edges, 1), axis=0, return_inverse=True, return_counts=True)
    where, g = where.ravel(), len(pairs)
    table = lambda rows, columns, shape: sp.coo_matrix((np.ones(len(rows)), (rows, columns)), shape=shape).tocsr()
    halves = points[pairs].mean(1)
    beside = table(where, np.tile(np.arange(m), 4), (g, m)) @ middles
    on_edges = np.where((uses == 2)[:, None], (points[pairs].sum(1) + beside) / 4, halves)
    ends = table(pairs.ravel(), np.repeat(np.arange(g), 2), (n, g))
    corners = table(faces.ravel(), np.repeat(np.arange(m), 4), (n, m))
    count, around = np.asarray(ends.sum(1)).ravel(), np.asarray(corners.sum(1)).ravel()
    k = np.maximum(count, 1)[:, None]
    moved = (corners @ middles / np.maximum(around, 1)[:, None] + 2 * (ends @ halves) / k + (k - 3) * points) / k
    still = count == 0
    still[pairs[uses == 1].ravel()] = True
    moved[still] = points[still]
    a, e = n + np.arange(m), n + m + where.reshape(4, m)
    split = np.concatenate([np.stack([faces[:, i], e[i], a, e[(i - 1) % 4]], 1) for i in range(4)])
    return np.concatenate([moved, middles, on_edges]), split


def axes(a, b, hint):
    """Columns: across, along the bone, and toward `hint`."""
    along = unit(b - a)
    front = unit(hint - along * (along @ hint))
    return np.column_stack([np.cross(along, front), along, front])


def between(a, b, share):
    u, _, w = np.linalg.svd(a * (1 - share) + b * share)
    return u @ w


def about(axis, degrees):
    a, k = np.radians(degrees), unit(axis)
    cross = np.array([[0, -k[2], k[1]], [k[2], 0, -k[0]], [-k[1], k[0], 0]])
    return np.eye(3) + np.sin(a) * cross + (1 - np.cos(a)) * cross @ cross


def arc(a, b):
    """The shortest turn from one direction to another."""
    a, b = unit(a), unit(b)
    axis, c = np.cross(a, b), a @ b
    if np.linalg.norm(axis) < 1e-6:
        return np.eye(3) if c > 0 else about(np.cross(a, vec(0.3, 0.5, 0.8)), 180)
    return about(axis, np.degrees(np.arctan2(np.linalg.norm(axis), c)))


def spin(turned, axis):
    """How far a turn goes around `axis`, in degrees from -180 to 180, and the rest of the turn."""
    q = quaternion(turned)
    angle = np.degrees(2 * np.arctan2(q[1:] @ unit(axis), q[0]))
    angle = (angle + 180) % 360 - 180
    return angle, turned @ about(axis, -angle)


def quaternion(m):
    k = np.array([
        [m[0, 0] + m[1, 1] + m[2, 2], 0, 0, 0], [m[2, 1] - m[1, 2], m[0, 0] - m[1, 1] - m[2, 2], 0, 0],
        [m[0, 2] - m[2, 0], m[1, 0] + m[0, 1], m[1, 1] - m[0, 0] - m[2, 2], 0],
        [m[1, 0] - m[0, 1], m[2, 0] + m[0, 2], m[2, 1] + m[1, 2], m[2, 2] - m[0, 0] - m[1, 1]],
    ])
    return np.linalg.eigh(k)[1][:, -1]


def times(a, b):
    """Quaternion product, for whole arrays."""
    w, v, x, u = a[..., :1], a[..., 1:], b[..., :1], b[..., 1:]
    return np.concatenate([w * x - (v * u).sum(-1, keepdims=True), w * u + x * v + np.cross(v, u)], -1)


def rotated(q, points):
    w, v = q[:, :1], q[:, 1:]
    return points + 2 * np.cross(v, np.cross(v, points) + w * points)


def ancestors(bone):
    """The bones a bone hangs from, nearest first, up to the chest."""
    if bone[-1] in "LR":
        kind, end = bone[:-1], bone[-1]
        before = {"upperarm": "clavicle", "forearm": "upperarm", "hand": "forearm", "thumb": "hand", "shin": "thigh", "foot": "shin", "toe": "foot"}.get(kind)
        if kind.startswith("finger"):
            before = "hand" if kind[-1] == "0" else kind[:-1] + str(int(kind[-1]) - 1)
        above = before + end if before else {"clavicle": "chest", "thigh": "pelvis"}[kind]
    else:
        above = {"waist": "chest", "pelvis": "waist", "neck": "chest", "head": "neck", "chest": None}[bone]
    return [above, *ancestors(above)] if above else []


def limb(root, target, upper, lower, pole, tightest=48):
    """`bend`, but no joint folds further than a person's: the flesh is in the way."""
    line = target - root
    least = np.sqrt(upper**2 + lower**2 - 2 * upper * lower * np.cos(np.radians(tightest)))
    return bend(root, root + unit(line) * max(np.linalg.norm(line), least), upper, lower, pole)


class Skin:
    def __init__(self, sex):
        z = np.load(Path(__file__).parent / "bodies" / f"{sex}.npz")
        self.sex = sex
        self.points = z["points"] / 30000
        weights, self.faces = finer(z["weights"] / 255, z["faces"].astype(int))
        weights = np.clip(weights, 0, None)
        self.weights = weights / weights.sum(1, keepdims=True)
        self.bones = [str(b) for b in z["bones"]]
        self.names = [str(n) for n in z["names"]]
        self.light, self.muscle, self.cloth = z["light"] / 150, z["muscle"].astype(int), z["cloth"].astype(int)
        self.seam, self.head = z["seam"].astype(float), self.weights[:, self.bones.index("head")]
        self.joints = {k[6:]: z[k] for k in z.files if k.startswith("joint-")}
        self.standing = {side: {k: z[f"{side}-{k}"] for k in ("mask", "light", "muscle")} for side in ("front", "back")}

    def posed(self, pose, grips):
        """Every point of the skin in a pose from scenes.py, and where the hair is. Fists close around `grips`, left and right."""
        rest, move = self.joints, {}
        up = lambda y: vec(0, y, 0)
        hips, ribs = turn(*pose.get("hips", (0, 0, 0))), turn(*pose.get("ribs", (0, 0, 0)))
        look = turn(*pose.get("head", pose.get("ribs", (0, 0, 0))))
        # The poses were made for shorter legs, so the hips sit a little higher here, and the shoulders where they were.
        waist = vec(*pose["pelvis"]) + hips @ up(0.1125) + ribs @ up(0.0275)
        middle = between(hips, ribs, 0.55)
        move["pelvis"], move["waist"] = (hips, rest["waist"], waist), (middle, rest["waist"], waist)
        chest = waist + middle @ (rest["chest"] - rest["waist"])
        neck = chest + ribs @ (rest["neck"] - rest["chest"])
        bent = between(ribs, look, 0.5)
        head = neck + bent @ (rest["head"] - rest["neck"])
        move["chest"], move["neck"], move["head"] = (ribs, rest["chest"], chest), (bent, rest["neck"], neck), (look, rest["head"], head)
        front = vec(0, 0, 1)
        for s, name in ((1, "left"), (-1, "right")):
            end, j = "L" if s > 0 else "R", {k: v * [s, 1, 1] for k, v in rest.items()}
            length = lambda a, b: np.linalg.norm(j[b] - j[a])
            # Arm. The collarbone rises with it.
            arm = pose[name + "Hand"]
            arm = arm | arm.get("phone", {})
            goal = vec(*arm["at"])
            if arm.get("of") == "ribs":
                goal = chest + ribs @ goal
            collar = chest + ribs @ (j["clavicle"] - rest["chest"])
            shoulder = collar + ribs @ (j["shoulder"] - j["clavicle"])
            lift = np.clip(((ribs.T @ unit(goal - shoulder))[1] + 0.35) / 1.3, 0, 1) * 32
            raised = ribs @ about(front, s * lift)
            shoulder = collar + raised @ (j["shoulder"] - j["clavicle"])
            pole = vec(*arm["elbow"])
            elbow, wrist, back = limb(shoulder, goal, length("shoulder", "elbow"), length("elbow", "wrist"), pole)
            if arm.get("fist"):  # what it holds is in the palm, not at the wrist
                hollow = (j["wrist"] + j["knuckle"]) / 2 + vec(-s, 0, 0.15) * 0.018
                for _ in range(8):
                    lower = axes(elbow, wrist, -back) @ axes(j["elbow"], j["wrist"], front).T
                    held = axes(vec(0, 0, 0), wrist - elbow, lower @ vec(-s, 0, 0.15)) @ axes(vec(0, 0, 0), j["knuckle"] - j["wrist"], vec(-s, 0, 0.15)).T
                    goal = goal + (grips[name] - wrist - held @ (hollow - j["wrist"])) * 0.7
                    elbow, wrist, back = limb(shoulder, goal, length("shoulder", "elbow"), length("elbow", "wrist"), pole)
            upper = axes(shoulder, elbow, -back) @ axes(j["shoulder"], j["elbow"], front).T
            lower = axes(elbow, wrist, -back) @ axes(j["elbow"], j["wrist"], front).T
            palm, along = vec(-s, 0, 0.15), unit(j["knuckle"] - j["wrist"])
            if arm.get("fist"):
                points, facing = unit(wrist - elbow), lower @ palm
            else:
                points = unit(vec(*arm["points"])) if "points" in arm else unit(wrist - elbow)
                facing = vec(*arm.get("palm", back))
            zero = np.zeros(3)
            hand = axes(zero, points, facing) @ axes(zero, along, palm).T
            # The forearm's two bones roll with the hand, so the wrist itself only bends.
            rolled, bent_ = spin(lower.T @ hand, j["wrist"] - j["elbow"])
            rolled = np.clip(rolled, -100, 100)
            hand = lower @ bent_ @ about(j["wrist"] - j["elbow"], rolled)
            hang = arc(raised @ (j["elbow"] - j["shoulder"]), elbow - shoulder) @ raised
            curl = np.cross(along, palm)
            fist = arm.get("fist")
            # In a fist the thumb lies across the fingers.
            across = unit(j["finger00"] - j["finger30"])
            thumb = arc(j["thumb"] - j["thumb0"], along * 0.55 + unit(palm) * 0.75 + across * 0.45)
            thumb = hand @ between(np.eye(3), thumb, 1 if fist else min(0.25 * arm.get("curl", 1), 1))
            move |= {
                "clavicle" + end: (raised, j["clavicle"], collar),
                "upperarm" + end: (hang, j["shoulder"], shoulder, j["elbow"], spin(hang.T @ upper, j["elbow"] - j["shoulder"])[0]),
                "forearm" + end: (lower, j["elbow"], elbow, j["wrist"], rolled), "hand" + end: (hand, j["wrist"], wrist),
                "thumb" + end: (thumb, j["thumb0"], wrist + hand @ (j["thumb0"] - j["wrist"])),
            }
            for finger in range(4):  # from the little finger to the index finger
                folds = (72, 95, 55) if fist else np.array((14, 16, 9)) * (1.4 - finger * 0.2) * arm.get("curl", 1)
                angle, at = 0, wrist + hand @ (j[f"finger{finger}0"] - j["wrist"])
                for part in range(3):
                    angle += folds[part]
                    here, turned = j[f"finger{finger}{part}"], hand @ about(curl, angle)
                    move[f"finger{finger}{part}{end}"] = (turned, here, at)
                    at = at + turned @ (j[f"finger{finger}{part + 1}"] - here)
            # Leg
            leg, hip = pose[name + "Foot"], waist + hips @ (j["hip"] - rest["waist"])
            knee, ankle, ahead = limb(hip, vec(*leg["at"]) + up(0.012), length("hip", "knee"), length("knee", "ankle"), vec(*leg.get("knee", (0, 0, 1))))
            toes, flat = unit(vec(*leg.get("toes", (s * 0.18, -0.12, 1)))), unit(vec(s * 0.18, -0.12, 1))
            top = unit(knee - ankle)
            if toes[1] < -0.8 or abs(top @ toes) > 0.95:
                top = ahead
            foot = axes(zero, toes, top) @ axes(zero, flat, up(1)).T
            thigh = axes(hip, knee, ahead) @ axes(j["hip"], j["knee"], front).T
            shin = axes(knee, ankle, ahead) @ axes(j["knee"], j["ankle"], front).T
            hang = arc(hips @ (j["knee"] - j["hip"]), knee - hip) @ hips
            move |= {
                "thigh" + end: (hang, j["hip"], hip, j["knee"], spin(hang.T @ thigh, j["knee"] - j["hip"])[0]),
                "shin" + end: (shin, j["knee"], knee, j["ankle"], np.clip(spin(shin.T @ foot, j["ankle"] - j["knee"])[0], -45, 45)),
                "foot" + end: (foot, j["ankle"], ankle), "toe" + end: (foot, j["ball"], ankle + foot @ (j["ball"] - j["ankle"])),
            }
        return self.moved(move), look @ (BUN - rest["head"]) + head


    def moved(self, move):
        """The skin after every bone has moved: (turn, joint, where the joint goes), and for a bone that rolls
        along its length also its far joint and the angle there. Limbs blend turns, not places ("dual quaternions"),
        so a bent or twisted joint keeps its thickness. The torso blends places, or a raised arm would pull its side out."""
        plain = np.zeros_like(self.points)
        torso = self.weights[:, [i for i, b in enumerate(self.bones) if b in ("pelvis", "waist", "chest")]].sum(1)
        real, dual = np.zeros((len(self.points), 4)), np.zeros((len(self.points), 4))
        ends = {}
        for bone in sorted(self.bones, key=lambda b: len(ancestors(b))):
            weight = self.weights[:, self.bones.index(bone)]
            on = np.flatnonzero(weight > 0.002)
            turned, start, now, *roll = move[bone]
            q = quaternion(turned)
            # The same turn has two signs. Neighbors must agree on one.
            if bone != "chest" and q @ ends[ancestors(bone)[0]] < 0:
                q = -q
            ends[bone], q = q, np.broadcast_to(q, (len(on), 4))
            if roll:
                line, degrees = roll[0] - start, roll[1]
                rolls = lambda share: np.column_stack([np.cos(np.radians(degrees * share) / 2), np.sin(np.radians(degrees * share) / 2)[:, None] * unit(line)])
                q = times(q, rolls(np.clip((self.points[on] - start) @ line / (line @ line), 0, 1)))
                ends[bone] = times(ends[bone], rolls(np.ones(1))[0])
            plain[on] += (rotated(q, self.points[on] - start) + now) * weight[on, None]
            offset = now - rotated(q, np.broadcast_to(start, (len(on), 3)))
            real[on] += q * weight[on, None]
            dual[on] += times(np.column_stack([np.zeros(len(on)), offset / 2]), q) * weight[on, None]
        size = np.linalg.norm(real, axis=1, keepdims=True)
        real, dual = real / size, dual / size
        w, v = real[:, :1], real[:, 1:]
        limbs = rotated(real, self.points) + 2 * (w * dual[:, 1:] - dual[:, :1] * v + np.cross(v, dual[:, 1:]))
        share = np.clip(torso * 5, 0, 1)[:, None]
        return plain * share + limbs * (1 - share)


@lru_cache
def skin(sex):
    return Skin(sex)


def blur(values, inside, size):
    return nd.gaussian_filter(np.where(inside, values, 0), size) / np.maximum(nd.gaussian_filter(inside * 1.0, size), 0.05)


def seen(body, points, view, left, bottom, wide, tall, pixels):
    """What each pixel shows: whether there is skin, its depth and direction, and the values painted on it."""
    f = body.faces
    normal = np.zeros_like(points)
    flat = np.cross(points[f[:, 2]] - points[f[:, 0]], points[f[:, 3]] - points[f[:, 1]])
    for i in range(4):
        np.add.at(normal, f[:, i], flat)
    normal = (normal / (np.linalg.norm(normal, axis=1, keepdims=True) + 1e-12)) @ view.T
    steps = (np.arange(4) + 0.5) / 4
    shares = np.array([((1 - a) * (1 - b), a * (1 - b), a * b, (1 - a) * b) for a in steps for b in steps])
    at = np.einsum("ci,fik->cfk", shares, (points @ view.T)[f]).reshape(-1, 3)
    x = np.floor((at[:, 0] - left) * pixels).astype(int)
    y = np.floor((at[:, 1] - bottom) * pixels).astype(int)
    here = np.flatnonzero((x >= 0) & (x < wide) & (y >= 0) & (y < tall))
    here = here[np.argsort(at[here, 2], kind="stable")]  # the nearest is drawn last
    which = np.full((tall, wide), -1)
    which[y[here], x[here]] = here
    hit = which >= 0
    inside = nd.binary_closing(np.pad(hit, 6), iterations=2)[6:-6, 6:-6] | hit
    which = which[tuple(nd.distance_transform_edt(~hit, return_distances=False, return_indices=True))]
    face, share = f[which % len(f)], shares[which // len(f)]
    depth = np.where(inside, at[which, 2], -9.0)
    smooth = lambda values: np.where(inside, (values[face] * share).sum(-1), 0)
    nearest = lambda values, none: np.where(inside, np.take_along_axis(values[face], share.argmax(-1)[..., None], -1)[..., 0], none)
    facing = np.einsum("yxc,yxck->yxk", share, normal[face])
    return inside, depth, facing, smooth, nearest


def shine(body, inside, depth, facing, smooth, nearest, pixels):
    """How bright the skin and clothes are, from about 0 to 1.6."""
    soft = np.stack([blur(facing[..., i], inside, 0.008 * pixels) for i in range(3)], -1)
    soft /= np.linalg.norm(soft, axis=2, keepdims=True) + 1e-9
    form, rim = np.clip(soft @ LIGHT, 0, 1), np.clip(1 - soft[..., 2], 0, 1)
    # Darker right beside something nearer, such as an arm in front of the chest.
    shade = np.ones_like(depth)
    for reach in (0.008, 0.018, 0.032):
        for a in np.arange(8) * np.pi / 4:
            beside = nd.shift(depth, (np.sin(a) * reach * pixels, np.cos(a) * reach * pixels), order=0, cval=-9)
            shade -= np.clip((beside - depth - reach * 1.3) / 0.02, 0, 1) * 0.045
    shade = np.clip(shade, 0.25, 1)
    skin_ = smooth(body.light) ** 1.25 * (0.55 + 0.52 * form) * shade
    dressed = nearest(body.cloth, 0) > 0
    fabric = (0.19 + 0.55 * form**2 + 0.05 * rim) * np.clip(shade, 0.5, 1)
    share = np.clip(nd.gaussian_filter(dressed * 1.0, 0.0012 * pixels), 0, 1)
    light = skin_ * (1 - share) + fabric * share
    light *= 1 - 0.62 * np.clip(nd.gaussian_filter(smooth(body.seam), 0.0014 * pixels) * 1.3, 0, 1)
    # No face: a light edge around a dark middle.
    head = np.clip((smooth(body.head) - 0.30) / 0.60, 0, 1)
    return light * (1 - head) + (0.16 + 1.15 * rim**1.6 + 0.12 * form) * head * np.clip(shade, 0.6, 1)


def tie_hair(at, inside, depth, light, muscle, left, bottom, pixels):
    """A bun: a small ball with a light edge, and a dark line between it and the head."""
    rows, columns = np.mgrid[0:inside.shape[0], 0:inside.shape[1]]
    x, y = (columns + 0.5) / pixels + left - at[0], (rows + 0.5) / pixels + bottom - at[1]
    away = np.hypot(x, y * 1.08) / BUN_SIZE
    ball = (away < 1) & (at[2] + BUN_SIZE * np.sqrt(np.clip(1 - away**2, 0, 1)) > depth)
    gap = (away >= 1) & (away < 1.14) & inside & (at[2] > depth - 0.03)
    light[ball] = ((0.26 + 0.85 * away**3) * np.clip(1 + 0.25 * (y - x) / BUN_SIZE, 0.6, 1.3))[ball]
    light[gap] *= 0.25
    muscle[ball | gap] = -1
    return inside | ball, np.where(ball, at[2] + BUN_SIZE, depth)


def ten(light):
    """0 to 9. The brightest spots are held back, so no part turns into a white patch."""
    t = np.clip((light - 0.10) / 1.40, 0, 1) ** 0.88
    return np.rint(np.where(t > 0.75, 0.75 + (t - 0.75) * 0.7, t) * 9).astype(int)


def dots(inside, depth, light, muscle, names, first, low):
    """One dot for each square of `FINE` pixels: ({(column, row): (muscle, depth)}, {(column, row): light})."""
    half = FINE // 2
    pick = lambda values: values[half::FINE, half::FINE]
    there = pick(nd.gaussian_filter(inside * 1.0, FINE * 0.3)) > 0.5
    # A gap of a few dots, as between two fingers, looks like a mistake.
    holes, count = nd.label(nd.binary_fill_holes(there) & ~there)
    there |= np.isin(holes, 1 + np.flatnonzero(np.bincount(holes.ravel())[1:] < 6))
    light, near, muscle = ten(pick(blur(light, inside, FINE * 0.36))), pick(depth), pick(muscle)
    found, shades = {}, {}
    for r, c in zip(*np.nonzero(there)):
        cell = (int(c) + first, int(r) + low)
        found[cell] = (names[muscle[r, c]] if muscle[r, c] >= 0 else None, float(near[r, c]))
        shades[cell] = int(light[r, c])
    return found, shades


def standing(sex, side):
    """The muscle map, straight from the front or the back."""
    body = skin(sex)
    m = body.standing[side]
    inside = m["mask"] > 0
    first = -inside.shape[1] // (2 * FINE)
    return dots(inside, np.zeros(inside.shape), m["light"] / 150, m["muscle"].astype(int), body.names, first, 0)


def look(body, view, spacing):
    """The dots the camera sees of a `Body` from body.py, with what it holds."""
    who = skin(body.sex)
    points, hair = who.posed(body.pose, dict(left=body.leftGrip, right=body.rightGrip))
    pixels = FINE / spacing
    flat = points @ view.T
    shapes = [s for _, s in body.gear]
    ends = np.array([p for s in shapes for p in ((s[1], s[2]) if s[0] == "cone" else (s[1],))] or [points[0]]) @ view.T
    low = np.minimum(flat.min(0) - 0.06, ends.min(0) - 0.14)
    high = np.maximum(flat.max(0) + 0.06, ends.max(0) + 0.14)
    first, row = int(np.floor(low[0] / spacing)), int(np.floor(low[1] / spacing))
    wide, tall = (int(np.ceil(high[0] / spacing)) - first) * FINE, (int(np.ceil(high[1] / spacing)) - row) * FINE
    left, bottom = first * spacing, row * spacing
    inside, depth, facing, smooth, nearest = seen(who, points, view, left, bottom, wide, tall, pixels)
    light, muscle = shine(who, inside, depth, facing, smooth, nearest, pixels), nearest(who.muscle, -1)
    if body.sex == "female":
        inside, depth = tie_hair(view @ hair, inside, depth, light, muscle, left, bottom, pixels)
    found, shades = dots(inside, depth, light, muscle, who.names, first, row)
    if shapes:
        add_gear(found, shades, shapes, view, spacing, first, row, wide // FINE, tall // FINE, low[2], high[2])
    return found, shades


def add_gear(found, shades, shapes, view, spacing, first, low, wide, tall, back, front):
    """A barbell and the like, as dots of their own."""
    cells = np.array([(c + first, r + low) for r in range(tall) for c in range(wide)])
    start = np.column_stack([(cells + 0.5) * spacing, np.full(len(cells), front)])
    gone, active = np.zeros(len(cells)), np.arange(len(cells))
    reach = lambda p: np.min([distance(p, s) for s in shapes], axis=0)
    hit = np.zeros(len(cells), bool)
    for _ in range(90):
        near = reach((start[active] - np.outer(gone[active], [0, 0, 1])) @ view)
        gone[active] += np.maximum(near * 0.8, 0.0004)
        hit[active[near < 0.0008]] = True
        active = active[(near >= 0.0008) & (gone[active] < front - back)]
        if not len(active):
            break
    seen_ = np.flatnonzero(hit)
    p = (start[seen_] - np.outer(gone[seen_], [0, 0, 1])) @ view
    e = 0.0015
    slope = np.stack([reach(p + d * e) - reach(p - d * e) for d in np.eye(3)], 1)
    slope = (slope / (np.linalg.norm(slope, axis=1, keepdims=True) + 1e-9)) @ view.T
    light = ten(0.25 + 0.85 * np.clip(slope @ LIGHT, 0, 1))
    for i, index in enumerate(seen_):
        cell = tuple(int(v) for v in cells[index])
        depth = front - gone[index]
        if cell not in found or depth > found[cell][1]:
            found[cell], shades[cell] = ("gear", float(depth)), int(light[i])
