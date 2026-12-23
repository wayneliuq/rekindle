"""Gathers realm 1's art into game/art/realm1.

    python3 tools/pack_art.py <folder with the look B art> <the web game's folder, src/games/heirfall>

Look B pieces (map, turrets, the Drowned, card frame) are copied as they are. Everything not drawn in look B yet is made from the
web game's pixel art, smoothed and enlarged, as a stand-in. manifest.json lists each picture with its frame size and foot point,
so a finished piece replaces a stand-in by changing its file and its line there: no code changes."""
import json, re, shutil, sys
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
PREMIUM, WEB = Path(sys.argv[1]), Path(sys.argv[2])
OUT = ROOT / "game/art/realm1"
UNIT = 6.0  # look B maps are drawn at 6 pixels per art unit; stand-ins match that

TURRETS = {"spray": "Spray Tower", "bell": "Tide Bell", "cannon": "Water Cannon", "lock": "Lock Keeper", "reef": "Reef Turret", "levi": "Leviathan Ballista",
           "fountain": "The Great Fountain", "archer": "Archer Loft", "ballista": "Ballista", "catapult": "Catapult", "treb": "Trebuchet"}
FOES = ["Harpooner", "Mist Eel", "Reef Crab", "Skerrow", "Skerrow's Brood", "Barnacus", "Hullgrim", "Drownmother"]


def slug(name):
    return re.sub(r"[^a-z0-9]+", "-", name.lower())


def scale2x(a):
    """Doubles pixel art and rounds its corners (the EPX rule)."""
    p = np.pad(a, ((1, 1), (1, 1), (0, 0)), "edge")
    u, d, l, r = p[:-2, 1:-1], p[2:, 1:-1], p[1:-1, :-2], p[1:-1, 2:]
    same = lambda x, y: np.abs(x.astype(int) - y.astype(int)).sum(-1) <= 24
    out = np.repeat(np.repeat(a, 2, 0), 2, 1)
    for j, i, x, y, n1, n2 in ((0, 0, l, u, d, r), (0, 1, u, r, l, d), (1, 0, d, l, r, u), (1, 1, r, d, u, l)):
        m = same(x, y) & ~same(x, n1) & ~same(y, n2)
        out[j::2, i::2][m] = x[m]
    return out


def smooth(im, k):
    a = np.array(im.convert("RGBA"))
    a[a[..., 3] == 0] = 0
    for _ in range(3): a = scale2x(a)
    size = (round(im.width * k), round(im.height * k))
    f = a.astype("f4")
    f[..., :3] *= f[..., 3:] / 255
    f = np.stack([np.array(Image.fromarray(f[..., c]).resize(size, Image.LANCZOS)) for c in range(4)], -1)
    f[..., :3] /= np.maximum(f[..., 3:] / 255, 0.01)
    return Image.fromarray(np.clip(f, 0, 255).astype("u1"))


def main():
    for d in ("turrets", "foes", "props", "cards", "icons", "ui"): (OUT / d).mkdir(parents=True, exist_ok=True)
    for old in OUT.rglob("*"):  # Godot's .import files stay, so only pictures that changed are compressed again
        if old.is_file() and old.suffix != ".import": old.unlink()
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
        man["turrets"][name] = {"file": f"turrets/{slug(name)}.webp", "cols": 8, "rows": 6, "idle": 24, "fire": 24, "ax": m["ax"], "ay": m["ay"], "unit": 4.8}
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

    shutil.copy(page / "B_enemy.webp", OUT / "foes/drowned.webp")
    man["foes"]["Drowned"] = {"file": "foes/drowned.webp", "cols": 12, "rows": 10, "frames": 24, "headings": [0.0, 0.58, 1.16, -0.58, -1.16], "ax": 82.9, "ay": 132.7, "unit": 4.8, "tall": 25.0}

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

    for name in FOES: man["foes"][name] = strip(f"E:{name}", f"foes/{slug(name)}.webp", 5.0 if name in ("Drownmother", "Barnacus") else UNIT)
    for what in ("walk", "idle", "attack"): man["props"][f"tallow:{what}"] = strip(f"H:{what}", f"foes/tallow-{what}.webp")
    cards = [c for c in json.loads((WEB / "data/cards.json").read_text()) if c["collection"] == "vaelbrine"]
    for c in cards:
        name = c["name"]
        if f"F:{name}" in scene["sprites"]: man["props"][name] = strip(f"F:{name}", f"props/{slug(name)}.webp", 5.0)
        elif f"W:{name}:0" in scene["sprites"]:
            for i in range(9):
                if f"W:{name}:{i}" in scene["sprites"]: man["props"][f"{name}:{i}"] = strip(f"W:{name}:{i}", f"props/{slug(name)}-{i}.webp", 5.0)
        if name in TURRETS.values(): continue
        src = WEB / f"art/cards/{slug(name)}.png"
        if src.exists():
            smooth(Image.open(src), 10).convert("RGB").resize((480, 560)).crop((0, 64, 480, 496)).resize((600, 540)).save(OUT / f"cards/{slug(name)}.webp", quality=85)
            man["standins"].append(f"cards/{slug(name)}.webp")
        else: print("no picture:", name)
    man["props"]["Face-down"] = strip("F:Face-down", "props/face-down.webp", 5.0)
    man["spans"] = scene["spans"]
    for src in sorted((WEB / "art/icons").glob("*.png")): smooth(Image.open(src), 64 / Image.open(src).width).save(OUT / f"icons/{src.stem}.png")
    (OUT / "manifest.json").write_text(json.dumps(man, indent=1))
    print(len(man["standins"]), "stand-ins,", sum(f.stat().st_size for f in OUT.rglob("*") if f.is_file()) // 1024, "KB")


main()
