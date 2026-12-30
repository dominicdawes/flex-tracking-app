"""The poses, and the equipment around them. Positions are in body heights; see body.py for the axes."""
import numpy as np

from body import frame, turn, unit, vec

P, S, A = "primary", "secondary", "auxiliary"


# ---------------------------------------------------------------- equipment
# Each part is a convex shape around its points in 3D. Parts are drawn in the
# order given. A group shares one thin line around all of it.

def box(center, size, axes=np.eye(3)):
    corners = [vec(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (-0.5, 0.5)]
    return ("solid", [vec(*center) + axes @ (c * vec(*size)) for c in corners])


def bar(a, b, width=0.028):
    a, b = vec(*a), vec(*b)
    along = (b - a) / np.linalg.norm(b - a)
    side = np.cross(along, vec(0, 0, 1) if abs(along[2]) < 0.8 else vec(1, 0, 0))
    side /= np.linalg.norm(side)
    other = np.cross(along, side)
    return ("solid", [e + (side * i + other * j) * width / 2 for e in (a, b) for i in (-1, 1) for j in (-1, 1)])


def tube(a, b, radius):
    a, b = vec(*a), vec(*b)
    return ("round", [a, b], radius)


def disc(center, axis, radius, thickness):
    axis = vec(*axis) / np.linalg.norm(axis)
    side = np.cross(axis, vec(0, 1, 0) if abs(axis[1]) < 0.8 else vec(1, 0, 0))
    side /= np.linalg.norm(side)
    other = np.cross(axis, side)
    turns = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    return ("solid", [
        vec(*center) + axis * t + (side * np.cos(u) + other * np.sin(u)) * radius
        for t in (-thickness / 2, thickness / 2) for u in turns
    ])


def cable(a, b):
    return ("line", [vec(*a), vec(*b)])


def group(*parts):
    return ("group", parts)


def moved(part, axes):
    if part[0] == "group":
        return group(*(moved(p, axes) for p in part[1]))
    return (part[0], [axes @ q for q in part[1]], *part[2:])


def two_towers(height):
    """A cable station seen from the front: two uprights, an arch and a pulley on each side."""
    z, x = -0.30, 0.46
    rack = [bar((x * s, 0.03, z), (x * s, 1.13, z), 0.034) for s in (-1, 1)]
    arch = [(x * np.cos(u), 1.13 + 0.09 * np.sin(u), z) for u in np.linspace(0, np.pi, 25)]
    rack += [tube(a, b, 0.017) for a, b in zip(arch, arch[1:])]
    rack += [bar((x * s, 0.018, z - 0.10), (x * s, 0.018, z + 0.16), 0.034) for s in (-1, 1)]
    parts = [group(*rack)] + [box((x * s, height, z + 0.01), (0.060, 0.085, 0.06)) for s in (-1, 1)]
    pulleys = [vec(x * s * 0.93, height, z + 0.045) for s in (-1, 1)]
    parts += [disc(p, (0, 0, 1), 0.026, 0.016) for p in pulleys]
    return parts, {"right": pulleys[0], "left": pulleys[1]}


def side_tower(heights, z=0.66):
    """The same station from the side: the weight stack's cover, one upright and its pulleys."""
    parts = [
        group(bar((0, 0.018, z), (0, 1.14, z), 0.032), bar((0, 1.14, z - 0.014), (0, 1.14, z + 0.13), 0.032),
              bar((0, 0.018, z - 0.13), (0, 0.018, z + 0.18), 0.032)),
        box((0, 0.58, z + 0.12), (0.10, 1.09, 0.075)),
    ]
    pulleys = []
    for h in heights:
        parts += [box((0, h, z - 0.005), (0.06, 0.080, 0.062)), disc((0, h, z - 0.050), (1, 0, 0), 0.030, 0.02)]
        pulleys.append(vec(0, h, z - 0.075))
    return parts, pulleys


# ------------------------------------------------------------- bare figures

FIGURES = {
    # A runner in mid-stride: right knee and left arm forward, pushing off the left foot.
    "run": dict(
        pose=dict(
            pelvis=(0, 0.500, 0), hips=(6, 10, 0), ribs=(-16, 13, 0), head=(0, 4, 0),
            leftHand=dict(at=(0.050, 0.735, 0.235), elbow=(0.5, -1, -0.1), fist=True),
            rightHand=dict(at=(-0.185, 0.575, -0.030), elbow=(-0.35, 0.25, -1), fist=True),
            leftFoot=dict(at=(0.050, 0.120, -0.235), knee=(0, 0, 1), toes=(0.05, -0.85, 0.52)),
            rightFoot=dict(at=(-0.050, 0.205, 0.090), knee=(0, 0.2, 1), toes=(-0.05, -0.05, 1)),
        ),
        views={"front": (58, 4), "back": (128, 4)},
        muscles=dict(quadriceps=P, hamstrings=P, glutes=P, calves=P, abductors=S, adductors=S, abdominals=S,
                     hipFlexors=P, tibialis=S, erectorSpinae=A, lowerBack=A, shoulders=A),
    ),
    # A jump with both arms up and one knee high.
    "jump": dict(
        pose=dict(
            pelvis=(0, 0.640, 0), hips=(-6, -4, 0), ribs=(4, -8, 0), head=(0, -14, 0),
            leftHand=dict(at=(0.225, 1.195, 0.040), elbow=(1, -0.2, -0.3), points=(0.35, 1, 0), palm=(0, 0, 1), thumb=-1),
            rightHand=dict(at=(-0.225, 1.195, 0.040), elbow=(-1, -0.2, -0.3), points=(-0.35, 1, 0), palm=(0, 0, 1), thumb=1),
            leftFoot=dict(at=(0.090, 0.445, -0.060), knee=(0.35, 0.25, 1), toes=(0.10, -0.90, 0.25)),
            rightFoot=dict(at=(-0.095, 0.215, -0.090), knee=(-0.1, 0, 1), toes=(-0.08, -1, 0.22)),
        ),
        views={"front": (24, 0), "back": (156, 0)},
        muscles=dict(quadriceps=P, glutes=P, calves=P, hamstrings=S, shoulders=S, abdominals=S, hipFlexors=S, tibialis=A, erectorSpinae=S, lowerBack=A, traps=A),
    ),
    # The classical statue: weight on the right leg, hips and shoulders tilted
    # opposite ways, head turned, one hand at the shoulder and one palm out.
    "classic": dict(
        pose=dict(
            pelvis=(-0.022, 0.497, 0), hips=(-8, 0, -8), ribs=(4, -2, 7), head=(38, 3, -4),
            leftHand=dict(at=(0.168, 0.815, 0.090), elbow=(0.9, -1, 0.05), points=(-0.35, 0.9, 0.1), palm=(0.2, 0, 1), thumb=1,
                          phone=dict(at=(0.172, 0.790, 0.115), elbow=(0.9, -1, 0.1), points=(-0.30, 1, 0.10), palm=(-0.9, -0.1, -0.35), curl=3.2)),
            rightHand=dict(at=(-0.262, 0.565, 0.060), elbow=(-0.5, 0, -1), points=(-0.55, -1, 0.12), palm=(0, 0.1, 1), thumb=-1,
                           phone=dict(at=(-0.215, 0.520, 0.045), points=(-0.05, -1, 0.25), palm=(1, 0, -0.1), curl=1.7)),
            leftFoot=dict(at=(0.118, 0.052, 0.050), knee=(0.45, 0, 1), toes=(0.65, -0.10, 1)),
            rightFoot=dict(at=(-0.052, 0.050, -0.010), knee=(-0.1, 0, 1), toes=(-0.28, -0.10, 1)),
        ),
        views={"front": (0, 0), "back": (180, 0)},
        muscles={m: P for m in ("chest", "shoulders", "abdominals", "quadriceps", "lats", "glutes")} | {
            m: S for m in ("biceps", "serratus", "hipFlexors", "rotatorCuff", "triceps", "traps", "middleBack", "erectorSpinae", "hamstrings", "calves")} | {
            m: A for m in ("forearms", "tibialis", "neck", "lowerBack", "abductors", "adductors")},
    ),
}


# ------------------------------------------------------------- story figures
# For the muscle look of a story: turned 15 degrees, never dead on. A stride needs 30
# to show both legs, and the warrior 45, so that two pairs of arms fit on a story. The one on all
# fours is turned 15 from its side, where its outline is clear.

def rod(a, b, radius):
    return ("cone", vec(*a), vec(*b), (radius, radius))


def plate(center, axis, radius, thickness):
    side = frame(vec(*axis), vec(0, 1, 0) if abs(axis[1]) < 0.9 else vec(0, 0, 1))
    return ("oval", vec(*center), side, vec(radius, thickness, radius))


def barbell(body):
    """In the rack of a clean, across the front of the shoulders."""
    left, right = body.leftGrip, body.rightGrip
    y, z = (left[1] + right[1]) / 2, (left[2] + right[2]) / 2 + 0.004
    return [rod((-0.37, y, z), (0.37, y, z), 0.009)] + [plate((s * x, y, z), (1, 0, 0), r, 0.016) for s in (1, -1) for x, r in ((0.285, 0.118), (0.318, 0.118))]


def dumbbell(grip, along):
    along = unit(vec(*along))
    return [rod(grip - along * 0.036, grip + along * 0.036, 0.008)] + [plate(grip + along * s * 0.036, along, 0.023, 0.012) for s in (1, -1)]


def sandbag(body):
    middle = body.chest + body.ribs @ vec(0, 0.150, -0.050)
    return [("oval", middle, body.ribs, vec(0.215, 0.046, 0.050))]


STORY = {
    "statue": dict(FIGURES["classic"], views={"front": (-15, 2), "back": (165, 2)}),
    "sprint": dict(FIGURES["run"], views={"front": (30, 4), "back": (150, 4)}),
    # The catch of a clean: bar on the shoulders, elbows high, hips just below standing.
    "clean": dict(
        pose=dict(
            pelvis=(0, 0.405, -0.050), hips=(0, 14, 0), ribs=(0, 4, 0), head=(0, -4, 0),
            leftHand=dict(at=(0.135, 0.712, 0.085), elbow=(0.35, -0.70, 1), fist=True),
            rightHand=dict(at=(-0.135, 0.712, 0.085), elbow=(-0.35, -0.70, 1), fist=True),
            leftFoot=dict(at=(0.120, 0.050, 0.000), knee=(0.55, 0, 1), toes=(0.45, -0.10, 1)),
            rightFoot=dict(at=(-0.120, 0.050, 0.000), knee=(-0.55, 0, 1), toes=(-0.45, -0.10, 1)),
            gear=barbell,
        ),
        views={"front": (15, 4), "back": (165, 4)}, muscles=FIGURES["classic"]["muscles"],
    ),
    # A walking lunge with a sandbag: strength and endurance at once.
    "hybrid": dict(
        pose=dict(
            pelvis=(0, 0.345, 0), hips=(0, 4, 0), ribs=(0, 6, 0), head=(0, -2, 0),
            leftHand=dict(at=(0.165, 0.690, 0.020), elbow=(0.45, -1, 0.25), fist=True),
            rightHand=dict(at=(-0.165, 0.690, 0.020), elbow=(-0.45, -1, 0.25), fist=True),
            leftFoot=dict(at=(0.062, 0.050, 0.215), knee=(0.05, 0.2, 1)),
            rightFoot=dict(at=(-0.062, 0.085, -0.265), knee=(-0.05, -0.6, 1), toes=(-0.02, -0.80, 0.60)),
            gear=sandbag,
        ),
        views={"front": (30, 4), "back": (150, 4)}, muscles=FIGURES["classic"]["muscles"],
    ),
    # On one hand and one knee: the other leg long behind, and a dumbbell held out in front.
    "pilates": dict(
        pose=dict(
            pelvis=(0, 0.290, 0), hips=(0, 74, 6), ribs=(0, 76, 4), head=(0, 30, 0),
            leftHand=dict(at=(0.105, 0.050, 0.290), elbow=(0.5, 0, -1), points=(0, -0.1, 1), palm=(0, -1, 0)),
            rightHand=dict(at=(-0.175, 0.455, 0.590), elbow=(-0.5, -0.6, 0), fist=True),
            leftFoot=dict(at=(0.075, 0.440, -0.405), knee=(0, -1, 0.1), toes=(0.05, 0.30, -1)),
            rightFoot=dict(at=(-0.056, 0.034, -0.205), knee=(0, -1, 1), toes=(0, -0.10, -1)),
            gear=lambda body: dumbbell(body.rightGrip, (0.15, 1, 0)),
        ),
        views={"front": (75, 5), "back": (105, 7)}, muscles=FIGURES["classic"]["muscles"],
    ),
    # The second warrior: a deep bent leg, a long straight one, and arms like one line.
    "stretch": dict(
        pose=dict(
            pelvis=(0, 0.335, 0), hips=(6, 0, 0), ribs=(4, 0, 0), head=(78, 0, 0),
            leftHand=dict(at=(0.412, 0.640, 0.010), elbow=(0, -0.3, -1), points=(1, 0, 0), palm=(0, -1, 0)),
            rightHand=dict(at=(-0.412, 0.640, -0.010), elbow=(0, -0.3, -1), points=(-1, 0, 0), palm=(0, -1, 0)),
            leftFoot=dict(at=(0.285, 0.050, 0.020), knee=(1, 0.6, 0.25), toes=(1, -0.10, 0.15)),
            rightFoot=dict(at=(-0.385, 0.050, -0.010), knee=(-0.2, 0.2, 1), toes=(-0.45, -0.10, 1)),
        ),
        views={"front": (-45, 3), "back": (135, 3)}, muscles=FIGURES["classic"]["muscles"],
    ),
}


# ---------------------------------------------------------------- exercises
# `build(t)` gives the pose at t = 0 (start) and 1 (stop), and anything between.

def mix(a, b, t):
    return tuple(np.array(a, float) * (1 - t) + np.array(b, float) * t)


STANCE = dict(
    leftFoot=dict(at=(0.062, 0.050, 0.095), knee=(0.05, 0, 1)),
    rightFoot=dict(at=(-0.062, 0.062, -0.130), knee=(-0.05, 0, 1), toes=(-0.1, -0.35, 1)),
)
FEET_APART = dict(
    leftFoot=dict(at=(0.090, 0.050, 0), knee=(0.15, 0, 1)), rightFoot=dict(at=(-0.090, 0.050, 0), knee=(-0.15, 0, 1)),
)


def hands(left, elbow, phone=None, **more):
    """Both hands, mirrored. `phone` is where the elbows point on iPhone, if its longer arms need another way."""
    flip = lambda v: (-v[0], v[1], v[2])
    more = dict(fist=True) | more
    phone = phone or elbow
    return dict(leftHand=dict(at=left, elbow=elbow, phone=dict(elbow=phone), **more),
                rightHand=dict(at=flip(left), elbow=flip(elbow), phone=dict(elbow=flip(phone)), **more))


def handle(grip, along=(1, 0, 0), length=0.075):
    offset = vec(*along) * length / 2
    return tube(grip - offset, grip + offset, 0.009)


def both_cables(pulleys):
    def rig(body):
        return [cable(pulleys[s], getattr(body, s + "Grip")) for s in ("left", "right")]
    return rig


def chest_press(t):
    parts, pulleys = two_towers(0.80)
    pose = dict(pelvis=(0, 0.485, 0), ribs=(0, 5, 0), head=(0, 0, 0), **STANCE,
                **hands(mix((0.235, 0.715, 0.110), (0.052, 0.680, 0.285), t), (1, -0.35, -0.3)))
    return pose, parts, both_cables(pulleys), lambda b: [handle(b.leftGrip), handle(b.rightGrip)]


def shoulder_press(t):
    parts, pulleys = two_towers(0.46)
    pose = dict(pelvis=(0, 0.485, 0), ribs=(0, 0, 0), **STANCE,
                **hands(mix((0.185, 0.860, 0.030), (0.080, 1.085, 0.010), t), (1, -0.8, 0.1)))
    return pose, parts, both_cables(pulleys), lambda b: [handle(b.leftGrip), handle(b.rightGrip)]


def biceps_curl(t):
    parts, pulleys = two_towers(0.12)
    pose = dict(pelvis=(0, 0.485, 0), **FEET_APART,
                **hands(mix((0.205, 0.530, 0.055), (0.165, 0.765, 0.150), t), (0.25, -0.2, -1), mix((0.25, -0.2, -1), (0.10, -1, -0.30), t)))
    return pose, parts, both_cables(pulleys), lambda b: [handle(b.leftGrip), handle(b.rightGrip)]


def row(t):
    parts, pulleys = side_tower((0.80, 0.70))
    pose = dict(pelvis=(0, 0.470, -0.030), hips=(0, 6, 0), ribs=(0, mix((8,), (-4,), t)[0], 0), head=(0, 0, 0),
                leftFoot=dict(at=(0.075, 0.050, 0.010)), rightFoot=dict(at=(-0.075, 0.050, 0.010)),
                **hands(mix((0.060, 0.745, 0.290), (0.170, 0.700, 0.085), t), (0.75, -0.45, -0.7)))
    rig = lambda b: [cable(pulleys[0], b.leftGrip), cable(pulleys[1], b.rightGrip)]
    return pose, parts, rig, lambda b: [handle(b.leftGrip), handle(b.rightGrip)]


def triceps_extension(t):
    parts, pulleys = side_tower((1.06,), z=0.50)
    pose = dict(pelvis=(0, 0.485, 0), hips=(0, 4, 0), ribs=(0, 8, 0), head=(0, 4, 0),
                leftFoot=dict(at=(0.062, 0.050, 0)), rightFoot=dict(at=(-0.062, 0.050, 0)),
                **hands(mix((0.075, 0.745, 0.205), (0.095, 0.535, 0.105), t), (0.15, -0.3, -1)))
    rig = lambda b: [cable(pulleys[0], (b.leftGrip + b.rightGrip) / 2)]
    return pose, parts, rig, lambda b: [tube(b.leftGrip + vec(0.02, 0, 0), b.rightGrip - vec(0.02, 0, 0), 0.010)]


def lunge(t):
    parts, pulleys = side_tower((0.14,), z=0.74)
    pose = dict(pelvis=mix((0, 0.485, 0), (0, 0.300, 0.010), t), ribs=(0, 4, 0),
                leftFoot=dict(at=mix((0.055, 0.050, 0.030), (0.058, 0.050, 0.205), t), knee=(0, 0.2, 1)),
                rightFoot=dict(at=mix((-0.055, 0.050, 0.030), (-0.058, 0.085, -0.225), t), knee=(0, -0.6, 1),
                               toes=mix((-0.18, -0.12, 1), (0, -0.95, 0.45), t)),
                **hands(mix((0.120, 0.540, 0.140), (0.105, 0.385, 0.215), t), (0.3, 0, -1)))
    return pose, parts, lambda b: [cable(pulleys[0], b.leftGrip), cable(pulleys[0], b.rightGrip)], \
        lambda b: [handle(b.leftGrip), handle(b.rightGrip)]


def leg_curl(t):
    parts, pulleys = side_tower((0.10,), z=0.44)
    pose = dict(pelvis=(0, 0.488, 0), hips=(0, 5, 0), ribs=(0, 6, 0), head=(0, 2, 0),
                rightFoot=dict(at=(-0.055, 0.050, 0)),
                leftFoot=dict(at=mix((0.055, 0.075, 0.080), (0.055, 0.265, -0.215), t),
                              toes=mix((0, 0.1, 1), (0, -0.95, -0.2), t)),
                leftHand=dict(at=(0.050, 0.715, 0.275), elbow=(0.6, -1, 0), fist=True),
                rightHand=dict(at=(-0.050, 0.715, 0.275), elbow=(-0.6, -1, 0), fist=True))

    def cuff(b):
        shin = (b.leftAnkle - b.leftAnkle * 0) + vec(0, 0.012, 0)
        return [disc(shin, (0, 1, 0) if t < 0.5 else (0, 0.35, 1), 0.027, 0.030)]
    return pose, parts, lambda b: [cable(pulleys[0], b.leftAnkle)], cuff


def torso_rotation(t):
    parts, pulleys = side_tower((0.74,), z=0.62)
    # The station stands on the body's right, so turn it a quarter.
    quarter = turn(-90)
    parts = [moved(p, quarter) for p in parts]
    start = quarter @ pulleys[0]
    twist = mix((-38,), (42,), t)[0]
    reach = turn(twist) @ vec(0, 0.735, 0.285)
    pose = dict(pelvis=(0, 0.470, 0), hips=(twist * 0.25, 2, 0), ribs=(twist, 4, 0), head=(twist * 0.6, 0, 0),
                leftFoot=dict(at=(0.110, 0.050, 0), knee=(0.25, 0, 1), toes=(0.35, -0.12, 1)),
                rightFoot=dict(at=(-0.110, 0.050, 0), knee=(-0.25, 0, 1), toes=(-0.35, -0.12, 1)),
                leftHand=dict(at=tuple(reach + turn(twist) @ vec(0.014, 0, 0)), elbow=(0.7, -1, 0), fist=True),
                rightHand=dict(at=tuple(reach - turn(twist) @ vec(0.014, 0, 0)), elbow=(-0.7, -1, 0), fist=True))
    return pose, parts, lambda b: [cable(start, (b.leftGrip + b.rightGrip) / 2)], \
        lambda b: [handle((b.leftGrip + b.rightGrip) / 2, (0, 1, 0), 0.09)]


def cable_crunch(t):
    parts, pulleys = side_tower((1.06,), z=0.52)
    pose = dict(pelvis=mix((0, 0.262, -0.050), (0, 0.235, -0.095), t), hips=(0, mix((6,), (30,), t)[0], 0),
                ribs=(0, mix((18,), (82,), t)[0], 0), head=(0, mix((26,), (108,), t)[0], 0),
                leftFoot=dict(at=(0.062, 0.036, -0.270), knee=(0, -1, 0.6), toes=(0, -0.05, -1)),
                rightFoot=dict(at=(-0.062, 0.036, -0.270), knee=(0, -1, 0.6), toes=(0, -0.05, -1)),
                leftHand=dict(at=(0.062, 0.205, 0.085), of="ribs", elbow=(0.5, -0.4, 1), fist=True),
                rightHand=dict(at=(-0.062, 0.205, 0.085), of="ribs", elbow=(-0.5, -0.4, 1), fist=True))
    return pose, parts, lambda b: [cable(pulleys[0], b.leftGrip), cable(pulleys[0], b.rightGrip)], \
        lambda b: []


def smith_bench(t):
    rail, high = -0.285, mix((0.560,), (0.385,), t)[0]
    rack = [bar((x, 0.018, rail - 0.03), (x, 0.96, rail - 0.03), 0.034) for x in (-0.43, 0.43)]
    rack += [bar((-0.447, 0.96, rail - 0.03), (0.447, 0.96, rail - 0.03), 0.034)]
    rack += [bar((x, 0.018, rail - 0.22), (x, 0.018, rail + 0.20), 0.034) for x in (-0.43, 0.43)]
    parts = [group(*rack)]
    parts += [group(box((0, 0.018, z), (0.20, 0.03, 0.05)), box((0, 0.09, z), (0.05, 0.15, 0.04))) for z in (-0.40, 0.03)]
    parts += [box((0, 0.185, -0.185), (0.150, 0.045, 0.56))]
    pose = dict(pelvis=(0, 0.268, 0.020), hips=(0, -90, 0), ribs=(0, -90, 0), head=(0, -90, 0),
                leftFoot=dict(at=(0.120, 0.050, 0.200), knee=(0.2, 1, 0.4)),
                rightFoot=dict(at=(-0.120, 0.050, 0.200), knee=(-0.2, 1, 0.4)),
                **hands((0.185, high - 0.012, rail), (1, -0.9, 0.35)))

    def barbell(b):
        y = (b.leftGrip[1] + b.rightGrip[1]) / 2
        z = b.leftGrip[2]
        return [tube((-0.56, y, z), (0.56, y, z), 0.010)] + [
            disc((x, y, z), (1, 0, 0), 0.115, 0.030) for x in (-0.50, 0.50)]
    return pose, parts, lambda b: [], barbell


def leg_press(t):
    slope = vec(0, 1, 1) / np.sqrt(2)
    hip = vec(0, 0.215, -0.010)
    reach = mix((0.285,), (0.420,), t)[0]
    foot = hip + slope * reach + vec(0, -0.004, 0.004)
    lift = vec(0, 1, -1) / np.sqrt(2)
    sled = hip + slope * (reach + 0.066)
    tilt = np.column_stack([vec(1, 0, 0), lift, slope])
    parts = [
        group(bar((0, 0.085, 0.130), (0, 0.735, 0.780), 0.032), bar((0, 0.735, 0.780), (0, 0.018, 0.780), 0.032),
              bar((0, 0.018, -0.46), (0, 0.018, 0.86), 0.032), bar((0, 0.018, -0.30), (0, 0.27, -0.30), 0.032)),
        box((0, 0.120, -0.005), (0.19, 0.050, 0.20), turn(0, -18, 0)),
        box((0, 0.300, -0.245), (0.19, 0.46, 0.045), turn(0, -47, 0)),
    ]
    parts += [box(sled, (0.30, 0.29, 0.030), tilt), box(sled + slope * 0.09 - lift * 0.11, (0.10, 0.05, 0.18), tilt)]
    parts += [disc(sled + slope * 0.105 - lift * 0.02 + vec(x, 0, 0), (1, 0, 0), 0.105, 0.030) for x in (-0.17, 0.17)]
    pose = dict(pelvis=tuple(hip), hips=(0, -38, 0), ribs=(0, -47, 0), head=(0, -30, 0),
                leftFoot=dict(at=tuple(foot + vec(0.070, 0, 0)), knee=(0.25, 1, -0.6), toes=(0, 1, -1)),
                rightFoot=dict(at=tuple(foot - vec(0.070, 0, 0)), knee=(-0.25, 1, -0.6), toes=(0, 1, -1)),
                **hands((0.135, 0.175, 0.020), (0.6, 0, -1)))
    return pose, parts, lambda b: [], lambda b: []


EXERCISES = {
    "standing-chest-press": (chest_press, (28, 14), {"chest": P, "shoulders.frontDelts": S, "triceps": S, "serratus": S, "abdominals": A}),
    "diverging-row": (row, (128, 8), {"middleBack": P, "lats": P, "biceps": S, "shoulders.rearDelts": S, "traps.lowerTraps": S, "rotatorCuff": A, "forearms": A}),
    "standing-shoulder-press": (shoulder_press, (14, 4), {"shoulders.frontDelts": P, "shoulders.sideDelts": P, "triceps": S, "traps.upperTraps": A, "serratus": A}),
    "cable-biceps-curl": (biceps_curl, (16, 4), {"biceps": P, "forearms": S}),
    "triceps-extension": (triceps_extension, (112, 6), dict(triceps=P, forearms=A)),
    "cable-lunge": (lunge, (64, 6), dict(quadriceps=P, glutes=P, hamstrings=S, adductors=S, calves=A, hipFlexors=A)),
    "standing-leg-curl": (leg_curl, (112, 6), dict(hamstrings=P, calves=S, glutes=A)),
    "torso-rotation": (torso_rotation, (0, 6), {"abdominals.obliques": P, "abdominals": S, "lowerBack": S, "shoulders": A}),
    "cable-crunch": (cable_crunch, (76, 6), dict(abdominals=P)),
    "smith-bench-press": (smith_bench, (32, 30), {"chest": P, "shoulders.frontDelts": S, "triceps": S}),
    "leg-press": (leg_press, (86, 5), dict(quadriceps=P, glutes=P, hamstrings=S, adductors=S, calves=A)),
}
