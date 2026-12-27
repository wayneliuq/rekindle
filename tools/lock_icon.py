#!/usr/bin/env python3
"""Draws the lock on what belongs to the full game, in the gold facets of the other icons. Writes game/art/realm1/icons/lock.png."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

K = 16  # drawn this much larger, then made smaller for smooth edges
LIGHT, GOLD, SHADE, DARK = "#fbdf94", "#e8bd5c", "#a8743a", (20, 12, 8)

art = Image.new("RGBA", (64 * K, 64 * K))
pen = ImageDraw.Draw(art)
box = lambda *n: [x * K for x in n]
big = lambda points: [(x * K, y * K) for x, y in points]
pen.arc(box(17, 5, 47, 35), 180, 360, fill=GOLD, width=7 * K)
pen.arc(box(17, 5, 47, 35), 180, 235, fill=LIGHT, width=7 * K)
for x, color in ((17, LIGHT), (40, SHADE)): pen.rectangle(box(x, 20, x + 7, 32), fill=color)
pen.polygon(big([(10, 28), (54, 28), (54, 54), (49, 59), (15, 59), (10, 54)]), fill=GOLD)
pen.polygon(big([(10, 28), (54, 28), (47, 34), (17, 34), (17, 52), (10, 54)]), fill=LIGHT)
pen.polygon(big([(54, 28), (54, 54), (49, 59), (15, 59), (17, 52), (47, 52), (47, 34)]), fill=SHADE)
pen.ellipse(box(27.5, 37, 36.5, 46), fill=DARK)
pen.polygon(big([(30.5, 43), (33.5, 43), (35, 51), (29, 51)]), fill=DARK)
small = art.resize((64, 64), Image.LANCZOS)
edge = small.getchannel("A").filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
out = Image.new("RGBA", (64, 64), DARK + (0,))
out.putalpha(edge)
out.alpha_composite(small)
out.save(Path(__file__).parent.parent / "game/art/realm1/icons/lock.png")
