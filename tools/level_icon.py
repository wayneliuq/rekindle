#!/usr/bin/env python3
"""Draws the Lv sign that stands for the level, in the gold facets of the other icons. Writes game/art/realm1/icons/level.png."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

K = 16  # drawn this much larger, then made smaller for smooth edges
LIGHT, GOLD, SHADE, DARK = "#fbdf94", "#e8bd5c", "#a8743a", (20, 12, 8)
L = [(3, 7), (17, 7), (17, 45), (32, 45), (32, 57), (3, 57)]
V = [(30, 22), (42, 22), (47.5, 42), (53, 22), (63, 22), (52, 57), (42, 57)]
FACETS = [
    (L, GOLD), ([(3, 7), (17, 7), (10, 14), (10, 50), (3, 57)], LIGHT), ([(3, 57), (10, 50), (32, 50), (32, 57)], SHADE),
    (V, GOLD), ([(30, 22), (36, 22), (47, 57), (42, 57)], LIGHT), ([(63, 22), (58, 22), (47, 57), (52, 57)], SHADE),
]

big = lambda points: [(x * K, y * K) for x, y in points]
art = Image.new("RGBA", (64 * K, 64 * K))
pen = ImageDraw.Draw(art)
for points, color in FACETS: pen.polygon(big(points), fill=color)
small = art.resize((64, 64), Image.LANCZOS)
edge = small.getchannel("A").filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.GaussianBlur(0.6))
out = Image.new("RGBA", (64, 64), DARK + (0,))
out.putalpha(edge)
out.alpha_composite(small)
out.save(Path(__file__).parent.parent / "game/art/realm1/icons/level.png")
