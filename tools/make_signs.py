"""Paints the element signs into the card frames: one coloured sign per element. The game cuts them out of there for the small cards
and the Affinity ring (Art.element_sign), so an element has the same sign everywhere.
    python tools/make_signs.py [folder with the card-front files]"""
import math
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter

AT, INSIDE, BIG = (842, 129), 77, 8  # the middle of the sign on a frame, the radius inside its gold ring, and how much larger it is drawn
COLOR = {"": ((38, 196, 214), (6, 92, 128)), "-fire": ((255, 122, 40), (176, 26, 10)), "-earth": ((132, 200, 62), (34, 104, 30)), "-frost": ((176, 226, 250), (44, 104, 158)), "-neutral": ((132, 150, 182), (58, 70, 96))}
LINE = (255, 244, 214)


def curve(*p, n=24):
    """A smooth line through Bezier corners: start, then two handles and an end for each piece."""
    out = [p[0]]
    for i in range(1, len(p), 3):
        a, b, c, d = p[i - 1], *p[i:i + 3]
        for k in range(1, n + 1):
            t, u = k / n, 1 - k / n
            out.append(tuple(u**3 * a[j] + 3 * u * u * t * b[j] + 3 * u * t * t * c[j] + t**3 * d[j] for j in (0, 1)))
    return out


def leaf(x, y, way):
    tip, low = (x + way * 37, y - 19), (x, y)
    return curve(low, (x + way * 8, y - 22), (x + way * 26, y - 26), tip, (x + way * 34, y - 2), (x + way * 14, y + 6), low)


def flake(r=50, twig=17):
    """Six arms, each with a pair of twigs."""
    out = []
    for i in range(6):
        a = math.tau * (i / 6 + 1 / 12)
        at = lambda k, turn=0.0, far=0.0: (k * math.cos(a) + far * math.cos(a + turn), k * math.sin(a) + far * math.sin(a + turn))
        out += [[(0, 0), at(r)], [at(r * 0.52, 0.95, twig), at(r * 0.52), at(r * 0.52, -0.95, twig)]]
    return out


SHAPES = {
    "-frost": flake(),
    "": [[(x, y + 9.5 * math.sin((x + 46) / 92 * math.tau * 1.5 + 0.4)) for x in range(-46 + e, 47 - e, 2)] for y, e in ((-25, 6), (0, 0), (25, 6))],
    "-fire": [curve((4, -54), (10, -34), (38, -14), (38, 14), (38, 38), (20, 50), (0, 50), (-20, 50), (-38, 38), (-38, 13), (-38, -4), (-26, -14), (-16, -17), (-4, -20), (2, -36), (4, -54)),
              curve((0, 4), (6, 12), (13, 18), (13, 27), (13, 36), (6, 40), (0, 40), (-6, 40), (-13, 36), (-13, 27), (-13, 18), (-6, 12), (0, 4))],
    "-earth": [[(0, 52), (0, -50)], leaf(0, 34, 1), leaf(0, 34, -1), leaf(0, 0, 1), leaf(0, 0, -1)],
    "-neutral": [[(-34, 44), (-34, 32), (-24, 24), (-24, -14), (-34, -22), (-34, -46), (-17, -46), (-17, -34), (-8, -34), (-8, -46), (8, -46), (8, -34), (17, -34), (17, -46), (34, -46), (34, -22),
                  (24, -14), (24, 24), (34, 32), (34, 44), (-34, 44)], [(-9, 44), (-9, 20), (0, 8), (9, 20), (9, 44)]],
}


def sign(kind):
    """The disc with its glyph, without the ring."""
    n = INSIDE * 2 * BIG
    mid = n / 2
    y, x = np.mgrid[0:n, 0:n] / BIG - INSIDE
    light, dark = (np.array(c, float) for c in COLOR[kind])
    t = np.clip(np.hypot(x + 18, y + 24) / 108, 0, 1)[..., None] ** 1.1
    disc = Image.fromarray((light * (1 - t) + dark * t).astype("uint8"))
    rim = np.clip((np.hypot(x, y) - INSIDE + 13) / 13, 0, 1)  # the ring's shadow
    disc = ImageChops.multiply(disc, Image.fromarray((255 * (1 - 0.55 * rim)).astype("uint8")).convert("RGB"))
    glyph = Image.new("L", (n, n))
    draw = ImageDraw.Draw(glyph)
    wide = 11 * BIG
    for line in SHAPES[kind]:
        pts = [(mid + a * BIG, mid + b * BIG) for a, b in line]
        draw.line(pts, 255, wide, "curve")
        for p in pts: draw.ellipse([p[0] - wide / 2, p[1] - wide / 2, p[0] + wide / 2, p[1] + wide / 2], 255)
    shade = ImageChops.offset(glyph, 0, 3 * BIG).filter(ImageFilter.GaussianBlur(3 * BIG)).point(lambda v: v * 0.75)
    disc.paste(tuple(int(c * 0.28) for c in COLOR[kind][1]), mask=shade)
    disc.paste(LINE, mask=glyph)
    lower = ImageChops.subtract(glyph, ImageChops.offset(glyph, 0, -3 * BIG))  # the glyph's lower edge, a little darker
    disc.paste((226, 186, 112), mask=lower)
    hole = Image.new("L", (n, n))
    ImageDraw.Draw(hole).ellipse([0, 0, n - 1, n - 1], 255)
    size = (INSIDE * 2, INSIDE * 2)
    return disc.resize(size, Image.LANCZOS), hole.resize(size, Image.LANCZOS)


def paint(folder):
    for kind in COLOR:
        file = Path(folder) / f"card-front{kind}.webp"
        frame = Image.open(file).convert("RGBA")
        disc, hole = sign(kind)
        frame.paste(disc, (AT[0] - INSIDE, AT[1] - INSIDE), hole)
        frame.save(file, quality=95, method=6)


if __name__ == "__main__":
    paint(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent.parent / "game/art/realm1/ui")
