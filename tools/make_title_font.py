"""Makes the title font from Grenze Gotisch: its ornate capital I reads as an O, so it gets the plain one of Grenze, a bit bolder.

    python3 tools/make_title_font.py <grenze-gotisch-latin-700-normal.woff2, from @fontsource/grenze-gotisch>

Run tools/make_font.py first. The result carries another name, as the font licence asks of changed fonts."""
import sys
from pathlib import Path
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "game/ui/fonts"
WIDER = 1.18
f = TTFont(sys.argv[1])
plain = TTFont(OUT / "rekindle-text-600.woff2").getGlyphSet()
pen = TTGlyphPen(None)
plain["I"].draw(TransformPen(pen, (WIDER, 0, 0, 1, 0, 0)))
f["glyf"]["I"] = pen.glyph()
f["hmtx"]["I"] = (round(plain["I"].width * WIDER), round(33 * WIDER))
f["glyf"]["I"].recalcBounds(f["glyf"])
for n in f["name"].names:
    if n.nameID in (1, 3, 4, 6, 16): n.string = str(n).replace("Grenze Gotisch", "Rekindle Title").replace("GrenzeGotisch", "RekindleTitle")
f.flavor = "woff2"
f.save(OUT / "rekindle-title-700.woff2")
