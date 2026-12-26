class_name Effects
# Effects (Chronicle spec §8, Spoils spec §B7): one place that turns perks into siege changes. Sources: the Chronicle's
# claimed deed perks and Foe-sense, skills, research and bloodlines (skillEffects), and heirlooms won mid-siege (Spoils).
# Shared levers live here as plain numbers; a skill's one-off trick (Twin Crowns, Sunforged and the like) stays a named
# check where it happens, because nothing else shares it.

## Deed perks (spec §4.3): tricks, not plain percentages.
static var PERKS: Dictionary
## Foe-sense: tier V of a foe gives +10% damage against it.
static var FOE_SENSE: float

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	PERKS = {
		"startMana": { "name": "Early Muster", "text": "Start each siege with +1 ◆.", "add": func(e): e.startMana += 1.0 },
		"firstSpellFree": { "name": "First Words", "text": "Your first spell each siege costs 0.", "add": func(e): e.firstSpellFree = true },
		"openTurrets3": { "name": "Ready Engines", "text": "Your first hand each siege has 3 cheap turrets instead of 2.", "add": func(e): e.openTurrets += 1.0 },
		"fortMergeDur": { "name": "Mason's Mortar", "text": "Levelling up a Trap or Monument also adds 20% more waves.", "add": func(e): e.fortMergeDur += 0.2 },
		"soakLonger": { "name": "Deep Drench", "text": "Soak from turrets and Traps lasts 1s longer.", "add": func(e): e.soakSecs += 1.0 },
		"bossDrag": { "name": "Heavy Tides", "text": "Bosses arrive with Drag 1.", "add": func(e): e.bossEnter.drag = ((e.bossEnter.get("drag") if e.bossEnter.get("drag") != null else 0.0) + 1.0) },
		"heirHand": { "name": "Well Taught", "text": "Your first hand each siege has 1 more card.", "add": func(e): e.openHand += 1.0 },
		"steamSpread": { "name": "Scalding Mist", "text": "The burst of the Burn and Soak Reaction reaches 50% further.", "add": func(e): e.steamSpread += 0.5 },
	}
	FOE_SENSE = 0.1


# type Kind = 'turret' | 'spell' | 'fort' | 'equip';

# export type Eff = {
#   /** extra mana at siege start */ startMana: number;
#   /** extra cards in the opening hand */ openHand: number;
#   /** extra cheap turrets guaranteed in the opening hand (base 2) */ openTurrets: number;
#   /** the first spell each siege costs 0 */ firstSpellFree: boolean;
#   /** extra seconds on Soak from towers and forts */ soakSecs: number;
#   /** statuses bosses carry when they arrive */ bossEnter: Partial<Record<Status, number>>;
#   /** damage multiplier against a foe id (Foe-sense) */ dmgVsFoe: Record<string, number>;
#   /** a fort merge also adds this share of its full duration */ fortMergeDur: number;
#   /** extra share of a Steam burst's reach */ steamSpread: number;
#   // ---- shared levers (skills, research, bloodlines, heirlooms) ----
#   /** max mana + */ manaMax: number; /** mana per wave call + */ manaPerWave: number; /** cards per wave call + */ drawPerWave: number;
#   /** extra build sites to open */ padPicks: number; /** mana a salvage gives (0: none, Banked Coals) */ salvMana: number;
#   /** multipliers: fortress health, hero health, hero damage, tower damage, tower fire rate, tower health, spell damage, all damage */
#   fortHp: number; heroHp: number; heroDmg: number; towerDmg: number; towerRate: number; towerHp: number; spellDmg: number; dmgAll: number;
#   /** XP, Sparks, status strength (Alchemy), autoplay speed */ xp: number; embers: number; statusPow: number; autoRate: number;
#   /** damage of a tower with no equips × (Glass Hands) */ bareTowerDmg: number;
#   /** cost change by card type (+ tax, − discount) */ tax: Record<Kind, number>;
#   // ---- heirloom tricks (Spoils) ----
#   /** the first tower each wave costs this much less */ firstTowerDisc: number;
#   /** every Nth call draws 1 extra card (0 off) */ drawEvery: number;
#   /** towers +N range units */ rangeAdd: number; /** fort duration × */ fortDur: number;
#   /** damage vs Swift × */ vsSwift: number; /** hero attacks Soak N */ heroSoak: number;
#   /** single-target towers fire an extra shot every Nth volley (0 off) */ volleyEvery: number;
#   /** the first spell each wave is cast again at this power (0 off) */ echoHalf: number;
#   /** merging a tower refunds N mana */ mergeRefund: number; /** every 10 Affinity also draws N */ affDraw: number;
#   /** Drag deals N damage per stack per second */ dragDps: number; /** calling early (field not clear) gives +N mana */ earlyMana: number;
#   /** each wave one random card in hand costs 0 */ randFree: boolean; /** Burning enemies pass N Burn on death */ burnPass: number;
#   /** extra flask slots */ flaskSlots: number; /** fortress damage taken × */ fortTaken: number;
#   /** the highest-cost tower fires × faster; the others deal × */ topTowerRate: number; otherTowers: number;
#   /** forts never crumble */ fortsForever: boolean; /** every Nth wave every card in hand costs 0 (0 off) */ freeEvery: number;
#   /** no wave skips this siege */ noSkip: boolean;
# };

# The plain multipliers (1 = no change) a research project can raise.
# type Lever = 'fortHp' | 'heroHp' | 'heroDmg' | 'towerDmg' | 'towerRate' | 'towerHp' | 'spellDmg' | 'dmgAll' | 'xp' | 'embers' | 'statusPow' | 'autoRate';

static func no_eff() -> Dictionary:
	return {
		"startMana": 0.0,
		"openHand": 0.0,
		"openTurrets": 0.0,
		"firstSpellFree": false,
		"soakSecs": 0.0,
		"bossEnter": {},
		"dmgVsFoe": {},
		"fortMergeDur": 0.0,
		"steamSpread": 0.0,
		"manaMax": 0.0,
		"manaPerWave": 0.0,
		"drawPerWave": 0.0,
		"padPicks": 0.0,
		"salvMana": 1.0,
		"fortHp": 1.0,
		"heroHp": 1.0,
		"heroDmg": 1.0,
		"towerDmg": 1.0,
		"towerRate": 1.0,
		"towerHp": 1.0,
		"spellDmg": 1.0,
		"dmgAll": 1.0,
		"xp": 1.0,
		"embers": 1.0,
		"statusPow": 1.0,
		"autoRate": 1.0,
		"bareTowerDmg": 1.0,
		"tax": { "turret": 0.0, "spell": 0.0, "fort": 0.0, "equip": 0.0 },
		"firstTowerDisc": 0.0,
		"drawEvery": 0.0,
		"rangeAdd": 0.0,
		"fortDur": 1.0,
		"vsSwift": 1.0,
		"heroSoak": 0.0,
		"volleyEvery": 0.0,
		"echoHalf": 0.0,
		"mergeRefund": 0.0,
		"affDraw": 0.0,
		"dragDps": 0.0,
		"earlyMana": 0.0,
		"randFree": false,
		"burnPass": 0.0,
		"flaskSlots": 0.0,
		"fortTaken": 1.0,
		"topTowerRate": 1.0,
		"otherTowers": 1.0,
		"fortsForever": false,
		"freeEvery": 0.0,
		"noSkip": false,
	}


## Fill fields a saved siege's effects were made without (they were saved before a field existed).
static func fill_eff(e) -> Dictionary:
	var d: Dictionary = no_eff()
	return J.mix([d, e, { "tax": J.mix([d.tax, J.nn(J.g(e, "tax"), {})]) }])


# type Perk = { name: string; text: string; add: (e: Eff) => void };

## Combine perk ids (unknown ids are ignored) and Foe-sense foe ids.
static func effects_of(perks: Array, foe_sense = null) -> Dictionary:
	if foe_sense == null: foe_sense = []
	var e: Dictionary = no_eff()
	for p in perks:
		J.call_if(J.g(PERKS.get(p), "add"), [e])
	for f in foe_sense:
		e.dmgVsFoe[f] = (e.dmgVsFoe.get(f) if e.dmgVsFoe.get(f) != null else 1.0) + FOE_SENSE
	return e


## Skills, research and bloodlines: their shared levers (spec §B7 "Effects migration").
static func skill_effects(e: Dictionary, sk: Dictionary, rs: Dictionary, lines: Array) -> Dictionary:
	var has: Callable = func(n: String): return lines.has(n)
	# skills
	if sk.get("Deep Coffers"):
		e.manaMax += 1.0
	if sk.get("Banked Coals"):
		e.manaMax += 2.0
		e.salvMana = 0.0
	if sk.get("Steady Hand"):
		e.openHand += 2.0
	if sk.get("Wellspring"):
		e.manaPerWave += 1.0
	if sk.get("Hoarder"):
		e.manaPerWave -= 1.0
		e.drawPerWave += 1.0
	for n in ["Wide Walls", "Bulwark Doctrine", "Glass Bastion"]:
		if sk.get(n):
			e.padPicks += 1.0
	if sk.get("Iron Discipline"):
		e.tax.spell += 1.0
		e.towerRate *= 1.5
	if sk.get("Bulwark Doctrine"):
		e.tax.fort += 1.0
	if sk.get("Glass Bastion"):
		e.tax.turret += 1.0
	if sk.get("Glass Hands"):
		e.tax.equip -= 1.0
		e.bareTowerDmg *= 0.8
	if sk.get("Pyromancer's Pact"):
		e.towerRate *= 0.75
	if sk.get("Tidecaller's Oath"):
		e.towerDmg *= 0.5
	# research: each project with a lever multiplies it (data/research.json holds the numbers)
	for p in Meta.PROJECTS:
		if p.get("lever"):
			e[p.get("lever")] *= Meta.research_mult(rs, p.name)
	# bloodlines
	if has.call("Iron Will"):
		e.fortHp *= 1.5
	if has.call("Last Stand"):
		e.fortHp *= 0.9
	if has.call("Slow Burn"):
		e.xp *= 0.9
	if has.call("Spark-Hungry"):
		e.embers *= 1.25
	return e


