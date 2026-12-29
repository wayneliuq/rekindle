"""Draws the black shapes of the band in which an epic card is summoned: game/art/summon/<card>.webp.

    python3 tools/make_summons.py [cards]

One function for each card, below. A picture is about as wide as the screen; x goes from 0 to 1 and y from 0 to 1.25. Its alpha is the shape,
and where its colour is white the sky's light shines through (eyes, cracks). game/play/summon.gdshader puts a moving sky behind it."""
import math, random, sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parents[1] / "game/art/summon"
W, H, OVER = 768, 960, 2
SIZE = W * OVER
TAU = math.tau


class Shape:
    """The picture that is being drawn."""

    def __init__(self, name):
        self.r = random.Random(name)
        self.body, self.light = (Image.new("L", (SIZE, H * OVER), 0) for _ in "ab")
        self.b, self.g = ImageDraw.Draw(self.body), ImageDraw.Draw(self.light)
        self.to = (0.0, 0.0, 1.0)  # what is drawn is moved there, and so much larger

    def poly(self, pts, v=255, pen=None):
        ox, oy, k = self.to
        (pen or self.b).polygon([((ox + x * k) * SIZE, (oy + y * k) * SIZE) for x, y in pts], fill=v)

    def curve(self, pts, v=255, rough=0.0, pen=None, closed=True):
        self.poly(self.rough(smooth(pts, closed), rough), v, pen)

    def both(self, half, v=255, rough=0.0, soft=True, at=0.5, pen=None):
        """A shape that is the same on both sides, given by its right half from top to bottom (x is from the middle)."""
        pts = [(at + x, y) for x, y in half] + [(at - x, y) for x, y in reversed(half)]
        self.poly(self.rough(smooth(pts) if soft else pts, rough), v, pen)

    def rough(self, pts, by):
        if not by: return pts
        pts = dense(pts, 0.006)
        a, b, c = (self.r.random() * 99 for _ in "abc")
        out = []
        for i, (x, y) in enumerate(pts):
            n = math.sin(i * 0.9 + a) + 0.7 * math.sin(i * 2.3 + b) + self.r.uniform(-1, 1) * 0.8
            m = math.sin(i * 0.7 + c) + self.r.uniform(-1, 1)
            out.append((x + m * by * 0.6, y + n * by * 0.6))
        return out

    def line(self, pts, w0, w1=None, v=255, pen=None, soft=True):
        """A stroke that narrows from w0 to w1."""
        w1 = w0 if w1 is None else w1
        pts = dense(smooth(pts, False) if soft and len(pts) > 2 else pts, 0.004)
        n = len(pts)
        left, right = [], []
        for i, (x, y) in enumerate(pts):
            (ax, ay), (bx, by) = pts[max(0, i - 1)], pts[min(n - 1, i + 1)]
            d = math.hypot(bx - ax, by - ay) or 1
            w = (w0 + (w1 - w0) * i / max(1, n - 1)) / 2
            left.append((x - (by - ay) / d * w, y + (bx - ax) / d * w))
            right.append((x + (by - ay) / d * w, y - (bx - ax) / d * w))
        self.poly(left + right[::-1], v, pen)
        for (x, y), w in ((pts[0], w0), (pts[-1], w1)): self.dot(x, y, w / 2, v, pen)

    def dot(self, x, y, r, v=255, pen=None, tall=1.0):
        ox, oy, k = self.to
        x, y, r = ox + x * k, oy + y * k, r * k
        (pen or self.b).ellipse([(x - r) * SIZE, (y - r * tall) * SIZE, (x + r) * SIZE, (y + r * tall) * SIZE], fill=v)

    def ring(self, x, y, r, w, tall=1.0, v=255):
        pts = [(x + math.cos(a / 90 * TAU) * r, y + math.sin(a / 90 * TAU) * r * tall) for a in range(91)]
        self.line(pts, w, w, v, soft=False)

    def ground(self, y, high=0.03, seed=0, bend=0.0, rough=0.003):
        """The land, from this height down. `bend` lifts its middle."""
        r = random.Random(seed)
        wave = [(r.uniform(2, 24), r.random() * 9, r.random()) for _ in range(9)]
        top = []
        for i in range(161):
            x = i / 160
            n = sum(math.sin(x * f + p) * a / (1 + f * 0.12) for f, p, a in wave) / 2
            top.append((x, y - n * high - bend * math.exp(-((x - 0.5) / 0.23) ** 2)))
        self.poly(self.rough(top, rough) + [(1.01, 1.26), (-0.01, 1.26)])
        return lambda x: top[min(160, max(0, round(x * 160)))][1]

    def man(self, x, y, h, spear=True, lean=0.0):
        """A small figure in a cloak, standing on y."""
        self.poly([(x - h * 0.17, y + 0.01), (x - h * 0.13 + lean, y - h * 0.72), (x + h * 0.13 + lean, y - h * 0.72), (x + h * 0.19, y + 0.01)])
        self.dot(x + lean * 1.2, y - h * 0.86, h * 0.125)
        if spear: self.line([(x + h * 0.24, y), (x + h * 0.24 + lean, y - h * 1.75)], h * 0.05, h * 0.035)
        if spear: self.poly([(x + h * 0.18 + lean, y - h * 1.7), (x + h * 0.24 + lean, y - h * 2.0), (x + h * 0.3 + lean, y - h * 1.7)])

    def flag(self, x, y, h, way=1):
        self.line([(x, y), (x, y - h)], 0.006, 0.004)
        w = h * 0.42 * way
        top = y - h * 0.97
        self.curve([(x, top), (x + w * 0.5, top + h * 0.05), (x + w, top - h * 0.01), (x + w * 0.8, top + h * 0.14), (x + w * 1.02, top + h * 0.27),
                    (x + w * 0.5, top + h * 0.31), (x, top + h * 0.26)])

    def tree(self, x, y, long, wide, up=-math.pi / 2, deep=8, spread=0.45, leaves=0.0, droop=0.0):
        """A branch, and the branches on it."""
        nx, ny = x + math.cos(up) * long, y + math.sin(up) * long
        self.line([(x, y), ((x + nx) / 2 + self.r.uniform(-1, 1) * long * 0.08, (y + ny) / 2), (nx, ny)], wide, wide * 0.7)
        if leaves and deep < 4:
            for _ in range(5): self.dot(nx + self.r.gauss(0, 1) * leaves, ny + self.r.gauss(0, 1) * leaves * 0.7, leaves * self.r.uniform(0.25, 0.6))
        if deep <= 0: return
        for side in (-1, 1) if self.r.random() < 0.8 else (-1, 0, 1):
            turn = up + side * spread * self.r.uniform(0.6, 1.3) + droop * math.cos(up)
            self.tree(nx, ny, long * self.r.uniform(0.68, 0.86), wide * 0.68, turn, deep - 1, spread, leaves, droop)

    def tower(self, x, y, w, top, roof="", teeth=4):
        """A tower of a castle, from the ground at y up to `top`."""
        self.poly([(x - w * 0.55, y), (x - w * 0.46, top), (x + w * 0.46, top), (x + w * 0.55, y)])
        self.poly([(x - w * 0.6, top + w * 0.22), (x - w * 0.6, top), (x + w * 0.6, top), (x + w * 0.6, top + w * 0.22), (x + w * 0.46, top + w * 0.36), (x - w * 0.46, top + w * 0.36)])
        if roof == "tip": self.poly([(x - w * 0.62, top), (x, top - w * 1.7), (x + w * 0.62, top)])
        else:
            step = w * 1.2 / (teeth * 2 - 1)
            for i in range(teeth): self.poly([(x - w * 0.6 + i * 2 * step + a * step, top - b * step * 1.2 + 0.001) for a, b in ((0, 0), (0, 1), (1, 1), (1, 0))])

    def star(self, x, y, r):
        self.poly([wheel(x, y, r if i % 2 == 0 else r * 0.3, TAU * i / 16) for i in range(16)])

    def window(self, x, y, h):
        self.poly([(x - h * 0.22, y), (x - h * 0.22, y - h * 0.7), (x, y - h), (x + h * 0.22, y - h * 0.7), (x + h * 0.22, y)], 255, self.g)

    def save(self, name):
        size = (W, H)
        a = np.asarray(self.body.filter(ImageFilter.GaussianBlur(0.8)).resize(size, Image.LANCZOS))
        g = np.asarray(self.light.filter(ImageFilter.GaussianBlur(0.8)).resize(size, Image.LANCZOS))
        OUT.mkdir(exist_ok=True)
        Image.fromarray(np.dstack([g, g, g, a])).save(OUT / (slug(name) + ".webp"), lossless=True, exact=True, method=6)


def slug(name): return "".join(c if c.isalnum() else "-" for c in name.lower())


def smooth(pts, closed=True, n=10):
    """A curve through all points."""
    p = list(pts)
    p = [p[-1]] + p + p[:2] if closed else [p[0]] + p + [p[-1]]
    out = []
    for i in range(1, len(p) - 2):
        a, b, c, d = p[i - 1:i + 3]
        for k in range(n):
            t = k / n
            out.append(tuple(0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in (0, 1)))
    return out if closed else out + [pts[-1]]


def dense(pts, step):
    out = []
    for (ax, ay), (bx, by) in zip(pts, pts[1:]):
        n = max(1, int(math.hypot(bx - ax, by - ay) / step))
        out += [(ax + (bx - ax) * i / n, ay + (by - ay) * i / n) for i in range(n)]
    return out + [pts[-1]]


def wheel(x, y, r, a): return x + math.cos(a) * r, y + math.sin(a) * r


# ---------------- the cards ----------------
def the_drowned_king(s):
    # a mantle of weed over wide shoulders
    s.both([(0.05, 0.40), (0.10, 0.435), (0.20, 0.47), (0.285, 0.53), (0.33, 0.66), (0.37, 0.85), (0.44, 1.27)], rough=0.004)
    s.both([(0.0, 0.17), (0.055, 0.185), (0.072, 0.25), (0.066, 0.32), (0.05, 0.37), (0.075, 0.45), (0.0, 0.62)])  # head and beard
    for x in range(-6, 7): s.line([(0.5 + x * 0.009, 0.36), (0.5 + x * 0.013, 0.47), (0.5 + x * 0.012 + s.r.uniform(-.01, .01), 0.56 + s.r.uniform(0, 0.07))], 0.02, 0.003)
    for x, h in ((-0.082, 0.10), (-0.045, 0.075), (0, 0.125), (0.045, 0.075), (0.082, 0.10)):  # the crown
        s.poly([(0.5 + x - 0.022, 0.215), (0.5 + x * 1.22, 0.195 - h), (0.5 + x + 0.022, 0.215)])
    s.poly([(0.415, 0.175), (0.585, 0.175), (0.576, 0.228), (0.424, 0.228)])
    for side in (-1, 1):  # spines on the shoulders, weed that hangs down
        for i in range(5):
            x = 0.5 + side * (0.16 + i * 0.032)
            s.line([(x, 0.50 + i * 0.012), (x + side * 0.03, 0.40 + i * 0.022), (x + side * (0.055 + i * 0.008), 0.33 + i * 0.045)], 0.022, 0.002)
        for i in range(9):
            x = 0.5 + side * (0.20 + i * 0.024)
            s.line([(x, 0.6 + i * 0.03), (x + side * 0.02, 0.78 + i * 0.02), (x + side * s.r.uniform(-0.01, 0.05), 0.95 + s.r.uniform(-.05, .1))], 0.018, 0.003)
        s.poly([(0.5 + side * 0.014, 0.268), (0.5 + side * 0.048, 0.252), (0.5 + side * 0.044, 0.274), (0.5 + side * 0.022, 0.281)], 255, s.g)
    s.line([(0.865, 1.27), (0.865, 0.14)], 0.019)  # his trident
    s.line([(0.795, 0.04), (0.785, 0.14), (0.805, 0.205), (0.865, 0.225), (0.925, 0.205), (0.945, 0.14), (0.935, 0.04)], 0.015)
    s.line([(0.865, 0.23), (0.865, 0.02)], 0.015)
    for x, y in ((0.795, 0.045), (0.865, 0.02), (0.935, 0.045)): s.poly([(x - 0.022, y + 0.045), (x, y - 0.045), (x + 0.022, y + 0.045)])
    s.curve([(0.70, 0.56), (0.80, 0.60), (0.86, 0.57), (0.892, 0.60), (0.885, 0.66), (0.82, 0.70), (0.74, 0.74)])


def sun_colossus(s):
    s.ground(0.98, 0.05, 4)
    s.both([(0.05, 0.40), (0.13, 0.425), (0.215, 0.45), (0.235, 0.52), (0.185, 0.60), (0.145, 0.72), (0.155, 0.80), (0.17, 1.02), (0.05, 1.04), (0.03, 0.86), (0.0, 0.84)], soft=False)
    s.both([(0.0, 0.245), (0.05, 0.255), (0.06, 0.32), (0.05, 0.385), (0.06, 0.42), (0.0, 0.44)], soft=False)  # the head
    for i in range(17):  # a crown of rays
        a = math.pi + math.pi * i / 16
        far = 0.205 if i % 2 == 0 else 0.15
        s.poly([wheel(0.5, 0.31, 0.075, a - 0.075), wheel(0.5, 0.31, far, a), wheel(0.5, 0.31, 0.075, a + 0.075)])
    s.ring(0.5, 0.31, 0.092, 0.017)
    # one arm lifts up to the sun, the other rests on a hammer
    s.line([(0.69, 0.475), (0.80, 0.40)], 0.088, 0.07); s.line([(0.80, 0.40), (0.845, 0.20)], 0.066, 0.052)
    s.dot(0.848, 0.205, 0.036); s.line([(0.80, 0.175), (0.815, 0.205), (0.85, 0.22), (0.885, 0.205), (0.90, 0.175)], 0.022, 0.018)
    s.dot(0.85, 0.125, 0.062); s.dot(0.85, 0.125, 0.056, 255, s.g)  # it holds a sun
    for i in range(14): s.poly([wheel(0.85, 0.125, 0.066, TAU * (i - .2) / 14), wheel(0.85, 0.125, 0.115 if i % 2 else 0.092, TAU * i / 14), wheel(0.85, 0.125, 0.066, TAU * (i + .2) / 14)])
    s.line([(0.31, 0.475), (0.235, 0.62)], 0.09, 0.066); s.line([(0.235, 0.62), (0.25, 0.76)], 0.066, 0.05)
    s.line([(0.24, 0.72), (0.24, 1.02)], 0.026); s.poly([(0.15, 0.90), (0.33, 0.90), (0.34, 1.02), (0.14, 1.02)])
    for side in (-1, 1): s.poly([(0.5 + side * 0.012, 0.326), (0.5 + side * 0.040, 0.318), (0.5 + side * 0.038, 0.333), (0.5 + side * 0.014, 0.338)], 255, s.g)
    s.poly([(0.5, 0.52), (0.525, 0.56), (0.5, 0.61), (0.475, 0.56)], 255, s.g)
    for pts in ([(0.5, 0.61), (0.51, 0.68), (0.49, 0.74), (0.5, 0.81)], [(0.525, 0.56), (0.585, 0.54), (0.62, 0.50)], [(0.475, 0.56), (0.42, 0.55), (0.385, 0.50)]):
        s.line(pts, 0.007, 0.002, 255, s.g, soft=False)
    for x in (0.04, 0.09, 0.62, 0.67, 0.73, 0.93): s.man(x, 1.0, 0.05, False)


def the_warwolf(s):
    # it stands on a crag and howls
    s.curve([(-0.05, 1.27), (0.0, 0.98), (0.10, 0.90), (0.22, 0.87), (0.40, 0.835), (0.62, 0.825), (0.76, 0.85), (0.80, 0.90), (0.88, 1.0), (1.05, 1.10), (1.05, 1.3)], rough=0.006)
    wolf = [(0.700, 0.120), (0.722, 0.128), (0.712, 0.150), (0.690, 0.185), (0.700, 0.205), (0.684, 0.232), (0.655, 0.262), (0.668, 0.320), (0.700, 0.400), (0.708, 0.480),
            (0.690, 0.560), (0.680, 0.640), (0.690, 0.740), (0.700, 0.810), (0.735, 0.828), (0.735, 0.850), (0.645, 0.850), (0.635, 0.740), (0.610, 0.640),
            (0.560, 0.610), (0.480, 0.605), (0.420, 0.600), (0.395, 0.660), (0.350, 0.710), (0.352, 0.770), (0.375, 0.830), (0.410, 0.848), (0.405, 0.870), (0.320, 0.870), (0.300, 0.780),
            (0.285, 0.700), (0.300, 0.610), (0.290, 0.540), (0.250, 0.590), (0.205, 0.690), (0.150, 0.770), (0.105, 0.790), (0.110, 0.720), (0.150, 0.610), (0.210, 0.500),
            (0.280, 0.435), (0.370, 0.410), (0.460, 0.385), (0.520, 0.320), (0.545, 0.255), (0.530, 0.215), (0.545, 0.190), (0.590, 0.205), (0.625, 0.180), (0.660, 0.150)]
    s.curve(wolf, rough=0.0025)
    s.poly([(0.700, 0.205), (0.742, 0.165), (0.750, 0.178), (0.715, 0.222), (0.682, 0.236)])  # the lower jaw
    for i in range(34):  # its mane
        k = i / 33
        x, y = 0.545 - 0.30 * k ** 1.3, 0.23 + 0.225 * min(1, k * 1.35) ** 0.8
        s.line([(x + 0.03, y + 0.03), (x - 0.025, y + 0.004), (x - 0.05 - s.r.uniform(0, 0.02), y + 0.028)], 0.03, 0.002)
    for i in range(9): s.line([(0.66 + i * 0.004, 0.30 + i * 0.025), (0.70 + i * 0.002, 0.34 + i * 0.026), (0.705, 0.375 + i * 0.026)], 0.025, 0.002)
    s.line([(0.62, 0.56), (0.575, 0.69), (0.575, 0.79), (0.545, 0.838)], 0.085, 0.036)  # the far legs
    s.line([(0.35, 0.56), (0.43, 0.67), (0.405, 0.77), (0.45, 0.848)], 0.095, 0.034)
    s.poly([(0.632, 0.176), (0.652, 0.168), (0.647, 0.182)], 255, s.g)


def grand_muster(s):
    at = s.ground(0.76, 0.02, 3, 0.10)
    for i in range(23):
        x = 0.02 + i * 0.0436
        s.man(x, at(x) + 0.01, 0.085 + s.r.uniform(-.006, .006))
    for x, h, way in ((0.10, 0.33, -1), (0.27, 0.42, -1), (0.73, 0.42, 1), (0.90, 0.33, 1)): s.flag(x, at(x), h, way)
    # their captain on a horse that rears
    s.curve([(0.455, 0.60), (0.43, 0.52), (0.44, 0.455), (0.485, 0.42), (0.53, 0.385), (0.555, 0.325), (0.575, 0.29), (0.60, 0.285), (0.64, 0.315), (0.655, 0.34), (0.635, 0.35),
             (0.605, 0.345), (0.60, 0.40), (0.59, 0.46), (0.56, 0.51), (0.525, 0.55), (0.52, 0.61), (0.49, 0.63)])
    for pts in ([(0.47, 0.60), (0.435, 0.64), (0.445, 0.69)], [(0.505, 0.59), (0.51, 0.65), (0.485, 0.69)], [(0.58, 0.46), (0.635, 0.45), (0.645, 0.495)], [(0.57, 0.49), (0.62, 0.50), (0.625, 0.545)]): s.line(pts, 0.03, 0.014)
    s.line([(0.45, 0.50), (0.39, 0.51), (0.36, 0.60), (0.375, 0.64)], 0.03, 0.004)
    s.curve([(0.475, 0.46), (0.47, 0.38), (0.485, 0.33), (0.515, 0.325), (0.53, 0.37), (0.53, 0.44), (0.51, 0.48)])
    s.curve([(0.48, 0.34), (0.42, 0.40), (0.37, 0.42), (0.34, 0.47), (0.41, 0.48), (0.47, 0.45)])  # a cloak
    s.dot(0.503, 0.30, 0.023); s.line([(0.503, 0.285), (0.47, 0.265), (0.445, 0.285)], 0.014, 0.002)
    s.line([(0.51, 0.36), (0.555, 0.29), (0.565, 0.22)], 0.022, 0.014); s.line([(0.562, 0.24), (0.60, 0.06)], 0.013, 0.002); s.line([(0.548, 0.215), (0.585, 0.222)], 0.009)
    at = s.ground(0.93, 0.02, 9)
    for i in range(12):
        x = 0.03 + i * 0.086
        s.man(x, at(x) + 0.02, 0.15 + s.r.uniform(-.01, .01))


def moonwheel(s):
    at = s.ground(0.92, 0.015, 5)
    x, y, r = 0.5, 0.50, 0.30
    s.ring(x, y, r, 0.030); s.ring(x, y, r * 0.86, 0.010)
    horn = [wheel(x, y, r * 0.84, math.radians(d)) for d in range(35, 326, 6)]  # its hub is a moon
    s.poly(horn + [wheel(x + 0.085, y, r * 0.645, math.radians(d)) for d in range(318, 41, -6)])
    for i in range(12):
        a = TAU * i / 12
        s.line([wheel(x, y, r * 0.84, a), wheel(x, y, r, a)], 0.014)
        s.curve([wheel(x, y, r * 0.98, a - 0.06), wheel(x, y, r * 1.24, a - 0.10), wheel(x, y, r * 1.27, a + 0.10), wheel(x, y, r * 1.14, a + 0.05), wheel(x, y, r * 1.0, a + 0.12)])
        for k in range(3): s.line([wheel(x, y, r * 1.2, a), (wheel(x, y, r * 1.2, a)[0] + k * 0.012 - 0.012, wheel(x, y, r * 1.2, a)[1] + 0.05 + s.r.uniform(0, .07))], 0.006, 0.0015)
    s.star(x + 0.075, y, 0.055)
    for side in (-1, 1): s.poly([(x + side * 0.38, 0.62), (x + side * 0.44, 0.62), (x + side * 0.47, 1.0), (x + side * 0.35, 1.0)])
    s.tower(0.09, 0.96, 0.085, 0.60, "tip"); s.tower(0.91, 0.96, 0.085, 0.60, "tip")
    s.window(0.09, 0.71, 0.035); s.window(0.91, 0.71, 0.035)


def links(s, pts, size, w):
    """A chain along a line."""
    pts = dense(smooth(pts, False), size * 1.5)
    for i, ((ax, ay), (bx, by)) in enumerate(zip(pts, pts[1:])):
        a, x, y = math.atan2(by - ay, bx - ax), (ax + bx) / 2, (ay + by) / 2
        flat = 0.62 if i % 2 == 0 else 0.0
        ring = [(math.cos(t / 40 * TAU) * size, math.sin(t / 40 * TAU) * size * flat) for t in range(41)]
        s.line([(x + p * math.cos(a) - q * math.sin(a), y + p * math.sin(a) + q * math.cos(a)) for p, q in ring], w, w, soft=False)


def linchpin(s):
    s.ground(1.0, 0.03, 2)
    s.poly([(0.462, 0.28), (0.538, 0.28), (0.545, 0.90), (0.5, 1.02), (0.455, 0.90)])
    s.poly([(0.40, 0.30), (0.42, 0.25), (0.58, 0.25), (0.60, 0.30), (0.58, 0.345), (0.42, 0.345)])
    s.ring(0.5, 0.17, 0.085, 0.036)
    links(s, [(0.5, 0.42), (0.68, 0.36), (0.86, 0.18), (1.04, -0.04)], 0.054, 0.0165)
    links(s, [(0.5, 0.42), (0.32, 0.36), (0.14, 0.18), (-0.04, -0.04)], 0.054, 0.0165)
    links(s, [(0.5, 0.60), (0.70, 0.66), (0.88, 0.62), (1.05, 0.50)], 0.062, 0.019)
    links(s, [(0.5, 0.60), (0.30, 0.66), (0.12, 0.62), (-0.05, 0.50)], 0.062, 0.019)
    links(s, [(0.5, 0.78), (0.70, 0.90), (0.90, 0.95), (1.05, 0.93)], 0.07, 0.022)
    links(s, [(0.5, 0.78), (0.30, 0.90), (0.10, 0.95), (-0.05, 0.93)], 0.07, 0.022)
    for y in (0.50, 0.55, 0.69, 0.74): s.line([(0.475, y), (0.525, y + 0.012)], 0.006, 0.006, 255, s.g)


def crown_gear(s):
    s.ground(1.0, 0.02, 6)
    # a crown whose band is a gear, over the hands that reach for it
    s.poly([(0.5 + 0.27 * math.cos(i / 40 * TAU) * (1 + 0), 0.60 + 0.062 * math.sin(i / 40 * TAU)) for i in range(41)])
    s.poly([(0.23, 0.60), (0.215, 0.46), (0.785, 0.46), (0.77, 0.60)])
    s.poly([(0.5 + 0.285 * math.cos(i / 40 * TAU), 0.46 + 0.05 * math.sin(i / 40 * TAU)) for i in range(41)])
    for i in range(11):
        k = math.cos(math.pi * i / 10)
        x, y, w = 0.5 + 0.275 * k, 0.615 + 0.055 * math.sin(math.pi * i / 10), 0.012 + 0.018 * math.sin(math.pi * i / 10)
        s.poly([(x - w, y - 0.03), (x - w * 0.8, y + 0.04), (x + w * 0.8, y + 0.04), (x + w, y - 0.03)])
    for i, h in zip(range(5), (0.17, 0.22, 0.30, 0.22, 0.17)):
        x = 0.5 + (i - 2) * 0.135
        s.poly([(x - 0.062, 0.47), (x - 0.012 + (i - 2) * 0.012, 0.47 - h), (x + 0.012 + (i - 2) * 0.012, 0.47 - h), (x + 0.062, 0.47)])
        s.dot(x + (i - 2) * 0.012, 0.46 - h, 0.025)
        s.poly([(x, 0.42), (x + 0.02, 0.46 + 0.02), (x, 0.52 + 0.01), (x - 0.02, 0.46 + 0.02)], 255, s.g)
    for x, y, lean in ((0.12, 0.80, 0.08), (0.30, 0.76, 0.03), (0.50, 0.79, 0.0), (0.70, 0.76, -0.03), (0.88, 0.80, -0.08)): hand(s, x, y, lean, 0.15)


def hand(s, x, y, lean, size):
    """An arm that reaches up, y being its wrist."""
    s.line([(x - lean * 2.2, 1.28), (x - lean, y + 0.16), (x, y)], size * 0.62, size * 0.36)
    up = -math.pi / 2 + lean * 3
    s.curve([(x - size * 0.2, y + size * 0.1), (x - size * 0.27 + lean * .2, y - size * 0.3), (x + size * 0.27 + lean * .2, y - size * 0.3), (x + size * 0.2, y + size * 0.1)])
    for i in range(4):
        a = up + (i - 1.5) * 0.26
        px, py = wheel(x + lean * 0.2 + (i - 1.5) * size * 0.14, y - size * 0.25, 0, 0)
        j = wheel(px, py, size * 0.34, a)
        s.line([(px, py), j, wheel(*j, size * (0.26 if i in (1, 2) else 0.2), a - (i - 1.5) * 0.24)], size * 0.13, size * 0.07)
    side = 1 if x < 0.5 else -1
    s.line([(x + side * size * 0.15, y), (x + side * size * 0.42, y - size * 0.2), (x + side * size * 0.45, y - size * 0.42)], size * 0.14, size * 0.07)


def the_great_fountain(s):
    s.ground(1.0, 0.015, 7)
    s.both([(0.012, 0.22), (0.02, 0.30), (0.014, 0.40), (0.03, 0.44), (0.02, 0.50), (0.04, 0.58), (0.03, 0.66), (0.06, 0.74), (0.05, 0.86), (0.13, 1.02)])
    for y, w in ((0.36, 0.085), (0.55, 0.17), (0.80, 0.30)):
        s.both([(w, y), (w * 1.05, y + 0.012), (w * 0.8, y + 0.05), (w * 0.35, y + 0.08), (0.0, y + 0.10)], soft=False)
    s.poly([(0.10, 0.99), (0.14, 0.93), (0.86, 0.93), (0.90, 0.99), (0.95, 1.1), (0.05, 1.1)])
    for side in (-1, 1):  # sea horses hold up the middle bowl
        x = lambda v: 0.5 + side * v
        s.line([(x(0.07), 0.83), (x(0.14), 0.79), (x(0.155), 0.73), (x(0.115), 0.685), (x(0.125), 0.64)], 0.045, 0.026)
        s.line([(x(0.12), 0.645), (x(0.165), 0.665)], 0.03, 0.014)
        for i in range(4): s.line([(x(0.12), 0.65 + i * 0.03), (x(0.085), 0.635 + i * 0.03)], 0.016, 0.002)
        for i in range(8):  # water that falls in arcs
            far, high = 0.05 + i * 0.045, 0.06 + i * 0.012
            s.line([(x(t * far / 10), 0.21 - high * math.sin(t / 10 * math.pi * 0.62) * 1.25 + (t / 10) ** 3 * (0.10 + i * 0.075)) for t in range(11)], 0.004, 0.0075)
    s.dot(0.5, 0.20, 0.018)
    s.r.seed(3)
    for _ in range(90):
        a = s.r.uniform(-0.36, 0.36)
        s.dot(0.5 + a, 0.16 + a * a * 2.2 + s.r.uniform(-0.05, 0.22), s.r.uniform(0.0015, 0.0045))


def glass_obelisk(s):
    at = s.ground(0.92, 0.04, 8, 0.05)
    s.poly([(0.435, 0.97), (0.455, 0.20), (0.50, 0.08), (0.545, 0.20), (0.575, 0.97)])
    s.poly([(0.505, 0.115), (0.538, 0.205), (0.550, 0.52), (0.515, 0.47)], 90, s.g)
    s.poly([(0.462, 0.42), (0.510, 0.50), (0.552, 0.55), (0.563, 0.90), (0.500, 0.72)], 45, s.g)
    for pts in ([(0.5, 0.10), (0.509, 0.24), (0.497, 0.40), (0.518, 0.50), (0.505, 0.66), (0.52, 0.80), (0.50, 0.93)], [(0.518, 0.50), (0.552, 0.55)], [(0.497, 0.40), (0.458, 0.36)]): s.line(pts, 0.006, 0.003, 255, s.g, soft=False)
    for i in range(26):  # shards that hang in the air around it
        a, d = s.r.random() * TAU, s.r.uniform(0.16, 0.46)
        x, y, h, t = 0.5 + math.cos(a) * d, 0.47 + math.sin(a) * d * 0.95, s.r.uniform(0.012, 0.045), s.r.uniform(-0.6, 0.6)
        s.poly([(x + (p * math.cos(t) - q * math.sin(t)) * h, y + (p * math.sin(t) + q * math.cos(t)) * h) for p, q in ((0, -1.3), (0.38, -0.2), (0.1, 1.1), (-0.32, 0.1))])
    for x, y, h, w, t in ((0.12, 0.98, 0.26, 0.05, -0.18), (0.22, 0.98, 0.17, 0.045, 0.1), (0.32, 0.97, 0.13, 0.04, -0.1), (0.70, 0.97, 0.15, 0.045, 0.14), (0.80, 0.98, 0.22, 0.05, -0.06), (0.92, 0.98, 0.30, 0.06, 0.16)):
        s.poly([(x - w, y + .1), (x - w * 0.8 + t * h, y - h * 0.8), (x + t * h * 1.2, y - h), (x + w * 0.8 + t * h, y - h * 0.7), (x + w, y + .1)])


def sun_altar(s):
    s.ground(0.97, 0.015, 3)
    for i in range(7):
        w, y = 0.17 + i * 0.05, 0.62 + i * 0.055
        s.poly([(0.5 - w, y), (0.5 + w, y), (0.5 + w + 0.012, y + 0.06), (0.5 - w - 0.012, y + 0.06)])
    s.poly([(0.43, 0.62), (0.57, 0.62), (0.66, 1.0), (0.34, 1.0)])
    for i in range(12): s.line([(0.432 - i * 0.0072, 0.645 + i * 0.03), (0.568 + i * 0.0072, 0.645 + i * 0.03)], 0.0035, 0.0035, 110, s.g)
    s.man(0.5, 0.625, 0.17, False)  # a priest lifts up a disc
    for side in (-1, 1): s.line([(0.5 + side * 0.018, 0.51), (0.5 + side * 0.05, 0.455), (0.5 + side * 0.035, 0.385)], 0.021, 0.013)
    s.ring(0.5, 0.33, 0.052, 0.014)
    for i in range(12): s.line([wheel(0.5, 0.33, 0.05, TAU * i / 12), wheel(0.5, 0.33, 0.078, TAU * i / 12)], 0.012, 0.002)
    for side in (-1, 1):
        for x, y, h in ((0.31, 0.79, 0.42), (0.435, 0.90, 0.60)):
            cx = 0.5 + side * x
            s.poly([(cx - 0.035, y + .02), (cx - 0.026, y - h), (cx + 0.026, y - h), (cx + 0.035, y + .02)])
            s.poly([(cx - 0.045, y - h), (cx, y - h - 0.055), (cx + 0.045, y - h)])
        for x in (0.20, 0.245): s.man(0.5 + side * x, 0.735 + (x - .2) * 1.2, 0.085, True)
    for x in (0.06, 0.13, 0.20, 0.28, 0.72, 0.80, 0.87, 0.94): s.man(x, 1.02, 0.09, False, 0.0)


def rim(s, inner, rough, seed, middle=(0.5, 0.42)):
    """Rock all around, with an opening in the middle that `inner` gives by its angle."""
    r = random.Random(seed)
    hole = [wheel(*middle, inner(a / 240 * TAU) + r.uniform(-1, 1) * rough, a / 240 * TAU) for a in range(240)]
    s.poly([(-.02, -.02), (1.02, -.02), (1.02, 1.28), (-.02, 1.28)])
    s.poly(hole, 0)


def crystal(s, x, y, a, h, w):
    c, d = math.cos(a), math.sin(a)
    s.poly([(x + p * c * h - q * d * w, y + p * d * h + q * c * w) for p, q in ((-0.3, -0.8), (0.72, -1), (1, -0.1), (0.8, 0.9), (-0.3, 0.8))])
    s.poly([(x + p * c * h - q * d * w, y + p * d * h + q * c * w) for p, q in ((0.0, -0.2), (0.74, -0.75), (0.95, -0.1), (0.7, 0.1))], 85, s.g)


def motherlode(s):
    rim(s, lambda a: 0.43 + 0.04 * math.sin(a * 3 + 1) + 0.03 * math.sin(a * 7), 0.012, 4, (0.5, 0.47))
    for i in range(30):
        a = TAU * i / 30 + s.r.uniform(-.08, .08)
        if 0.12 < i / 30 < 0.38: continue
        x, y = wheel(0.5, 0.47, 0.47, a)
        crystal(s, x, y, math.atan2(0.47 - y, 0.5 - x) + s.r.uniform(-.3, .3), s.r.uniform(0.09, 0.19), s.r.uniform(0.014, 0.028))
    s.poly([(-.02, -.02), (1.02, -.02), (1.02, 0.05), (0.62, 0.07), (0.5, 0.05), (0.38, 0.075), (-.02, 0.05)])
    at = s.ground(0.90, 0.03, 4, 0.07)
    for a, h, w in ((-1.57, 0.44, 0.055), (-1.95, 0.30, 0.042), (-1.2, 0.32, 0.042), (-2.35, 0.21, 0.036), (-0.82, 0.21, 0.036)): crystal(s, 0.5, 0.86, a, h, w)
    s.man(0.23, at(0.23) + .01, 0.085, False); s.man(0.30, at(0.30) + .01, 0.08, False)
    s.line([(0.245, 0.83), (0.27, 0.75)], 0.006); s.line([(0.245, 0.765), (0.295, 0.745)], 0.009, 0.003)


def white_silence(s):
    at = s.ground(0.93, 0.02, 5)
    for x, h, lean in ((0.08, 0.26, 0.02), (0.22, 0.33, 0.03), (0.38, 0.29, 0.02), (0.52, 0.40, 0.04), (0.68, 0.30, 0.02), (0.82, 0.35, 0.03), (0.95, 0.27, 0.02)):  # an army, frozen as it stood
        y = at(x) + 0.02
        s.curve([(x - h * 0.27, y + 0.02), (x - h * 0.19, y - h * 0.40), (x - h * 0.17 + lean, y - h * 0.72), (x - h * 0.10 + lean, y - h * 0.93), (x + lean * 1.3, y - h * 1.03), (x + h * 0.10 + lean, y - h * 0.92),
                 (x + h * 0.17 + lean, y - h * 0.72), (x + h * 0.21, y - h * 0.40), (x + h * 0.29, y + 0.02)], rough=0.003)
        if x not in (0.38, 0.82):
            s.line([(x + h * 0.30, y), (x + h * 0.30 + lean, y - h * 1.45)], 0.010)
            s.poly([(x + h * 0.24 + lean, y - h * 1.40), (x + h * 0.30 + lean, y - h * 1.66), (x + h * 0.36 + lean, y - h * 1.40)])
        for side in (-1, 1): s.dot(x + lean + side * h * 0.035, y - h * 0.86, h * 0.014, 200, s.g)
        for i in range(7):
            u = x + s.r.uniform(-0.11, 0.11) * h * 1.3
            v = y - h * s.r.uniform(0.25, 0.7)
            s.poly([(u - 0.010, v), (u + 0.010, v), (u + 0.001, v + s.r.uniform(0.05, 0.11))])
        s.poly([(x - h * 0.45, y + 0.03), (x - h * 0.2, y - h * 0.10), (x + h * 0.2, y - h * 0.07), (x + h * 0.5, y + 0.03)])
    s.poly([(-.02, -.02), (1.02, -.02), (1.02, 0.03), (-.02, 0.03)])
    for i in range(30):  # icicles over them
        x = i / 29
        h = 0.05 + 0.24 * abs(x - 0.5) ** 1.1 * 2 * s.r.uniform(0.4, 1.3) + s.r.uniform(0, 0.05)
        s.poly([(x - 0.028, -0.02), (x + 0.028, -0.02), (x + 0.004, h), (x - 0.002, h)])


def open_shaft(s):
    # from the bottom of the shaft: the light is far up, and they fall
    rim(s, lambda a: 0.36 + 0.02 * math.sin(a * 5) + 0.015 * math.sin(a * 11 + 2), 0.010, 6, (0.5, 0.40))
    for i in range(16):
        a = TAU * i / 16 + 0.1
        s.line([wheel(0.5, 0.40, 0.42, a), wheel(0.5, 0.40, 0.315 + s.r.uniform(-0.02, 0.02), a + 0.03)], 0.034, 0.022)
    s.ring(0.5, 0.40, 0.335, 0.013)
    s.line([(0.44, 0.70), (0.465, 0.05)], 0.010); s.line([(0.52, 0.70), (0.525, 0.05)], 0.010)  # a ladder that ends in the air
    for i in range(6): s.line([(0.463 - i * 0.004, 0.10 + i * 0.052), (0.525, 0.10 + i * 0.052)], 0.007)
    s.poly([(0.42, 0.40), (0.56, 0.385), (0.56, 0.75), (0.40, 0.75)], 0)
    for x, y, h, a in ((0.33, 0.33, 0.16, 0.6), (0.66, 0.27, 0.12, -0.9), (0.60, 0.53, 0.23, 2.5), (0.37, 0.61, 0.13, -2.2), (0.47, 0.44, 0.08, 1.4)): faller(s, x, y, h, a)
    s.ground(1.02, 0.05, 6)
    for i in range(15):
        x = i / 14 + s.r.uniform(-.02, .02)
        s.poly([(x - 0.035, 1.1), (x + s.r.uniform(-.02, .02), 0.98 - 0.16 * abs(x - 0.5) - s.r.uniform(0, 0.08)), (x + 0.035, 1.1)])


def faller(s, x, y, h, a):
    c, d = math.cos(a), math.sin(a)
    to = lambda p: (x + (p[0] * c - p[1] * d) * h, y + (p[0] * d + p[1] * c) * h)
    s.poly([to(p) for p in ((-0.14, -0.2), (0.14, -0.2), (0.11, 0.18), (-0.11, 0.18))])
    s.dot(*to((0.02, -0.33)), h * 0.10)
    for pts in ([(-0.12, -0.18), (-0.30, -0.30), (-0.36, -0.52)], [(0.12, -0.18), (0.33, -0.16), (0.44, -0.34)], [(-0.07, 0.15), (-0.20, 0.36), (-0.12, 0.56)], [(0.07, 0.15), (0.20, 0.33), (0.36, 0.44)]):
        s.line([to(p) for p in pts], h * 0.095, h * 0.05)


def castle(s, y, k=1.0):
    for x, w, top, roof in ((0.10, 0.10, 0.66, ""), (0.25, 0.11, 0.52, "tip"), (0.40, 0.13, 0.44, ""), (0.56, 0.14, 0.30, "tip"), (0.71, 0.11, 0.48, ""), (0.86, 0.12, 0.60, "tip")):
        s.tower(x, y, w, top, roof)
        s.window(x, top + 0.12, 0.04); s.window(x + 0.012, top + 0.23, 0.035)
    s.poly([(-0.02, 1.3), (-0.02, 0.86), (0.04, 0.86), (0.04, 0.76), (0.94, 0.74), (0.94, 0.86), (1.02, 0.86), (1.02, 1.3)])
    for i in range(18): s.poly([(0.04 + i * 0.05 + a, 0.765 - b) for a, b in ((0, 0), (0, 0.03), (0.026, 0.03), (0.026, 0))])


def monsoon(s):
    at = s.ground(0.90, 0.03, 12, 0.09)
    # a lonely tower on a rock, trees that the wind bends, and the flood
    s.tower(0.52, 0.88, 0.15, 0.42, "tip", 4); s.tower(0.64, 0.88, 0.09, 0.58, "")
    s.window(0.52, 0.56, 0.05); s.window(0.52, 0.70, 0.04); s.window(0.64, 0.70, 0.032)
    s.flag(0.52, 0.18, 0.10, 1)
    for x, h, n in ((0.10, 0.44, 11), (0.24, 0.30, 9), (0.82, 0.32, 9), (0.95, 0.42, 11)):
        y = at(x) + 0.02
        top = (x + h * 0.34, y - h * 0.86)
        s.line([(x, y), (x + h * 0.06, y - h * 0.5), top], 0.024, 0.009)
        for i in range(n):
            k = i / (n - 1)
            bx, by = x + h * (0.03 + 0.31 * k ** 1.8), y - h * (0.30 + 0.56 * k)
            s.line([(bx, by), (bx + h * 0.20, by - h * 0.02), (bx + h * 0.38, by + h * 0.07)], 0.013, 0.002)
            s.line([(bx, by), (bx - h * 0.08, by - h * 0.03), (bx + h * 0.02, by - h * 0.10)], 0.012, 0.002)
    for x0, y0, k in ((-0.06, 1.02, 1.0), (0.42, 1.06, 1.15), (0.80, 1.00, 0.9)):  # waves that curl
        s.curve([(x0 - 0.1, 1.3), (x0, y0), (x0 + 0.12 * k, y0 - 0.11 * k), (x0 + 0.24 * k, y0 - 0.15 * k), (x0 + 0.33 * k, y0 - 0.11 * k), (x0 + 0.345 * k, y0 - 0.05 * k),
                 (x0 + 0.30 * k, y0 - 0.085 * k), (x0 + 0.24 * k, y0 - 0.07 * k), (x0 + 0.24 * k, y0), (x0 + 0.34 * k, y0 + 0.07 * k), (x0 + 0.5 * k, 1.3)], rough=0.002)


def inferno(s):
    castle(s, 1.0)
    s.poly([(0.33, 0.40), (0.47, 0.40), (0.47, 0.50), (0.44, 0.46), (0.41, 0.53), (0.385, 0.47), (0.35, 0.56), (0.33, 0.50)], 0)  # towers that already fall
    s.poly([(0.64, 0.45), (0.79, 0.45), (0.79, 0.52), (0.76, 0.62), (0.73, 0.55), (0.69, 0.59), (0.66, 0.53), (0.64, 0.56)], 0)
    s.poly([(0.735, 0.38), (0.80, 0.35), (0.825, 0.41), (0.79, 0.44), (0.75, 0.43)]); s.poly([(0.36, 0.33), (0.39, 0.30), (0.415, 0.345), (0.385, 0.37)])
    for i in range(70): s.dot(s.r.uniform(0.05, 0.95), s.r.uniform(0.1, 0.75), s.r.uniform(0.002, 0.006))
    s.poly([(0.44, 1.0), (0.44, 0.88), (0.49, 0.83), (0.54, 0.88), (0.54, 1.0)], 255, s.g)


def caldera(s):
    s.ground(0.98, 0.02, 3)
    s.curve([(-0.30, 1.30), (0.02, 0.96), (0.20, 0.80), (0.31, 0.62), (0.365, 0.52), (0.42, 0.535), (0.50, 0.55), (0.57, 0.53), (0.635, 0.515), (0.70, 0.62), (0.82, 0.80), (0.98, 0.95), (1.30, 1.30)], rough=0.005)
    for pts in ([(0.50, 0.545), (0.52, 0.64), (0.47, 0.74), (0.51, 0.86), (0.45, 1.0)], [(0.51, 0.67), (0.59, 0.76), (0.60, 0.86), (0.67, 0.96)], [(0.48, 0.735), (0.38, 0.80), (0.35, 0.90)], [(0.42, 0.535), (0.375, 0.62), (0.33, 0.68)], [(0.61, 0.525), (0.64, 0.60)]):
        s.line(pts, 0.024, 0.005, 255, s.g)
    for i in range(46):  # what it throws up
        a = s.r.gauss(-math.pi / 2, 0.42)
        d = s.r.uniform(0.08, 0.47)
        x, y = 0.5 + math.cos(a) * d, 0.50 + math.sin(a) * d
        r = s.r.uniform(0.004, 0.019)
        s.poly([wheel(x, y, r * s.r.uniform(0.7, 1.2), TAU * k / 7) for k in range(7)])
        s.line([(x, y), (x - math.cos(a) * r * 5, y - math.sin(a) * r * 5 + r)], r * 1.3, 0.001)
    for x in (0.10, 0.155, 0.90): s.man(x, 0.965, 0.045, False)


def abyssal_harpoon(s):
    # arms from below reach for the harpoon that comes down
    a = math.radians(62)
    c, d = math.cos(a), math.sin(a)
    to = lambda p, q: (0.565 + p * c - q * d, 0.60 + p * d + q * c)
    s.poly([to(*p) for p in ((-0.95, -0.013), (-0.95, 0.013), (0.0, 0.017), (0.0, -0.017))])
    s.poly([to(*p) for p in ((0.24, 0), (0.02, 0.075), (-0.13, 0.115), (-0.035, 0.03), (-0.06, 0), (-0.035, -0.03), (-0.13, -0.115), (0.02, -0.075))])
    s.line([to(0.02, 0), to(0.21, 0)], 0.007, 0.002, 255, s.g)
    for p in (-0.12, -0.16, -0.20): s.line([to(p, -0.03), to(p + 0.012, 0.03)], 0.015)
    links(s, [to(-0.18, 0.02), (0.36, 0.30), (0.20, 0.33), (0.08, 0.16), (-0.05, 0.05)], 0.026, 0.0105)
    arm(s, [(0.06, 1.27), (0.02, 0.95), (0.13, 0.75), (0.10, 0.56), (0.19, 0.47), (0.27, 0.53), (0.23, 0.60)], 0.17)
    arm(s, [(0.95, 1.27), (0.99, 0.92), (0.88, 0.70), (0.93, 0.48), (0.86, 0.34), (0.76, 0.36), (0.77, 0.44)], 0.17)
    arm(s, [(0.30, 1.27), (0.27, 1.05), (0.36, 0.90), (0.33, 0.78), (0.40, 0.72), (0.45, 0.77)], 0.12)
    arm(s, [(0.76, 1.27), (0.80, 1.05), (0.74, 0.92), (0.79, 0.80), (0.74, 0.73)], 0.11)


def arm(s, pts, w):
    """An arm of a kraken, with its suckers."""
    s.line(pts, w, 0.008)
    way = dense(smooth(pts, False), 0.004)
    for i in range(6, len(way) - 8, 9):
        (ax, ay), (bx, by) = way[i], way[i + 1]
        l = math.hypot(bx - ax, by - ay) or 1
        wide = w * (1 - i / len(way)) * 0.5
        side = 1 if pts[0][0] < 0.5 else -1
        s.dot(ax - (by - ay) / l * wide * side, ay + (bx - ax) / l * wide * side, 0.005 + wide * 0.17)


def drowned_bastion(s):
    s.tower(0.16, 1.05, 0.17, 0.62, "", 4); s.tower(0.84, 1.05, 0.17, 0.60, "", 4)
    s.tower(0.5, 1.05, 0.27, 0.36, "", 5); s.tower(0.33, 1.05, 0.12, 0.52, "", 3); s.tower(0.67, 1.05, 0.12, 0.50, "", 3)
    s.poly([(0.10, 0.82), (0.90, 0.82), (0.95, 1.27), (0.05, 1.27)])
    for i in range(16): s.poly([(0.10 + i * 0.051 + a, 0.825 - b) for a, b in ((0, 0), (0, 0.032), (0.028, 0.032), (0.028, 0))])
    for x, y, h in ((0.5, 0.60, 0.075), (0.45, 0.72, 0.05), (0.55, 0.72, 0.05), (0.16, 0.78, 0.05), (0.84, 0.77, 0.05), (0.33, 0.68, 0.04), (0.67, 0.67, 0.04)): s.window(x, y, h)
    s.poly([(0.43, 1.10), (0.43, 0.94), (0.5, 0.87), (0.57, 0.94), (0.57, 1.10)], 120, s.g)
    for i in range(5): s.line([(0.445 + i * 0.0275, 0.86), (0.445 + i * 0.0275, 1.1)], 0.008, 0.008, 0, s.g)
    for x, h in ((0.02, 0.52), (0.07, 0.36), (0.25, 0.28), (0.76, 0.26), (0.93, 0.40), (0.985, 0.56)):  # weed as tall as its walls
        y = 1.15
        s.line([(x, y), (x + 0.03, y - h * 0.3), (x - 0.02, y - h * 0.6), (x + 0.03, y - h)], 0.022, 0.004)
        for i in range(7):
            k = 0.2 + i * 0.11
            cx, cy = x + 0.02 * math.sin(k * 8), y - h * k
            s.line([(cx, cy), (cx + (0.05 if i % 2 else -0.05), cy - 0.05)], 0.016, 0.002)
    for i in range(14):
        a = s.r.random() * TAU
        s.dot(0.5 + math.cos(a) * s.r.uniform(.2, .45), 0.30 + math.sin(a) * 0.22, s.r.uniform(0.003, 0.009))
    for x, y, k in ((0.20, 0.36, 1), (0.27, 0.30, 0.8), (0.14, 0.28, 0.7), (0.81, 0.30, -0.9), (0.74, 0.22, -0.7)):  # fish between the towers
        s.curve([(x + 0.035 * k, y), (x, y - 0.013), (x - 0.03 * k, y), (x - 0.05 * k, y - 0.014), (x - 0.05 * k, y + 0.014), (x - 0.03 * k, y), (x, y + 0.013)])


def sword(s, x, y, h, a):
    c, d = math.cos(a), math.sin(a)
    to = lambda p, q: (x + (q * c + p * d) * h, y + (q * d - p * c) * h)
    s.poly([to(*p) for p in ((-0.1, 0), (0.0, -0.035), (0.70, -0.045), (0.70, 0.045), (0.0, 0.035))])
    s.poly([to(*p) for p in ((0.69, -0.20), (0.74, -0.21), (0.74, 0.21), (0.69, 0.20))])
    s.line([to(0.72, 0), to(0.93, 0)], h * 0.045); s.dot(*to(0.96, 0), h * 0.05)


def the_old_barrow(s):
    at = s.ground(0.94, 0.02, 14, 0.24)
    for x, h, a in ((0.08, 0.20, -0.2), (0.17, 0.25, 0.12), (0.27, 0.31, -0.10), (0.375, 0.28, 0.10), (0.63, 0.30, -0.12), (0.735, 0.32, 0.14), (0.84, 0.24, -0.08), (0.93, 0.20, 0.2)): sword(s, x, at(x) + 0.02, h, a)
    # the one who sleeps in it stands up
    y = at(0.5) + 0.03
    s.both([(0.035, y - 0.42), (0.10, y - 0.385), (0.125, y - 0.30), (0.10, y - 0.18), (0.115, y - 0.05), (0.15, y + 0.03)], rough=0.004)
    s.both([(0.0, y - 0.525), (0.035, y - 0.515), (0.046, y - 0.46), (0.032, y - 0.405), (0.05, y - 0.38), (0.0, y - 0.37)])
    for side in (-1, 1):
        s.line([(0.5 + side * 0.028, y - 0.50), (0.5 + side * 0.075, y - 0.535), (0.5 + side * 0.085, y - 0.60)], 0.024, 0.003)  # horns
        s.line([(0.5 + side * 0.09, y - 0.355), (0.5 + side * 0.12, y - 0.25), (0.5 + side * 0.03, y - 0.215)], 0.048, 0.032)
        s.poly([(0.5 + side * 0.008, y - 0.462), (0.5 + side * 0.027, y - 0.470), (0.5 + side * 0.024, y - 0.456)], 255, s.g)
        for i in range(5): s.line([(0.5 + side * (0.05 + i * 0.022), y - 0.10), (0.5 + side * (0.06 + i * 0.026), y + s.r.uniform(-.02, .05))], 0.018, 0.003)
    s.line([(0.5, y - 0.27), (0.5, y + 0.02)], 0.030, 0.020); s.line([(0.435, y - 0.25), (0.565, y - 0.25)], 0.018); s.line([(0.5, y - 0.25), (0.5, y - 0.325)], 0.017)
    s.line([(0.5, y - 0.21), (0.5, y - 0.02)], 0.005, 0.003, 255, s.g)
    s.poly([(0.40, 1.02), (0.415, 0.87), (0.585, 0.87), (0.60, 1.02)], 0, s.g)


def mother_oak(s):
    at = s.ground(0.92, 0.02, 21, 0.05)
    s.r.seed(11)
    s.both([(0.075, 0.50), (0.06, 0.60), (0.062, 0.72), (0.085, 0.82), (0.17, 0.90), (0.30, 0.945)], rough=0.003)
    for a, l, w in ((-2.85, 0.135, 0.05), (-2.3, 0.125, 0.06), (-1.8, 0.115, 0.06), (-1.33, 0.115, 0.06), (-0.84, 0.125, 0.06), (-0.30, 0.135, 0.05)):
        s.tree(0.5 + math.cos(a) * 0.05, 0.54, l, w, a, 6, 0.42, 0.020)
    for side in (-1, 1):
        for i in range(4): s.line([(0.5 + side * 0.06, 0.84 + i * .01), (0.5 + side * (0.16 + i * 0.03), 0.90 + i * 0.012), (0.5 + side * (0.26 + i * 0.07), 0.93 + i * 0.03)], 0.04, 0.006)
    for x in (0.18, 0.225, 0.80): s.man(x, at(x) + .015, 0.055, False)
    s.poly([(0.482, 0.90), (0.478, 0.82), (0.5, 0.775), (0.522, 0.82), (0.518, 0.90)], 255, s.g)


def strongroom(s):
    # a round door of a vault that swings open
    rim(s, lambda a: 0.40, 0.003, 8, (0.5, 0.47))
    for i in range(20):
        x, y = wheel(0.5, 0.47, 0.445, TAU * i / 20)
        s.dot(x, y, 0.011, 90, s.g)
    x, y, r = 0.40, 0.47, 0.335
    s.dot(x, y, r)
    for i in range(12):
        a = TAU * i / 12 + 0.13
        s.line([wheel(x, y, r * 0.9, a), wheel(x, y, r + 0.055, a)], 0.036, 0.032)
    for i in range(72): 
        a, b = TAU * i / 72, TAU * (i + 1) / 72
        s.line([wheel(x, y, r * 0.80, a), wheel(x, y, r * 0.80, b)], 0.007, 0.007, 255, s.g, soft=False)
        s.line([wheel(x, y, r * 0.36, a), wheel(x, y, r * 0.36, b)], 0.018, 0.018, 255, s.g, soft=False)
    for i in range(5):
        a = TAU * i / 5 - 1.57
        s.line([wheel(x, y, 0.0, a), wheel(x, y, r * 0.52, a)], 0.018, 0.014, 255, s.g)
        s.dot(*wheel(x, y, r * 0.54, a), 0.019, 255, s.g)
    s.dot(x, y, 0.035, 255, s.g); s.dot(x, y, 0.02, 0, s.g)
    s.ground(0.90, 0.015, 8)
    for k in range(60):  # what lies in it
        x = 0.5 + s.r.gauss(0.16, 0.13)
        s.dot(x, 0.90 - 0.08 * math.exp(-((x - 0.72) / 0.12) ** 2) + s.r.uniform(-0.005, .03), s.r.uniform(0.008, 0.016), tall=0.6)
    s.man(0.90, 0.93, 0.13, False)


def leviathan_ballista(s):
    # the leviathan comes up out of the sea, higher than any ship
    body = [(0.20, 1.27), (0.16, 0.98), (0.25, 0.78), (0.42, 0.68), (0.50, 0.53), (0.42, 0.38), (0.33, 0.28)]
    s.line(body, 0.27, 0.13)
    way = dense(smooth(body, False), 0.03)
    for i in range(1, len(way) - 1):  # fins down its back
        (ax, ay), (bx, by) = way[i], way[i + 1]
        l = math.hypot(bx - ax, by - ay) or 1
        w = (0.27 - 0.14 * i / len(way)) / 2
        nx, ny = -(by - ay) / l, (bx - ax) / l
        s.poly([(ax - nx * w * .8 - (bx - ax) * .8, ay - ny * w * .8 - (by - ay) * .8), (ax - nx * (w + 0.075) - (bx - ax) * 1.2, ay - ny * (w + 0.075) - (by - ay) * 1.2), (bx - nx * w * .8 + (bx - ax) * .4, by - ny * w * .8 + (by - ay) * .4)])
    s.curve([(0.255, 0.33), (0.245, 0.22), (0.31, 0.145), (0.42, 0.125), (0.53, 0.15), (0.64, 0.17), (0.76, 0.155), (0.80, 0.175), (0.77, 0.215), (0.66, 0.245), (0.55, 0.265), (0.49, 0.30), (0.47, 0.37), (0.40, 0.42)])  # upper jaw
    s.curve([(0.42, 0.33), (0.50, 0.345), (0.58, 0.395), (0.68, 0.425), (0.725, 0.41), (0.735, 0.435), (0.68, 0.475), (0.57, 0.465), (0.47, 0.435), (0.40, 0.42)])
    for i in range(8):
        x = 0.54 + i * 0.031
        s.poly([(x - 0.013, 0.255 - i * 0.007), (x + 0.013, 0.252 - i * 0.007), (x - 0.004, 0.312 - i * 0.008)])
        if i < 6: s.poly([(x - 0.004, 0.40 + i * 0.008), (x + 0.018, 0.41 + i * 0.006), (x + 0.004, 0.355 + i * 0.008)])
    for i in range(6): s.line([(0.30 + i * 0.02, 0.18 + i * -0.006), (0.22 + i * 0.022, 0.10 - i * 0.004), (0.15 + i * 0.03, 0.075 - i * 0.012)], 0.03, 0.002)  # a crest
    s.poly([(0.445, 0.205), (0.485, 0.190), (0.505, 0.207), (0.470, 0.220)], 255, s.g)
    for i in range(5): s.line([(0.36 + i * 0.006, 0.44 + i * 0.04), (0.42 + i * 0.008, 0.45 + i * 0.045)], 0.006, 0.002, 255, s.g)
    s.line([(0.80, 1.05), (0.88, 0.84), (0.96, 0.80), (1.04, 0.86)], 0.10, 0.07)  # and more of it
    for x in (0.86, 0.91, 0.96): s.poly([(x - 0.02, 0.83), (x, 0.73), (x + 0.025, 0.80)])
    s.curve([(0.60, 0.93), (0.64, 0.955), (0.74, 0.955), (0.79, 0.925), (0.76, 1.0), (0.63, 1.0)])  # a ship
    s.line([(0.69, 0.95), (0.70, 0.80)], 0.007); s.curve([(0.70, 0.81), (0.745, 0.85), (0.735, 0.91), (0.70, 0.925)]); s.curve([(0.692, 0.83), (0.66, 0.87), (0.665, 0.915), (0.692, 0.92)])
    s.ground(1.0, 0.012, 5)


def thorn(s, pts, w, every=0.05):
    s.line(pts, w, w * 0.25)
    way = dense(smooth(pts, False), every)
    for i in range(1, len(way) - 1):
        (ax, ay), (bx, by) = way[i], way[i + 1]
        l = math.hypot(bx - ax, by - ay) or 1
        k = (1 - i / len(way) * 0.6)
        side = 1 if i % 2 else -1
        nx, ny = -(by - ay) / l * side, (bx - ax) / l * side
        s.poly([(ax, ay), (ax + nx * w * 1.5 * k + (bx - ax) * 0.9, ay + ny * w * 1.5 * k + (by - ay) * 0.9), (ax + (bx - ax) * 0.55, ay + (by - ay) * 0.55)])


def rootwork_mortar(s):
    s.ground(0.95, 0.03, 9, 0.03)
    # a bud as large as a house opens, held by thorns
    for side in (-1, 1):
        for p in ([(0.02, 0.62), (0.10, 0.55), (0.155, 0.42), (0.14, 0.27), (0.075, 0.16), (0.10, 0.30), (0.075, 0.45)], [(0.03, 0.64), (0.17, 0.60), (0.26, 0.48), (0.295, 0.33), (0.36, 0.25), (0.355, 0.42), (0.29, 0.58), (0.15, 0.69)],
                  [(0.03, 0.65), (0.18, 0.67), (0.30, 0.62), (0.42, 0.56), (0.36, 0.68), (0.22, 0.76), (0.08, 0.73)]):
            s.curve([(0.5 + side * x, y) for x, y in p], rough=0.0015)
        thorn(s, [(0.5 + side * 0.05, 1.02), (0.5 + side * 0.24, 0.90), (0.5 + side * 0.40, 0.96), (0.5 + side * 0.52, 0.80)], 0.036)
        thorn(s, [(0.5 + side * 0.50, 1.06), (0.5 + side * 0.36, 0.84), (0.5 + side * 0.45, 0.66), (0.5 + side * 0.41, 0.46), (0.5 + side * 0.50, 0.30)], 0.034)
        thorn(s, [(0.5 + side * 0.54, 0.40), (0.5 + side * 0.42, 0.22), (0.5 + side * 0.44, 0.08), (0.5 + side * 0.32, -0.02)], 0.026)
    thorn(s, [(0.46, 1.1), (0.50, 0.90), (0.49, 0.70)], 0.085, 0.07)
    for i in range(7): s.line([(0.5, 0.60), (0.5 + (i - 3) * 0.024, 0.42), (0.5 + (i - 3) * 0.035, 0.30 + abs(i - 3) * 0.02)], 0.007, 0.004); s.dot(0.5 + (i - 3) * 0.035, 0.30 + abs(i - 3) * 0.02, 0.010)
    for _ in range(40): s.dot(0.5 + s.r.gauss(0, 0.14), s.r.uniform(0.0, 0.32), s.r.uniform(0.002, 0.007))


def the_second_sun(s):
    s.ground(1.0, 0.03, 13)
    # rings around a new sun, held up by those who made it
    for r, tall, turn, w in ((0.415, 0.34, -0.42, 0.030), (0.415, 0.42, 1.15, 0.016), (0.43, 1.0, 0, 0.026)):
        pts = []
        for i in range(91):
            a = TAU * i / 90
            x, y = math.cos(a) * r, math.sin(a) * r * tall
            pts.append((0.5 + x * math.cos(turn) - y * math.sin(turn), 0.46 + x * math.sin(turn) + y * math.cos(turn)))
        s.line(pts, w, w, soft=False)
    for i in range(24): s.poly([wheel(0.5, 0.46, 0.43, TAU * (i - .22) / 24), wheel(0.5, 0.46, 0.475 if i % 2 else 0.50, TAU * i / 24), wheel(0.5, 0.46, 0.43, TAU * (i + .22) / 24)])
    s.dot(0.5, 0.46, 0.15)
    for i in range(20): s.poly([wheel(0.5, 0.46, 0.145, TAU * (i - .3) / 20), wheel(0.5, 0.46, 0.215 if i % 2 else 0.185, TAU * (i + .25) / 20), wheel(0.5, 0.46, 0.145, TAU * (i + .3) / 20)])
    s.dot(0.5, 0.46, 0.135, 255, s.g)
    for x, y, lean in ((0.17, 0.98, 0.05), (0.38, 1.02, 0.03), (0.62, 1.02, -0.03), (0.83, 0.98, -0.05)): hand(s, x, y, lean, 0.20)


def the_world_root(s):
    s.r.seed(5)
    # a tree whose roots hold up a hill with a town on it
    top = lambda x: 0.50 - 0.075 * math.exp(-((x - 0.5) / 0.2) ** 2)
    s.curve([(0.13, 0.53), (0.25, 0.50), (0.38, 0.455), (0.5, 0.425), (0.62, 0.455), (0.75, 0.50), (0.87, 0.53), (0.78, 0.60), (0.64, 0.65), (0.5, 0.67), (0.36, 0.65), (0.22, 0.60)], rough=0.005)
    s.tree(0.5, 0.45, 0.105, 0.05, -1.57, 7, 0.44, 0.014)
    for x, w, h, roof in ((0.27, 0.035, 0.07, "tip"), (0.32, 0.03, 0.10, "tip"), (0.68, 0.032, 0.09, "tip"), (0.735, 0.035, 0.06, "")): s.tower(x, top(x) + 0.03, w, top(x) - h, roof, 3); s.window(x, top(x) - h + 0.04, 0.016)
    for i in range(15):
        k = (i - 7) / 7
        x, end = 0.5 + k * 0.30, 0.5 + k * 0.62 + s.r.uniform(-.05, .05)
        s.line([(x, 0.58), (x + k * 0.03 + s.r.uniform(-.03, .03), 0.72), ((x + end) / 2 + s.r.uniform(-.06, .06), 0.88), (end, 1.28)], 0.060 - abs(k) * 0.02, 0.022)
        for _ in range(3):
            y = s.r.uniform(0.68, 0.92)
            bx = x + (end - x) * (y - 0.58) / 0.7
            s.line([(bx, y), (bx + s.r.uniform(-.08, .08), y + 0.07), (bx + s.r.uniform(-.13, .13), y + 0.16)], 0.014, 0.002)
    s.ground(1.12, 0.02, 4)
    for x in (0.10, 0.16, 0.86): s.man(x, 1.115, 0.05, False)


NAMES = ["The Warwolf", "Grand Muster", "Moonwheel", "Linchpin", "Crown Gear", "The Great Fountain", "Glass Obelisk", "Sun Altar", "Motherlode", "White Silence", "Open Shaft",
         "Sun Colossus", "Monsoon", "Inferno", "Caldera", "Abyssal Harpoon", "Drowned Bastion", "The Old Barrow", "Mother Oak", "Strongroom", "Leviathan Ballista", "Rootwork Mortar",
         "The Drowned King", "The Second Sun", "The World Root"]


if __name__ == "__main__":
    for name in sys.argv[1:] or NAMES:
        s = Shape(name)
        globals()[slug(name).replace("-", "_")](s)
        s.save(name)
