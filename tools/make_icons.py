#!/usr/bin/env python3
"""Draws ten of the icons in game/art/realm1/icons: level (Lv), lock (what belongs to the full game), rune (a stone in a setting), spent (a card that burns away), trash
(a bin), temper (hammer and anvil), remove (a red disc with a minus), and what is wrong
with a turret: flood (waves), sand (dunes), blind (an eye struck out) and aimed (! in a ring).

    python3 tools/make_icons.py [folder to write to instead]"""
import sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter
from pixel import smooth

K = 16  # the gold ones are drawn this much larger, then made smaller for smooth edges
LIGHT, GOLD, SHADE, DARK = "#fbdf94", "#e8bd5c", "#a8743a", (20, 12, 8)


def big(points): return [(x * K, y * K) for x, y in points]
def box(*n): return [x * K for x in n]


def gold(paint) -> Image.Image:
    art = Image.new("RGBA", (64 * K, 64 * K))
    paint(ImageDraw.Draw(art))
    small = art.resize((64, 64), Image.LANCZOS)
    edge = small.getchannel("A").filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
    out = Image.new("RGBA", (64, 64), DARK + (0,))
    out.putalpha(edge)
    out.alpha_composite(small)
    return out


def level(pen):
    l = [(3, 7), (17, 7), (17, 45), (32, 45), (32, 57), (3, 57)]
    v = [(30, 22), (42, 22), (47.5, 42), (53, 22), (63, 22), (52, 57), (42, 57)]
    for points, color in (
            (l, GOLD), ([(3, 7), (17, 7), (10, 14), (10, 50), (3, 57)], LIGHT), ([(3, 57), (10, 50), (32, 50), (32, 57)], SHADE),
            (v, GOLD), ([(30, 22), (36, 22), (47, 57), (42, 57)], LIGHT), ([(63, 22), (58, 22), (47, 57), (52, 57)], SHADE)):
        pen.polygon(big(points), fill=color)


def lock(pen):
    pen.arc(box(17, 5, 47, 35), 180, 360, fill=GOLD, width=7 * K)
    pen.arc(box(17, 5, 47, 35), 180, 235, fill=LIGHT, width=7 * K)
    for x, color in ((17, LIGHT), (40, SHADE)): pen.rectangle(box(x, 20, x + 7, 32), fill=color)
    pen.polygon(big([(10, 28), (54, 28), (54, 54), (49, 59), (15, 59), (10, 54)]), fill=GOLD)
    pen.polygon(big([(10, 28), (54, 28), (47, 34), (17, 34), (17, 52), (10, 54)]), fill=LIGHT)
    pen.polygon(big([(54, 28), (54, 54), (49, 59), (15, 59), (17, 52), (47, 52), (47, 34)]), fill=SHADE)
    pen.ellipse(box(27.5, 37, 36.5, 46), fill=DARK)
    pen.polygon(big([(30.5, 43), (33.5, 43), (35, 51), (29, 51)]), fill=DARK)


def rune(pen):
    pen.polygon(big([(32, 3), (57, 17), (57, 47), (32, 61), (7, 47), (7, 17)]), fill=GOLD)
    pen.polygon(big([(32, 3), (57, 17), (50, 21), (32, 11), (14, 21), (14, 43), (7, 47), (7, 17)]), fill=LIGHT)
    pen.polygon(big([(57, 17), (57, 47), (32, 61), (7, 47), (14, 43), (32, 53), (50, 43), (50, 21)]), fill=SHADE)
    pen.polygon(big([(32, 11), (50, 21), (50, 43), (32, 53), (14, 43), (14, 21)]), fill="#2a394b")
    for line in ([(23, 43), (32, 19), (41, 43)], [(32, 33), (32, 44)]): pen.line(big(line), fill="#ffd98a", width=5 * K, joint="curve")


def spent(pen):
    burnt = [(34, 6.5), (31.5, 16), (38, 19), (35.5, 26), (43, 29), (41, 34.5), (53.5, 38.5)]
    pen.polygon(big([(11.5, 6.5), *burnt, (53.5, 57.5), (11.5, 57.5)]), fill="#f6f1e6")
    pen.polygon(big([(19, 16), (27.5, 16), (27, 20), (32, 23), (29.5, 29), (37.5, 32), (36, 38), (46, 42.5), (46, 50), (19, 50)]), fill="#2a394b")
    for color, wide in (("#ee7a35", 5.5), ("#ffd06a", 2.2)): pen.line(big(burnt), fill=color, width=round(wide * K), joint="curve")
    for x, y, r in ((43, 8, 2.4), (47, 17, 3.4), (53, 26, 2.5)): pen.ellipse(box(x - r, y - r, x + r, y + r), fill="#ffb54f")


def trash(pen):
    pen.arc(box(23, 3, 41, 21), 180, 360, fill=GOLD, width=5 * K)
    pen.polygon(big([(12, 23), (52, 23), (47.5, 60), (16.5, 60)]), fill=GOLD)
    pen.polygon(big([(12, 23), (19, 23), (22.5, 60), (16.5, 60)]), fill=LIGHT)
    pen.polygon(big([(52, 23), (45, 23), (41.5, 60), (47.5, 60)]), fill=SHADE)
    for top, foot in ((25.5, 27), (32, 32), (38.5, 37)): pen.line(big([(top, 30), (foot, 53)]), fill=DARK, width=3 * K)
    pen.rounded_rectangle(box(7, 11, 57, 20), 3 * K, fill=GOLD)
    pen.rounded_rectangle(box(7, 11, 57, 15), 2 * K, fill=LIGHT)


INK = (17, 19, 24, 255)
HUES = {"a": "8b939c", "b": "5d656e", "c": "c3cad0", "d": "3c434b", "w": "a8753f", "v": "7a5028", "y": "ffd98a", "o": "f2a244",
        "r": "e0573c", "s": "a93426", "p": "f58d70", "m": "fff3dc",
        "u": "7fe0f0", "i": "3f9fd8", "n": "24608f"}
PICTURES = {
    "flood": """
................
..uuu.....uuu...
.uuuuu...uuuuu..
uuiiiuu.uuiiiuu.
ui...iuuuii..iuu
......iiii.....i
..uuu.....uuu...
.uuuuu...uuuuu..
uuiiiuu.uuiiiuu.
uiiiiiuuuiiiiiuu
iiiiiiiiiiiiiiii
iinniiiiiinniiii
innnniiiinnnniii
nnnnnnnnnnnnnnnn
.nnnnnnnnnnnnnn.
................""",
    "blind": """
.............rr.
............rrs.
....ccccc..rrs..
..ccmmmmmcrrs...
.cmmmaaammrsc...
cmmmaddarrsmmc..
cmmadddrrsammmc.
cmmaddrrsdammmc.
cmmmarrsdammmc..
.cmmrrsaammmc...
..crrsmmmmcc....
..rrscccccc.....
.rrs............
rrs.............
rs..............
................""",
    "sand": """
................
......yy........
.....yooy.......
....yooooy......
...yooooooy.....
..yooyyyyooy....
..y.......yoy...
................
......yy........
....yyooyy......
...yooooooyy....
..yoooooooooy...
.yooowooooowoy..
yooooooowoooooy.
oowooooooooooooy
yyyyyyyyyyyyyyyy""",
    "aimed": """
................
......rrrr......
....rrpppprr....
...rp......pr...
..rp..rr....pr..
..r...rrr....r..
.rp...rrrr...pr.
.rp...rrrr...pr.
.rp....rr....pr.
.rp..........pr.
..r....rr....r..
..rp...rr...pr..
...rp......pr...
....rrpppprr....
......rrrr......
................""",
    "temper": """
..........ccc...
.........caaab..
....y...caaabb..
..y..o..aaabbvv.
....o....abb.wwv
.y..o.y...b...wv
...o.o..........
.ccccccccccccc..
.aaaaaaaaaaaabb.
...bbaaaaaaabb..
.....baaaab.....
......aaab......
.....baaaab.....
...ccaaaaaabb...
...bbbbbbbbdd...
................""",
    "remove": """
................
.....pppppp.....
...pprrrrrrrr...
..pprrrrrrrrrs..
..prrrrrrrrrrs..
.prrrrrrrrrrrrs.
.prrmmmmmmmmrrs.
.prrmmmmmmmmrrs.
.prrmmmmmmmmrrs.
.rrrrrrrrrrrrrs.
.rrrrrrrrrrrrss.
..rrrrrrrrrrrs..
..rrrrrrrrrrss..
...ssrrrrrsss...
.....ssssss.....
................""",
}


def draw(rows):
    rows = rows.split()
    im = Image.new("RGBA", (18, 18))
    for y, row in enumerate(rows):
        for x, c in enumerate(row):
            if c != ".": im.putpixel((x + 1, y + 1), tuple(bytes.fromhex(HUES[c])) + (255,))
    out = im.copy()  # the dark edge all icons have
    for y in range(18):
        for x in range(18):
            if im.getpixel((x, y))[3]: continue
            near = [(x + i, y + j) for i, j in ((1, 0), (-1, 0), (0, 1), (0, -1)) if 0 <= x + i < 18 and 0 <= y + j < 18]
            if any(im.getpixel(n)[3] for n in near): out.putpixel((x, y), INK)
    return smooth(out, 64 / 18)


if __name__ == "__main__":
    to = Path(sys.argv[1]) if sys.argv[1:] else Path(__file__).resolve().parents[1] / "game/art/realm1/icons"
    for name, im in ({"level": gold(level), "lock": gold(lock), "rune": gold(rune), "spent": gold(spent), "trash": gold(trash)} | {n: draw(rows) for n, rows in PICTURES.items()}).items(): im.save(to / f"{name}.png")
