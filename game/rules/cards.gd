class_name Cards
## What each card does in a siege, one row per card and per rank. Its text, cost and element are in data/cards.json, and what the words
## of these rows mean in data/effect_words.json.

const REALMS := ["vaelbrine", "vulkrave", "thornmarch", "coldharrow"]  ## in order; a card's collection is the realm it comes with
const AFF_ELEMENTS := ["Water", "Fire", "Earth"]  ## the elements whose cards build Affinity
const STARTER_COPIES := { "Water Cannon": 3.0, "Tide Lens": 3.0, "Floodgate": 1.0, "Iron Sights": 1.0, "Undertow": 1.0, "Rain of Arrows": 1.0 }  ## of all other starter cards the starter deck has two

static var CARDS: Array  ## every card of the game, as in data/cards.json
static var CARD: Dictionary  ## the same by name, and later also the evolved ones
static var STARTER_DECK: Array
static var RANKED: Dictionary  ## every card at ranks 1 to 3

## What each card does at rank 1. Evo adds its forms.
static var FX := {
	"Tide Bell": { "k": "turret", "range": 2.0, "dmg": 14.0, "sps": 1.0, "hit": "single", "bell": true },
	"Water Cannon": { "k": "turret", "range": 6.0, "dmg": 16.0, "sps": 1.5, "hit": "splash", "on": { "soak": 1.0 }, "nth": { "every": 5.0,
		"hit": "bigsplash", "on": { "drag": 2.0 } } },
	"Lock Keeper": { "k": "turret", "range": 3.0, "dmg": 19.0, "sps": 1.0, "hit": "single", "dearLess": 1.0 },
	"Reef Turret": { "k": "turret", "range": 2.0, "dmg": 15.0, "sps": 1.0, "hit": "single", "perAff": 2.0, "keepAff": true },
	"Leviathan Ballista": { "k": "turret", "range": 6.0, "dmg": 24.0, "sps": 0.5, "hit": "pierce", "pierce": 99.0, "on": { "soak": 1.0 }, "grow": true,
		"blow": { "volley": 1.0 } },
	"The Great Fountain": { "k": "turret", "range": 5.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "perAff": 10.0, "affLeast": 10.0, "fountain": true,
		"blow": { "surge": true } },
	"Archer Loft": { "k": "turret", "range": 4.0, "dmg": 11.0, "sps": 4.0, "hit": "single", "kin": 0.25 },
	"Trebuchet": { "k": "turret", "range": 6.0, "dmg": 80.0, "sps": 0.5, "hit": "bigsplash", "pulse": { "every": 20.0, "x": 5.0, "on": { "stun": 2.0 } } },
	"Tidal Volley": { "k": "spell", "third": { "mana": 1.0 }, "front": 5.0, "dmg": 200.0, "on": { "soak": 1.0 } },
	"Undertow": { "k": "spell", "front": 6.0, "dmg": 80.0, "on": { "undertow": 1.0 } },
	"Riptide": { "k": "spell", "front": 5.0, "dmg": 60.0, "vsSoaked": 3.0 },
	"Drowning Pull": { "k": "spell", "front": 6.0, "dmg": 50.0, "perStack": { "st": "drag", "dmg": 70.0 } },
	"Rising Tide": { "k": "spell", "all": true, "on": { "soak": 1.0 }, "discPer": 5.0, "discMost": 2.0 },
	"Tide Pool": { "k": "spell", "draw": 2.0, "waterDrawDisc": true },
	"Breaker": { "k": "spell", "front": 8.0, "perAff": 25.0, "spendAff": true },
	"Monsoon": { "k": "spell", "rain": { "dps": 25.0, "s": 5.0, "perMana": true, "soak": true } },
	"Rain of Arrows": { "k": "spell", "rain": { "dps": 30.0, "s": 10.0, "front": 8.0 } },
	"Mason's Repair": { "k": "spell", "repair": 0.15, "repairShield": true },
	"Scout's Report": { "k": "spell", "draw": 2.0 },
	"Quartermaster": { "k": "spell", "copy": "any", "copyN": 2.0, "copyDisc": 1.0, "copyTop": true },
	"War Horn": { "k": "spell", "horn": 15.0, "hornRate": 2.0 },
	"Tide Lens": { "k": "equip", "on": { "soak": 1.0 }, "leap": 0.5 },
	"Harpoon Rig": { "k": "equip", "pierce": 5.0, "undertowFirst": true },
	"Iron Sights": { "k": "equip", "critEvery": 5.0, "critMult": 5.0 },
	"Moat": { "k": "fort", "sign": "swift", "moat": true, "rp": 1.4 },
	"Floodgate": { "k": "fort", "sign": "crowd", "floodgate": true },
	"Cistern": { "k": "fort", "monument": true, "cistern": true, "cisternMana": 2.0 },
	"Drowned Bastion": { "k": "fort", "sign": "elite", "bastion": true, "bastionPct": 0.02, "affLeast": 4.0, "blow": { "shield": true } },
	"Stone Wall": { "k": "fort", "sign": "ranged", "quarry": 0.02, "quarryAdds": true },
	"Spike Pit": { "k": "fort", "spikes": 1100.0, "killGrow": 0.01 },
	"Watch Fire": { "k": "fort", "sign": "swift", "monument": true, "watchFire": true },
	"Mana Well": { "k": "fort", "monument": true, "manaWell": true, "wellEvery": 15.0 },
	"Royal Banner": { "k": "fort", "monument": true, "banner": 0.3 },
	# Traps: every enemy sign gets two Traps per realm
	"Harpoon Pit": { "k": "fort", "sign": "elite", "spikes": 2600.0, "single": true },
	# ---------------- Vulkrave (fire) ----------------
	# its turrets have 1 more range and 50% more damage than others of their cost
	"Brazier Tower": { "k": "turret", "range": 3.0, "dmg": 9.0, "sps": 3.0, "hit": "single", "on": { "burn": 1.0 }, "spread": 2.0 },
	"Furnace Mortar": { "k": "turret", "range": 5.0, "dmg": 60.0, "sps": 0.8, "hit": "splash", "on": { "burn": 1.0 }, "boom": 1.0 },
	"Sunspire": { "k": "turret", "range": 4.0, "dmg": 18.0, "sps": 4.0, "hit": "single", "heat": true },
	"Bellows": { "k": "turret", "range": 3.0, "dmg": 15.0, "sps": 1.0, "hit": "single", "onPlayMana": 2.0 },
	"Pyre Engine": { "k": "turret", "range": 3.0, "dmg": 30.0, "sps": 1.0, "hit": "single", "perBurn": 12.0 },
	"Sun Colossus": { "k": "turret", "range": 4.0, "dmg": 100.0, "sps": 1.0, "hit": "splash", "on": { "burn": 2.0 }, "heat": true, "flare": 600.0,
		"theme": { "by": "surges", "each": 1.0, "least": 3.0 }, "blow": { "flare": true } },
	"Glass Obelisk": { "k": "turret", "range": 5.0, "dmg": 0.0, "sps": 1.0, "hit": "pierce", "pierce": 99.0, "allIn": 45.0, "on": { "scorch": 1.0 },
		"blow": { "volley": 1.0 } },
	"Arbalest Nest": { "k": "turret", "range": 3.0, "dmg": 12.0, "sps": 2.0, "hit": "multi", "multi": 3.0, "perEquip": 1.0 },
	"Ember Coil": { "k": "equip", "on": { "burn": 1.0 }, "vsBurn": 0.1 },
	"Heat Sink": { "k": "equip", "noOverheat": true, "heatTop": 2.0 },
	"Sun Crystal": { "k": "equip", "mult": 1.5, "stokedMult": 2.5 },
	"Firebolt": { "k": "spell", "toughest": true, "dmg": 150.0, "on": { "burn": 2.0 }, "onward": true },
	"Fan the Flames": { "k": "spell", "stoke": true, "draw": 1.0 },
	"Kindling": { "k": "spell", "mana": 2.0, "once": true, "mark": true },
	"Steam Vent": { "k": "spell", "front": 6.0, "on": { "soak": 1.0, "burn": 1.0 } },
	"Scorching Sun": { "k": "spell", "all": true, "perStack": { "st": "burn", "dmg": 40.0 }, "on": { "burn": 2.0 } },
	"Wildfire": { "k": "spell", "all": true, "burningOnly": true, "on": { "cinder": 1.0, "burn": 1.0 } },
	"Inferno": { "k": "spell", "all": true, "allIn": 80.0, "on": { "burn": 3.0 } },
	"Phoenix Rite": { "k": "spell", "repair": 0.3, "nearWalls": true, "dmg": 200.0, "on": { "burn": 2.0 }, "phoenix": true },
	"Tinker's Bench": { "k": "spell", "tinker": true, "draw": 1.0 },
	"Fire Trench": { "k": "fort", "sign": "swift", "trench": true },
	"Cinder Trap": { "k": "fort", "cinderTrap": true, "trapBurn": 1.2, "burnDouble": true },
	"Ember Vault": { "k": "fort", "monument": true, "vault": 1.0, "fillFaster": 0.2 },
	"Sun Altar": { "k": "fort", "monument": true, "sunAltar": true, "blow": { "stoke": true } },
	# ---------------- Thornmarch (earth) ----------------
	# its turrets start about 20% weaker than others of their cost, because they Grow
	"Bramble Post": { "k": "turret", "range": 3.0, "dmg": 6.0, "sps": 4.0, "hit": "single", "grows": true, "on": { "thorns": 1.0 }, "aimGrow": 5.0 },
	"Stone Sling": { "k": "turret", "range": 5.0, "dmg": 20.0, "sps": 1.0, "hit": "splash", "grows": true, "ripen": true },
	"Thistle Seed": { "k": "turret", "range": 1.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "sow": { "into": "Thistle Spitter", "n": 1.0 } },
	"Oak Seed": { "k": "turret", "range": 1.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "sow": { "into": "Warden Oak", "n": 5.0 } },
	"Thistle Spitter": { "k": "turret", "range": 4.0, "dmg": 6.0, "sps": 3.0, "hit": "single", "grows": true, "on": { "seeded": 1.0 } },
	"Warden Oak": { "k": "turret", "range": 4.0, "dmg": 40.0, "sps": 1.0, "hit": "splash", "grows": true, "hpMult": 3.0, "strikeOn": { "thorns": 2.0 } },
	"Scythe Wheel": { "k": "turret", "range": 2.0, "dmg": 12.0, "sps": 2.0, "hit": "multi", "multi": 99.0, "grows": true, "growCrowd": true },
	"Elder Hedge": { "k": "turret", "range": 3.0, "dmg": 16.0, "sps": 1.0, "hit": "single", "hpMult": 4.0, "stopN": 5.0, "hitGrow": 5.0,
		"strikeOn": { "thorns": 3.0 } },
	"Rootwork Mortar": { "k": "turret", "range": 6.0, "dmg": 34.0, "sps": 0.5, "hit": "bigsplash", "grows": true, "patch": 1.0, "blow": { "patch": 1.0 } },
	"Windmill Battery": { "k": "turret", "range": 4.0, "dmg": 12.0, "sps": 2.0, "hit": "single", "drawS": 30.0 },
	"Thorn Shot": { "k": "equip", "on": { "thorns": 1.0, "seeded": 1.0 } },
	"Graft": { "k": "equip", "giveGrow": true, "graft": true },
	"Gearwork Loader": { "k": "equip", "rate": 1.1, "rateGrow": 0.03 },
	"Scatter Seed": { "k": "spell", "front": 5.0, "sowPatch": 2.0 },
	"Cut and Lay": { "k": "spell", "front": 6.0, "on": { "thorns": 2.0 }, "onFirst": true, "perStack": { "st": "thorns", "dmg": 60.0 }, "ripen": true },
	"Landslide": { "k": "spell", "all": true, "dmg": 120.0, "on": { "drag": 2.0 }, "ripen": true },
	"Briar Torch": { "k": "spell", "front": 6.0, "on": { "burn": 1.0, "thorns": 1.0 } },
	"Overgrowth": { "k": "spell", "growAll": 3.0, "ripen": true },
	"Patience": { "k": "spell", "ripenHand": 1.0, "once": true, "mark": true },
	"Ripe Reckoning": { "k": "spell", "front": 8.0, "perRip": 30.0 },
	"Fallow Field": { "k": "spell", "shift": true, "shiftRip": 2.0 },
	# ---------------- spells ----------------
	# Rising Tide
	"Backwash": { "k": "spell", "recall": "lastWater", "recallN": 2.0, "recallDisc": 1.0 },
	"Pearl Diver": { "k": "spell", "dig": 3.0, "digDisc": 1.0 },
	"Spring Tide": { "k": "spell", "next": { "on": { "soak": 2.0, "drag": 2.0 }, "waves": 3.0 } },
	"Breakwater": { "k": "spell", "nearWalls": true, "shield": 0.15, "on": { "drag": 3.0, "undertow": 1.0 }, "reflex": "walls" },
	"Sluice Order": { "k": "spell", "reburst": 2.0 },
	"Water Fusion": { "k": "spell", "fuse": { "el": "Water", "less": 1.0 }, "once": true },
	"High Water": { "k": "spell", "field": { "soakMana": 2.0 } },
	# Firebreak
	"Ember Count": { "k": "spell", "front": 5.0, "dmg": 60.0, "perCast": 8.0, "on": { "burn": 1.0 } },
	"Drought": { "k": "spell", "field": { "burnStays": true, "vsBurning": 0.25 } },
	"Rekindle": { "k": "spell", "recall": "fire", "recallPow": 1.5, "once": true, "mark": true },
	"Smelt": { "k": "spell", "fuse": { "el": "Fire", "more": 1.0 }, "once": true },
	"Glasshouse": { "k": "spell", "field": { "hot": true }, "fieldW": 1.0 },
	"Burn Line": { "k": "spell", "front": 5.0, "line": { "burn": 4.0, "cinder": 1.0 } },
	# The Long Furrow
	"Seed Drill": { "k": "spell", "seek": { "k": "seed" }, "seekN": 2.0, "seekDisc": 99.0, "once": true },
	"Hedge Laying": { "k": "spell", "hedge": { "hp": 1.0, "thorns": 2.0 } },
	"Rot Down": { "k": "spell", "rot": true, "once": true },
	"Graftwork": { "k": "spell", "fuse": { "el": "Earth", "ripe": 3.0 }, "ripen": true, "once": true },
	"Compost": { "k": "spell", "recall": "building", "recallGrow": 2.0 },
	"Harvest Moon": { "k": "spell", "front": 8.0, "perGrow": 15.0 },
	# machines (neutral, in every pack)
	"Requisition": { "k": "spell", "choose": req_choice(1.0) },
	"Counterweight": { "k": "spell", "all": true, "on": { "drag": 3.0 }, "elOn": 1.0, "reflex": "big" },
	"Pressure Gauge": { "k": "spell", "gauge": 3.0, "once": true },
	"Clockwork Relay": { "k": "spell", "field": { "relay": 0.5 }, "forever": true, "spent": true },
	"Thorn Hedge": { "k": "fort", "sign": "ranged", "grows": true, "wallOn": { "thorns": 2.0 } },
	"Snare Pit": { "k": "fort", "sign": "crowd", "grows": true, "spikes": 600.0, "burstOn": { "thorns": 2.0 }, "burrowX": 3.0 },
	"Bramble Bank": { "k": "fort", "sign": "swift", "grows": true, "bank": true },
	"Tithe Barn": { "k": "fort", "monument": true, "tithe": 1.0, "titheS": 30.0 },
	"Seed Vault": { "k": "fort", "monument": true, "seedVault": 2.0 },
	# ---------------- powerhouses: a deck is built around each ----------------
	"Abyssal Harpoon": { "k": "equip", "bite": 0.01, "on": { "drag": 1.0 }, "blow": { "haul": { "undertow": 2.0 } } },
	"Moonwheel": { "k": "fort", "monument": true, "moonEvery": 12.0, "swellOn": { "undertow": 10.0 / 15.0 }, "blow": { "surge": true } },
	"Grand Muster": { "k": "spell", "all": true, "muster": 100.0, "on": { "stun": 4.0 }, "theme": { "by": "cards", "each": 5.0, "least": 3.0 } },
	"Caldera": { "k": "fort", "caldera": 200.0, "burstEvery": 6.0, "on": { "burn": 1.0 }, "blow": { "gather": 2.0 } },
	"Linchpin": { "k": "fort", "mimic": 0.5, "blow": { "spring": true } },
	"The Warwolf": { "k": "turret", "range": 8.0, "dmg": 200.0, "sps": 0.4, "hit": "bigsplash", "devour": true,
		"theme": { "by": "turrets", "each": 1.0, "least": 3.0 }, "blow": { "boulders": 1.0 } },
	"The Old Barrow": { "k": "fort", "grows": true, "barrow": 200.0, "perGrowth": 0.05, "feed": 1.0, "blow": { "perKill": 0.1 } },
	"Mother Oak": { "k": "fort", "monument": true, "oak": 1.0, "rich": 0.03, "blow": { "growAll": 4.0 } },
	"Crown Gear": { "k": "equip", "mult": 1.5, "crown": 1.0, "blow": { "takes": 2.0 } },
	# ---------------- the cards of the heroes from no realm ----------------
	"Tripwire": { "k": "equip", "twice": 4.0 },
	"Powder Pouch": { "k": "equip", "boom": 1.0 },
	"Blasting Charge": { "k": "spell", "front": 5.0, "dmg": 140.0, "on": { "stun": 2.0 }, "burstNear": true },
	"Long Fuse": { "k": "spell", "front": 5.0, "match": { "dmg": 240.0, "per": 160.0, "at": 3.0 } },
	"Long Echo": { "k": "spell", "echoNext": 1.0 },
	"Bell Rope": { "k": "equip", "ring": true, "on": { "drag": 1.0 } },
	"Passing Bell": { "k": "spell", "all": true, "dmg": 40.0, "perLately": 1.0 },
	"Tuning Fork": { "k": "equip", "latelyRate": 0.15 },
	"Paid in Full": { "k": "spell", "toll": 0.1, "mana": 3.0, "heroHeal": true, "once": true },
	"Livery Coat": { "k": "equip", "standS": 30.0 },
	"Dress Sword": { "k": "equip", "mult": 1.1, "perLost": 0.1 },
	"Last Supper": { "k": "spell", "nearWalls": true, "dmg": 280.0, "shield": 0.1, "on": { "drag": 2.0 } },
	"Mainspring": { "k": "equip", "windS": 5.0, "windX": 3.0 },
	"Loose Screw": { "k": "equip", "mult": 1.75, "jumpS": 30.0 },
	"Stopped Clock": { "k": "spell", "all": true, "on": { "stun": 4.0 } },
	"Master Movement": { "k": "spell", "field": { "topRate": 0.5 }, "forever": true, "spent": true },
	"Buttressed Base": { "k": "equip", "stopN": 3.0, "tough": 0.6 },
	"Falling Masonry": { "k": "spell", "front": 4.0, "dmg": 180.0, "block": 0.5 },
	"Keystone": { "k": "spell", "shield": 0.25, "shieldBlast": { "dmg": 300.0 } },
	"Dressed Stone": { "k": "equip", "mult": 1.3, "perOtherEquip": 0.15 },
	"Loaded Dice": { "k": "equip", "dice": [0.5, 1.0, 1.5, 2.0, 3.0, 4.0] },
	"Knife in the Dark": { "k": "spell", "toughest": true, "dmg": 260.0, "killBack": true },
	"Contraband": { "k": "spell", "mana": 3.0, "draw": 1.0, "spent": true },
	"Cutpurse": { "k": "equip", "killMana": 1.0 },
	"Tonic of Three": { "k": "spell", "front": 6.0, "dmg": 90.0, "on": { "soak": 1.0, "burn": 1.0, "thorns": 1.0 } },
	"Leaky Flask": { "k": "equip", "anyOn": 1.0 },
	"Fever Dose": { "k": "spell", "toughest": true, "on": { "burn": 1.0 }, "onFirst": true, "fever": true },
	"Mortar and Pestle": { "k": "equip", "perStatus": 0.25 },
	"Talon": { "k": "equip", "firstX": 3.0 },
	"Steel Feathers": { "k": "equip", "refire": true },
	"Murmuration": { "k": "spell", "rain": { "dps": 45.0, "s": 12.0, "front": 8.0, "roams": true } },
	"Killing Stoop": { "k": "spell", "toughest": true, "dmg": 500.0 },
	"Marching Song": { "k": "spell", "field": { "turretRate": 0.1, "ratePerBig": 0.05 }, "forever": true, "spent": true },
	"Drumstick": { "k": "equip", "perNear": 0.1 },
	"Snare Strings": { "k": "equip", "volleyS": 6.0 },
	"Long Roll": { "k": "spell", "all": true, "on": { "stun": 2.0 }, "horn": 20.0 },
	# ---------------- Coldharrow (ice) ----------------
	"Snow Mortar": { "k": "turret", "range": 5.0, "dmg": 30.0, "sps": 0.75, "hit": "splash", "on": { "chill": 1.0 }, "vsStuck": 2.0 },
	"Pick Thrower": { "k": "turret", "range": 4.0, "dmg": 10.0, "sps": 4.0, "hit": "single", "affRate": 0.04 },
	"Assay Tower": { "k": "turret", "range": 4.0, "dmg": 24.0, "sps": 1.5, "hit": "single", "delveAll": 5.0 },
	"Winding Engine": { "k": "turret", "range": 4.0, "dmg": 26.0, "sps": 1.0, "hit": "single", "winch": { "every": 12.0, "n": 2.0 }, "winchOn": { "undertow": 1.0 } },
	"Frost Lance": { "k": "turret", "range": 5.0, "dmg": 60.0, "sps": 0.8, "hit": "single", "vsFrozen": 2.0, "iceAim": true, "lens": true },
	"Blast Crew": { "k": "turret", "range": 5.0, "dmg": 68.0, "sps": 0.6, "hit": "splash", "perHit": 0.25 },
	"Motherlode": { "k": "turret", "range": 6.0, "dmg": 120.0, "sps": 0.8, "hit": "pierce", "pierce": 3.0, "lode": 0.02,
		"theme": { "by": "spent", "each": 10.0, "least": 3.0 }, "blow": { "volley": 3.0 } },
	"Donkey Engine": { "k": "turret", "range": 3.0, "dmg": 20.0, "sps": 1.5, "hit": "single", "tollEvery": 3.0 },
	"Pressure Valve": { "k": "equip", "rate": 1.0, "valve": 1.0, "valveS": 5.0 },
	"Ice Lens": { "k": "equip", "on": { "chill": 1.0 }, "lens": true },
	"Miner's Lamp": { "k": "equip", "reach": 2.0, "crowdAim": true },
	"Snowball": { "k": "spell", "toughest": true, "dmg": 220.0, "on": { "chill": 2.0 }, "delve": [{ "n": 5.0, "ice": 3.0 }] },
	"Rockfall": { "k": "spell", "front": 7.0, "dmg": 200.0, "delve": [{ "n": 5.0, "dmgX": 3.0 }] },
	"Snow Blind": { "k": "spell", "all": true, "on": { "chill": 1.0 }, "delve": [{ "n": 5.0, "on": { "chill": 3.0 } }] },
	"Avalanche": { "k": "spell", "nearest": 8.0, "dmg": 90.0, "perOther": 45.0 },
	"Payday": { "k": "spell", "draw": 1.0, "once": true, "mark": true, "delve": [{ "n": 5.0, "draw": 3.0 }] },
	"Long Winter": { "k": "spell", "field": { "midIce": 10.0 } },
	"White Silence": { "k": "spell", "all": true, "ice": 8.0, "delve": [{ "n": 10.0, "ice": 14.0 }] },
	"Hazard Pay": { "k": "spell", "hazard": 3.0, "once": true, "mark": true },
	"Ice Sheet": { "k": "fort", "zone": { "on": { "chill": 2.0 }, "dps": 60.0 }, "cairn": 1.0 },
	"Powder Store": { "k": "fort", "zone": { "on": { "chill": 2.0 } }, "powder": 2000.0 },
	"Twin Pump": { "k": "fort", "spikes": 900.0, "pump": 2.0 },
	"Open Shaft": { "k": "fort", "shaft": 2600.0, "shaftEvery": 10.0, "fallHp": 0.5, "blow": { "fall": true } },
	"Ice House": { "k": "fort", "monument": true, "otherAff": 1.0 },
	"Strongroom": { "k": "fort", "monument": true, "strong": 0.03, "blow": { "gainAff": 10.0 } },
	"Company Store": { "k": "fort", "monument": true, "store": 2.0 },
	# fusion (Fusion): what two cards become
	"Fusion": { "k": "spell", "fuse": { "el": "any" }, "once": true },
	"Still Water": { "k": "spell", "draw": 3.0, "free": 3.0, "once": true, "mark": true },
	"Riverheart": { "k": "equip", "rate": 2.0, "on": { "soak": 2.0 } },
	"Cross Current": { "k": "spell", "nearest": 8.0, "dmg": 400.0, "on": { "drag": 3.0 } },
	"Confluence": { "k": "turret", "range": 4.0, "dmg": 39.0, "sps": 2.0, "hit": "pierce", "pierce": 3.0, "on": { "soak": 2.0 } },
	"The Undertide": { "k": "fort", "spikes": 2800.0, "burstOn": { "undertow": 4.0 / 3.0 } },
	"High Tide Shrine": { "k": "fort", "monument": true, "allRate": 1.0, "evoFree": 1.0, "evoEvery": 2.0 },
	"The Drowned King": { "k": "turret", "range": 6.0, "dmg": 222.0, "sps": 1.0, "hit": "pierce", "pierce": 99.0, "tide": 10.0,
		"blow": { "on": { "undertow": 1.0 } } },
	"First Spark": { "k": "spell", "mana": 6.0, "stoke": true, "once": true, "mark": true },
	"Coalheart": { "k": "equip", "mult": 2.0, "on": { "burn": 3.0 } },
	"Flashover": { "k": "spell", "nearest": 8.0, "dmg": 400.0, "on": { "burn": 4.0 } },
	"Twinfire Tower": { "k": "turret", "range": 4.0, "dmg": 67.0, "sps": 1.0, "hit": "splash", "on": { "burn": 2.0 } },
	"The Crucible": { "k": "fort", "zone": { "on": { "burn": 3.0 }, "dps": 600.0 } },
	"The Undying Forge": { "k": "fort", "monument": true, "allDmg": 1.2, "evoMana": 3.0, "evoEvery": 2.0 },
	"The Second Sun": { "k": "turret", "range": 6.0, "dmg": 222.0, "sps": 1.0, "hit": "splash", "heat": true, "noOverheat": true,
		"blow": { "on": { "burn": 3.0 } } },
	"First Green": { "k": "spell", "choose": green_choice(4.0, 0.2), "once": true, "mark": true },
	"Heartwood": { "k": "equip", "giveGrow": true, "growNow": 8.0, "on": { "thorns": 2.0 } },
	"Briar Burst": { "k": "spell", "nearest": 8.0, "dmg": 400.0, "on": { "thorns": 3.0 } },
	"Twin Oak": { "k": "turret", "range": 4.0, "dmg": 45.0, "sps": 1.5, "hit": "single", "grows": true, "on": { "thorns": 2.0 } },
	"The Deep Thicket": { "k": "fort", "grows": true, "zone": { "on": { "thorns": 3.0 }, "dps": 400.0 } },
	"The Elder Grove": { "k": "fort", "monument": true, "allDmg": 1.0, "evoDraw": 2.0, "evoEvery": 2.0 },
	"The World Root": { "k": "turret", "range": 5.0, "dmg": 178.0, "sps": 1.0, "hit": "single", "grows": true, "share": 1.0, "blow": { "growNow": 4.0 } },
	# one-time cards (gifts.gd)
	"Hold the Line": { "k": "spell", "safeS": 30.0, "spent": true },
	"Dead Stop": { "k": "spell", "all": true, "on": { "stun": 16.0 }, "spent": true },
	"Turn the Tide": { "k": "spell", "all": true, "on": { "undertow": 3.0 }, "spent": true },
	"The Deep Spring": { "k": "spell", "fill": true, "free": 3.0, "spent": true },
	"Finest Hour": { "k": "spell", "rallyS": 20.0, "spent": true },
	"Master's Touch": { "k": "spell", "raise": 5.0, "spent": true },
	"New Dawn": { "k": "spell", "dawn": 8.0, "heroHeal": true, "spent": true },
	"Day of Reckoning": { "k": "spell", "all": true, "reckon": 0.5, "reckonBoss": 0.15, "spent": true },
}

## What rank 2 changes, and rank 3 on top of that. A null takes the word away.
static var RANK_FX := {
	"Tide Bell": [{ "bellEvery": 3.0, "bellBonus": 0.35 }, { "bellOn": { "soak": 1.0 }, "bellAll": true }],
	"Water Cannon": [{ "dmg": 24.0 }, { "nth": { "every": 3.0, "hit": "bigsplash", "on": { "drag": 2.0 } } }],
	"Lock Keeper": [{ "hpMult": 2.5, "dmg": 29.0 }, { "dearLess": 2.0 }],
	"Reef Turret": [{ "hpMult": 3.0, "perAff": 3.0 }, { "range": 4.0 }],
	"Leviathan Ballista": [{ "range": 8.0, "on": { "soak": 1.0, "drag": 2.0 } }, {}],
	"The Great Fountain": [{ "perAff": 14.0 }, { "fountainOn": { "undertow": 1.0 } }],
	"Archer Loft": [{ "range": 5.0, "dmg": 13.0 }, { "kin": 0.4 }],
	"Trebuchet": [{ "range": 8.0, "dmg": 100.0 }, {}],
	# Vulkrave turrets
	"Brazier Tower": [{ "dmg": 14.0 }, { "spread": 4.0 }],
	"Furnace Mortar": [{ "dmg": 90.0, "hit": "bigsplash" }, { "on": { "burn": 2.0 } }],
	"Sunspire": [{ "range": 6.0 }, { "dmg": 27.0 }],
	"Bellows": [{ "onPlayMana": 3.0 }, {}],
	"Pyre Engine": [{ "hpMult": 3.0, "perBurn": 14.0 }, { "perBurn": 18.0 }],
	"Sun Colossus": [{ "flare": 900.0 }, { "dmg": 150.0 }],
	"Glass Obelisk": [{ "allIn": 64.0 }, { "range": 7.0 }],
	"Arbalest Nest": [{ "multi": 4.0 }, { "range": 5.0 }],
	"Tidal Volley": [{ "front": 8.0 }, { "drawIfHits": 5.0 }],
	"Undertow": [{ "front": 10.0 }, { "on": { "undertow": 1.0, "soak": 1.0 } }],
	"Rising Tide": [{ "on": { "soak": 2.0 } }, { "discMost": 3.0 }],
	"Riptide": [{ "dmg": 90.0 }, { "vsSoaked": 4.0 }],
	"Drowning Pull": [{ "perStack": { "st": "drag", "dmg": 95.0 } }, { "on": { "undertow": 1.0 } }],
	"Tide Pool": [{ "draw": 3.0 }, {}],
	"Breaker": [{ "perAff": 35.0 }, { "leaveAff": 5.0 }],
	"Monsoon": [{ "rain": { "dps": 25.0, "s": 6.0, "perMana": true, "soak": true } }, { "swellOnPlay": true }],
	"Rain of Arrows": [{ "rain": { "dps": 38.0, "s": 10.0, "front": 8.0 } }, { "rain": { "dps": 38.0, "s": 14.0, "front": 8.0 } }],
	"Mason's Repair": [{ "repair": 0.25 }, { "heroHeal": true }],
	"Scout's Report": [{ "draw": 3.0 }, { "drawDisc": 1.0 }],
	"Quartermaster": [{ "copyN": 3.0 }, {}],
	"War Horn": [{ "horn": 20.0 }, { "hornRate": 2.5 }],
	"Tide Lens": [{ "on": { "soak": 2.0 } }, { "leap": 1.0 }],
	"Harpoon Rig": [{ "pierce": 8.0 }, { "undertowFirst": 2.0 }],
	"Iron Sights": [{ "critEvery": 4.0 }, { "critMult": 6.0 }],
	"Moat": [{ "moatAt": 40.0 }, { "moatUndertow": true }],
	"Floodgate": [{ "rp": 1.5 }, { "floodDisc": 2.0 }],
	"Cistern": [{ "cisternMana": 3.0 }, { "cisternDraw": true }],
	"Drowned Bastion": [{ "affLeast": 6.0 }, {}],
	"Stone Wall": [{ "quarry": 0.04 }, { "regen": 0.01 }],
	"Spike Pit": [{ "rp": 1.5 }, { "killGrow": 0.02 }],
	"Watch Fire": [{ "watchPct": 3.0 }, { "watchReach": 50.0 }],
	"Mana Well": [{ "wellEvery": 12.0 }, { "wellEvery": 10.0 }],
	"Royal Banner": [{ "banner": 0.45 }, { "bannerEquips": true }],
	# Vulkrave equips, spells and Traps
	"Ember Coil": [{ "on": { "burn": 2.0 } }, { "vsBurn": 0.15 }],
	"Heat Sink": [{ "mult": 1.2 }, { "heatStart": true }],
	"Sun Crystal": [{ "mult": 1.75, "stokedMult": 3.25 }, {}],
	"Firebolt": [{ "dmg": 250.0 }, {}],
	"Fan the Flames": [{}, { "stokeN": 2.0 }],
	"Kindling": [{ "mana": 3.0 }, { "mana": 4.0 }],
	"Steam Vent": [{ "front": 9.0 }, { "on": { "soak": 2.0, "burn": 2.0 } }],
	"Scorching Sun": [{ "perStack": { "st": "burn", "dmg": 60.0 } }, { "arrive": { "on": { "burn": 2.0 }, "s": 15.0 } }],
	"Wildfire": [{ "on": { "cinder": 1.0, "burn": 2.0 } }, { "burningOnly": null }],
	"Inferno": [{ "allIn": 120.0 }, { "leaveMana": 2.0 }],
	"Phoenix Rite": [{ "repair": 0.45, "dmg": 300.0 }, {}],
	"Tinker's Bench": [{ "draw": 2.0 }, {}],
	"Fire Trench": [{ "rp": 1.5 }, { "plusOn": { "scorch": 1.0 } }],
	"Cinder Trap": [{ "trapBurn": 2.0 }, { "plusOn": { "cinder": 1.0 } }],
	"Ember Vault": [{}, { "vault": 2.0 }],
	"Sun Altar": [{}, { "stokeX": 3.5 }],
	"Harpoon Pit": [{ "rp": 1.5 }, { "spikesBoss": 2.0 }],
	# Thornmarch
	"Bramble Post": [{ "aimGrow": 4.0 }, { "on": { "thorns": 2.0 } }],
	"Stone Sling": [{ "range": 6.0 }, { "on": { "seeded": 1.0 } }],
	"Thistle Seed": [{ "sow": { "into": "Thistle Spitter", "n": 1.0, "pow": 1.2 } }, { "sow": { "into": "Thistle Spitter", "n": 0.0, "pow": 1.2 } }],
	"Oak Seed": [{ "sow": { "into": "Warden Oak", "n": 4.0 } }, { "sow": { "into": "Warden Oak", "n": 4.0, "lvl": 2.0 } }],
	"Scythe Wheel": [{ "range": 3.0 }, { "vsThorned": 1.0 }],
	"Elder Hedge": [{ "hitGrow": 4.0 }, { "repairPerGrow": 0.02 }],
	"Rootwork Mortar": [{ "patch": 2.0, "blow": { "patch": 2.0 } }, {}],
	"Windmill Battery": [{ "drawS": 20.0 }, { "dmg": 18.0 }],
	"Thorn Shot": [{ "on": { "thorns": 2.0, "seeded": 1.0 } }, { "vsThorned": 0.25 }],
	"Graft": [{ "graftGrow": 3.0 }, {}],
	"Gearwork Loader": [{ "rateGrow": 0.05 }, {}],
	"Scatter Seed": [{ "sowPatch": 3.0 }, { "on": { "thorns": 2.0 } }],
	"Cut and Lay": [{ "perStack": { "st": "thorns", "dmg": 85.0 } }, { "on": { "thorns": 4.0 } }],
	"Landslide": [{ "dmg": 160.0 }, { "unburrow": true }],
	"Briar Torch": [{ "on": { "burn": 2.0, "thorns": 1.0 } }, { "front": null, "all": true }],
	"Overgrowth": [{ "growAll": 4.0 }, {}],
	"Patience": [{ "ripenHand": 2.0 }, { "draw": 1.0 }],
	"Ripe Reckoning": [{ "perRip": 45.0 }, { "keepRip": 0.5 }],
	"Fallow Field": [{ "shiftMore": 1.0 }, {}],
	"Thorn Hedge": [{ "thornX": 1.5 }, { "seedCross": true }],
	"Snare Pit": [{ "rp": 1.5 }, { "rp": 2.0 }],
	"Bramble Bank": [{ "rp": 1.3 }, { "rp": 1.6 }],
	"Tithe Barn": [{ "tithe": 2.0 }, { "tithe": 3.0 }],
	"Seed Vault": [{ "seedVault": 1.0 }, {}],
	# spells
	"Backwash": [{ "recallDisc": 2.0 }, { "recallN": 3.0 }],
	"Pearl Diver": [{ "dig": 5.0 }, {}],
	"Spring Tide": [{ "next": { "on": { "soak": 2.0, "drag": 3.0 }, "waves": 3.0 } }, { "next": { "on": { "soak": 2.0, "drag": 3.0 }, "waves": 4.0 } }],
	"Breakwater": [{ "shield": 0.25 }, { "on": { "drag": 3.0, "undertow": 1.0, "soak": 2.0 } }],
	"Sluice Order": [{ "reburst": 3.0 }, {}],
	"Water Fusion": [{ "fuse": { "el": "Water", "less": 2.0 } }, { "fuse": { "el": "Water", "less": 2.0, "draw": 1.0 } }],
	"High Water": [{ "field": { "soakMana": 3.0 } }, {}],
	"Ember Count": [{ "perCast": 11.0 }, { "on": { "burn": 2.0 } }],
	"Drought": [{ "field": { "burnStays": true, "vsBurning": 0.4 } }, { "fieldW": 4.0 }],
	"Rekindle": [{ "recallPow": 2.0 }, {}],
	"Smelt": [{ "fuse": { "el": "Fire", "more": 2.0 } }, { "fuse": { "el": "Fire", "more": 2.0, "draw": 1.0 } }],
	"Glasshouse": [{ "field": { "hot": true, "hotOn": { "burn": 1.0 } } }, { "fieldW": 2.0 }],
	"Burn Line": [{ "line": { "burn": 5.0, "cinder": 1.0 } }, {}],
	"Seed Drill": [{ "seekRip": 2.0 }, { "draw": 1.0 }],
	"Hedge Laying": [{ "hedge": { "hp": 1.5, "thorns": 2.0 } }, { "hedge": { "hp": 1.5, "thorns": 3.0 } }],
	"Rot Down": [{}, { "draw": 1.0 }],
	"Graftwork": [{ "fuse": { "el": "Earth", "ripe": 3.0, "grown": 1.0 } }, { "fuse": { "el": "Earth", "ripe": 3.0, "grown": 2.0 } }],
	"Compost": [{ "recallGrow": 3.0 }, {}],
	"Harvest Moon": [{ "perGrow": 20.0 }, {}],
	"Requisition": [{}, { "choose": req_choice(2.0) }],
	"Counterweight": [{ "on": { "drag": 4.0 } }, { "elOn": 2.0 }],
	"Pressure Gauge": [{ "gauge": 4.0 }, {}],
	"Clockwork Relay": [{ "field": { "relay": 0.75 } }, {}],
	# powerhouses
	"Abyssal Harpoon": [{ "bite": 0.015 }, { "bite": 0.02 }],
	"Moonwheel": [{}, { "swellOn": { "undertow": 1.0 } }],
	"Grand Muster": [{ "muster": 135.0 }, { "on": { "stun": 6.0 } }],
	"Caldera": [{ "caldera": 300.0 }, { "burstOn": { "burn": 4.0 } }],
	"Linchpin": [{ "mimic": 0.65 }, { "mimic": 0.8 }],
	"The Warwolf": [{ "dmg": 260.0 }, { "blow": { "boulders": 2.0 } }],
	"The Old Barrow": [{ "barrow": 300.0 }, { "feed": 2.0 }],
	"Mother Oak": [{}, { "oak": 2.0 }],
	"Crown Gear": [{ "crownTraps": true }, {}],
	# the cards of the heroes from no realm
	"Tripwire": [{ "mult": 1.2 }, { "undertowFirst": true }],
	"Powder Pouch": [{ "mult": 1.2 }, { "boom": 2.0 }],
	"Blasting Charge": [{ "dmg": 196.0 }, { "front": 8.0 }],
	"Long Fuse": [{ "match": { "dmg": 330.0, "per": 160.0, "at": 3.0 } }, { "match": { "dmg": 330.0, "per": 240.0, "at": 3.0 } }],
	"Long Echo": [{}, { "echoNext": 2.0 }],
	"Bell Rope": [{ "rate": 1.15 }, { "on": { "drag": 2.0 } }],
	"Passing Bell": [{ "dmg": 64.0 }, { "on": { "drag": 2.0 } }],
	"Tuning Fork": [{ "latelyRate": 0.25 }, { "mult": 1.2 }],
	"Paid in Full": [{ "mana": 4.0 }, { "toll": 0.06 }],
	"Livery Coat": [{ "standS": 20.0 }, { "mult": 1.2 }],
	"Dress Sword": [{ "perLost": 0.15 }, { "mult": 1.3 }],
	"Last Supper": [{ "dmg": 406.0 }, { "on": { "drag": 2.0, "undertow": 1.0 } }],
	"Mainspring": [{ "windS": 7.0 }, { "windX": 4.0 }],
	"Loose Screw": [{ "mult": 2.0 }, { "mult": 2.3 }],
	"Stopped Clock": [{ "on": { "stun": 6.0 } }, { "dmg": 90.0 }],
	"Master Movement": [{ "field": { "topRate": 0.75 } }, {}],
	"Buttressed Base": [{ "stopN": 5.0 }, { "tough": 0.75 }],
	"Falling Masonry": [{ "dmg": 252.0 }, { "block": 1.0 }],
	"Keystone": [{ "shield": 0.35 }, { "shieldBlast": { "dmg": 600.0 } }],
	"Dressed Stone": [{ "mult": 1.45 }, { "perOtherEquip": 0.25 }],
	"Loaded Dice": [{ "mult": 1.2 }, { "dice": [1.0, 1.0, 2.0, 2.0, 3.0, 5.0] }],
	"Knife in the Dark": [{ "dmg": 377.0 }, { "twoToughest": true }],
	"Contraband": [{ "mana": 4.0 }, { "draw": 2.0 }],
	"Cutpurse": [{ "killMana": 2.0 }, { "mult": 1.2 }],
	"Tonic of Three": [{ "dmg": 144.0 }, { "on": { "soak": 2.0, "burn": 2.0, "thorns": 2.0 } }],
	"Leaky Flask": [{ "anyOn": 2.0 }, { "anyOn": 3.0 }],
	"Fever Dose": [{ "on": { "burn": 3.0 } }, {}],
	"Mortar and Pestle": [{ "perStatus": 0.35 }, { "perStatus": 0.45 }],
	"Talon": [{ "firstX": 4.0 }, { "mult": 1.2 }],
	"Steel Feathers": [{ "mult": 1.2 }, { "mult": 1.4 }],
	"Murmuration": [{ "rain": { "dps": 60.0, "s": 12.0, "front": 8.0, "roams": true } }, { "rain": { "dps": 60.0, "s": 18.0, "front": 8.0, "roams": true } }],
	"Killing Stoop": [{ "dmg": 725.0 }, { "twoToughest": true }],
	"Marching Song": [{ "field": { "turretRate": 0.1, "ratePerBig": 0.08 } }, {}],
	"Drumstick": [{ "perNear": 0.15 }, { "mult": 1.2 }],
	"Snare Strings": [{ "volleyS": 5.0 }, { "volleyS": 4.0 }],
	"Long Roll": [{ "horn": 30.0 }, { "on": { "stun": 4.0 } }],
	# Coldharrow
	"Snow Mortar": [{ "splashX": 1.3 }, { "dmg": 45.0 }],
	"Pick Thrower": [{ "dmg": 12.5 }, { "affRate": 0.06 }],
	"Assay Tower": [{ "delveAll": 4.0 }, { "delveAll": 3.0 }],
	"Winding Engine": [{ "winch": { "every": 9.0, "n": 2.0 } }, { "winchOn": { "undertow": 2.0 } }],
	"Frost Lance": [{ "range": 6.0 }, { "vsFrozen": 3.0 }],
	"Blast Crew": [{ "perHit": 0.35 }, { "splashX": 1.3 }],
	"Motherlode": [{ "pierce": 5.0 }, { "lode": 0.03 }],
	"Donkey Engine": [{ "tollEvery": 2.0 }, { "dmg": 30.0 }],
	"Pressure Valve": [{ "valveS": 8.0 }, { "valve": 2.0 }],
	"Ice Lens": [{ "on": { "chill": 2.0 } }, {}],
	"Miner's Lamp": [{ "mult": 1.15 }, { "reach": 3.0 }],
	"Snowball": [{ "dmg": 330.0 }, { "delve": [{ "n": 4.0, "ice": 3.0 }] }],
	"Rockfall": [{ "dmg": 280.0 }, { "delve": [{ "n": 4.0, "dmgX": 3.0 }] }],
	"Snow Blind": [{ "dmg": 40.0 }, { "delve": [{ "n": 4.0, "on": { "chill": 3.0 } }] }],
	"Avalanche": [{ "dmg": 126.0, "perOther": 63.0 }, { "on": { "chill": 2.0 } }],
	"Payday": [{}, { "delve": [{ "n": 4.0, "draw": 3.0 }] }],
	"Long Winter": [{ "fieldW": 4.0 }, { "field": { "midIce": 7.0 } }],
	"White Silence": [{ "ice": 10.0, "delve": [{ "n": 10.0, "ice": 16.0 }] }, { "delve": [{ "n": 5.0, "ice": 16.0 }] }],
	"Hazard Pay": [{ "hazard": 4.0 }, {}],
	"Ice Sheet": [{ "zone": { "on": { "chill": 3.0 }, "dps": 60.0 } }, { "cairn": 2.0 }],
	"Powder Store": [{ "powder": 3000.0 }, { "zone": { "on": { "chill": 3.0 } } }],
	"Twin Pump": [{ "spikes": 1350.0 }, { "burstEvery": 3.0 }],
	"Open Shaft": [{ "shaftEvery": 8.0 }, { "shaftEvery": 6.0 }],
	"Ice House": [{ "otherAff": 2.0 }, {}],
	"Strongroom": [{ "strong": 0.04 }, {}],
	"Company Store": [{}, { "store": 1.5 }],
	"Fusion": [{ "fuse": { "el": "any", "draw": 1.0 } }, { "fuse": { "el": "any", "draw": 2.0 } }],
}

## The cost at rank 2 and 3, where the rank changes it.
static var RANK_COST := {
	"Leviathan Ballista": [null, 2.0],
	"Trebuchet": [null, 3.0],
	"Tide Pool": [null, 1.0],
	"Drowned Bastion": [null, 4.0],
	"Bellows": [null, 2.0],
	"Rootwork Mortar": [null, 4.0],
	"Graft": [null, 1.0],
	"Gearwork Loader": [null, 1.0],
	"Overgrowth": [null, 2.0],
	"Fallow Field": [null, 1.0],
	"Seed Vault": [null, 2.0],
	"Pearl Diver": [null, 0.0],
	"Sluice Order": [null, 0.0],
	"High Water": [null, 2.0],
	"Rekindle": [null, 0.0],
	"Burn Line": [null, 2.0],
	"Rot Down": [0.0, 0.0],
	"Compost": [null, 0.0],
	"Harvest Moon": [null, 2.0],
	"Requisition": [0.0, 0.0],
	"Pressure Gauge": [null, 0.0],
	"Sun Crystal": [null, 2.0],
	"Fan the Flames": [0.0, 0.0],
	"Tinker's Bench": [null, 0.0],
	"Ember Vault": [2.0, 2.0],
	"Company Store": [3.0, 3.0],
	"Sun Altar": [4.0, 4.0],
	"Moonwheel": [4.0, 4.0],
	"Mother Oak": [4.0, 4.0],
	"Crown Gear": [null, 3.0],
	"Strongroom": [null, 4.0],
	"Long Echo": [0.0],
	"Payday": [0.0, 0.0],
	"Hazard Pay": [null, 0.0],
	"Quartermaster": [null, 1.0],
	"Clockwork Relay": [null, 1.0],
	"Firebolt": [null, 0.0],
	"Phoenix Rite": [null, 2.0],
	"Ice Lens": [null, 2.0],
	"Ice House": [null, 2.0],
	"Master Movement": [null, 1.0],
	"Fever Dose": [null, 0.0],
	"Marching Song": [null, 1.0],
}

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	CARDS = J.data("cards.json").filter(func(c): return REALMS.has(c.collection) or c.get("hero"))
	for c in CARDS: CARD[c.name] = c
	for c in CARDS:
		if c.get("starter") and c.collection == "vaelbrine": for i in STARTER_COPIES.get(c.name, 2.0): STARTER_DECK.append(c.name)
	for name in FX:
		var more: Array = RANK_FX.get(name, [{}, {}])
		var second := J.lay([FX[name], more[0]])
		RANKED[name] = [FX[name], second, J.lay([second, more[1]])]


static func green_choice(cards: float, up: float) -> Array:
	return [
		{ "label": "Draw %s" % J.s(cards), "draw": cards },
		{ "label": "All your turrets deal +%d%% damage for the rest of the siege" % roundi(up * 100.0), "green": up }]


static func req_choice(seek_disc: float) -> Array:
	return [
		{ "label": "Take a turret from your deck", "seek": { "k": "turret" }, "seekDisc": seek_disc },
		{ "label": "Take a Trap from your deck", "seek": { "k": "fort" }, "seekDisc": seek_disc },
		{ "label": "Take a spell from your deck", "seek": { "k": "spell" }, "seekDisc": seek_disc }]


## The cards of the first n realms (packs, the offer and the deck only show realms you've reached).
static func cards_in(realms: float) -> Array:
	return CARDS.filter(func(c): return not c.get("token") and not c.get("hero") and REALMS.find(c.collection) < realms)


## The cards that come with a hero who is bought.
static func of_hero(id: String) -> Array:
	return CARDS.filter(func(c): return c.get("hero") == id)


## Does a card count as this element?
static func has_el(name: String, el: String) -> bool:
	return CARD.get(name, {}).get("element") == el


## What a card looks and sounds like. Coldharrow's cards are Water, but of ice.
static func look(name: String) -> String:
	var c = CARD.get(name, {})
	return "Frost" if c.get("collection") == "coldharrow" and c.get("element") == "Water" else element_of(name)


static func is_water(name: String) -> bool:
	return has_el(name, "Water")


static func element_of(name: String) -> String:
	return CARD.get(name, {}).get("element", "Neutral")


## A damage spell: it hits for damage itself, over time (rain) or per Affinity (what Standing Orders holds back).
static func deals_damage(fx: Dictionary) -> bool:
	return fx.get("k") == "spell" and (fx.get("dmg") or fx.get("rain") or fx.get("perAff") or fx.get("muster"))


## How many enemies an area spell hits at most.
static func area_n(fx: Dictionary) -> float:
	return fx.get("front", fx.get("nearest", fx.get("rain", {}).get("front", 0.0)))


## Does this Trap go off (instead of working on whoever stands on it)?
static func bursts(fx: Dictionary) -> bool:
	return fx.get("floodgate") or fx.get("cinderTrap") or fx.get("spikes") or fx.get("caldera")


# ---------------- ranks ----------------
## A card's behaviour at a rank (1 to 3).
static func ranked_fx(name: String, rank := 1.0) -> Variant:
	var ranks = Fire.cards.get(name, RANKED.get(name))
	return ranks[clampf(rank, 1.0, 3.0) - 1.0] if ranks else FX.get(name)


## A card's printed cost at a rank.
static func ranked_cost(name: String, rank := 1.0) -> Variant:
	var base = CARD.get(name, {}).get("cost")
	if base == null or base is String:
		return base
	var out = base
	for cost in RANK_COST.get(name, []).slice(0, maxi(0, int(rank) - 1)):
		if cost != null: out = cost
	return out
