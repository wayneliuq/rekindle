class_name Cards
# Card behaviour for the prototype: the text lives in ../data/cards.json, the numbers the battle
# needs live here, one row per card. Collection 1 (Vaelbrine), 2 (Vulkrave) 3 (Thornmarch: The Long Furrow)
# and 4 (Coldharrow: Deep Seam).

static var FX: Dictionary
## Seeds' turrets (tokens): what each costs for its health.
static var SPROUT_COST: Dictionary
## Realms in order; a card's collection is the realm it comes with.
static var REALMS: Array
static var CARDS: Array
static var CARD: Dictionary
## Card lore lines stay in the data and the design gallery but are hidden in the game until they have been edited.
static var CARD_LORE_IN_GAME: bool
## The starter deck (30 cards, Appendix A ★): 17 commons, two copies each, except: three of Spray Tower, Water Cannon
##  and Tide Lens; one of Lock Keeper, Floodgate, Stone Wall, Iron Sights, Tidewash, Undertow and Rain of Arrows.
##  That makes 9 turrets, 4 forts, 4 equips, 13 spells, with two setup + payoff pairs (Soak → Riptide, Drag → Drowning Pull).
static var STARTER_COPIES: Dictionary
static var STARTER_DECK: Array
## Every Vaelbrine card, up to the 30-card limit: for the sandbox mode.
static var ALL_DECK: Array
## The element whose cards build Affinity (Neutral never does).
static var AFF_ELEMENTS: Array
static var RANK_FX: Dictionary
static var RANK_COST: Dictionary
## Every card at ranks 1 to 3 (sim/fusion.ts adds fused cards).
static var RANKED: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	FX = {
		"Spray Tower": { "k": "turret", "range": 2.0, "dmg": 8.0, "sps": 4.0, "hit": "single", "on": { "soak": 1.0 } },
		"Tide Bell": { "k": "turret", "range": 2.0, "dmg": 14.0, "sps": 1.0, "hit": "single", "bell": true },
		"Water Cannon": { "k": "turret", "range": 6.0, "dmg": 16.0, "sps": 1.5, "hit": "splash", "on": { "soak": 1.0 } },
		"Lock Keeper": { "k": "turret", "range": 3.0, "dmg": 19.0, "sps": 1.0, "hit": "single", "onPlay": "discountMax" },
		"Reef Turret": { "k": "turret", "range": 2.0, "dmg": 15.0, "sps": 1.0, "hit": "single", "perAff": 2.0 },
		"Leviathan Ballista": { "k": "turret", "range": 6.0, "dmg": 24.0, "sps": 0.5, "hit": "pierce", "pierce": 99.0, "on": { "soak": 1.0 }, "grow": true },
		"The Great Fountain": { "k": "turret", "range": 3.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "perAff": 4.0, "fountain": true },
		"Archer Loft": { "k": "turret", "range": 4.0, "dmg": 11.0, "sps": 4.0, "hit": "single" },
		"Ballista": { "k": "turret", "range": 5.0, "dmg": 24.0, "sps": 1.0, "hit": "pierce", "pierce": 3.0 },
		"Catapult": { "k": "turret", "range": 4.0, "dmg": 36.0, "sps": 0.75, "hit": "splash" },
		"Trebuchet": { "k": "turret", "range": 6.0, "dmg": 80.0, "sps": 0.5, "hit": "bigsplash" },
		"Tidal Volley": { "k": "spell", "front": 5.0, "dmg": 200.0, "on": { "soak": 1.0 } },
		"Undertow": { "k": "spell", "front": 6.0, "dmg": 80.0, "on": { "undertow": 1.0 } },
		"Ebb": { "k": "spell", "nearest": 3.0, "dmg": 90.0, "on": { "drag": 2.0 }, "discountRand": true },
		"Riptide": { "k": "spell", "front": 5.0, "dmg": 60.0, "vsSoaked": 3.0 },
		"Drowning Pull": { "k": "spell", "front": 6.0, "dmg": 50.0, "perStack": { "st": "drag", "dmg": 70.0 } },
		"Rising Tide": { "k": "spell", "all": true, "dmg": 60.0, "on": { "soak": 1.0 }, "nextDisc": 1.0 },
		"Tidewash": { "k": "spell", "repair": 0.08, "repairPerDrag": 0.02 },
		"Tide Pool": { "k": "spell", "draw": 2.0, "waterDrawDisc": true },
		"Wellspring": { "k": "spell", "copy": "water", "spent": true },
		"Breaker": { "k": "spell", "front": 8.0, "perAff": 25.0, "spendAff": true },
		"Monsoon": { "k": "spell", "rain": { "dps": 35.0, "s": 5.0, "perMana": true, "soak": true, "front": 8.0 } },
		"Rain of Arrows": { "k": "spell", "rain": { "dps": 30.0, "s": 10.0, "front": 8.0 } },
		"Mason's Repair": { "k": "spell", "repair": 0.15 },
		"Scout's Report": { "k": "spell", "draw": 2.0, "discardAfter": 1.0 },
		"Quartermaster": { "k": "spell", "copy": "any", "spent": true },
		"War Horn": { "k": "spell", "horn": 30.0 },
		"Tide Lens": { "k": "equip", "on": { "soak": 1.0 } },
		"Harpoon Rig": { "k": "equip", "pierce": 3.0, "undertowFirst": true },
		"Siphon Valve": { "k": "equip", "rate": 1.1, "discountRand": true },
		"Undercurrent": { "k": "equip", "vsDragged": 0.3 },
		"Iron Sights": { "k": "equip", "crit4": true },
		"Reinforced Mount": { "k": "equip", "rate": 1.2 },
		"Moat": { "k": "fort", "sign": "swift", "arm": 2.0, "last": 9.0, "moat": true, "rp": 1.4 },
		"Floodgate": { "k": "fort", "sign": "crowd", "arm": 1.0, "last": 5.0, "floodgate": true },
		"Cistern": { "k": "fort", "monument": true, "last": 12.0, "cistern": true, "cisternMana": 2.0 },
		"Drowned Bastion": { "k": "fort", "sign": "elite", "arm": 3.0, "last": 14.0, "bastion": true, "bastionPct": 0.08 },
		"Stone Wall": { "k": "fort", "sign": "ranged", "arm": 2.0, "last": 9.0, "wall": 1.0 },
		"Spike Pit": { "k": "fort", "sign": "armour", "arm": 1.0, "last": 5.0, "spikes": 1100.0 },
		"Watch Fire": { "k": "fort", "sign": "swift", "monument": true, "last": 7.0, "watchFire": true },
		"Mana Well": { "k": "fort", "monument": true, "last": 14.0, "manaWell": true, "wellEvery": 5.0 },
		"Royal Banner": { "k": "fort", "monument": true, "last": 14.0, "banner": 0.3 },
		# new Traps: every enemy sign gets two Traps per realm
		"Reef Spikes": { "k": "fort", "sign": "armour", "arm": 1.0, "last": 5.0, "spikes": 700.0, "burstOn": { "soak": 2.0 } },
		"Mantlet": { "k": "fort", "sign": "ranged", "monument": true, "last": 9.0, "mantlet": 0.5 },
		"Harpoon Pit": { "k": "fort", "sign": "elite", "arm": 2.0, "last": 7.0, "spikes": 2600.0, "single": true },
		"Sinking Sand": { "k": "fort", "sign": "crowd", "arm": 1.0, "last": 7.0 },
		# ---------------- collection 2: Vulkrave (fire) ----------------
		# fire turrets: +1 range and +50% damage
		"Brazier Tower": { "k": "turret", "range": 3.0, "dmg": 9.0, "sps": 3.0, "hit": "single", "on": { "burn": 1.0 } },
		"Furnace Mortar": { "k": "turret", "range": 5.0, "dmg": 60.0, "sps": 0.8, "hit": "splash", "on": { "burn": 1.0 } },
		"Sunspire": { "k": "turret", "range": 4.0, "dmg": 18.0, "sps": 4.0, "hit": "single", "heat": true },
		"Bellows": { "k": "turret", "range": 3.0, "dmg": 15.0, "sps": 1.0, "hit": "single", "onPlayMana": 3.0 },
		"Scorchbolt": { "k": "turret", "range": 6.0, "dmg": 56.0, "sps": 0.7, "hit": "pierce", "pierce": 3.0, "on": { "scorch": 1.0 } },
		"Pyre Engine": { "k": "turret", "range": 3.0, "dmg": 30.0, "sps": 1.0, "hit": "single", "perBurn": 12.0 },
		"Sun Colossus": { "k": "turret", "range": 4.0, "dmg": 100.0, "sps": 1.0, "hit": "splash", "on": { "burn": 2.0 }, "heat": true },
		"Glass Obelisk": { "k": "turret", "range": 5.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "allIn": 28.0, "on": { "scorch": 1.0 } },
		"Arbalest Nest": { "k": "turret", "range": 3.0, "dmg": 12.0, "sps": 2.0, "hit": "multi", "multi": 3.0 },
		"Siege Mortar": { "k": "turret", "range": 6.0, "dmg": 100.0, "sps": 0.5, "hit": "bigsplash" },
		"Ember Coil": { "k": "equip", "on": { "burn": 1.0 } },
		"Heat Sink": { "k": "equip", "mult": 1.15, "noOverheat": true },
		"Fused Glass": { "k": "equip", "pierce": 2.0, "on": { "scorch": 1.0 } },
		"Bellows Pipe": { "k": "equip", "heatFast": 2.0 },
		"Sun Crystal": { "k": "equip", "mult": 1.5, "stokedMult": 2.5 },
		"Firebolt": { "k": "spell", "toughest": true, "dmg": 150.0, "on": { "burn": 2.0 } },
		"Fan the Flames": { "k": "spell", "stoke": true },
		"Flame Wave": { "k": "spell", "front": 8.0, "dmg": 130.0, "on": { "burn": 1.0 } },
		"Kindling": { "k": "spell", "mana": 2.0, "spent": true },
		"Heatwave": { "k": "spell", "all": true, "on": { "burn": 2.0 } },
		"Steam Vent": { "k": "spell", "front": 6.0, "on": { "soak": 1.0, "burn": 1.0 } },
		"Scorching Sun": { "k": "spell", "all": true, "on": { "scorch": 2.0 }, "vsBurning": 90.0 },
		"Fuel the Pyre": { "k": "spell", "fuelPyre": true },
		"Wildfire": { "k": "spell", "all": true, "burningOnly": true, "on": { "cinder": 1.0, "burn": 1.0 } },
		"Stoke the Forge": { "k": "spell", "stoke": true, "draw": 1.0, "blazeDraw": true },
		"Inferno": { "k": "spell", "front": 8.0, "allIn": 80.0, "on": { "burn": 1.0 } },
		"Phoenix Rite": { "k": "spell", "repair": 0.3, "nearWalls": true, "dmg": 200.0, "on": { "burn": 2.0 } },
		"Glass Volley": { "k": "spell", "front": 10.0, "dmg": 30.0, "shardKill": true },
		"Tinker's Bench": { "k": "spell", "tinker": true, "draw": 1.0 },
		"Fire Trench": { "k": "fort", "sign": "swift", "arm": 2.0, "last": 9.0, "trench": true },
		"Cinder Trap": { "k": "fort", "sign": "crowd", "arm": 1.0, "last": 5.0, "cinderTrap": true },
		"Signal Pyre": { "k": "fort", "monument": true, "last": 12.0, "signalPyre": true },
		"Ember Vault": { "k": "fort", "monument": true, "last": 14.0, "vault": 1.0 },
		"Sun Altar": { "k": "fort", "monument": true, "last": 14.0, "sunAltar": true },
		"Ember Hearth": { "k": "fort", "monument": true, "last": 12.0, "hearth": true },
		"Quarry Wall": { "k": "fort", "sign": "ranged", "arm": 2.0, "last": 9.0, "quarry": 0.08 },
		"Slag Pit": { "k": "fort", "sign": "armour", "arm": 1.0, "last": 5.0, "spikes": 700.0, "burstOn": { "burn": 3.0 } },
		"Kiln Pit": { "k": "fort", "sign": "elite", "arm": 2.0, "last": 7.0, "spikes": 2600.0, "single": true, "burstOn": { "burn": 4.0 } },
		# ---------------- collection 3: Thornmarch, The Long Furrow (earth, 2026-12-21) ----------------
		# Earth turrets start about 20% weaker than other turrets of their cost, because they Grow (+N.growPer a wave)
		"Bramble Post": { "k": "turret", "range": 3.0, "dmg": 6.0, "sps": 4.0, "hit": "single", "grows": true, "on": { "thorns": 1.0 } },
		"Thornback": { "k": "turret", "range": 2.0, "dmg": 13.0, "sps": 1.0, "hit": "single", "grows": true, "hpMult": 3.0, "taunt": true, "strikeOn": { "thorns": 2.0 } },
		"Stone Sling": { "k": "turret", "range": 5.0, "dmg": 20.0, "sps": 1.0, "hit": "splash", "grows": true, "ripen": true },
		"Bramble Seed": { "k": "turret", "range": 1.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "sow": { "into": "Bramble Post", "n": 2.0 } },
		"Thistle Seed": { "k": "turret", "range": 1.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "sow": { "into": "Thistle Spitter", "n": 1.0 } },
		"Oak Seed": { "k": "turret", "range": 1.0, "dmg": 0.0, "sps": 1.0, "hit": "single", "sow": { "into": "Warden Oak", "n": 5.0 } },
		"Thistle Spitter": { "k": "turret", "range": 4.0, "dmg": 6.0, "sps": 3.0, "hit": "single", "grows": true, "on": { "seeded": 1.0 } },
		"Warden Oak": { "k": "turret", "range": 4.0, "dmg": 40.0, "sps": 1.0, "hit": "splash", "grows": true, "hpMult": 3.0, "strikeOn": { "thorns": 2.0 } },
		"Harrow Engine": { "k": "turret", "range": 5.0, "dmg": 22.0, "sps": 1.0, "hit": "pierce", "pierce": 3.0, "grows": true, "ripen": true, "on": { "drag": 1.0, "thorns": 1.0 } },
		"Scythe Wheel": { "k": "turret", "range": 2.0, "dmg": 12.0, "sps": 2.0, "hit": "multi", "multi": 99.0, "grows": true, "growCrowd": true },
		"Elder Hedge": { "k": "turret", "range": 3.0, "dmg": 16.0, "sps": 1.0, "hit": "single", "hpMult": 4.0, "taunt": true, "hitGrow": 10.0, "strikeOn": { "thorns": 3.0 } },
		"Rootwork Mortar": { "k": "turret", "range": 6.0, "dmg": 34.0, "sps": 0.5, "hit": "bigsplash", "grows": true, "patch": 1.0 },
		"Windmill Battery": { "k": "turret", "range": 4.0, "dmg": 12.0, "sps": 2.0, "hit": "single", "drawEvery": 3.0 },
		"Bark Plating": { "k": "equip", "hpAdd": 0.5, "giveGrow": true, "growFast": true },
		"Thorn Shot": { "k": "equip", "on": { "thorns": 1.0 } },
		"Root Anchor": { "k": "equip", "giveGrow": true, "growNow": 1.0, "anchor": true },
		"Graft": { "k": "equip", "giveGrow": true, "graft": true },
		"Gearwork Loader": { "k": "equip", "rate": 1.1, "giveGrow": true, "growEvery3": true },
		"Thornburst": { "k": "spell", "front": 5.0, "dmg": 60.0, "on": { "thorns": 2.0 }, "ripen": true },
		"Scatter Seed": { "k": "spell", "front": 5.0, "dmg": 40.0, "on": { "seeded": 1.0 } },
		"Cut and Lay": { "k": "spell", "front": 6.0, "dmg": 50.0, "perStack": { "st": "thorns", "dmg": 60.0 }, "ripen": true },
		"Landslide": { "k": "spell", "all": true, "dmg": 120.0, "on": { "drag": 2.0 }, "ripen": true },
		"Mend the Hedge": { "k": "spell", "towerRepair": 0.2, "growAll": 1.0 },
		"Mire Pit": { "k": "spell", "front": 6.0, "on": { "soak": 1.0, "thorns": 1.0 } },
		"Briar Torch": { "k": "spell", "front": 6.0, "on": { "burn": 1.0, "thorns": 1.0 } },
		"Overgrowth": { "k": "spell", "growAll": 2.0, "ripen": true },
		"Patience": { "k": "spell", "ripenHand": 1.0, "spent": true },
		"Ripe Reckoning": { "k": "spell", "front": 8.0, "perRip": 30.0 },
		"Fallow Field": { "k": "spell", "fallow": 2.0 },
		"Flare Rocket": { "k": "spell", "front": 5.0, "dmg": 70.0, "unburrow": true },
		"Farmer's Almanac": { "k": "spell", "draw": 2.0, "spent": true },
		# ---------------- new spells ----------------
		# Rising Tide
		"Squall": { "k": "spell", "field": { "walkOn": { "soak": 1.0 } } },
		"Backwash": { "k": "spell", "front": 5.0, "dmg": 120.0, "on": { "undertow": 1.0 }, "recall": "lastWater" },
		"Pearl Diver": { "k": "spell", "dig": 3.0, "digDisc": 1.0 },
		"Spring Tide": { "k": "spell", "next": { "on": { "soak": 2.0, "drag": 2.0 }, "waves": 1.0 } },
		"Breakwater": { "k": "spell", "nearWalls": true, "shield": 0.15, "on": { "drag": 3.0, "undertow": 1.0 }, "reflex": "walls" },
		"Tidecaller's Choice": { "k": "spell", "choose": tide_choice(80.0) },
		"Sluice Order": { "k": "spell", "armSooner": 1.0, "reburst": true },
		"Water Fusion": { "k": "spell", "fuse": { "el": "Water", "spends": "card", "disc": 1.0 }, "once": true },
		"High Water": { "k": "spell", "field": { "waterReach": 1.0, "waterOn": { "soak": 1.0 }, "soakMana": 1.0 } },
		# Firebreak
		"Slow Match": { "k": "spell", "front": 5.0, "match": { "dmg": 150.0, "per": 100.0, "at": 3.0 } },
		"Ember Count": { "k": "spell", "front": 5.0, "dmg": 60.0, "perCast": 8.0, "on": { "burn": 1.0 } },
		"Stoker's Choice": { "k": "spell", "choose": stoke_choice(60.0) },
		"Drought": { "k": "spell", "field": { "burnStays": true, "vsBurning": 0.25 } },
		"Backdraft": { "k": "spell", "vent": 2.0, "reflex": "heat" },
		"Rekindle": { "k": "spell", "recall": "fire", "recallPow": 1.5, "once": true },
		"Smelt": { "k": "spell", "fuse": { "el": "Fire", "spends": "parts", "pow": 1.5 }, "once": true },
		"Glasshouse": { "k": "spell", "field": { "heat": true, "hotOn": { "burn": 1.0 } } },
		"Burn Line": { "k": "spell", "front": 5.0, "line": { "burn": 3.0, "scorch": 1.0, "cinder": 1.0 } },
		# The Long Furrow
		"Seed Drill": { "k": "spell", "seek": { "k": "seed" }, "seekRip": 1.0, "once": true },
		"Hedge Laying": { "k": "spell", "choose": hedge_choice(1.0, 2.0) },
		"Rot Down": { "k": "spell", "rot": 3.0, "once": true },
		"Long Rain": { "k": "spell", "field": { "growMore": 1.0, "seedSooner": 1.0 } },
		"Scarecrow": { "k": "spell", "field": { "noBurrow": true, "walkOn": { "thorns": 1.0 } } },
		"Root and Branch": { "k": "spell", "reflex": "fall", "revive": { "hp": 0.5, "grow": 0.0 }, "spent": true },
		"Graftwork": { "k": "spell", "fuse": { "el": "Earth", "spends": "fuse", "grown": 0.0 }, "once": true },
		"Compost": { "k": "spell", "recall": "lost", "recallGrow": 1.0, "once": true },
		"Harvest Moon": { "k": "spell", "front": 8.0, "perGrow": 15.0 },
		# machines (neutral, in every pack)
		"Spare Parts": { "k": "spell", "spare": { "draw": 2.0 }, "once": true },
		"Requisition": { "k": "spell", "choose": req_choice(0.0) },
		"Counterweight": { "k": "spell", "all": true, "on": { "drag": 3.0 }, "elOn": 1.0, "reflex": "big" },
		"Pressure Gauge": { "k": "spell", "gauge": 3.0, "once": true },
		"Welding Rig": { "k": "spell", "fuse": { "el": "mixed", "spends": "card" }, "once": true },
		"Clockwork Relay": { "k": "spell", "field": { "relay": 0.5 } },
		"Thorn Hedge": { "k": "fort", "sign": "ranged", "arm": 2.0, "last": 9.0, "grows": true, "wallOn": { "thorns": 2.0 } },
		"Snare Pit": { "k": "fort", "sign": "crowd", "arm": 1.0, "last": 5.0, "grows": true, "spikes": 600.0, "burstOn": { "thorns": 2.0 }, "burrowX": 2.0 },
		"Bramble Bank": { "k": "fort", "sign": "swift", "arm": 2.0, "last": 9.0, "grows": true, "bank": true },
		"Tithe Barn": { "k": "fort", "monument": true, "last": 12.0, "tithe": 1.0 },
		"Furrow Mine": { "k": "fort", "sign": "armour", "arm": 1.0, "last": 5.0, "grows": true, "spikes": 900.0, "burrowX": 3.0 },
		"Seed Vault": { "k": "fort", "monument": true, "last": 12.0, "seedVault": 2.0 },
		"Lookout Post": { "k": "fort", "monument": true, "last": 9.0, "lookout": 0.15 },
		# ---------------- powerhouses (2026-12-25): a deck is built around each ----------------
		"Abyssal Harpoon": { "k": "equip", "bite": 0.01 },
		"Moonwheel": { "k": "fort", "monument": true, "last": 14.0, "moon": 8.0 },
		"Grand Muster": { "k": "spell", "all": true, "muster": 60.0, "spent": true },
		"Caldera": { "k": "fort", "arm": 2.0, "last": 12.0, "caldera": 200.0, "burstEvery": 6.0 },
		"Linchpin": { "k": "fort", "arm": 2.0, "last": 12.0, "mimic": 0.5 },
		"The Warwolf": { "k": "turret", "range": 8.0, "dmg": 200.0, "sps": 0.4, "hit": "bigsplash", "devour": true },
		"The Old Barrow": { "k": "fort", "arm": 2.0, "last": 5.0, "grows": true, "barrow": 200.0, "perGrowth": 0.05, "feed": 1.0, "feast": 4.0 },
		"Mother Oak": { "k": "fort", "monument": true, "last": 12.0, "oak": 1.0, "rich": 0.03 },
		"Crown Gear": { "k": "equip", "crown": 0.5 },
		# ---------------- the cards of the heroes from no realm ----------------
		"Tripwire": { "k": "equip", "rate": 1.1, "wake": true },
		"False Floor": { "k": "spell", "armSooner": 1.0, "lastMore": 1.0, "once": true },
		"Powder Pouch": { "k": "equip", "mult": 1.25 },
		"Blasting Charge": { "k": "spell", "front": 5.0, "dmg": 140.0, "on": { "stun": 2.0 } },
		"Caltrops": { "k": "spell", "front": 6.0, "dmg": 30.0, "on": { "drag": 2.0 } },
		"Sapper's Hook": { "k": "equip", "on": { "drag": 1.0 } },
		"Undermine": { "k": "spell", "all": true, "dmg": 110.0, "unburrow": true, "on": { "stun": 2.0 } },
		"Long Fuse": { "k": "spell", "front": 5.0, "match": { "dmg": 240.0, "per": 160.0, "at": 3.0 } },
		"Long Echo": { "k": "spell", "echoNext": 1.0 },
		"Bell Rope": { "k": "equip", "ring": true, "on": { "drag": 1.0 } },
		"Passing Bell": { "k": "spell", "all": true, "dmg": 40.0, "on": { "drag": 1.0 } },
		"Steeplefall": { "k": "spell", "front": 4.0, "dmg": 260.0, "on": { "stun": 2.0 } },
		"Tuning Fork": { "k": "equip", "rate": 1.15 },
		"Evensong": { "k": "spell", "repair": 0.06, "horn": 15.0 },
		"Bronze Clapper": { "k": "equip", "pierce": 3.0, "rate": 1.1 },
		"Full Circle": { "k": "spell", "field": { "spellRepair": 0.02 } },
		"Paid in Full": { "k": "spell", "toll": 0.1, "mana": 3.0, "heroHeal": true, "once": true },
		"Standing Order": { "k": "spell", "field": { "alarm": 0.25 } },
		"Silver Tray": { "k": "spell", "shield": 0.12 },
		"Second Wind": { "k": "spell", "repair": 0.1, "heroHeal": true },
		"Livery Coat": { "k": "equip", "mult": 1.1, "hpAdd": 0.5 },
		"Dress Sword": { "k": "equip", "mult": 1.2, "crit4": true },
		"Show the Door": { "k": "spell", "toughest": true, "dmg": 220.0, "on": { "undertow": 1.0 } },
		"Last Supper": { "k": "spell", "nearWalls": true, "dmg": 280.0, "shield": 0.1, "on": { "drag": 2.0 } },
		"Mainspring": { "k": "equip", "rate": 1.2, "crit4": true },
		"Loose Screw": { "k": "equip", "mult": 1.15 },
		"Overwind": { "k": "spell", "horn": 12.0 },
		"Cogstorm": { "k": "spell", "front": 5.0, "dmg": 120.0, "on": { "drag": 1.0 } },
		"Stopped Clock": { "k": "spell", "all": true, "on": { "stun": 4.0 } },
		"Master Movement": { "k": "spell", "field": { "topRate": 0.5 } },
		"Repair Bench": { "k": "spell", "towerRepair": 0.2 },
		"Jewelled Bearing": { "k": "equip", "rate": 1.35 },
		"Plumb Line": { "k": "equip", "mult": 1.1, "rate": 1.1 },
		"Fresh Mortar": { "k": "spell", "towerRepair": 0.15, "repair": 0.05 },
		"Buttressed Base": { "k": "equip", "mult": 1.1, "hpAdd": 0.8 },
		"Falling Masonry": { "k": "spell", "front": 4.0, "dmg": 180.0, "on": { "stun": 1.0 } },
		"Keystone": { "k": "spell", "shield": 0.25, "towerRepair": 0.3 },
		"Rubble Slide": { "k": "spell", "nearWalls": true, "dmg": 120.0, "on": { "drag": 2.0 } },
		"Long Lease": { "k": "spell", "lastMore": 2.0, "once": true },
		"Dressed Stone": { "k": "equip", "mult": 1.3 },
		"Loaded Dice": { "k": "equip", "crit4": true, "critEvery": 3.0 },
		"Up the Sleeve": { "k": "spell", "draw": 1.0, "once": true },
		"Smoke Bomb": { "k": "spell", "front": 6.0, "on": { "stun": 2.0, "drag": 1.0 } },
		"Knife in the Dark": { "k": "spell", "toughest": true, "dmg": 260.0 },
		"Contraband": { "k": "spell", "mana": 3.0, "draw": 1.0, "spent": true },
		"Patched Coat": { "k": "equip", "rate": 1.1, "hpAdd": 0.5 },
		"Cutpurse": { "k": "equip", "mult": 1.2, "vsDragged": 0.3 },
		"Fire Sale": { "k": "spell", "all": true, "dmg": 160.0, "on": { "burn": 1.0 } },
		"Smelling Salts": { "k": "spell", "towerRepair": 0.1, "heroHeal": true },
		"Tonic of Three": { "k": "spell", "front": 6.0, "dmg": 90.0, "on": { "soak": 1.0, "burn": 1.0, "thorns": 1.0 } },
		"Leaky Flask": { "k": "equip", "on": { "soak": 1.0, "drag": 1.0 } },
		"Nettle Tea": { "k": "spell", "front": 5.0, "dmg": 50.0, "on": { "thorns": 2.0 } },
		"Fever Dose": { "k": "spell", "toughest": true, "dmg": 90.0, "on": { "burn": 3.0 } },
		"Mortar and Pestle": { "k": "equip", "mult": 1.1, "vsSoaked": 0.25 },
		"Bed Rest": { "k": "spell", "repair": 0.12, "shield": 0.08 },
		"Sleeping Draught": { "k": "spell", "all": true, "on": { "stun": 2.0, "drag": 2.0 } },
		"Hunting Lure": { "k": "spell", "toughest": true, "dmg": 150.0, "on": { "drag": 2.0 } },
		"Barbed Jess": { "k": "equip", "on": { "drag": 1.0 }, "rate": 1.05 },
		"Bird's Eye": { "k": "spell", "all": true, "unburrow": true, "dmg": 60.0 },
		"Talon": { "k": "equip", "mult": 1.25, "undertowFirst": true },
		"Steel Feathers": { "k": "equip", "pierce": 4.0 },
		"Murmuration": { "k": "spell", "rain": { "dps": 45.0, "s": 8.0, "front": 8.0 } },
		"Safe Nest": { "k": "spell", "repair": 0.08, "towerRepair": 0.15 },
		"Killing Stoop": { "k": "spell", "toughest": true, "dmg": 500.0 },
		"Marching Song": { "k": "spell", "field": { "turretRate": 0.15 } },
		"Drumstick": { "k": "equip", "rate": 1.1, "pierce": 2.0 },
		"Reveille": { "k": "spell", "heroHeal": true, "horn": 8.0 },
		"Stamping Feet": { "k": "spell", "front": 6.0, "dmg": 110.0, "on": { "stun": 1.0, "drag": 1.0 } },
		"Snare Strings": { "k": "equip", "ring": true, "rate": 1.1 },
		"Battle Cry": { "k": "spell", "all": true, "dmg": 50.0, "on": { "drag": 3.0 } },
		"Long Roll": { "k": "spell", "all": true, "on": { "stun": 2.0 }, "horn": 20.0 },
		"Victory March": { "k": "spell", "repair": 0.06, "draw": 1.0 },
		# Coldharrow: Deep Seam
		"Rime Sprayer": { "k": "turret", "range": 3.0, "dmg": 8.0, "sps": 4.0, "hit": "single", "on": { "chill": 1.0 } },
		"Snow Mortar": { "k": "turret", "range": 5.0, "dmg": 30.0, "sps": 0.75, "hit": "splash", "on": { "chill": 1.0 } },
		"Pick Thrower": { "k": "turret", "range": 4.0, "dmg": 10.0, "sps": 4.0, "hit": "single", "stock": [{ "at": 10.0, "fx": { "sps": 5.6 } }] },
		"Assay Tower": { "k": "turret", "range": 4.0, "dmg": 24.0, "sps": 1.5, "hit": "single", "delve": [{ "n": 5.0, "lvl": 1.0 }] },
		"Winding Engine": { "k": "turret", "range": 4.0, "dmg": 26.0, "sps": 1.0, "hit": "single", "winch": { "every": 12.0, "n": 2.0 }, "winchOn": { "undertow": 1.0 } },
		"Frost Lance": { "k": "turret", "range": 5.0, "dmg": 44.0, "sps": 0.8, "hit": "pierce", "pierce": 2.0, "on": { "chill": 1.0 }, "vsFrozen": 2.0 },
		"Blast Crew": { "k": "turret", "range": 5.0, "dmg": 68.0, "sps": 0.6, "hit": "splash", "perHit": 0.1 },
		"Motherlode": { "k": "turret", "range": 6.0, "dmg": 120.0, "sps": 0.8, "hit": "pierce", "pierce": 3.0, "lode": 0.01 },
		"Donkey Engine": { "k": "turret", "range": 3.0, "dmg": 20.0, "sps": 1.5, "hit": "single", "donkey": 15.0 },
		"Frost Nozzle": { "k": "equip", "on": { "chill": 1.0 } },
		"Snow Chains": { "k": "equip", "mult": 1.15, "stock": [{ "at": 10.0, "fx": { "mult": 1.35 } }] },
		"Pressure Valve": { "k": "equip", "rate": 1.0, "valve": 0.5, "valveS": 5.0, "valveEvery": 12.0 },
		"Cold Storage": { "k": "equip", "mult": 1.1, "bank": 5.0 },
		"Ice Lens": { "k": "equip", "lens": true, "iceEvery": 8.0 },
		"Miner's Lamp": { "k": "equip", "reach": 1.0, "crowdAim": true },
		"Cold Front": { "k": "spell", "front": 6.0, "dmg": 80.0, "on": { "chill": 2.0 } },
		"Snowball": { "k": "spell", "toughest": true, "dmg": 150.0, "on": { "chill": 2.0 }, "delve": [{ "n": 5.0, "ice": 3.0 }] },
		"Dig In": { "k": "spell", "gainAff": 3.0, "once": true, "mark": true },
		"Rockfall": { "k": "spell", "front": 7.0, "dmg": 130.0, "delve": [{ "n": 5.0, "dmgX": 3.0 }] },
		"Snow Blind": { "k": "spell", "all": true, "on": { "chill": 1.0 }, "delve": [{ "n": 5.0, "on": { "chill": 3.0 } }] },
		"Rum Ration": { "k": "spell", "repair": 0.1, "delve": [{ "n": 5.0, "repair": 0.25 }] },
		"Avalanche": { "k": "spell", "nearest": 8.0, "dmg": 90.0, "perOther": 30.0 },
		"Payday": { "k": "spell", "draw": 1.0, "once": true, "mark": true, "delve": [{ "n": 5.0, "draw": 3.0 }] },
		"Long Winter": { "k": "spell", "field": { "iceLonger": 2.0, "midIce": 1.0 } },
		"Cold Weld": { "k": "spell", "fuse": { "el": "Water", "spends": "fuse", "deep": { "n": 5.0, "x": 1.5 } }, "once": true },
		"White Silence": { "k": "spell", "all": true, "on": { "chill": 2.0 }, "delve": [{ "n": 20.0, "ice": 5.0 }] },
		"Shift Change": { "k": "spell", "shift": true, "once": true, "mark": true },
		"Hazard Pay": { "k": "spell", "hazard": 3.0, "once": true, "mark": true },
		"Ice Sheet": { "k": "fort", "arm": 2.0, "last": 9.0, "zone": { "on": { "chill": 2.0 }, "dps": 16.8 } },
		"Frost Pit": { "k": "fort", "arm": 1.0, "last": 5.0, "spikes": 500.0, "burstOn": { "chill": 1.0 }, "crowdOn": { "chill": 3.0 } },
		"Loose Scree": { "k": "fort", "arm": 2.0, "last": 9.0, "stock": [{ "at": 10.0, "fx": { "thornX": 2.0 } }] },
		"Powder Store": { "k": "fort", "arm": 2.0, "last": 7.0, "zone": { "on": { "chill": 1.0 } }, "powder": 2000.0 },
		"Toll Gate": { "k": "fort", "arm": 1.0, "last": 7.0, "spikes": 600.0, "gate": 4.0 },
		"Twin Pump": { "k": "fort", "arm": 1.0, "last": 5.0, "spikes": 900.0, "pump": 2.0 },
		"Open Shaft": { "k": "fort", "arm": 3.0, "last": 9.0, "zone": { "on": { "chill": 2.0 } }, "shaft": 2600.0 },
		"Runaway Cart": { "k": "fort", "arm": 1.0, "last": 5.0, "spikes": 600.0, "perOther": 0.3333, "burstEvery": 8.0 },
		"Cold Cairn": { "k": "fort", "monument": true, "last": 12.0, "zone": { "on": { "chill": 1.0 } }, "cairn": 1.0, "cairnR": 3.0 },
		"Ice House": { "k": "fort", "monument": true, "last": 12.0, "loss": 0.5 },
		"Strongroom": { "k": "fort", "monument": true, "last": 14.0, "strong": 0.02 },
		"Company Store": { "k": "fort", "monument": true, "last": 14.0, "store": 2.0 },
	}
	SPROUT_COST = { "Thistle Spitter": 2.0, "Warden Oak": 5.0 }
	REALMS = ["vaelbrine", "vulkrave", "thornmarch", "coldharrow"]
	CARDS = J.data("cards.json").filter(func(c): return REALMS.has(c.collection) or c.get("hero"))
	CARD = J.from_entries(CARDS.map(func(c): return [c.name, c]))
	CARD_LORE_IN_GAME = false
	STARTER_COPIES = { "Spray Tower": 3.0, "Water Cannon": 3.0, "Tide Lens": 3.0, "Lock Keeper": 1.0, "Floodgate": 1.0, "Stone Wall": 1.0, "Iron Sights": 1.0, "Tidewash": 1.0, "Undertow": 1.0, "Rain of Arrows": 1.0 }
	STARTER_DECK = J.flat(CARDS.filter(func(c): return c.get("starter") and (c.collection == "vaelbrine")).map(func(c): return J.fill(J.blank((STARTER_COPIES.get(c.name) if STARTER_COPIES.get(c.name) != null else 2.0)), c.name)))
	ALL_DECK = CARDS.filter(func(c): return (c.collection == "vaelbrine")).map(func(c): return c.name)
	AFF_ELEMENTS = ["Water", "Fire", "Earth"]
	RANK_FX = {
		"Spray Tower": [{ "range": 3.0, "dmg": 10.0 }, { "pulse": { "every": 5.0, "splash": true, "on": { "soak": 1.0, "drag": 2.0 } } }],
		"Tide Bell": [{ "bellEvery": 3.0, "bellBonus": 0.35 }, { "bellOn": { "soak": 1.0 }, "bellAll": true }],
		"Water Cannon": [{ "dmg": 24.0, "hit": "bigsplash" }, { "hpMult": 2.0 }],
		"Lock Keeper": [{ "hpMult": 2.5, "dmg": 29.0 }, { "discountMaxN": 2.0 }],
		"Reef Turret": [{ "hpMult": 3.0, "perAff": 3.0 }, { "keepHalf": true }],
		"Leviathan Ballista": [{ "range": 8.0, "on": { "soak": 1.0, "drag": 2.0 } }, {}],
		"The Great Fountain": [{ "perAff": 6.0 }, { "fountainOn": { "undertow": 1.0 } }],
		"Archer Loft": [{ "range": 5.0, "dmg": 13.0 }, { "pulse": { "every": 3.0, "multi": 3.0 } }],
		"Ballista": [{ "dmg": 43.0 }, { "pierceArmour": true }],
		"Catapult": [{ "hpMult": 2.0, "dmg": 45.0 }, { "on": { "stun": 1.0 } }],
		"Trebuchet": [{ "range": 8.0, "dmg": 100.0 }, {}],
		# Vulkrave towers (rank-ups vary with each tower's lore: damage, health, range or a new trick)
		"Brazier Tower": [{ "dmg": 14.0 }, { "on": { "burn": 2.0 } }],
		"Furnace Mortar": [{ "dmg": 90.0, "hit": "bigsplash" }, { "on": { "burn": 2.0 } }],
		"Sunspire": [{ "range": 6.0 }, { "dmg": 27.0 }],
		"Bellows": [{ "onPlayMana": 4.0 }, {}],
		"Scorchbolt": [{ "dmg": 84.0, "pierce": 5.0 }, { "on": { "scorch": 1.0, "burn": 1.0 } }],
		"Pyre Engine": [{ "hpMult": 3.0, "perBurn": 14.0 }, { "perBurn": 18.0 }],
		"Sun Colossus": [{ "hpMult": 3.0 }, { "dmg": 150.0 }],
		"Glass Obelisk": [{ "allIn": 40.0 }, { "range": 7.0 }],
		"Arbalest Nest": [{ "multi": 4.0 }, { "range": 5.0 }],
		"Siege Mortar": [{ "dmg": 150.0 }, { "range": 8.0 }],
		"Tidal Volley": [{ "front": 8.0 }, { "drawIfHits": 5.0 }],
		"Undertow": [{ "front": 10.0 }, { "on": { "undertow": 1.0, "soak": 1.0 } }],
		"Ebb": [{ "nearest": 5.0 }, { "discountN": 2.0 }],
		"Rising Tide": [{ "on": { "soak": 2.0 } }, { "nextDiscCards": 2.0 }],
		"Riptide": [{ "dmg": 90.0 }, { "vsSoaked": 4.0 }],
		"Drowning Pull": [{ "perStack": { "st": "drag", "dmg": 95.0 } }, { "on": { "undertow": 1.0 } }],
		"Tidewash": [{ "repair": 0.12, "repairPerDrag": 0.03 }, { "heroHeal": true }],
		"Tide Pool": [{ "draw": 3.0 }, {}],
		"Wellspring": [{ "copyN": 2.0 }, { "spent": false }],
		"Breaker": [{ "perAff": 35.0 }, { "leaveAff": 5.0 }],
		"Monsoon": [{ "rain": { "dps": 35.0, "s": 6.0, "perMana": true, "soak": true, "front": 8.0 } }, { "swellOnPlay": true }],
		"Rain of Arrows": [{ "rain": { "dps": 38.0, "s": 10.0, "front": 8.0 } }, { "rain": { "dps": 38.0, "s": 14.0, "front": 8.0 } }],
		"Mason's Repair": [{ "repair": 0.25 }, { "repairShield": true }],
		"Scout's Report": [{ "draw": 3.0 }, { "discardAfter": 0.0 }],
		"Quartermaster": [{ "copyN": 2.0 }, { "copyDisc": 1.0 }],
		"War Horn": [{ "horn": 45.0 }, { "hornRate": 1.75 }],
		"Tide Lens": [{ "on": { "soak": 2.0 } }, { "vsSoaked": 0.1 }],
		"Harpoon Rig": [{ "pierce": 5.0 }, { "undertowFirst": 2.0 }],
		"Siphon Valve": [{ "rate": 1.2 }, { "discountN": 2.0 }],
		"Undercurrent": [{ "vsDragged": 0.45 }, { "heroVsDrag": true }],
		"Iron Sights": [{ "critEvery": 3.0 }, { "critMult": 3.0 }],
		"Reinforced Mount": [{ "rate": 1.3 }, { "keepEquips": true }],
		"Moat": [{ "moatAt": 40.0, "last": 14.0 }, { "moatUndertow": true }],
		"Floodgate": [{ "rp": 1.5 }, { "floodDisc": 2.0, "last": 7.0 }],
		"Cistern": [{ "cisternMana": 3.0 }, { "cisternDraw": true }],
		"Drowned Bastion": [{ "bastionPct": 0.12 }, {}],
		"Stone Wall": [{ "wall": 1.4, "last": 14.0 }, { "regen": 0.01 }],
		"Spike Pit": [{ "rp": 1.5 }, { "spikesBoss": 2.0 }],
		"Watch Fire": [{ "watchPct": 3.0 }, { "watchReach": 50.0, "last": 12.0 }],
		"Mana Well": [{ "wellEvery": 4.0 }, { "wellEvery": 3.0 }],
		"Royal Banner": [{ "banner": 0.45 }, { "bannerEquips": true }],
		# Vulkrave equips, spells and Traps (these replaced the ×1.5 / ×2 stand-ins)
		"Ember Coil": [{ "on": { "burn": 2.0 } }, { "vsBurn": 0.1 }],
		"Heat Sink": [{ "mult": 1.25 }, { "heatStart": true }],
		"Fused Glass": [{ "pierce": 4.0 }, { "on": { "scorch": 2.0 } }],
		"Bellows Pipe": [{ "heatFast": 3.0 }, { "heatTop": 2.0 }],
		"Sun Crystal": [{ "mult": 1.75, "stokedMult": 3.25 }, {}],
		"Firebolt": [{ "dmg": 250.0 }, { "twoToughest": true }],
		"Fan the Flames": [{ "draw": 1.0 }, {}],
		"Flame Wave": [{ "dmg": 200.0 }, { "everyone": true }],
		"Kindling": [{ "mana": 3.0 }, { "spent": false }],
		"Heatwave": [{ "on": { "burn": 3.0 } }, { "on": { "burn": 3.0, "cinder": 1.0 } }],
		"Steam Vent": [{ "front": 9.0 }, { "on": { "soak": 2.0, "burn": 2.0 } }],
		"Scorching Sun": [{ "on": { "scorch": 3.0 }, "vsBurning": 140.0 }, { "arrive": { "on": { "scorch": 3.0 }, "s": 15.0 } }],
		"Fuel the Pyre": [{ "fuelMana": 2.0 }, { "fuelN": 2.0 }],
		"Wildfire": [{ "on": { "cinder": 1.0, "burn": 2.0 } }, { "burningOnly": null }],
		"Stoke the Forge": [{ "draw": 2.0 }, {}],
		"Inferno": [{ "allIn": 120.0 }, { "leaveMana": 2.0 }],
		"Phoenix Rite": [{ "repair": 0.45, "dmg": 300.0 }, { "phoenix": true }],
		"Glass Volley": [{ "dmg": 45.0 }, { "everyone": true }],
		"Tinker's Bench": [{ "draw": 2.0 }, {}],
		"Fire Trench": [{ "rp": 1.5, "last": 14.0 }, { "plusOn": { "scorch": 1.0 } }],
		"Cinder Trap": [{ "rp": 1.5, "last": 7.0 }, { "plusOn": { "cinder": 1.0 } }],
		"Signal Pyre": [{ "every": 15.0 }, { "every": 10.0 }],
		"Ember Vault": [{}, { "vault": 2.0 }],
		"Sun Altar": [{}, { "stokeX": 3.5 }],
		"Ember Hearth": [{ "every": 15.0 }, { "hearthMana": 2.0 }],
		"Quarry Wall": [{ "rp": 1.5, "last": 14.0 }, { "shieldKeep": 0.3 }],
		"Slag Pit": [{ "rp": 1.5 }, { "rp": 2.0 }],
		"Kiln Pit": [{ "rp": 1.5 }, { "rp": 2.0 }],
		"Reef Spikes": [{ "rp": 1.5 }, { "burstOn": { "soak": 3.0, "drag": 2.0 } }],
		"Mantlet": [{ "mantlet": 0.65 }, { "last": 14.0 }],
		"Harpoon Pit": [{ "rp": 1.5 }, { "spikesBoss": 2.0 }],
		"Sinking Sand": [{ "last": 10.0 }, { "rp": 1.5 }],
		# Thornmarch (The Long Furrow, 2026-12-21)
		"Bramble Post": [{ "dmg": 7.0 }, { "on": { "thorns": 2.0 } }],
		"Thornback": [{ "hpMult": 4.0 }, { "fallPatch": 3.0 }],
		"Stone Sling": [{ "range": 6.0 }, { "on": { "seeded": 1.0 } }],
		"Bramble Seed": [{ "sow": { "into": "Bramble Post", "n": 1.0 } }, { "sow": { "into": "Bramble Post", "n": 1.0, "grown": 2.0 } }],
		"Thistle Seed": [{ "sow": { "into": "Thistle Spitter", "n": 1.0, "pow": 1.2 } }, { "sow": { "into": "Thistle Spitter", "n": 0.0, "pow": 1.2 } }],
		"Oak Seed": [{ "sow": { "into": "Warden Oak", "n": 4.0 } }, { "sow": { "into": "Warden Oak", "n": 4.0, "lvl": 2.0 } }],
		"Harrow Engine": [{ "pierce": 5.0 }, { "unburrow": true }],
		"Scythe Wheel": [{ "range": 3.0 }, { "vsThorned": 1.0 }],
		"Elder Hedge": [{ "hitGrow": 7.0 }, { "repairPerGrow": 0.02 }],
		"Rootwork Mortar": [{ "patch": 2.0 }, {}],
		"Windmill Battery": [{ "drawEvery": 2.0 }, { "dmg": 18.0 }],
		"Bark Plating": [{ "hpAdd": 0.8 }, { "strikeOn": { "thorns": 1.0 } }],
		"Thorn Shot": [{ "on": { "thorns": 2.0 } }, { "vsThorned": 0.15 }],
		"Root Anchor": [{ "growNow": 2.0 }, {}],
		"Graft": [{ "graftEquips": true }, {}],
		"Gearwork Loader": [{ "rate": 1.2 }, {}],
		"Thornburst": [{ "dmg": 90.0 }, { "front": 8.0 }],
		"Scatter Seed": [{ "dmg": 60.0 }, { "on": { "seeded": 1.0, "thorns": 1.0 } }],
		"Cut and Lay": [{ "perStack": { "st": "thorns", "dmg": 85.0 } }, { "on": { "drag": 2.0 } }],
		"Landslide": [{ "dmg": 160.0 }, { "unburrow": true }],
		"Mend the Hedge": [{ "towerRepair": 0.3 }, { "repair": 0.05 }],
		"Mire Pit": [{ "front": 9.0 }, { "on": { "soak": 2.0, "thorns": 2.0 } }],
		"Briar Torch": [{ "on": { "burn": 2.0, "thorns": 1.0 } }, { "front": null, "all": true }],
		"Overgrowth": [{ "growAll": 3.0 }, {}],
		"Patience": [{ "ripenHand": 2.0 }, { "draw": 1.0 }],
		"Ripe Reckoning": [{ "perRip": 45.0 }, { "keepRip": 0.5 }],
		"Fallow Field": [{ "fallow": 3.0 }, {}],
		"Flare Rocket": [{ "dmg": 100.0 }, { "front": 8.0 }],
		"Farmer's Almanac": [{ "ripFirst": true }, {}],
		"Thorn Hedge": [{ "last": 11.0 }, { "seedCross": true }],
		"Snare Pit": [{ "rp": 1.5 }, { "rp": 2.0 }],
		"Bramble Bank": [{ "rp": 1.3 }, { "rp": 1.6 }],
		"Tithe Barn": [{ "tithe": 2.0 }, { "last": 16.0 }],
		"Furrow Mine": [{ "rp": 1.5 }, { "burstOn": { "thorns": 2.0 } }],
		"Seed Vault": [{ "seedVault": 1.0 }, {}],
		"Lookout Post": [{ "lookout": 0.25 }, { "lookR": 2.0 }],
		# new spells (2026-12-21)
		"Squall": [{ "field": { "walkOn": { "soak": 2.0 } } }, { "field": { "walkOn": { "soak": 2.0, "drag": 1.0 } } }],
		"Backwash": [{ "dmg": 160.0 }, { "recallDisc": 1.0 }],
		"Pearl Diver": [{ "dig": 5.0 }, {}],
		"Spring Tide": [{ "next": { "on": { "soak": 2.0, "drag": 3.0 }, "waves": 1.0 } }, { "next": { "on": { "soak": 2.0, "drag": 3.0 }, "waves": 2.0 } }],
		"Breakwater": [{ "shield": 0.25 }, { "on": { "drag": 3.0, "undertow": 1.0, "soak": 2.0 } }],
		"Tidecaller's Choice": [{ "choose": tide_choice(120.0) }, { "choose": tide_choice(120.0, 1.0) }],
		"Sluice Order": [{ "armSooner": 2.0 }, {}],
		"Water Fusion": [{ "fuse": { "el": "Water", "spends": "card", "disc": 2.0 } }, { "fuse": { "el": "Water", "spends": "card", "disc": 2.0, "draw": 1.0 } }],
		"High Water": [{ "field": { "waterReach": 1.0, "waterOn": { "soak": 1.0 }, "soakMana": 2.0 } }, {}],
		"Slow Match": [{ "match": { "dmg": 200.0, "per": 100.0, "at": 3.0 } }, { "match": { "dmg": 200.0, "per": 150.0, "at": 3.0 } }],
		"Ember Count": [{ "perCast": 11.0 }, { "on": { "burn": 2.0 } }],
		"Stoker's Choice": [{ "choose": stoke_choice(90.0) }, { "choose": stoke_choice(90.0, 1.0) }],
		"Drought": [{ "field": { "burnStays": true, "vsBurning": 0.4 } }, { "fieldW": 4.0 }],
		"Backdraft": [{ "vent": 3.0 }, {}],
		"Rekindle": [{ "recallPow": 2.0 }, {}],
		"Smelt": [{ "fuse": { "el": "Fire", "spends": "parts", "pow": 1.75 } }, { "fuse": { "el": "Fire", "spends": "parts", "pow": 2.0 } }],
		"Glasshouse": [{ "field": { "heat": true, "hotOn": { "burn": 2.0 } } }, { "fieldW": 4.0 }],
		"Burn Line": [{ "line": { "burn": 4.0, "scorch": 1.0, "cinder": 1.0 } }, {}],
		"Seed Drill": [{ "seekRip": 2.0 }, { "draw": 1.0 }],
		"Hedge Laying": [{ "choose": hedge_choice(1.5, 2.0) }, { "choose": hedge_choice(1.5, 3.0) }],
		"Rot Down": [{ "rot": 4.0 }, {}],
		"Long Rain": [{ "field": { "growMore": 2.0, "seedSooner": 1.0 } }, { "fieldW": 4.0 }],
		"Scarecrow": [{ "field": { "noBurrow": true, "walkOn": { "thorns": 2.0 } } }, { "field": { "noBurrow": true, "walkOn": { "thorns": 2.0, "drag": 1.0 } } }],
		"Root and Branch": [{ "revive": { "hp": 0.75, "grow": 0.0 } }, { "revive": { "hp": 0.75, "grow": 2.0 } }],
		"Graftwork": [{ "fuse": { "el": "Earth", "spends": "fuse", "grown": 2.0 } }, { "fuse": { "el": "Earth", "spends": "fuse", "grown": 4.0 } }],
		"Compost": [{ "recallGrow": 2.0 }, {}],
		"Harvest Moon": [{ "perGrow": 20.0 }, {}],
		"Spare Parts": [{ "spare": { "draw": 3.0 } }, { "spare": { "draw": 3.0, "mana": 1.0 } }],
		"Requisition": [{ "choose": req_choice(1.0) }, {}],
		"Counterweight": [{ "on": { "drag": 4.0 } }, { "elOn": 2.0 }],
		"Pressure Gauge": [{ "gauge": 4.0 }, {}],
		"Welding Rig": [{ "fuse": { "el": "mixed", "spends": "card", "pow": 1.25 } }, { "fuse": { "el": "mixed", "spends": "card", "pow": 1.5 } }],
		"Clockwork Relay": [{ "field": { "relay": 0.75 } }, { "fieldW": 4.0 }],
		# powerhouses
		"Abyssal Harpoon": [{ "bite": 0.015 }, { "on": { "drag": 1.0 } }],
		"Moonwheel": [{}, { "moon": 7.0 }],
		"Grand Muster": [{ "muster": 80.0 }, { "spent": false }],
		"Caldera": [{ "caldera": 300.0 }, { "burstOn": { "burn": 4.0 } }],
		"Linchpin": [{ "mimic": 0.65 }, { "mimic": 0.8 }],
		"The Warwolf": [{ "dmg": 260.0 }, { "devourEquips": true }],
		"The Old Barrow": [{ "barrow": 300.0 }, { "feed": 2.0 }],
		"Mother Oak": [{}, { "oak": 2.0 }],
		"Crown Gear": [{ "crownTraps": true }, { "crown": 0.75 }],
		# the cards of the heroes from no realm
		"Tripwire": [{ "rate": 1.2 }, { "undertowFirst": true }],
		"False Floor": [{ "lastMore": 2.0 }, {}],
		"Powder Pouch": [{ "mult": 1.4 }, { "crit4": true }],
		"Blasting Charge": [{ "dmg": 196.0 }, { "front": 8.0 }],
		"Caltrops": [{ "on": { "drag": 3.0 } }, { "front": 9.0 }],
		"Sapper's Hook": [{ "on": { "drag": 2.0 } }, { "vsDragged": 0.15 }],
		"Undermine": [{ "dmg": 154.0 }, { "on": { "stun": 2.0, "drag": 2.0 } }],
		"Long Fuse": [{ "match": { "dmg": 330.0, "per": 160.0, "at": 3.0 } }, { "match": { "dmg": 330.0, "per": 240.0, "at": 3.0 } }],
		"Long Echo": [{}, { "echoNext": 2.0 }],
		"Bell Rope": [{ "rate": 1.15 }, { "on": { "drag": 2.0 } }],
		"Passing Bell": [{ "dmg": 64.0 }, { "on": { "drag": 2.0 } }],
		"Steeplefall": [{ "dmg": 377.0 }, { "on": { "stun": 4.0 } }],
		"Tuning Fork": [{ "rate": 1.25 }, { "crit4": true }],
		"Evensong": [{ "horn": 25.0 }, { "repair": 0.12 }],
		"Bronze Clapper": [{ "pierce": 5.0 }, { "rate": 1.25 }],
		"Full Circle": [{ "field": { "spellRepair": 0.03 } }, { "fieldW": 4.0 }],
		"Paid in Full": [{ "mana": 4.0 }, { "toll": 0.06 }],
		"Standing Order": [{ "field": { "alarm": 0.4 } }, { "fieldW": 4.0 }],
		"Silver Tray": [{ "shield": 0.18 }, { "repair": 0.05 }],
		"Second Wind": [{ "repair": 0.15 }, { "repairShield": true }],
		"Livery Coat": [{ "hpAdd": 0.8 }, { "mult": 1.25 }],
		"Dress Sword": [{ "mult": 1.35 }, { "critEvery": 3.0 }],
		"Show the Door": [{ "dmg": 319.0 }, { "twoToughest": true }],
		"Last Supper": [{ "dmg": 406.0 }, { "on": { "drag": 2.0, "undertow": 1.0 } }],
		"Mainspring": [{ "rate": 1.3 }, { "critEvery": 3.0 }],
		"Loose Screw": [{ "mult": 1.25 }, { "pierce": 2.0 }],
		"Overwind": [{ "horn": 18.0 }, {}],
		"Cogstorm": [{ "dmg": 168.0 }, { "on": { "drag": 2.0 } }],
		"Stopped Clock": [{ "on": { "stun": 6.0 } }, { "dmg": 90.0 }],
		"Master Movement": [{ "field": { "topRate": 0.75 } }, { "fieldW": 4.0 }],
		"Repair Bench": [{ "towerRepair": 0.3 }, { "horn": 8.0 }],
		"Jewelled Bearing": [{ "rate": 1.5 }, { "mult": 1.2 }],
		"Plumb Line": [{ "mult": 1.2 }, { "rate": 1.2 }],
		"Fresh Mortar": [{ "towerRepair": 0.25 }, { "repair": 0.1 }],
		"Buttressed Base": [{ "hpAdd": 1.2 }, { "mult": 1.25 }],
		"Falling Masonry": [{ "dmg": 252.0 }, { "on": { "stun": 2.0 } }],
		"Keystone": [{ "shield": 0.35 }, { "towerRepair": 0.5 }],
		"Rubble Slide": [{ "dmg": 180.0 }, { "on": { "drag": 3.0 } }],
		"Long Lease": [{ "lastMore": 3.0 }, {}],
		"Dressed Stone": [{ "mult": 1.45 }, { "crit4": true }],
		"Loaded Dice": [{ "mult": 1.15 }, { "critMult": 3.0 }],
		"Up the Sleeve": [{ "draw": 2.0 }, { "mana": 1.0 }],
		"Smoke Bomb": [{ "on": { "stun": 3.0, "drag": 1.0 } }, { "front": 9.0 }],
		"Knife in the Dark": [{ "dmg": 377.0 }, { "twoToughest": true }],
		"Contraband": [{ "mana": 4.0 }, { "draw": 2.0 }],
		"Patched Coat": [{ "hpAdd": 0.8 }, { "rate": 1.2 }],
		"Cutpurse": [{ "mult": 1.35 }, { "vsDragged": 0.45 }],
		"Fire Sale": [{ "dmg": 224.0 }, { "on": { "burn": 2.0 } }],
		"Smelling Salts": [{ "towerRepair": 0.2 }, { "horn": 8.0 }],
		"Tonic of Three": [{ "dmg": 144.0 }, { "on": { "soak": 2.0, "burn": 2.0, "thorns": 2.0 } }],
		"Leaky Flask": [{ "on": { "soak": 2.0, "drag": 1.0 } }, { "on": { "soak": 2.0, "drag": 2.0 } }],
		"Nettle Tea": [{ "dmg": 80.0 }, { "on": { "thorns": 3.0 } }],
		"Fever Dose": [{ "dmg": 144.0 }, { "on": { "burn": 5.0 } }],
		"Mortar and Pestle": [{ "mult": 1.2 }, { "vsSoaked": 0.4 }],
		"Bed Rest": [{ "repair": 0.18 }, { "shield": 0.14 }],
		"Sleeping Draught": [{ "on": { "stun": 4.0, "drag": 2.0 } }, { "on": { "stun": 4.0, "drag": 4.0 } }],
		"Hunting Lure": [{ "dmg": 210.0 }, { "on": { "drag": 4.0 } }],
		"Barbed Jess": [{ "rate": 1.15 }, { "on": { "drag": 2.0 } }],
		"Bird's Eye": [{ "dmg": 96.0 }, { "on": { "drag": 1.0 } }],
		"Talon": [{ "mult": 1.4 }, { "crit4": true }],
		"Steel Feathers": [{ "pierce": 6.0 }, { "mult": 1.2 }],
		"Murmuration": [{ "rain": { "dps": 60.0, "s": 8.0, "front": 8.0 } }, { "rain": { "dps": 60.0, "s": 12.0, "front": 8.0 } }],
		"Safe Nest": [{ "repair": 0.14 }, { "towerRepair": 0.25 }],
		"Killing Stoop": [{ "dmg": 725.0 }, { "twoToughest": true }],
		"Marching Song": [{ "field": { "turretRate": 0.25 } }, { "fieldW": 4.0 }],
		"Drumstick": [{ "pierce": 4.0 }, { "rate": 1.25 }],
		"Reveille": [{ "horn": 14.0 }, {}],
		"Stamping Feet": [{ "dmg": 154.0 }, { "on": { "stun": 2.0, "drag": 1.0 } }],
		"Snare Strings": [{ "rate": 1.2 }, { "mult": 1.15 }],
		"Battle Cry": [{ "dmg": 80.0 }, { "on": { "drag": 5.0 } }],
		"Long Roll": [{ "horn": 30.0 }, { "on": { "stun": 4.0 } }],
		"Victory March": [{ "repair": 0.1 }, { "draw": 2.0 }],
		# Coldharrow
		"Rime Sprayer": [{ "dmg": 10.0 }, { "nth": { "every": 5.0, "on": { "chill": 2.0 } } }],
		"Snow Mortar": [{ "splashX": 1.3 }, { "vsStuck": 2.0 }],
		"Pick Thrower": [{ "dmg": 12.5 }, { "stock": [{ "at": 20.0, "fx": { "sps": 7.2 } }, { "at": 10.0, "fx": { "sps": 5.6 } }] }],
		"Assay Tower": [{ "delve": [{ "n": 4.0, "lvl": 1.0 }] }, { "delve": [{ "n": 10.0, "lvl": 2.0 }, { "n": 4.0, "lvl": 1.0 }] }],
		"Winding Engine": [{ "winch": { "every": 9.0, "n": 2.0 } }, { "winchOn": { "undertow": 2.0 } }],
		"Frost Lance": [{ "range": 6.0 }, { "pierce": 4.0 }],
		"Blast Crew": [{ "perHit": 0.15 }, { "splashX": 1.3 }],
		"Motherlode": [{ "pierce": 5.0 }, { "lode": 0.015 }],
		"Donkey Engine": [{ "donkey": 12.0 }, { "dmg": 25.0 }],
		"Frost Nozzle": [{ "mult": 1.1 }, { "nth": { "every": 4.0, "on": { "chill": 2.0 } } }],
		"Snow Chains": [{ "mult": 1.2, "stock": [{ "at": 10.0, "fx": { "mult": 1.45 } }] }, { "stock": [{ "at": 20.0, "fx": { "mult": 1.7 } }, { "at": 10.0, "fx": { "mult": 1.45 } }] }],
		"Pressure Valve": [{ "valveS": 8.0 }, { "valve": 1.0 }],
		"Cold Storage": [{ "bank": 8.0 }, { "comeback": true }],
		"Ice Lens": [{ "lensOn": { "chill": 1.0 } }, { "iceEvery": 6.0 }],
		"Miner's Lamp": [{ "mult": 1.1 }, { "reach": 2.0 }],
		"Cold Front": [{ "dmg": 120.0 }, { "on": { "chill": 3.0 } }],
		"Snowball": [{ "dmg": 225.0 }, { "delve": [{ "n": 4.0, "ice": 3.0 }] }],
		"Dig In": [{ "gainAff": 4.0 }, { "draw": 1.0 }],
		"Rockfall": [{ "dmg": 182.0 }, { "delve": [{ "n": 4.0, "dmgX": 3.0 }] }],
		"Snow Blind": [{ "dmg": 40.0 }, { "delve": [{ "n": 4.0, "on": { "chill": 3.0 } }] }],
		"Rum Ration": [{ "repair": 0.15, "delve": [{ "n": 5.0, "repair": 0.3 }] }, { "delve": [{ "n": 3.0, "repair": 0.3 }] }],
		"Avalanche": [{ "dmg": 126.0, "perOther": 42.0 }, { "on": { "chill": 2.0 } }],
		"Payday": [{}, { "delve": [{ "n": 4.0, "draw": 3.0 }] }],
		"Long Winter": [{ "fieldW": 4.0 }, { "field": { "iceLonger": 3.0, "midIce": 1.0 } }],
		"Cold Weld": [{ "fuse": { "el": "Water", "spends": "fuse", "deep": { "n": 5.0, "x": 1.75 } } }, { "fuse": { "el": "Water", "spends": "fuse", "deep": { "n": 5.0, "x": 2.0 } } }],
		"White Silence": [{ "delve": [{ "n": 20.0, "ice": 6.0 }] }, { "delve": [{ "n": 15.0, "ice": 6.0 }] }],
		"Shift Change": [{ "shiftMore": 1.0 }, { "shiftDisc": 1.0 }],
		"Hazard Pay": [{ "hazard": 4.0 }, {}],
		"Ice Sheet": [{ "last": 14.0 }, { "zone": { "on": { "chill": 3.0 }, "dps": 16.8 } }],
		"Frost Pit": [{ "spikes": 750.0 }, { "last": 7.0 }],
		"Loose Scree": [{ "last": 12.0 }, { "rubbleOn": { "chill": 1.0 } }],
		"Powder Store": [{ "powder": 3000.0 }, {}],
		"Toll Gate": [{ "gate": 6.0 }, { "spikes": 900.0 }],
		"Twin Pump": [{ "spikes": 1350.0 }, { "last": 7.0 }],
		"Open Shaft": [{ "last": 12.0 }, {}],
		"Runaway Cart": [{ "spikes": 900.0 }, { "burstEvery": 6.0 }],
		"Cold Cairn": [{ "last": 14.0 }, { "cairnR": 4.0 }],
		"Ice House": [{ "last": 14.0 }, { "loss": 0.25 }],
		"Strongroom": [{ "strong": 0.03 }, { "strongS": 10.0 }],
		"Company Store": [{ "last": 18.0 }, { "store": 1.5 }],
	}
	RANK_COST = {
		"Leviathan Ballista": [null, 2.0],
		"Trebuchet": [null, 3.0],
		"Tide Pool": [null, 1.0],
		"Drowned Bastion": [null, 4.0],
		"Bellows": [null, 2.0],
		"Rootwork Mortar": [null, 4.0],
		"Root Anchor": [null, 1.0],
		"Graft": [null, 1.0],
		"Gearwork Loader": [null, 1.0],
		"Overgrowth": [null, 2.0],
		"Fallow Field": [null, 1.0],
		"Farmer's Almanac": [null, 0.0],
		"Seed Vault": [null, 2.0],
		"Pearl Diver": [null, 0.0],
		"Sluice Order": [null, 0.0],
		"High Water": [null, 2.0],
		"Backdraft": [null, 0.0],
		"Rekindle": [null, 0.0],
		"Burn Line": [null, 2.0],
		"Rot Down": [null, 0.0],
		"Compost": [null, 0.0],
		"Harvest Moon": [null, 2.0],
		"Requisition": [null, 0.0],
		"Pressure Gauge": [null, 0.0],
		"Sun Crystal": [null, 2.0],
		"Fan the Flames": [null, 0.0],
		"Stoke the Forge": [null, 1.0],
		"Tinker's Bench": [null, 0.0],
		"Ember Vault": [2.0, 2.0],
		"Sun Altar": [4.0, 4.0],
		"Moonwheel": [4.0, 4.0],
		"Mother Oak": [4.0, 4.0],
		"False Floor": [null, 0.0],
		"Long Echo": [0.0],
		"Overwind": [null, 0.0],
		"Long Lease": [null, 0.0],
		"Reveille": [null, 0.0],
		"Payday": [0.0, 0.0],
		"Hazard Pay": [null, 0.0],
	}
	RANKED = {}
	for name in J.keys(FX):
		var base = FX.get(name)
		var t1_ = RANK_FX.get(name) if RANK_FX.get(name) != null else [{}, {}]
		var p2 = J.at(t1_, 0)
		var p3 = J.at(t1_, 1)
		var r2: Dictionary = J.mix([base, p2])
		var r3: Dictionary = J.mix([r2, p3])
		RANKED[name] = [base, r2, r3]


# type CardType = 'Turret' | 'Equip' | 'Spell' | 'Trap' | 'Monument';

# A wave sign: a trait a wave can carry (the preview shows it). A Trap with a sign is stronger against it (2026-12-20).
# export type Sign = 'swift' | 'armour' | 'ranged' | 'elite' | 'crowd';

# export type CardData = {
#   name: string; collection: string; element: string; type: CardType; cost: number | 'X';
#   rarity: string; starter?: boolean; stats?: string; role?: string; text: string; lore?: string; ranks?: string[];
#   /** a token (a sprouted Seed's turret): never in packs, decks or the offer */ token?: boolean;
#   /** in every collection's pack (the neutral machines) */ shared?: boolean; /** a fused card's second element, and its two parts */ element2?: string; fused?: [string, string];
# };

# export type Status = 'soak' | 'drag' | 'undertow' | 'stun' | 'burn' | 'scorch' | 'cinder' | 'thorns' | 'seeded';

# export type On = Partial<Record<Status, number>>;

# What a spell that lasts several waves does while it is active: statuses enemies walk in with; Water turrets' extra range and
#  Soak, and mana from the first Soaked enemies to die each wave; Burn that never runs out and turret damage to Burning enemies; Heat
#  for every turret and Burn from hot ones; extra growth and quicker Seeds; no Burrowing; the first spell each wave cast again.
# export type FieldFx = { walkOn?: On; waterReach?: number; waterOn?: On; soakMana?: number; burnStays?: true; vsBurning?: number; heat?: true; hotOn?: On; growMore?: number; seedSooner?: number; noBurrow?: true; relay?: number };

# What Seek takes from the deck.
# export type Seek = { k: 'turret' | 'fort' | 'spell' | 'seed'; el?: string };

# What a Fuse spell uses up: the fused card, its two parts, or the Fuse spell itself (it differs by card).
# export type Spends = 'card' | 'parts' | 'fuse';

# export type SpellFx = Extract<Fx, { k: 'spell' }>;

# type Hit = 'single' | 'splash' | 'bigsplash' | 'pierce' | 'multi';

# export type Fx =
#   | { k: 'turret'; dmg: number; sps: number; hit: Hit; /** range in whole units (1 shortest, 8 about the whole map); default by hit type */ range?: number; /** rank health multiplier */ hpMult?: number; pierce?: number; on?: On; perAff?: number; bell?: true; fountain?: true; /** when played, a copy that costs 1 more is shuffled into the deck */ grow?: true; onPlay?: 'discountMax';
#       /** rank tricks */ discountMaxN?: number; pulse?: { every: number; on?: On; splash?: true; multi?: number }; bellEvery?: number; bellBonus?: number; bellOn?: On; bellAll?: true;
#       keepHalf?: true; fountainOn?: On; pierceArmour?: true;
#       /** fire */ heat?: true; allIn?: number; onPlayMana?: number; perBurn?: number; multi?: number;
#       /** earth (2026-12-21): Grows each wave; Ripen in hand; a Seed (Sow n waves into a turret); taunt (attacked first); statuses on enemies
#        *  that strike it; Elder Hedge grows every hitGrow hits taken instead; Scythe Wheel grows double with a crowd; patches from shells;
#        *  Burrowing enemies in range come up; ×(1+vsThorned) to Thorned enemies; draws every N waves standing (Windmill Battery) */
#       grows?: true; ripen?: true; sow?: { into: string; n: number; grown?: number; lvl?: number; pow?: number }; taunt?: true; strikeOn?: On; hitGrow?: number; growCrowd?: true;
#       patch?: number; fallPatch?: number; unburrow?: true; vsThorned?: number; drawEvery?: number; repairPerGrow?: number;
#       /** fused (sim/fusion.ts): casts a spell once a wave; a Trap that works under it; an equip built in at double strength */
#       cast?: { name: string; pow: number }; under?: string; built?: string }
#   | { k: 'equip'; rate?: number; mult?: number; on?: On; pierce?: number; undertowFirst?: true | number; vsDragged?: number; crit4?: true; discountRand?: true;
#       /** rank tricks */ vsSoaked?: number; critEvery?: number; critMult?: number; discountN?: number; keepEquips?: true; heroVsDrag?: true;
#       /** fire: ×(1 + vsBurn per Burn stack on the target, up to 5 stacks); full Heat adds heatTop × the fire rate (default 1); each wave starts at full Heat */ stokedMult?: number; noOverheat?: true; heatFast?: number; vsBurn?: number; heatTop?: number; heatStart?: true;
#       /** earth: gives Grows; grows twice as fast above half health; extra health; grows n at once; boss skills can't touch it; growth
#        *  passes on when the turret falls; grows 1 extra every 3 waves; statuses on enemies that strike it; ×(1+vsThorned) to Thorned */
#       giveGrow?: true; growFast?: true; hpAdd?: number; growNow?: number; anchor?: true; graft?: true; graftEquips?: true; growEvery3?: true; strikeOn?: On; vsThorned?: number;
#       /** fused: a second equip in the same card; every nth shot casts a spell */ also?: string; shotCast?: { name: string; pow: number; every: number } }
#   | { k: 'spell'; front?: number; all?: true; nearest?: number; dmg?: number; on?: On; perAff?: number; spendAff?: true; rain?: { dps: number; s: number; perMana?: true; front?: number; soak?: true };
#       nextDisc?: number; discountRand?: true; repair?: number; repairPerDrag?: number; draw?: number; discardAfter?: number;
#       waterDrawDisc?: true; copy?: 'water' | 'any'; spent?: boolean; horn?: number;
#       /** payoffs: × damage against Soaked enemies; + damage per stack of a status */ vsSoaked?: number; perStack?: { st: Status; dmg: number };
#       /** rank tricks */ drawIfHits?: number; discountN?: number; nextDiscCards?: number; heroHeal?: true; copyN?: number; leaveAff?: number; swellOnPlay?: true; repairShield?: true; copyDisc?: number; hornRate?: number;
#       /** fire */ toughest?: true; stoke?: true; mana?: number; burningOnly?: true; vsBurning?: number; fuelPyre?: true; blazeDraw?: true; allIn?: number; nearWalls?: true; shardKill?: true; tinker?: true;
#       /** fire, rank 3: enemies outside the circle are hit too (without Focus); the 2 toughest; an All-in card leaves up to this much mana; Fuel
#        *  the Pyre's mana and discards; statuses for enemies that arrive in the next s seconds; saves the fortress once a siege */
#       everyone?: true; twoToughest?: true; leaveMana?: number; fuelMana?: number; fuelN?: number; arrive?: { on: On; s: number }; phoenix?: true;
#       /** earth: Ripen; damage per Ripen stack in hand (spends them, keepRip keeps that share); Burrowing enemies hit come up; turrets
#        *  repair and grow; every turret and Trap grows n; hand Ripens n (Patience); Fallow Field (discard hand, draw that many + n next wave) */
#       ripen?: true; perRip?: number; keepRip?: number; unburrow?: true; towerRepair?: number; growAll?: number; ripenHand?: number; fallow?: number; ripFirst?: true;
#       /** new words (spell review, 2026-12-21). field: works for fieldW waves (3); different ones work together. Seek and Recall: once a wave per card.
#        *  Reflex: casts itself free from the hand on its trigger, one Reflex a wave. Countdown: `next` waits for the coming waves, `match`
#        *  for enemies in its circle. Fuse: two cards become one. choose: one of these is cast */
#       field?: FieldFx; fieldW?: number; seek?: Seek; seekDisc?: number; seekRip?: number; recall?: 'lastWater' | 'fire' | 'lost'; recallDisc?: number; recallPow?: number; recallGrow?: number;
#       reflex?: 'walls' | 'big' | 'heat' | 'fall'; next?: { on: On; waves: number }; match?: { dmg: number; per: number; at: number }; line?: On;
#       /** Fuse: spends says what leaves for the rest of the siege (the rest goes to the discard pile) */ fuse?: { el: string; spends: Spends; disc?: number; pow?: number; grown?: number; draw?: number }; choose?: (Omit<Partial<SpellFx>, 'k' | 'choose'> & { label: string })[]; /** once a wave, whole card */ once?: true;
#       /** keeps 1 of the top `dig` cards of the deck, at a Discount */ dig?: number; digDisc?: number; shield?: number; soakedOnly?: true; perCast?: number; perGrow?: number;
#       armSooner?: number; reburst?: true; vent?: number; hedge?: { hp: number; thorns: number }; rot?: number; revive?: { hp: number; grow: number };
#       spare?: { draw: number; mana?: number }; elOn?: number; gauge?: number; /** fused: both spells in one cast */ both?: [string, string];
#       /** test-card fields (design/skill-gap.ts) */ search?: 'waterDamage'; lookKeep?: number; perHeld?: number; chainStart?: number; chainFinisher?: { at: number; mult: number }; surge?: number; heroBoost?: [number, number]; gainAff?: number }
#   | { k: 'fort'; /** a Monument (the support Traps): off the path only, face-up, works at once, takes no equips */ monument?: true; /** Trap bonus: stronger against enemies with this wave sign */ sign?: Sign; /** waves before it arms (never the wave it is set) */ arm?: number; /** waves it works once armed */ last?: number; /** Burst statuses */ burstOn?: On; /** Burst hits only the toughest enemy near it */ single?: true; /** towers near it take this share less damage */ mantlet?: number; moat?: true; floodgate?: true; cistern?: true; bastion?: true; wall?: number; spikes?: number; watchFire?: true; manaWell?: true; banner?: number;
#       /** rank tricks */ moatAt?: number; moatUndertow?: true; floodN?: number; floodDisc?: number; cisternMana?: number; cisternDraw?: true; bastionPct?: number; regen?: number;
#       spikesN?: number; spikesBoss?: number; watchPct?: number; watchReach?: number; wellEvery?: number; bannerEquips?: true;
#       /** fire */ trench?: true; cinderTrap?: true; signalPyre?: true; vault?: number; sunAltar?: true; hearth?: true; quarry?: number;
#       /** seconds between Signal Pyre / Sun Altar / Ember Hearth pulses (default 20); Hearth's mana; Sun Altar's Stoke effect; Quarry Wall adds
#        *  unbroken Shield to the next one, up to this share of health; statuses a zone or Burst adds that power doesn't scale */
#       every?: number; hearthMana?: number; stokeX?: number; shieldKeep?: number; plusOn?: On;
#       /** earth: Grows (even face-down); a zone that Seeds enemies dying in it; ×burrowX on Burrowing enemies (they come up); Affinity per
#        *  growing card each wave; Seed Vault (sow n); Lookout Post (Burrowing come up in range, turrets in range +lookout) */
#       grows?: true; bank?: true; burrowX?: number; tithe?: number; seedVault?: number; lookout?: number; lookR?: number; wallOn?: On; seedCross?: true;
#       /** fused: armed at once; casts a spell once a wave; a second Trap on the same pad; an equip for every turret beside it */
#       armNow?: true; cast?: { name: string; pow: number }; also?: string; gives?: string };

# type Modes = NonNullable<SpellFx['choose']>;

static func tide_choice(dmg: float, seek_disc = null) -> Array:
	return [{ "label": "Take a Water turret from your deck", "seek": { "k": "turret", "el": "Water" }, "seekDisc": seek_disc }, { "label": "Take a Water spell from your deck", "seek": { "k": "spell", "el": "Water" }, "seekDisc": seek_disc }, { "label": ("Every Soaked enemy: " + J.s(dmg) + " damage"), "all": true, "soakedOnly": true, "dmg": dmg }]


static func stoke_choice(dmg: float, seek_disc = null) -> Array:
	return [{ "label": "Stoke 3× your next card", "stoke": true }, { "label": "Take a Fire turret from your deck", "seek": { "k": "turret", "el": "Fire" }, "seekDisc": seek_disc }, { "label": ("Every Burning enemy: " + J.s(dmg) + " damage"), "all": true, "burningOnly": true, "dmg": dmg }]


static func hedge_choice(hp: float, thorns: float) -> Array:
	return [{ "label": "Raise a hedge across the road", "hedge": { "hp": hp, "thorns": thorns } }, { "label": "Take a Trap from your deck", "seek": { "k": "fort" } }]


static func req_choice(seek_disc: float) -> Array:
	return [{ "label": "Take a turret from your deck", "seek": { "k": "turret" }, "seekDisc": seek_disc }, { "label": "Take a Trap from your deck", "seek": { "k": "fort" }, "seekDisc": seek_disc }, { "label": "Take a spell from your deck", "seek": { "k": "spell" }, "seekDisc": seek_disc }]


# a rank's effect multiplier (Traps that work at ×1.5 or ×2)
# type RankPow = { rp?: number };

## The cards of the first n realms (packs, the offer and the deck only show realms you've reached).
static func cards_in(realms: float) -> Array:
	return CARDS.filter(func(c): return ((not c.get("token")) and (not c.get("hero")) and (not (Siege.one_pace and newer(c))) and (REALMS.find(c.collection) < realms)))


## Cards the web game never had: its recordings know nothing of them.
static func newer(c: Dictionary) -> bool:
	return J.t(c.get("since")) or c.collection == "coldharrow"


## The cards that come with a hero who is bought.
static func of_hero(id: String) -> Array:
	return CARDS.filter(func(c): return c.get("hero") == id)


## Does a card count as this element (a fused card can count as two)?
static func has_el(name: String, el: String) -> bool:
	return (J.g(CARD.get(name), "element") == el) or (J.g(CARD.get(name), "element2") == el)


## What a card looks and sounds like. Coldharrow's cards are Water, but of ice.
static func look(name: String) -> String:
	var c = CARD.get(name)
	return "Frost" if J.g(c, "collection") == "coldharrow" and J.g(c, "element") == "Water" else element_of(name)


static func is_water(name: String) -> bool:
	return has_el(name, "Water")


static func element_of(name: String) -> String:
	return J.nn(J.g(CARD.get(name), "element"), "Neutral")


## A damage spell: it hits for damage itself, over time (rain) or per Affinity (what Standing Orders holds back).
static func deals_damage(f) -> bool:
	return (J.g(f, "k") == "spell") and (not (not ((f.get("dmg") or (f.get("rain") != null)) or f.get("perAff") or f.get("muster"))))


# ---------------- ranks (SPEC Appendix C) ----------------
# What changes at rank 2 and rank 3, as patches over the rank 1 numbers (rank 3 builds on rank 2), plus cost changes.
# type Patch = Record<string, unknown>;

## A card's behaviour at a rank (1 to 3).
static func ranked_fx(name: String, rank = null):
	if rank == null: rank = 1.0
	return J.nnf(J.at(RANKED.get(name) if Siege.one_pace or not Fire.cards.has(name) else Fire.cards[name], (maxf(1.0, minf(3.0, rank)) - 1.0)), func(): return FX.get(name))


## A card's printed cost at a rank.
static func ranked_cost(name: String, rank = null):
	if rank == null: rank = 1.0
	var base = J.g(CARD.get(name), "cost")
	if (J.eq(base, "X")) or (base == null):
		return base
	var c = RANK_COST.get(name)
	if not (c != null):
		return base
	return J.nn(((J.at(c, 1.0) if J.at(c, 1.0) != null else J.at(c, 0.0)) if (rank >= 3.0) else (J.at(c, 0.0) if (rank >= 2.0) else null)), base)


