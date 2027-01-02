class_name Siege
## A siege: its state, how it starts, and one step of time.
## The state is a Dictionary that is saved as JSON, so every number in it is a float.


## A new castle with its opening hand. `o` says who fights: "seed", "level", "deck", "hero", and what the dynasty brings along.
static func new_siege(o: Dictionary) -> Dictionary:
	var s := _blank(o)
	if o.get("omen"): Omens.begin(s, o.omen, o.get("ahead", 1.0))
	Effects.skill_effects(s.eff, s.sk, s.rs, s.lines)  # skills, research and bloodlines join the Chronicle's perks
	Omens.effects(s)
	Prizes.bring(s, J.arr(o.get("relics")))
	s.pads.free += s.eff.padPicks
	s.pads.unused = Piles.shuffle(s, s.pads.unused)
	_strengthen(s, o)
	s.deck = Piles.shuffle(s, o.deck.map(func(name: String): return Fx.inst(s, name)))
	if Fx.has_line(s, "Wild Spark"): _spark(s, J.once(o.deck.map(Runes.card_of)))
	_cheap_first(s)
	for k in ceili(s.sk.get("Firm Foundations", 0.0)): _found(s)
	if Fx.has_line(s, "Old Habits"): _old_habit(s)
	for i in ceili(Num.N.openHand + s.eff.openHand): Piles.draw(s)
	s.mana += s.eff.startMana
	s.aheadTo = maxf(1.0, o.get("ahead", 1.0))
	s.aheadS = o.get("aheadS", 0.0)
	s.aheadBosses = o.get("aheadBosses", 0.0)
	Spoils.opening_draft(s)
	Waves.refill_plans(s)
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
		"no": -1.0,  ## which castle of the dynasty this is, once Dynasty.number has said so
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
		"fortMult": 1.0,  ## all health of what is built
		"omen": "",
		"om": {},  ## what the Omen keeps
		"sp": Spoils.new_sp(o.get("spoils")),
		"wild": null,  ## Wild Spark's two cards: "up" and "down"
		# the fortress and the hero
		"fort": { "hp": 0.0, "max": 0.0, "wear": 0.0, "mend": 0.0 },  ## lives; the parts of one lost and won so far
		"risen": false,  ## Phoenix Rite has saved it
		# the bargains of level 15 (Deals, DealActs)
		"deals": 0.0,  ## how many stand
		"bled": 0.0,  ## lives lost in the siege
		"frail": 1.0,  ## the part of their health that turrets have
		"els": {},  ## element -> when a card of it was last played
		"lastEl": "",  ## the element of the last card you played
		"castAt": -99.0,  ## when the last spell was cast
		"undead": [],  ## the Restless Dead that stand on the road
		"orchard": [],  ## turrets on their way back
		"hero": { "on": o.hero, "hp": hero_hp, "max": hero_hp, "swing": 0.0, "homeUntil": -1.0, "out": 0.0, "soaks": 0.0, "sweeps": 0.0, "x": 0.5,
			"y": Num.N.heroAt },
		"heroFocus": { "id": -1.0, "n": 0.0, "lobs": 0.0 },  ## Brask's target
		# cards
		"hand": [],
		"handMax": Num.N.handMax,
		"deck": [],  ## the top is its end
		"discard": [],
		"free": 0.0,  ## how many of your next cards cost nothing (Still Water)
		"green": 0.0,  ## damage share that First Green gave all turrets
		"ash": [],  ## the cards that were spent: they are back for the next siege
		"shuffleWave": -1.0,  ## the wave in which the discard pile was last shuffled in
		"salvWave": -1.0,
		"freshWave": -1.0,  ## Fresh Orders
		"plays": 0.0,
		"landed": [],  ## the epic cards that were played: the first time is the grandest
		"trapNames": [],  ## the different Traps you have built, for a Linchpin
		"recent": [],  ## the last 12 cards
		"lastKind": "",  ## Two Banners: the type of the last card
		"lastLost": "",  ## the last turret that fell
		"onceW": {},  ## the wave in which a card did what it does once a wave
		"reflexW": -1.0,
		"trapsArmed": false,
		# what runes keep
		"runeAt": {},  ## when those that wait a while work again
		"ardorTo": -1.0,  ## until then your turrets attack faster
		"debtOf": "",  ## the card that was played with a Debitum
		"debtTo": -1.0,  ## until then no mana comes in
		# mana, and what the next card costs or gets
		"mana": Num.N.startMana,
		"manaMax": Num.N.manaMax,
		"manaBase": Num.N.manaMax,  ## the most mana before what is built adds to it
		"nextDisc": 0.0,
		"well": 0.0,  ## how many of the next cards a Mana Well makes 1 cheaper
		"nextDiscLeft": 0.0,  ## how many cards that is for
		"nextTurretDisc": 0.0,
		"quick": 0.0,  ## cards that cost 1 less, left
		"stoke": 0.0,
		"blaze": 0.0,
		"blazes": 0.0,
		# Affinity
		"aff": 0.0,
		"affEl": "",
		"affOther": 0.0,  ## the other element's, with two moons
		"affMax": 0.0,
		"hold": false,  ## nothing may spend it
		"swells": 0.0,
		"tide": 0.0,  ## only older builds still read it
		"spent": 0.0,  ## since you began on this element
		"spentAll": 0.0,  ## in the whole siege
		"spentOther": 0.0,
		"spentAt": -99.0,
		"spends": [],  ## the last 20 s of it
		"snaps": 0.0,  ## Cold Snaps that wait
		# spells
		"lately": [],  ## when you played each card of the last N.latelyS seconds
		"firstSpellW": -1.0,
		"spell0": false,  ## one was cast this wave
		"spellsCast": 0.0,
		"echoWave": -1.0,
		"echoNext": 0.0,  ## Long Echo: how strong the Echo of the next aimed spell is
		"later": [],  ## spells that land once their time has come
		"hornUntil": -1.0,
		"hornRate": 1.5,
		"soakPaid": { "w": -1.0, "n": 0.0 },
		"rains": [],
		"lasting": [],  ## spells that work for some waves
		"walk": [],  ## statuses that enemies walk in with
		"fires": [],
		"matches": [],
		"patches": [],  ## thorns on the road
		"ownHedge": null,
		"blocks": [],  ## of stone (Falling Masonry): "ys", how far down each road, "x" and "y" on the map, "hp", "max"
		"roads": {},  ## ice, by path
		"midIce": -1.0,  ## when Long Winter freezes the next one
		# the board
		"padIds": [],  ## the site of each pad
		"ground": [],  ## what kind of pad it is, as in Pads.KIND
		"pads": Pads.fresh(o.get("realm", 0.0)),  ## the pad deck
		"slots": [],  ## the turret on each pad, or null
		"back": [],  ## the Trap or Monument on each pad, or null
		"lobs": [],  ## shots in the air
		"cast": { "src": "other", "card": "", "uid": 0.0, "aim": null, "pick": {}, "pad": -1.0 },  ## who acts now (Hurt.source)
		"dmgBy": {},  ## the damage done, by source
		# the clocks (Flow)
		"begun": false,  ## the player has called the siege
		"still": false,  ## testers and tests only: no clock runs and nobody comes
		"wave": 0.0,  ## the rounds of 20 s, this one included
		"roundAt": 0.0,  ## when it began
		"crystal": 0.0,  ## how full the next crystal is, 0 to 1
		"card": 0.0,  ## how far the next card is
		"beat": false,  ## it is there, but the hand is full
		"swap": true,  ## one card can go back for a new one
		"room": 0.0,  ## crystals there is more room for since the start
		# the enemies to come
		"danger": 0.0,  ## how strong they are; the player never sees it
		"band": 0.0,  ## how many bands have come
		"bandAt": 0.0,  ## when the next one does
		"pullAt": 0.0,
		"bossAt": 10.0,  ## the next boss: the bosses before it, times 10 (Lane.BOSSES)
		"fights": false,  ## it is here
		"slipped": false,  ## and one of it got through the gate, so it will be back
		"warned": false,  ## the player was told that a boss comes
		"came": 0.0,  ## how many elites and bosses have come, in turns
		"comesAt": 0.0,  ## when the next of them does
		"roseAt": 0.0,
		"haste": 1.0,  ## how many times as fast the siege's clock runs (Flow._hurry)
		"hurried": 0.0,  ## the seconds it gained that way
		"nearAt": 0.0,  ## when an enemy was last past the first quarter of the road
		"midAt": 0.0,  ## and past the middle
		"cisternAt": 0.0,  ## when Cisterns pay again
		"bannersW": -1.0,  ## Two Banners: the round of its last discount
		"lived0": 0.0,  ## the seconds survived when it began: those a head start skipped
		"beganAt": 0.0,
		"aheadTo": 1.0,  ## the Danger it may skip to
		"aheadS": 0.0,  ## the seconds that are skipped then, 0 if nobody knows
		"aheadBosses": 0.0,  ## and the bosses
		"ahead": null,  ## a head start: "to", the Danger "paid" and the "draws" left
		"askOmen": false,  ## the screen asks for an Omen first
		"queue": [],  ## enemies on their way
		"batch": { "total": 0.0 },  ## the band that came last
		"enemies": [],
		"plan": null,  ## the next band's signs
		"plans": [],  ## and those of some after it
		"ropes": 0.0,
		# what bosses do (Bosses), and what is left of them
		"fogs": [],  ## Skerrow's
		"flood": null,  ## Drownmother's: how far it comes, "from" and "until"
		"beam": null,  ## Solmara's: "from" and "until"
		"hedges": [],  ## the Hayward's: "y", "hp", "max"
		"shafts": [],  ## Auger's: "y", "path", "at"
		"graves": [],  ## the last enemies that were beaten in Vaelbrine
		"trophyAt": {},  ## when each trophy works next
		"kills": 0.0,
		"bossKills": [],
		"bigDown": 0.0,  ## elites and bosses you have beaten
		"told": false,  ## the screen has said that the next realm is open
		"xp": 0.0,
		"embers": 0.0,
		"led": {},  ## counts for the Chronicle
		# marks that tell older saves apart
		"fortSecs": true,
		"trapWaves": true,
		"flow": true,
		"eqStoke": true,
		"effV": 3.0,
	}


## Skills, Heritage and the level make mana, fortress and hero stronger.
static func _strengthen(s: Dictionary, o: Dictionary) -> void:
	var rebirths: float = o.get("rebirths", 0.0)
	s.mult *= J.pw(Num.heritage_dmg(), rebirths)
	s.manaBase = Num.N.manaMax + s.eff.manaMax
	s.manaMax = s.manaBase * Omens.purse(s)
	s.fortMult = J.pw(Num.heritage_hp(), rebirths)
	s.fort.hp = Num.N.lives + s.eff.lives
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
	return cost if cost is float and Fx.of(s, c.name).get("k") == "turret" else null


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
	if best < 0: return
	var c: Dictionary = s.deck.pop_at(best)
	_stand(s, _own_pad(s, c.name), c, least)


## A pad for a building that is there from the start, on the best place for it. It costs nothing and takes no pad card.
static func _own_pad(s: Dictionary, name: String) -> float:
	return Pads.add(s, Bot.best_site(s, name), "plain")


## Old Habits (bloodline): one random turret, Trap or Monument from the deck starts built.
static func _old_habit(s: Dictionary) -> void:
	var those: Array = range(s.deck.size()).filter(func(i): return _turret_cost(s, s.deck[i]) != null or Fx.of(s, s.deck[i].name).get("k") == "fort")
	if not those: return
	var at: int = those[s.r.pick(those.size())]
	var c: Dictionary = s.deck.pop_at(at)
	var pad := _own_pad(s, c.name)
	if Fx.of(s, c.name).k == "turret":
		_stand(s, pad, c, _turret_cost(s, c))
	else:
		s.back[pad] = Board.mk_fort(s, c, true)
		Mana.forts_changed(s)


## Skills, research and card ranks as they are now, for the siege that is being fought. What a skill gives only at the start
## of a siege (cards, mana, a built turret, a pad) it gives once now; learning it again after a reset gives it no second time.
static func study(s: Dictionary, skills: Dictionary, research: Dictionary, ranks: Dictionary, chronicle: Dictionary) -> void:
	if s.over or (s.sk == skills and s.rs == research and s.ranks == ranks): return
	var was: Dictionary = s.eff
	var fort: Dictionary = s.fort.duplicate()
	var bare: float = fort.max - Board.walls(s)
	var walls := Board.worths(s, s.back)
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
	Mana.forts_changed(s)
	s.pads.free += s.eff.padPicks - was.padPicks  # under 0 when it is spent already, so learning it again gives no other one
	Board.rewall(s, walls)
	s.fort.max = bare + s.eff.lives - was.lives + Board.walls(s)
	s.fort.hp = clampf(fort.hp + maxf(0.0, s.fort.max - fort.max), minf(1.0, fort.hp), s.fort.max)
	for k in ["max", "hp"]: s.hero[k] *= s.eff.heroHp / was.heroHp
	for t in s.slots:
		if t == null: continue
		var part: float = t.hp / t.max
		Board.rehp(s, t)
		t.hp = t.max * part
	# what a skill gives at the start of a siege
	var fresh := func(n: String) -> float:
		var more_now: float = maxf(0.0, s.sk.get(n, 0.0) - s.gave.get(n, 0.0))
		s.gave[n] = maxf(s.sk.get(n, 0.0), s.gave.get(n, 0.0))
		return more_now
	if fresh.call("Steady Hand"): for i in 2: Piles.draw(s)
	if fresh.call("Kindled Start"): s.mana = maxf(s.mana, s.manaBase) + 3.0
	if fresh.call("Quick Hands"): s.quick = 3.0
	for k in int(fresh.call("Firm Foundations")):
		var own: Array = s.deck.filter(func(c): return Cards.CARD[c.name].type == "Turret" and Cards.CARD[c.name].cost is float)
		if own.is_empty(): break
		var c: Dictionary = own.reduce(func(a, b): return b if Cards.CARD[b.name].cost < Cards.CARD[a.name].cost else a)
		s.deck = s.deck.filter(func(x): return x.uid != c.uid)
		var slot := Lane.free_pad(s)
		_stand(s, slot if slot >= 0.0 else _own_pad(s, c.name), c, Cards.CARD[c.name].cost)


## A turret that a skill puts on the map from your deck, on a free pad.
static func _stand(s: Dictionary, pad: float, c: Dictionary, paid: float) -> void:
	var twin := Omens.double(s, c)
	s.slots[pad] = Board.mk_tower(s, c, paid)
	Board.plant(s, pad)
	Omens.bring_twin(s, int(pad), twin, paid)


## One tick of the battle. The order of its parts is part of the rules: they share one generator, so a change of order changes
## every battle after it. Until the player calls the siege nothing moves.
static func step(s: Dictionary, dt: float = Num.N.tick) -> void:
	if s.over:
		return
	if not s.begun:
		_auto(s, dt)
		return
	s.t += dt
	DealActs.tick(s, dt)
	RuneActs.tick(s)
	Flow.tick(s, dt)
	_owed_spoils(s)
	_open_won(s)
	_arrive(s)
	var road := Enemies.survey(s)
	Omens.tick(s, dt)
	road.cold = Omens.cold(s)
	Bosses.run(s)
	if s.realm == 3.0: Coldharrow.pulls_up(s)
	Hurt.status_ticks(s, dt)
	Frost.tick(s, dt)
	road.ice = Frost.walls(s)
	Lasting.road_spells(s)
	Enemies.look_out(s, road)
	Enemies.move_all(s, road, dt)
	_hero_acts(s, dt)
	if s.trapsArmed: for pair in Traps.at_work(s): Traps.spring(s, pair[0], pair[1])
	Traps.run(s, dt)
	Board.raise_walls(s)
	Hurt.source(s, "turret")
	Enemies.watch_walk(s, dt)
	Turrets.run(s, dt)
	Turrets.land_lobs(s)
	Lasting.rain(s, dt)
	Hurt.source(s, "other")
	Lasting.echoes(s)
	Trophies.tick(s)
	Lasting.triggers(s)
	_auto(s, dt)
	_bury(s)
	Spoils.spoils_tick(s)
	if s.cantFall: s.fort.hp = maxf(1.0, s.fort.hp)
	if s.fort.hp <= 0.0 and not Spells.rise(s) and not HeroFights.last_tide(s):
		fall(s)


static func _auto(s: Dictionary, dt: float) -> void:
	if not s.autoplay: return
	s.autoT += dt
	if s.autoT < Num.N.autoplayEvery / s.eff.autoRate: return
	s.autoT = 0.0
	Bot.auto_play(s)


## Older saves may owe the spoils of a skip, one after another.
static func _owed_spoils(s: Dictionary) -> void:
	if not s.sp.owed or not s.sp.picks.is_empty(): return
	var won: Array = s.sp.owed.pop_front()
	var p = Spoils.offer_spoils(s, won[0], won[1])
	if p != null: p.early = true


## A boss or an elite has fallen: its spoils open at once.
static func _open_won(s: Dictionary) -> void:
	if not s.sp.won: return
	for won in s.sp.won: Spoils.offer_spoils(s, won[0], won[1], won[2])
	s.sp.won = []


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
			for k in s.eff.bossEnter: Hurt.apply(s, e, k, s.eff.bossEnter[k], -20.0)
		Lasting.walk_in(s, e)


static func _hero_acts(s: Dictionary, dt: float) -> void:
	Hurt.source(s, "hero")
	if s.hero.on:
		var from: int = s.fx.size()
		Heroes.tick(s, dt)
		Hurt.lands(s, from)
	Hurt.source(s, "fort")


## Who has no health left falls, and leaves the road.
static func _bury(s: Dictionary) -> void:
	for e in s.enemies:
		if not e.dead and not e.hp > 0.0: Hurt.kill(s, e)  # a health that is not a number falls too
	for i in s.slots.size():
		if s.slots[i] != null and s.slots[i].hp <= 0.0: Board.fall_pad(s, i)
	s.enemies = s.enemies.filter(func(e): return not e.dead)


## The fall, the one owner of "this siege is over": the fortress breaks, the siege's last Sparks are paid and the "fall" event
## goes out, once. Rewind and the playtest's Fall end a siege here too, so they pay the same.
static func fall(s: Dictionary) -> void:
	if s.over:
		return
	s.fort.hp = 0.0
	s.over = true
	if Lane.fought(s) > 0.0: s.embers += Num.N.ember0 * J.pw(Num.N.emberGrowth, s.danger - 1.0) * Num.N.siegeEndEmbers
	s.fx.append({ "e": "fall" })
