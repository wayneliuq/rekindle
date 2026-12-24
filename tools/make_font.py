"""Makes the interface font from Grenze, the text companion of the title font Grenze Gotisch.

    python3 tools/make_font.py <folder with grenze-latin-400-normal.woff2 and grenze-latin-600-normal.woff2, from @fontsource/grenze>

Grenze is drawn small, with old-style figures and wide line gaps. This makes the letters 15% larger at the same size, uses the
lining figures everywhere, and sets the lines closer. The result carries another name, as the font licence asks of changed fonts."""
import sys
from pathlib import Path
from fontTools.ttLib import TTFont

OUT = Path(__file__).resolve().parents[1] / "game/ui/fonts"
for weight in (400, 600):
    f = TTFont(Path(sys.argv[1]) / f"grenze-latin-{weight}-normal.woff2")
    # the figures 0-9 become their lining forms
    lining = {}
    gsub = f["GSUB"].table
    for r in gsub.FeatureList.FeatureRecord:
        if r.FeatureTag != "lnum": continue
        for i in r.Feature.LookupListIndex:
            for t in gsub.LookupList.Lookup[i].SubTable:
                t = getattr(t, "ExtSubTable", t)
                lining.update(getattr(t, "mapping", {}))
    for table in f["cmap"].tables:
        for code, name in list(table.cmap.items()):
            if 0x30 <= code <= 0x39 and name in lining: table.cmap[code] = lining[name]
    f["head"].unitsPerEm = round(f["head"].unitsPerEm / 1.15)
    em = f["head"].unitsPerEm
    f["hhea"].ascent, f["hhea"].descent, f["hhea"].lineGap = round(em * 0.92), -round(em * 0.27), 0
    o = f["OS/2"]
    o.sTypoAscender, o.sTypoDescender, o.sTypoLineGap, o.usWinAscent, o.usWinDescent = f["hhea"].ascent, f["hhea"].descent, 0, f["hhea"].ascent, -f["hhea"].descent
    for n in f["name"].names:
        if n.nameID in (1, 3, 4, 6, 16): n.string = str(n).replace("Grenze", "Rekindle Text" if n.nameID != 6 else "RekindleText")
    f.flavor = "woff2"
    f.save(OUT / f"rekindle-text-{weight}.woff2")
    print(weight, "figures:", len(lining), "kB:", (OUT / f"rekindle-text-{weight}.woff2").stat().st_size // 1024)
