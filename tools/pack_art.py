"""Gathers realm 1's art into game/art/realm1.

    python3 tools/pack_art.py <folder with the look B art> <the web game's folder, src/games/heirfall>

Look B pieces (map, turrets, enemies, Traps, Monuments, card frame) are copied as they are. Everything not drawn in look B yet is made from the
web game's pixel art, smoothed and enlarged, as a stand-in. manifest.json lists each picture with its frame size and foot point,
so a finished piece replaces a stand-in by changing its file and its line there: no code changes. pack_standins.py makes the rest."""
import json, shutil, sys
from pathlib import Path
import numpy as np
from PIL import Image
from pixel import slug, smooth

ROOT = Path(__file__).resolve().parents[1]
PREMIUM, WEB = Path(sys.argv[1]), Path(sys.argv[2])
OUT = ROOT / "game/art/realm1"
UNIT = 6.0  # look B maps are drawn at 6 pixels per art unit; stand-ins match that

TURRETS = {"spray": "Spray Tower", "bell": "Tide Bell", "cannon": "Water Cannon", "lock": "Lock Keeper", "reef": "Reef Turret", "levi": "Leviathan Ballista",
           "fountain": "The Great Fountain", "archer": "Archer Loft", "ballista": "Ballista", "catapult": "Catapult", "treb": "Trebuchet"}
FOES = {"drowned": "Drowned", "harpooner": "Harpooner", "eel": "Mist Eel", "crab": "Reef Crab", "skerrow": "Skerrow", "brood": "Skerrow's Brood", "barnacus": "Barnacus",
        "hullgrim": "Hullgrim", "drown1": "Drownmother", "drown2": "Drownmother II", "drown3": "Drownmother III"}  # she changes shape twice
TRAPS = {"spikepit": "Spike Pit", "reefspikes": "Reef Spikes", "harpoonpit": "Harpoon Pit", "sinksand": "Sinking Sand", "moat": "Moat", "lid": "Face-down", "cistern": "Cistern",
         "watchfire": "Watch Fire", "manawell": "Mana Well", "royalbanner": "Royal Banner", "mantlet": "Mantlet", "floodgate": "Floodgate", "stonewall": "Stone Wall", "bastion": "Drowned Bastion"}
FLAT = ("spikepit", "reefspikes", "harpoonpit", "sinksand", "moat", "lid")  # these lie on the road, so enemies walk over them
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
    shutil.copy(page / "B_back_c.webp", OUT / "ui/card-back.webp")

    meta = json.loads((tur / "meta.json").read_text())
    skies = [Image.open(page / f"B_{n}_bg.webp").convert("RGBA") for n in ("spray", "levi")]
    for key, name in TURRETS.items():
        m = meta[key]
        shutil.copy(tur / f"img/{key}.webp", OUT / f"turrets/{slug(name)}.webp")
        man["turrets"][name] = {"file": f"turrets/{slug(name)}.webp", "cols": 8, "rows": m["n"] // 8, "idle": 24, "fire": m["n"] - 24, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}
        # card picture: the turret itself in front of the painted sea and sky
        frame = Image.open(tur / f"img/{key}.webp").convert("RGBA").crop((0, 0, m["w"], m["h"]))
        box = frame.crop((max(0, int(m["ax"]) - 105), 0, min(m["w"], int(m["ax"]) + 105), min(m["h"], int(m["ay"]) + 70)))
        sky = skies[0].crop((24, 170, 424, 530)) if name != "Leviathan Ballista" else skies[1].crop((0, 60, 840, 816))
        pic = sky.resize((600, 540), Image.LANCZOS)
        k = min(520 / box.height, 560 / box.width)
        box = box.resize((int(box.width * k), int(box.height * k)), Image.LANCZOS)
        fade = np.clip(np.minimum(np.arange(box.width), box.width - 1 - np.arange(box.width)) / 60, 0, 1)  # the shadow runs out softly
        box.putalpha(Image.fromarray((np.array(box.getchannel("A")) * fade).astype("u1")))
        pic.alpha_composite(box, ((600 - box.width) // 2, 540 - box.height + 14 if box.height < 526 else 0))
        pic.convert("RGB").save(OUT / f"cards/{slug(name)}.webp", quality=88)
    for name in ("spray", "levi"):  # two cards have their own scene
        bg, fg = (Image.open(page / f"B_{name}_{x}.webp").convert("RGBA") for x in ("bg", "fg"))
        w = 840
        fg = fg.resize((w, int(fg.height * w / fg.width)), Image.LANCZOS)
        bg = bg.resize((w, 1080))
        bg.alpha_composite(fg, (0, 0), (0, 0, w, min(1080, fg.height)))
        bg.crop((0, 120, 840, 876)).convert("RGB").resize((600, 540), Image.LANCZOS).save(OUT / f"cards/{slug(TURRETS[name])}.webp", quality=90)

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

    scene = json.loads((WEB / "art/vael/scene.json").read_text())
    atlas = Image.open(WEB / "art/vael/atlas.png").convert("RGBA")

    def strip(key, path, k=UNIT):
        fr = scene["sprites"][key]
        w, h, foot = max(f[2] for f in fr), max(f[3] for f in fr), fr[0][4]
        sheet = Image.new("RGBA", (round(w * k) * len(fr), round(h * k)))
        for i, (x, y, fw, fh, _) in enumerate(fr): sheet.paste(smooth(atlas.crop((x, y, x + fw, y + fh)), k), (i * round(w * k), 0))
        sheet.save(OUT / path, quality=90)
        man["standins"].append(path)
        return {"file": path, "cols": len(fr), "rows": 1, "frames": len(fr), "ax": w * k / 2, "ay": foot * k, "unit": k, "tall": float(foot)}

    clips = {}  # the hero also has a standing motion (i)
    for c in ("w0", "w1", "w2", "i", "h"):
        m, to = look["tallow"][c], f"foes/tallow-{c}.webp"
        shutil.copy(foes / f"img/tallow_{c}.webp", OUT / to)
        clips[c] = {"file": to, "cols": 8, "rows": 3, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}
    man["props"]["hero:tallow"] = {**clips["i"], "frames": 24, "tall": round(look["tallow"]["i"]["ay"] / 4.8, 1), "pace": round(look["tallow"]["v"] * 10, 2), "clips": clips}
    man["props"]["tallow:idle"] = {**clips["i"], "frames": 24, "tall": man["props"]["hero:tallow"]["tall"]}  # for the menus
    cards = [c for c in json.loads((WEB / "data/cards.json").read_text()) if c["collection"] == "vaelbrine"]
    for c in cards:
        name = c["name"]
        if name in TURRETS.values(): continue
        src = WEB / f"art/cards/{slug(name)}.png"
        if src.exists():
            smooth(Image.open(src), 10).convert("RGB").resize((480, 560)).crop((0, 64, 480, 496)).resize((600, 540)).save(OUT / f"cards/{slug(name)}.webp", quality=85)
            man["standins"].append(f"cards/{slug(name)}.webp")
        else: print("no picture:", name)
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
    for src in sorted((WEB / "art/icons").glob("*.png")): smooth(Image.open(src), 64 / Image.open(src).width).save(OUT / f"icons/{src.stem}.png")
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1))
    print(len(man["standins"]), "stand-ins,", sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file()) // 1024, "KB")


main()
