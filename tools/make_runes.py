"""Draws the stones of the runes: game/art/runes/<rune>.webp. One line per rune in SIGN, everything else comes from its level.

    python3 tools/make_runes.py [runes]

Each stone is a height map with a light from above on the left: a pebble (level 1), a bronze setting with a dark stone (level 2), a setting
of gold (level 3). The signs are cut into the stone and glow. A level 2 rune shows the elements it is made of, and one that changes the
element of a card is a gem in the colour of that element. Needs numpy and Pillow, half a minute for all."""
import json, math, os, sys
from multiprocessing import Pool
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../game/art/runes")
SIZE, FINE = 288, 2  # pixels of a picture, and how much larger it is drawn
LIGHT = np.array([-0.5, -0.62, 0.6]); LIGHT = LIGHT / np.linalg.norm(LIGHT)
GLOW = {"Aqua": (70, 200, 255), "Ignis": (255, 120, 50), "Terra": (150, 226, 90), "Fulgur": (190, 150, 255), "": (255, 214, 120)}
SIGN = {  # lines from -8 to 8, y down
    "Aqua": ["-6,-2 -3,-5 0,-2 3,-5 6,-2", "-6,4 -3,1 0,4 3,1 6,4"], "Ignis": ["-6,6 0,-7 6,6", "0,6 0,0"],
    "Terra": ["-6,-5 6,-5 0,7 -6,-5", "-3,1 3,1"], "Fulgur": ["3,-8 -4,1 3,0 -3,8"],
    "Reditus": ["4,-6 -4,-6 -4,6 4,6 4,-1 -1,-1", "2,-4 -1,-1 2,2"], "Gemini": ["-3,-7 -3,7", "3,-7 3,7", "-3,-3 3,3", "-3,3 3,-3"],
    "Sanguis": ["0,-8 5,1 0,7 -5,1 0,-8", "-3,1 3,1"], "Vorax": ["-5,-7 -5,0 0,4 5,0 5,-7", "0,-7 0,8"],
    "Diluvium": ["-6,-6 -6,3 -3,6", "0,-8 0,8", "6,-6 6,3 3,6"], "Sagitta": ["0,-8 0,8", "-4,-3 0,-8 4,-3"],
    "Viator": ["-6,5 0,-6 6,5", "-3,7 0,2 3,7"], "Oculus": ["-7,0 0,-6 7,0 0,6 -7,0", "0,-2 0,2"],
    "Debitum": ["-5,-7 5,-7 -5,0 5,7 -5,7"], "Nuntius": ["-4,8 -4,-7 5,-4 -4,0"],
    "Finis": ["0,-8 0,2", "-2,6 0,4 2,6 0,8 -2,6"], "Communis": ["0,7 0,0 -6,-6", "0,0 6,-6", "0,0 0,-7"],
    "Cumulus": ["-6,6 6,6", "-4,2 4,2", "-2,-2 2,-2", "0,-7 0,-5"], "Cicatrix": ["-6,6 6,-6", "-4,-1 1,4", "-1,-4 4,1"],
    "Devotus": ["-5,-7 5,-7 0,1 -5,-7", "0,1 0,7", "-4,7 4,7"], "Familia": ["0,-7 0,0", "0,0 -6,6", "0,0 6,6", "-6,6 6,6"],
    "Plenus": ["-5,-7 5,-7 5,7 -5,7 -5,-7", "-1,-3 1,-3", "-1,0 1,0", "-1,3 1,3"], "Profundus": ["-6,-6 0,-1 6,-6", "-6,0 0,5 6,0", "0,5 0,8"],
    "Horologium": ["-5,-7 5,-7 -5,7 5,7 -5,-7"], "Tremor": ["-7,2 -4,-5 -1,5 2,-5 5,5 7,-1"],
    "Telum": ["-6,6 6,-6", "1,-6 6,-6 6,-1", "-6,2 -2,6"], "Custos": ["-6,-6 6,-6 6,1 0,8 -6,1 -6,-6"],
    "Furor": ["-6,-6 6,6", "6,-6 -6,6", "0,-8 0,8"], "Triplex": ["-5,-7 -5,7", "0,-7 0,7", "5,-7 5,7"],
    "Praedium": ["-6,-6 6,-6 6,6 -6,6 -6,-6", "0,-6 0,6", "-6,0 6,0"], "Chorus": ["-6,7 -6,0 0,-7 6,0 6,7", "0,7 0,0"],
    "Pulsus": ["-7,0 -3,0 -1,-7 2,7 4,0 7,0"], "Signum": ["-4,8 -4,-7 5,-7 2,-3 5,1 -4,1"],
    "Solus": ["0,-7 6,0 0,7 -6,0 0,-7", "0,-1 0,1"], "Vinculum": ["-7,0 -4,-4 -1,0 -4,4 -7,0", "1,0 4,-4 7,0 4,4 1,0", "-1,0 1,0"],
}


def blur(a, r):
    """Three box blurs are close to a round one."""
    r = max(1, int(r))
    for _ in range(3):
        for ax in (0, 1):
            pad = [(r + 1, r) if i == ax else (0, 0) for i in range(a.ndim)]
            c = np.cumsum(np.pad(a, pad, mode="edge"), axis=ax)
            n = a.shape[ax]
            a = (np.take(c, range(2 * r + 1, 2 * r + 1 + n), ax) - np.take(c, range(0, n), ax)) / (2 * r + 1)
    return a


def smooth(a, lo, hi):
    t = np.clip((a - lo) / (hi - lo), 0, 1)
    return t * t * (3 - 2 * t)


def strokes(x, y, lines):
    """How far each pixel is from the nearest line."""
    d = np.full(x.shape, 9.0)
    for line in lines:
        p = [tuple(map(float, q.split(","))) for q in line.split()]
        for (ax, ay), (bx, by) in zip(p, p[1:]):
            vx, vy = bx - ax, by - ay
            t = np.clip(((x - ax) * vx + (y - ay) * vy) / (vx * vx + vy * vy), 0, 1)
            d = np.minimum(d, np.hypot(x - ax - t * vx, y - ay - t * vy))
    return d


def sided(x, y, n, turn, round_=0.06):
    """How far inside a polygon with n sides a pixel is (1 at the middle, 0 at the edge), with rounded corners."""
    k = np.stack([x * math.cos(turn + math.tau * i / n) + y * math.sin(turn + math.tau * i / n) for i in range(n)])
    return 1.0 - round_ * np.log(np.exp(k / round_).sum(0))


def noise(shape, cell, r):
    g = r.random((cell + 1, cell + 1))
    return np.asarray(Image.fromarray((g * 255).astype("uint8")).resize(shape[::-1], Image.BICUBIC), float) / 255 - 0.5


def metal(nx, ny, nz, dark, mid, light):
    """A polished metal mirrors a dark floor and a bright sky."""
    up = -(ny * 0.8 + nx * 0.55)
    t = 0.42 + 0.5 * up + 0.16 * np.sin(up * 9.0 + nx * 3.0)
    a, b, c = (np.array(q, float)[None, None] for q in (dark, mid, light))
    t = np.clip(t, 0, 1)[..., None]
    return np.where(t < 0.5, a + (b - a) * t * 2, b + (c - b) * (t * 2 - 1))


def stone(rune):
    name, level = rune["name"], int(rune["level"])
    of = rune.get("of", [])
    gem = level == 2 and len(of) == 4
    r = np.random.default_rng(sum(ord(c) * (i + 7) for i, c in enumerate(name)))
    n = SIZE * FINE
    y, x = np.mgrid[0:n, 0:n] / (n / 2.0) - 1.0
    x, y = x * 1.16, (y + 0.03) * 1.16  # room for the shadow
    if level == 1:
        ang = np.arctan2(y, x)
        far = 1.0 + sum(0.035 / (k - 1) * np.sin(ang * k + r.random() * 6.3) for k in (2, 3, 4, 5))
        inside = 1.0 - np.hypot(x * 0.96, y * 1.04) / (far * 0.95)
        rim_w, rim_h = 0.0, 0.0
        body = np.sqrt(np.clip(1 - (1 - np.clip(inside, 0, 1)) ** 2.6, 0, 1)) * 0.46
        rough = sum(noise(x.shape, c, r) * a for c, a in ((5, 0.06), (13, 0.035), (34, 0.022), (90, 0.012)))
        h = body + rough * smooth(inside, 0.0, 0.2)
    else:
        sides, turn = (6, math.pi / 6) if level == 2 else (8, 0.0)
        inside = sided(x, y, sides, turn)
        if level == 3:  # a star of eight points
            points = np.maximum(sided(x / 0.77, y / 0.77, 4, math.pi / 8, 0.02), sided(x / 0.77, y / 0.77, 4, math.pi * 3 / 8, 0.02))
            inside = np.maximum(sided(x / 0.94, y / 0.94, 8, 0.0), points * 0.8)
        rim_w = 0.2 if level == 2 else 0.25
        ring = smooth(inside, 0.0, 0.07) * (1 - smooth(inside, rim_w - 0.07, rim_w))
        h = 0.2 * ring
        if level == 3:  # a second ring, and beads between the two
            ring2 = np.exp(-((inside - 0.065) / 0.028) ** 2)
            h = h * (1 - 0.35 * ring2)
            ang = np.arctan2(y, x)
            for k in range(8):
                a = math.tau * (k + 0.5) / 8
                d = np.hypot(x - math.cos(a) * 0.87, y - math.sin(a) * 0.87)
                h = np.maximum(h, 0.14 + 0.16 * np.sqrt(np.clip(1 - (d / 0.088) ** 2, 0, 1)) * (d < 0.088))
        inner = np.clip((inside - rim_w) / (1 - rim_w), 0, 1)
        if gem:  # facets from the edge to a flat table
            tilt = np.minimum(inner * 2.4, 0.62)
            h = h + np.where(inner > 0, tilt * 0.34, 0)
        else: h = h + np.sqrt(np.clip(1 - (1 - inner) ** 2.2, 0, 1)) * (0.16 if level == 2 else 0.24)
        rough = noise(x.shape, 40, r) * 0.008 + noise(x.shape, 9, r) * 0.02
        h = h + rough * smooth(inner, 0.0, 0.1)
    # the signs, each in its own glow
    if level == 1: spots = [(name, 0, 0, 0.068)]
    elif level == 3: spots = [(name, 0, 0, 0.069)]
    elif gem: spots = [(of[0], 0, 0, 0.066)]
    else: spots = [(o, 0.37 * math.cos(a), 0.37 * math.sin(a) + 0.04, 0.033) for o, a in zip(of, (-math.pi / 2, math.pi * 5 / 6, math.pi / 6))]
    light = np.zeros(x.shape + (3,))
    for sign, sx, sy, u in spots:
        d = strokes((x - sx) / u, (y - sy) / u, SIGN[sign]) * u
        w = 0.052 if u > 0.05 else 0.036
        cut = 1 - smooth(d, w * 0.55, w * 1.5)
        h = h - cut * 0.085 * (1 if u > 0.05 else 0.7)
        c = np.array(GLOW["" if level == 3 else sign], float) / 255
        core = 1 - smooth(d, w * 0.1, w * 0.95)
        light += (core[..., None] * (c * 0.75 + 0.3) + np.exp(-(d / (w * 2.2)) ** 2)[..., None] * c * 0.38 + np.exp(-d / (w * 5))[..., None] * c * 0.13)
    h = blur(h, FINE)
    gy, gx = np.gradient(h, 2.32 / n)
    s = 1.0 / np.sqrt(gx * gx + gy * gy + 1)
    nx, ny, nz = -gx * s, -gy * s, s
    lit = np.clip(nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2], 0, 1)
    half = LIGHT + np.array([0, 0, 1]); half = half / np.linalg.norm(half)
    shine = np.clip(nx * half[0] + ny * half[1] + nz * half[2], 0, 1)
    hollow = np.clip(1 + (h - blur(h, 9 * FINE)) * 5.0, 0.35, 1.25)  # what lies deep gets less light
    if level == 1:
        tint = np.array(GLOW[name], float) / 255
        rock = np.array([0.36, 0.385, 0.42]) * 0.86 + tint * 0.1
        mottled = 1 + 1.1 * (noise(x.shape, 24, r) * 0.5 + noise(x.shape, 70, r) * 0.5)
        col = rock * ((0.2 + 1.25 * lit) * hollow * mottled)[..., None] + (shine ** 22 * 0.22)[..., None]
        on_rim = np.zeros(x.shape)
    else:
        if gem:
            tint = np.array(GLOW[of[0]], float) / 255
            deep = 0.16 + 0.95 * lit ** 1.4 + 0.3 * np.clip(-(nx * LIGHT[0] + ny * LIGHT[1]) * 1.5, 0, 1)  # light that comes out again below
            col = tint * 0.72 * (deep * hollow)[..., None] + (shine ** 40 * 0.9)[..., None]
        else:
            base = np.array([0.2, 0.235, 0.28]) if level == 2 else np.array([0.2, 0.115, 0.16])
            col = base * ((0.24 + 1.35 * lit) * hollow)[..., None] + (shine ** 34 * (0.3 if level == 2 else 0.5))[..., None]
        tones = ((38, 22, 12), (168, 112, 60), (255, 226, 176)) if level == 2 else ((70, 34, 6), (226, 158, 48), (255, 246, 200))
        on_rim = 1 - smooth(inside, rim_w - 0.045, rim_w - 0.015)
        ring_col = metal(nx, ny, nz, *tones) / 255 * (hollow * 0.95)[..., None] + (shine ** 50 * 0.8)[..., None]
        col = col * (1 - on_rim[..., None]) + ring_col * on_rim[..., None]
        seam = np.exp(-((inside - rim_w + 0.01) / 0.022) ** 2)
        col = col * (1 - 0.72 * seam[..., None])
    col = 1 - (1 - np.clip(col, 0, 1)) * (1 - np.clip(light * (1 - on_rim[..., None]), 0, 1))
    shape = smooth(inside, -0.004, 0.012)
    below = np.roll(np.roll(shape, int(0.045 * n), 0), int(0.016 * n), 1)
    shadow = np.clip(blur(below, 0.018 * n), 0, 1) * 0.62
    alpha = shape + shadow * (1 - shape)
    col = col * (shape / np.maximum(alpha, 1e-6))[..., None]
    img = np.dstack([np.clip(col, 0, 1), alpha])
    img[..., :3] *= alpha[..., None]
    img = img.reshape(SIZE, FINE, SIZE, FINE, 4).mean((1, 3))
    img[..., :3] /= np.maximum(img[..., 3:], 1e-6)
    return Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype("uint8"), "RGBA")


def save(rune):
    stone(rune).save(os.path.join(OUT, rune["name"].lower() + ".webp"), quality=90, method=6)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    runes = json.load(open(os.path.join(HERE, "../game/data/runes.json")))
    Pool().map(save, [r for r in runes if len(sys.argv) < 2 or r["name"] in sys.argv[1:]])
