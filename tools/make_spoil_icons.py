"""Draws the two icons the web game had no picture for: temper (hammer and anvil) and remove (a red disc with a minus).
  python tools/make_spoil_icons.py          writes game/art/realm1/icons/temper.png and remove.png"""
from pathlib import Path
from PIL import Image
from pixel import smooth

INK = (17, 19, 24, 255)
HUES = {"a": "8b939c", "b": "5d656e", "c": "c3cad0", "d": "3c434b", "w": "a8753f", "v": "7a5028", "y": "ffd98a", "o": "f2a244",
        "r": "e0573c", "s": "a93426", "p": "f58d70", "m": "fff3dc"}
PICTURES = {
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
    to = Path(__file__).parent.parent / "game/art/realm1/icons"
    for name, rows in PICTURES.items(): draw(rows).save(to / f"{name}.png")
