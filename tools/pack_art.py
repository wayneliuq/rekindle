"""Gathers the finished art of each realm into game/art/realm1 to realm4.

    python3 tools/pack_art.py <folder with the finished art> <folder with art/icons, the small pixel icons> [parts, see PARTS below]

Neither folder is in this repository. manifest.json lists each picture with its frame size and foot point, so a new picture replaces an old
one by changing its file and its line there: no code changes."""
import json, shutil, sys
from pathlib import Path
from PIL import Image, ImageFilter, ImageOps
import make_signs
import numpy as np
import tiles
from pixel import slug, smooth

ROOT = Path(__file__).resolve().parents[1]
PREMIUM, WEB = Path(sys.argv[1]), Path(sys.argv[2])
UNIT = 4.8  # picture pixels per art unit
HEROES = {"tallow": 1, "brask": 2, "nye": 3, "garrow": 1, "vesper": 1, "pell": 1,
          "odile": 1, "marl": 1, "dace": 1, "linnet": 1, "wren": 1, "edda": 1, "halla": 4, "bird": 1, "clockwork": 1}  # and the realm folder that holds each one's figure

TURRETS = {"spray": "Spray Tower", "bell": "Tide Bell", "cannon": "Water Cannon", "lock": "Lock Keeper", "reef": "Reef Turret", "levi": "Leviathan Ballista",
           "fountain": "The Great Fountain", "archer": "Archer Loft", "ballista": "Ballista", "catapult": "Catapult", "treb": "Trebuchet"}
FOES = {"drowned": "Drowned", "harpooner": "Harpooner", "eel": "Mist Eel", "crab": "Reef Crab", "skerrow": "Skerrow", "brood": "Skerrow's Brood", "barnacus": "Barnacus",
        "hullgrim": "Hullgrim", "drown1": "Drownmother", "drown2": "Drownmother II", "drown3": "Drownmother III"}  # she changes shape twice
TRAPS = {"spikepit": "Spike Pit", "reefspikes": "Reef Spikes", "harpoonpit": "Harpoon Pit", "sinksand": "Sinking Sand", "moat": "Moat", "lid": "Face-down", "cistern": "Cistern",
         "watchfire": "Watch Fire", "manawell": "Mana Well", "royalbanner": "Royal Banner", "mantlet": "Mantlet", "floodgate": "Floodgate", "stonewall": "Stone Wall", "bastion": "Drowned Bastion"}
SPELLS = {"undertow": "Undertow", "volley": "Tidal Volley", "riptide": "Riptide", "breaker": "Breaker", "rising": "Rising Tide", "ebb": "Ebb", "pulldown": "Drowning Pull",
          "monsoon": "Monsoon", "arrows": "Rain of Arrows"}
TURRETS2 = {"brazier": "Brazier Tower", "furnace": "Furnace Mortar", "sunspire": "Sunspire", "bellows": "Bellows", "scorch": "Scorchbolt", "pyre": "Pyre Engine",
            "colossus": "Sun Colossus", "obelisk": "Glass Obelisk", "arbalest": "Arbalest Nest", "smortar": "Siege Mortar"}
FOES2 = {"glassborn": "Glassborn", "skitter": "Dune Skitter", "kiln": "Kiln Guard", "slinger": "Sun Slinger", "shatter": "Shatterling", "shardling": "Shardling",
         "pack": "Sirocco's Pack", "sirocco": "Sirocco", "shardmaw": "Shardmaw", "vitrex": "Vitrex", "solmara": "Solmara"}
TRAPS2 = {"firetrench": "Fire Trench", "cinder": "Cinder Trap", "slagpit": "Slag Pit", "kilnpit": "Kiln Pit", "quarry": "Quarry Wall", "signalpyre": "Signal Pyre",
          "embervault": "Ember Vault", "sunaltar": "Sun Altar", "emberhearth": "Ember Hearth"}
SPELLS2 = {"phoenix": "Phoenix Rite", "inferno": "Inferno", "firebolt": "Firebolt", "flamewave": "Flame Wave", "wildfire": "Wildfire", "scorchsun": "Scorching Sun",
           "steamvent": "Steam Vent", "heatwave": "Heatwave", "slowmatch": "Slow Match", "embercount": "Ember Count", "glassvolley": "Glass Volley", "burnline": "Burn Line"}
TURRETS3 = {"bramble": "Bramble Post", "thornback": "Thornback", "sling": "Stone Sling", "bseed": "Bramble Seed", "tseed": "Thistle Seed", "oseed": "Oak Seed", "harrow": "Harrow Engine",
            "scythe": "Scythe Wheel", "elder": "Elder Hedge", "rootwork": "Rootwork Mortar", "windmill": "Windmill Battery", "spitter": "Thistle Spitter", "woak": "Warden Oak"}
FOES3 = {"ploughman": "Ploughman", "scarecrow": "Scarecrow", "hare": "Field Hare", "ox": "Plough Ox", "burrow": "Burrow", "yoke": "The Yoke", "tattered": "The Tattered Man",
         "coulter": "Coulter the Ploughman", "gleaner": "The Gleaners", "hayward": "The Hayward"}
TRAPS3 = {"thornhedge": "Thorn Hedge", "snarepit": "Snare Pit", "bramblebank": "Bramble Bank", "furrowmine": "Furrow Mine", "tithebarn": "Tithe Barn", "seedvault": "Seed Vault", "lookout": "Lookout Post"}
SPELLS3 = {"ripereckoning": "Ripe Reckoning", "thornburst": "Thornburst", "landslide": "Landslide", "briartorch": "Briar Torch", "hedgelaying": "Hedge Laying", "harvestmoon": "Harvest Moon",
           "mirepit": "Mire Pit", "scatterseed": "Scatter Seed", "cutandlay": "Cut and Lay", "flarerocket": "Flare Rocket"}
TURRETS4 = {"assay": "Assay Tower", "winding": "Winding Engine", "donkey": "Donkey Engine"}  # the other six aim, so turn() packs them
FOES4 = {"picksman": "Picksman", "shotfirer": "Shotfirer", "pithound": "Pit Hound", "propman": "Propman", "roped": "Roped Miner", "cage": "The Cage", "drift": "The Drift", "auger": "Auger",
         "dayshift": "The Day Shift", "pitreeve": "The Pitreeve"}
TRAPS4 = {"icesheet": "Ice Sheet", "frostpit": "Frost Pit", "scree": "Loose Scree", "powderstore": "Powder Store", "tollgate": "Toll Gate", "twinpump": "Twin Pump", "openshaft": "Open Shaft",
          "runcart": "Runaway Cart", "coldcairn": "Cold Cairn", "icehouse": "Ice House", "strongroom": "Strongroom", "companystore": "Company Store"}
SPELLS4 = {"coldfront": "Cold Front", "snowball": "Snowball", "rockfall": "Rockfall", "snowblind": "Snow Blind", "avalanche": "Avalanche", "whitesilence": "White Silence"}
FLAT = ("spikepit", "reefspikes", "harpoonpit", "sinksand", "moat", "lid", "firetrench", "cinder", "slagpit", "kilnpit", "snarepit", "furrowmine", "icesheet", "frostpit", "openshaft", "undertide", "crucible",  # these Traps lie on the road, so enemies walk over them
        "undertow", "riptide", "breaker", "rising", "ebb", "mirepit")  # and enemies wade through these spells
COMMON = ("drowned", "harpooner", "eel", "crab", "glassborn", "skitter", "kiln", "slinger", "shatter", "shardling", "ploughman", "scarecrow", "hare", "ox", "burrow", "picksman", "shotfirer", "pithound", "propman", "roped")
# The powerhouse cards came later and have a folder of their own: which figures belong to each realm. The Warwolf aims, so turn() packs it.
POWER = {1: {"moonwheel": "Moonwheel"}, 2: {"caldera": "Caldera", "linchpin": "Linchpin"}, 3: {"oldbarrow": "The Old Barrow", "motheroak": "Mother Oak"}}
# What only fusion makes, in a folder of its own too: the turrets, then the Traps and Monuments of each realm.
FUSED = {1: ({"confluence": "Confluence", "drownedking": "The Drowned King"}, {"undertide": "The Undertide", "hightide": "High Tide Shrine"}),
         2: ({"twinfire": "Twinfire Tower", "secondsun": "The Second Sun"}, {"crucible": "The Crucible", "undyingforge": "The Undying Forge"}),
         3: ({"twinoak": "Twin Oak", "worldroot": "The World Root"}, {"deepthicket": "The Deep Thicket", "eldergrove": "The Elder Grove"})}
NEW_TURRETS = {"The Warwolf": 2} | dict.fromkeys(("Rime Sprayer", "Snow Mortar", "Pick Thrower", "Frost Lance", "Blast Crew", "Motherlode"), 4)
MARKS = {"thorntuft": "patch"}  # the others keep their name
# Bosses are a little under phone sharpness, and loaded shortly before they arrive. They and all sheets of motions are stored in the smaller Basis form, at one size.
BOSS_SIZE = 0.85
BASIS = """[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://art/%s"

[params]

compress/mode=4
compress/uastc_level=1
compress/rdo_quality_loss=2.0
mipmaps/generate=false
"""
SHRUNK = BASIS.replace("generate=false", "generate=true")  # for pictures shown smaller than they are: without small copies they shimmer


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


class Realm:
    def __init__(self, n: int):
        self.home, self.out = f"realm{n}", ROOT / f"game/art/realm{n}"
        listed = self.out / "manifest.json"
        self.man = json.loads(listed.read_text()) if listed.exists() else {}

    def begin(self) -> "Realm":
        """Takes away every picture the manifest lists, and starts a new one. Everything else in the folder has its own maker."""
        for piece in (p for kind in ("turrets", "foes", "props") for p in self.man.get(kind, {}).values()):
            for clip in (piece, *piece.get("clips", {}).values(), *(m for m in piece.get("turn", {}).values() if isinstance(m, dict))):
                if "file" in clip: (self.out / clip["file"]).unlink(missing_ok=True)  # Godot's .import file stays, so only pictures that changed are compressed again
        self.man = {"turrets": {}, "foes": {}, "props": {}}
        for d in ("turrets", "foes", "props", "cards"): (self.out / d).mkdir(parents=True, exist_ok=True)
        return self

    def basis(self, to: str, how=BASIS):
        f = self.out / (to + ".import")
        if not f.exists(): f.write_text(how % f"{self.home}/{to}")

    def motion(self, src: Path, to: str, m: dict, size=1.0) -> dict:
        """One motion of 24 frames, with its foot point."""
        if size == 1.0: shutil.copy(src, self.out / to)
        else: size = shrink(src, self.out / to, size)
        self.basis(to)
        return {"file": to, "cols": 8, "rows": 3, "ax": round(m["ax"] * size, 2), "ay": round(m["ay"] * size, 2), "unit": round(UNIT * size, 4)}

    def map(self, src: str):
        Image.open(PREMIUM / src).convert("RGB").crop((0, 0, 1560, 2118)).save(self.out / "map.webp", quality=92, method=6)
        self.basis("map.webp")

    def cards(self, img: Path, listed: Path):
        """A painted background with the subject in front of it."""
        for c in json.loads(listed.read_text()):
            bg, fg = (Image.open(img / f"{c['id']}_{x}.webp").convert("RGBA") for x in ("bg", "fg"))
            w = 840
            fg = fg.resize((w, int(fg.height * w / fg.width)), Image.LANCZOS)
            bg = bg.resize((w, 1080))
            bg.alpha_composite(fg, (0, 0), (0, 0, w, min(1080, fg.height)))
            bg.crop((0, 120, 840, 876)).convert("RGB").resize((600, 540), Image.LANCZOS).save(self.out / f"cards/{slug(c['name'])}.webp", quality=90)

    def painted(self, src: Path):
        """Cards that were painted as one picture, by the name of their file."""
        for f in sorted(src.glob("*.webp")):
            shutil.copy(f, self.out / "cards")
            self.basis(f"cards/{f.name}", SHRUNK)

    def foes(self, page: Path, names: dict):
        """Each enemy walks towards you (w0), left (w1) and right (w2), and attacks (h); `pace` is how far a walking loop carries it, in art units."""
        look = json.loads((page / "meta.json").read_text())
        for key, name in names.items():
            clips = {}
            for c in ("w0", "w1", "w2", "h"):
                to = f"foes/{slug(name)}-{c}.webp"
                clips[c] = self.motion(page / f"img/{key}_{c}.webp", to, look[key][c], 1.0 if key in COMMON else BOSS_SIZE)
            self.man["foes"][name] = {**clips["w0"], "frames": 24, "tall": round(look[key]["w0"]["ay"] / UNIT * 0.9, 1), "pace": round(look[key]["v"] * 10, 2), "big": key not in COMMON, "clips": clips}

    def hero(self, page: Path, key: str):
        """A hero also has a standing motion (i), which the menus show."""
        look = json.loads((page / "meta.json").read_text())[key]
        clips = {c: self.motion(page / f"img/{key}_{c}.webp", f"foes/{key}-{c}.webp", look[c]) for c in ("w0", "w1", "w2", "i", "h")}
        self.man["props"][f"hero:{key}"] = {**clips["i"], "frames": 24, "tall": round(look["i"]["ay"] / UNIT, 1), "pace": round(look["v"] * 10, 2), "clips": clips}
        self.man["props"][f"{key}:idle"] = {**clips["i"], "frames": 24, "tall": self.man["props"][f"hero:{key}"]["tall"]}

    def forts(self, page: Path, names: dict, kind="props"):
        """Traps, Monuments and turrets have a standing motion (i) and a working one (a); walls also have both for a road that runs left (1) and right (2)."""
        look = json.loads((page / "meta.json").read_text())
        for key, name in names.items():
            clips = {}
            for c, m in look[key].items():
                to = f"{kind}/{slug(name)}-{c}.webp"
                clips[c] = self.motion(page / f"img/{key}_{c}.webp", to, m)
            self.man[kind][name] = {**clips["i"], "frames": 24, "tall": round(look[key]["i"]["ay"] / UNIT, 1), "clips": clips} | ({"idle": 24, "fire": 24} if kind == "turrets" else {"flat": key in FLAT})

    def effects(self, page: Path, names: dict):
        """Spells on the map, hits (hit:) and shots (shot:, one picture for each of 16 directions, counter-clockwise from the right)."""
        for key, m in json.loads((page / "meta.json").read_text()).items():
            if self.home != "realm1" and key in ("p_stone", "p_arrow", "hitstone"): continue  # copies of realm 1's
            name = f"spell:{names[key]}" if key in names else f"shot:{key[2:]}" if key.startswith("p_") else f"hit:{key[3:].strip('_')}"
            to = f"props/fx-{key.replace('_', '-')}.webp"
            shutil.copy(page / f"img/{key}.webp", self.out / to)
            self.basis(to)
            self.man["props"][name] = {"file": to, "cols": 8, "rows": (m["n"] + 7) // 8, "frames": m["n"], "ax": m["ax"], "ay": m["ay"], "unit": UNIT, "fps": 24, "wide": round(m["w"] / UNIT, 1), "flat": key in FLAT}

    def marks(self, page: Path):
        """What an enemy's conditions look like on it. They have twice the pixels of the other sheets."""
        for key, m in json.loads((page / "meta.json").read_text()).items():
            to = f"props/mark-{MARKS.get(key, key)}.webp"
            shutil.copy(page / f"img/{key}.webp", self.out / to)
            self.basis(to)
            self.man["props"][f"mark:{MARKS.get(key, key)}"] = {"file": to, "cols": 8, "rows": (m["n"] + 7) // 8, "frames": m["n"], "ax": m["ax"], "ay": m["ay"], "unit": UNIT * 2}

    def done(self):
        (self.out / "manifest.json").write_text(json.dumps(self.man, indent=1))
        print(self.home, sum(f.stat().st_size for f in self.out.rglob("*") if f.is_file()) // 1024, "KB")


def halls():
    """The hall inside each realm's castle, behind the menus."""
    for n in (1, 2, 3, 4):
        im = Image.open(PREMIUM.parents[1] / f"mobile-game/fort/realm{n}.webp").convert("RGB")
        h = round(im.height * 1024 / im.width)
        im.resize((1024, h), Image.LANCZOS).crop((0, 0, 1024, 2225)).save(ROOT / f"game/art/realm{n}/hall.webp", quality=90, method=6)
        (ROOT / f"game/art/realm{n}/hall.webp.import").write_text(BASIS % f"realm{n}/hall.webp")


def progress():
    """What stands and hangs in the halls once it is earned: cut-outs on the hall picture. art/hall.json has their places, as shares of its width."""
    src = PREMIUM.parents[1] / "mobile-game/fort/progress"
    said = json.loads((src / "progress.json").read_text())
    wide = said["canvas"][0]
    out = {"manuscripts": said["manuscripts"]}
    for n in (1, 2, 3, 4):
        if f"realm{n}" not in said: continue
        (ROOT / f"game/art/realm{n}/hall").mkdir(exist_ok=True)
        out[f"realm{n}"] = {}
        for name, m in said[f"realm{n}"].items():
            to = f"realm{n}/hall/{name}.webp"
            Image.open(src / m["file"]).convert("RGBA").resize((max(1, round(m["w"] * 1024 / wide)), max(1, round(m["h"] * 1024 / wide))), Image.LANCZOS).save(ROOT / "game/art" / to, quality=92, method=6)
            (ROOT / f"game/art/{to}.import").write_text(BASIS.split("compress/mode")[0] % to + "compress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n")
            out[f"realm{n}"][name] = [round(m[k] / wide, 5) for k in "xywh"]
    (ROOT / "game/art/hall.json").write_text(json.dumps(out, indent=1) + "\n")


def relics():
    """One cut-out for each relic and flask, by its id in data/spoils.json. Small copies are stored too, because the battle bar shows them small."""
    src, out = PREMIUM.parents[1] / "mobile-game/relics", ROOT / "game/art/relics"
    spoils = json.loads((ROOT / "game/data/spoils.json").read_text())
    out.mkdir(exist_ok=True)
    for name in [f"relic-{h['id']}" for h in spoils["heirlooms"]] + [f"flask-{f['id']}" for f in spoils["flasks"]]:
        shutil.copy(src / f"{name}.webp", out)
        (out / f"{name}.webp.import").write_text(BASIS.split("compress/mode")[0] % f"relics/{name}.webp" + "compress/mode=0\nmipmaps/generate=true\ndetect_3d/compress_to=0\n")


def height():
    """How high each map is at each point, so the game can hide what stands behind a bank, a rock or a wall. The heights of black and white are in Road.HEIGHT."""
    for n in (1, 2, 3, 4):
        Image.open(PREMIUM.parents[1] / f"mobile-game/depth/realm{n}.png").resize((780, 1059), Image.BOX).save(ROOT / f"game/art/realm{n}/height.png")
        (ROOT / f"game/art/realm{n}/height.png.import").write_text(BASIS.split("compress/mode")[0] % f"realm{n}/height.png" + "compress/mode=0\nmipmaps/generate=false\ndetect_3d/compress_to=0\n")  # exact, because the game reads it too


def turn():
    """Turrets that aim: a row per direction, packed as tiles (tools/tiles.py) since most of a turret stands still. mobile-game/turn/fine has
    those drawn in more directions, with a second sheet for the resting picture halfway between two rows."""
    src = PREMIUM / "turn"
    if not src.exists(): src = PREMIUM.parents[1] / "mobile-game/turn"
    sheets = {name: (src, m) for name, m in json.loads((src / "turn.json").read_text()).items()}
    fine = src / "fine/turn.json"
    if fine.exists(): sheets |= {name: (src / "fine", m) for name, m in json.loads(fine.read_text()).items()}
    for n in (1, 2, 3, 4):
        r = Realm(n)
        man = r.man
        for name, (at, m) in sheets.items():
            old = man["turrets"].get(name) or ({"file": f"turrets/{slug(name)}-turn.webp"} if NEW_TURRETS.get(name) == n else None)
            if not old: continue
            frames = tiles.cells(Image.open(at / m["file"]), m["cols"], m["rows"])
            if m.get("rest"): frames = np.concatenate([frames, tiles.cells(Image.open(at / m["rest"]), 1, m["rows"])])
            sheet, how = tiles.pack(frames)
            to = f"turrets/{slug(name)}-turn.webp"
            sheet.save(r.out / to, quality=95, exact=True, method=4)
            r.basis(to)
            for f in {old["file"], *(c["file"] for c in old.get("clips", {}).values())} - {to}:
                for end in ("", ".import"): (r.out / (f + end)).unlink(missing_ok=True)
            man["turrets"][name] = {"file": to, "cols": m["cols"], "rows": m["rows"], "idle": 1, "fire": m["frames"][-1] + 3, "ax": m["ax"], "ay": m["ay"], "unit": m["unit"], "tiles": how,
                                    "turn": {"muzzle": m["muzzle"], "frames": m["frames"], "shot": m["shot"], "between": bool(m.get("rest"))}}
            print(name, sheet.size, round(sheet.width * sheet.height / frames[..., 0].size, 2))
        (r.out / "manifest.json").write_text(json.dumps(man, indent=1))


def turns():
    """More directions for the enemies: sheets named by motion and degrees, such as w-40, beside the ones from Realm.foes."""
    src = PREMIUM.parents[1] / "mobile-game/turn/foes"
    sheets = json.loads((src / "foes.json").read_text())
    for n, names in ((1, FOES), (2, FOES2), (3, FOES3), (4, FOES4)):
        r = Realm(n)
        man = r.man
        for key, clips in sheets.items():
            if key not in names: continue
            for c, m in clips.items():
                to = f"foes/{key}-{c.replace('-', 'l')}.webp"
                shutil.copy(src / m["file"], r.out / to)
                r.basis(to)
                man["foes"][names[key]]["clips"][c] = {**m, "file": to}
        (r.out / "manifest.json").write_text(json.dumps(man, indent=1))


def hero_cards():
    """The portrait of each hero, the front and back of a hero card, and the pictures of the cards that belong to a hero."""
    src = PREMIUM.parents[1] / "mobile-game/hero-cards"
    r = Realm(1)
    for name, folder in [(h, "cards") for h in HEROES if (src / f"hero-{h}.webp").exists()] + [("front", "ui"), ("back", "ui")]:
        shutil.copy(src / f"hero-{name}.webp", r.out / folder)
        r.basis(f"{folder}/hero-{name}.webp", SHRUNK)
    for f in sorted((src / "cards").glob("*.webp")):
        shutil.copy(f, r.out / "cards")
        r.basis(f"cards/{f.name}", SHRUNK)


def later_cards(r: Realm, src: Path):
    """The pictures of this realm's cards from a folder of cards that came later."""
    for c in json.loads((ROOT / "game/data/cards.json").read_text()):
        f = src / f"cards/{slug(c['name'])}.webp"
        if c["collection"] != ("vaelbrine", "vulkrave", "thornmarch", "coldharrow")[int(r.home[-1]) - 1] or not f.exists(): continue
        shutil.copy(f, r.out / "cards")
        r.basis(f"cards/{f.name}", SHRUNK)


def powerhouses():
    """The cards a deck is built around: their pictures, and the figures of their Traps and Monuments."""
    src = PREMIUM.parents[1] / "mobile-game/powerhouses"
    for n, names in POWER.items():
        r = Realm(n)
        r.forts(src / "pieces", names)
        later_cards(r, src)
        r.done()


def fused():
    """The cards that only fusion makes, and what they put on the map."""
    src = PREMIUM.parents[1] / "mobile-game/fusion"
    for n, (turrets, forts) in FUSED.items():
        r = Realm(n)
        r.forts(src / "pieces", turrets, "turrets")
        r.forts(src / "pieces", forts)
        later_cards(r, src)
        r.done()


def paintings():
    """Cards painted anew. The biggest have two layers more, for a whole card (game/play/depth.gd): the subject and what is behind it."""
    src = PREMIUM.parents[1] / "mobile-game/card-art/for-game"
    for n in (1, 2, 3, 4):
        r = Realm(n)
        later_cards(r, src)
        for f in (f for f in sorted((src / "deep").glob("*.webp")) if (r.out / f"cards/{f.stem.rsplit('-', 1)[0]}.webp").exists()):
            (r.out / "deep").mkdir(exist_ok=True)
            shutil.copy(f, r.out / "deep")
            r.basis(f"deep/{f.name}", SHRUNK)


def heroes():
    """Heroes that turn: a sheet per motion (w walk, i stand, h hit) with a row per direction. The sheets that faced one way go.
    With names after the word heroes, only those."""
    src = PREMIUM.parents[1] / "mobile-game/turn/heroes"
    only = HEROES.keys() & sys.argv[4:]
    for key, motions in json.loads((src / "heroes.json").read_text()).items():
        if key not in HEROES or (only and key not in only): continue  # not in the game yet, or not asked for
        n = HEROES[key]
        r = Realm(n)
        man = r.man
        hero = man["props"].setdefault(f"hero:{key}", {"clips": {}})
        for m, sheet in motions.items():
            to = f"foes/{key}-turn-{m}.webp"
            packed, how = tiles.pack(tiles.cells(Image.open(src / sheet["file"]), sheet["cols"], sheet["rows"]))
            packed.save(r.out / to, quality=95, exact=True, method=4)
            r.basis(to)
            hero.setdefault("turn", {})[m] = {**sheet, "file": to, "tiles": how}
            print(key, m, packed.size)
            for c in [c for c in hero["clips"] if c[0] == m]:
                old = hero["clips"].pop(c)["file"]
                for end in ("", ".import"): (r.out / (old + end)).unlink(missing_ok=True)
        if not hero["clips"]:  # the menus show the first row of the sheet
            stand = hero["turn"].get("i") or hero["turn"]["w"]
            hero |= {k: stand[k] for k in ("file", "cols", "rows", "ax", "ay", "unit")} | {"frames": 24, "tall": round(stand["ay"] / UNIT, 1), "pace": motions.get("w", {}).get("v", hero.get("pace", 12.0))}
        (r.out / "manifest.json").write_text(json.dumps(man, indent=1))


def realm1():
    r = Realm(1).begin()
    for d in ("icons", "ui"): (r.out / d).mkdir(exist_ok=True)
    page, tur = PREMIUM / "page/img", PREMIUM / "turrets/page"
    shutil.copy(page / "B_map.webp", r.out / "map.webp")
    r.basis("map.webp")
    shutil.copy(page / "B_mask.webp", r.out / "mask.webp")
    shutil.copy(page / "B_front_c.webp", r.out / "ui/card-front.webp")
    shutil.copy(PREMIUM / "cards/page/img/front_neutral_c.webp", r.out / "ui/card-front-neutral.webp")
    shutil.copy(PREMIUM / "vulkrave/cards/img/front_fire_c.webp", r.out / "ui/card-front-fire.webp")
    shutil.copy(PREMIUM / "thornmarch/cards/img/front_earth_c.webp", r.out / "ui/card-front-earth.webp")
    shutil.copy(PREMIUM / "coldharrow/cards/img/front_frost_c.webp", r.out / "ui/card-front-frost.webp")
    make_signs.paint(r.out / "ui")
    shutil.copy(page / "B_back_c.webp", r.out / "ui/card-back.webp")
    meta = json.loads((tur / "meta.json").read_text())
    for key, name in TURRETS.items():  # here both motions are in one sheet
        m = meta[key]
        shutil.copy(tur / f"img/{key}.webp", r.out / f"turrets/{slug(name)}.webp")
        r.basis(f"turrets/{slug(name)}.webp")
        r.man["turrets"][name] = {"file": f"turrets/{slug(name)}.webp", "cols": 8, "rows": m["n"] // 8, "idle": 24, "fire": m["n"] - 24, "ax": m["ax"], "ay": m["ay"], "unit": UNIT}
    r.cards(PREMIUM / "cards/page/img", PREMIUM / "cards/page/cards.json")
    r.foes(PREMIUM / "enemies/page", FOES)
    r.hero(PREMIUM / "enemies/page", "tallow")
    r.forts(PREMIUM / "traps/page", TRAPS)
    r.effects(PREMIUM / "effects/page", SPELLS)
    r.marks(PREMIUM / "marks")
    for src in sorted((WEB / "art/icons").glob("*.png")): smooth(Image.open(src), 64 / Image.open(src).width).save(r.out / f"icons/{src.stem}.png")
    shutil.copy(PREMIUM / "coldharrow/icons/chill.png", r.out / "icons")
    r.done()


def realm2():
    r = Realm(2).begin()
    art = PREMIUM / "vulkrave"
    r.map("vulkrave_map.png")
    r.cards(art / "cards/img", art / "cards/cards.json")
    r.forts(art / "pieces", TURRETS2, "turrets")
    r.foes(art / "pieces", FOES2)
    r.hero(art / "pieces", "brask")
    r.forts(art / "pieces", TRAPS2)
    r.effects(art / "effects", SPELLS2)
    r.done()


def realm3():
    r = Realm(3).begin()
    art = PREMIUM / "thornmarch"
    r.map("thornmarch_map.png")
    r.cards(art / "cards/img", art / "cards/cards.json")
    r.forts(art / "pieces", TURRETS3, "turrets")
    r.foes(art / "pieces", FOES3)
    r.forts(art / "pieces", TRAPS3)
    r.effects(art / "effects", SPELLS3)
    r.done()


def realm4():
    r = Realm(4).begin()
    art = PREMIUM / "coldharrow"
    r.map("coldharrow_map.png")
    r.painted(art / "cards")
    r.forts(art / "pieces", TURRETS4, "turrets")
    r.foes(art / "pieces", FOES4)
    r.forts(art / "pieces", TRAPS4)
    r.effects(art / "effects", SPELLS4)
    r.done()


def cleared(subject: Image.Image) -> Image.Image:
    """White where the background shows, with a soft edge around the subject."""
    return ImageOps.invert(subject.resize((600, 540)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(4))).resize((120, 108), Image.LANCZOS)


def foil(out: Path):
    """Where a card's picture shows its background, small, for every card with a shine, on one sheet: game/play/foil.gd reads it."""
    names, cells = [], []
    for home in ("cards/page", "vulkrave/cards", "thornmarch/cards"):
        for c in json.loads((PREMIUM / home / "cards.json").read_text()):
            if c["rar"] not in ("Uncommon", "Rare"): continue
            a = Image.open(PREMIUM / home / f"img/{c['id']}_fg.webp").getchannel("A").resize((840, 1176), Image.LANCZOS).crop((0, 120, 840, 876))
            names.append(slug(c["name"]))
            cells.append(cleared(a))
    later = [f for at in ("mobile-game/hero-cards", "mobile-game/powerhouses", "idle-td/premium/coldharrow", "mobile-game/fusion") for f in sorted((PREMIUM.parents[1] / at / "subjects").glob("*.webp"))]
    for f in later:  # the subjects of the cards painted as one picture
        names.append(f.stem)
        cells.append(cleared(Image.open(f).convert("L")))
    for f in sorted((PREMIUM.parents[1] / "mobile-game/hero-cards/heroes").glob("*.webp")):  # the heroes on their own cards
        names.append(f"hero-{f.stem}")
        cells.append(cleared(Image.open(f).convert("L")))
    for f in sorted((PREMIUM.parents[1] / "mobile-game/card-art/for-game/subjects").glob("*.webp")):  # cards painted anew take the place of the old ones
        cells[names.index(f.stem)] = cleared(Image.open(f).convert("L"))
    sheet = Image.new("L", (9 * 120, -(-len(cells) // 9) * 108))
    for i, cell in enumerate(cells): sheet.paste(cell, (i % 9 * 120, i // 9 * 108))
    sheet.convert("RGB").save(out / "realm1/ui/foil.webp", quality=92)
    (out / "foil.json").write_text(json.dumps(names))


def marks():
    r = Realm(1)
    r.marks(PREMIUM / "marks")
    r.done()


PARTS = {"1": realm1, "2": realm2, "3": realm3, "4": realm4, "hall": halls, "progress": progress, "relics": relics, "powerhouses": powerhouses, "fused": fused, "paintings": paintings, "heroes": heroes,
         "herocards": hero_cards, "turns": turns, "height": height, "turn": turn, "foil": lambda: foil(ROOT / "game/art"), "marks": marks}
LATER = {"powerhouses", "fused", "paintings", "heroes", "turns", "turn"}  # these write into a realm's manifest, so a realm made anew needs them again
asked = set(sys.argv[3:]) or PARTS.keys() - {"marks"}  # realm 1 makes the marks itself
if asked & {"1", "2", "3", "4"}: asked |= LATER
for part, make in PARTS.items():
    if part in asked: make()
