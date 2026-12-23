"""Makes the stand-in art of realm 3, and the walls of every realm, from the web game's pixel art.

    python3 tools/pack_standins.py <the web game's folder, src/games/heirfall>

Each realm gets field.json: its walls (cut to the road at every site, all in walls.webp) and how high the ground stands under each pad.
Realm 3 also gets a manifest.json like the ones pack_art.py makes from the finished art of realms 1 and 2."""
import json, sys
from pathlib import Path
from PIL import Image
from pixel import slug, smooth, strip as frames

ROOT = Path(__file__).resolve().parents[1]
WEB = Path(sys.argv[1])
REALMS = [("vael", "vaelbrine"), ("vulk", "vulkrave"), ("thorn", "thornmarch")]
MAP_ROWS = 353  # the rows of the web game's 260 x 396 map that fit above the dock
UNIT, SMALL = 6.0, 4.0  # picture pixels per art unit


def realm(n, folder, collection):
    out = ROOT / f"game/art/realm{n + 1}"
    for d in ("turrets", "foes", "props", "cards"): (out / d).mkdir(parents=True, exist_ok=True)
    scene = json.loads((WEB / f"art/{folder}/scene.json").read_text())
    sprites = scene["sprites"]
    atlas = Image.open(WEB / f"art/{folder}/atlas.png").convert("RGBA")
    cut = lambda f: atlas.crop((f[0], f[1], f[0] + f[2], f[1] + f[3]))

    # walls: packed on shelves in one picture
    walls, x, y, shelf = {}, 0, 0, 0
    sheet = Image.new("RGBA", (4096, 4096))
    for key in sorted((k for k in sprites if k.startswith("W:")), key=lambda k: -sprites[k][0][3]):
        f = sprites[key][0]
        _, name, *site = key.split(":")
        if name in ("own", "boss"):
            spot = next((h for h in scene["hedges"][name][int(site[0])] if str(h[0]) == site[1]), None)
            if spot is None: continue
            left, foot, lift = spot[1], spot[2], (spot[3:] or [0])[0]
        else:
            place = scene["spans"][int(site[0])]["walls"][name]
            left, foot, lift = place[0], place[1], (place[2:] or [0])[0]
        im = smooth(cut(f), SMALL)
        if x + im.width > sheet.width: x, y, shelf = 0, y + shelf + 4, 0
        assert y + im.height <= sheet.height, "walls no longer fit in one picture"
        sheet.paste(im, (x, y))
        walls[":".join([name] + site)] = [x, y, im.width, im.height, left, foot - lift - f[4], foot]
        x, shelf = x + im.width + 4, max(shelf, im.height)
    sheet.crop((0, 0, 4096, y + shelf)).save(out / "walls.webp", quality=88)
    field = {"walls": walls, "wall_unit": SMALL, "deck": scene["deck"] if n == 2 else 0}
    if n == 2:  # how high the ground stands, one digit pair per 2 x 2 art units (the finished maps are drawn flat)
        deep = Image.open(WEB / f"art/{folder}/depth.png").convert("RGB")
        field["ground"] = ["".join(f"{max(0, deep.getpixel((i, j))[2] - 16):02d}" for i in range(0, 260, 2)) for j in range(0, MAP_ROWS, 2)]
    (out / "field.json").write_text(json.dumps(field))
    if n < 2: return

    man = {"map": "map.webp", "turrets": {}, "foes": {}, "props": {}, "standins": []}

    def strip(key, path, k, pick=None):
        man["standins"].append(path)
        return frames(atlas, [sprites[key][i] for i in pick] if pick else sprites[key], out, path, k)

    smooth(Image.open(WEB / f"art/{folder}/bg.png").convert("RGBA").crop((0, 0, 260, MAP_ROWS)), UNIT).convert("RGB").save(out / "map.webp", quality=88)
    for key in sprites:
        if key.startswith("E:"): man["foes"][key[2:]] = strip(key, f"foes/{slug(key[2:])}.webp", 5.0)
    smooth(Image.open(WEB / f"art/cards/el-earth.png"), 8).save(out / "sign.png")
    for c in json.loads((WEB / "data/cards.json").read_text()):
        name = c["name"]
        if c["collection"] != collection: continue
        if f"T:{name}" in sprites:
            idle, wind, fire = scene["anim"].get(name, (len(sprites[f"T:{name}"]), 0, 0))
            piece = strip(f"T:{name}", f"turrets/{slug(name)}.webp", 5.0, pick=[*range(idle), *range(idle + wind, idle + wind + fire)])
            man["turrets"][name] = piece | {"idle": idle, "fire": fire, "fps": [5.0, 11.0]}
        if f"F:{name}" in sprites: man["props"][name] = strip(f"F:{name}", f"props/{slug(name)}.webp", 5.0)
        if f"S:{name}" in sprites: man["props"][f"spell:{name}"] = strip(f"S:{name}", f"props/spell-{slug(name)}.webp", SMALL)
        src = WEB / f"art/cards/{slug(name)}.png"
        if src.exists():
            smooth(Image.open(src), 10).convert("RGB").resize((480, 560)).crop((0, 64, 480, 496)).resize((600, 540)).save(out / f"cards/{slug(name)}.webp", quality=85)
            man["standins"].append(f"cards/{slug(name)}.webp")
        else: print("no picture:", name)
    (out / "manifest.json").write_text(json.dumps(man, indent=1))
    print(n + 1, len(man["standins"]), "stand-ins,", sum(f.stat().st_size for f in out.rglob("*") if f.is_file()) // 1024, "KB")


for n, (folder, collection) in enumerate(REALMS): realm(n, folder, collection)
