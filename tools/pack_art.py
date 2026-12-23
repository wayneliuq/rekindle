"""Gathers realm 1's art into game/art/realm1.

    python3 tools/pack_art.py <folder with the look B art> <the web game's folder, src/games/heirfall>

The icons come from the web game, smoothed. manifest.json lists each picture with its frame size and foot point, so a new
picture replaces an old one by changing its file and its line there: no code changes. pack_standins.py makes the other realms."""
import json, shutil, sys
from pathlib import Path
from PIL import Image
from pixel import slug, smooth

ROOT = Path(__file__).resolve().parents[1]
PREMIUM, WEB = Path(sys.argv[1]), Path(sys.argv[2])
OUT = ROOT / "game/art/realm1"

TURRETS = {"spray": "Spray Tower", "bell": "Tide Bell", "cannon": "Water Cannon", "lock": "Lock Keeper", "reef": "Reef Turret", "levi": "Leviathan Ballista",
           "fountain": "The Great Fountain", "archer": "Archer Loft", "ballista": "Ballista", "catapult": "Catapult", "treb": "Trebuchet"}
FOES = {"drowned": "Drowned", "harpooner": "Harpooner", "eel": "Mist Eel", "crab": "Reef Crab", "skerrow": "Skerrow", "brood": "Skerrow's Brood", "barnacus": "Barnacus",
        "hullgrim": "Hullgrim", "drown1": "Drownmother", "drown2": "Drownmother II", "drown3": "Drownmother III"}  # she changes shape twice
TRAPS = {"spikepit": "Spike Pit", "reefspikes": "Reef Spikes", "harpoonpit": "Harpoon Pit", "sinksand": "Sinking Sand", "moat": "Moat", "lid": "Face-down", "cistern": "Cistern",
         "watchfire": "Watch Fire", "manawell": "Mana Well", "royalbanner": "Royal Banner", "mantlet": "Mantlet", "floodgate": "Floodgate", "stonewall": "Stone Wall", "bastion": "Drowned Bastion"}
FLAT = ("spikepit", "reefspikes", "harpoonpit", "sinksand", "moat", "lid")  # these lie on the road, so enemies walk over them
SPELLS = {"undertow": "Undertow", "volley": "Tidal Volley", "riptide": "Riptide", "breaker": "Breaker", "rising": "Rising Tide", "ebb": "Ebb", "pulldown": "Drowning Pull",
          "monsoon": "Monsoon", "arrows": "Rain of Arrows"}
STANDING = ("volley", "pulldown", "monsoon", "arrows")  # these stand up from the ground; enemies wade through the others
COMMON = ("drowned", "harpooner", "eel", "crab")
# Bosses and Traps are stored in the smaller Basis form. Bosses are also a little under phone sharpness, and loaded shortly before they arrive.
BOSS_SIZE = 0.85
BASIS = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://art/realm1/%s"

[params]

compress/mode=4
compress/uastc_level=1
compress/rdo_quality_loss=2.0
mipmaps/generate=false
"""


def shrink(src: Path, to: Path, by: float) -> float:
    """A sheet of 8 x 3 frames, each made smaller on its own so that neighbours don't bleed. Returns the exact factor."""
    im = Image.open(src).convert("RGBA")
    w, h = im.width // 8, im.height // 3
    nw = round(w * by)
    k = nw / w
    nh = round(h * k)
    out = Image.new("RGBA", (nw * 8, nh * 3))
    for i in range(24):
        x, y = i % 8, i // 8
        one = im.crop((x * w, y * h, x * w + w, y * h + h)).convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
        out.paste(one, (x * nw, y * nh))
    out.save(to, quality=92, method=4)
    return k


def main():
    for d in ("turrets", "foes", "props", "cards", "icons", "ui"): (OUT / d).mkdir(parents=True, exist_ok=True)
    for old in OUT.rglob("*"):  # Godot's .import files stay, so only pictures that changed are compressed again
        if old.is_file() and old.suffix != ".import" and old.stem not in ("walls", "field"): old.unlink()  # those two are pack_standins.py's
    page, tur = PREMIUM / "page/img", PREMIUM / "turrets/page"
    man = {"turrets": {}, "foes": {}, "props": {}, "standins": []}
    shutil.copy(page / "B_map.webp", OUT / "map.webp")
    shutil.copy(page / "B_mask.webp", OUT / "mask.webp")
    shutil.copy(page / "B_front_c.webp", OUT / "ui/card-front.webp")
    shutil.copy(PREMIUM / "cards/page/img/front_neutral_c.webp", OUT / "ui/card-front-neutral.webp")
    shutil.copy(page / "B_back_c.webp", OUT / "ui/card-back.webp")

    meta = json.loads((tur / "meta.json").read_text())
    for key, name in TURRETS.items():
        m = meta[key]
        shutil.copy(tur / f"img/{key}.webp", OUT / f"turrets/{slug(name)}.webp")
        man["turrets"][name] = {"file": f"turrets/{slug(name)}.webp", "cols": 8, "rows": m["n"] // 8, "idle": 24, "fire": m["n"] - 24, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}

    # card pictures: a painted background with the subject in front of it
    for c in json.loads((PREMIUM / "cards/page/cards.json").read_text()):
        bg, fg = (Image.open(PREMIUM / f"cards/page/img/{c['id']}_{x}.webp").convert("RGBA") for x in ("bg", "fg"))
        w = 840
        fg = fg.resize((w, int(fg.height * w / fg.width)), Image.LANCZOS)
        bg = bg.resize((w, 1080))
        bg.alpha_composite(fg, (0, 0), (0, 0, w, min(1080, fg.height)))
        bg.crop((0, 120, 840, 876)).convert("RGB").resize((600, 540), Image.LANCZOS).save(OUT / f"cards/{slug(c['name'])}.webp", quality=90)

    # each enemy walks towards you (w0), left (w1) and right (w2), and attacks (h); `pace` is how far a walking loop carries it, in art units
    foes = PREMIUM / "enemies/page"
    look = json.loads((foes / "meta.json").read_text())
    for key, name in FOES.items():
        clips = {}
        for c in ("w0", "w1", "w2", "h"):
            m, to = look[key][c], f"foes/{slug(name)}-{c}.webp"
            size = 1.0
            if key in COMMON: shutil.copy(foes / f"img/{key}_{c}.webp", OUT / to)
            else:
                size = shrink(foes / f"img/{key}_{c}.webp", OUT / to, BOSS_SIZE)
                if not (OUT / (to + ".import")).exists(): (OUT / (to + ".import")).write_text(BASIS % to)
            clips[c] = {"file": to, "cols": 8, "rows": 3, "ax": round(m["ax"] * size, 2), "ay": round(m["ay"] * size, 2), "unit": round(4.8 * size, 4)}
        man["foes"][name] = {**clips["w0"], "frames": 24, "tall": round(look[key]["w0"]["ay"] / 4.8 * 0.9, 1), "pace": round(look[key]["v"] * 10, 2), "big": key not in COMMON, "clips": clips}

    clips = {}  # the hero also has a standing motion (i)
    for c in ("w0", "w1", "w2", "i", "h"):
        m, to = look["tallow"][c], f"foes/tallow-{c}.webp"
        shutil.copy(foes / f"img/tallow_{c}.webp", OUT / to)
        clips[c] = {"file": to, "cols": 8, "rows": 3, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}
    man["props"]["hero:tallow"] = {**clips["i"], "frames": 24, "tall": round(look["tallow"]["i"]["ay"] / 4.8, 1), "pace": round(look["tallow"]["v"] * 10, 2), "clips": clips}
    man["props"]["tallow:idle"] = {**clips["i"], "frames": 24, "tall": man["props"]["hero:tallow"]["tall"]}  # for the menus
    # Traps and Monuments have a standing motion (i) and a working one (a); walls also have both for a road that runs left (1) and right (2)
    traps = PREMIUM / "traps/page"
    look = json.loads((traps / "meta.json").read_text())
    for key, name in TRAPS.items():
        clips = {}
        for c, m in look[key].items():
            to = f"props/{slug(name)}-{c}.webp"
            shutil.copy(traps / f"img/{key}_{c}.webp", OUT / to)
            if not (OUT / (to + ".import")).exists(): (OUT / (to + ".import")).write_text(BASIS % to)
            clips[c] = {"file": to, "cols": 8, "rows": 3, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}
        man["props"][name] = {**clips["i"], "frames": 24, "tall": round(look[key]["i"]["ay"] / 4.8, 1), "flat": key in FLAT, "clips": clips}
    # spells on the map, hits (hit:) and shots (shot:, one picture for each of 16 directions, counter-clockwise from the right)
    look = json.loads((PREMIUM / "effects/page/meta.json").read_text())
    for key, m in look.items():
        name = f"spell:{SPELLS[key]}" if key in SPELLS else f"shot:{key[2:]}" if key.startswith("p_") else f"hit:{key[3:]}"
        to = f"props/fx-{key.replace('_', '-')}.webp"
        shutil.copy(PREMIUM / f"effects/page/img/{key}.webp", OUT / to)
        if not (OUT / (to + ".import")).exists(): (OUT / (to + ".import")).write_text(BASIS % to)
        man["props"][name] = {"file": to, "cols": 8, "rows": (m["n"] + 7) // 8, "frames": m["n"], "ax": m["ax"], "ay": m["ay"], "unit": 4.8, "fps": 24, "wide": round(m["w"] / 4.8, 1), "flat": key in SPELLS and key not in STANDING}
    for src in sorted((WEB / "art/icons").glob("*.png")): smooth(Image.open(src), 64 / Image.open(src).width).save(OUT / f"icons/{src.stem}.png")
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1))
    print(len(man["standins"]), "stand-ins,", sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file()) // 1024, "KB")


main()
