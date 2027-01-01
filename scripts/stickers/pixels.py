"""Draws the pixel stickers, each from shapes on a small grid: python scripts/stickers/pixels.py

Every shape is painted large, and then each square of the grid takes the color that fills most of it.
A dark line goes around the whole, and around the parts that ask for one.
"""
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

GRID, FINE, SIZE = 54, 10, 16  # squares across, steps in a square, and pixels of a square in the file
INK = "#15121B"
# From light to dark
LIME = ["#F0FF9E", "#C5EC5D", "#96C23A", "#5F8526"]
VIOLET = ["#C3A6FF", "#9166F2", "#6B43C9", "#452A8C"]
BLUE = ["#B5E9FF", "#5FBDF2", "#3590CF", "#22619B"]
DARK = ["#7C7990", "#4A4760", "#33304A", "#232034"]
PINK = ["#FFB0D8", "#F25BA5", "#C4377F", "#85225A"]
STEEL = ["#FFFFFF", "#D3D7E2", "#9CA2B5", "#656A80"]
TAN = ["#FFD69A", "#E8A456", "#B87434", "#7B491F"]


class Art:
    def __init__(self, tilt=0):
        self.n = GRID * FINE
        y, x = np.mgrid[0:self.n, 0:self.n] / self.n * 100 - 50 + 50 / self.n
        a = math.radians(tilt)
        self.x, self.y = x * math.cos(a) + y * math.sin(a), y * math.cos(a) - x * math.sin(a)
        self.colors, self.at = [None, INK], np.zeros((self.n, self.n), int)

    def paint(self, mask, color, line=False):
        if line:
            grown = Image.fromarray((mask * 255).astype("uint8")).filter(ImageFilter.MaxFilter(FINE * 2 + 1))
            self.at[np.array(grown) > 127] = 1
        if color not in self.colors:
            self.colors.append(color)
        self.at[mask] = self.colors.index(color)

    def tones(self, mask, ramp, u, line=False, steps=(-0.72, -0.28, 0.42)):
        """u runs from -1 on the lit side to 1 in the shade. A thin rim on the lit side is darker, as on anything round."""
        self.paint(mask, ramp[1], line)
        self.paint(mask & (u > steps[0]) & (u < steps[1]), ramp[0])
        self.paint(mask & (u > steps[2]), ramp[2])
        self.paint(mask & (u > 0.8), ramp[3])

    # Shapes, in hundredths of the picture from its middle
    def oval(self, x, y, rx, ry=None):
        return ((self.x - x) / rx) ** 2 + ((self.y - y) / (ry or rx)) ** 2 <= 1

    def box(self, x0, y0, x1, y1, r=0):
        dx = np.maximum(np.maximum(x0 + r - self.x, self.x - x1 + r), 0)
        dy = np.maximum(np.maximum(y0 + r - self.y, self.y - y1 + r), 0)
        inside = (self.x >= x0) & (self.x <= x1) & (self.y >= y0) & (self.y <= y1)
        return inside & (dx * dx + dy * dy <= r * r) if r else inside

    def stroke(self, points, width):
        mask = np.zeros_like(self.x, bool)
        for (ax, ay), (bx, by) in zip(points, points[1:]):
            dx, dy = bx - ax, by - ay
            t = np.clip(((self.x - ax) * dx + (self.y - ay) * dy) / (dx * dx + dy * dy or 1), 0, 1)
            mask |= (self.x - ax - t * dx) ** 2 + (self.y - ay - t * dy) ** 2 <= (width / 2) ** 2
        return mask

    def shape(self, points):
        mask = np.zeros_like(self.x, bool)
        for (ax, ay), (bx, by) in zip(points, points[1:] + points[:1]):
            if ay != by:
                mask ^= ((ay > self.y) != (by > self.y)) & (self.x < (bx - ax) * (self.y - ay) / (by - ay) + ax)
        return mask

    def turned(self, profile, x=0, bulge=3):
        """A round thing seen from a little above, such as a bottle. Gives the mask and u."""
        ys, rs = zip(*profile)
        below = self.y - bulge * np.sqrt(np.clip(1 - ((self.x - x) / rs[-1]) ** 2, 0, 1)) if bulge else self.y
        y = np.where(self.y > ys[-1] - bulge, np.maximum(below, ys[0]), self.y)
        r = np.interp(y, ys, rs, left=0, right=0)
        u = (self.x - x) / np.maximum(r, 0.01)
        return (np.abs(u) <= 1) & (r > 0), u

    def band(self, mask, u, y0, y1, bulge=3):
        y = self.y - bulge * np.sqrt(np.clip(1 - u * u, 0, 1))
        return mask & (y >= y0) & (y <= y1)

    def save(self, file):
        cells = self.at.reshape(GRID, FINE, GRID, FINE).transpose(0, 2, 1, 3).reshape(GRID, GRID, -1)
        counts = np.stack([(cells == k).sum(-1) for k in range(len(self.colors))], -1)
        small = np.where(counts[..., 0] > FINE * FINE / 2, 0, counts[..., 1:].argmax(-1) + 1)
        solid = np.pad(small > 0, 1)
        near = solid[:-2, 1:-1] | solid[2:, 1:-1] | solid[1:-1, :-2] | solid[1:-1, 2:]
        small[(small == 0) & near] = 1
        table = np.array([[0, 0, 0, 0]] + [[*bytes.fromhex(c[1:]), 255] for c in self.colors[1:]], "uint8")
        Image.fromarray(table[small]).resize((GRID * SIZE,) * 2, Image.NEAREST).save(file, optimize=True)


BOLT = [(3, -11), (-7, 2), (-1, 2), (-4, 11), (7, -3), (1, -3)]


def moved(points, x, y, k=1):
    return [(x + a * k, y + b * k) for a, b in points]


def body_scale():
    a = Art(-14)
    a.paint(a.box(-36, -31, 36, 41, 9), DARK[3], True)
    a.paint(a.box(-36, -37, 36, 35, 9), DARK[1], True)
    a.paint(a.box(-30, -31, 30, 29, 5), BLUE[1])
    a.paint(a.box(-30, -31, 30, 29, 5) & (a.x + a.y > 26), BLUE[2])
    a.paint(a.box(-30, -31, -26, 20, 2), BLUE[0])
    for i in range(4):
        for j in range(3):
            a.paint(a.oval(-18 + i * 12, -3 + j * 12, 2.9), BLUE[3])
    a.paint(a.box(-17, -31, 17, -13, 6), STEEL[0], True)
    a.paint(a.box(-17, -17, 17, -13, 2), STEEL[1])
    for x in (-11, 11):
        a.paint(a.box(x - 1, -29, x + 1, -24), DARK[1])
    a.paint(a.stroke([(-1, -15), (5, -27)], 3), PINK[1])
    return a


def punching_bag():
    a = Art(9)
    a.paint(a.oval(0, -42, 6) & ~a.oval(0, -42, 2.6), STEEL[1], True)
    for x in (-15, 15, 0):
        a.paint(a.stroke([(0, -37), (x, -19)], 5), TAN[1 if x < 1 else 2], True)
    body, u = a.turned([(-22, 18), (40, 18)], bulge=4)
    a.tones(body, VIOLET, u, True)
    a.paint(a.oval(0, -22, 18, 4), DARK[1])
    a.tones(a.band(body, u, 0, 13, 4), LIME, u)
    for y in (-1.5, 13):
        a.paint(a.band(body, u, y, y + 2, 4), INK)
    for x in (-16, 0, 16):
        a.paint(a.box(x - 3, -21, x + 3, -12), DARK[2 if x else 1], True)
    return a


def kettlebell():
    a = Art(10)
    ring = a.box(-23, -43, 23, 6, 17) & ~a.box(-13, -33, 13, 10, 9)
    a.paint(ring, DARK[1], True)
    a.paint(ring & (a.y < -38), DARK[0])
    a.paint(ring & (a.x > 17), DARK[2])
    for s in (-1, 1):
        a.paint(a.shape([(s * 24, -14), (s * 12, -14), (s * 10, 4), (s * 26, 4)]), LIME[1 if s < 0 else 2], True)
    ball = a.oval(0, 15, 30, 28)
    a.paint(ball, LIME[1], True)
    a.paint(ball & ~a.oval(-5, 9, 29, 27), LIME[2])
    a.paint(ball & ~a.oval(-8, 4, 33, 31), LIME[3])
    a.paint(a.oval(-13, 3, 7, 5), LIME[0])
    bolt = a.shape(moved(BOLT, 2, 18, 1.15))
    a.paint(bolt, DARK[2])
    return a


def stopwatch():
    a = Art(12)
    a.paint(a.oval(0, -38, 10) & ~a.oval(0, -38, 5.5), STEEL[1], True)
    a.paint(a.stroke([(24, -18), (31, -25)], 9), VIOLET[2], True)
    a.paint(a.box(-6, -35, 6, -20), VIOLET[3], True)
    a.paint(a.box(-10, -39, 10, -30, 2), VIOLET[1], True)
    a.paint(a.box(-10, -39, 10, -36), VIOLET[0])
    rim = a.oval(0, 9, 33)
    a.paint(rim, VIOLET[1], True)
    a.paint(rim & ~a.oval(-3, 5, 33), VIOLET[2])
    a.paint(rim & ~a.oval(-7, 0, 37), VIOLET[3])
    a.paint(rim & ~a.oval(3, 13, 34), VIOLET[0])
    a.paint(a.oval(0, 9, 23), DARK[3], True)
    a.paint(a.oval(0, 9, 23) & ~a.oval(3, 12, 23), DARK[2])
    for k in range(12):
        t = k * math.pi / 6
        a.paint(a.oval(18.5 * math.sin(t), 9 - 18.5 * math.cos(t), 1.7 if k % 3 else 2.5), STEEL[1])
    a.paint(a.stroke([(0, 9), (8, -6)], 4), LIME[1])
    a.paint(a.oval(0, 9, 4), LIME[0])
    return a


def gym_bag():
    a = Art(8)
    strap = a.box(-22, -37, 18, 12, 11) & ~a.box(-16, -31, 12, 20, 7)
    a.paint(strap, DARK[1], True)
    bag = a.box(-43, -15, 32, 31, 11)
    a.paint(bag, VIOLET[1], True)
    a.paint(bag & (a.y < -8), VIOLET[0])
    a.paint(bag & (a.y > 14), VIOLET[2])
    a.paint(bag & (a.y > 25), VIOLET[3])
    for x in (-19, 15):
        a.paint(a.box(x - 4, -16, x + 3, 32), DARK[1])
        a.paint(a.box(x + 1, -16, x + 3, 32), DARK[3])
    a.paint(a.box(-12, -4, 8, -1), INK)
    a.paint(a.box(-12, -4, -8, 3), STEEL[1])
    a.paint(a.oval(31, 8, 12, 23), LIME[1], True)
    a.paint(a.oval(31, 8, 12, 23) & ~a.oval(28, 4, 12, 23), LIME[2])
    a.paint(a.oval(28, -1, 3.5, 7), LIME[0])
    a.paint(a.box(-12, -41, 8, -31, 4), LIME[1], True)
    a.paint(a.box(-12, -34, 8, -31, 1), LIME[2])
    return a


def water_bottle():
    a = Art(11)
    a.paint(a.box(-6, -46, 6, -34, 4), DARK[1], True)
    a.paint(a.box(-4, -45, -1, -38), DARK[0])
    body, u = a.turned([(-22, 15), (-12, 21), (-4, 20), (3, 16), (10, 17), (18, 21), (39, 20)])
    a.tones(body, DARK, u, True)
    cap, v = a.turned([(-35, 12), (-32, 19), (-21, 20)])
    a.tones(cap, BLUE, v, True)
    a.paint(a.band(cap, v, -25, -23), BLUE[3])
    for y in (0, 5):
        a.paint(a.band(body, u, y - 1, y + 1), INK)
    drop = a.oval(-1, 27, 7.5) | a.shape([(-1, 11), (-7.5, 24), (5.5, 24)])
    a.paint(drop, BLUE[1], True)
    a.paint(drop & (a.x > 2), BLUE[2])
    a.paint(a.oval(-4, 26, 2, 3), BLUE[0])
    return a


def supplement_tub():
    a = Art(10)
    body, u = a.turned([(-24, 20), (-16, 29), (-10, 31), (36, 31), (39, 29)], bulge=4)
    a.tones(body, DARK, u, True)
    label = a.band(body, u, -7, 25, 4)
    a.tones(label, VIOLET, u)
    for y in (-8.5, 25):
        a.paint(a.band(body, u, y, y + 2, 4), INK)
    lid, v = a.turned([(-39, 25), (-24, 26)], bulge=4)
    a.tones(lid, BLUE, v, True)
    for k in range(-4, 5):
        a.paint(lid & (np.abs(v - k * 0.24) < 0.035) & (a.y > -34), BLUE[3])
    a.paint(a.oval(0, -39, 25, 4.5), BLUE[0], True)
    a.paint(a.oval(0, -38.5, 18, 2.4), BLUE[1])
    bolt = a.shape(moved(BOLT, -3, 12, 1.15))
    a.paint(bolt, LIME[1], True)
    a.paint(bolt & (a.y < 8), LIME[0])
    return a


def phone():
    a = Art(12)
    a.paint(a.box(-19, -42, 27, 43, 8), BLUE[3], True)
    a.paint(a.box(-25, -43, 21, 42, 8), BLUE[1], True)
    a.paint(a.box(-25, -43, -22, 42, 2) & a.box(-25, -43, 21, 42, 8), BLUE[0])
    a.paint(a.box(-20, -38, 16, 37, 5), DARK[3])
    a.paint(a.box(-20, -38, 16, 37, 5) & (a.x - a.y > 24), DARK[2])
    a.paint(a.box(-9, -38, 5, -33, 2), BLUE[1])
    heart = a.oval(-9, -9, 7.6) | a.oval(5, -9, 7.6) | a.shape([(-16.4, -7), (-2, -9), (12.4, -7), (12, -3), (-2, 12), (-16, -3)])
    a.paint(heart, PINK[1], True)
    a.paint(a.box(-3, -18, -1, -11), INK)
    a.paint(heart & (a.x - a.y * 0.4 > 9), PINK[2])
    a.paint(a.oval(-11, -11, 2.4), PINK[0])
    a.paint(a.stroke([(-17, -2), (-7, -2), (-4, -8), (1, 4), (4, -2), (13, -2)], 2.4), STEEL[0])
    a.paint(a.box(-13, 21, 9, 25), LIME[1])
    a.paint(a.box(-13, 28, 1, 31), STEEL[3])
    return a


def hand_gripper():
    a = Art(8)
    coil = a.oval(0, -27, 16) & ~a.oval(0, -27, 9.5)
    for s in (-1, 1):
        a.paint(a.stroke([(s * 11, -23), (s * 19, 4)], 5), STEEL[1 if s < 0 else 2], True)
    a.paint(coil, STEEL[1], True)
    a.paint(coil & ~a.oval(-2, -30, 16), STEEL[2])
    a.paint((np.hypot(a.x, a.y + 27) > 12) & (np.hypot(a.x, a.y + 27) < 13.6), STEEL[3])
    a.paint(a.oval(-8, -36, 3), STEEL[0])
    for s in (-1, 1):
        # Each handle leans outward.
        k = s * 0.17
        x = a.x - s * 21 - (a.y - 20) * k
        grip = (np.abs(x) < 8.5) & (a.y > -2) & (a.y < 43)
        a.tones(grip, DARK, x / 8.5, True)
        for y in (3, 36):
            a.paint(grip & (a.y > y) & (a.y < y + 3.2), BLUE[1])
        for y in (11, 17, 23, 29):
            a.paint(grip & (a.y > y) & (a.y < y + 1.9), INK)
    return a


def energy_drink():
    a = Art(10)
    body, u = a.turned([(-32, 9), (-28, 13), (-20, 17), (-13, 16), (-7, 12), (-3, 13), (4, 20), (41, 20)])
    a.tones(body, DARK, u, True)
    label = a.band(body, u, 8, 35)
    a.tones(label, VIOLET, u)
    for y in (6.5, 35):
        a.paint(a.band(body, u, y, y + 2), INK)
    cap, v = a.turned([(-45, 11), (-33, 12)], bulge=2)
    a.tones(cap, LIME, v, True)
    for k in (-2, -1, 0, 1, 2):
        a.paint(cap & (np.abs(v - k * 0.38) < 0.07) & (a.y > -41), LIME[3])
    bolt = a.shape(moved(BOLT, -1, 24, 1))
    a.paint(bolt, LIME[1], True)
    a.paint(bolt & (a.y < 20), LIME[0])
    return a


def calendar():
    a = Art(-7)
    a.paint(a.box(-34, -31, 38, 33, 5), STEEL[3], True)
    page = a.box(-38, -35, 34, 29, 5)
    a.paint(page, STEEL[0], True)
    a.paint(page & (a.y > 22), STEEL[1])
    a.paint(page & (a.y < -14), PINK[1])
    a.paint(page & (a.y < -29), PINK[0])
    a.paint(page & (a.y > -17) & (a.y < -14), PINK[2])
    for i in range(4):
        for j in range(3):
            done = (i, j) in ((0, 0), (2, 0), (1, 1))
            a.paint(a.box(-32 + i * 16, -9 + j * 12, -22 + i * 16, j * 12, 1), LIME[2] if done else DARK[1])
            if done:
                a.paint(a.box(-32 + i * 16, -9 + j * 12, -22 + i * 16, -3 + j * 12, 1), LIME[1])
    for x in (-20, 16):
        a.paint(a.box(x - 4, -43, x + 3, -24, 3), STEEL[2], True)
        a.paint(a.box(x - 4, -43, x - 1, -26, 1), STEEL[0])
    # The dumbbell in front, along its own line
    c, s = math.cos(0.42), math.sin(0.42)
    along, across = (a.x - 20) * c + (a.y - 25) * s, (a.y - 25) * c - (a.x - 20) * s
    a.paint((np.abs(along) < 12) & (np.abs(across) < 3.5), STEEL[1], True)
    for at, r, ramp in ((-12, 12, 1), (12, 12, 1), (-19, 8.5, 2), (19, 8.5, 2)):
        plate = (np.abs(along - at) < 4) & (np.abs(across) < r)
        a.paint(plate, VIOLET[ramp], True)
        a.paint(plate & (across < 4 - r), VIOLET[ramp - 1])
        a.paint(plate & (across > r - 5), VIOLET[3])
    return a


def jump_rope():
    a = Art(0)
    ring = [(2 + 23 * math.sin(t), -19 + 23 * math.cos(t)) for t in np.linspace(0, math.tau, 60)]
    left = [(-27, 14), (-26, 0), (-24.5, -12), (-20.5, -25), (-14, -35), (-4, -41)]
    right = [(24, 14), (25.5, 2), (25.5, -12), (24, -24)]
    for part in (ring, left, right):
        a.paint(a.stroke(part, 5.4), LIME[2], True)
    for part in (ring, left, right):
        a.paint(a.stroke([(x - 0.8, y - 0.8) for x, y in part], 2.4), LIME[1])
    for x0, lean in ((-27, -0.12), (24, 0.16)):
        x = a.x - x0 - (a.y - 16) * lean
        grip = (np.abs(x) < 6.5) & (a.y > 12) & (a.y < 46)
        a.tones(grip, BLUE, x / 6.5, True)
        for y in (29, 35, 41):
            a.paint(grip & (a.y > y) & (a.y < y + 1.9), BLUE[3])
        a.tones((np.abs(x) < 8) & (a.y > 11) & (a.y < 24), VIOLET, x / 8, True)
    return a


OBJECTS = {
    "body-scale": body_scale, "punching-bag": punching_bag, "kettlebell": kettlebell, "stopwatch": stopwatch,
    "gym-bag": gym_bag, "water-bottle": water_bottle, "supplement-tub": supplement_tub, "phone": phone,
    "hand-gripper": hand_gripper, "energy-drink": energy_drink, "calendar": calendar, "jump-rope": jump_rope,
}

if __name__ == "__main__":
    folder = Path(__file__).resolve().parents[2] / "assets/stickers"
    for name, draw in OBJECTS.items():
        draw().save(folder / f"pixel-{name}.png")
