class_name Effects
## The levers that deed perks, skills, research, mutations and relics move for a whole siege (`s.eff`). What only one skill does
## is asked for by name where it happens.

const FOE_SENSE := 0.1  ## more damage against a foe whose last tier was claimed

## What deeds give, by id.
static var PERKS := {
	"startMana": { "name": "Early Muster", "text": "You start each siege with 1 more ◆.", "add": func(e): e.startMana += 1.0 },
	"firstSpellFree": { "name": "First Words", "text": "Your first spell each siege costs 0.", "add": func(e): e.firstSpellFree = true },
	"openTurrets3": { "name": "Ready Engines", "text": "Your first hand each siege has 3 cheap turrets instead of 2.", "add": func(e): e.openTurrets += 1.0 },
	"fortMergeDur": { "name": "Mason's Mortar", "text": "Each level above 1 makes a Trap or Monument 36% stronger "
		+ "instead of 30%.", "add": func(e): e.fortLevel += 0.2 },
	"soakLonger": { "name": "Deep Drench", "text": "Soak from turrets and Traps lasts 1s longer.", "add": func(e): e.soakSecs += 1.0 },
	"bossDrag": { "name": "Heavy Tides", "text": "Bosses arrive with Drag 1.", "add": func(e): e.bossEnter.drag = e.bossEnter.get("drag", 0.0) + 1.0 },
	"heirHand": { "name": "Well Taught", "text": "Your first hand each siege has 1 more card.", "add": func(e): e.openHand += 1.0 },
	"steamSpread": { "name": "Scalding Mist", "text": "The burst of the Burn and Soak Reaction reaches 50% further.", "add": func(e): e.steamSpread += 0.5 },
}


static func boot() -> void: pass


## Every lever at "no change".
static func no_eff() -> Dictionary:
	return {
		"startMana": 0.0,
		"openHand": 0.0,
		"openTurrets": 0.0,  # cheap turrets in the first hand, on top of 2
		"firstSpellFree": false,
		"soakSecs": 0.0,  # Soak from turrets and Traps lasts longer
		"bossEnter": {},  # statuses bosses arrive with
		"dmgVsFoe": {},  # damage × against a foe id
		"fortLevel": 0.0,  # a level of a Trap gives so much more
		"steamSpread": 0.0,  # extra share of a Steam burst's reach
		"manaMax": 0.0,
		"manaPerWave": 0.0,
		"drawPerWave": 0.0,
		"padPicks": 0.0,  # extra pads, free ones
		"salvMana": 1.0,  # mana a discard gives
		"lives": 0.0,
		"heroHp": 1.0,
		"heroDmg": 1.0,
		"towerDmg": 1.0,
		"towerRate": 1.0,
		"towerHp": 1.0,
		"spellDmg": 1.0,
		"dmgAll": 1.0,
		"xp": 1.0,
		"embers": 1.0,
		"statusPow": 1.0,  # strength of statuses ×
		"autoRate": 1.0,
		"bareTowerDmg": 1.0,  # damage of a turret without equips ×
		"tax": { "turret": 0.0, "spell": 0.0, "fort": 0.0, "equip": 0.0 },  # cost by type of card
		"firstTowerDisc": 0.0,  # the first turret each wave costs less
		"drawEvery": 0.0,  # every nth wave call draws 1 more (0 = off)
		"rangeAdd": 0.0,
		"fortDmg": 1.0,  # strength of Traps and Monuments ×
		"vsSwift": 1.0,
		"heroSoak": 0.0,
		"volleyEvery": 0.0,  # every nth volley has a shot more (0 = off)
		"echoHalf": 0.0,  # the first spell each wave is cast again at this power (0 = off)
		"mergeRefund": 0.0,  # mana back for a turret's level
		"affDraw": 0.0,  # cards for every 10 Affinity
		"dragDps": 0.0,  # damage a second for each stack of Drag
		"earlyMana": 0.0,  # mana for a wave called early
		"randFree": false,  # each wave a random card in hand costs 0
		"burnPass": 0.0,  # Burn an enemy passes on at death
		"flaskSlots": 0.0,
		"fortTaken": 1.0,
		"topTowerRate": 1.0,  # fire rate × of the turret that cost most
		"otherTowers": 1.0,  # damage × of all other turrets
		"firstCardTax": 0.0,  # what a wave's first card costs more
		"astrayEvery": 0.0,  # seconds (0 = off): the enemy in front gets lost
		"gulpEvery": 0.0,  # the gate swallows one
		"chainEvery": 0.0,  # the strongest is chained
		"killDraw": 0.0,  # every nth kill draws a card
		"surgePull": 0.0,  # Undertow for all when a surge comes
		"freshRate": 0.0,  # seconds a new turret shoots twice as fast
		"burstGlass": 0.0,  # share of a beaten enemy's health that cuts those beside it
		"spellTwice": 0.0,  # every nth spell is cast twice
		"heroPack": 1.0,  # damage × of a hero in a crowd
		"bestDmg": 1.0,  # damage × of the strongest turret
		"besideDmg": 1.0,  # damage × of a turret with another one beside it
		"crowBack": 0.0,  # every nth card you play brings one back
		"trapFast": 1.0,  # how much sooner Traps are ready again
		"hedgeEvery": 0.0,  # seconds: a hedge of your own
		"heroBack": 0.0,  # a knocked-out hero is back at once
		"snowEvery": 0.0,  # snow holds everyone
		"noArmour": false,  # shots go through Armour
		"pulledUp": 0.0,  # a turret that falls is pulled back up
		"drawSecs": 0.0,  # a card more
		"freeEvery": 0.0,  # every nth wave all cards in hand cost 0 (0 = off)
	}


## A saved siege's levers, filled up with those that came since.
static func fill_eff(e: Variant) -> Dictionary:
	var d := no_eff()
	return J.mix([d, e, { "tax": J.mix([d.tax, J.g(e, "tax")]) }])


## What these perks and Foe-senses give together; unknown ones give nothing.
static func effects_of(perks: Array, foe_sense := []) -> Dictionary:
	var e := no_eff()
	for p in perks: if PERKS.has(p): PERKS[p].add.call(e)
	for f in foe_sense: e.dmgVsFoe[f] = e.dmgVsFoe.get(f, 1.0) + FOE_SENSE
	return e


## Adds what skills, research and mutations give.
static func skill_effects(e: Dictionary, sk: Dictionary, rs: Dictionary, lines: Array) -> Dictionary:
	if sk.get("Deep Coffers"): e.manaMax += 1.0
	if sk.get("Banked Coals"):
		e.manaMax += 2.0
		e.salvMana = 0.0
	if sk.get("Steady Hand"): e.openHand += 2.0
	if sk.get("Wellspring"): e.manaPerWave += 1.0
	if sk.get("Hoarder"):
		e.manaPerWave -= 1.0
		e.drawPerWave += 1.0
	for n in ["Wide Walls", "Bulwark Doctrine", "Glass Bastion"]: if sk.get(n): e.padPicks += 1.0
	if sk.get("Iron Discipline"):
		e.tax.spell += 1.0
		e.towerRate *= 1.5
	if sk.get("Bulwark Doctrine"): e.tax.fort += 1.0
	if sk.get("Glass Bastion"): e.tax.turret += 1.0
	if sk.get("Glass Hands"):
		e.tax.equip -= 1.0
		e.bareTowerDmg *= 0.8
	if sk.get("Pyromancer's Pact"): e.towerRate *= 0.75
	if sk.get("Tidecaller's Oath"): e.towerDmg *= 0.5
	for p in Meta.PROJECTS:
		if p.get("lever") == "lives": e.lives += p.step * rs.get(p.name, 0.0)
		elif p.get("lever"): e[p.lever] *= Meta.research_mult(rs, p.name)
	if lines.has("Iron Will"): e.lives += 10.0
	if lines.has("Last Stand"): e.lives -= 2.0
	if lines.has("Slow Burn"): e.xp *= 0.9
	if lines.has("Spark-Hungry"): e.embers *= 1.25
	return e
