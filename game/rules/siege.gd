class_name Siege
# One siege: a fresh castle from wave 1 until the fortress falls. Fixed steps and seeded, so it can be replayed.

static var cur_aim = null  ## where the spell being cast was dropped (null: aimed automatically)
static var cur_pick := {}  ## the pick of the spell being cast
static var cur_pad := -1.0  ## the pad a Reflex answers for
static var src_uid := 0.0  ## the tower dealing damage now, for the damage count in its popover (set every tick, not saved)
static var harvesting := false  ## Early Harvest's mana may overflow into another Harvest; that one only counts
static var swelling := false  ## a Cistern's mana may overflow into another Swell; that one doesn't refill the Cistern
static var cover_memo := {}  ## what pad_cover has worked out

## What a Trap without equips has of them.
const NO_GEAR := { "dmg": 1.0, "on": {}, "rate": 1.0, "reach": 0.0, "critEvery": 0.0, "critMult": 2.0, "under": 0.0, "vsDrag": 0.0,
	"vsSoak": 0.0, "vsThorn": 0.0, "vsBurn": 0.0, "heat": false, "noOverheat": false, "heatFast": 1.0, "heatTop": 1.0 }
## Turrets of low Threat: enemies turn to others first. Evo.boot() adds the evolved ones, here and to the walls.
static var LOW := J.set_of(["Ballista", "Leviathan Ballista", "Trebuchet", "Catapult", "Scorchbolt", "Siege Mortar", "Glass Obelisk",
	"Furnace Mortar", "The Warwolf", "Snow Mortar", "Frost Lance", "Blast Crew", "Motherlode"])
## Walls are rubble across the road: unbreakable, enemies climb over them slowly and get hurt.
static var WALLS := J.set_of(["Stone Wall", "Quarry Wall", "Drowned Bastion", "Sinking Sand", "Thorn Hedge", "Loose Scree"])
const RESIST := ["", "Water", "Fire", ""]  ## the element each realm resists, mainly on bosses
const REALM_LEN := 100.0
## Bosses by realm: the four mini-bosses take turns every 10 waves, "0" is the realm boss at every REALM_LEN waves.
const BOSSES := [{
	"10": { "name": "Skerrow", "hp": 8.0, "swift": true },
	"20": { "name": "Barnacus", "hp": 12.0 },
	"30": { "name": "Hullgrim", "hp": 10.0, "armoured": true },
	"40": { "name": "Skerrow's Brood", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "Drownmother", "hp": 20.0, "swift": true },
}, {
	"10": { "name": "Sirocco", "hp": 8.0, "swift": true },
	"20": { "name": "Shardmaw", "hp": 12.0, "shatter": 4.0 },
	"30": { "name": "Vitrex", "hp": 10.0, "armoured": true },
	"40": { "name": "Sirocco's Pack", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "Solmara", "hp": 20.0, "swift": true },
}, {
	"10": { "name": "The Yoke", "hp": 6.0, "n": 2.0 },
	"20": { "name": "The Tattered Man", "hp": 12.0 },
	"30": { "name": "Coulter the Ploughman", "hp": 10.0, "armoured": true },
	"40": { "name": "The Gleaners", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "The Hayward", "hp": 20.0 },
}, {
	"10": { "name": "The Cage", "hp": 8.0 },
	"20": { "name": "The Drift", "hp": 12.0 },
	"30": { "name": "Auger", "hp": 10.0, "armoured": true },
	"40": { "name": "The Day Shift", "hp": 5.0, "n": 3.0 },
	"0": { "name": "The Pitreeve", "hp": 20.0 },
}]
const REALM_BOSS := ["Drownmother", "Solmara", "The Hayward", "The Pitreeve"]
const BOT_PLAYS := 40.0  ## cards the bot plays in one think at most: some free cards bring each other back forever
const NOWHERE := -1e9  ## the score of a pad that a card cannot stand on


# ---------------- save / resume ----------------
## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped).
static func save_siege(s: Dictionary) -> String:
	return J.json(J.mix([s, { "r": { "seed": s.r.seed, "state": s.r.state() }, "fx": [] }]))


static func load_siege(json: String):
	var o = J.parse(json)
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if o.over or not o.wave is float or o.r == null or not o.slots is Array or not o.back is Array or o.slots.size() != o.back.size(): return null
	if o.slots.any(func(t): return t != null and not t.hp is float): return null
	# what sieges got after this one was saved starts as in a new siege
	var fresh := new_siege({ "seed": 1.0, "level": o.get("level", 1.0), "hero": false, "deck": [] })
	fresh.padIds = range(o.slots.size()).map(func(i): return float(i))
	fresh.manaBase = o.get("manaMax", fresh.manaBase)
	for k in fresh: if not o.has(k): o[k] = fresh[k]
	var s: Dictionary = J.mix([o, { "r": Rng.new(o.r.seed, o.r.state), "fx": [] }])
	# fused cards are known by their names: register the ones this siege holds
	var held: Array = s.hand + s.deck + s.discard
	for x in s.slots + s.back: if x != null: held += [x.card] + x.get("equips", x.get("gear", []))
	for c in held: if Fusion.is_fused(c.name): learn_fusion(s, c.name)
	if s.affEl == "Frost": s.affEl = "Water"  # an element of its own in some saves
	s.handMax = Num.N.handMax
	s.eff = Effects.fill_eff(s.eff)
	s.sp = J.mix([Spoils.new_sp(), s.sp])
	refill_plans(s)
	return s


# ---------------- setup ----------------
## A new castle with its opening hand. `o` says who fights: "seed", "level", "deck", "hero", and what the dynasty brings along.
static func new_siege(o: Dictionary) -> Dictionary:
	var s := _blank(o)
	var map: Dictionary = RealmMap.map_of(s.realm)
	s.padIds = map.start.duplicate()
	s.slots = s.padIds.map(func(_id): return null)
	s.back = s.slots.duplicate()
	if o.get("omen"): Omens.begin(s, o.omen, o.get("ahead", 1.0))
	Effects.skill_effects(s.eff, s.sk, s.rs, s.lines)  # skills, research and bloodlines join the Chronicle's perks
	Omens.effects(s)
	Prizes.bring(s, J.arr(o.get("relics")))
	s.padPicks = minf(map.sites.size() - map.start.size(), s.eff.padPicks)
	_strengthen(s, o)
	s.deck = shuffle(s, o.deck.map(func(name: String): return inst(s, name)))
	if has_line(s, "Wild Spark"): _spark(s, J.once(o.deck))
	_cheap_first(s)
	for k in ceili(s.sk.get("Firm Foundations", 0.0)): _found(s)
	if has_line(s, "Old Habits"): _old_habit(s)
	for i in ceili(Num.N.openHand + s.eff.openHand): draw_one(s)
	s.mana += s.eff.startMana
	s.aheadTo = maxf(1.0, o.get("ahead", 1.0))
	Spoils.opening_draft(s)
	refill_plans(s)
	return s


## Every field of a siege. All are plain values that a save keeps, except "r" and "fx"; numbers are floats, always.
static func _blank(o: Dictionary) -> Dictionary:
	var hero_hp: float = Num.N.heroHp0 * J.pw(Num.N.fortPerLevel, o.level)
	var eff: Dictionary = Effects.fill_eff(o.get("eff"))
	return {
		# time and chance
		"t": 0.0,  ## seconds fought
		"r": Rng.new(o.seed),
		"uid": 1.0,  ## the next card's number
		"eid": 1.0,  ## the next enemy's
		"fx": [],  ## what happened, for the screen to show and clear
		"over": false,
		"autoplay": J.t(o.get("autoplay")),
		"autoT": 0.0,  ## seconds since autoplay last played
		"cantFall": false,  ## testers only
		# who fights
		"realm": o.get("realm", 0.0),
		"level": o.level,
		"heroId": J.nn(o.get("heroId"), "tallow"),
		"lines": J.copy(o.get("bloodlines", [])),
		"ranks": J.mix([o.get("ranks", {})]),
		"sk": J.mix([o.get("skills", {})]),
		"rs": J.mix([o.get("research", {})]),
		"gave": null,  ## the skills whose gifts at the start were given, once study() has looked
		"effBase": eff,  ## the Chronicle's perks alone
		"eff": eff.duplicate(true),  ## what all perks, skills, research and relics add up to
		"xpMult": o.get("xpMult", 1.0),
		"mult": Num.dmg_mult(o.level),  ## all damage is times this
		"fortMult": 1.0,  ## all health of the fortress and of what is built
		"omen": "",
		"om": {},  ## what the Omen keeps
		"sp": Spoils.new_sp(o.get("spoils")),
		"wild": null,  ## Wild Spark's two cards: "up" and "down"
		# the fortress and the hero
		"fort": { "hp": 0.0, "max": 0.0, "shield": 0.0 },
		"fortWas": 0.0,  ## its health a tick ago
		"alarmUntil": -1.0,
		"risen": false,  ## Phoenix Rite has saved it
		"hero": { "on": o.hero, "hp": hero_hp, "max": hero_hp, "swing": 0.0, "homeUntil": -1.0, "out": 0.0, "soaks": 0.0, "sweeps": 0.0, "x": 0.5,
			"y": Num.N.heroAt },
		"heroBoost": 1.0,
		"heroBoostUntil": -1.0,
		"heroFocus": { "id": -1.0, "n": 0.0, "lobs": 0.0 },  ## Brask's target
		# cards
		"hand": [],
		"handMax": Num.N.handMax,
		"deck": [],  ## the top is its end
		"discard": [],
		"shuffleWave": -1.0,  ## the wave in which the discard pile was last shuffled in
		"salvWave": -1.0,
		"freshWave": -1.0,  ## Fresh Orders
		"plays": 0.0,
		"recent": [],  ## the last 12 cards
		"lastKind": "",  ## Two Banners: the type of the last card
		"lastLost": "",  ## the last turret that fell
		"onceW": {},  ## the wave in which a card did what it does once a wave
		"reflexW": -1.0,
		"trapsArmed": false,
		# mana, and what the next card costs or gets
		"mana": Num.N.startMana,
		"manaMax": Num.N.manaMax,
		"manaBase": Num.N.manaMax,  ## the most mana before what is built adds to it
		"nextDisc": 0.0,
		"nextDiscLeft": 0.0,  ## how many cards that is for
		"nextTurretDisc": 0.0,
		"quick": 0.0,  ## cards that cost 1 less, left
		"stoke": 0.0,
		"blaze": 0.0,
		"blazes": 0.0,
		"fuel": 0.0,  ## Fire cards that Fuel the Pyre pays for
		"fallow": 0.0,  ## cards Fallow Field draws at the next call
		# Affinity
		"aff": 0.0,
		"affEl": "",
		"affOther": 0.0,  ## the other element's, with two moons
		"affMax": 0.0,
		"hold": false,  ## nothing may spend it
		"swells": 0.0,
		"tide": 0.0,  ## gained towards the next Swell, with a Moonwheel
		"spent": 0.0,
		"spentOther": 0.0,
		"spentAt": -99.0,
		"spends": [],  ## the last 20 s of it
		"snaps": 0.0,  ## Cold Snaps that wait
		# spells
		"chain": 0.0,
		"chainEl": "",
		"chainDrawW": -1.0,
		"firstSpellW": -1.0,
		"spell0": false,  ## one was cast this wave
		"spellsCast": 0.0,
		"echoWave": -1.0,
		"echoNext": 0.0,  ## Long Echo: how often the next aimed spell lands again
		"later": [],  ## echoes on their way
		"surge": 0.0,
		"surgeWave": -1.0,
		"hornUntil": -1.0,
		"hornRate": 1.5,
		"gauge": null,
		"soakPaid": { "w": -1.0, "n": 0.0 },
		"rains": [],
		"lasting": [],  ## spells that work for some waves
		"walk": [],  ## statuses that enemies walk in with
		"matches": [],
		"fires": [],
		"patches": [],  ## thorns on the road
		"ownHedge": null,
		"hedge": null,  ## the Hayward's
		"roads": {},  ## ice, by path
		"midIce": -1.0,
		# the board
		"padIds": [],  ## the site of each pad
		"padPicks": 0.0,  ## sites the player may still open
		"slots": [],  ## the turret on each pad, or null
		"back": [],  ## the Trap or Monument on each pad, or null
		"lobs": [],  ## shots in the air
		"src": "other",  ## who deals damage now, for dmgBy
		"srcCard": "",
		"dmgBy": {},
		# waves
		"wave": 0.0,
		"start": 1.0,
		"aheadTo": 1.0,  ## the wave it may skip to
		"ahead": null,  ## a head start: "to", the waves "paid" and the "draws" left
		"askOmen": false,  ## the screen asks for an Omen first
		"queue": [],  ## enemies on their way
		"batch": { "total": 0.0 },  ## the wave called last
		"enemies": [],
		"road": {},  ## the walking each wave had before it when called
		"wg": {},  ## what each wave on the road has earned, paid when it is cleared
		"plan": null,  ## the next wave's signs
		"plans": [],  ## and those of some after it
		"ropes": 0.0,
		"kills": 0.0,
		"bossKills": [],
		"xp": 0.0,
		"embers": 0.0,
		"led": {},  ## counts for the Chronicle
		# marks that tell older saves apart
		"fortSecs": true,
		"trapWaves": true,
		"eqStoke": true,
		"effV": 3.0,
	}


## Skills, Heritage and the level make mana, fortress and hero stronger.
static func _strengthen(s: Dictionary, o: Dictionary) -> void:
	var rebirths: float = o.get("rebirths", 0.0)
	s.mult *= J.pw(Num.heritage_dmg(), rebirths)
	s.manaBase = Num.N.manaMax + s.eff.manaMax
	s.manaMax = s.manaBase * Omens.purse(s)
	s.fortMult = s.eff.fortHp * J.pw(Num.heritage_hp(), rebirths)
	s.fort.hp = J.rnd(Num.fort_max(o.level) * s.fortMult)
	s.fort.max = s.fort.hp
	var brask: bool = s.heroId == "brask"
	s.hero.hp = s.hero.max * s.eff.heroHp * J.pw(Num.heritage_hp(), rebirths) * (Num.N.braskHp if brask else Heroes.HEALTH[s.heroId])
	s.hero.max = s.hero.hp
	if brask: s.hero.y = Num.N.braskAt
	s.hero.before = o.get("heroDeeds", 0.0)
	s.hero.done = 0.0
	Heroes.home(s)
	Heroes.pack(s, o.get("kit", []))
	if s.sk.get("Kindled Start"): s.mana = s.manaBase + 3.0
	if s.sk.get("Quick Hands"): s.quick = 3.0


## Wild Spark (bloodline): one card in the deck has double effect this siege, another half.
static func _spark(s: Dictionary, names: Array) -> void:
	if names.size() < 2: return
	var up: float = s.r.pick(names.size())
	var down: float = s.r.pick(names.size() - 1.0)
	if down >= up: down += 1.0
	s.wild = { "up": names[up], "down": names[down] }


## A turret's cost, null for other cards and for an X.
static func _turret_cost(s: Dictionary, c: Dictionary):
	var cost = Cards.CARD.get(c.name, {}).get("cost")
	return cost if cost is float and fx_of(s, c.name).get("k") == "turret" else null


## The opening hand always holds two cheap turrets: they go to the top of the deck.
static func _cheap_first(s: Dictionary) -> void:
	for done in ceili(2.0 + s.eff.openTurrets):
		for i in s.deck.size() - done:
			var cost = _turret_cost(s, s.deck[i])
			if cost != null and cost <= 3.0:
				s.deck.append(s.deck.pop_at(i))
				break


## Firm Foundations: the cheapest turret in the deck starts built.
static func _found(s: Dictionary) -> void:
	var best := -1
	var least := INF
	for i in s.deck.size():
		var cost = _turret_cost(s, s.deck[i])
		if cost != null and cost < least:
			least = cost
			best = i
	var pad := free_pad(s)
	if best >= 0 and pad >= 0.0: _stand(s, pad, s.deck.pop_at(best), least)


## Old Habits (bloodline): one random turret, Trap or Monument from the deck starts built.
static func _old_habit(s: Dictionary) -> void:
	var those: Array = range(s.deck.size()).filter(func(i): return _turret_cost(s, s.deck[i]) != null or fx_of(s, s.deck[i].name).get("k") == "fort")
	if not those: return
	var c: Dictionary = s.deck.pop_at(those[s.r.pick(those.size())])
	var pad: float = J.find_ixi(s.slots, func(t, i: float): return t == null and s.back[i] == null and fits(s, c.name, i))
	if pad < 0.0: return
	if fx_of(s, c.name).k == "turret":
		_stand(s, pad, c, _turret_cost(s, c))
	else:
		s.back[pad] = mk_fort(s, c, true)
		forts_changed(s)


static func has_line(s: Dictionary, name: String) -> bool:
	return s.lines.has(name)


## Skills, research and card ranks as they are now, for the siege that is being fought. What a skill gives only at the start
## of a siege (cards, mana, a built turret, a pad) it gives once now; learning it again after a reset gives it no second time.
static func study(s: Dictionary, skills: Dictionary, research: Dictionary, ranks: Dictionary, chronicle: Dictionary) -> void:
	if s.over or (s.sk == skills and s.rs == research and s.ranks == ranks): return
	var was: Dictionary = s.eff
	var walls := _walls(s)
	if s.gave == null: s.gave = J.mix([s.sk])
	if not s.has("effBase"): s.effBase = Effects.fill_eff(chronicle)
	s.sk = J.mix([skills])
	s.rs = J.mix([research])
	s.ranks = J.mix([ranks])
	s.eff = Effects.fill_eff(s.effBase.duplicate(true))
	Effects.skill_effects(s.eff, s.sk, s.rs, s.lines)
	Omens.effects(s)
	for id in s.sp.heirs: Spoils.put_on(s.eff, id)
	# mana, pads, and the health of the fortress, the hero and the turrets
	s.manaBase += s.eff.manaMax - was.manaMax
	forts_changed(s)
	var map0: Dictionary = RealmMap.map_of(s.realm)
	s.padPicks = clampf(s.eff.padPicks - (s.padIds.size() - map0.start.size()), 0.0, map0.sites.size() - s.padIds.size())
	var more: float = s.eff.fortHp / was.fortHp
	s.fortMult *= more
	var top: float = J.rnd((s.fort.max - walls) * more) + _walls(s)
	s.fort.hp = clampf(s.fort.hp + maxf(0.0, top - s.fort.max), minf(1.0, s.fort.hp), top)
	s.fort.max = top
	for k in ["max", "hp"]: s.hero[k] *= s.eff.heroHp / was.heroHp
	for t in s.slots:
		if t == null: continue
		var part: float = t.hp / t.max
		rehp(s, t)
		t.hp = t.max * part
	# what a skill gives at the start of a siege
	var fresh := func(n: String) -> float:
		var more_now: float = maxf(0.0, s.sk.get(n, 0.0) - s.gave.get(n, 0.0))
		s.gave[n] = maxf(s.sk.get(n, 0.0), s.gave.get(n, 0.0))
		return more_now
	if fresh.call("Steady Hand"): for i in 2: if s.hand.size() < s.handMax: draw_one(s)
	if fresh.call("Kindled Start"): s.mana = maxf(s.mana, s.manaBase) + 3.0
	if fresh.call("Quick Hands"): s.quick = 3.0
	for k in int(fresh.call("Firm Foundations")):
		var slot: float = free_pad(s)
		var own: Array = s.deck.filter(func(c): return Cards.CARD[c.name].type == "Turret" and Cards.CARD[c.name].cost is float)
		if slot < 0.0 or own.is_empty(): break
		var c: Dictionary = own.reduce(func(a, b): return b if Cards.CARD[b.name].cost < Cards.CARD[a.name].cost else a)
		s.deck = s.deck.filter(func(x): return x.uid != c.uid)
		_stand(s, slot, c, Cards.CARD[c.name].cost)


## A turret that a skill puts on the map from your deck, on a free pad.
static func _stand(s: Dictionary, pad: float, c: Dictionary, paid: float) -> void:
	var twin := Omens.double(s, c)
	s.slots[pad] = mk_tower(s, c, paid)
	Omens.bring_twin(s, int(pad), twin, paid)


## The fortress health that walls give now.
static func _walls(s: Dictionary) -> float:
	var sum := 0.0
	for f in s.back:
		while f != null:
			if trap_on(f): sum += wall_add(s, f)
			f = f.get("also")
	return sum


## A card's rank in this siege (a form has its base card's).
static func rank_in(s: Dictionary, name: String) -> float:
	return s.ranks.get(Evo.base(name), 1.0)


## What a card does at its rank in this siege; empty for a card that nobody knows.
static func fx_of(s: Dictionary, name: String) -> Dictionary:
	var fx = Cards.ranked_fx(name, rank_in(s, name))
	if fx == null: return {}
	return Frost.stocked(s, fx) if fx.get("stock") else fx


## Register a fused card (at this siege's ranks); a fused wall or low-profile turret stays one.
static func learn_fusion(s: Dictionary, name: String) -> String:
	Fusion.define_fusion(name, s.ranks)
	var lead = Cards.CARD.get(name, {}).get("fused")
	if lead == null: return name
	var turret: bool = Cards.FX[name].k == "turret"
	if Cards.FX[name].k == "fort" and WALLS.has(lead[0]): WALLS[name] = true
	if LOW.has(lead[0]) and (not turret or LOW.has(lead[1]) or Cards.FX.get(lead[1], {}).get("k") != "turret"): LOW[name] = true
	var into = Cards.FX[name].get("sow", {}).get("into")
	if into: learn_fusion(s, into)
	return name


## A card's own power in this siege: its rank's stand-in power, Wild Spark (×2 / ×0.5) and Temper (×1.5). Play adds the
## next-card boosts (Stoke, Blaze) on top; every number a card shows uses this, so the boosts keep their own markers.
static func card_pow(s: Dictionary, name: String) -> float:
	var own := Evo.base(name)
	var power: float = fx_of(s, name).get("rp", 1.0)
	if s.wild != null: power *= 2.0 if s.wild.up == own else (0.5 if s.wild.down == own else 1.0)
	return power * Spoils.TEMPER if s.sp.tempered.has(own) else power


static func inst(s: Dictionary, name: String) -> Dictionary:
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0 }


static func shuffle(s: Dictionary, a: Array) -> Array:
	for i in range(a.size() - 1, 0, -1):
		var j: float = s.r.pick(i + 1.0)
		var held = a[i]
		a[i] = a[j]
		a[j] = held
	return a


# ---------------- cards: costs, draw, salvage, play ----------------
static func cost_of(s: Dictionary, c: Dictionary) -> float:
	var printed = printed_cost(s, c)
	if printed is String:
		return 0.0
	var base: float = J.nn(printed, 0.0)
	var fx := fx_of(s, c.name)
	if fx.get("k") == "spell" and s.eff.firstSpellFree and not s.spell0:
		return 0.0  # First Words (deed perk)
	if Omens.on(s, "smith") and fx.get("k") == "equip":
		return 0.0
	if s.sp.freeNext:
		return 0.0  # Quicklime (flask)
	var less: float = s.nextDisc + c.get("pdisc", 0.0) + (1.0 if s.quick > 0.0 else 0.0)
	if fx.get("k") == "turret": less += s.nextTurretDisc + (s.eff.firstTowerDisc if s.sp.towerWave != s.wave else 0.0)
	var fashion := Omens.fashion(s, c.name)
	less -= minf(0.0, fashion)
	var tax: float = maxf(0.0, fashion) + (s.eff.tax.get(fx.k) if fx else 0.0) + (1.0 if s.blaze > 0.0 or c.get("blaze") else 0.0)
	# Common Cause: Neutral cards 1 cheaper with no Affinity
	var common := 0.0
	if s.sk.get("Common Cause") and s.aff == 0.0 and Cards.element_of(c.name) == "Neutral": common = 1.0
	# discounts never take a card below 1 mana (printed 0s stay 0), so no loop is free; Bone Dice and Sunken Crown (heirlooms) do
	var least: float = 0.0 if c.disc >= 99.0 else minf(1.0, base)
	var cost: float = maxf(least, base + tax - c.disc - less - common)
	# Stoke: the next card costs double (Sun Altar: +50%)
	return ceilf(cost * (1.5 if sun_altars(s) else 2.0)) if s.stoke > 0.0 else cost


## The Sun Altars working now.
static func sun_altars(s: Dictionary) -> Array:
	return forts(s).filter(func(p): return trap_on(p[0])).map(func(p): return fx_of(s, p[0].card.name)).filter(func(q): return q.get("sunAltar"))


## What a Stoke multiplies the next card by: ×3, Sunforged ×4, a rank 3 Sun Altar ×3.5 (the best of them).
static func stoke_x(s: Dictionary) -> float:
	return ([4.0 if s.sk.get("Sunforged") else 3.0] + sun_altars(s).map(func(q): return q.get("stokeX", 0.0))).max()


## A Monument stands beside the path, a Trap on it; turrets go anywhere.
static func is_monument(s: Dictionary, name: String) -> bool:
	return fx_of(s, name).get("monument", false)


static func fits(s: Dictionary, name: String, pad: float) -> bool:
	return Cards.FX.get(name, {}).get("k") != "fort" or on_path(s, pad) != is_monument(s, name)


## Does this card level up what stands on pad i? The same card does, whatever form it took. There is no highest level.
static func levels_up(s: Dictionary, name: String, i: float) -> bool:
	var on = J.at(s.slots, i) if target_kind(name) == "slot" else (J.at(s.back, i) if target_kind(name) == "back" else null)
	return Evo.same(on, name)


## Trap equips (equips work on turrets and Traps): can this equip go on pad i? A turret takes any; a Trap that isn't
## under a turret takes any too, except that the ones that only make things faster (and Crits) need a Trap that Bursts.
static func equip_fits(s: Dictionary, name: String, i: float) -> bool:
	if J.at(s.slots, i) != null:
		return true
	var f = J.at(s.back, i)
	var q := fx_of(s, name)
	if f == null or f.get("under") or q.get("k") != "equip" or is_monument(s, f.card.name):
		return false
	if q.get("crown"): return false
	if q.get("bite"): return bursts(fx_of(s, f.card.name))
	if fx_of(s, f.card.name).get("mimic") or bursts(fx_of(s, f.card.name)): return true  # what a Linchpin wears works on every Trap it copies
	var faster_only: bool = (q.get("rate") or q.get("crit4") or q.get("heatFast")) and q.get("on") == null and not q.get("pierce") and not q.get("mult")
	return not faster_only


## Does this Trap go off (instead of working on whoever stands on it)?
static func bursts(fx: Dictionary) -> bool:
	return fx.get("floodgate") or fx.get("cinderTrap") or fx.get("spikes") or fx.get("caldera")


static func is_x(c: Dictionary) -> bool:
	return costs_x(c.name)


static func costs_x(name: String) -> bool:
	return Cards.CARD.get(name, {}).get("cost") is String


## The mana an All-in (X) card spends if played now: all of it (Last Coin keeps 1).
static func x_paid(s: Dictionary) -> float:
	return s.mana - (1.0 if s.sk.get("Last Coin") and s.mana > 1.0 else 0.0)


## The printed cost (rank included), for showing when a card got cheaper.
static func printed_cost(s: Dictionary, c: Dictionary):
	return Cards.ranked_cost(c.name, rank_in(s, c.name))


static func can_afford(s: Dictionary, c: Dictionary) -> bool:
	return s.mana >= 1.0 if is_x(c) else s.mana >= cost_of(s, c) or Frost.shortfall(s, cost_of(s, c)) >= 0.0


static func draw_one(s: Dictionary):
	if s.hand.size() >= s.handMax:
		return null
	if not s.deck:
		# the discard pile reshuffles once a wave: a draw engine can run through the deck, not around it forever
		if not s.discard or s.shuffleWave == s.wave:
			return null
		s.shuffleWave = s.wave
		s.deck = shuffle(s, s.discard.map(func(c): return J.mix([c, { "disc": 0.0, "pow": 1.0 }])))
		s.discard = []
		if has_line(s, "Second Sight"):
			s.mana = maxf(0.0, s.mana - 2.0)  # Second Sight: reshuffling costs 2 mana
	var c: Dictionary = s.deck.pop_back()
	s.hand.append(c)
	return c


## Mana a discarded card gives now: +1, +2 for Salvager's first of the wave, 0 with Banked Coals.
static func salvage_mana(s: Dictionary) -> float:
	return s.eff.salvMana + (1.0 if s.sk.get("Salvager") and s.salvWave != s.wave else 0.0)


## Discard a card from hand for +1 mana (past max it becomes Affinity).
static func salvage(s: Dictionary, hand_ix: float) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	s.hand.remove_at(int(hand_ix))
	c.disc = 0.0
	c.blaze = false
	c.rip = 0.0
	c.erase("boost")
	s.discard.append_array(home([c]))
	Landless.discarded(s, c)
	Ledger.note(s.led, "salv")
	# Salvager: the first salvage each wave gives +2
	var mana: float = salvage_mana(s)
	if s.sk.get("Salvager"):
		s.salvWave = s.wave
	# Fuel the Pyre: the next fire card salvaged gives +1 more (rank 2: +2)
	var fuel: float = fx_of(s, "Fuel the Pyre").get("fuelMana", 1.0) if s.fuel > 0.0 and Cards.element_of(c.name) == "Fire" else 0.0
	if fuel:
		s.fuel -= 1.0
	if mana + fuel:
		gain_mana(s, mana + fuel)
	# Ash Salvage (skill): salvaging Burns the front 3
	if s.sk.get("Ash Salvage"):
		var was: String = s.src
		s.src = "skill"
		for e in front(s, 3.0):
			apply(s, e, "burn", 1.0 + s.sk["Ash Salvage"], -3.0)
		s.src = was
	return true


## Fresh Orders (skill): once per wave, shuffle the hand into the deck and draw that many.
static func fresh_orders(s: Dictionary) -> bool:
	if not s.sk.get("Fresh Orders") or s.freshWave == s.wave or s.over or not s.hand:
		return false
	s.freshWave = s.wave
	var n: float = s.hand.size()
	s.deck = shuffle(s, s.deck + s.hand.map(func(c): return J.mix([c, { "disc": 0.0 }])))
	s.hand = []
	for i in ceili(n):
		draw_one(s)
	return true


## What a card needs as a target: a turret slot, an existing turret, a back-row slot, or nothing.
static func target_kind(name: String) -> String:
	var k = Cards.FX.get(name, {}).get("k")
	return "slot" if k == "turret" else ("turret" if k == "equip" else ("back" if k == "fort" else "none"))


## How a spell is aimed when dragged onto the map (every card is played by drag and drop):
## 'area' = a circle you drop on the field (it hits every enemy inside; the card's N sets the circle's size and Focus),
## 'enemy' = drop on one enemy, 'map' = drop anywhere (whole map, the walls, or no target).
static func spell_aim(name: String) -> String:
	var fx = Cards.FX.get(name)
	if fx.get("k") != "spell":
		return "map"
	return "area" if fx.get("front") or fx.get("nearest") or fx.get("rain", {}).get("front") else ("enemy" if fx.get("toughest") else "map")


## How many enemies an area spell hits at most.
static func area_n(fx: Dictionary) -> float:
	return fx.get("front", fx.get("nearest", fx.get("rain", {}).get("front", 0.0)))


## An area spell's radius in map units (the field is 60 wide): bigger N, bigger circle.
static func aim_radius(s: Dictionary, name: String) -> float:
	var fx := fx_of(s, name)
	if fx.get("k") != "spell": return 0.0
	return (Num.N.aimR0 + Num.N.aimPer * area_n(fx)) * (Imbue.WIDE if Imbue.has(Imbue.now(name), "wide") else 1.0)


## Up to n live enemies within r of a point, nearest the centre first.
static func in_area(s: Dictionary, at: Dictionary, r: float, n := INF) -> Array:
	var hits: Array = live(s).map(func(e): return { "e": e, "d": RealmMap.gap(ep(s, e), at, Num.N.laneWidth) }).filter(func(x): return x.d <= r)
	return J.slice(J.sort(hits, func(a, b): return a.d - b.d), 0.0, n).map(func(x): return x.e)


## Where the bot and autoplay drop an area spell: the enemy position (among the 12 nearest the walls) with the most
## enemies inside the circle, ties to the one nearest the walls.
static func auto_aim(s: Dictionary, r: float):
	var best = null
	var most: float = 0.0
	for e in front(s, 12.0):
		var p: Dictionary = ep(s, e)
		var n: float = in_area(s, p, r).size()
		if n > most:
			most = n
			best = p
	return best


## The live enemy nearest a point (an 'enemy' spell's drop).
static func enemy_at(s: Dictionary, at: Dictionary):
	var best = null
	var least: float = INF
	for e in live(s):
		var d: float = RealmMap.gap(ep(s, e), at, Num.N.laneWidth)
		if d < least:
			least = d
			best = e
	return best


## Plays a card from the hand on a pad (or, for a spell, at `aim`). False when that is not possible: then nothing has changed.
static func play(s: Dictionary, hand_ix: float, target := -1.0, aim = null, pick := {}) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	var fx := fx_of(s, c.name)
	if fx.is_empty() or not can_afford(s, c) or (fx.k == "spell" and not castable(s, c, fx, pick)):
		return false
	var kind := target_kind(c.name)
	if (kind == "slot" or kind == "back") and (target < 0.0 or target >= s.slots.size()):
		return false
	if kind == "turret" and Omens.on(s, "smith"):
		target = Omens.smith(s, c.name)
		if target < 0.0: return false
		s.fx.append({ "e": "smith", "pad": target, "name": c.name })
	if (kind == "back" and not fits(s, c.name, target)) or (kind == "turret" and not equip_fits(s, c.name, target)):
		return false
	var paid := _pay(s, c, fx)
	var pow_ := _charge(s, c, paid)
	_use_up(s, c, fx)
	noteplay(s, c.name, fx.k, paid)
	if fx.k == "turret" and fx.get("grow"):  # Leviathan Ballista: every play adds a copy that costs 1 more, for this siege only
		var copy := inst(s, c.name)
		copy.pdisc = c.get("pdisc", 0.0) - 1.0
		copy.grown = true
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), copy)
	if pick.get("parts") != null: pick = pick.merged({ "parts": pick.parts.map(func(q): return _moved_up(q, hand_ix)) }, true)
	s.hand.remove_at(int(hand_ix))
	c.disc = 0.0
	c.erase("back")
	s.plays += 1.0
	if s.omen: Omens.played(s, c.name)
	match fx.k:
		"turret": _play_turret(s, c, fx, target, paid, pow_)
		"equip": _play_equip(s, c, fx, target, paid)
		"fort": _play_fort(s, c, fx, target)
		_: resolve_spell(s, c, fx, paid, pow_, aim, pick)
	affinity_for(s, c.name)
	if building_ahead(s) and s.ahead.draws > 0.0: _draw_to_build(s)
	return true


## Takes the card's price from the mana, and returns it.
static func _pay(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var paid: float = x_paid(s) if is_x(c) else cost_of(s, c)
	if is_x(c):
		s.mana = maxf(s.mana - paid, minf(paid, fx.get("leaveMana", 0.0)))
	else:
		if s.mana < paid: Frost.spend(s, Frost.shortfall(s, paid))  # Company Store
		s.mana = maxf(0.0, s.mana - paid)
	Heroes.played(s, paid)
	Landless.played(s, c.name)
	return paid


## The power a card is played with: its own, times Stoke, Blaze, the waves it ripened and what an imbue gave. A Stoked All-in card
## counts half its mana.
static func _charge(s: Dictionary, c: Dictionary, paid: float) -> float:
	var stoked: bool = s.stoke > 0.0
	var stoke: float = stoke_x(s) if stoked else 1.0
	var blaze: float = 1.5 if s.blaze > 0.0 or c.get("blaze") else 1.0
	var ripe: float = 1.0 + Num.N.ripePer * c.get("rip", 0.0) if ripens(s, c) else 1.0
	c.rip = 0.0
	c.pow = card_pow(s, c.name) * stoke * blaze * ripe * c.get("boost", 1.0) * c.get("fpow", 1.0) * Frost.deep(s, c)
	if not c.get("vanish"): c.erase("boost")
	if stoked: c.stoke = stoke
	else: c.erase("stoke")
	c.x = (paid / 2.0 if stoked else paid) if is_x(c) else 0.0
	return c.pow


## What waited for the next card is used up, and what this one leaves for the card after it starts to wait.
static func _use_up(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	s.sp.freeNext = false
	if s.stoke > 0.0:
		s.stoke = 0.0
		s.fx.append({ "e": "stoke" })
		if s.sk.get("Stoker's Rhythm"): draw_one(s)
	if s.blaze > 0.0: s.blaze -= 1.0
	c.blaze = false
	if s.quick > 0.0: s.quick -= 1.0
	if s.nextDiscLeft > 1.0:
		s.nextDiscLeft -= 1.0
	else:
		s.nextDisc = 0.0
		s.nextDiscLeft = 0.0
	if fx.k == "turret":
		s.nextTurretDisc = 0.0
		s.sp.towerWave = s.wave
	if fx.k == "spell" and s.eff.firstSpellFree: s.spell0 = true
	if fx.k != "turret" and fx.k != "spell": return
	if s.sk.get("Two Banners") and s.lastKind and fx.k != s.lastKind: s.nextDisc += 1.0
	s.lastKind = fx.k


## A part of a Fuse to the right of a card that leaves the hand moves one place.
static func _moved_up(part: Dictionary, hand_ix: float) -> Dictionary:
	return { "hand": part.hand - 1.0 } if part.get("hand") != null and part.hand > hand_ix else part


static func _play_turret(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float, pow_: float) -> void:
	var meal := _devour(s, pad, c.name, fx) if fx.get("devour") else {}
	if fx.get("delve"): meal = { "lvl": Frost.delved(s, fx).get("lvl", 0.0), "equips": [] }
	var old = s.slots[pad]
	if Evo.same(old, c.name):
		level_up(s, old, c, paid)
		Omens.both_up(s, old, c, paid)
		note_merge(s, old.lvl, true)
		if s.eff.mergeRefund: gain_mana(s, s.eff.mergeRefund)
	else:
		_build(s, c, pad, paid, old)
	if meal: _fed(s, s.slots[pad], meal)
	note_full(s)
	if fx.get("onPlay") == "discountMax": for k in ceili(fx.get("discountMaxN", 1.0)): discount_max(s, k)
	if fx.get("onPlayMana"): gain_mana(s, J.rnd(fx.onPlayMana * pow_))


## A new turret takes the pad; the cards of what stood there go to the discard pile.
static func _build(s: Dictionary, c: Dictionary, pad: float, paid: float, old) -> void:
	var keep := kept_equips(s, old)
	if old != null: s.discard.append_array(home([old.card] + old.equips.filter(func(q): return not J.has(keep, q)) + old.copies))
	clear_fort(s, pad)
	var twin := Omens.double(s, c)
	var t := mk_tower(s, c, paid)
	s.slots[pad] = t
	if building_ahead(s): t.lvl += Num.N.aheadLevel
	t.equips.append_array(keep)
	if building_ahead(s) or keep:
		rehp(s, t)
		t.hp = t.max
	plant(s, pad)
	Omens.bring_twin(s, int(pad), twin, paid)
	Ledger.note(s.led, "tb")
	Ledger.note(s.led, "tb:on" if on_path(s, pad) else "tb:off")


static func _play_equip(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	var t = s.slots[pad]
	var f = s.back[pad]
	if t != null: attach(s, t, c, paid)
	else: attach_trap(s, f, c)
	Ledger.note(s.led, "eq")
	Ledger.top(s.led, "mx:eq", t.equips.size() if t != null else f.gear.size())
	if fx.get("growNow"):  # Root Anchor
		if t != null: grow_tower(s, t, fx.growNow)
		else: f.grow = f.get("grow", 0.0) + fx.growNow
	if fx.get("discountRand"): for k in ceili(fx.get("discountN", 1.0)): discount_rand(s)


static func _play_fort(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float) -> void:
	if s.back[pad] != null and s.back[pad].get("under"): clear_tower(s, pad)  # the Trap under a fused turret goes with the turret
	var old = s.back[pad]
	if Evo.same(old, c.name):
		un_fort(s, old)
		level_up(s, old, c, 0.0)
		if trap_on(old): wall_up(s, old)
		note_merge(s, old.lvl, false)
	else:
		if old != null: s.discard.append_array(home([old.card] + old.copies + old.get("gear", [])))
		clear_tower(s, pad)
		var f := mk_fort(s, c, building_ahead(s))
		s.back[pad] = f
		if not trap_on(f) and not fx.get("monument") and Heroes.short_fuse(s, int(pad)):
			f.armAt -= 1.0
			if f.armAt <= s.wave: activate(s, f, pad, "armed")
		if fx.get("armNow") or fx.get("monument"): activate(s, f, pad, "armed")
		start_fresh(s, f)
		Ledger.note(s.led, "fb")
		if not trap_on(f): Ledger.note(s.led, "trap:set")
	Imbue.wake(s)
	note_full(s)
	forts_changed(s)


## Playing an element's card: +1 Affinity (a card of two elements counts as the one you are on, so it never wipes Affinity).
static func affinity_for(s: Dictionary, name: String) -> void:
	var el: String = s.affEl if s.affEl and Cards.has_el(name, s.affEl) else Cards.element_of(name)
	if Cards.AFF_ELEMENTS.has(el):
		set_element(s, el)
		gain_affinity(s, 1.0)


## A spell leaves the hand and is cast: with its echoes, the draws of the first and the linked spell, the mana a kill gives back, and
## where the card goes.
static func resolve_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, aim, pick := {}) -> void:
	var first: bool = s.firstSpellW != s.wave
	var breaks: bool = s.chain > 0.0 and chain_for(s, c.name) == 0.0
	if not (breaks and Heroes.keeps_chain(s)): s.chain = chain_for(s, c.name)  # an unrelated spell breaks the Chain (other cards don't)
	var linked: bool = s.chain >= 1.0
	var kills: float = s.kills
	cur_pick = pick
	cur_aim = aim
	s.src = "spell:" + c.name
	s.srcCard = c.name
	if fx.get("delve"): fx = Frost.delved(s, fx, aim)
	cast_spell(s, c, fx, paid, pow_)
	_cast_again(s, c, fx, paid, pow_, aim, first)
	Heroes.spell(s, c.name, pow_)
	_rung(s, c, fx, pow_, aim)
	s.src = "other"
	s.srcCard = ""
	c.held = 0.0
	cur_aim = null
	cur_pick = {}
	if linked and s.chainDrawW != s.wave:  # once a wave
		s.chainDrawW = s.wave
		draw_one(s)
	if first:
		s.firstSpellW = s.wave
		for k in ceili(Num.N.firstSpellDraw): draw_one(s)
	if Imbue.has(c, "draw"): draw_one(s)
	if linked and s.gauge != null and s.gauge.w == s.wave and s.gauge.left > 0.0:  # Pressure Gauge
		s.gauge.left -= 1.0
		gain_mana(s, 1.0)
	s.chain += 2.0 if fx.get("both") != null else 1.0
	var el := Cards.element_of(c.name)
	if el != "Neutral" or not s.chainEl: s.chainEl = el
	s.fx.append({ "e": "spell", "name": c.name })
	if s.kills > kills: gain_mana(s, Num.N.spellKillMana)
	if not fx.get("spent") and fx.get("fuse", {}).get("spends") != "fuse" and not c.get("vanish"):
		(s.hand if Imbue.again(s, c) else s.discard).append(c)
	s.spellsCast += 1.0
	s.recent.append(c.name)
	if s.recent.size() > 12: s.recent.pop_front()


## Spell Echo, Echoing Conch and Clockwork Relay cast the first spell of each wave again.
static func _cast_again(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, aim, first: bool) -> void:
	if s.sk.get("Spell Echo") and s.echoWave != s.wave:
		s.echoWave = s.wave
		cast_spell(s, c, fx, paid, pow_)
	if s.eff.echoHalf and s.sp.echoWave != s.wave:
		s.sp.echoWave = s.wave
		cast_spell(s, c, fx, paid, pow_ * s.eff.echoHalf)
	if Imbue.has(c, "echo"): cast_spell(s, c, fx, paid, pow_ * Imbue.ECHO)
	var relay: float = last_sum(s, "relay") if first and fx.get("field") == null and fx.get("next") == null else 0.0
	if relay: mini_(s, c.name, relay * (pow_ / card_pow(s, c.name)), c.uid, true, aim, paid)


## What casting a spell sets off: a Long Echo that waits for an aimed one, Full Circle, and Bell Ropes.
static func _rung(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, aim) -> void:
	if fx.get("echoNext"): s.echoNext = fx.echoNext
	elif s.echoNext and spell_aim(c.name) == "area":
		var at = aim if aim != null else auto_aim(s, aim_radius(s, c.name))
		if at != null:
			for k in int(s.echoNext): s.later.append({ "t": s.t + 5.0 * (k + 1.0), "name": c.name, "pow": pow_, "at": { "x": at.x, "y": at.y } })
			s.echoNext = 0.0
	var mend := last_sum(s, "spellRepair")
	if mend: repair(s, mend)
	for t in s.slots:
		if t != null and equip_has(s, t.equips, "ring"): t.cd = 0.0
	for f in forts(s):
		if trap_on(f[0]) and equip_has(s, f[0].get("gear", []), "ring"):
			f[0].armed = true
			s.trapsArmed = true
	if equip_has(s, s.hero.get("gear", []), "ring"): s.hero.swing = maxf(s.hero.swing, 5.0)


static func equip_has(s: Dictionary, equips: Array, key: String) -> bool:
	return equips.any(func(q): return fx_of(s, q.name).get(key))


## Spells that Long Echo repeats land when their time comes.
static func _echoes(s: Dictionary) -> void:
	if not s.later: return
	for it in s.later.filter(func(x): return x.t <= s.t):
		s.later.erase(it)
		var fx: Dictionary = fx_of(s, it.name)
		mini_(s, it.name, it.pow / card_pow(s, it.name), -0.8, fx.has("match") or fx.has("line"), it.at)


## Standing Order: is the fortress being damaged now, or was it in the last 5 s?
static func _alarm(s: Dictionary) -> void:
	var now: float = s.fort.hp + s.fort.shield
	if now < s.fortWas - 0.01: s.alarmUntil = s.t + 5.0
	s.fortWas = now


## One number of the lasting spells at work, added up over all of them (a yes or no counts 1 for each yes).
static func last_sum(s: Dictionary, k: String) -> float:
	var n: float = 0.0
	for l in s.lasting:
		n += J.num(fx_of(s, l.name).get("field", {}).get(k, 0.0))
	return n


## Casts a spell that lasts several waves, or starts its waves over if it is still active.
static func set_lasting(s: Dictionary, name: String, from: float, until: float, uid: float, pow_: float) -> void:
	var l = J.find(s.lasting, func(x): return x.name == name)
	if l != null:
		l.until = maxf(l.until, until)
		l.pow = maxf(l.pow, pow_)
	else:
		s.lasting.append({ "name": name, "from": from, "until": until, "uid": uid, "pow": pow_ })


## The waves a lasting spell still works, counting the wave on the field (or the next one, between waves).
static func waves_left(s: Dictionary, l: Dictionary) -> float:
	return maxf(1.0, l.until - maxf(l.from, own_wave(s)) + 1.0)


## Would this card only start a spell's waves over?
static func is_lasting(s: Dictionary, name: String) -> bool:
	return s.lasting.any(func(l): return l.name == name)


## Every Trap on the board with its pad, a fused Trap's second one included.
static func forts(s: Dictionary) -> Array:
	var out: Array = []
	for i in s.back.size():
		var f = s.back[i]
		if f == null: continue
		out.append([f, i])
		if f.get("also") != null: out.append([f.also, i])
	return out


## Every Trap and Monument, and what each Linchpin copies: another active Trap at its pad, at part of its strength, with a
## timer of its own.
static func at_work(s: Dictionary) -> Array:
	var all := forts(s)
	var out := all.duplicate()
	for p in all:
		var pin: Dictionary = p[0]
		var fx: Dictionary = fx_of(s, pin.card.name)
		if not fx.get("mimic") or not trap_on(pin): continue
		var had: Array = pin.get("mimics", [])
		pin.mimics = []
		for q in all:
			var f: Dictionary = q[0]
			var own: Dictionary = fx_of(s, f.card.name)
			if not trap_on(f) or own.get("monument") or own.get("mimic"): continue
			var m = J.find(had, func(x): return x.of == f.uid)
			if m == null: m = { "of": f.uid, "uid": -1000000.0 - pin.uid * 1000.0 - f.uid, "t": 0.0, "armed": true, "on": true, "w": s.wave }
			if m.w != s.wave: m.merge({ "w": s.wave, "t": 0.0, "armed": true }, true)
			m.card = { "uid": m.uid, "name": f.card.name, "pow": f.card.get("pow", 1.0) * fx.mimic * f_mult(s, pin) }
			m.lvl = f.lvl
			m.left = f.left
			m.copies = []
			m.grow = f.get("grow", 0.0)
			m.gear = f.get("gear", []) + pin.get("gear", [])
			m.wide = fx.get("evoReach", 0.0) * Num.N.rangeUnit
			pin.mimics.append(m)
			out.append([m, p[1]])
		pin.t = -J.reduce(pin.mimics, 0.0, func(a: float, m): return a + m.get("shots", 0.0))  # field.gd shows a Trap at work each time its time goes down
	return out


## The Affinity between Swells under your best Moonwheel, or 0.
static func _moon(s: Dictionary) -> float:
	if s.affEl != "Water": return 0.0
	var best := 0.0
	for p in forts(s):
		var moon = fx_of(s, p[0].card.name).get("moon")
		if moon and trap_on(p[0]):
			var every := maxf(5.0, moon - (p[0].lvl - 1.0))
			best = minf(best, every) if best else every
	return best


## How many different cards you have played in this siege.
static func mustered(s: Dictionary) -> float:
	return s.led.keys().filter(func(k): return k.begins_with("pc:")).size()


## The levels of all turrets but the one on this pad.
static func _levels(s: Dictionary, but: int) -> float:
	var n := 0.0
	for i in s.slots.size(): if s.slots[i] != null and i != but: n += s.slots[i].lvl
	return n


## The Warwolf is played on this pad: every other turret is taken down, and one it does not level up counts too.
static func _devour(s: Dictionary, target: float, name: String, fx: Dictionary) -> Dictionary:
	var onto := int(target) if Evo.same(s.slots[target], name) else -1
	var meal := { "lvl": _levels(s, onto), "equips": [] }
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or i == onto: continue
		if fx.get("devourEquips"):
			meal.equips.append_array(t.equips.filter(func(q): return not q.get("built")))
			t.equips = t.equips.filter(func(q): return q.get("built"))
		clear_tower(s, i)
		for e in s.enemies: if e.get("tgt") == i: e.tgt = null
	return meal


static func _fed(s: Dictionary, t: Dictionary, meal: Dictionary) -> void:
	t.lvl += meal.lvl
	for q in meal.equips: attach(s, t, q, 0.0)
	rehp(s, t)
	t.hp = t.max


## A turret that is only looked at, with what playing it would do: The Warwolf's levels.
static func _as_played(s: Dictionary, t: Dictionary, pad: int) -> Dictionary:
	if fx_of(s, t.card.name).get("devour"):
		t.lvl += _levels(s, pad if pad >= 0 and Evo.same(s.slots[pad], t.card.name) else -1)
		rehp(s, t)
	return t


## The Old Barrow spends growth instead of one of its waves, if it has enough.
static func _feasts(s: Dictionary, f: Dictionary) -> bool:
	var feast = fx_of(s, f.card.name).get("feast")
	if not feast or f.get("grow", 0.0) < feast: return false
	f.grow -= feast
	return true


## Mother Oak: what the turret that grew most gained since the last wave goes to all. What the Oak gives doesn't count next time.
static func _oaks(s: Dictionary) -> void:
	var most := 0.0
	for t in s.slots: if t != null: most = maxf(most, t.get("grow", 0.0) - t.get("oak", 0.0))
	var give := 0.0
	for p in forts(s):
		var oak = fx_of(s, p[0].card.name).get("oak")
		if not oak or not trap_on(p[0]): continue
		give += J.rnd(oak * maxf(2.0, most) * f_mult(s, p[0]))
		p[0].t -= 1.0  # seen at work
	for t in s.slots:
		if t == null or t.get("sowAt") != null: continue
		grow_tower(s, t, give)
		t.oak = t.get("grow", 0.0)


## What a Crown Gear among a turret's equips brings: a part of every equip on the other turrets (rank 2: and on Traps).
static func _crowned(s: Dictionary, pad: int, own: Array) -> Array:
	var got := []
	for c in own:
		var fx = fx_of(s, c.name)
		if not fx.get("crown"): continue
		var share: float = fx.crown
		var from := []
		for j in s.slots.size(): if j != pad and s.slots[j] != null: from.append_array(s.slots[j].equips)
		if fx.get("crownTraps"): for p in forts(s): from.append_array(p[0].get("gear", []))
		for q in from:
			if not fx_of(s, q.name).get("crown"): got.append(J.mix([q, { "part": share, "pow": q.get("pow", 1.0) * share }]))
	return got


## Abyssal Harpoon: an attack that hits a Dragged enemy makes the card stronger, once for each attack.
static func _bite(s: Dictionary, equips: Array, hit: Array) -> bool:
	if not equip_has(s, equips, "bite") or not hit.any(func(e): return stacks(s, e, "drag") > 0.0): return false
	for q in equips:
		var bite = fx_of(s, q.name).get("bite")
		if bite: q.bite = q.get("bite", 0.0) + bite * q.get("pow", 1.0)
	return true


## The Calderas at work, and what Linchpins copy of them.
static func _calderas(s: Dictionary) -> Array:
	var out := []
	for p in forts(s):
		if not trap_on(p[0]): continue
		for f in [p[0]] + p[0].get("mimics", []): if fx_of(s, f.card.name).get("caldera"): out.append(f)
	return out


static func _collect(s: Dictionary, n: float) -> void:
	if n > 0.0: for f in _calderas(s): f.heap = f.get("heap", 0.0) + n


## An enemy died: its Burn goes to the Calderas, and an Old Barrow near it grows.
static func _mourn(s: Dictionary, e: Dictionary) -> void:
	_collect(s, stacks(s, e, "burn"))
	for p in forts(s):
		var feed = fx_of(s, p[0].card.name).get("feed")
		if feed and trap_on(p[0]) and RealmMap.gap(ep(s, e), pad_at(s, p[1]), Num.N.laneWidth) <= trap_reach_of(s, p[0]):
			p[0].grow = p[0].get("grow", 0.0) + feed
			p[0].t -= 1.0  # seen at work


static func once_used(s: Dictionary, name: String) -> bool:
	return s.onceW.get(name) == s.wave


## Can this spell do anything now? (Once a wave cards already used, a search that would find nothing, nothing to fuse.)
static func castable(s: Dictionary, c: Dictionary, fx := {}, pick := {}) -> bool:
	if fx.is_empty(): fx = fx_of(s, c.name)
	if fx.get("once") and once_used(s, c.name):
		return false
	if fx.get("fuse") != null:
		return (valid_parts(s, c, fx, pick.parts) if pick.get("parts") != null else auto_parts(s, c, fx)) != null
	if fx.get("seek") != null and fx.get("once"):
		return seek_ix(s, fx.seek, c.name) >= 0.0
	if fx.get("recall") and fx.get("once"):
		return recall_ix(s, fx.recall, c.name) >= 0.0
	if fx.get("rot"):
		return s.back.any(func(f): return f != null and trap_on(f) and not f.get("under") and not is_monument(s, f.card.name))
	if fx.get("spare") != null:
		return s.hand.any(func(h): return not is_same(h, c) and is_part(s, h))
	if fx.get("revive") != null:
		return false  # only as a Reflex
	if fx.get("armSooner"):
		return not forts(s).is_empty()
	if fx.get("vent"):
		return s.slots.any(func(t): return t != null and t.get("sowAt") == null)
	if fx.get("choose") != null and pick.get("mode") != null:
		var m = J.at(fx.choose, pick.mode)
		return m != null and not (m.get("seek") != null and (once_used(s, c.name) or seek_ix(s, m.seek, c.name) < 0.0))
	return fx.get("choose") == null or pick_mode(s, c, fx) >= 0.0


static func is_part(s: Dictionary, c: Dictionary) -> bool:
	return fx_of(s, c.name).get("k") in ["turret", "equip"]


## A card's cost as a number: an X counts as 3.
static func cost_n(s: Dictionary, name: String) -> float:
	var n = Cards.ranked_cost(name, rank_in(s, name))
	return n if n is float else 3.0


## The best card in the deck for a Seek: the dearest you could play with full mana (never the card that is seeking).
static func seek_ix(s: Dictionary, q: Dictionary, self_: String) -> float:
	var best: float = -1.0
	var v: float = -1.0
	for i in s.deck.size():
		var d = s.deck[i]
		var fx = fx_of(s, d.name)
		if fx.is_empty() or d.name == self_:
			continue
		if q.k == "fort" and is_monument(s, d.name):
			continue  # "Take a Trap"
		var wanted: bool = fx.k == "turret" and fx.get("sow") != null if q.k == "seed" else fx.k == q.k
		if not wanted:
			continue
		if q.get("el") and not Cards.has_el(d.name, q.el):
			continue
		var c: float = cost_of(s, d)
		var w: float = (c if c <= s.manaMax else 0.0) + (0.5 if fx.k == "spell" and Cards.deals_damage(fx) else 0.0)
		if w > v:
			v = w
			best = i
	return best


## What a Recall takes from the discard pile: your last other Water spell; the dearest Fire spell; the dearest turret or Trap you lost. Never another Recall card.
static func recall_ix(s: Dictionary, what: String, self_: String) -> float:
	var ok: Callable = func(d):
		var fx = fx_of(s, d.name)
		return d.name != self_ and not (fx.get("k") == "spell" and fx.get("recall"))
	if what == "lastWater":
		for k in range(s.recent.size() - 1, -1, -1):
			var n: String = s.recent[k]
			if not Cards.has_el(n, "Water"):
				continue
			var i: float = J.find_ix(s.discard, func(d): return d.name == n and ok.call(d))
			if i >= 0.0:
				return i
		return -1.0
	var best: float = -1.0
	var v: float = -1.0
	for i in s.discard.size():
		var d = s.discard[i]
		var fx = fx_of(s, d.name)
		if not ok.call(d) or (fx.get("k") != "spell" or not Cards.has_el(d.name, "Fire") if what == "fire" else not d.get("lost")):
			continue
		var c: float = cost_n(s, d.name)
		if c > v:
			v = c
			best = i
	return best


## Take a card to the hand (Seek, Recall, Pearl Diver); with a full hand it stays where it was.
static func take(s: Dictionary, from: Array, i: float):
	if i < 0.0 or s.hand.size() >= s.handMax:
		return null
	var c = from.pop_at(int(i))
	c.disc = 0.0
	s.hand.append(c)
	return c


## The effect of a Choose one card that does the most now (the bot's pick, and the default): hit when many are marked, else the
## search for what you lack.
static func pick_mode(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var best: float = -1.0
	var v: float = 0.0
	var turrets_up: float = s.slots.filter(func(t): return t != null).size()
	var free: bool = free_pad(s) >= 0.0
	for i in fx.choose.size():
		var m: Dictionary = fx.choose[i]
		var w: float = 0.0
		if m.get("dmg"):
			var n: float = live(s).filter(func(e): return stacks(s, e, "soak" if m.get("soakedOnly") else "burn") > 0.0).size()
			w = 6.0 if n >= 5.0 else n * 0.5
		elif m.get("seek") != null:
			var at: float = -1.0 if once_used(s, c.name) else seek_ix(s, m.seek, c.name)
			if at < 0.0: continue
			match m.seek.k:
				"turret": w = 4.0 if free and turrets_up < 4.0 else 2.0
				"fort": w = 3.0 if free else 1.5
				_: w = 2.5
		elif m.get("stoke"):
			var hot: bool = s.hand.any(func(h): return not is_same(h, c) and 2.0 * cost_of(s, h) <= s.mana - cost_of(s, c) and Cards.deals_damage(fx_of(s, h.name)))
			w = 5.0 if not s.stoke and hot else 0.1
		elif m.get("hedge") != null:
			w = 5.0 if s.ownHedge == null and live(s).filter(func(e): return e.y < 50.0).size() >= 4 else 0.0
		if w > v:
			v = w
			best = i
	return best


## A spell's Chosen effect laid over the card.
static func chosen(s: Dictionary, c: Dictionary, fx: Dictionary) -> Dictionary:
	if fx.get("choose") == null: return fx
	var i: float = cur_pick.mode if cur_pick.get("mode") != null else pick_mode(s, c, fx)
	return J.lay([fx, J.at(fx.choose, i), { "choose": null }])


## Where a spell that waits on the road goes when nobody aimed it: the stretch most of your turrets cover.
static func road_spot(s: Dictionary) -> Dictionary:
	var best: Dictionary = { "x": 0.5, "y": 50.0 }
	var v: float = -1.0
	var path = RealmMap.map_of(s.realm).paths[0]
	for left in range(70, 19, -5):
		var p: Dictionary = RealmMap.point_at(path, left, 0.0, Num.N.laneWidth)
		var n: float = range(s.slots.size()).filter(func(i): return s.slots[i] != null and RealmMap.gap(pad_at(s, i), p, Num.N.laneWidth) <= reach_t(s, s.slots[i])).size()
		if n > v:
			v = n
			best = p
	return best


## What a spell keeps of its fields when only its damage, statuses and repairs count.
const HITS := ["k", "front", "all", "nearest", "toughest", "nearWalls", "everyone", "twoToughest", "dmg", "on", "vsSoaked", "perStack", "perAff", "rain", "burningOnly", "soakedOnly",
	"vsBurning", "repair", "perCast", "perGrow"]


## Cast a card's spell as a side effect (a fused turret, Trap or equip, Clockwork Relay): its own Chain, no Affinity, draws and mana
## rounded down. Without `util` only its damage, statuses and repairs.
static func mini_(s: Dictionary, name: String, mul: float, uid: float, util := true, aim = null, paid = null) -> void:
	var f0 := fx_of(s, name)
	if f0.get("k") != "spell": return
	var c: Dictionary = { "uid": uid, "name": name, "disc": 0.0, "vanish": true }
	if paid != null: c.x = paid
	var pick: Dictionary = cur_pick
	cur_pick = {}
	var fx: Dictionary = chosen(s, c, f0)
	fx = fx.duplicate()
	if util:
		for k in ["fuse", "fallow", "rot", "spare", "once", "discardAfter", "drawIfHits", "spendAff"]: fx.erase(k)
		for k in ["draw", "mana"]: if fx.get(k): fx[k] = floorf(fx[k] * minf(1.0, mul))
	else:
		for k in fx.keys(): if k not in HITS: fx.erase(k)
	var keep: Dictionary = { "chain": s.chain, "src": s.src, "card": s.srcCard, "aim": cur_aim, "uid": src_uid }
	s.chain = 0.0
	s.src = "spell:" + name
	s.srcCard = name
	cur_aim = aim
	src_uid = 0.0
	cast_spell(s, c, fx, paid if paid != null else cost_n(s, name), card_pow(s, name) * mul)
	s.chain = keep.chain
	s.src = keep.src
	s.srcCard = keep.card
	cur_aim = keep.aim
	src_uid = keep.uid
	cur_pick = pick


## Fused turrets and Traps cast their spell once a wave, when there is a crowd or a boss to hit (or the last of the wave).
static func fused_casts(s: Dictionary) -> void:
	var foes: Array = live(s)
	if not foes or not (foes.size() >= 4 or not s.queue or foes.any(func(e): return e.get("boss"))):
		return
	var go: Callable = func(on):
		var cast = fx_of(s, on.card.name).get("cast")
		if cast == null or on.get("castW") == s.wave:
			return
		on.castW = s.wave
		mini_(s, cast.name, cast.pow * extra(s, on.card) * lvl_mult(s, on.lvl), on.uid)
	for t in s.slots:
		if t != null and t.get("sowAt") == null:
			go.call(t)
	for pair in forts(s):
		var f = pair[0]
		if trap_on(f):
			go.call(f)


## The power a card was played with beyond its own (Stoke, Blaze, Ripen, Smelt): its built-in parts get it too.
static func extra(s: Dictionary, c: Dictionary) -> float:
	return c.get("pow", 1.0) / card_pow(s, c.name)


## A fused card's other half as a card of its own on the board (it leaves with the fused card).
static func half2(s: Dictionary, c: Dictionary, name: String, mul := 1.0) -> Dictionary:
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0, "vanish": true, "built": true, "pow": card_pow(s, name) * extra(s, c) * mul }


## Reflex: a card in hand answers its trigger, free. Each card does so once a wave.
static func reflex(s: Dictionary, on: String, pad := -1.0) -> bool:
	var i: float = J.find_ix(s.hand, func(h):
		var f = fx_of(s, h.name)
		return f.get("k") == "spell" and f.get("reflex") == on and s.onceW.get("reflex:" + h.name) != s.wave
	)
	if i < 0.0:
		return false
	var c = s.hand.pop_at(int(i))
	var fx: Dictionary = fx_of(s, c.name)
	s.reflexW = s.wave
	s.onceW["reflex:" + c.name] = s.wave
	s.plays += 1.0
	Ledger.note(s.led, "reflex")
	noteplay(s, c.name, "spell", 0.0)
	var was: Dictionary = { "src": s.src, "card": s.srcCard, "uid": src_uid }
	src_uid = 0.0
	cur_pad = pad
	s.fx.append({ "e": "say", "title": c.name, "text": "Cast for free" })
	c.pow = card_pow(s, c.name)
	c.disc = 0.0
	resolve_spell(s, c, fx, 0.0, c.pow, null)
	affinity_for(s, c.name)
	cur_pad = -1.0
	s.src = was.src
	s.srcCard = was.card
	src_uid = was.uid
	return true


# ---------------- fusion ----------------
## Every card that can be fused now: hand and board, but never an X-cost card, a Fuse spell, a fused card or a Leviathan copy.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var ok: Callable = func(c):
		var f = fx_of(s, c.name)
		if f.is_empty() or is_same(c, self_) or c.get("vanish") or Fusion.is_fused(c.name) or is_x(c): return false
		return not (f.k == "spell" and (f.get("fuse") != null or f.get("revive") != null))
	var out: Array = []
	for i in s.hand.size():
		var c = s.hand[i]
		if ok.call(c):
			out.append({ "at": { "hand": i }, "name": c.name, "card": c, "left": 1.0, "grow": c.get("grow0", 0.0), "lvl": c.get("lv0", 1.0) })
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and ok.call(t.card):
			out.append({ "at": { "pad": i }, "name": t.card.name, "card": t.card, "left": t.hp / t.max, "grow": t.get("grow", 0.0), "lvl": t.lvl })
	for i in s.back.size():
		var f = s.back[i]
		if f != null and not f.get("under") and ok.call(f.card):
			var left: float = minf(1.0, f.left / fort_dur(s, f.card.name)) if trap_on(f) else 1.0
			out.append({ "at": { "pad": i }, "name": f.card.name, "card": f.card, "left": left, "grow": f.get("grow", 0.0), "lvl": f.lvl })
	return out


static func pair_ok(el: String, a: String, b: String) -> bool:
	return Cards.element_of(a) != Cards.element_of(b) if el == "mixed" else Cards.has_el(a, el) and Cards.has_el(b, el)


static func valid_parts(s: Dictionary, c: Dictionary, fx: Dictionary, picked: Array):
	var all := part_list(s, c)
	var part := func(at: Dictionary): return J.find(all, func(x): return x.at.get("hand") == at.hand if at.get("hand") != null else x.at.get("pad") == at.get("pad"))
	var a = part.call(picked[0])
	var b = part.call(picked[1])
	return [a, b] if a != null and b != null and not is_same(a, b) and pair_ok(fx.fuse.el, a.name, b.name) else null


## The two cards worth fusing most: the mana saved (you pay for the dearer half only), less what a healthy card on the board would have
## gone on giving, plus a little for pairs that keep working (a spell or equip built into a turret or Trap).
static func auto_parts(s: Dictionary, c: Dictionary, fx: Dictionary):
	var all := part_list(s, c)
	var best = null
	var v: float = -INF
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			if not pair_ok(fx.fuse.el, a.name, b.name):
				continue
			var w: float = fuse_worth(s, a, b)
			if w > v:
				v = w
				best = [a, b]
	return best


## The cards a Fuse spell can take now: with none tapped, every card that has a partner; with one tapped, the partners it has.
static func fuse_options(s: Dictionary, c: Dictionary, first = null) -> Array:
	var fx: Dictionary = fx_of(s, c.name)
	var all := part_list(s, c)
	var ok := func(a, b): return not is_same(a, b) and pair_ok(fx.fuse.el, a.name, b.name)
	var with := all
	if first != null: with = all.filter(func(x): return x.at.get("hand") == first.get("hand") and x.at.get("pad") == first.get("pad"))
	return all.filter(func(a): return with.any(func(b): return ok.call(a, b))).map(func(a): return a.at)


## Play a card on a copy of the siege, to show what a pick would do: the cards it brings to the hand (with what they'd cost), how
## many enemies it hits and for how much each. Null when it can't be played that way.
static func try_pick(s: Dictionary, uid: float, pick: Dictionary):
	var t = load_siege(save_siege(s))
	if t == null:
		return null
	var had: Dictionary = J.set_of(t.hand.map(func(h): return h.uid))
	if not play(t, J.find_ix(t.hand, func(h): return h.uid == uid), -1.0, null, pick):
		return null
	var sum: Dictionary = {}
	for e in t.fx:
		if e.e == "hit" and e.get("id") != null: sum[e.id] = sum.get(e.id, 0.0) + e.dmg
	var got: Array = t.hand.filter(func(h): return not had.has(float(h.uid))).map(func(h): return { "name": h.name, "cost": cost_of(t, h) })
	return { "got": got, "hits": sum.size(), "dmg": ([0.0] + sum.values()).max() }


static func fuse_worth(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var both: Array = [a, b].map(func(p): return fx_of(s, p.name))
	var kinds: Array = both.map(func(f): return f.k)
	var spell = J.find(both, func(f): return f.k == "spell")
	var hits: bool = spell != null and (Cards.deals_damage(spell) or spell.get("on") != null)
	var w: float = minf(cost_n(s, a.name), cost_n(s, b.name))
	for p in [a, b]:
		if p.at.get("pad") != null:
			w -= cost_n(s, p.name) * p.left * p.lvl
	if (kinds.has("turret") or kinds.has("fort")) and spell != null:
		w += 2.0 if hits else -1.0
	elif kinds.has("equip") and spell != null:
		w += 0.5 if hits else -3.0
	elif kinds.has("turret") and kinds.has("equip"):
		w += 1.0
	elif kinds[0] == kinds[1]:
		w += 0.5
	return w


## A card on its way to the discard pile, with nothing left of how it was last played.
static func fresh(c: Dictionary) -> Dictionary:
	var out := { "uid": c.uid, "name": c.name, "disc": 0.0 }
	for k in ["pdisc", "grown", "fpow", "deep", "imb"]: if c.get(k): out[k] = c[k]
	return out


## Two cards become one (in hand). One of three things is spent for the siege, by the Fuse spell: the fused card, its
## two parts, or the spell itself. The rest goes to the discard pile, with a board part's equips and merged copies.
static func fuse(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var pair = valid_parts(s, c, fx, cur_pick.parts) if cur_pick.get("parts") != null else auto_parts(s, c, fx)
	var how: Dictionary = fx.fuse
	if pair == null:
		return
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var name: String = learn_fusion(s, Fusion.fusion_name(a.name, b.name, c.name))
	var stays: Callable = func(c): return how.spends != "parts" or (c.uid != a.card.uid and c.uid != b.card.uid)
	var to_discard: Callable = func(cs): s.discard.append_array(home(cs).filter(stays).map(fresh))
	for p in pair:
		if p.at.get("pad") != null:
			var i: float = p.at.pad
			var t = s.slots[i]
			var f = s.back[i]
			if t != null:
				to_discard.call([t.card] + t.copies + t.equips)
				s.slots[i] = null
				for e in s.enemies:
					if e.get("tgt") == i:
						e.tgt = null
			elif f != null:
				un_fort(s, f)
				to_discard.call([f.card] + f.copies + f.get("gear", []))
				s.back[i] = null
				forts_changed(s)
	var used: Array = s.hand.filter(func(h): return is_same(h, a.card) or is_same(h, b.card))
	s.hand = s.hand.filter(func(h): return not J.has(used, h))
	var out: Dictionary = inst(s, name)
	if how.spends == "card":
		out.vanish = true
	out.lv0 = maxf(a.lvl, b.lvl)
	if how.get("disc"): out.pdisc = how.disc
	if how.get("pow"): out.fpow = how.pow
	if how.get("deep"): out.deep = how.deep.duplicate()
	# Graftwork
	if how.get("grown") != null:
		out.grows0 = true
		out.grow0 = a.grow + b.grow + how.grown
		out.ripen = true
		out.rip = a.card.get("rip", 0.0) + b.card.get("rip", 0.0)
	to_discard.call(used)
	s.hand.append(out)
	Ledger.note(s.led, "fuse")
	s.fx.append({ "e": "say", "title": c.name, "text": a.name + " and " + b.name + " are fused into this card." })
	for k in ceili(how.get("draw", 0.0)):
		draw_one(s)


## A card with growth or levels of its own is built with them (Compost, fusion); a fused turret's equip is built in.
static func fit_tower(s: Dictionary, t: Dictionary, c: Dictionary) -> void:
	var fx = fx_of(s, t.card.name)
	if fx.get("sow") != null:
		return  # a Seed keeps them for the turret it becomes
	if fx.get("built"):
		t.equips.append(half2(s, t.card, fx.built, 2.0))
	if c.get("lv0"):
		t.lvl = maxf(t.lvl, c.lv0)
	if c.get("grows0"):
		t.grows = true
	if c.get("grow0"):
		t.grow = t.get("grow", 0.0) + c.grow0
	c.erase("lv0")
	if not Fusion.is_fused(c.name):
		c.erase("grows0")
	c.erase("grow0")
	c.erase("lost")


## A fused turret's Trap: works under it from now on, for as long as it stands.
static func fit_trap(s: Dictionary, i: float) -> void:
	var t = s.slots[i]
	var trap = fx_of(s, t.card.name).get("under")
	if not trap or s.back[i] != null:
		return
	var f: Dictionary = new_fort(s, half2(s, t.card, trap))
	f.under = true
	s.back[i] = f
	activate(s, f, i, "armed")


## Playing a card of another element switches the primary element: its Affinity starts again from 0 (Twin Crowns keeps both).
static func set_element(s: Dictionary, el: String) -> void:
	if s.affEl == el:
		return
	if not s.affEl:
		s.affEl = el
		return
	if s.sk.get("Twin Crowns"):
		var keep: float = s.aff
		s.aff = s.affOther
		s.affOther = keep
		var spent: float = s.spent
		s.spent = s.spentOther
		s.spentOther = spent
	else:
		s.aff = floorf(s.aff * Frost.kept(s))
		s.spent = 0.0
	s.affEl = el


## Back-row cards that change the board's numbers (Ember Vault: max mana).
static func forts_changed(s: Dictionary) -> void:
	var add: float = 0.0
	for pair in forts(s):
		var f = pair[0]
		var fx = fx_of(s, f.card.name)
		if trap_on(f) and fx.get("k") == "fort" and fx.get("vault"):
			add += fx.vault * f.lvl
	s.manaMax = (s.manaBase + add) * Omens.purse(s)


## A merged level's strength: Lv 1 = 1, each level +merge (50%).
static func lvl_mult(s: Dictionary, lvl: float) -> float:
	return 1.0 + Num.N.mergeBonus * (lvl - 1.0)


## A fortification's strength: its level, times the Stoke/Blaze it was played with.
static func f_mult(s: Dictionary, f: Dictionary) -> float:
	var flat = fx_of(s, f.card.name).get("perGrowth")  # The Old Barrow: each wave of growth counts the same
	return lvl_mult(s, f.lvl) * f.card.get("pow", 1.0) * (1.0 + flat * f.get("grow", 0.0) if flat else gm(f.get("grow", 0.0)))


## Direct fort effects (damage, burns, shields, wall health) are ×N.fortPow: forts crumble after a few waves, so they hit harder per wave.
static func f_pow(s: Dictionary, f: Dictionary) -> float:
	return f_mult(s, f) * Num.N.fortPow


## What a fort does at its level and power, the one owner of these numbers (the sim applies them, badges show them):
## the statuses it puts on an enemy in reach (zone and rubble per tick, traps per trigger), zone or rubble damage per
## second, trap damage per trigger and a Banner's damage share per kind of turret.
static func fort_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h: Dictionary = bare_hits(s, f)
	var g: Dictionary = gear_of(s, f)
	if is_same(g, NO_GEAR):
		return h
	var on: Dictionary = J.mix([h.on])
	if not h.dps and not h.dmg and on.get("burn"):
		on.burn = J.rnd(on.burn * g.dmg)  # a Trap that only Burns: +damage is +Burn
	if not fx_of(s, f.card.name).get("spikes"):
		for k in J.keys(g.on):
			on[k] = on.get(k, 0.0) + g.on[k]  # spikes put them on with their own
	return J.mix([h, { "on": on, "dps": h.dps * g.dmg, "dmg": h.dmg * g.dmg }])


## A Trap or Monument without its equips, in the form it took.
static func bare_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := card_hits(s, f)
	var fx = fx_of(s, f.card.name)
	h.dps *= fx.get("evoDps", 1.0)
	for more in [fx.get("rubbleOn"), fx.get("evoOn")]:
		if not more: continue
		h.on = h.on.duplicate()
		for k in more: h.on[k] = h.on.get(k, 0.0) + more[k]
	return h


static func card_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := { "on": {}, "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	var fx := fx_of(s, f.card.name)
	if fx.get("k") != "fort":
		return h
	var pow_: float = f.card.get("pow", 1.0)
	var fp := f_pow(s, f)
	if fx.get("moat"):
		h.on = { "drag": J.rnd((Num.N.moatDrag + f.lvl) * pow_), "soak": J.rnd((Num.N.moatSoak + f.lvl) * pow_) }
		h.dps = Num.N.moatDps * fp
	elif fx.get("zone"):
		h.on = pow_on(fx.zone.on, pow_)
		h.dps = fx.zone.get("dps", 0.0) * fp
		h.dmg = fx.get("powder", fx.get("shaft", 0.0)) * fp
	elif fx.get("bank"):
		h.on = { "drag": J.rnd(2.0 * pow_), "thorns": maxf(1.0, J.rnd(gm(f.get("grow", 0.0)) * pow_)), "seeded": 1.0 }
		h.dps = 28.0 * fp
	elif WALLS.has(f.card.name):
		h.dps = Num.N.wallThorns * fx.get("thornX", 1.0) * fp
		if fx.get("wallOn"):
			h.on = J.mix([{ "drag": J.rnd(2.0 * pow_) }, pow_on(fx.wallOn, gm(f.get("grow", 0.0)) * pow_), { "seeded": 1.0 } if fx.get("seedCross") else {}])
			h.dps *= 1.2
		else:
			h.on = { "drag": J.rnd((Num.N.rubbleDrag + f.lvl - 1.0) * pow_) }
	elif fx.get("trench"):
		h.on = J.mix([{ "burn": J.rnd(fp) + fx.get("moreBurn", 0.0) }, fx.get("plusOn")])
	elif fx.get("floodgate"):
		h.on = { "undertow": 1.0 }
		h.dmg = Num.N.floodDmg * fp
	elif fx.get("cinderTrap"):
		h.on = J.mix([pow_on({ "burn": fx.trapBurn } if fx.get("trapBurn") else { "burn": 2.0, "scorch": 1.0 }, fp), fx.get("plusOn")])
	elif fx.get("spikes"):
		h.dmg = fx.spikes * fp
	elif fx.get("caldera"):
		h.dmg = fx.caldera * fp
	elif fx.get("barrow"):
		h.dps = fx.barrow * fp
	else:
		h.banner = fx.get("banner", 0.0) * f_mult(s, f)
	return h


# ---------------- pads: towers and forts with health ----------------
## Health scale: the fortress's level growth, Heritage, Masonry and bloodlines (s.fortMult).
static func hp_scale(s: Dictionary) -> float:
	return J.pw(Num.N.fortPerLevel, s.level) * s.fortMult


## A tower's health: (cost + 1) × towerHp0 (an All-in tower counts as cost 3), ×1.5 per merged level, +25% per equip, with
## this heir's scaling and heirlooms.
static func tower_hp(s: Dictionary, name: String, lvl := 1.0, equips := 0.0) -> float:
	var cost = Cards.CARD.get(name, {}).get("cost", 2.0)
	var base: float = Num.N.towerHp0 * fx_of(s, name).get("hpMult", 1.0) * ((3.0 if cost is String else cost) + 1.0)
	return J.rnd(base * hp_scale(s) * lvl_mult(s, lvl) * (1.0 + Num.N.equipHp * equips) * s.eff.towerHp * (Omens.FRAIL if Omens.on(s, "twins") else 1.0))


static func wall_add(s: Dictionary, f: Dictionary) -> float:
	var fx = fx_of(s, f.card.name)
	return J.rnd(Num.fort_max(s.level) * s.fortMult * fx.wall * f_pow(s, f)) if fx.get("k") == "fort" and fx.get("wall") else 0.0


## Stone Wall adds fortress health while it stands.
static func wall_up(s: Dictionary, f: Dictionary) -> void:
	var add: float = wall_add(s, f)
	s.fort.max += add
	s.fort.hp += add


static func un_fort(s: Dictionary, f: Dictionary) -> void:
	if f.get("also") != null:
		un_fort(s, f.also)
	if not trap_on(f):
		return
	var add: float = wall_add(s, f)
	if add:
		s.fort.max -= add
		s.fort.hp = minf(s.fort.hp, s.fort.max)


static func rehp(s: Dictionary, t: Dictionary) -> void:
	var add: float = J.reduce(t.equips, 0.0, func(a: float, q): return a + fx_of(s, q.name).get("hpAdd", 0.0))  # Bark Plating
	t.max = J.rnd(tower_hp(s, t.card.name, t.lvl, t.equips.size()) * gm(t.get("grow", 0.0)) * (1.0 + add) * (1.0 + 0.15 * t.get("butt", 0.0)))
	t.hp = minf(t.hp, t.max)


## Towers' health changed (Barnacle Plate): every tower's health grows by the same share.
static func retower(s: Dictionary, by: float) -> void:
	for t in s.slots:
		if t != null:
			rehp(s, t)
			t.hp = minf(t.max, t.hp * by)


static func mk_tower(s: Dictionary, c: Dictionary, paid: float) -> Dictionary:
	var t := { "uid": c.uid, "card": c, "equips": [], "cd": 0.3, "shots": 0.0, "builtAt": s.t, "builtW": s.wave, "lvl": 1.0, "copies": [],
		"paid": paid, "hp": 0.0, "max": 0.0 }
	Omens.stamp(s, t)
	t.lvl += Imbue.levels(c)
	fit_tower(s, t, c)
	rehp(s, t)
	t.hp = t.max
	return t


## A Trap's waves once face-up: the one owner of Trap duration (card, rank, heirlooms and perks; a merge rebuilds it longer).
static func fort_dur(s: Dictionary, name: String, merged := false) -> float:
	var fx := fx_of(s, name)
	if fx.get("k") != "fort": return 0.0
	return maxf(1.0, J.rnd(fx.get("last", Num.N.trapLast) * s.eff.fortDur * (1.0 + s.eff.fortMergeDur if merged else 1.0)))


## Waves a Trap waits face-down before it arms: its card's delay, 1 sooner at rank 3, never under 1.
static func arm_of(s: Dictionary, name: String) -> float:
	var fx := fx_of(s, name)
	if fx.get("k") != "fort" or fx.get("monument"): return 0.0
	return maxf(1.0, fx.get("arm", 1.0) - (1.0 if rank_in(s, name) >= 3.0 else 0.0))


## The wave a Trap set now counts as its own (it never works in it): the wave on the field, or the next one between waves.
static func own_wave(s: Dictionary) -> float:
	return s.wave + 1.0 if field_clear(s) else s.wave


## A fort as built (no board effects yet: mk_fort adds a wall's fortress health). A Trap lies face-down (on false) until wave armAt.
static func new_fort(s: Dictionary, c: Dictionary, active := false) -> Dictionary:
	var f := { "uid": c.uid, "card": c, "t": 0.0, "lvl": 1.0, "copies": [], "armed": true, "left": fort_dur(s, c.name), "on": active,
		"armAt": own_wave(s) + arm_of(s, c.name) }
	if c.get("grow0"): f.grow = c.grow0
	if c.get("grows0"): f.grows = true
	if c.get("lv0"):
		f.lvl = c.lv0
	if c.get("imb"): f.left = Imbue.FOREVER
	var also = fx_of(s, c.name).get("also")
	if also:
		f.also = new_fort(s, half2(s, c, also), active)
	return f


## Waves until a face-down Trap arms (0 once it works).
static func arms_in(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if trap_on(f) else maxf(1.0, f.get("armAt", s.wave + 1.0) - Imbue.sooner(s, f) - s.wave)


## Waves still to pass before a face-down Trap activates, as the player counts them: the card's own number when it is set, one
## less as each wave ends, 0 when the next wave called activates it.
static func waves_to_go(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if trap_on(f) else maxf(0.0, f.get("armAt", s.wave + 1.0) - Imbue.sooner(s, f) - own_wave(s))


static func mk_fort(s: Dictionary, c: Dictionary, active := false) -> Dictionary:
	var f: Dictionary = new_fort(s, c, active)
	if trap_on(f):
		wall_up(s, f)
		if f.get("also") != null:
			wall_up(s, f.also)
	c.erase("lv0")
	c.erase("grow0")
	if not Fusion.is_fused(c.name):
		c.erase("grows0")
	c.erase("lost")
	return f


## A Trap is working (face-up; old saves always are).
static func trap_on(f) -> bool:
	return f != null and f.get("on") != false


## A Trap's bonus sign: it is stronger against enemies with that wave sign (the preview lights it up).
static func sign_of(s: Dictionary, name: String):
	return fx_of(s, name).get("sign")


## A face-down Trap turns up: its timer, effects and wall health start now.
static func activate(s: Dictionary, f: Dictionary, i: float, why: String) -> void:
	if trap_on(f):
		return
	f.on = true
	f.t = 0.0
	f.armed = true
	s.trapsArmed = true
	wall_up(s, f)
	forts_changed(s)
	Ledger.note(s.led, "trap:on")
	s.fx.append({ "e": "trap", "pad": i, "name": f.card.name, "why": why })
	var fx = fx_of(s, f.card.name)
	if fx.get("floodgate"):
		s.nextTurretDisc += fx.get("floodDisc", 1.0)  # Floodgate: Discount 1 on your next turret, when it activates
	if fx.get("seedVault"):
		vault_sow(s, fx.seedVault, f.lvl)  # Seed Vault: a Seed of the last turret lost
	if f.get("also") != null:
		activate(s, f.also, i, why)


## Does an enemy carry this sign?
static func has_sign(e: Dictionary, sign_: String) -> bool:
	match sign_:
		"swift": return e.swift
		"armour": return e.armoured
		"ranged": return e.get("ranged", false)
		"elite": return e.get("elite") or e.get("boss")
	return false


## Mantlet (Trap): towers within its reach take less damage while it works.
static func guard_at(s: Dictionary, i, ranged := false) -> float:
	if i == null:
		return 1.0
	var g: float = 1.0
	for pair in forts(s):
		var f = pair[0]
		var j = pair[1]
		if not trap_on(f):
			continue
		var m = fx_of(s, f.card.name).get("mantlet")
		if m and RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= Num.N.monReach:
			g = minf(g, 1.0 - m * (Num.N.mantletRanged if ranged else 1.0) * minf(1.6, f_mult(s, f)))
	g *= Heroes.shelter(s, int(i)) * Landless.mortar(s, int(i))
	return maxf(0.2, g)


## A Monument placed (or leveled up) between waves gets every wave its card says.
static func start_fresh(s: Dictionary, f: Dictionary) -> void:
	if is_monument(s, f.card.name) and field_clear(s):
		f.fresh = true


## Each wave call: face-up Traps spend a wave (at 0 they crumble into the discard pile), then face-down Traps whose wave has
## come flip face-up and work from this wave on.
static func traps_age(s: Dictionary) -> void:
	for i in s.back.size():
		var f = s.back[i]
		if f == null: continue
		if f.get("fresh"):
			f.erase("fresh")
			continue
		if not trap_on(f) or f.get("under") or s.eff.fortsForever or _feasts(s, f) or Landless.founded(s, i): continue
		f.left -= 1.0
		if f.left > 0.0: continue
		f.card.lost = true
		s.fx.append({ "e": "say", "title": "Monument" if is_monument(s, f.card.name) else "Trap", "text": f.card.name + " ran out and is now in your discard pile." })
		gear_back(s, f, i)
		clear_fort(s, i)
		if not is_monument(s, f.card.name): Heroes.leftovers(s, i)
	for i in s.back.size():
		var f = s.back[i]
		if f != null and not trap_on(f) and s.wave >= f.get("armAt", 0.0) - Imbue.sooner(s, f):
			activate(s, f, i, "armed")


# ---------------- earth (Thornmarch): Grows, Ripen, Seeds, thorn patches, Burrowing ----------------
## Growth's multiplier: +N.growPer a wave at first, tapering (no cap) so a turret that stands for 80 waves doesn't outrun every
## enemy: 1 + growPer × T × ln(1 + g / T) with T = N.growTaper (0 = no taper).
static func gm(g: float) -> float:
	return 1.0 + Num.N.growPer * Num.N.growTaper * log(1.0 + g / Num.N.growTaper)


## Does a card Ripen in hand: its own text, or Ripen given by Patience, Fallow Field or the Almanac (a card that boosts a keyword gives it).
static func ripens(s: Dictionary, c: Dictionary) -> bool:
	return c.get("ripen") or fx_of(s, c.name).get("ripen")


## Does a turret Grow each wave: its card, a card that gave it Grows, or an equip that gives it (a card that boosts
## a keyword gives that keyword to a card that lacks it). A Seed doesn't; Elder Hedge grows by hits instead.
static func grows_t(s: Dictionary, t: Dictionary) -> bool:
	var fx = fx_of(s, t.card.name)
	if t.get("sowAt") != null or fx.get("hitGrow"):
		return false
	return fx.get("grows") or t.get("grows") or last_sum(s, "growMore") or t.equips.any(func(q): return fx_of(s, q.name).get("giveGrow"))


static func grows_f(s: Dictionary, f: Dictionary) -> bool:
	return f.get("grows") or gear_fx(s, f).any(func(q): return q.get("giveGrow")) or fx_of(s, f.card.name).get("grows")


## A turret grows n: it hits harder, and the health it gains is added to what it has.
static func grow_tower(s: Dictionary, t: Dictionary, n: float) -> void:
	if n <= 0.0:
		return
	var was: float = t.max
	t.grow = t.get("grow", 0.0) + n
	rehp(s, t)
	t.hp = minf(t.max, t.hp + t.max - was)


## Root Anchor: boss skills can't move this turret or strip its growth.
static func anchored(s: Dictionary, t: Dictionary) -> bool:
	return t.equips.any(func(q): return fx_of(s, q.name).get("anchor"))


## Cards going back to the deck, hand or discard pile: a sprouted turret turns back into its Seed; Seed Vault's own Seeds leave.
static func home(cs: Array) -> Array:
	return cs.filter(func(c): return not c.get("vanish")).map(as_seed)


## A sprouted turret's card is its Seed again.
static func as_seed(c: Dictionary) -> Dictionary:
	return J.lay([c, { "name": c.sprout, "sprout": null }]) if c.get("sprout") else c


## A Seed just built: it sprouts after its card's waves (Sow 0: at once).
static func plant(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	var sow = fx_of(s, t.card.name).get("sow")
	if sow == null:
		fit_trap(s, i)
		return
	t.sowAt = s.wave + sow.n
	if sow.n <= 0.0:
		sprout(s, i)


## A Seed sprouts into its turret (a token that turns back into the Seed card when it leaves the board).
static func sprout(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	var sow = fx_of(s, t.card.name).get("sow")
	t.erase("sowAt")
	t.builtW = s.wave
	t.builtAt = s.t
	var was: Dictionary = t.card
	if sow != null:
		t.card = { "uid": was.uid, "name": sow.into, "disc": 0.0, "pow": was.get("pow", 1.0) * sow.get("pow", 1.0), "sprout": was.name, "vanish": was.get("vanish") }
		if sow.get("lvl"): t.lvl = maxf(t.lvl, sow.lvl)
		s.fx.append({ "e": "say", "title": "Grown", "text": was.name + " grew into a " + sow.into + "." })
		fit_tower(s, t, was)  # what the Seed was planted with (Compost, Graftwork)
	rehp(s, t)
	t.hp = t.max
	if sow != null and sow.get("grown"): grow_tower(s, t, sow.grown)
	fit_trap(s, i)


## Seed Vault: plant a Seed of the last turret lost on a free pad (it sprouts in n waves; it leaves the siege when it falls).
static func vault_sow(s: Dictionary, n: float, lvl: float) -> void:
	var name = s.lastLost
	var pad: float = free_pad(s)
	if not name or pad < 0.0:
		return
	var c: Dictionary = inst(s, name)
	c.vanish = true
	var t: Dictionary = mk_tower(s, c, 0.0)
	t.erase("toy")  # the Vault built this one, not you
	t.sowAt = s.wave + n
	if lvl > t.lvl:
		t.lvl = lvl
		rehp(s, t)
		t.hp = t.max
	s.slots[pad] = t
	s.fx.append({ "e": "say", "title": "Seed Vault", "text": "Seed Vault planted a Seed of " + name + "." })


## A thorn patch where a Seeded enemy fell or a Rootwork shell landed (the oldest goes when there are N.patchMax).
static func add_patch(s: Dictionary, p: Dictionary, waves: float) -> void:
	if s.patches.size() >= Num.N.patchMax:
		s.patches.pop_front()
	s.patches.append({ "x": p.x, "y": p.y, "left": waves, "grow": 0.0, "uid": -100.0 - J.post(s, "uid", 1.0) })


## Burrowing: under the road (nothing can hit it or put a status on it) on its stretch, or while a boss digs.
static func under(s: Dictionary, e: Dictionary) -> bool:
	if Omens.away(s, e) or e.get("down") != null: return true
	var dug: bool = e.get("digUntil", 0.0) > s.t or not e.get("up") and e.get("burrowAt") != null and e.y <= e.burrowAt and e.y > e.burrowTo
	return dug and not last_sum(s, "noBurrow")


## Bring a Burrowing enemy up for good.
static func surface(s: Dictionary, e: Dictionary) -> void:
	if not under(s, e) or Omens.away(s, e):
		return
	e.up = true
	e.digUntil = 0.0
	Ledger.note(s.led, "surface")


## Cards of yours that Grow (Tithe Barn).
static func growing(s: Dictionary) -> float:
	return s.slots.filter(func(t): return t != null and grows_t(s, t)).size() + forts(s).filter(func(p): return grows_f(s, p[0])).size()


## Thorns: an enemy striking a turret, the hero or the walls takes N.thornDps a second per stack; one striking a turret also gets
## the turret's own strike statuses (Thornback, Elder Hedge, Bark Plating), and Elder Hedge grows every hitGrow seconds of hits.
static func strike(s: Dictionary, e: Dictionary, dt: float, on = null) -> void:
	var th: float = stacks(s, e, "thorns")
	if th:
		var was: String = s.src
		s.src = "status"
		damage(s, e, Num.N.thornDps * th * dt)
		s.src = was
	if on == null:
		return
	var fx = fx_of(s, on.card.name)
	if fx.get("strikeOn") != null:
		apply_on(s, e, fx.strikeOn, on.uid)
	for q in on.equips:
		var own = fx_of(s, q.name).get("strikeOn")
		if own != null: apply_on(s, e, own, q.uid)
	if fx.get("hitGrow"):
		on.hitT = on.get("hitT", 0.0) + dt
		while on.hitT >= fx.hitGrow:
			on.hitT -= fx.hitGrow
			grow_tower(s, on, 1.0)


## What some evolved buildings give each wave.
static func evo_wave(s: Dictionary, on: Dictionary) -> void:
	var fx = fx_of(s, on.card.name)
	if fx.get("evoMana"): gain_mana(s, fx.evoMana)
	if fx.get("evoAff"): gain_affinity(s, fx.evoAff)
	for i in int(fx.get("evoDraw", 0.0)): draw_one(s)


## Each wave call: turrets and Traps that Grow grow (Scythe Wheel twice after a crowd, Bark Plating twice above half health,
## Gearwork Loader 1 more every 3 waves), Seeds sprout, Windmill Battery draws, Elder Hedge mends, patches age and grow.
static func earth_wave(s: Dictionary) -> void:
	# Long Rain
	var more: float = last_sum(s, "growMore")
	var sooner: float = last_sum(s, "seedSooner")
	var lush: float = 0.0
	for p in forts(s):
		if trap_on(p[0]): lush += fx_of(s, p[0].card.name).get("evoGrow", 0.0)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null:
			continue
		if t.get("sowAt") != null:
			if s.wave >= t.sowAt - sooner:
				sprout(s, i)
			continue
		if not t.get("grows") and equips_of(s, i).any(func(q): return fx_of(s, q.name).get("giveGrow")):
			t.grows = true  # a fused Trap's equip gives it too
		var fx = fx_of(s, t.card.name)
		var age: float = s.wave - t.get("builtW", 0.0)
		if grows_t(s, t):
			var own := equips_of(s, i)
			var n: float = 1.0 + (1.0 if t.get("crowdW") and fx.get("growCrowd") else 0.0)
			if t.hp > t.max / 2.0 and equip_has(s, own, "growFast"): n += 1.0
			if age > 0.0 and fmod(age, 3.0) == 0.0 and equip_has(s, own, "growEvery3"): n += 1.0
			grow_tower(s, t, n + more + lush)
			if more: t.grows = true
		t.crowdW = false
		if fx.get("repairPerGrow") and t.get("grow"):
			t.hp = minf(t.max, t.hp + t.max * fx.repairPerGrow * t.grow)
		if fx.get("drawEvery") and age > 0.0 and fmod(age, fx.drawEvery) == 0.0:
			draw_one(s)
	for pair in forts(s):
		var f: Dictionary = pair[0]
		if not grows_f(s, f): continue
		var gear := gear_fx(s, f)
		var age: float = s.wave - f.get("armAt", s.wave)
		f.grow = f.get("grow", 0.0) + 1.0
		if f.left > fort_dur(s, f.card.name) / 2.0 and gear.any(func(q): return q.get("growFast")): f.grow += 1.0
		if age > 0.0 and fmod(age, 3.0) == 0.0 and gear.any(func(q): return q.get("growEvery3")): f.grow += 1.0
	_oaks(s)
	for p in s.patches: p.left -= 1.0
	s.patches = s.patches.filter(func(p): return p.left > 0.0)
	for p in s.patches: p.grow += 1.0


# ---------------- wave signs and the preview ----------------
## Roll wave w's signs: from wave N.signsFrom most waves carry one sign, some two; boss waves carry Elite (and the boss's own traits).
static func roll_plan(s: Dictionary, w: float, ahead := []) -> Dictionary:
	var signs: Array = []
	if fmod(w, 10.0) == 0.0:
		var b: Dictionary = boss_at(s.realm, w)
		signs.append("elite")
		if b.get("swift"):
			signs.append("swift")
		if b.get("armoured"):
			signs.append("armour")
		return { "w": w, "signs": signs }
	# Spoils from hard waves: every N.spoilEvery waves fought bring an elite that carries a bonus pick;
	# once Spoils are open, elites come only then (so picks keep their pace)
	var carry: bool = elite_due(s, w) and not ahead.any(func(p): return p.w < w and fmod(p.w, 10.0) != 0.0 and p.signs.has("elite") and elite_due(s, p.w))
	if carry:
		signs.append("elite")
	if w < Num.N.signsFrom:
		return { "w": w, "signs": signs }
	# Ranged counts twice: ranged shooters come only on Ranged waves, and they should stay common
	var pool := ["swift", "armour", "ranged", "ranged", "crowd"]
	if s.sp.cfg == null: pool.append("elite")
	var roll: float = s.r.next()
	var more := 0 if roll < 0.15 else (1 if roll < 0.8 else 2)
	if carry: more = 0 if roll < 0.5 else 1
	for j in more:
		var g: String = pool[s.r.pick(pool.size())]
		signs.append(g)
		pool = pool.filter(func(x: String): return x != g)
	return { "w": w, "signs": signs }


## Wave w's elite carries a bonus pick: Spoils are open and w is (or is past) the next N.spoilEvery-th wave fought. Never a boss wave.
static func elite_due(s: Dictionary, w: float) -> bool:
	return s.sp.cfg != null and Num.N.spoilEvery > 0.0 and fmod(w, 10.0) != 0.0 and w - s.start + 1.0 >= s.sp.eliteDue


## The plans rolled so far; an older save may know the next wave's only.
static func _plans(s: Dictionary) -> Array:
	return s.plans if s.plans != null else ([s.plan] if s.plan != null else [])


## The next N.previewWaves waves' plans, rolled ahead (Traps arm in waves, so you plan them a few waves out).
## Keeps the ones still to come and rolls the rest; s.plan is the next wave's.
static func refill_plans(s: Dictionary) -> Array:
	var keep: Array = J.sort(_plans(s).filter(func(p): return p.w > s.wave), func(a, b): return a.w - b.w)
	var out: Array = []
	for k in range(1, floori(Num.N.previewWaves) + 1):
		var w: float = s.wave + k
		var old = J.find(keep, func(p): return p.w == w)
		out.append(old if old != null else Omens.signs(s, roll_plan(s, w, out)))
	s.plans = out
	s.plan = out[0]
	return out


## What the next wave brings, by sign (the numbers the preview shows); k waves further on with k > 0.
static func preview_wave(s: Dictionary, k := 0.0) -> Dictionary:
	return preview_for(s, _plan_of(s, s.wave + 1.0 + k))


static func _plan_of(s: Dictionary, w: float) -> Dictionary:
	return J.nn(J.find(_plans(s), func(p): return p.w == w), { "w": w, "signs": [] })


static func preview_for(s: Dictionary, plan: Dictionary) -> Dictionary:
	var w: float = plan.w
	var crowd: bool = plan.signs.has("crowd")
	var b: Dictionary = boss_at(s.realm, w) if fmod(w, 10.0) == 0.0 else {}
	var out := { "w": w, "mobs": Omens.many(s, w, mobs_for(w, crowd)), "swift": 0.0, "armour": 0.0, "ranged": 0.0,
		"elite": 1.0 if plan.signs.has("elite") and not b else 0.0, "crowd": crowd, "boss": b.get("name", "") }
	for i in ceili(out.mobs):
		var t: Dictionary = mob_traits(w, i, plan.signs)
		if t.swift: out.swift += 1.0
		if t.armoured: out.armour += 1.0
		if t.ranged: out.ranged += 1.0
	if b.get("swift"): out.swift += b.get("n", 1.0)
	if b.get("armoured"): out.armour += b.get("n", 1.0)
	if Omens.on(s, "giants") and Omens.giants(w): out.giants = true
	if Omens.strolls(s, w): out.stroll = boss_at(s.realm, w + Omens.EARLY).name
	return out


## Mobs in wave w (a Crowd wave brings ×N.crowdMobs, each weaker).
static func mobs_for(w: float, crowd: bool) -> float:
	return J.rnd(Num.mobs_in(w) * (Num.N.crowdMobs if crowd else 1.0))


## The traits of mob i in wave w: Swift waves make every 3rd mob Swift, Armour waves every 4th Armoured, Ranged waves 3 mobs in 4
## ranged (other waves bring none, so the Ranged sign means something).
static func mob_traits(w: float, i: float, signs: Array) -> Dictionary:
	return { "swift": signs.has("swift") and fmod(i, 3.0) == 0.0, "armoured": signs.has("armour") and fmod(i, 4.0) == 1.0,
		"ranged": signs.has("ranged") and w >= Num.N.rangedFrom and fmod(i, 4.0) != 3.0 }


# What a play does to the pad it lands on, shared by play() and the drop preview, so the preview is the pad after the drop.
## The same card merged on: one level up, the stronger power kept, full health; a fort is rebuilt to its merged duration.
static func level_up(s: Dictionary, on: Dictionary, c: Dictionary, paid: float) -> void:
	var pow_: float = maxf(on.card.get("pow", 1.0), c.get("pow", 1.0) * fx_of(s, on.card.name).get("evoPow", 1.0))
	if on.has("equips"):
		on.lvl = maxf(on.lvl, c.get("lv0", 0.0)) + 1.0 + Imbue.levels(c)
		c.erase("lv0")
		Omens.stamp(s, on)
		on.copies.append(c)
		on.paid += paid
		on.card.pow = pow_
		if c.get("x"): on.card.x = maxf(on.card.get("x", 0.0), c.x)
		rehp(s, on)
		on.hp = on.max
		return
	on.lvl += 1.0
	on.copies.append(c)
	on.card.pow = pow_
	on.left = Imbue.FOREVER if Imbue.on(on) != null else fort_dur(s, on.card.name, true)
	start_fresh(s, on)


## The equips that work on the turret on pad i: its own, and those a fused Trap beside it gives.
static func equips_of(s: Dictionary, i: float) -> Array:
	var own: Array = J.nn(J.g(J.at(s.slots, i), "equips"), [])
	if not placed(s, i):
		return own
	var got := []
	for pair in forts(s):
		var f: Dictionary = pair[0]
		var gives = fx_of(s, f.card.name).get("gives") if trap_on(f) else null
		if gives and RealmMap.gap(pad_at(s, i), pad_at(s, pair[1]), Num.N.laneWidth) <= Num.N.nbReach:
			got.append({ "uid": f.uid, "name": gives, "disc": 0.0, "pow": card_pow(s, gives) * extra(s, f.card) })
	if not own.is_empty(): got.append_array(_crowned(s, int(i), own))
	return own + got if got else own


## An equip attached: each one +25% tower health, the new health added to what it has.
static func attach(s: Dictionary, tw: Dictionary, c: Dictionary, paid: float) -> void:
	tw.equips.append(c)
	var also = fx_of(s, c.name).get("also")
	if also:
		tw.equips.append(J.mix([half2(s, c, also), { "built": false }]))
	tw.paid += paid
	var was: float = tw.max
	rehp(s, tw)
	tw.hp += tw.max - was
	preheat(s, tw)


## An equip on a Trap. Bark Plating's extra health is extra waves; Heat Sink rank 3 starts it at full Heat.
static func attach_trap(s: Dictionary, f: Dictionary, c: Dictionary) -> void:
	var also = fx_of(s, c.name).get("also")
	var add: Array = [c]
	if also: add.append(J.mix([half2(s, c, also), { "built": false }]))
	J.dflt(f, "gear", []).append_array(add)
	for x in add:
		var e: Dictionary = fx_of(s, x.name)
		if e.get("hpAdd"): f.left += J.rnd(e.hpAdd * Num.N.gearWaves)
		if e.get("wake"): activate(s, f, s.back.find(f), "armed")  # Tripwire
		if e.get("heatStart"): f.heat = 1.0


## A Trap crumbles: its equips come back to your hand (the discard pile takes what doesn't fit); a Graft instead goes to the nearest
## turret or Trap with the growth (rank 2: and the other equips).
static func gear_back(s: Dictionary, f: Dictionary, i: float) -> void:
	var gear: Array = f.get("gear", [])
	f.gear = []
	if not gear:
		return
	Frost.lost(s, gear)
	var graft: float = J.find_ix(gear, func(q): return fx_of(s, q.name).get("graft"))
	var to: float = -1.0
	if graft >= 0.0:
		to = _nearest_pad(s, i, func(j: int): return s.slots[j].get("sowAt") == null if s.slots[j] != null else s.back[j] != null and equip_fits(s, gear[graft].name, j))
	if to >= 0.0:
		var t = s.slots[to]
		for q in _grafted(s, gear, graft):
			if t != null: attach(s, t, q, 0.0)
			elif equip_fits(s, q.name, to): attach_trap(s, s.back[to], q)
			else: gear.append(q)
		if t != null: grow_tower(s, t, f.get("grow", 0.0))
		else: s.back[to].grow = s.back[to].get("grow", 0.0) + f.get("grow", 0.0)
	for c in home(gear):
		c.disc = 0.0
		c.pow = 1.0
		c.erase("stoke")
		(s.hand if s.hand.size() < s.handMax else s.discard).append(c)


## The pad nearest to pad i (never i itself) that `ok` agrees to, or -1.
static func _nearest_pad(s: Dictionary, i: float, ok: Callable) -> float:
	var best: float = -1.0
	var least: float = 1e9
	for j in s.slots.size():
		if j == i or not ok.call(j): continue
		var d: float = RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
		if d < least:
			least = d
			best = j
	return best


## Takes the Graft out of a list of equips, rank 2 all the others with it.
static func _grafted(s: Dictionary, equips: Array, graft: float) -> Array:
	return J.splice(equips, 0.0, equips.size(), []) if fx_of(s, equips[graft].name).get("graftEquips") else J.splice(equips, graft, 1.0, [])


static func gear_fx(s: Dictionary, f: Dictionary) -> Array:
	return f.get("gear", []).map(func(c): return fx_of(s, c.name))


static func gear_of(s: Dictionary, f: Dictionary) -> Dictionary:
	if not f.get("gear"): return NO_GEAR
	var g: Dictionary = J.mix([NO_GEAR, { "on": {} }])
	for c in f.gear:
		var q: Dictionary = fx_of(s, c.name)
		var a: Dictionary = equip_adds(q, c.get("pow", 1.0), c.get("stoke"))
		g.dmg += a.dmg + c.get("bite", 0.0)
		g.rate += a.rate + Frost.valve(s, q)
		for k in J.keys(a.on):
			g.on[k] = g.on.get(k, 0.0) + a.on[k]
		if q.get("pierce"):
			g.reach = maxf(g.reach, 2.0 if q.pierce >= 4.0 else 1.0)
		if q.get("reach"): g.reach = maxf(g.reach, q.reach)
		if q.get("crit4"):
			g.critEvery = minf(g.critEvery, q.get("critEvery", 4.0)) if g.critEvery else q.get("critEvery", 4.0)
			g.critMult = maxf(g.critMult, q.get("critMult", 2.0))
		if q.get("undertowFirst"):
			g.under = maxf(g.under, 1.0 if q.undertowFirst is bool else q.undertowFirst)
		g.vsDrag += q.get("vsDragged", 0.0)
		g.vsSoak += q.get("vsSoaked", 0.0)
		g.vsThorn += q.get("vsThorned", 0.0)
		g.vsBurn += q.get("vsBurn", 0.0)
		if q.get("noOverheat"):
			g.noOverheat = true
			g.heat = true
		if q.get("heatFast"):
			g.heat = true
			g.heatFast *= q.heatFast
		if q.get("heatTop"):
			g.heatTop = maxf(g.heatTop, q.heatTop)
	return g


## A hit's bonus against the statuses on an enemy.
static func gear_vs(s: Dictionary, e: Dictionary, g: Dictionary) -> float:
	var x := 1.0
	if g.vsDrag and stacks(s, e, "drag") > 0.0: x *= 1.0 + g.vsDrag
	if g.vsSoak and stacks(s, e, "soak") > 0.0: x *= 1.0 + g.vsSoak
	if g.vsThorn and stacks(s, e, "thorns") > 0.0: x *= 1.0 + g.vsThorn
	return x * burn_x(s, e, g.vsBurn)  # no Drought: that is for turrets


## How far a Trap's hits reach, its Pierce equips included.
static func trap_reach_of(s: Dictionary, f: Dictionary) -> float:
	var fx := fx_of(s, f.card.name)
	var own: float = Num.N.trapReach
	if fx.get("moat") or fx.get("bank") or fx.get("trench"): own = reach_of(s, f.card.name)
	elif WALLS.has(f.card.name): own = Num.N.rubbleReach
	elif fx.get("cairnR"): own = fx.cairnR * Num.N.rangeUnit
	return (own + f.get("wide", 0.0) + gear_of(s, f).reach * Num.N.rangeUnit) * (Imbue.WIDE if Imbue.on_has(s, f, "broad") else 1.0)


## An equipped Zone or Rubble's Undertow: its first enemy every N.trapEvery seconds.
static func zone_under(s: Dictionary, f: Dictionary, e: Dictionary, g: Dictionary) -> void:
	if g.under and s.t >= f.get("undT", 0.0):
		f.undT = s.t + Num.N.trapEvery / g.under
		apply(s, e, "undertow", 1.0, f.uid)


## Heat (a turret's, or an equipped Trap's): its rate multiplier now, or 0 while it Overheats.
static func heat_rate(s: Dictionary, h: Dictionary, dt: float, gain: float, over: float, q: Dictionary, spare: Callable) -> float:
	if h.get("hot", 0.0) > 0.0:
		h.hot -= dt
		return 0.0
	if live(s):
		# Bellows Pipe: full Heat sooner, but no sooner an Overheat
		h.heat = minf(1.0, h.get("heat", 0.0) + dt * gain * q.heatFast)
		h.warm = h.get("warm", 0.0) + dt * gain if q.heatFast > 1.0 else h.heat
		if h.warm >= 1.0 and not q.noOverheat and not spare.call():
			h.hot = over
			h.warm = 0.0
			h.heat = 0.0
	else:
		h.heat = maxf(0.0, h.get("heat", 0.0) - dt / Num.N.heatS)
		h.warm = maxf(0.0, h.get("warm", 0.0) - dt / Num.N.heatS)
	return 1.0 + h.get("heat", 0.0) * q.heatTop  # Bellows Pipe rank 3: ×3 at full Heat


## Heat Sink rank 3: its turret starts at full Heat, when it is equipped and at each wave.
static func preheat(s: Dictionary, t: Dictionary) -> void:
	if t.get("sowAt") == null and t.equips.any(func(q): return fx_of(s, q.name).get("heatStart")):
		t.heat = 1.0


## Reinforced Mount rank 3: a replaced tower's equips move to the new turret.
static func kept_equips(s: Dictionary, old) -> Array:
	return old.equips.duplicate() if old != null and equip_has(s, old.equips, "keepEquips") else []


## The first empty pad (pads are listed best first).
static func free_pad(s: Dictionary) -> float:
	return J.find_ixi(s.slots, func(t, i: float): return t == null and J.at(s.back, i) == null)


## The site of the map that pad i stands on.
static func _site(s: Dictionary, i: float) -> Dictionary:
	var id = J.at(s.padIds, i)
	var site = J.at(RealmMap.map_of(s.realm).sites, id) if id != null else null
	return site if site != null else { "pt": { "x": 0.5, "y": 50.0 }, "on": true }


static func pad_at(s: Dictionary, i: float) -> Dictionary:
	return _site(s, i).pt


## Is pad i on the path (towers or forts) or beside it (towers only, out of melee reach)?
static func on_path(s: Dictionary, i: float) -> bool:
	return _site(s, i).on


## Sites the player may open now (none while there is no pad unlock to spend: locked sites stay hidden).
static func candidates(s: Dictionary) -> Array:
	if s.padPicks <= 0.0: return []
	return range(RealmMap.map_of(s.realm).sites.size()).map(func(k): return float(k)).filter(func(k): return not s.padIds.has(k))


## Open a site as a new, empty pad (spends a pad unlock). Returns the new pad's index, or -1.
static func open_pad(s: Dictionary, site: float) -> float:
	if s.padPicks <= 0.0 or J.has(s.padIds, site) or J.at(RealmMap.map_of(s.realm).sites, site) == null:
		return -1.0
	s.padPicks -= 1.0
	s.padIds.append(site)
	s.slots.append(null)
	s.back.append(null)
	Ledger.note(s.led, "site")
	Ledger.top(s.led, "mx:sites", s.slots.size())
	return s.slots.size() - 1.0


static func clear_fort(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if f == null:
		return
	s.back[i] = null
	un_fort(s, f)
	var cards := home([f.card] + f.copies + f.get("gear", []))
	for c in cards: c.erase("stoke")
	s.discard.append_array(cards)
	forts_changed(s)


static func clear_tower(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	s.slots[i] = null
	s.discard.append_array(home([t.card] + t.copies + t.equips))
	if J.g(J.at(s.back, i), "under"):
		clear_fort(s, i)


## An enemy hits a turret. The Ledger keeps the wear in mana (at the target level turrets should fall a
## little faster than 2 mana and 1 card a wave can replace them): the share of its health lost × the mana it cost.
static func hurt_turret(s: Dictionary, p: Dictionary, dmg: float) -> void:
	var hit: float = minf(maxf(0.0, p.hp), dmg)
	p.hp -= dmg
	var worth: float = p.paid
	if not worth: worth = J.num(Cards.CARD.get(p.card.name, {}).get("cost"))
	Ledger.note(s.led, "twear", hit / maxf(1.0, p.max) * (worth if worth else 2.0))


## A tower or fort at 0 health falls: it goes to the discard pile with its copies and equips.
static func fall_pad(s: Dictionary, i: float) -> void:
	var lost = J.at(s.slots, i)
	# Root and Branch (Reflex): the turret doesn't fall
	if lost != null and lost.get("sowAt") == null and reflex(s, "fall", i):
		return
	if Landless.falls(s, int(i)): return
	lost = J.at(s.slots, i)
	var fort = J.at(s.back, i)
	for on in [lost, fort]:
		if on == null: continue
		for c in [on.card] + on.copies + on.get("equips", []):
			c.disc = 0.0
			c.pow = 1.0
			c.erase("stoke")
	if lost != null:
		lost.card.lost = true
		Ledger.note(s.led, "tfall")
		Frost.lost(s, lost.equips)
		s.lastLost = lost.card.sprout if lost.card.get("sprout") else lost.card.name
		# Graft: the growth (rank 2: and the other equips) passes to the nearest turret, and the Graft goes with it
		var graft: float = J.find_ix(lost.equips, func(q): return fx_of(s, q.name).get("graft"))
		var to: float = _nearest_pad(s, i, func(j: int): return s.slots[j] != null and s.slots[j].get("sowAt") == null) if graft >= 0.0 else -1.0
		if to >= 0.0:
			for q in _grafted(s, lost.equips, graft): attach(s, s.slots[to], q, 0.0)
			grow_tower(s, s.slots[to], lost.get("grow", 0.0))
		var patch = fx_of(s, lost.card.name).get("fallPatch")
		if patch: add_patch(s, pad_at(s, i), patch)  # Thornback rank 3
		Frost.comes_back(s, lost)
		Imbue.fallen(s, lost)
	clear_tower(s, i)
	clear_fort(s, i)
	if lost != null:
		var vault = J.find(forts(s), func(p): return trap_on(p[0]) and fx_of(s, p[0].card.name).get("seedVault"))
		if vault != null: vault_sow(s, fx_of(s, vault[0].card.name).seedVault, vault[0].lvl)
	for e in s.enemies:
		if e.get("tgt") == i:
			e.tgt = null
	s.fx.append({ "e": "lost", "pad": i, "name": (lost if lost != null else fort).card.name if lost != null or fort != null else "" })


## How much a pad draws enemies: towers 10, low-profile siege towers 4; forts and empty pads 0 (forts can't be attacked).
static func threat_of(s: Dictionary, i: float) -> float:
	var t = J.at(s.slots, i)
	if t == null or t.get("sowAt") != null:
		return 0.0  # enemies ignore a Seed
	return Num.N.threatTaunt if fx_of(s, t.card.name).get("taunt") else tower_threat(t.card.name)


static func tower_threat(name: String) -> float:
	return Num.N.threatLow if LOW.has(name) else Num.N.threatTower


## A tower's own range in map units (whole units × 10), else the default for its hit type: read only through reach_of.
static func tower_range(fx: Dictionary) -> float:
	return fx.range * Num.N.rangeUnit if fx.get("range") else Num.N["range"].get(fx.hit, 30.0)


## How far a card reaches from its pad, in map units: the one owner of reach. A turret's range at its rank plus Spyglass
## (s.eff.rangeAdd); a Moat's or Fire Trench's zone (Moat rank 2: ×1.3); 0 for the rest. Turrets fire, pulse, find
## Neighbours and are placed with it; the ◎ badge, card detail and drag ring show it.
static func reach_of(s: Dictionary, name: String) -> float:
	var fx := fx_of(s, name)
	if fx.get("k") == "turret":
		return tower_range(fx) + (s.eff.rangeAdd + (last_sum(s, "waterReach") if Cards.has_el(name, "Water") else 0.0)) * Num.N.rangeUnit
	if fx.get("k") != "fort": return 0.0
	if fx.get("moat"): return Num.N.moatReach * (1.3 if fx.get("moatAt") else 1.0) + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if fx.get("bank"): return Num.N.moatReach * (1.3 if fx.get("rp", 1.0) > 1.0 else 1.0)
	return Num.N.auraReach if fx.get("trench") else 0.0


## How far a turret on the map reaches by itself: its card's range, and what the card was imbued with.
static func reach_t(s: Dictionary, t: Dictionary) -> float:
	return reach_of(s, t.card.name) + Imbue.far(s, t)


## How far the turret on this pad reaches, its equips included (Miner's Lamp).
static func reach_at(s: Dictionary, i: float) -> float:
	var t: Dictionary = s.slots[i]
	return reach_t(s, t) + J.reduce(t.equips, 0.0, func(a: float, q): return maxf(a, fx_of(s, q.name).get("reach", 0.0))) * Num.N.rangeUnit


## The circle drawn around a tapped turret or Trap, in map units: a turret's range, or how far a Trap finds enemies or
## Neighbours; 0 for a Trap that works everywhere (Mana Well).
static func circle_of(s: Dictionary, name: String) -> float:
	var own: float = reach_of(s, name)
	if own and Imbue.has(Imbue.now(name), "far"): own += Imbue.FAR * Num.N.rangeUnit
	if Imbue.has(Imbue.now(name), "broad"): own *= Imbue.WIDE
	var fx = fx_of(s, name)
	if own or fx.get("k") != "fort":
		return own
	if fx.get("cairnR"): return (fx.cairnR + fx.get("evoReach", 0.0)) * Num.N.rangeUnit
	if fx.get("barrow") or fx.get("mimic") or fx.get("zone"): return Num.N.trapReach + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if WALLS.has(name): return Num.N.rubbleReach
	if bursts(fx): return Num.N.trapReach
	if fx.get("lookout"): return look_reach(fx)
	return fx.get("watchReach", Num.N.monReach) if fx.get("watchFire") or fx.get("mantlet") else 0.0


## Where an enemy is on the map (its path, how far it still has to walk, a small sideways offset).
static func ep(s: Dictionary, e: Dictionary) -> Dictionary:
	var paths: Array = RealmMap.map_of(s.realm).paths
	return RealmMap.point_at(J.nn(J.at(paths, e.get("path", 0.0)), paths[0]), e.y, (e.x - 0.5) * (RealmMap.PATH_WIDTH - 2.0), Num.N.laneWidth)


## Gain mana; anything past max turns into Affinity, 1 to 1.
static func gain_mana(s: Dictionary, n: float) -> void:
	var room: float = maxf(0.0, s.manaMax - s.mana)
	var add: float = minf(room, n)
	s.mana += add
	if n <= add: return
	gain_affinity(s, n - add)
	if s.sk.get("Overflow"): overflow_volley(s, n - add)


## Overflow (skill): mana past max also fires a volley across the front: 40 damage per point at the front 5.
static func overflow_volley(s: Dictionary, n: float) -> void:
	var was: String = s.src
	s.src = "skill"
	for e in front(s, 5.0):
		damage(s, e, 40.0 * n)
	s.src = was


## The dearest card in hand costs 1 less (`skip`: the one after it).
static func discount_max(s: Dictionary, skip := 0.0) -> void:
	var list: Array = J.sort(s.hand.filter(func(h): return not is_x(h)), func(a, b): return cost_of(s, b) - cost_of(s, a))
	var best = J.at(list, skip)
	if best != null:
		best.disc += 1.0


## A random card in hand that the Discount can still lower (cost 2 or more: no card gets cheaper than 1).
static func discount_rand(s: Dictionary) -> void:
	var pick: Array = s.hand.filter(func(h): return not is_x(h) and cost_of(s, h) > 1.0)
	if pick:
		pick[s.r.pick(pick.size())].disc += 1.0


## Affinity between the element's perks: 10, or 8 for Fire's Blaze with Twin Flames.
static func perk_every(s: Dictionary) -> float:
	var moon := _moon(s)
	if moon: return moon
	return 8.0 if s.affEl == "Fire" and s.sk.get("Twin Flames") else Num.N.swellEvery


## The element's perk fires every perkEvery Affinity: Water's Swell, Fire's Blaze.
static func gain_affinity(s: Dictionary, n: float) -> void:
	var every: float = perk_every(s)
	var before: float = floorf(Frost.earned(s) / every)
	s.aff += n
	if _moon(s): s.tide += n
	s.affMax = maxf(s.affMax, s.aff)
	var perks: float = floorf(Frost.earned(s) / every) - before
	for i in int(perks):
		for k in ceili(s.eff.affDraw):
			if s.hand.size() < s.handMax:
				draw_one(s)  # Stormglass (heirloom), never past the hand limit
	var el: String = s.affEl
	for i in int(perks):
		match el:
			"Fire": blaze(s)
			"Earth": harvest(s)
			_: swell(s)


static func blaze(s: Dictionary) -> void:
	s.blazes += 1.0
	s.blaze = minf(s.blaze + 1.0, 3.0)
	s.fx.append({ "e": "blaze", "n": s.blazes })
	cistern_pay(s)


static func harvest(s: Dictionary) -> void:
	s.fx.append({ "e": "harvest" })
	Ledger.note(s.led, "harvest")
	if harvesting:
		return
	harvesting = true
	gain_mana(s, Num.N.harvestMana)
	draw_one(s)
	cistern_pay(s)
	harvesting = false


## Cistern: when your element's bonus triggers (Swell, Blaze or Early Harvest), +2 mana.
static func cistern_pay(s: Dictionary) -> void:
	if swelling: return
	swelling = true
	for pair in forts(s):
		var f: Dictionary = pair[0]
		var fx := fx_of(s, f.card.name)
		if trap_on(f) and fx.get("cistern"):
			# +1 a level, not ×level: that paid enough for a loop
			gain_mana(s, fx.get("cisternMana", 1.0) + f.lvl - 1.0)
			if fx.get("cisternDraw"):
				draw_one(s)
	swelling = false


static func swell(s: Dictionary) -> void:
	s.swells += 1.0
	s.fx.append({ "e": "swell", "n": s.swells })
	for h in s.hand: h.disc += 1.0
	# under a Moonwheel a Cistern still pays once every 10 Affinity, so cards never pay for themselves
	if not _moon(s): cistern_pay(s)
	elif s.tide >= Num.N.swellEvery:
		s.tide -= Num.N.swellEvery
		cistern_pay(s)
	for f in forts(s):
		var wash = fx_of(s, f[0].card.name).get("swellOn")
		if wash and trap_on(f[0]): for e in live(s): apply_on(s, e, wash, f[0].uid)
		if fx_of(s, f[0].card.name).get("moon"): f[0].t -= 1.0  # seen at work
	for tu in s.slots:
		if tu == null: continue
		var fx := fx_of(s, tu.card.name)
		if not fx.get("fountain"): continue
		for e in live(s):
			damage(s, e, Num.N.fountainDmg * s.aff)
			if fx.get("fountainOn") != null: apply_on(s, e, fx.fountainOn, tu.uid)


## Spell damage from the chain (1 = as written on the card).
static func spell_power(s: Dictionary) -> float:
	return 1.0 + Num.N.chain * s.chain


## The chain a spell plays into: the running chain if it is related (same element, or either is Neutral), else 0 (it breaks).
static func chain_for(s: Dictionary, name: String) -> float:
	var el: String = Cards.element_of(name)
	return s.chain if el == "Neutral" or s.chainEl == "Neutral" or Cards.has_el(name, s.chainEl) else 0.0


static var _blows := 0.0


const BLOWS := ["shot", "falcon", "shard", "burst", "cast"]  ## events that say so before they hurt; lands() needs them


## What is shown must land before it hurts. The rules settle a shot, a Burst, a spell or a hero's blow at once, but the map needs
## time to show it: so everything that came of one (since `from` in s.fx) carries its number as "by", and field.gd holds it back
## until the shot, the spikes or the blade is there. New things that hurt from afar must tell so BEFORE they hurt, and be in BLOWS.
static func lands(s: Dictionary, from: int) -> void:
	var by := 0.0
	var lead := 0.0  # the blow that shards fly off from
	for i in range(from, s.fx.size()):
		var ev: Dictionary = s.fx[i]
		var blow: bool = ev.e in BLOWS or ev.e == "hero" and ev.what == "sweep"
		if ev.has("n"):  # a spell cast in between has its own already
			by = 0.0
			continue
		if ev.has("by"): continue
		if ev.e in ["lob", "shatter"] or ev.e == "hero" and not blow: by = 0.0
		if ev.e == "shard": ev.by = lead
		elif by and not blow: ev.by = by
		if blow:
			_blows += 1.0
			ev.n = _blows
			by = ev.n
			if ev.e != "shard": lead = by


## Casts a spell: `pow_` is the power it is cast at (card, rank and boosts).
static func cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_ := 1.0) -> void:
	var from: int = s.fx.size()
	_cast_spell(s, c, fx, paid, pow_)
	lands(s, from)


static func _cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float) -> void:
	if fx.get("both") != null:  # fused: spell + spell
		for name in fx.both:
			var half := fx_of(s, name)
			s.src = "spell:" + name
			cast_spell(s, J.mix([c, { "name": name }]), Frost.delved(s, half, cur_aim) if half.get("delve") else half, paid, pow_ / card_pow(s, c.name) * card_pow(s, name))
		return
	fx = _as_cast(s, c, fx)
	var n: float = area_n(fx)
	var r: float = (Num.N.aimR0 + Num.N.aimPer * n) * (Imbue.WIDE if Imbue.has(c, "wide") else 1.0)
	var at = null
	if n:
		at = cur_aim if cur_aim != null else auto_aim(s, r)
		if at == null and (fx.get("match") != null or fx.get("line") != null): at = road_spot(s)
	# Flare Rocket, Landslide rank 3: Burrowing enemies in the circle (or everywhere) come up first
	var one = null
	if fx.get("toughest"): one = enemy_at(s, cur_aim) if cur_aim != null else J.at(J.sort(live(s), func(a, b): return b.hp - a.hp), 0)
	if fx.get("unburrow"):
		for e in alive(s):
			if under(s, e) and (fx.get("all") or (at != null and RealmMap.gap(ep(s, e), at, Num.N.laneWidth) <= r)): surface(s, e)
	var sp: float = spell_power(s) * pow_ * s.eff.spellDmg
	var targets := _spell_hits(s, c, fx, paid, pow_, sp, at, r, one)
	Frost.cast(s, c, fx, targets)
	if fx.get("stoke"):
		s.stoke = 1.0
		Fire.stoke(s)
	words(s, c, fx, pow_, sp, at, r)
	_cast_on_board(s, fx, pow_)
	_cast_on_hand(s, fx)
	_cast_pays(s, c, fx, pow_, targets.size())
	_cast_on_fort(s, c, fx, pow_)
	if fx.get("draw"): _cast_draws(s, fx)
	if fx.get("copy"): _cast_copies(s, fx)
	var oath := _oath(s)
	if fx.get("horn"):
		s.hornUntil = s.t + fx.horn * oath
		s.hornRate = fx.get("hornRate", 1.5)
	if fx.get("surge"):
		s.surge = (s.surge if s.surgeWave == s.wave else 0.0) + fx.surge * spell_power(s)
		s.surgeWave = s.wave
	if fx.get("heroBoost") != null:
		s.heroBoost = fx.heroBoost[0] * spell_power(s)
		s.heroBoostUntil = s.t + fx.heroBoost[1]
	if fx.get("gainAff"): gain_affinity(s, fx.gainAff)
	# an aimed damage spell keeps hitting its circle for N.lingerS seconds at N.linger of its hit a second
	if fx.get("dmg") and at != null and fx.get("rain") == null:
		s.rains.append({ "name": c.name, "pow": sp, "until": s.t + Num.N.lingerS * oath, "dps": fx.dmg * Num.N.linger, "front": n, "at": at, "r": r })
	if fx.get("rain") != null:
		var rain: Dictionary = fx.rain
		var on = (at if at != null else { "x": 0.5, "y": 30.0 }) if rain.get("front") else null
		s.rains.append({ "name": c.name, "pow": sp, "until": s.t + rain.s * oath * (paid if rain.get("perMana") else 1.0),
			"dps": rain.dps, "front": rain.get("front"), "soak": rain.get("soak"), "at": on, "r": r if on != null else null })


## Tidecaller's Oath (skill): what spells leave behind lasts 50% longer.
static func _oath(s: Dictionary) -> float:
	return 1.5 if s.sk.get("Tidecaller's Oath") else 1.0


## The card's effect with the numbers it has at this moment: the Chosen one, damage that counts something, the element's status.
static func _as_cast(s: Dictionary, c: Dictionary, fx: Dictionary) -> Dictionary:
	if fx.get("choose") != null: fx = chosen(s, c, fx)
	fx = fx.duplicate()
	if fx.get("perCast"): fx.dmg = fx.get("dmg", 0.0) + fx.perCast * s.spellsCast  # Ember Count
	if fx.get("perGrow"):  # Harvest Moon
		var grown := 0.0
		for t in s.slots: if t != null: grown += t.get("grow", 0.0)
		fx.dmg = fx.perGrow * grown
	if fx.get("muster"): fx.dmg = fx.muster * mustered(s)  # Grand Muster
	if fx.get("elOn"):  # Counterweight
		var st = { "Water": "soak", "Fire": "burn", "Earth": "thorns" }.get(s.affEl)
		if st: fx.on = J.mix([fx.get("on"), { st: fx.elOn }])
	return fx


## Who a spell hits, and the hits. Returns the enemies.
static func _spell_hits(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, sp: float, at, r: float, one) -> Array:
	var targets := []
	if fx.get("all"): targets = live(s)
	elif area_n(fx) and fx.get("rain") == null: targets = in_area(s, at, r) if at != null else []
	elif one != null: targets = [one]
	elif fx.get("nearWalls"): targets = live(s).filter(func(e): return e.y < Num.N.nearWalls)
	if at != null and fx.get("rain") == null: s.fx.append({ "e": "aim", "x": at.x, "y": at.y, "r": r, "name": c.name })
	var in_circle: float = targets.size()  # Focus counts the circle only
	if fx.get("everyone"): targets += live(s).filter(func(e): return not J.has(targets, e))  # Flame Wave, Glass Volley rank 3
	if fx.get("twoToughest") and one != null:  # Firebolt rank 3
		targets.append_array(J.slice(J.sort(live(s).filter(func(e): return not is_same(e, one)), func(a, b): return b.hp - a.hp), 0.0, 1.0))
	Ledger.top(s.led, "mx:aoe", targets.size())
	if fx.get("burningOnly"): targets = targets.filter(func(e): return stacks(s, e, "burn") > 0.0)
	if fx.get("soakedOnly"): targets = targets.filter(func(e): return stacks(s, e, "soak") > 0.0)
	# Focus: a spell with fewer enemies in its circle than its N puts the missing hits on the front one
	var focus: float = maxf(1.0, fx.front - in_circle + 1.0) if fx.get("front") and in_circle else 1.0
	# Ripe Reckoning: damage for every Ripen stack on the cards in hand, which then lose it (rank 3: keep half)
	var rips := 0.0
	if fx.get("perRip"):
		for h in s.hand:
			rips += h.get("rip", 0.0)
			h.rip = floorf(h.get("rip", 0.0) * fx.keepRip) if fx.get("keepRip") else 0.0
	if targets: s.fx.append({ "e": "cast", "name": c.name, "ids": targets.map(func(e): return e.id) })
	for e in targets:
		var here: float = focus if is_same(e, targets[0]) else 1.0
		if fx.get("dmg"):
			var d: float = fx.dmg * fx.get("dmgX", 1.0) + fx.get("perOther", 0.0) * (in_circle - 1.0)
			if fx.get("perStack") != null: d += fx.perStack.dmg * stacks(s, e, fx.perStack.st)
			if fx.get("vsSoaked") and stacks(s, e, "soak") > 0.0: d *= fx.vsSoaked
			damage(s, e, d * sp * here)
		if fx.get("allIn"): damage(s, e, fx.allIn * c.get("x", paid) * sp * here)  # the mana it was played with
		if fx.get("vsBurning") and stacks(s, e, "burn") > 0.0: damage(s, e, fx.vsBurning * sp)
		if fx.get("perAff"): damage(s, e, fx.perAff * s.aff * sp * here)
		if fx.get("perRip") and rips: damage(s, e, fx.perRip * rips * sp * here)
		if fx.get("shardKill") and e.get("shard") and not e.dead:
			e.hp = 0.0
			kill(s, e)
		if fx.get("on") != null: apply_on(s, e, pow_on(fx.on, pow_), c.uid, Num.N.spellStatusS * _oath(s))  # spells' statuses last longer than turrets'
	return targets


## Mend the Hedge (turrets), Overgrowth (turrets and Traps): repaired or grown at once, and those without Grows gain it.
static func _cast_on_board(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("towerRepair"):
		for t in s.slots: if t != null: t.hp = minf(t.max, t.hp + t.max * fx.towerRepair * pow_)
	if not fx.get("growAll"): return
	for t in s.slots:
		if t != null and t.get("sowAt") == null:
			t.grows = true
			grow_tower(s, t, fx.growAll)
	if fx.get("towerRepair"): return
	for f in s.back:
		if f != null and not is_monument(s, f.card.name):
			f.grows = true
			f.grow = f.get("grow", 0.0) + fx.growAll


static func _cast_on_hand(s: Dictionary, fx: Dictionary) -> void:
	if fx.get("ripenHand"):  # Patience
		for h in s.hand:
			h.ripen = true
			h.rip = h.get("rip", 0.0) + fx.ripenHand
	if fx.get("fallow"):  # Fallow Field
		s.fallow = s.hand.size() + fx.fallow
		s.discard.append_array(home(s.hand).map(func(h): return J.mix([h, { "rip": 0.0, "disc": 0.0 }])))
		s.hand = []


## Mana, discounts and what else a spell gives you to play with.
static func _cast_pays(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, hits: int) -> void:
	# Kindling: past max, up to N.manaOver
	if fx.get("mana"): s.mana = maxf(s.mana, minf(s.manaMax + Num.N.manaOver, s.mana + J.rnd(fx.mana * pow_)))
	if fx.get("fuelPyre"): s.fuel += fx.get("fuelN", 1.0)
	# Scorching Sun rank 3
	if fx.get("arrive") != null: s.walk.append({ "from": 0.0, "to": 1e9, "until": s.t + fx.arrive.s, "on": pow_on(fx.arrive.on, pow_), "uid": c.uid })
	if fx.get("tinker"): tinker(s)
	if fx.get("spendAff"): Frost.spend(s, s.aff - fx.get("leaveAff", 0.0))
	if fx.get("drawIfHits") and hits >= fx.drawIfHits: draw_one(s)
	if fx.get("discountRand"): for k in ceili(fx.get("discountN", 1.0)): discount_rand(s)
	if fx.get("nextDisc"):
		s.nextDisc += fx.nextDisc
		if fx.get("nextDiscCards"): s.nextDiscLeft = maxf(s.nextDiscLeft, fx.nextDiscCards)


static func _cast_on_fort(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("toll"):  # Paid in Full: never the last of the fortress
		s.fort.hp = maxf(1.0, s.fort.hp - s.fort.max * fx.toll)
		s.onceW[c.name] = s.wave
	if fx.get("heroHeal") and s.hero.on:
		Heroes.heal(s)
		if s.hero.out > 0.0:
			s.hero.out = 0.0
			s.hero.homeUntil = -1.0
			s.fx.append({ "e": "hero", "what": "back" })
	if fx.get("swellOnPlay"): swell(s)
	if fx.get("repair"):
		var dragged: float = live(s).filter(func(e): return stacks(s, e, "drag") > 0.0).size()
		repair(s, (fx.repair + fx.get("repairPerDrag", 0.0) * dragged) * pow_, fx.get("repairShield", false))


static func _cast_draws(s: Dictionary, fx: Dictionary) -> void:
	for i in ceili(fx.draw):
		var d = draw_one(s)
		if d == null: continue
		if fx.get("waterDrawDisc") and Cards.is_water(d.name): d.disc += 1.0
		if fx.get("blazeDraw"): d.blaze = true
		if i == 0 and fx.get("ripFirst"):
			d.ripen = true
			d.rip = d.get("rip", 0.0) + 1.0
	for i in ceili(fx.get("discardAfter", 0.0)):
		if not s.hand: break
		var cheapest := 0
		for j in s.hand.size(): if cost_of(s, s.hand[j]) < cost_of(s, s.hand[cheapest]): cheapest = j
		s.discard.append_array(home(J.splice(s.hand, cheapest, 1.0, [])))


## Shuffles copies of the dearest card in hand into the deck.
static func _cast_copies(s: Dictionary, fx: Dictionary) -> void:
	var best = null
	for h in s.hand:
		if h.get("vanish") or not (fx.copy == "any" or Cards.is_water(h.name)): continue
		if best == null or (9.0 if is_x(h) else cost_of(s, h)) > cost_of(s, best): best = h
	if best == null: return
	for k in ceili(fx.get("copyN", 1.0)):
		var twin := inst(s, best.name)
		if fx.get("copyDisc"): twin.pdisc = fx.copyDisc
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), twin)


## The words that do more than hit: lasting spells, what waits on the road, searches, Traps, Vent, Hedge, Fuse.
static func words(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, sp: float, at, r: float) -> void:
	if fx.get("field") != null:
		set_lasting(s, c.name, own_wave(s), own_wave(s) + fx.get("fieldW", Num.N.fieldWaves) - 1.0, c.uid, pow_)
		Ledger.note(s.led, "field")
	if fx.get("next") != null: set_lasting(s, c.name, s.wave + 1.0, s.wave + fx.next.waves, c.uid, pow_)
	if fx.get("match") != null and at != null:
		var lit: Dictionary = fx["match"]
		s.matches.append({ "x": at.x, "y": at.y, "r": r, "w": s.wave, "dmg": lit.dmg, "per": lit.per, "at": lit.at, "pow": sp, "name": c.name })
	if fx.get("line") != null and at != null: s.fires.append({ "y": at.y, "w": own_wave(s), "on": pow_on(fx.line, pow_), "uid": c.uid })
	if fx.get("shield"): s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.shield * pow_)
	if fx.get("seek") != null and not once_used(s, c.name): _seek(s, c, fx)
	if fx.get("recall") and not once_used(s, c.name): _recall(s, c, fx)
	if fx.get("dig"): _dig(s, fx)
	_word_traps(s, c, fx)
	if fx.get("vent"): _vent(s, c, fx, pow_)
	if fx.get("hedge") != null:
		var hp: float = Num.N.towerHp0 * Num.N.hedgeOwn * hp_scale(s) * s.eff.towerHp * fx.hedge.hp * pow_
		s.ownHedge = { "y": Num.N.hedgeY, "hp": hp, "max": hp, "thorns": J.rnd(fx.hedge.thorns * pow_), "uid": c.uid }
	if fx.get("rot") and not once_used(s, c.name): _rot(s, c, fx)
	if fx.get("revive") != null and J.at(s.slots, cur_pad) != null:  # Root and Branch
		var t: Dictionary = s.slots[cur_pad]
		if fx.revive.grow:
			t.grows = true
			grow_tower(s, t, fx.revive.grow)
		t.hp = t.max * minf(1.0, fx.revive.hp * pow_)
	if fx.get("spare") != null and not once_used(s, c.name): _spare(s, c, fx)
	if fx.get("gauge"):
		s.gauge = { "w": s.wave, "left": fx.gauge }
		s.onceW[c.name] = s.wave
	if fx.get("fuse") != null and not once_used(s, c.name):
		s.onceW[c.name] = s.wave
		fuse(s, c, fx)


## Seek: the best card of a kind comes from the deck, which is shuffled then.
static func _seek(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var d = take(s, s.deck, seek_ix(s, fx.seek, c.name))
	if d == null: return
	if fx.get("seekDisc"): d.disc += fx.seekDisc
	if fx.get("seekRip"):
		d.ripen = true
		d.rip = d.get("rip", 0.0) + fx.seekRip
	s.onceW[c.name] = s.wave
	shuffle(s, s.deck)


static func _recall(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var d = take(s, s.discard, recall_ix(s, fx.recall, c.name))
	if d == null: return
	s.onceW[c.name] = s.wave
	if fx.get("recallDisc"): d.disc += fx.recallDisc
	if fx.get("recallPow"): d.boost = fx.recallPow
	if fx.get("recallGrow"):
		d.grow0 = d.get("grow0", 0.0) + fx.recallGrow
		d.grows0 = true


static func _dig(s: Dictionary, fx: Dictionary) -> void:
	var top: Array = J.splice(s.deck, maxf(0.0, s.deck.size() - fx.dig), s.deck.size(), [])
	if not top: return
	var worth := func(x): return cost_n(s, x.name) if cost_of(s, x) <= s.manaMax else 0.0
	var best := 0
	for i in top.size(): if worth.call(top[i]) > worth.call(top[best]): best = i
	var found: Dictionary = top.pop_at(best)
	s.deck = top + s.deck
	s.deck.append(found)
	var got = take(s, s.deck, s.deck.size() - 1.0)
	if got != null and fx.get("digDisc"): got.disc += fx.digDisc


## A boss goes under the road for 4 s, every 15 s.
static func _burrow(s: Dictionary, e: Dictionary) -> void:
	if s.t >= e.get("skill2", e.spawnAt + 6.0) and not e.blocked:
		e.skill2 = s.t + 15.0
		e.digUntil = s.t + 4.0


## The Tattered Man's crows strip 3 waves of growth from your most-grown turret (Root Anchor: not that one).
static func _crows(s: Dictionary) -> void:
	var best = null
	for t in s.slots:
		if t != null and t.get("grow", 0.0) > 0.0 and not anchored(s, t) and (best == null or t.grow > best.grow):
			best = t
	if best == null:
		return
	best.grow = maxf(0.0, best.grow - 3.0)
	rehp(s, best)
	Ledger.note(s.led, "f:crows")
	s.fx.append({ "e": "say", "title": "The Tattered Man", "text": "Crows take 3 waves of growth from " + best.card.name + "." })


static func _word_traps(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	if fx.get("armSooner"):
		for pair in forts(s):
			var f: Dictionary = pair[0]
			if trap_on(f): continue
			f.armAt = f.get("armAt", s.wave + 1.0) - fx.armSooner
			if s.wave >= f.armAt and is_same(s.back[pair[1]], f): activate(s, f, pair[1], "the sluice opened")
	if fx.get("lastMore"):  # False Floor
		s.onceW[c.name] = s.wave
		for pair in forts(s): if trap_on(pair[0]) and not is_monument(s, pair[0].card.name): pair[0].left += fx.lastMore
	if fx.get("reburst"):  # Sluice Order: Burst Traps go off again at once
		s.trapsArmed = true
		for pair in forts(s): if trap_on(pair[0]): pair[0].armed = true


## Vent: the turret nearest the drop (or the strongest one) runs hot at once and burns the enemies in its range.
static func _vent(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float) -> void:
	var pad: float = cur_pad
	if pad < 0.0 and cur_aim != null:
		var least := 1e9
		for j in s.slots.size():
			if s.slots[j] == null: continue
			var d: float = RealmMap.gap(pad_at(s, j), cur_aim, Num.N.laneWidth)
			if d < least:
				least = d
				pad = j
	if pad < 0.0:
		var most := -1.0
		for j in s.slots.size():
			var t = s.slots[j]
			if t == null or t.get("sowAt") != null: continue
			var d: float = tower_dps(s, j) * (1.0 - t.get("heat", 0.0) / 2.0)
			if d > most:
				most = d
				pad = j
	var hot = J.at(s.slots, pad)
	if hot == null: return
	hot.heats = true
	hot.heat = 1.0
	hot.hot = 0.0
	hot.coolW = s.wave
	for e in live(s):
		if RealmMap.gap(ep(s, e), pad_at(s, pad), Num.N.laneWidth) <= reach_t(s, hot): apply(s, e, "burn", J.rnd(fx.vent * pow_), c.uid, Num.N.spellStatusS)


## Rot: the Trap that pays most is dug up for its waves in mana.
static func _rot(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var best := -1
	var most := -1.0
	for i in s.back.size():
		var f = s.back[i]
		if f == null or not trap_on(f) or f.get("under") or is_monument(s, f.card.name): continue
		var w: float = minf(f.left, fx.rot) - f.left / 100.0
		if w > most:
			most = w
			best = i
	if best < 0: return
	var dug: Dictionary = s.back[best]
	s.onceW[c.name] = s.wave
	var mana: float = minf(J.rnd(dug.left), fx.rot)
	dug.card.lost = true
	clear_fort(s, best)
	gain_mana(s, mana)


## Spare Parts: the cheapest turret or equip in hand (rather one you hold twice) goes, for cards and mana.
static func _spare(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var best := -1
	var least := 1e9
	for i in s.hand.size():
		var h: Dictionary = s.hand[i]
		if not is_part(s, h): continue
		var w: float = cost_n(s, h.name) - (2.0 if s.hand.filter(func(x): return x.name == h.name).size() > 1 else 0.0)
		if w < least:
			least = w
			best = i
	if best < 0: return
	s.onceW[c.name] = s.wave
	var d: Dictionary = s.hand.pop_at(best)
	d.disc = 0.0
	d.rip = 0.0
	s.discard.append_array(home([d]))
	if fx.spare.get("mana"): gain_mana(s, fx.spare.mana)
	for k in ceili(fx.spare.draw): draw_one(s)


## Stoke and Blaze multiply status stacks too (Cinder is a mark: it stays 1).
static func pow_on(on: Dictionary, pow_: float) -> Dictionary:
	if pow_ == 1.0: return on
	var out := {}
	for k in on: out[k] = on[k] if k == "cinder" else J.rnd(on[k] * pow_)
	return out


## Tinker's Bench: move an equip from the weakest equipped turret to the strongest turret.
static func tinker(s: Dictionary) -> void:
	var ts: Array = s.slots.filter(func(t): return t != null)
	if ts.size() < 2: return
	var strength := func(t):
		var fx := fx_of(s, t.card.name)
		return (fx.dmg * fx.sps + fx.get("allIn", 0.0) * t.card.get("x", 0.0)) * lvl_mult(s, t.lvl) * t.card.get("pow", 1.0) if fx.get("k") == "turret" else 0.0
	J.sort(ts, func(a, b): return strength.call(b) - strength.call(a))
	for k in range(ts.size() - 1, 0, -1):
		var loose: int = ts[k].equips.rfind_custom(func(q): return not q.get("built"))
		if loose < 0: continue
		ts[0].equips.append(ts[k].equips.pop_at(loose))
		return


static func repair(s: Dictionary, frac: float, shield := false) -> void:
	var hp: float = s.fort.hp + s.fort.max * frac
	if shield and hp > s.fort.max:
		s.fort.shield += hp - s.fort.max
	s.fort.hp = minf(s.fort.max, hp)
	# repairs heal towers by the same share (they never heal on their own)
	for p in s.slots:
		if p != null:
			p.hp = minf(p.max, p.hp + p.max * frac)


# ---------------- enemies and statuses ----------------
## Enemies on the field that can be seen, hit and targeted (a Burrowing enemy under the road is not one).
static func live(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t and not under(s, e))


## Every living enemy on the field, Burrowing ones included (they still walk).
static func alive(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t)


## Bottled Storm (flask): stun every enemy.
static func freeze_all(s: Dictionary, secs: float) -> void:
	for e in live(s):
		apply(s, e, "stun", J.rnd(secs / 0.5), -30.0)


## The n enemies nearest the walls.
static func front(s: Dictionary, n: float) -> Array:
	return J.slice(J.sort(live(s), func(a, b): return a.y - b.y), 0.0, n)


static func stacks(s: Dictionary, e: Dictionary, st: String) -> float:
	var n: float = 0.0
	for x in e.st.get(st, []): if x.until > s.t: n += x.n
	return n  # no cap: every stack adds the same flat amount


## Drag slows linearly in strength but never stops an enemy: speed ÷ (1 + 0.25 per stack).
static func drag_slow(n: float) -> float:
	return 1.0 / (1.0 + Num.N.dragPer * n)


## A source can't push a status past its own number; different sources add up.
static func apply(s: Dictionary, e: Dictionary, st: String, n: float, src: float, dur: float = Num.N.statusS) -> void:
	if e.dead or under(s, e):
		return  # nothing lands on the dead (or counts in the Ledger), or on a Burrowing enemy
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.share(s, e, func(x): apply(s, x, st, n, src, dur))
	if st == "soak" and dur == Num.N.statusS:
		dur += s.eff.soakSecs  # Deep Drench (deed perk): tower and fort Soak lasts longer
	if st == "undertow" and Frost.frozen(s, e): return Frost.heave(s, e, Num.N.undertowPer * n)
	if st == "undertow":
		e.y = minf(Num.N.lane, e.y + Num.N.undertowPer * n)
		e.blocked = false
		e.tgt = null
		return
	if st == "stun":
		dur = 0.5 * n
	elif s.sk.get("Long Burn"):
		dur *= 1.5  # Long Burn (skill): statuses last 50% longer
	var list: Array = e.st.get(st, []).filter(func(x): return x.until > s.t)
	e.st[st] = list
	var mine = J.find(list, func(x): return x.src == src)
	var grew := n
	if mine != null:
		# Deep Wounds (skill): a card can push its statuses 1 (rank 2: 2) stacks past its own number
		var past: float = s.sk.get("Deep Wounds", 0.0)
		var was: float = mine.n
		mine.n = minf(n + past, maxf(was + 1.0, n)) if past else maxf(was, n)
		mine.until = maxf(mine.until, s.t + dur)
		grew = mine.n - was
	else:
		list.append({ "src": src, "n": n, "until": s.t + dur })
	if grew > 0.0:
		Ledger.note(s.led, "st:" + st, grew)
		Ledger.top(s.led, "mx:stack", stacks(s, e, st))
	if st == "burn" and Frost.frozen(s, e): Frost.melt(s, e)
	elif st == "chill" or (st == "soak" and e.st.get("chill")): Frost.check(s, e)
	if st == "soak" and not e.soaked:
		e.soaked = true
		s.hero.soaks += 1.0
		Heroes.did(s, "tallow")
		Ledger.note(s.led, "soaked")


static func apply_on(s: Dictionary, e: Dictionary, on: Dictionary, src: float, dur: float = Num.N.statusS) -> void:
	for k in on: apply(s, e, k, on[k], src, dur)


## Hurts an enemy: `extra` multiplies the hit. Returns the damage dealt.
static func damage(s: Dictionary, e: Dictionary, base: float, extra := 1.0, crit := false) -> float:
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.split(s, e, base, extra, crit)
	if e.dead or base <= 0.0 or under(s, e):
		return 0.0
	# Vitrex's Mirror Shield: every 20 s it swallows the first spell that hits it
	if e.get("boss") == "Vitrex" and s.src.begins_with("spell:") and s.t >= e.get("skillT", 0.0):
		e.skillT = s.t + 20.0
		Ledger.note(s.led, "f:mirror")
		Ledger.top(s.led, "mx:mirror", s.led["f:mirror"])
		return 0.0
	var spell: bool = s.src.begins_with("spell:")
	extra = _hit_mult(s, e, extra)
	var d: float = base * s.mult * (1.0 + Num.N.affDmg * s.aff if spell else 1.0) * extra
	d *= 1.0 + Num.N.soakPer * s.eff.statusPow * stacks(s, e, "soak")
	if crit: d *= 2.0
	if not is_finite(d) or d <= 0.0:
		return 0.0  # a bad number never reaches an enemy's health (a NaN would make it unkillable)
	if Frost.frozen(s, e): e.iceHeld = e.get("iceHeld", 0.0) + minf(d, e.hp)
	if d > e.max:
		Ledger.top(s.led, "mx:hitx", floorf(d / e.max))
	e.hp -= d
	var real: float = minf(d, d + e.hp)
	s.dmgBy[s.src] = s.dmgBy.get(s.src, 0.0) + real
	if src_uid and s.src == "turret":
		var by := "t" + J.s(src_uid)
		s.dmgBy[by] = s.dmgBy.get(by, 0.0) + real
	if spell: s.dmgBy.spell = s.dmgBy.get("spell", 0.0) + real
	if d >= 1.0:
		var p: Dictionary = ep(s, e)
		s.fx.append({ "e": "hit", "x": p.x, "y": p.y, "dmg": J.rnd(d), "all": d, "crit": crit, "id": e.id })
	# the Hayward's second phase: turrets that hit it are pricked (3% of the hit)
	if e.get("boss") == "The Hayward" and e.hp < e.max * 0.66 and e.hp > e.max * 0.33 and s.src == "turret" and src_uid:
		var t = J.find(s.slots, func(x): return J.g(x, "uid") == src_uid)
		if t != null: hurt_turret(s, t, d * 0.03)
	if e.get("stroll") and Omens.bruised(e): return d
	if e.hp <= 0.0: kill(s, e)
	return d


## What makes this enemy take more or less from any hit, on top of `extra`.
static func _hit_mult(s: Dictionary, e: Dictionary, extra: float) -> float:
	if e.get("foe") and s.eff.dmgVsFoe.get(e.foe): extra *= s.eff.dmgVsFoe[e.foe]  # Foe-sense (Chronicle)
	if e.swift and s.eff.vsSwift != 1.0: extra *= s.eff.vsSwift  # Gull Feather (heirloom)
	if s.eff.dmgAll != 1.0: extra *= s.eff.dmgAll  # Crown of Thorns (heirloom)
	# realms resist an element, mainly on bosses
	if e.get("boss") and s.srcCard and Cards.element_of(s.srcCard) == J.at(RESIST, s.realm): extra *= Num.N.realmResist
	if s.src == "turret" and Heroes.spotted(s, e): extra *= Heroes.SPOT
	if Heroes.grudge(s, e): extra *= 1.5
	if s.src == "turret" and Landless.marked(s, e): extra *= Landless.PREY
	return extra


## XP and Sparks scale with the realm (×2 per step); bloodlines and research add on.
static func xp_factor(s: Dictionary) -> float:
	return J.pw(Num.N.realmReward, s.realm) * s.xpMult * s.eff.xp


static func ember_factor(s: Dictionary) -> float:
	return J.pw(Num.N.realmEmbers, s.realm) * s.eff.embers


static func kill_xp(s: Dictionary, w: float, boss: bool) -> float:
	return Num.N.xp0 * J.pw(Num.N.xpGrowth, w - 1.0) * (Num.N.bossXp if boss else 1.0) * xp_factor(s)


static func kill_embers(s: Dictionary, w: float, boss: bool) -> float:
	return Num.N.ember0 * J.pw(Num.N.emberGrowth, w - 1.0) * (Num.N.bossEmbers * (2.0 if has_line(s, "Stormborn") else 1.0) if boss else 1.0) * ember_factor(s)


static func kill(s: Dictionary, e: Dictionary) -> void:
	if e.get("boss") == "The Day Shift" and Coldharrow.goes_down(s, e): return
	if Omens.gets_up(s, e): return
	e.dead = true
	s.kills += 1.0
	_mourn(s, e)
	Frost.died(s, e)
	if e.get("boss"): Heroes.did(s, "brask")
	_kill_notes(s, e)
	_kill_pays(s, e)
	if stacks(s, e, "seeded") > 0.0:
		add_patch(s, ep(s, e), Num.N.patchWaves)
		Ledger.note(s.led, "patch")
	if e.get("boss") == "The Yoke":
		for x in alive(s):
			if not is_same(x, e) and x.get("boss") == "The Yoke" and not x.swift:
				x.swift = true
				s.fx.append({ "e": "say", "title": "The Yoke", "text": "One ox is dead, so the other turns Swift." })
	if e.get("boss") == "The Hayward": s.hedge = null
	if s.realm == 3.0 and e.get("boss"): Coldharrow.beaten(s, e)
	var p: Dictionary = ep(s, e)
	s.fx.append({ "e": "kill", "id": e.id, "x": p.x, "y": p.y, "boss": J.t(e.get("boss")) })
	_spread_burn(s, e)
	if e.get("shatter"): _shatter(s, e)


static func _kill_notes(s: Dictionary, e: Dictionary) -> void:
	Ledger.note(s.led, "k")
	Ledger.note(s.led, "k:" + (e.foe if e.get("foe") else Ledger.foe_id(s.realm, e)))
	if e.get("ranged"): Ledger.note(s.led, "kr")
	if not e.get("boss"): return
	var last: bool = not s.enemies.any(func(x): return not x.dead and x.get("boss") and not is_same(x, e)) and not s.queue.any(func(x): return x.get("boss"))
	if s.sp.spoilWave != e.wave and last:
		s.sp.spoilWave = e.wave
		J.dflt(s.sp, "won", []).append(["boss", e.wave, e.boss])
	Ledger.note(s.led, "b")
	Ledger.note(s.led, "b:" + e.boss)
	if REALM_BOSS.has(e.boss) and not s.led.get("f:ko"): Ledger.note(s.led, "flaw:" + e.boss)


static func _kill_pays(s: Dictionary, e: Dictionary) -> void:
	var boss: bool = J.t(e.get("boss"))
	var part: float = (0.3 if e.get("shard") else 1.0) * e.get("pay", 1.0)
	var xp: float = kill_xp(s, e.wave, boss) * part * Omens.worth(s)
	var sparks: float = kill_embers(s, e.wave, boss) * part
	s.xp += xp
	s.embers += sparks
	var gains = s.wg.get(J.k(e.wave))
	if gains != null:
		gains.xp += xp
		gains.sparks += sparks
	# the elite's bonus and the boss's are won now and open when the whole wave is dead
	if e.get("carry"):
		e.carry = false
		J.dflt(s.sp, "won", []).append(["wave", e.wave, ""])
	if boss: s.bossKills.append(e.boss)
	# High Water: the first Soaked enemies to die each wave give mana
	var soaked: float = last_sum(s, "soakMana")
	if soaked and stacks(s, e, "soak") > 0.0:
		if s.soakPaid.w != s.wave: s.soakPaid = { "w": s.wave, "n": 0.0 }
		if s.soakPaid.n < soaked:
			s.soakPaid.n += 1.0
			gain_mana(s, 1.0)


## Cinder: its Burn spreads to enemies nearby; Conflagration (skill) and Ember Locket (heirloom): to the nearest enemy.
static func _spread_burn(s: Dictionary, e: Dictionary) -> void:
	var burn: float = stacks(s, e, "burn")
	if burn <= 0.0: return
	var cinder: bool = stacks(s, e, "cinder") > 0.0
	if cinder or s.sk.get("Conflagration"):
		var others := _by_distance(s, e)
		var to: Array = J.slice(others.filter(func(x): return dist(s, x, e) < 15.0), 0.0, 4.0) if cinder else []
		if s.sk.get("Conflagration") and others and not J.has(to, others[0]): to.append(others[0])
		for x in to: apply(s, x, "burn", burn, -10.0 - e.id)
	if s.eff.burnPass:
		var others := _by_distance(s, e)
		if others: apply(s, others[0], "burn", s.eff.burnPass, -11.0)


## The other enemies, the nearest to this one first.
static func _by_distance(s: Dictionary, e: Dictionary) -> Array:
	return J.sort(live(s).filter(func(x): return not is_same(x, e)), func(a, b): return dist(s, a, e) - dist(s, b, e))


## Shattering: splits into Shardlings (30% health).
static func _shatter(s: Dictionary, e: Dictionary) -> void:
	for k in ceili(e.shatter):
		var m: Dictionary = mob(s, e.wave, s.t)
		m.max = e.max * (0.15 if e.get("boss") else Num.N.shardlingHp)
		m.hp = m.max
		m.atk = e.atk * 0.5
		m.shard = true
		if e.get("pay"): m.pay = e.pay
		if e.get("size"): m.size = e.size
		m.x = maxf(0.05, minf(0.95, e.x + (k - (e.shatter - 1.0) / 2.0) * 0.08))
		m.y = e.y + 1.0
		m.path = e.get("path", 0.0)
		s.queue.append(m)


## Distance between two enemies on the map.
static func dist(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	return RealmMap.gap(ep(s, a), ep(s, b), Num.N.laneWidth)


# ---------------- waves ----------------
static func boss_at(realm: float, w: float) -> Dictionary:
	var bosses: Dictionary = J.nn(J.at(BOSSES, realm), BOSSES[0])
	var at: float = fmod(w, REALM_LEN)
	return bosses["0"] if at == 0.0 else bosses[J.k((fmod(at / 10.0 - 1.0, 4.0) + 1.0) * 10.0)]


## The next wave is on its way: its mobs wait in the queue for their moment.
static func spawn_wave(s: Dictionary) -> void:
	s.wave += 1.0
	var w: float = s.wave
	var signs: Array = _plan_of(s, w).signs
	var n: float = Omens.many(s, w, mobs_for(w, signs.has("crowd")))
	var waiting: int = s.queue.size()
	var rope := {}
	for i in ceili(n):
		var m := _wave_mob(s, w, i, n, signs)
		# Coldharrow: some miners walk Roped, in threes
		if s.realm == 3.0: rope = Coldharrow.rope_up(s, m, rope)
		s.queue.append(m)
	s.wg[J.k(w)] = { "xp": 0.0, "sparks": 0.0, "boss": boss_at(s.realm, w).name if fmod(w, 10.0) == 0.0 else "", "spoil": false }
	if fmod(w, 10.0) == 0.0: _spawn_boss(s, w)
	if Omens.strolls(s, w):
		var b := boss_at(s.realm, w + Omens.EARLY)
		for i in int(b.get("n", 1.0)):
			var m := _big(s, w + Omens.EARLY, i, b)
			m.merge({ "wave": w, "atk": 0.0, "stroll": b.name, "ox": float(i) }, true)
			s.queue.append(m)
	s.batch = { "total": float(s.queue.size() - waiting) }
	s.fx.append({ "e": "wave", "wave": s.wave })


## Mob i of the n in wave w, with the wave's signs: Swift, Armour, Ranged, Crowd (more, weaker mobs), Elite (one mob ×N.eliteHp).
static func _wave_mob(s: Dictionary, w: float, i: int, n: float, signs: Array) -> Dictionary:
	var m: Dictionary = mob(s, w, s.t + i / maxf(1.0, n) * Num.N.spawnWindow)
	var traits: Dictionary = mob_traits(w, i, signs)
	if traits.ranged:
		m.ranged = true
		m.max = m.max * Num.N.rangedHp
		m.hp = m.max
	if traits.swift: m.swift = true
	if traits.armoured: m.armoured = true
	var elite: bool = i == 0 and signs.has("elite") and fmod(w, 10.0) != 0.0
	if Omens.on(s, "giants"):
		if not elite: Omens.grown(m, w, n)
	elif signs.has("crowd"):
		m.max = m.max * Num.N.crowdHp
		m.hp = m.max
	if elite:
		m.elite = true
		m.max = m.max * Num.N.eliteHp
		m.hp = m.max
		m.atk *= 2.0
		if elite_due(s, w):
			m.carry = true
			_next_elite(s, w)
	# Vulkrave: about a quarter of the glass mobs are Shattering
	if s.realm == 1.0 and s.r.next() < Num.N.shatterChance: m.shatter = 2.0
	# Thornmarch: about a quarter of the mobs are Burrowing: they dig under a stretch of the road and come up further down
	if s.realm == 2.0 and not m.get("ranged") and s.r.next() < Num.N.burrowChance:
		m.burrowAt = Num.N.burrowFrom - s.r.next() * 10.0
		m.burrowTo = m.burrowAt - Num.N.burrowLen
	return m


static func _next_elite(s: Dictionary, w: float) -> void:
	while s.sp.eliteDue <= w - s.start + 1.0: s.sp.eliteDue += Num.N.spoilEvery


static func _spawn_boss(s: Dictionary, w: float) -> void:
	var b: Dictionary = boss_at(s.realm, w)
	if s.sp.cfg != null: _next_elite(s, w)  # a boss pays its own pick: its wave's elite turn passes
	for i in ceili(b.get("n", 1.0)):
		var m := _big(s, w, i, b)
		m.boss = b.name
		m.hp *= 1.0 - Omens.hurt_before(s, w, i)
		if b.get("shatter"): m.shatter = b.shatter
		m.skillT = m.spawnAt + 12.0
		s.queue.append(m)
	s.fx.append({ "e": "boss", "name": b.name })
	if REALM_BOSS.has(b.name): s.led["f:ko"] = 0.0


## The boss of wave w, the i-th of them, halfway through the wave that comes now.
static func _big(s: Dictionary, w: float, i: int, b: Dictionary) -> Dictionary:
	var m: Dictionary = mob(s, w, s.t + Num.N.spawnWindow * 0.5 + i * 0.8)
	m.max = m.max * b.hp * (1.2 if has_line(s, "Stormborn") else 1.0) * (Omens.GRAND if Omens.on(s, "sneak") else 1.0)
	m.hp = m.max
	m.atk = m.atk * Num.N.bossAtk
	m.swift = b.get("swift", false)
	m.armoured = b.get("armoured", false)
	return m


static func mob(s: Dictionary, w: float, at: float) -> Dictionary:
	# realms: ×4 health and ×2 wall damage per step; Long Memory (bloodline): waves 1-10 half health, later +10%
	var lm: float = (0.5 if w <= 10.0 else 1.1) if has_line(s, "Long Memory") else 1.0
	var hp: float = Num.mob_hp(w) * J.pw(Num.N.realmHp, s.realm) * lm
	var atk: float = Num.mob_atk(w) * J.pw(Num.N.realmAtk, s.realm)
	var paths: float = RealmMap.map_of(s.realm).paths.size()
	var e := {
		"y": Num.N.lane,
		"x": 0.1 + s.r.next() * 0.8,
		"path": s.r.pick(paths) if paths > 1.0 else 0.0,
		"hp": hp,
		"max": hp,
		"atk": atk,
		"wave": w,
		"swift": false,
		"armoured": false,
		"spawnAt": at,
		"dead": false,
		"st": { "soak": [], "drag": [], "undertow": [], "stun": [], "burn": [], "scorch": [], "cinder": [], "thorns": [], "seeded": [] },
		"moated": false,
		"blocked": false,
		"soaked": false,
	}
	if s.omen: Omens.harden(s, e)
	return e


## How fast each kind of enemy walks, beside being Swift or slowed.
const GAIT := { "vae:mob": 0.96, "vae:swift": 1.06, "vae:arm": 0.88, "vae:ranged": 1.02, "vul:mob": 1.0, "vul:swift": 1.08, "vul:arm": 0.86, "vul:ranged": 0.95, "vul:shatter": 1.06, "vul:shard": 1.15,
	"thm:mob": 0.95, "thm:swift": 1.1, "thm:arm": 0.86, "thm:ranged": 0.98, "thm:burrow": 1.05,
	"cld:mob": 0.94, "cld:swift": 1.08, "cld:arm": 0.84, "cld:ranged": 0.96, "cld:roped": 0.98 }


## An enemy's own pace: its kind's, and up to 6% more or less for each of them. Bosses keep theirs.
static func gait(e: Dictionary) -> float:
	var hurry: float = e.get("hurry", 1.0)
	if e.get("boss"): return hurry
	if e.get("rope"): return hurry * GAIT["cld:roped"]  # those on one rope keep pace
	return hurry * GAIT.get(e.get("foe"), 1.0) * (0.9 if e.get("elite") else 1.0) * (0.94 + 0.12 * fmod(e.id * 0.618034, 1.0))


## Where an enemy will be after `dt` seconds if it goes on as it went a moment ago.
static func ahead(e: Dictionary, dt: float) -> Dictionary:
	return J.mix([e, { "y": maxf(0.0, e.y - e.get("v", 0.0) * dt) }])


## Whether a ranged enemy with a turret in reach stands and shoots. It walks on for a while when nothing has hit it for
## N.rangedUnhit seconds or it has stood for N.rangedStand, so no wave can stand still forever.
static func stands(s: Dictionary, e: Dictionary) -> bool:
	if s.t < e.get("goOn", 0.0): return false
	if s.t - e.get("stoodAt", -9.0) > 0.5: e.stand = { "from": s.t, "hit": s.t, "hp": e.hp }
	e.stoodAt = s.t
	var st: Dictionary = e.stand
	if e.hp < st.hp: st.hit = s.t
	st.hp = e.hp
	if s.t - st.hit < Num.N.rangedUnhit and s.t - st.from < Num.N.rangedStand: return true
	e.goOn = s.t + Num.N.rangedGoOn
	return false


## Enemies walk around each other: one that comes up behind a slower or standing one moves to the freer side of the road.
## Nothing ever stops for the enemy in front; without room it passes through.
static func _walk_around(s: Dictionary, dt: float) -> void:
	for e in s.enemies:
		if e.dead or e.spawnAt > s.t or e.get("boss") or e.get("v", 0.0) <= 0.0: continue
		var push := 0.0
		for o in s.enemies:
			if o.dead or o.spawnAt > s.t or is_same(o, e) or o.get("path", 0.0) != e.get("path", 0.0): continue
			var up: float = e.y - o.y
			if up < -1.0 or up > 6.0 or o.get("v", 0.0) >= e.v: continue
			var side: float = e.x - (0.5 if o.get("boss") else o.x)
			if absf(side) >= 0.4: continue
			push += (1.0 if side > 0.0 or (side == 0.0 and int(e.id) % 2 == 0) else -1.0) * (0.4 - absf(side))
		if push == 0.0: continue
		if (push < 0.0 and e.x < 0.05) or (push > 0.0 and e.x > 0.95): push = -push  # at the edge: the other way round
		e.x = clampf(e.x + signf(push) * dt * 0.5, 0.0, 1.0)


static func _watch_walk(s: Dictionary, dt: float) -> void:
	_walk_around(s, dt)
	for e in s.enemies:
		if e.dead or e.spawnAt > s.t: continue
		e.v = clampf((e.get("wasY", e.y) - e.y) / dt, -Num.N.enemySpeed * 3.0 if Omens.cold(s) else 0.0, Num.N.enemySpeed * 3.0)
		e.wasY = e.y


static func field_clear(s: Dictionary) -> bool:
	return not s.queue and not s.enemies.any(func(e): return not e.dead)


## What is still to be fought of the waves on the road: 1 for each enemy at full health, 5 for a boss. An enemy that splits
## counts what comes out of it too.
static func road_left(s: Dictionary) -> float:
	var left := 0.0
	for list in [s.enemies, s.queue]:
		for e in list:
			if e.dead or e.get("stroll"): continue
			var size := 5.0 if e.get("boss") else (0.3 if e.get("shard") else 1.0)
			left += size * Omens.left(s, e)
			if e.get("shatter"): left += 0.3 * ceilf(e.shatter)
	return left


## How much of the waves on the road is done, 0 to 1.
static func road_done(s: Dictionary) -> float:
	if field_clear(s): return 1.0 if s.wave > 0.0 else 0.0
	var all := 0.0
	for k in s.road: all += s.road[k]
	return clampf(1.0 - road_left(s) / all, 0.0, 0.99) if all > 0.0 else 0.0


## The boss an enemy is, or will be when it comes back to fight (Sneak Preview): "" for all others.
static func big(e: Dictionary) -> String:
	return e.boss if e.get("boss") else e.get("stroll", "")


## The highest wave whose enemies are all gone.
static func cleared_wave(s: Dictionary) -> float:
	var lo: float = s.wave + 1.0
	for e in s.enemies: if not e.dead: lo = minf(lo, e.wave)
	for e in s.queue: lo = minf(lo, e.wave)
	return lo - 1.0


static func boss_alive(s: Dictionary) -> bool:
	return s.enemies.any(func(e): return e.get("boss") and not e.dead) or s.queue.any(func(e): return e.get("boss"))


## Cards the next call draws (Bell Rope included).
static func call_draws(s: Dictionary) -> float:
	return Num.N.drawPerWave + s.eff.drawPerWave + (1.0 if s.eff.drawEvery and fmod(s.sp.calls + 1.0, s.eff.drawEvery) == 0.0 else 0.0)


## Hand limit: how many cards must be discarded (salvaged, for the usual mana) before the next wave can be called.
static func over_hand(s: Dictionary) -> float:
	return maxf(0.0, s.hand.size() + call_draws(s) - s.handMax)


## The bot's discard: salvage the longest-held cards until the next call fits.
static func trim_hand(s: Dictionary) -> void:
	# at most one pass over the hand: a Swell's draw (Stormglass) can refill it as fast as it is trimmed
	for turn in s.hand.size() + 4:
		if over_hand(s) <= 0.0 or not s.hand: return
		var oldest := 0
		for i in s.hand.size(): if s.hand[i].get("held", 0.0) > s.hand[oldest].get("held", 0.0): oldest = i
		if not salvage(s, oldest): return


## Call the next wave: it spawns now, and you get mana and cards. Calls can stack, but never past a living boss.
static func call_wave(s: Dictionary) -> bool:
	if Imbue.waiting(s) and not s.over: Imbue.auto(s)
	if s.over or boss_alive(s) or over_hand(s) > 0.0:
		return false
	var early: bool = not field_clear(s) and s.wave > 0.0
	if s.fort.hp < s.fort.max * 0.1 and s.wave > 0.0:
		Ledger.note(s.led, "low")
	Ledger.note(s.led, "w")
	Ledger.top(s.led, "mx:aff", s.aff)
	if s.ahead != null:  # what is left over of a head start's mana counts as Affinity, like all mana over the limit
		s.ahead.draws = 0.0
		var over: float = maxf(0.0, s.mana - s.manaMax)
		s.mana -= over
		gain_mana(s, over)
	var dare: bool = s.sp.dareOn and fmod(s.wave + 1.0, 10.0) != 0.0
	s.sp.dareOn = false
	if early:  # waves that are done leave the count when the next one comes
		for k in s.road.keys(): if not s.wg.has(k): s.road.erase(k)
	else: s.road = {}
	var before := road_left(s)
	spawn_wave(s)
	Ledger.top(s.led, "mx:wave", s.wave)
	if dare:
		dare_wave(s)
	s.road[J.k(s.wave)] = road_left(s) - before
	s.sp.calls += 1.0
	s.chain = 0.0
	s.ownHedge = null
	s.gauge = null
	if s.omen: Omens.called(s)
	s.lasting = s.lasting.filter(func(l): return l.until >= s.wave)
	s.fires = s.fires.filter(func(f): return f.w >= s.wave)
	s.walk = s.walk.filter(func(w): return w.to >= s.wave and not (w.get("until") and w.until < s.t))
	_call_pays(s, early)
	Landless.called(s, early)
	hero_wave(s)
	earth_wave(s)
	on_each_wave(s)
	refill_plans(s)
	traps_age(s)
	return true


## What a call gives: the cards in hand Ripen, mana, new cards.
static func _call_pays(s: Dictionary, early: bool) -> void:
	# Ripen: +1 a wave in hand
	for h in s.hand:
		h.held = h.get("held", 0.0) + 1.0
		if ripens(s, h): h.rip = h.get("rip", 0.0) + 1.0
	# Wellspring (skill): +1 mana per call; Hoarder (skill): +1 card per call but 1 less mana
	gain_mana(s, Omens.wage(s, Num.N.manaPerWave + s.eff.manaPerWave))
	for i in ceili(Num.N.drawPerWave + s.eff.drawPerWave): draw_one(s)
	if s.eff.drawEvery and fmod(s.sp.calls, s.eff.drawEvery) == 0.0: draw_one(s)  # Old Bell Rope (heirloom)
	if early and s.eff.earlyMana: gain_mana(s, s.eff.earlyMana)  # War Drum (heirloom)
	# Fallow Field
	if s.fallow:
		var n: float = s.fallow
		s.fallow = 0.0
		for i in ceili(n):
			var d = draw_one(s)
			if d == null: continue
			d.ripen = true
			d.rip = d.get("rip", 0.0) + 2.0
	Imbue.called(s)
	if s.eff.randFree and s.hand: s.hand[s.r.pick(s.hand.size())].disc += 99.0  # Bone Dice (heirloom)
	if s.eff.freeEvery and fmod(s.wave, s.eff.freeEvery) == 0.0: for h in s.hand: h.disc += 99.0  # Sunken Crown (heirloom)


## Before the first wave: go straight to wave `to`. The castle gets mana at once and a new card for each one it plays, to build
## with, and the spoils of the skipped waves. Their XP and Sparks come with the waves it clears (pay_ahead), so starting
## castles over and over pays nothing.
static func skip_ahead(s: Dictionary, to: float) -> bool:
	if s.over or s.wave > 0.0 or to < 2.0: return false
	if fmod(to, 10.0) == 0.0: to -= 1.0  # never straight into a boss
	s.ahead = { "to": to, "paid": 0.0, "draws": ahead_draws(to) }
	s.mana += ahead_mana(to)
	s.wave = to - 1.0
	s.sp.eliteDue += Num.N.spoilEvery * ahead_spoils(s, to).size()
	Imbue.begin(s, to)
	s.fx.append({ "e": "skip", "from": 1.0, "to": to })
	return true


## The spoils of the waves that a start at wave `to` skips: [what gave it, wave, boss].
static func ahead_spoils(s: Dictionary, to: float) -> Array:
	var out := []
	var due: float = s.sp.eliteDue
	if fmod(to, 10.0) == 0.0: to -= 1.0
	for w in range(1, int(to)):
		var boss: bool = fmod(w, 10.0) == 0.0
		if not boss and (s.sp.cfg == null or Num.N.spoilEvery <= 0.0 or w - s.start + 1.0 < due): continue
		due += Num.N.spoilEvery
		out.append(["boss", w, boss_at(s.realm, w).name] if boss else ["wave", w, ""])
	return out


## A castle that skipped waves is still building: its Traps are ready at once.
static func building_ahead(s: Dictionary) -> bool:
	return s.ahead != null and s.sp.calls == 0.0


## While it builds, each card played brings the next one from the deck that is not a spell: there is nothing to cast at yet.
static func _draw_to_build(s: Dictionary) -> void:
	if s.sp.get("imbued") and s.hand.size() + call_draws(s) >= s.handMax: return  # the imbued card takes a place
	for i in range(s.deck.size() - 1, -1, -1):
		if Cards.CARD.get(s.deck[i].name, {}).get("type") == "Spell" or s.hand.size() >= s.handMax: continue
		s.hand.append(s.deck.pop_at(i))
		s.ahead.draws -= 1.0
		return


static func ahead_mana(to: float) -> float:
	return minf(to * Num.N.manaPerWave, Num.N.aheadMana)


static func ahead_draws(to: float) -> float:
	return minf(to, Num.N.aheadDraws)


## A cleared wave also pays for the next waves that were skipped. Gives what it paid.
static func pay_ahead(s: Dictionary) -> Dictionary:
	var out := { "xp": 0.0, "sparks": 0.0 }
	if s.ahead == null: return out
	for i in int(Num.N.aheadPays):
		var w: float = s.ahead.paid + 1.0
		if w >= s.ahead.to: break
		s.ahead.paid = w
		var foes: float = Num.mobs_in(w)
		out.xp += foes * kill_xp(s, w, false)
		out.sparks += foes * kill_embers(s, w, false)
		if fmod(w, 10.0) == 0.0:
			var many: float = boss_at(s.realm, w).get("n", 1.0)
			out.xp += many * kill_xp(s, w, true)
			out.sparks += many * kill_embers(s, w, true)
	s.xp += out.xp
	s.embers += out.sparks
	return out


## The Dare (Spoils): this wave is elite, mobs +100% health and one trait; clearing it offers a pick.
static func dare_wave(s: Dictionary) -> void:
	var trait_: float = s.r.pick(3.0)
	for m in s.queue:
		if m.wave == s.wave and not m.get("boss") and not m.get("stroll"):
			m.max = m.max * 2.0
			m.hp = m.max
			m[["swift", "armoured", "ranged"][trait_]] = true
	s.sp.dareWave = s.wave
	s.sp.dareNext = s.wave + 5.0
	s.fx.append({ "e": "say", "title": "The Dare", "text": "This wave is elite: enemies have double health and one trait. Clear the wave to choose a spoil." })


## A knocked-out hero sits out the wave it fell in and comes back at full health when the next wave is called.
static func hero_wave(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	Heroes.wave(s)
	if not h.on or h.out <= 0.0:
		return
	h.out -= 1.0
	if h.out <= 0.0:
		h.homeUntil = -1.0
		h.hp = h.max
		s.fx.append({ "e": "hero", "what": "back" })


## "Each wave" effects fire once per called wave.
static func on_each_wave(s: Dictionary) -> void:
	var aff: float = s.aff
	var kept: float = s.fort.shield
	for t in s.slots: if t != null: preheat(s, t)
	for pair in forts(s): if gear_fx(s, pair[0]).any(func(q): return q.get("heatStart")): pair[0].heat = 1.0
	Frost.on_wave(s)
	for t in s.slots:
		if t != null and t.get("sowAt") == null: evo_wave(s, t)
	for pair in forts(s):
		var f: Dictionary = pair[0]
		if not trap_on(f): continue
		var fx := fx_of(s, f.card.name)
		if fx.get("bastion"):
			s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.get("bastionPct", 0.04) * aff * f_pow(s, f))
		if fx.get("moatUndertow"):
			f.t = 0.0  # arms the moat's Undertow for this wave
		if fx.get("quarry"):
			# Quarry Wall (rank 3: unbroken Shield adds to it)
			s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.quarry * f_pow(s, f) + minf(kept, s.fort.max * fx.get("shieldKeep", 0.0)))
		evo_wave(s, f)
		if fx.get("tithe"):
			gain_affinity(s, J.rnd(fx.tithe * growing(s) * lvl_mult(s, f.lvl)))  # Tithe Barn: +Affinity for every card of yours that Grows
	s.trapsArmed = true
	for pair in forts(s): pair[0].armed = true


## Distance from the hero, in lane units (x is scaled to the lane's width).
static func near(s: Dictionary, e: Dictionary, r: float) -> bool:
	return RealmMap.gap(ep(s, e), s.hero, Num.N.laneWidth) <= r


# ---------------- the tick ----------------
## One tick of the battle. The order of its parts is part of the rules: they share one generator, so a change of order changes
## every battle after it. Waves only come when the player calls them.
static func step(s: Dictionary, dt: float = Num.N.tick) -> void:
	if s.over:
		return
	s.t += dt
	_owed_spoils(s)
	_pay_cleared(s)
	_arrive(s)
	var road := _survey(s)
	Omens.tick(s, dt)
	road.cold = Omens.cold(s)
	boss_skills(s)
	status_ticks(s, dt)
	Frost.tick(s, dt)
	road.ice = Frost.walls(s)
	road_spells(s)
	_look_out(s, road)
	_move_all(s, road, dt)
	_hero_acts(s, dt)
	if s.trapsArmed: for pair in at_work(s): _spring(s, pair[0], pair[1])
	_run_forts(s, dt)
	s.src = "turret"
	_watch_walk(s, dt)
	turrets(s, dt)
	land_lobs(s)
	s.srcCard = ""
	src_uid = 0.0
	_rain(s, dt)
	s.src = "other"
	_echoes(s)
	_alarm(s)
	fused_casts(s)
	triggers(s)
	if s.autoplay:
		s.autoT += dt
		if s.autoT >= Num.N.autoplayEvery / s.eff.autoRate:
			s.autoT = 0.0
			auto_play(s)
	_bury(s)
	Spoils.spoils_tick(s)
	if s.cantFall: s.fort.hp = maxf(1.0, s.fort.hp)
	if s.fort.hp <= 0.0 and not rise(s) and not Heroes.last_tide(s):
		fall(s)


## Older saves may owe the spoils of a skip, one after another.
static func _owed_spoils(s: Dictionary) -> void:
	if not s.sp.get("owed") or not s.sp.picks.is_empty(): return
	var won: Array = s.sp.owed.pop_front()
	var p = Spoils.offer_spoils(s, won[0], won[1])
	if p != null: p.early = true


## A wave with nobody left pays: its spoils, and some of the waves that a head start left out.
static func _pay_cleared(s: Dictionary) -> void:
	for key in J.keys(s.wg):
		var w := float(key)
		if s.enemies.any(func(e): return not e.dead and e.wave == w) or s.queue.any(func(e): return e.wave == w):
			continue
		var gains: Dictionary = s.wg[key]
		s.wg.erase(key)
		for won in s.sp.get("won", []):
			if won[1] == w and Spoils.offer_spoils(s, won[0], w) != null: gains.spoil = true
		if s.sp.get("won"): s.sp.won = s.sp.won.filter(func(x): return x[1] != w)
		var more := pay_ahead(s)
		gains.xp += more.xp
		gains.sparks += more.sparks
		s.fx.append({ "e": "cleared", "wave": w }.merged(gains))


## Enemies whose time has come walk in.
static func _arrive(s: Dictionary) -> void:
	var due: Array = s.queue.filter(func(q): return q.spawnAt <= s.t)
	if not due:
		return
	s.queue = s.queue.filter(func(q): return q.spawnAt > s.t)
	for q in due:
		var e: Dictionary = q.merged({ "id": J.post(s, "eid", 1.0), "foe": Ledger.foe_id(s.realm, q) }, true)
		e.x = 0.1 + 0.8 * fmod(e.id * 0.618034, 1.0)  # those who follow each other walk in different lanes, so a group fills the road
		s.enemies.append(e)
		if e.get("boss"):
			for k in s.eff.bossEnter: apply(s, e, k, s.eff.bossEnter[k], -20.0)
		walk_in(s, e)


## What this tick's walk looks up again and again. "foes" are those on the road now: whoever dies later in the tick stays in it.
static func _survey(s: Dictionary) -> Dictionary:
	var foes := alive(s)
	var road := { "foes": foes, "lookouts": [], "watches": [], "zones": [], "walls": [], "trenches": [], "pulls": [], "held": 0.0 }
	for pair in at_work(s):
		var f: Dictionary = pair[0]
		if not trap_on(f): continue
		var fx := fx_of(s, f.card.name)
		var on := { "f": f, "fx": fx, "p": pad_at(s, pair[1]), "g": gear_of(s, f), "r": trap_reach_of(s, f) }
		if fx.get("lookout"): road.lookouts.append(on)
		if fx.get("watchFire"): road.watches.append(on)
		if ["moat", "bank", "barrow", "zone", "cairn"].any(func(k): return fx.get(k)): road.zones.append(on)
		if fx.get("trench"): road.trenches.append(on)
		if WALLS.has(f.card.name):
			var near_by := func(e): return RealmMap.gap(ep(s, e), on.p, Num.N.laneWidth) <= Num.N.rubbleReach
			on.crowd = fx.get("sign") == "crowd" and foes.filter(near_by).size() >= Num.N.crowdAt
			road.walls.append(on)
	for pair in forts(s):
		if trap_on(pair[0]) and Imbue.on_has(s, pair[0], "drag"):
			road.pulls.append({ "f": pair[0], "p": pad_at(s, pair[1]), "r": trap_reach_of(s, pair[0]) })
	road.pads = range(s.slots.size()).map(func(i): return pad_at(s, i))
	road.hold = Heroes.holds(s) if s.hero.on and s.hero.homeUntil < s.t and Heroes.HOLDS.has(s.heroId) else 0.0  # enemies the hero can stop
	return road


## Lookout Post: Burrowing enemies within its range come up.
static func _look_out(s: Dictionary, road: Dictionary) -> void:
	for on in road.lookouts:
		for e in road.foes:
			if under(s, e) and RealmMap.gap(ep(s, e), on.p, Num.N.laneWidth) <= look_reach(on.fx):
				surface(s, e)


static func _move_all(s: Dictionary, road: Dictionary, dt: float) -> void:
	road.coulter = J.find(road.foes, func(e): return e.get("boss") == "Coulter the Ploughman")
	for e in J.sort(road.foes, func(a, b): return a.y - b.y):
		if not e.dead: _move(s, road, e, dt)


## One enemy's tick: what it walks through, who stops it, whom it hits; and if nobody does, it walks on.
static func _move(s: Dictionary, road: Dictionary, e: Dictionary, dt: float) -> void:
	var at := ep(s, e)
	if Omens.down(s, e): return
	if e.get("gone"):
		e.y -= Num.N.enemySpeed * Omens.RUNS * dt
		if e.y <= 0.0: Omens.walked_past(s, e)
		return
	if under(s, e):
		_dig_on(s, road, e, dt)
		return
	if e.get("boss") == "The Gleaners": _glean(s, road, at)
	_walk_patches(s, e, at, dt)
	if e.dead: return
	_walk_zones(s, road, e, at, dt)
	if e.dead: return
	if Frost.frozen(s, e):
		strike(s, e, dt)  # Thorns go on hurting
		return
	if road.cold:
		Omens.back_off(s, e, dt)
		return
	var stroll := e.has("stroll")
	e.blocked = _blocked(s, road, e, stroll)
	if e.blocked:
		s.hero.hp -= Frost.might(s, e) * dt
		strike(s, e, dt)
		return
	if stacks(s, e, "stun") > 0.0: return
	if not stroll and (_at_hedge(s, e, dt) or Heroes.hedged(s, e, dt)): return
	if e.get("ranged"):
		if Omens.shot_at(s, e, dt): return
		if not e.get("boss") and _shoots(s, road, e, at, dt): return
	if _fights(s, road, e, at, stroll, dt): return
	_walk(s, road, e, stroll, dt)


## Under the road an enemy only walks: nothing there touches it.
static func _dig_on(s: Dictionary, road: Dictionary, e: Dictionary, dt: float) -> void:
	if road.cold:
		Omens.back_off(s, e, dt)
		return
	e.blocked = false
	e.tgt = null
	if e.get("down") != null: return
	e.y = maxf(0.0, e.y - Num.N.enemySpeed * drag_slow(stacks(s, e, "drag")) * gait(e) * dt)


## The Gleaners eat thorn patches, and Seeds.
static func _glean(s: Dictionary, road: Dictionary, at: Dictionary) -> void:
	var left: Array = s.patches.filter(func(p): return RealmMap.gap(at, p, Num.N.laneWidth) > Num.N.patchR)
	if left.size() < s.patches.size(): Ledger.note(s.led, "f:glean")
	s.patches = left
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and t.get("sowAt") != null and RealmMap.gap(at, road.pads[i], Num.N.laneWidth) <= Num.N.bossContact * 2.0:
			Ledger.note(s.led, "f:glean")
			fall_pad(s, i)


## Thorn patches: Drag 1, Thorns and damage while an enemy walks through (they grow each wave).
static func _walk_patches(s: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> void:
	for p in s.patches:
		if RealmMap.gap(at, p, Num.N.laneWidth) <= Num.N.patchR:
			apply_on(s, e, { "drag": 1.0, "thorns": maxf(1.0, J.rnd(gm(p.grow))) }, p.uid, 1.0)
			_fort_damage(s, e, Num.N.patchDps * gm(p.grow) * dt)


## Damage that counts for the fortress, whoever's turn it is.
static func _fort_damage(s: Dictionary, e: Dictionary, base: float, x := 1.0) -> void:
	var was: String = s.src
	s.src = "fort"
	damage(s, e, base, x)
	s.src = was


## Moats, zones, walls and trenches: an enemy that passes close gets their statuses and damage.
static func _walk_zones(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> void:
	for on in road.zones:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h := fort_hits(s, on.f)
		zone_under(s, on.f, e, on.g)
		apply_on(s, e, _twice_drag(h.on) if e.swift else h.on, on.f.uid, 1.5)
		if not e.moated and on.fx.get("moatUndertow") and on.f.t == 0.0:
			on.f.t = 1.0
			apply(s, e, "undertow", 1.0, on.f.uid)
		_fort_damage(s, e, h.dps * dt, gear_vs(s, e, on.g))
		e.moated = true
	for on in road.pulls:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) <= on.r: apply(s, e, "drag", 1.0, on.f.uid + 0.5, 1.5)
	for on in road.walls:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h := fort_hits(s, on.f)
		zone_under(s, on.f, e, on.g)
		apply_on(s, e, _twice_drag(h.on) if on.crowd else h.on, on.f.uid, 1.0)
		_fort_damage(s, e, h.dps * dt, gear_vs(s, e, on.g))
	for on in road.trenches:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h: Dictionary = fort_hits(s, on.f).on
		var burn: float = h.burn * (Num.N.trapBonus if e.swift else 1.0)
		if stacks(s, e, "burn") < burn: apply(s, e, "burn", burn, on.f.uid)
		for k in h: if k != "burn": apply(s, e, k, h[k], on.f.uid)
		zone_under(s, on.f, e, on.g)


## The Trap bonus of moats and walls doubles their Drag.
static func _twice_drag(on: Dictionary) -> Dictionary:
	return on.merged({ "drag": on.drag * Num.N.trapBonus }, true) if on.get("drag") else on


## Does the hero hold this enemy, or an Omen?
static func _blocked(s: Dictionary, road: Dictionary, e: Dictionary, stroll: bool) -> bool:
	if stroll: return false
	if road.held < road.hold and near(s, e, Num.N.heroHold) and e.y > 0.0:
		road.held += 1.0
		return true
	return Omens.held(s, e)


## Your own hedge (Hedge Laying): nothing on foot passes it until it breaks.
static func _at_hedge(s: Dictionary, e: Dictionary, dt: float) -> bool:
	var h = s.ownHedge
	if h == null or e.y > h.y + 1.0 or e.y < h.y - 3.0:
		return false
	e.tgt = null
	h.hp -= Frost.might(s, e) * Num.N.towerAtk * dt
	strike(s, e, dt)
	if h.thorns: apply(s, e, "thorns", h.thorns, h.uid)
	if h.hp <= 0.0: s.ownHedge = null
	return true


## The turret with the highest Threat within `reach` of a spot (the nearest on a tie), -1 for none.
static func _prey(s: Dictionary, road: Dictionary, at: Dictionary, reach: float) -> float:
	var best := -1.0
	var most := 0.0
	var least := 1e9
	for i in road.pads.size():
		var d := RealmMap.gap(at, road.pads[i], Num.N.laneWidth)
		if d > reach: continue
		var threat := threat_of(s, i)
		if threat > most or (threat and threat == most and d < least):
			best = i
			most = threat
			least = d
	return best


## A ranged enemy stops to shoot a turret, and in front of the walls to shoot those. It keeps to the turret it started on until one of
## them falls.
static func _shoots(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> bool:
	var pad: float = e.lock if e.get("lock") != null else -1.0
	if pad < 0.0 or s.slots[pad] == null or s.slots[pad].uid != e.get("lockUid"): pad = _prey(s, road, at, Num.N.rangedReach)
	if pad >= 0.0 and not Omens.star(s) and stands(s, e):
		var t: Dictionary = s.slots[pad]
		e.lock = pad
		e.lockUid = t.uid
		hurt_turret(s, t, Frost.might(s, e) * Num.N.towerAtk * Num.N.rangedAtk * dt * guard_at(s, pad, true))
		strike(s, e, dt, t)
		_show_shot(s, e, at, road.pads[pad])
		if t.hp <= 0.0: fall_pad(s, pad)
		return true
	if e.y > Num.N.rangedWallY:
		return false
	_hit_fort(s, Frost.might(s, e) * Num.N.rangedAtk * dt * s.eff.fortTaken, false)
	strike(s, e, dt)
	_show_shot(s, e, at, { "x": at.x, "y": 0.0 })
	return true


static func _show_shot(s: Dictionary, e: Dictionary, at: Dictionary, to: Dictionary) -> void:
	if s.t < e.get("shotT", 0.0): return
	e.shotT = s.t + 1.0
	s.fx.append({ "e": "eshot", "id": e.id, "x": at.x, "y": at.y, "x2": to.x, "y2": to.y })


## An enemy stops to attack the turret it walks up against. Swift ones run past. Traps are never attacked and never block.
static func _fights(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, stroll: bool, dt: float) -> bool:
	e.tgt = null
	if (e.swift and not e.get("boss")) or s.t < e.get("goOn", 0.0) or stroll or Omens.star(s):
		return false
	var pad := _prey(s, road, at, Num.N.bossContact if e.get("boss") else Num.N.contact)
	if pad < 0.0:
		return false
	e.tgt = pad
	var t: Dictionary = s.slots[pad]
	hurt_turret(s, t, Frost.might(s, e) * Num.N.towerAtk * dt * guard_at(s, pad))
	strike(s, e, dt, t)
	if t.hp <= 0.0: fall_pad(s, pad)
	return true


static func _walk(s: Dictionary, road: Dictionary, e: Dictionary, stroll: bool, dt: float) -> void:
	var speed: float = Num.N.enemySpeed * (Num.N.swiftMult if e.swift and not _slowed(s, road, e) else 1.0) * drag_slow(stacks(s, e, "drag"))
	# Coulter's furrow: enemies just behind him walk faster
	var ahead_of = road.coulter
	if ahead_of != null and not is_same(ahead_of, e) and e.y > ahead_of.y and e.y - ahead_of.y < 20.0: speed *= 1.3
	speed *= gait(e)
	var to: float = maxf(0.0, e.y - speed * dt)
	e.y = Frost.held_at(s, e, to, road.ice) if road.ice else to
	if e.y > 0.0:
		return
	if stroll:
		Omens.walked_past(s, e)
		return
	_hit_fort(s, Frost.might(s, e) * dt * s.eff.fortTaken, true)
	strike(s, e, dt)


## Swift enemies walk like others near a Watch Fire; two bosses are swift only until they are hurt.
static func _slowed(s: Dictionary, road: Dictionary, e: Dictionary) -> bool:
	if e.get("boss") in ["Drownmother", "Solmara"] and e.hp < e.max * 0.66: return true
	return road.watches.any(func(on): return RealmMap.gap(ep(s, e), on.p, Num.N.laneWidth) < on.fx.get("watchReach", Num.N.monReach) + 5.0)


## The shield takes damage first. Drowned Bastion throws the front enemies back when a blow at the walls breaks it.
static func _hit_fort(s: Dictionary, hit: float, close: bool) -> void:
	if s.fort.shield > 0.0:
		var kept: float = minf(s.fort.shield, hit)
		s.fort.shield -= kept
		hit -= kept
		if close and s.fort.shield <= 0.0:
			var bastion = J.find(forts(s), func(p): return trap_on(p[0]) and fx_of(s, p[0].card.name).get("bastion"))
			if bastion != null: for e in front(s, 6.0): apply(s, e, "undertow", 1.0, bastion[0].uid)
	s.fort.hp -= hit
	if hit > 0.0 and not s.led.get("f:dmg"): s.led["f:dmg"] = s.wave


static func _hero_acts(s: Dictionary, dt: float) -> void:
	s.src = "hero"
	if s.hero.on:
		var from: int = s.fx.size()
		Heroes.tick(s, dt)
		lands(s, from)
	s.src = "fort"


## An armed Trap goes off when enemies come close to its pad.
static func _spring(s: Dictionary, f: Dictionary, pad: float) -> void:
	if not f.get("armed") or not trap_on(f) or f.get("hot", 0.0) > 0.0: return
	var fx := fx_of(s, f.card.name)
	if fx.get("k") != "fort" or not bursts(fx) or (fx.get("caldera") and not f.get("heap")): return
	var at := pad_at(s, pad)
	var reach := trap_reach_of(s, f)
	var foes: Array = alive(s) if fx.get("burrowX") else live(s)
	var hit: Array = foes.filter(func(e): return not Omens.away(s, e) and RealmMap.gap(ep(s, e), at, Num.N.laneWidth) <= reach)
	if hit: _burst(s, f, fx, pad, J.sort(hit, func(a, b): return a.y - b.y))


static func _burst(s: Dictionary, f: Dictionary, fx: Dictionary, pad: float, hit: Array) -> void:
	var dug: Array = hit.filter(func(e): return under(s, e))
	for e in dug: surface(s, e)
	f.armed = false
	f.t = 0.0
	var from: int = s.fx.size()
	s.fx.append({ "e": "burst", "pad": int(pad), "ids": hit.map(func(e): return e.id) })
	var h := fort_hits(s, f)
	var g := gear_of(s, f)
	f.shots = f.get("shots", 0.0) + 1.0
	var crit: bool = g.critEvery and fmod(f.shots, g.critEvery) == 0.0  # damage() doubles a crit
	var times: float = 3.0 if f.get("triple") else 1.0  # Last Fuse
	f.erase("triple")
	var strikes := func(e: Dictionary, dmg: float) -> void: damage(s, e, dmg, gear_vs(s, e, g) * (g.critMult / 2.0 if crit else 1.0) * times, crit)
	# the Trap bonus: against a crowd, or against enemies with the Trap's own sign
	var sign_ = fx.get("sign")
	var crowd_x: float = Num.N.trapBonus if sign_ == "crowd" and hit.size() >= Num.N.crowdAt else 1.0
	if fx.get("floodgate"):
		for e in hit:
			strikes.call(e, h.dmg * crowd_x)
			apply_on(s, e, h.on, f.uid)
	_bite(s, f.get("gear", []), hit)
	if fx.get("caldera"):
		for e in hit:
			strikes.call(e, h.dmg * f.heap)
			apply_on(s, e, pow_on(fx.get("burstOn", {}), f_mult(s, f)), f.uid)
			apply_on(s, e, h.on, f.uid)
		f.heap = floorf(f.heap * fx.get("heapKeep", 0.0))
	if fx.get("cinderTrap"):
		for e in hit: apply_on(s, e, pow_on(h.on, crowd_x), f.uid)
	if fx.get("single"): hit = J.sort(hit.duplicate(), func(a, b): return b.hp - a.hp).slice(0, 1)  # the toughest one
	if fx.get("spikes"):
		var crowd: float = 1.0 + fx.get("perOther", 0.0) * (hit.size() - 1.0)
		var burst_on = fx.get("crowdOn") if fx.get("crowdOn") and hit.size() >= Num.N.crowdAt else fx.get("burstOn")
		for e in hit:
			var own: float = Num.N.trapBonus if sign_ and sign_ != "crowd" and has_sign(e, sign_) else 1.0
			strikes.call(e, h.dmg * crowd * own * (fx.get("spikesBoss", 1.0) if e.get("boss") else 1.0) * (fx.get("burrowX", 0.0) if J.has(dug, e) else 1.0))
			if fx.get("burstOn") != null: apply_on(s, e, pow_on(burst_on, f_mult(s, f)), f.uid)
			apply_on(s, e, fx.get("evoOn", {}), f.uid)
			apply_on(s, e, g.on, f.uid)
		if fx.get("pump"):  # Twin Pump: once more at once, for its price
			f.armed = not f.get("again") and Frost.delve(s, fx.pump)
			f.again = f.armed
	for q in f.get("gear", []):
		var nth = fx_of(s, q.name).get("nth")
		if nth and fmod(f.shots, nth.every) == 0.0: for e in hit: apply_on(s, e, nth.on, f.uid)
	var lens = Frost.lens(s, f.get("gear", []))
	if lens: Frost.through(s, lens, hit.duplicate(), f.shots, func(e): strikes.call(e, h.dmg))
	for e in hit.slice(0, int(g.under)): apply(s, e, "undertow", 1.0, f.uid)  # Harpoon Rig
	lands(s, from)


## Traps arm again some seconds after they went off, and Monuments give what they give.
static func _run_forts(s: Dictionary, dt: float) -> void:
	var heat := heat_of(s)
	for pair in at_work(s):
		var f: Dictionary = pair[0]
		if not trap_on(f): continue
		var fx := fx_of(s, f.card.name)
		if fx.get("k") != "fort": continue
		if bursts(fx): _re_arm(s, f, fx, heat, dt)
		if not f.has("of"): _monument(s, f, fx, dt)  # a Linchpin copies only what a Trap does to enemies


static func _re_arm(s: Dictionary, f: Dictionary, fx: Dictionary, heat: Dictionary, dt: float) -> void:
	var g := gear_of(s, f)
	var hot: float = heat_rate(s, f, dt, heat.heatGain, heat.overheat, g, func(): return false) if g.heat else 1.0
	if f.get("armed"): return
	f.t += dt * g.rate * hot
	if f.t >= fx.get("burstEvery", Num.N.trapEvery) and (not fx.get("caldera") or f.get("heap")):
		f.armed = true
		f.t = 0.0
		s.trapsArmed = true


static func _monument(s: Dictionary, f: Dictionary, fx: Dictionary, dt: float) -> void:
	if fx.get("manaWell"):
		f.t += dt
		var every: float = fx.get("wellEvery", 20.0) / f_mult(s, f)
		if f.t >= every:
			f.t -= every
			if s.nextDisc < 1.0: s.nextDisc = 1.0
	if fx.get("regen"):
		repair(s, fx.regen * dt)
	if fx.get("signalPyre") or fx.get("hearth") or fx.get("sunAltar"):
		f.t += dt * f_mult(s, f)
		var every: float = fx.get("every", 20.0)
		if f.t < every: return
		f.t -= every
		if fx.get("signalPyre"): s.blaze = maxf(s.blaze, 1.0)
		if fx.get("sunAltar"):
			s.stoke = maxf(s.stoke, 1.0)
			Fire.stoke(s)
		if fx.get("hearth"): s.mana = maxf(s.mana, minf(s.manaMax + 5.0, s.mana + fx.get("hearthMana", 1.0)))  # even past the most


## Spells that rain for some seconds.
static func _rain(s: Dictionary, dt: float) -> void:
	s.rains = s.rains.filter(func(r): return r.until > s.t)
	for r in s.rains:
		var hit := live(s)
		var focus := 1.0  # fewer enemies than drops: the first one gets the rest
		if r.get("front"):
			hit = in_area(s, r.at, r.get("r", 20.0)) if r.get("at") != null else front(s, r.front)
			focus = maxf(1.0, r.front - hit.size() + 1.0)
		for i in hit.size():
			s.src = "spell:" + r.name
			damage(s, hit[i], r.dps * dt * r.pow * (focus if i == 0 else 1.0))
			if r.get("soak"): apply(s, hit[i], "soak", 1.0, -2.0)


## Who has no health left falls, and leaves the road.
static func _bury(s: Dictionary) -> void:
	for e in s.enemies:
		if not e.dead and not e.hp > 0.0: kill(s, e)  # a health that is not a number falls too
	for i in s.slots.size():
		if s.slots[i] != null and s.slots[i].hp <= 0.0: fall_pad(s, i)
	s.enemies = s.enemies.filter(func(e): return not e.dead)


## Phoenix Rite rank 3: once a siege, when the fortress would fall, it casts itself from the deck or discard pile.
static func rise(s: Dictionary) -> bool:
	if s.risen:
		return false
	for pile in [s.deck, s.discard]:
		var i: float = J.find_ix(pile, func(c): return fx_of(s, c.name).get("phoenix"))
		if i < 0.0:
			continue
		var c: Dictionary = pile.pop_at(int(i))
		var pow_: float = card_pow(s, c.name)
		var src: String = s.src
		s.risen = true
		s.fort.hp = 0.0
		c.disc = 0.0
		c.pow = pow_
		s.fx.append({ "e": "say", "title": c.name, "text": "The fortress rises again!" })
		noteplay(s, c.name, "spell", 0.0)
		resolve_spell(s, c, fx_of(s, c.name), 0.0, pow_, null)
		s.src = src
		return s.fort.hp > 0.0
	return false


## What new enemies walk in with: the statuses of Squall, Scarecrow and Spring Tide, and Scorching Sun's.
static func walk_in(s: Dictionary, e: Dictionary) -> void:
	var dur: float = Num.N.spellStatusS * (1.5 if s.sk.get("Tidecaller's Oath") else 1.0)
	for l in s.lasting:
		var fx := fx_of(s, l.name)
		var on = fx.get("field", {}).get("walkOn")
		if on == null: on = fx.get("next", {}).get("on")
		if on != null and e.wave >= l.from:
			apply_on(s, e, pow_on(on, l.pow), l.uid, dur)
	for w in s.walk:
		if e.wave >= w.from and e.wave <= w.to and not (w.get("until") and w.until < s.t):
			apply_on(s, e, w.on, w.uid, dur)


## Spells that wait on the road: Slow Match, Burn Line; and Drought, under which no Burn runs out.
static func road_spells(s: Dictionary) -> void:
	if last_sum(s, "burnStays"):
		for e in s.enemies:
			for b in e.st.burn:
				if b.until > s.t:
					b.until = maxf(b.until, s.t + 0.5)
	if not s.matches and not s.fires:
		return
	var was: Dictionary = { "src": s.src, "card": s.srcCard }
	s.matches = s.matches.filter(func(m):
		var hit: Array = in_area(s, m, m.r)
		if hit.size() < m.at and not hit.any(func(e): return e.get("boss")):
			return true
		s.src = "spell:" + m.name
		s.srcCard = m.name
		s.fx.append({ "e": "aim", "x": m.x, "y": m.y, "r": m.r })
		for e in hit:
			damage(s, e, (m.dmg + m.per * (s.wave - m.w)) * m.pow)
		return false
	)
	for f in s.fires:
		for e in live(s):
			if absf(ep(s, e).y - f.y) <= Num.N.lineWide:
				apply_on(s, e, f.on, f.uid, Num.N.spellStatusS)
	s.src = was.src
	s.srcCard = was.card


## Reflex triggers looked for once a tick: an enemy at the walls; a boss or Elite on the road, or N.reflexCrowd enemies.
static func triggers(s: Dictionary) -> void:
	if not s.hand:
		return
	var l_: Array = live(s)
	if not l_:
		return
	if l_.any(func(e): return e.y <= (Num.N.rangedWallY if e.get("ranged") else 0.0)) and reflex(s, "walls"):
		return
	if l_.size() >= Num.N.reflexCrowd or l_.any(func(e): return e.get("boss") or e.get("elite")):
		reflex(s, "big")


## The fall, the one owner of "this siege is over": the fortress breaks, the siege's last Sparks are paid and the "fall" event
## goes out, once. Rewind and the playtest's Fall end a siege here too, so they pay the same.
static func fall(s: Dictionary) -> void:
	if s.over:
		return
	s.fort.hp = 0.0
	s.over = true
	s.embers += Num.N.ember0 * J.pw(Num.N.emberGrowth, s.wave - 1.0) * Num.N.siegeEndEmbers
	s.fx.append({ "e": "fall" })


## Burn hurts every second per stack (Scorch: +10% per stack), harder the longer it burns (Fire); Burn + Soak on one enemy bursts into Steam.
static func status_ticks(s: Dictionary, dt: float) -> void:
	var was: String = s.src
	s.src = "status"
	if s.eff.dragDps:  # Undertow Chain (heirloom)
		for e in live(s):
			var drag := stacks(s, e, "drag")
			if drag: damage(s, e, s.eff.dragDps * drag * dt)
	_thorn_reactions(s)
	if _calderas(s):
		for e in alive(s):
			for x in e.st.burn: if x.until <= s.t and x.until > s.t - dt: _collect(s, x.n)
	# Burn grows with Fire Affinity, as spells do
	var pact: float = 2.0 if s.sk.get("Pyromancer's Pact") else 1.0
	var fire: float = 1.0 + Num.N.affDmg * s.aff if s.affEl == "Fire" else 1.0
	for e in live(s):
		var burn := stacks(s, e, "burn")
		if not burn:
			continue
		Fire.burns(s, e, dt)
		damage(s, e, Fire.heat(s, e) * (Num.N.burnDps * burn * (1.0 + Num.N.scorchPer * stacks(s, e, "scorch")) * pact * s.eff.statusPow * fire * dt))
		var soak := stacks(s, e, "soak")
		if soak and s.t >= e.get("steamAt", 0.0) and not e.dead:
			_steam(s, e, burn + soak)
	s.src = was


## Earth reactions: Mire (Thorns + Soak) holds an enemy fast; Briarfire (Thorns + Burn) sends its Burn to every Thorned enemy.
static func _thorn_reactions(s: Dictionary) -> void:
	for e in live(s):
		if not stacks(s, e, "thorns"):
			continue
		if stacks(s, e, "soak") and s.t >= e.get("mireAt", 0.0):
			e.mireAt = s.t + Num.N.mireEvery
			apply(s, e, "stun", Num.N.mireStun, -13.0)
			Ledger.note(s.led, "rx:mire")
		var burn := stacks(s, e, "burn")
		if burn and s.t >= e.get("briarAt", 0.0):
			e.briarAt = s.t + Num.N.briarEvery
			Ledger.note(s.led, "rx:briar")
			for x in live(s):
				if not is_same(x, e) and stacks(s, x, "thorns") and stacks(s, x, "burn") < burn:
					x.briarAt = maxf(x.get("briarAt", 0.0), s.t + Num.N.briarEvery)
					apply(s, x, "burn", burn, -12.0)


## Steam: Burn and Soak on one enemy burst around it and are used up (Steamworks keeps the Soak).
static func _steam(s: Dictionary, e: Dictionary, sum: float) -> void:
	e.steamAt = s.t + Num.N.steamEvery
	var p := ep(s, e)
	s.fx.append({ "e": "steam", "x": p.x, "y": p.y })
	var burst: float = Num.N.steamPer * sum * s.eff.statusPow
	Ledger.note(s.led, "rx:steam")
	for x in live(s):
		if dist(s, x, e) < 10.0 * (1.0 + s.eff.steamSpread):
			damage(s, x, burst)
	if not e.dead: _collect(s, stacks(s, e, "burn"))
	e.st.burn = []
	if not s.sk.get("Steamworks"):
		e.st.soak = []


## What each boss does while it is on the road.
static func boss_skills(s: Dictionary) -> void:
	if s.hedge != null and not alive(s).any(func(e): return e.get("boss") == "The Hayward"):
		s.hedge = null
	if s.realm == 3.0: Coldharrow.skills(s)
	for e in alive(s):
		if not e.get("boss"):
			continue
		var due: bool = s.t >= e.get("skillT", 0.0)
		match e.boss:
			"Sirocco", "Sirocco's Pack":  # Dune Dash
				if due:
					e.skillT = s.t + 12.0
					if not e.blocked and stacks(s, e, "stun") == 0.0:
						e.y = maxf(0.0, e.y - Num.N.lane / 5.0)
			"The Tattered Man":
				if due:
					e.skillT = s.t + 20.0
					_crows(s)
			"Coulter the Ploughman":
				_burrow(s, e)
			"The Hayward":  # digs while above two thirds, and lays a hedge across the road
				if e.hp > e.max * 0.66: _burrow(s, e)
				if due:
					e.skillT = s.t + 20.0
					s.hedge = { "y": maxf(5.0, e.y - 12.0), "hp": e.max * Num.N.hedgeHp }
					s.fx.append({ "e": "say", "title": "The Hayward", "text": "A hedge blocks the road and takes your turrets' shots. Destroy the hedge." })
			"Solmara":
				e.armoured = e.hp < e.max * 0.66 and e.hp > e.max * 0.33  # swift, then armoured, then just huge
				if due:
					e.skillT = s.t + 20.0
					heat_wave(s)


## Heat Wave: your strongest turret goes back to your hand, with its copies and equips (Root Anchor: never that one).
static func heat_wave(s: Dictionary) -> void:
	var best := -1
	var most := -1.0
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and not anchored(s, t) and t.paid * t.lvl > most:
			most = t.paid * t.lvl
			best = i
	if best < 0:
		return
	var t: Dictionary = s.slots[best]
	s.slots[best] = null
	if s.back[best] != null and s.back[best].get("under"):
		clear_fort(s, best)
	var cards: Array = home([t.card] + t.copies + t.equips)
	if Fusion.is_fused(t.card.name) and not t.card.get("twin"): cards.append(as_seed(t.card))
	for c in cards:
		c.disc = 0.0
		c.pow = 1.0
		c.erase("stoke")
		s.hand.append(c)
	s.fx.append({ "e": "say", "title": "Heat Wave", "text": t.card.name + " and its equips are back in your hand." })


## Ember Coil rank 3: ×(1 + its bonus per Burn stack on the target, up to 5 stacks).
static func burn_x(s: Dictionary, e: Dictionary, per: float) -> float:
	return 1.0 + per * minf(5.0, stacks(s, e, "burn")) if per else 1.0


## Area shots that land now: the enemy nearest the spot takes the full hit, the rest in the splash take N.splashRatio.
static func land_lobs(s: Dictionary) -> void:
	var due: Array = s.lobs.filter(func(l): return l.at <= s.t)
	if not due:
		return
	s.lobs = s.lobs.filter(func(l): return l.at > s.t)
	for l in due: _land(s, l)


static func _land(s: Dictionary, l: Dictionary) -> void:
	s.srcCard = l.card
	src_uid = l.uid
	var at := { "x": l.x, "y": l.y }
	var hit: Array = live(s).map(func(e): return [e, RealmMap.gap(ep(s, e), at, Num.N.laneWidth)]).filter(func(p): return p[1] < l.r)
	J.sort(hit, func(a, b): return a[1] - b[1])
	var from = J.find(s.slots, func(t): return t != null and t.uid == l.uid)
	if from != null:
		_bite(s, from.equips, hit.map(func(h): return h[0]))
		var lens = Frost.lens(s, from.equips)
		if lens: Frost.through(s, lens, hit.map(func(h): return h[0]), l.get("shots", 0.0), func(e): hit.append([e, l.r]))
	var own := fx_of(s, l.card)
	var crowd: float = 1.0 + own.get("perHit", 0.0) * hit.size()  # Blast Crew
	for k in hit.size():
		var e: Dictionary = hit[k][0]
		var m: float = vs_statuses(s, e, l.mul, l) * (l.critMult / 2.0 if l.crit else 1.0) * crowd * (Frost.vs(s, e, own) if own else 1.0)
		damage(s, e, (l.dmg + l.perBurn * stacks(s, e, "burn")) * (1.0 if k == 0 else Num.N.splashRatio), m, l.crit)
		apply_on(s, e, l.on, l.uid)
		if k < l.undertow:
			apply(s, e, "undertow", 1.0, l.uid)
	if l.get("patch"):
		add_patch(s, at, l.patch)


## Lookout Post's range (rank 3: +2).
static func look_reach(fx) -> float:
	return Num.N.monReach + fx.get("lookR", 0.0) * Num.N.rangeUnit


## How fast Heat builds and how long an Overheat lasts (skills, research).
static func heat_of(s: Dictionary) -> Dictionary:
	var bellows: float = 2.0 if s.sk.get("Bellows Doctrine") else 1.0
	return { "heatGain": Meta.research_mult(s.rs, "Forge Bellows") * bellows / Num.N.heatS,
		"overheat": Num.N.overheatS * (1.0 / 3.0 if s.sk.get("Quick Fuse") else 1.0) * bellows }


## What all turrets share this tick.
static func tower_ctx(s: Dictionary) -> Dictionary:
	var names := {}
	var equips := {}
	for t in s.slots:
		if t == null: continue
		names[Evo.base(t.card.name)] = true
		for q in t.equips: equips[q.name] = true
	var banner := 0.0
	var rich := 0.0  # Mother Oak: damage for each wave of growth
	for pair in forts(s):
		var f: Dictionary = pair[0]
		if not trap_on(f): continue
		var fx := fx_of(s, f.card.name)
		banner += fort_hits(s, f).banner * (names.size() + (equips.size() if fx.get("bannerEquips") else 0))
		rich += fx.get("rich", 0.0) * f_mult(s, f)
	var heat := heat_of(s)
	var alarm: float = 1.0 + (last_sum(s, "alarm") if s.alarmUntil > s.t else 0.0)
	var rush: float = 1.5 if s.sk.get("Deep Current") and s.aff >= 20.0 else 1.0
	var stand: float = 1.5 if has_line(s, "Last Stand") and s.fort.hp < s.fort.max * 0.25 else 1.0
	return {
		"banner": banner, "rich": rich, "heatGain": heat.heatGain, "overheat": heat.overheat,
		"horn": Landless.beat(s) * alarm * (s.hornRate if s.hornUntil > s.t else 1.0),
		"skillRate": s.eff.towerRate * rush * stand,
		"moored": Heroes.moored(s), "strong": Frost.strong(s),
	}


## How much more a turret deals beside a Watch Fire or a Lookout Post.
static func watch_x(s: Dictionary, pad: float) -> float:
	if not placed(s, pad): return 0.0
	var x := 0.0
	for pair in forts(s):
		var f: Dictionary = pair[0]
		if not trap_on(f): continue
		var fx := fx_of(s, f.card.name)
		if not fx.get("lookout") and not fx.get("watchFire"): continue
		var d := RealmMap.gap(pad_at(s, pad), pad_at(s, pair[1]), Num.N.laneWidth)
		if fx.get("lookout") and d <= look_reach(fx): x += fx.lookout * f_mult(s, f)
		if fx.get("watchFire") and d <= fx.get("watchReach", Num.N.monReach): x += fx.get("watchPct", Num.N.watchPct) * f_mult(s, f)
	return x


## `x` with what a turret or a lob deals more to an enemy with certain statuses.
static func vs_statuses(s: Dictionary, e: Dictionary, x: float, more: Dictionary) -> float:
	if more.vsDrag and stacks(s, e, "drag") > 0.0: x *= 1.0 + more.vsDrag
	if more.vsSoak and stacks(s, e, "soak") > 0.0: x *= 1.0 + more.vsSoak
	if more.get("vsThorn") and stacks(s, e, "thorns") > 0.0: x *= 1.0 + more.vsThorn
	x *= burn_x(s, e, more.get("vsBurn", 0.0))
	var dry := last_sum(s, "vsBurning")  # Drought
	return x * (1.0 + dry) if dry and stacks(s, e, "burn") > 0.0 else x


## What one equip adds to its tower at the power it was played with: damage share, fire-rate share and statuses (the one
## owner: the tower's numbers sum these, the equip card's chips show them).
static func equip_adds(q: Dictionary, qp: float, stoke = null) -> Dictionary:
	var on := {}
	for k in q.get("on", {}):
		on[k] = J.rnd(q.on[k] * qp)
	var dmg := 0.0
	if q.get("mult"):
		# Sun Crystal Stoked: its Stoked bonus in place of the Stoke's ×3, times the rest of its power (rank, Temper, Blaze)
		dmg = (q.stokedMult - 1.0) * qp / stoke if stoke != null and stoke > 1.0 and q.get("stokedMult") else (q.mult - 1.0) * qp
	return { "dmg": dmg, "rate": (q.rate - 1.0) * qp if q.get("rate") else 0.0, "on": on }


## A built turret's numbers before the enemy it hits: damage of a shot, shots a second, statuses, equips and Neighbours. Null where no
## turret stands. `c` is tower_ctx(), for whoever asks for many.
static func tower_calc(s: Dictionary, i: float, c = null):
	var tu = J.at(s.slots, i)
	if tu == null: return null
	var fx := fx_of(s, tu.card.name)
	if fx.get("k") != "turret": return null
	if c == null: c = tower_ctx(s)
	var k := {
		"tu": tu, "fx": fx,
		"rate": fx.sps * c.horn * c.skillRate,
		"pierce": fx.get("pierce", 1.0) if fx.hit == "pierce" else 0.0,
		"on": pow_on(fx.get("on", {}), tu.card.get("pow", 1.0)).duplicate(),
		"vsDrag": 0.0, "vsSoak": 0.0, "vsThorn": fx.get("vsThorned", 0.0), "vsBurn": 0.0,
		"critEvery": 0.0, "critMult": 2.0, "undertowFirst": 0.0,
		"noOverheat": false, "heatFast": 1.0, "heatTop": 1.0,
	}
	var worn: float = (1.0 if tu.equips else s.eff.bareTowerDmg) * (1.0 + _wear(s, i, k))
	if Cards.has_el(tu.card.name, "Water"): _high_water(s, k)
	if placed(s, i): _neighbours(s, i, k)
	var own := _turret_x(s, i, k, c)
	# Reef Turret rank 3: keeps half its bonus after Affinity is spent
	var aff: float = maxf(s.aff, s.affMax / 2.0) if fx.get("keepHalf") else s.aff
	var base: float = fx.dmg + fx.get("perAff", 0.0) * aff / fx.sps + fx.get("allIn", 0.0) * tu.card.get("x", 0.0) / fx.sps
	var strong: float = own * Num.N.turretMult * s.eff.towerDmg * worn * tu.card.get("pow", 1.0)
	k.power = (strong * (1.0 + (s.surge if s.surgeWave == s.wave else 0.0)) * (1.0 + Num.N.mergeBonus * (tu.lvl - 1.0)) * gm(tu.get("grow", 0.0)))
	k.shotDmg = k.power * base
	# Pyre Engine: +DPS per Burn stack on its target
	k.perBurn = 0.0
	if fx.get("perBurn"):
		k.perBurn = own * fx.perBurn * Num.N.turretMult * s.eff.towerDmg * worn * tu.card.get("pow", 1.0) * lvl_mult(s, tu.lvl) / fx.sps
	k.mul = (1.0 + c.banner) * (1.0 + watch_x(s, i))
	return k


## Adds up what a turret's equips give it. Returns their damage share.
static func _wear(s: Dictionary, i: float, k: Dictionary) -> float:
	var dmg := 0.0
	var rate := 0.0
	for eq in equips_of(s, i):
		var q := fx_of(s, eq.name)
		if q.get("k") != "equip": continue
		var x: float = 2.0 if eq.get("built") else eq.get("part", 1.0)  # built into a fused turret: double strength; a part of one, through a Crown Gear
		var part: float = minf(1.0, x)
		var a := equip_adds(q, eq.get("pow", 1.0), eq.get("stoke"))
		dmg += a.dmg + eq.get("bite", 0.0) * x  # Abyssal Harpoon: what it has gained so far
		rate += a.rate + Frost.valve(s, q) * x
		for st in a.on: k.on[st] = k.on.get(st, 0.0) + a.on[st]
		if q.get("noOverheat"): k.noOverheat = true
		if q.get("heatFast"): k.heatFast *= 1.0 + (q.heatFast - 1.0) * part
		if q.get("heatTop"): k.heatTop = maxf(k.heatTop, 1.0 + (q.heatTop - 1.0) * part)
		if q.get("pierce"): k.pierce = maxf(k.pierce, ceilf(q.pierce * x))
		k.vsBurn += q.get("vsBurn", 0.0) * x
		k.vsDrag += q.get("vsDragged", 0.0) * x
		k.vsSoak += q.get("vsSoaked", 0.0) * x
		k.vsThorn += q.get("vsThorned", 0.0) * x
		if q.get("crit4"):
			var nth: float = ceilf(q.get("critEvery", 4.0) / part)
			k.critEvery = minf(k.critEvery, nth) if k.critEvery else nth
			k.critMult = maxf(k.critMult, q.get("critMult", 2.0))
		if q.get("undertowFirst"): k.undertowFirst = maxf(k.undertowFirst, 1.0 if q.undertowFirst is bool else q.undertowFirst)
	k.rate *= 1.0 + rate
	return dmg


static func _high_water(s: Dictionary, k: Dictionary) -> void:
	for l in s.lasting:
		var wet: Dictionary = fx_of(s, l.name).get("field", {}).get("waterOn", {})
		for st in wet: k.on[st] = k.on.get(st, 0.0) + wet[st]


## Neighbours: turrets within a card's own range. Tide Bell and Undercurrent make them stronger against Dragged enemies.
static func _neighbours(s: Dictionary, i: float, k: Dictionary) -> void:
	for j in s.slots.size():
		var nb = s.slots[j]
		if nb == null or j == i: continue
		var fx := fx_of(s, nb.card.name)
		var close: bool = fx.get("k") == "turret" and RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= reach_t(s, nb)
		if close and Imbue.on_has(s, nb, "rally"): k.rate *= 1.0 + Imbue.RALLY
		if fx.get("bell") and (close or fx.get("bellAll")): k.vsDrag += fx.get("bellBonus", 0.25)
		if not close: continue
		for eq in nb.equips:
			var q := fx_of(s, eq.name)
			if q.get("k") == "equip" and q.get("vsDragged"): k.vsDrag += q.vsDragged
	for j in s.back.size():
		var f = s.back[j]
		if f != null and f.get("gear") and trap_on(f) and RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth) <= trap_reach_of(s, f):
			k.vsDrag += gear_of(s, f).vsDrag


## What makes one turret hit harder than its numbers say; its rate changes along the way.
static func _turret_x(s: Dictionary, i: float, k: Dictionary, c: Dictionary) -> float:
	var x := 1.0
	var tu: Dictionary = k.tu
	# Leviathan Tooth (heirloom): the highest-cost turret fires twice as fast, the others deal less
	if s.eff.topTowerRate != 1.0 or s.eff.otherTowers != 1.0:
		if top_tower(s) == i: k.rate *= s.eff.topTowerRate
		else: x *= s.eff.otherTowers
	if s.sp.rallyUntil > s.t: x *= 1.5  # Rally Wine (flask)
	if s.omen: x *= Omens.strength(s, int(i), tu)
	if c.moored == i: k.rate *= Heroes.MOORED
	if s.lasting: k.rate *= 1.0 + last_sum(s, "turretRate") + (last_sum(s, "topRate") if Landless.best_turret(s) == int(i) else 0.0)
	if tu.get("snowed", -1.0) > s.t: k.rate *= Coldharrow.SNOWED
	if c.strong: x *= 1.0 + c.strong
	if k.fx.get("lode"): x *= 1.0 + k.fx.lode * tu.get("lode", 0.0)
	if c.rich: x *= 1.0 + c.rich * tu.get("grow", 0.0)
	return x


## The tower with the highest printed cost (Leviathan Tooth).
static func top_tower(s: Dictionary) -> float:
	var best := -1.0
	var most := -1.0
	for i in s.slots.size():
		if s.slots[i] == null:
			continue
		var name: String = s.slots[i].card.name
		var cost: float = 6.0 if costs_x(name) else Cards.CARD[name].cost
		if cost > most:
			most = cost
			best = i
	return best


## What a crit every Nth shot is worth, averaged over all shots.
static func crit_avg(k: Dictionary) -> float:
	return 1.0 + (k.critMult - 1.0) / k.critEvery if k.critEvery else 1.0


## What a tower deals per second to a plain enemy (no statuses, no armour), with everything that scales it.
static func dps_of(s: Dictionary, k) -> float:
	return k.shotDmg * k.rate * k.mul * crit_avg(k) * s.mult if k != null else 0.0


static func tower_dps(s: Dictionary, i: float) -> float:
	return dps_of(s, tower_calc(s, i))


# ---------------- card and pad numbers (one model: every badge, pad face, popover, detail line and drop preview) ----------------
## The numbers of what stands on a pad: every badge, pad face, popover, detail line and drop preview reads them here.
static func pad_numbers(s: Dictionary, pad: float):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	if t != null:
		var k = tower_calc(s, pad)
		if k == null:
			return null
		return { "k": "turret", "dps": dps_of(s, k), "reach": reach_at(s, pad), "pierce": k.pierce, "on": k.on, "hp": t.max, "threat": threat_of(s, pad),
			"dur": 0.0, "left": 0.0, "dmg": 0.0, "banner": 0.0 }
	if f != null:
		var h := fort_hits(s, f)
		return { "k": "fort", "dps": 0.0, "reach": reach_of(s, f.card.name), "pierce": 0.0, "on": h.on, "hp": 0.0, "threat": 0.0,
			"dur": Imbue.FOREVER if Imbue.lasts(f) else fort_dur(s, f.card.name, f.lvl > 1.0), "left": f.left, "dmg": h.dmg, "banner": h.banner }
	return null


## The card as it would be played now: its own power, an All-in card with the mana it would spend, no Stoke or Blaze (they show
## as their own markers).
static func probe(s: Dictionary, name: String) -> Dictionary:
	var c := { "uid": -1.0, "name": name, "disc": 0.0, "pow": card_pow(s, name) }
	c.x = x_paid(s) if is_x(c) else 0.0
	var own := Imbue.now(name)
	if own:
		c.imb = own.imb
		c.pow *= own.fpow
		if own.get("lv0"): c.lv0 = own.lv0
	return c


## What an imbued card's strength adds to the numbers it shows.
static func shown_x(name: String) -> float:
	return Imbue.now(name).get("fpow", 1.0)


## Is pad i on the map (a supposed pad off the board has no Neighbours and no Watch Fire)?
static func placed(s: Dictionary, i: float) -> bool:
	return i >= 0.0 and i < s.padIds.size()


## Reads a board with pad `pad` holding something else (a pad index past the last is an extra pad off the map), then
## puts the board back: the one gateway for numbers of a pad that does not exist yet.
static func suppose(s: Dictionary, pad: float, slot, back, read: Callable):
	var more: bool = pad >= s.slots.size()
	if more:
		s.slots.append(null)
		s.back.append(null)
	var t = s.slots[pad]
	var f = s.back[pad]
	s.slots[pad] = slot
	s.back[pad] = back
	var out = read.call()
	s.slots[pad] = t
	s.back[pad] = f
	if more:
		s.slots.pop_back()
		s.back.pop_back()
	return out


## The numbers of the pad a tower or fort card makes when built now on a free pad (no Neighbours or Watch Fire yet; Banners,
## flasks, heirlooms, Temper and rank all count). Equips and spells: null.
static func card_numbers(s: Dictionary, name: String):
	var kind = fx_of(s, name).get("k")
	var c := probe(s, name)
	var pad: float = s.slots.size()
	if kind == "turret":
		return suppose(s, pad, _as_played(s, mk_tower(s, c, 0.0), -1), null, func(): return pad_numbers(s, pad))
	if kind == "fort":
		return suppose(s, pad, null, new_fort(s, c), func(): return pad_numbers(s, pad))
	return null


## Dragging a card onto a built pad: the pad's number now and after the drop, each in its own unit (DPS for a tower, seconds left
## for a fort). "After" is the pad as play() would leave it (the same merge, equip and replace steps).
static func drop_preview(s: Dictionary, pad: float, name: String):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	var fx := fx_of(s, name)
	if fx.is_empty() or (t == null and f == null) or (fx.k == "equip" and Omens.on(s, "smith")):
		return null
	if (fx.k != "turret" and fx.k != "fort" and not (t != null and fx.k == "equip")) or not fits(s, name, pad):
		return null  # as play() refuses
	var c := probe(s, name)
	var same: bool = Evo.same(t if t != null else f, name) and fx.k != "equip"
	var slot = null
	var back = null
	if fx.k == "equip":
		slot = t.merged({ "card": t.card.duplicate(), "equips": t.equips.duplicate() }, true)
		attach(s, slot, c, 0.0)
	elif same and t != null:
		slot = t.merged({ "card": t.card.duplicate(), "copies": t.copies.duplicate() }, true)
		level_up(s, slot, c, 0.0)
		_as_played(s, slot, int(pad))
	elif same:
		back = f.merged({ "card": f.card.duplicate(), "copies": f.copies.duplicate() }, true)
		level_up(s, back, c, 0.0)
	elif fx.k == "turret":
		slot = _as_played(s, mk_tower(s, c, 0.0), int(pad))
		slot.equips = kept_equips(s, t)
	else:
		back = new_fort(s, c)
	var now: Dictionary = pad_numbers(s, pad)
	var after: Dictionary = suppose(s, pad, slot, back, func(): return pad_numbers(s, pad))
	return { "now": _head(now), "nowIn": _unit(now), "after": _head(after), "afterIn": _unit(after), "replace": not same and fx.k != "equip" }


static func _head(n: Dictionary) -> float:
	return n.dps if n.k == "turret" else ceilf(n.left)


static func _unit(n: Dictionary) -> String:
	return "dps" if n.k == "turret" else "secs"


## A spell's damage per enemy hit, as it would land now (its own power, spell power, research, level, Affinity).
static func spell_hit(s: Dictionary, name: String, base: float) -> float:
	return base * card_pow(s, name) * shown_x(name) * (1.0 + Num.N.chain * chain_for(s, name)) * s.eff.spellDmg * s.mult * (1.0 + Num.N.affDmg * s.aff)


## What a damage number written on a card is worth now: a spell's as spell_hit, a turret's damage a second with its level, skills
## and equips (the turret on pad `pad`, else one built now).
static func text_scale(s: Dictionary, name: String, pad := -1.0) -> float:
	var kind = fx_of(s, name).get("k")
	if kind == "spell":
		return spell_hit(s, name, 1.0)
	if kind != "turret":
		return 1.0
	if pad >= 0.0 and s.slots[pad] != null and s.slots[pad].card.name == name:
		return _turret_scale(s, pad)
	var free: float = s.slots.size()
	return suppose(s, free, _as_played(s, mk_tower(s, probe(s, name), 0.0), -1), null, func(): return _turret_scale(s, free))


static func _turret_scale(s: Dictionary, pad: float) -> float:
	var k = tower_calc(s, pad)
	return k.power * k.rate / k.fx.sps * k.mul * s.mult if k != null else 1.0


## The damage a Trap's text names, as it lands now: each Burst's, or a second's on a Zone or Rubble (the Trap built on pad `pad`,
## its growth and equips included, else one set now).
static func trap_damage(s: Dictionary, name: String, pad := -1.0) -> float:
	var built = s.back[pad] if pad >= 0.0 else null
	var h := fort_hits(s, built if built != null and built.card.name == name else new_fort(s, probe(s, name)))
	return (h.dmg if h.dmg else h.dps) * s.mult


## The statuses a spell puts on each enemy it hits, at its own power.
static func spell_on(s: Dictionary, name: String) -> Dictionary:
	var fx = fx_of(s, name)
	return pow_on(fx.on, card_pow(s, name) * shown_x(name)) if fx.get("k") == "spell" and fx.get("on") != null else {}


static func turrets(s: Dictionary, dt: float) -> void:
	var c := tower_ctx(s)
	var from: int = s.fx.size()
	for i in s.slots.size():
		lands(s, from)  # what the turret before this one did
		from = s.fx.size()
		var k = tower_calc(s, i, c)
		if k != null: _turret_acts(s, i, k, c, dt)
	lands(s, from)


## One turret's tick: it warms up, and fires at what is in range when its next shot is due.
static func _turret_acts(s: Dictionary, i: int, k: Dictionary, c: Dictionary, dt: float) -> void:
	var tu: Dictionary = k.tu
	var fx: Dictionary = k.fx
	if fx.get("bell"): _ring(s, i, tu, fx, dt)
	if k.shotDmg <= 0.0 and not fx.get("perBurn"): return
	if tu.get("restUntil", 0.0) > s.t: return  # Musical Chairs
	var rate: float = k.rate
	if fx.get("heat") or k.noOverheat or k.heatFast > 1.0 or tu.get("heats") or last_sum(s, "heat"):
		var hot := heat_rate(s, tu, dt, c.heatGain, c.overheat, k, func(): return tu.get("coolW") == s.wave or reflex(s, "heat", i))
		if not hot: return
		rate *= hot
	tu.cd -= dt
	if tu.cd > 0.0: return
	tu.cd += 1.0 / rate
	s.srcCard = tu.card.name
	src_uid = tu.uid
	var me := pad_at(s, i)
	var reach := reach_at(s, i)
	var close := func(e): return RealmMap.gap(ep(s, e), me, Num.N.laneWidth) <= reach
	if fx.get("unburrow"):  # Harrow Engine rank 3
		for e in alive(s): if under(s, e) and close.call(e): surface(s, e)
	var foes: Array = live(s).filter(close)
	if not foes:
		tu.cd = maxf(tu.cd, 0.0)
		return
	if foes.size() >= 3: tu.crowdW = true  # Scythe Wheel grows twice as fast after a wave with a crowd in range
	J.sort(foes, func(a, b): return a.y - b.y)
	if Omens.on(s, "sneak"): foes = foes.filter(func(e): return not e.get("stroll")) + foes.filter(func(e): return e.get("stroll"))  # who harms nobody can wait
	_shoot(s, i, k, foes, c)


## Tide Bell's own pulse.
static func _ring(s: Dictionary, i: int, tu: Dictionary, fx: Dictionary, dt: float) -> void:
	var every: float = fx.get("bellEvery", 4.0)
	if floorf((s.t - tu.builtAt) / every) <= floorf((s.t - dt - tu.builtAt) / every): return
	for e in live(s):
		if RealmMap.gap(ep(s, e), pad_at(s, i), Num.N.laneWidth) > reach_t(s, tu): continue
		apply(s, e, "drag", 2.0, tu.uid)
		if fx.get("bellOn") != null: apply_on(s, e, fx.bellOn, tu.uid)


## A turret shoots: at the enemy nearest the walls, unless something makes it choose another.
static func _shoot(s: Dictionary, i: int, k: Dictionary, foes: Array, c: Dictionary) -> void:
	var tu: Dictionary = k.tu
	var fx: Dictionary = k.fx
	var target: Dictionary = foes[0]
	if k.critEvery:
		var swift = J.find(foes, func(e): return e.swift)
		if swift != null: target = swift
	if equip_has(s, tu.equips, "crowdAim"): target = Frost.crowded(s, foes)
	tu.shots += 1.0
	var shot := k.duplicate()
	if fx.get("nth") and fmod(tu.shots, fx.nth.every) == 0.0: shot.on = J.mix([shot.on, fx.nth.on])
	for q in tu.equips:
		var nth = fx_of(s, q.name).get("nth")
		if nth and fmod(tu.shots, nth.every) == 0.0: shot.on = J.mix([shot.on, Fusion.add_on(shot.on, nth.on)])
	# Glasshouse
	var glass = J.find(s.lasting, func(l): return fx_of(s, l.name).get("field", {}).get("hotOn") != null) if tu.get("heat", 0.0) >= Num.N.hotAt else null
	shot.hotOn = pow_on(fx_of(s, glass.name).field.hotOn, glass.pow) if glass != null else null
	if _shot_casts(s, tu, target): return
	shot.crit = k.critEvery and fmod(tu.shots, k.critEvery) == 0.0
	# a timed pulse (rank 3 tricks): this shot Splashes or hits several targets, with extra statuses
	shot.pulse = {}
	if fx.get("pulse") != null and floorf((s.t - tu.builtAt) / fx.pulse.every) > tu.get("pulses", 0.0):
		shot.pulse = fx.pulse
		tu.pulses = tu.get("pulses", 0.0) + 1.0
	shot.watch = watch_x(s, i)
	shot.x = (1.0 + c.banner) * (1.0 + shot.watch)
	shot.hits = 0.0
	shot.bit = false
	shot.many = maxf(shot.pulse.get("multi", 0.0), fx.get("multi", 0.0))
	shot.area = "splash" if shot.pulse.get("splash") and fx.hit == "single" else fx.hit
	var arcs: bool = shot.area == "splash" or shot.area == "bigsplash"
	if arcs and not shot.many and shot.pierce <= 0.0:
		_lob(s, i, shot, target, shot.area == "bigsplash")
		return
	# the Hayward's hedge: straight shots at enemies behind it hit the hedge
	if not arcs and s.hedge != null and target.y > s.hedge.y:
		s.hedge.hp -= k.shotDmg * (1.0 + c.banner) * (1.0 + shot.watch) * s.mult
		if s.hedge.hp <= 0.0: s.hedge = null
		s.fx.append({ "e": "shot", "slot": i, "x": target.x, "y": s.hedge.y if s.hedge != null else target.y, "big": false })
		return
	# an area turret that pierces (Fused Glass) hits its line without a shot to see
	if not arcs: _show_fire(s, i, shot, target)
	_fire(s, shot, target, foes)


## A fused equip casts its spell every few shots. True when that killed the target.
static func _shot_casts(s: Dictionary, tu: Dictionary, target: Dictionary) -> bool:
	for q in tu.equips:
		var cast = fx_of(s, q.name).get("shotCast")
		if cast == null or fmod(tu.shots, cast.every) != 0.0: continue
		var first: bool = tu.get("shotW") != s.wave
		tu.shotW = s.wave
		var spell := fx_of(s, cast.name)
		var hurts: bool = spell.get("k") == "spell" and (spell.get("dmg") or spell.get("on") != null or spell.get("rain") != null)
		mini_(s, cast.name, cast.pow * extra(s, q), q.uid, first and not hurts, ep(s, target))
		s.src = "turret"
		s.srcCard = tu.card.name
		src_uid = tu.uid
		if target.dead: return true
	return false


static func _show_fire(s: Dictionary, i: int, shot: Dictionary, target: Dictionary) -> void:
	var at := ep(s, target)
	s.fx.append({ "e": "shot", "slot": i, "x": at.x, "y": at.y, "id": target.id, "way": "many" if shot.many else "line" if shot.pierce > 0.0 else "one",
		"big": shot.fx.hit != "single" or shot.shotDmg >= 40.0 or not shot.pulse.is_empty() })


## A straight shot: at one enemy, at several, or on down the road through a line of them.
static func _fire(s: Dictionary, shot: Dictionary, target: Dictionary, foes: Array) -> void:
	var fx: Dictionary = shot.fx
	var many: float = shot.many
	var hit: Array = [target]
	if many: hit = foes.slice(0, int(many))
	elif shot.pierce > 0.0: hit = foes.filter(func(e): return e.y >= target.y and e.y - target.y < 24.0).slice(0, int(shot.pierce))
	for e in hit:
		_hit(s, shot, e)
		if not many and shot.pierce > 0.0 and e.armoured and not fx.get("pierceArmour") and not Fire.melts(s, e): break
	# Twin Quivers (heirloom)
	if not many and shot.pierce <= 0.0 and s.eff.volleyEvery and fx.hit == "single" and fmod(shot.tu.shots, s.eff.volleyEvery) == 0.0: _hit(s, shot, target)
	var lens = Frost.lens(s, shot.tu.equips)
	if lens: Frost.through(s, lens, hit, shot.tu.shots, func(e): _hit(s, shot, e))


static func _hit(s: Dictionary, shot: Dictionary, e: Dictionary) -> void:
	var tu: Dictionary = shot.tu
	if not shot.bit: shot.bit = _bite(s, tu.equips, [e])
	var x: float = vs_statuses(s, e, shot.x, shot) * (shot.critMult / 2.0 if shot.crit else 1.0)
	damage(s, e, shot.shotDmg + shot.perBurn * stacks(s, e, "burn"), x * Frost.vs(s, e, shot.fx), shot.crit)
	apply_on(s, e, shot.on, tu.uid)
	if shot.hotOn != null: apply_on(s, e, shot.hotOn, -30.0)
	if shot.pulse.get("on") != null: apply_on(s, e, shot.pulse.on, tu.uid)
	if shot.hits < shot.undertowFirst:
		shot.hits += 1.0
		apply(s, e, "undertow", 1.0, tu.uid)


## An area shot arcs to where its target will be, and splashes whoever is there when it lands.
static func _lob(s: Dictionary, i: int, shot: Dictionary, target: Dictionary, big: bool) -> void:
	var tu: Dictionary = shot.tu
	var flight: float = minf(1.2, 0.35 + RealmMap.gap(pad_at(s, i), ep(s, target), Num.N.laneWidth) / 60.0)
	var there := ahead(target, flight)
	var at := ep(s, there)
	var wide: float = (Num.N.bigSplash if big else Num.N.splash) * shot.fx.get("splashX", 1.0)
	var on: Dictionary = shot.on.duplicate()
	if shot.hotOn != null: on.burn = on.get("burn", 0.0) + shot.hotOn.burn
	on.merge(shot.pulse.get("on", {}), true)
	s.lobs.append({
		"at": s.t + flight, "x": at.x, "y": at.y, "r": wide,
		"dmg": shot.shotDmg, "perBurn": shot.perBurn, "mul": shot.x, "crit": shot.crit, "critMult": shot.critMult,
		"vsDrag": shot.vsDrag, "vsSoak": shot.vsSoak, "vsThorn": shot.vsThorn, "vsBurn": shot.vsBurn, "on": on, "undertow": shot.undertowFirst,
		"uid": tu.uid, "card": tu.card.name, "patch": shot.fx.get("patch"), "shots": tu.shots,
	})
	s.fx.append({ "e": "lob", "slot": i, "x": at.x, "y": at.y, "flight": flight, "r": wide, "path": target.get("path", 0.0), "left": there.y,
		"side": target.x, "at": s.t + flight, "big": big or shot.shotDmg >= 40.0 })


# ---------------- autoplay ----------------
## Plays one card by itself, slowly picked: true when one was played.
static func auto_play(s: Dictionary) -> bool:
	for pad in Evo.waiting(s): Evo.evolve(s, pad, Evo.bot_choice(s, pad))
	var order: Array = range(s.hand.size())
	J.sort(order, func(a: int, b: int): return _chain_place(s, s.hand[b]) - _chain_place(s, s.hand[a]))
	for i in order:
		var c: Dictionary = s.hand[i]
		if not can_afford(s, c) or (is_x(c) and s.mana < s.manaMax - 1.0) or _bot_waits(s, c, fx_of(s, c.name)):
			continue
		var kind := target_kind(c.name)
		var target := _bot_target(s, c, kind)
		if target < 0.0 and kind in ["slot", "back", "turret"]:
			continue
		if play(s, i, target):
			return true
	return false


## Spells go first (setups, then payoffs), so they chain.
static func _chain_place(s: Dictionary, c: Dictionary) -> float:
	var fx := fx_of(s, c.name)
	if fx.get("k") != "spell": return 0.0
	return 1.0 if fx.get("vsSoaked") or fx.get("perStack") != null else 2.0


## The pad a card goes on when it plays itself, -1 for none.
static func _bot_target(s: Dictionary, c: Dictionary, kind: String) -> float:
	if kind == "turret":
		var turret: float = J.find_ix(s.slots, func(t): return t != null)
		return turret if turret >= 0.0 else J.find_ixi(s.back, func(f, j): return f != null and equip_fits(s, c.name, j))
	if kind != "slot" and kind != "back":
		return -1.0
	if s.padPicks > 0.0 and best_pad(s, c.name) < 0.0:
		open_best_site(s, c.name)
	var target := best_pad(s, c.name)
	var row: Array = s.slots if kind == "slot" else s.back
	var same: float = J.find_ixi(row, func(_x, j): return levels_up(s, c.name, j))
	if same >= 0.0 and (target < 0.0 or row[same].lvl < Num.N.mergeMaxLvl):  # past this level it fills the empty pads first
		target = same
	return target if target >= 0.0 else weak_pad(s, c)


## Is this a card that should stay in hand for now?
static func _bot_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if fx.get("k") == "spell" and (not bot_wants(s, c, fx) or _spell_waits(s, c, fx)):
		return true
	if fx.get("devour") and _levels(s, -1) < 4.0: return true  # The Warwolf waits for turrets worth taking down
	if fx.get("mimic") and forts(s).filter(func(p): return not is_monument(s, p[0].card.name)).size() < 2: return true
	return fx.get("crown") and s.slots.filter(func(t): return t != null and not t.equips.is_empty()).size() < 2


static func _spell_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	var foes := live(s)
	var boss: bool = foes.any(func(e): return e.get("boss"))
	var up: Array = s.slots.filter(func(t): return t != null)
	# earth: growth and repair want turrets; Ripe Reckoning wants a ripe hand; Fallow Field a thin hand; Patience a full one
	if fx.get("growAll") and up.filter(func(t): return t.get("sowAt") == null).size() < 2: return true
	if fx.get("towerRepair") and not up.any(func(t): return t.hp < t.max * 0.7): return true
	if fx.get("perRip") and not boss and J.reduce(s.hand, 0.0, func(a: float, h): return a + h.get("rip", 0.0)) < 6.0: return true
	if fx.get("fallow") and s.hand.size() > 3: return true
	if fx.get("ripenHand") and s.hand.size() < 4: return true
	# damage waits for a crowd or a boss
	if foes.size() < 5 and not boss:
		if ["dmg", "rain", "perAff", "horn", "allIn", "vsBurning"].any(func(k): return fx.get(k)): return true
		if fx.has("on") and ["burn", "thorns", "seeded"].any(func(k): return fx.on.get(k)): return true
	# fire: Stoke right before something worth tripling; Wildfire needs Burning enemies; Tinker needs two turrets; Phoenix Rite when it hurts
	if fx.get("stoke") and (s.stoke or s.mana - cost_of(s, c) < 3.0 or s.hand.size() < 2): return true
	if fx.get("burningOnly") and foes.filter(func(e): return stacks(s, e, "burn") > 0.0).size() < 3: return true
	if fx.get("tinker") and up.size() < 2: return true
	if fx.get("nearWalls") and s.fort.hp > s.fort.max * 0.7 and foes.filter(func(e): return e.y < Num.N.nearWalls).size() < 3: return true
	# payoffs wait until the front enemy carries their status (a setup card plays first), unless it is a boss
	if fx.get("vsSoaked") or fx.get("perStack") != null:
		if not foes: return true
		var first: Dictionary = front(s, 1.0)[0]
		if stacks(s, first, "soak" if fx.get("vsSoaked") else fx.perStack.st) == 0.0 and not first.get("boss"): return true
	# Standing Orders (skill): damage spells wait for 10 Affinity
	if s.sk.get("Standing Orders") and Cards.deals_damage(fx) and s.aff < 10.0 and not boss: return true
	return fx.get("spendAff") and s.aff < 20.0 and not boss


## Is now a good time for a spell? Spells that last several waves go down before a wave walks in, answers stay in hand for their
## trigger, searches fill a thin hand, a Fuse spell waits for a pair that gains something.
static func bot_wants(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if not castable(s, c, fx):
		return false
	var foes := live(s)
	var early: bool = not foes or s.queue.size() > s.batch.total / 2.0
	var big: bool = foes.any(func(e): return e.get("boss"))
	if fx.get("next") != null and s.lasting.any(func(l): return l.name == c.name and l.until > s.wave):
		return false
	if fx.get("field") != null:
		return early and not s.lasting.any(func(l): return l.name == c.name and l.until > own_wave(s)) and _wants_field(s, fx.field)
	if fx.get("fuse") != null:
		var p = auto_parts(s, c, fx)
		return (p != null and s.hand.size() < s.handMax and fuse_worth(s, p[0], p[1]) >= 1.5
			and s.mana >= maxf(cost_n(s, p[0].name), cost_n(s, p[1].name)) - fx.fuse.get("disc", 0.0))
	if fx.get("mark") or fx.get("delve"): return Frost.bot_wants(s, fx)
	if fx.get("reflex"):
		if s.reflexW != s.wave and s.hand.size() < s.handMax - 1.0: return false
		if fx.get("nearWalls"): return foes.filter(func(e): return e.y < Num.N.nearWalls).size() >= 3
		return foes.size() >= 3 if fx.get("vent") else foes.size() >= 5 or big
	if fx.get("match") != null or fx.get("line") != null:
		return early or foes.size() >= 4 or big
	if fx.get("rot"):
		return s.back.any(func(f): return f != null and trap_on(f) and not f.get("under") and not is_monument(s, f.card.name) and f.left >= 2.0 and f.left <= fx.rot + 1.0)
	if fx.get("armSooner"):
		if s.back.any(func(f): return f != null and not trap_on(f) and arms_in(s, f) > 1.0): return true
		return foes.size() >= 4 and s.back.any(func(f): return f != null and trap_on(f) and not f.get("armed") and _springs(fx_of(s, f.card.name)))
	if fx.get("spare") != null:
		return s.hand.size() <= 6 and (free_pad(s) < 0.0 or s.hand.filter(func(h): return is_part(s, h)).size() >= 2)
	if fx.get("gauge"):
		return s.hand.filter(func(h): return not is_same(h, c) and fx_of(s, h.name).get("k") == "spell" and cost_of(s, h) <= maxf(1.0, s.mana - 1.0)).size() >= 2
	if fx.get("choose") != null:
		var mode := pick_mode(s, c, fx)
		var m = J.at(fx.choose, mode)
		return m != null and (not m.get("stoke") or mode >= 0.0) and (m.get("seek") == null or s.hand.size() <= 6)
	if fx.get("seek") != null or fx.get("dig") or (fx.get("recall") and fx.get("once")):
		return s.hand.size() <= 6
	if fx.get("muster"): return mustered(s) >= 8.0 and (big or foes.size() >= 8)
	if fx.get("perGrow"):
		return J.reduce(s.slots, 0.0, func(a: float, t): return a + (t.get("grow", 0.0) if t != null else 0.0)) >= 8.0
	return true


## Does the board gain from this lasting spell?
static func _wants_field(s: Dictionary, f: Dictionary) -> bool:
	var built: Callable = func(el: String): return s.slots.any(func(t): return t != null and Cards.has_el(t.card.name, el))
	if f.get("growMore") or f.get("heat"):
		return s.slots.filter(func(t): return t != null and t.get("sowAt") == null).size() >= 2
	if f.get("waterReach"):
		return built.call("Water")
	if f.get("burnStays"):
		return built.call("Fire") or s.affEl == "Fire"
	if f.get("relay"):
		return (s.hand + s.deck).filter(func(h): return fx_of(s, h.name).get("k") == "spell").size() >= 6
	return true


static func _springs(fx: Dictionary) -> bool:
	return fx.get("spikes") or fx.get("floodgate") or fx.get("cinderTrap")


## How much of the road lies within `r` of a pad, and how far up it reaches.
static func pad_cover(s: Dictionary, i: float, r: float) -> Dictionary:
	var key: String = J.s(s.realm) + ":" + J.s(J.at(s.padIds, i)) + ":" + J.s(r)
	if cover_memo.has(key):
		return cover_memo[key]
	var p := pad_at(s, i)
	var cover := 0.0
	var first := 0.0
	for path in RealmMap.map_of(s.realm).paths:
		for y in range(0, 101, 2):
			if RealmMap.gap(RealmMap.point_at(path, y, 0.0, Num.N.laneWidth), p, Num.N.laneWidth) <= r:
				cover += 2.0
				first = maxf(first, y)
	cover_memo[key] = { "cover": cover, "first": first }
	return cover_memo[key]


## Where autoplay builds: towers where most path is in range; walls, zones and traps where your towers shoot and most path passes
## close; forts that only give mana, cards or shields at the back, out of harm's way.
static func pad_score(s: Dictionary, i: float, name: String) -> float:
	var sow = fx_of(s, name).get("sow")
	if sow != null:
		name = sow.into  # a Seed goes where its turret will want to be
	if not fits(s, name, i):
		return NOWHERE
	var fx := fx_of(s, name)
	if fx.get("k") == "turret":
		return pad_cover(s, i, reach_of(s, name)).cover
	if fx.get("k") != "fort":
		return 0.0
	var guns := 0.0
	var near_by := 0.0
	for j in s.slots.size():
		var t = s.slots[j]
		if t == null: continue
		var d := RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
		if fx_of(s, t.card.name).get("k") == "turret" and d <= reach_t(s, t): guns += 1.0
		if d <= fx.get("watchReach", Num.N.monReach): near_by += 1.0
	if WALLS.has(name):
		return guns * 100.0 + pad_cover(s, i, Num.N.rubbleReach).cover
	if ["moat", "trench", "floodgate", "spikes", "cinderTrap", "caldera", "barrow", "mimic", "zone", "cairn"].any(func(k): return fx.get(k)):
		return guns * 100.0 + pad_cover(s, i, Num.N.moatReach if fx.get("moat") else Num.N.trapReach).cover
	if fx.get("watchFire") or fx.get("mantlet") or fx.get("lookout"):
		return near_by
	return -pad_cover(s, i, Num.N.sight).cover


## The free pad that scores best for a card, -1 for none.
static func best_pad(s: Dictionary, name: String) -> float:
	var best := -1.0
	var most := NOWHERE
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null:
			continue
		var v := pad_score(s, i, name)
		if v > most:
			most = v
			best = i
	return best


## The bot (and autoplay) spends a pad unlock on the site that scores best for this card.
static func open_best_site(s: Dictionary, name: String) -> void:
	var best := -1.0
	var most := NOWHERE
	for k in candidates(s):
		s.padIds.append(k)
		s.slots.append(null)
		s.back.append(null)
		var i := best_pad(s, name)
		var v: float = pad_score(s, i, name) if i == s.slots.size() - 1.0 else NOWHERE
		s.padIds.pop_back()
		s.slots.pop_back()
		s.back.pop_back()
		if v > most:
			most = v
			best = k
	if best >= 0.0:
		open_pad(s, best)


## With every pad taken, the bot rebuilds the pad worth least (mana in it) when the new card costs more.
static func weak_pad(s: Dictionary, c: Dictionary) -> float:
	var cost: float = s.mana if costs_x(c.name) else J.nn(Cards.CARD.get(c.name, {}).get("cost"), 0.0)
	var best := -1.0
	var least := 1e9
	for i in s.slots.size():
		var t = s.slots[i]
		var f = s.back[i]
		if is_monument(s, c.name) and not fits(s, c.name, i):
			continue
		var worth := 0.0
		if t != null:
			worth = t.paid * (t.hp / t.max)
		elif f != null:  # forts never wear down, so the bot keeps them unless it has much better
			worth = (Cards.CARD.get(f.card.name, {}).get("cost", 1.0) + 2.0) * f.lvl
		if worth < least:
			least = worth
			best = i
	# a Trap never pushes a road turret out for want of a worse pad on the road
	return best if best >= 0.0 and fits(s, c.name, best) and cost >= least + 1.0 else -1.0


## One think of the bot: play what it can, up to BOT_PLAYS cards. Returns how many it played.
static func bot_think(s: Dictionary) -> float:
	var n := 0.0
	while n < BOT_PLAYS and auto_play(s):
		n += 1.0
	return n


## A first-hour lesson adds cards mid-siege: they are shuffled into the deck.
static func shuffle_in(s: Dictionary, names: Array) -> void:
	for n in names:
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), inst(s, n))


## The next few cards of the deck, top first (Second Sight).
static func peek(s: Dictionary, n: float) -> Array:
	var top: Array = J.slice(s.deck, -n)
	top.reverse()
	return top


# ---------------- the Ledger (Chronicle): it only watches ----------------
static func noteplay(s: Dictionary, name: String, k: String, paid: float) -> void:
	var led: Dictionary = s.led
	Ledger.note(led, "p")
	Ledger.note(led, "p:" + { "turret": "t", "equip": "e", "spell": "s" }.get(k, "f"))
	Ledger.note(led, "p:" + Cards.element_of(name).to_lower())
	if not Fusion.is_fused(name):
		Ledger.note(led, "pc:" + name)  # the Chronicle counts printed cards
	if costs_x(name):
		Ledger.top(led, "mx:allin", paid)


static func note_merge(s: Dictionary, lvl: float, tower: bool) -> void:
	Ledger.note(s.led, "merge")
	if tower and lvl >= 4.0:
		Ledger.note(s.led, "lv4")
		Ledger.top(s.led, "mx:lv4now", s.slots.filter(func(t): return t != null and t.lvl >= 4.0).size())


## Full House: every open site built (once per siege).
static func note_full(s: Dictionary) -> void:
	if s.led.get("f:full"): return
	for i in s.slots.size():
		if s.slots[i] == null and s.back[i] == null: return
	s.led["f:full"] = 1.0
	Ledger.note(s.led, "full")


## The hero was knocked out (during a realm-boss fight that spoils "Flawless").
static func note_ko(s: Dictionary) -> void:
	s.led["f:ko"] = 1.0


