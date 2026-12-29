class_name Coming
## Everything of a siege that is going to happen by itself, and when: after some seconds, or as soon as something else
## happens. Reads the clocks where the rules keep them and changes nothing.
##
## One entry: "id" (the same as long as it is the same effect), "kind" (one of the two below), "of" (the "card", "relic", "skill", "hero" or
## "boss" that does it), "gives" (what comes, in two or three words), "left" and "every" (seconds), "pads" (where it stands).
## Some have more: "foe" an enemy does it, "ends" it runs out then, "good" it brings cards, mana or Affinity, "once" it does not come
## again, "still" its clock waits, and for what (STILL), "used" it is ready again with the next round, "sign" the icon of what sets it
## off, "count" how many more of those it takes, "many" how many of the same it stands for.

const SECONDS := "seconds"
const WHEN := "when"

## Clocks up to this many seconds are at their building on the map (ring) and not in the list.
const FAST := 5.0

## What a clock that stands still waits for.
const STILL := { "road": "Waits for enemies on the road", "aff": "Waits for Affinity", "hit": "Waits until enemies attack this turret",
	"ice": "Waits until the ice is gone", "hero": "Waits for your hero", "due": "Any moment now" }

## What a boss does every so many seconds: the name of its clock is "skillT", or "skill2" for a second one.
const BOSS := {
	"Sirocco": [["skillT", 12.0, "Dashes", "Dashes ahead."]],
	"Sirocco's Pack": [["skillT", 12.0, "Dashes", "Dashes ahead."]],
	"The Tattered Man": [["skillT", 20.0, "Crows", "The crows take 3 Growth from your most-grown turret."]],
	"Coulter the Ploughman": [["skill2", 15.0, "Burrows", "Goes under the path for 4s, out of reach."]],
	"The Hayward": [["skillT", 20.0, "Hedge", "A hedge blocks the path and takes your turrets' shots."],
		["skill2", 15.0, "Burrows", "Goes under the path for 4s, out of reach."]],
	"Solmara": [["skillT", 20.0, "Heat Wave", "Your strongest turret goes back to your hand."]],
	"Vitrex": [["skillT", 20.0, "Shield up", "The Mirror Shield blocks one spell."]],
	"The Cage": [["skillT", Coldharrow.LIFT, "Miners", "The Cage stops and lets 2 miners off."]],
	"The Drift": [["skillT", Coldharrow.BURY, "Snow", "Buries the nearest turret in snow. That turret fires half as fast for 8s."]],
	"The Pitreeve": [["skillT", Coldharrow.BELL, "Miners", "The bell calls 3 miners up out of the road, and 5 once The Pitreeve is below half health."]] }

## What sets off a card that is cast from your hand by itself (Spells.reflex), as an icon.
const REFLEX := { "walls": "health", "heat": "burn", "fall": "turret", "big": "boss" }

## Words of buildings and equips that wait for something, the icon of what it is, and what then comes.
const WAITS := { "powder": ["chill", "Blast"], "gate": ["damage", "+1 Affinity"], "seedVault": ["turret", "Seed"],
	"store": ["mana", "Affinity pays"], "bank": ["turret", "+5 Affinity"], "graft": ["turret", "Growth moves"], "fallPatch": ["turret", "Thorns"],
	"ring": ["spell", "Attacks"] }

## Powers of heroes that wait: rank, the icon of what sets it off, the field of s.hero that says it has happened. "wave": the field holds
## the round in which it did, and it is ready again with the next one. "count": it is every so many of what the field counts.
const HERO := {
	"tallow": [[5, "health", "tide"]], "brask": [[5, "boss", "core"]], "garrow": [[5, "boss", "fuse"]], "nye": [[5, "boss", "old"]],
	"vesper": [[1, "spell", "reso", "wave"], [4, "spell", "told", "count", 5.0], [5, "boss", "ninth"]], "odile": [[5, "boss", "last"]],
	"marl": [[4, "turret", "stoneW", "wave"], [5, "turret", "last"]], "dace": [[3, "cards", "coatW", "wave"], [5, "boss", "last"]],
	"linnet": [[5, "boss", "last"]], "wren": [[5, "boss", "last"]], "edda": [[3, "call-wave", "early", "count", 2.0], [5, "boss", "last"]],
	"halla": [[5, "boss", "last"]], "pell": [[5, "boss", ""]] }


## All that is coming, in no order.
static func list(s: Dictionary) -> Array:
	if s.over: return []
	var out: Array = []
	_bosses(s, out)
	_buildings(s, out)
	_hero(s, out)
	_spells(s, out)
	_relics(s, out)
	return out


static func _add(out: Array, id: String, kind: String, of: Dictionary, gives: String, left: float, every: float, more := {}) -> void:
	var e := { "id": id, "kind": kind, "of": of, "gives": gives, "left": maxf(0.0, left), "every": maxf(every, 0.01), "pads": [], "many": 1 }
	e.merge(more, true)
	out.append(e)


## Something that comes with the rounds, the `left`-th from now.
static func _round(s: Dictionary, out: Array, id: String, of: Dictionary, gives: String, left: float, every: float, more := {}) -> void:
	_add(out, id, SECONDS, of, gives, Flow.secs_to(s, maxf(1.0, s.wave) + left), Flow.secs(every), more)


## Something that waits for something else. Two of the same share one entry.
static func _wait(out: Array, id: String, of: Dictionary, gives: String, sign_: String, more := {}) -> void:
	for e in out:
		if e.id != id: continue
		e.many += 1
		e.pads.append_array(more.get("pads", []))
		return
	_add(out, id, WHEN, of, gives, 0.0, 1.0, J.mix([{ "sign": sign_ }, more]))


## How much of an entry's wait is over, from 0 to 1.
static func part(e: Dictionary) -> float:
	return 1.0 if e.kind == WHEN else clampf(1.0 - e.left / e.every, 0.0, 1.0)


# ---------------- bosses ----------------
static func _bosses(s: Dictionary, out: Array) -> void:
	for e in s.enemies:
		if e.dead or not e.get("boss"): continue
		if e.get("down") != null: _add(out, "back:%s" % J.s(e.id), SECONDS, { "boss": e, "say": "Is pulled back up, unless all three are down." }, "Back up",
			e.down + Coldharrow.PULLED - s.t, Coldharrow.PULLED, { "foe": true })
		if e.spawnAt > s.t: continue
		if Bosses.turns(e.boss): _turn(s, out, e)
		for x in BOSS.get(e.boss, []):
			if x[0] == "skill2" and e.boss == "The Hayward" and e.hp <= e.max * 0.66: continue
			var left: float = e.get(x[0], e.spawnAt + (6.0 if x[0] == "skill2" else 12.0)) - s.t
			var more := { "foe": true, "still": "ice" if Frost.frozen(s, e) else "due" if left <= 0.0 else "" }
			var id := "%s:%s:%s" % [e.boss, x[0], J.s(e.id)]
			var of := { "boss": e, "say": x[3] }
			if e.boss == "Vitrex" and left <= 0.0: _wait(out, id, of, x[2], "spell", { "foe": true })
			else: _add(out, id, SECONDS, of, x[2], left, x[1], more)


## A boss that takes turns: its next one, or the wind-up it is in.
static func _turn(s: Dictionary, out: Array, e: Dictionary) -> void:
	var does := Bosses.power(e)
	var winds: bool = e.has("wind")
	var left: float = (e.windTo if winds else e.get("skillT", 0.0)) - s.t
	if e.has("loot"): return  # a thief takes one card
	_add(out, "%s:turn:%s" % [e.boss, J.s(e.id)], SECONDS, { "boss": e, "say": does.say }, does.word, left,
		does.wind if winds else Num.N.turnS / Bosses.act(e), { "foe": true, "still": "ice" if Frost.frozen(s, e) else "due" if left <= 0.0 else "" })


# ---------------- buildings ----------------
static func _buildings(s: Dictionary, out: Array) -> void:
	var road := not Lane.live(s).is_empty()
	for p in Lane.turrets(s):
		var t: Dictionary = p[0]
		_clocks(s, out, t, p[1], road)
		_waves(s, out, t, p[1], floorf(s.wave - t.get("builtW", 0.0)), t.equips)
		_waiting(s, out, t, p[1], t.equips)
		_valves(s, out, t.equips, p[1], road)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") == null: continue
		var sow: Dictionary = Fx.of(s, t.card.name).get("sow", {})
		_add(out, "sow:%s" % J.s(t.uid), SECONDS, { "card": t.card.name }, sow.get("into", ""), Flow.secs_to(s, t.sowAt - Fx.last_sum(s, "seedSooner")),
			Flow.secs(maxf(1.0, sow.get("n", 1.0))), { "pads": [i], "once": true })
	for p in Lane.forts(s):
		var f: Dictionary = p[0]
		if Fx.trap_on(f):
			_monument(s, out, f, p[1])
			_waves(s, out, f, p[1], floorf(s.wave - f.get("armAt", s.wave)), f.get("gear", []))
			_waiting(s, out, f, p[1], f.get("gear", []))
			_valves(s, out, f.get("gear", []), p[1], road)
		else: _add(out, "trap:%s" % J.s(f.uid), SECONDS, { "card": f.card.name }, "Active", Board.secs_to_go(s, f),
			Flow.secs(maxf(1.0, Board.arm_of(s, f.card.name))),
			{ "pads": [p[1]], "once": true })


## Turrets that work by the clock (Frost.tick).
static func _clocks(s: Dictionary, out: Array, t: Dictionary, pad: int, road: bool) -> void:
	var fx := Fx.of(s, t.card.name)
	var clock: float = t.get("clock", 0.0)
	var id := "clock:%s" % J.s(t.uid)
	var of := { "card": t.card.name }
	if fx.get("winch"): _add(out, id, SECONDS, of, "Pull", fx.winch.every - clock, fx.winch.every,
		{ "pads": [pad], "still": _stands(s, road, clock >= fx.winch.every, fx.winch.n) })
	if fx.get("tide"): _add(out, id, SECONDS, of, "Pull", fx.tide - clock, fx.tide, { "pads": [pad], "still": "" if road else "road" })
	if fx.get("donkey"): _add(out, id, SECONDS, of, "+%s Affinity" % J.s(fx.get("donkeyN", 1.0)), fx.donkey - clock, fx.donkey,
		{ "pads": [pad], "still": "" if road else "road", "good": true })
	if fx.get("hitGrow"):
		var hit: bool = s.enemies.any(func(e): return not e.dead and e.get("tgt") != null and float(e.tgt) == float(pad))
		_add(out, id, SECONDS, of, "Growth", fx.hitGrow - t.get("hitT", 0.0), fx.hitGrow, { "pads": [pad], "still": "" if hit else "hit" })


## Why a clock that spends Affinity stands still.
static func _stands(s: Dictionary, road: bool, due: bool, n: float) -> String:
	return "road" if not road else "aff" if due and not _pays(s, n) else ""


static func _pays(s: Dictionary, n: float) -> bool:
	return not s.hold and s.aff >= n


static func _valves(s: Dictionary, out: Array, equips: Array, pad: int, road: bool) -> void:
	for q in equips:
		var fx := Fx.of(s, q.name)
		if not fx.get("valve"): continue
		var clock: float = q.get("clock", 0.0)
		_add(out, "valve:%s" % J.s(q.uid), SECONDS, { "card": q.name }, "Faster", fx.valveEvery - clock, fx.valveEvery,
			{ "pads": [pad], "still": _stands(s, road, clock >= fx.valveEvery, 1.0) })


## Monuments that work by the clock (Traps.run).
static func _monument(s: Dictionary, out: Array, f: Dictionary, pad: int) -> void:
	var beat := _beat(s, f)
	if beat.is_empty() or beat.every <= FAST: return
	var fx := Fx.of(s, f.card.name)
	var gives := "Next card −1"
	if fx.get("signalPyre"): gives = "Stoke 1.5×"
	elif fx.get("shaft"): gives = "Falls"
	elif fx.get("moonEvery"): gives = "Water Surge"
	elif fx.get("hearth"): gives = "+%s mana" % J.s(fx.get("hearthMana", 1.0))
	_add(out, "clock:%s" % J.s(f.uid), SECONDS, { "card": f.card.name }, gives, beat.left, beat.every, { "pads": [pad], "good": true })


## The clock of a Monument in real seconds: a stronger one is faster. Empty without a clock.
static func _beat(s: Dictionary, f: Dictionary) -> Dictionary:
	var fx := Fx.of(s, f.card.name)
	var fast := Fx.f_mult(s, f)
	if fx.get("manaWell"): return { "left": fx.get("wellEvery", 20.0) / fast - f.t, "every": fx.get("wellEvery", 20.0) / fast }
	if fx.get("signalPyre") or fx.get("hearth"):
		return { "left": (fx.get("every", 20.0) - f.t) / fast, "every": fx.get("every", 20.0) / fast }
	if fx.get("shaft"): return { "left": (fx.shaftEvery - f.t) / fast, "every": fx.shaftEvery / fast }
	if fx.get("moonEvery"): return { "left": (fx.moonEvery - f.t) / fast, "every": fx.moonEvery / fast }
	return {}


## The fast clock of the building on a pad, for the ring beside its sign: how full, from 0 to 1. -1 without one. A Burst Trap that is full waits for
## enemies.
static func ring(s: Dictionary, pad: int) -> float:
	var t = s.slots[pad]
	if t != null:
		if t.get("sowAt") != null: return -1.0
		var fx := Fx.of(s, t.card.name)
		var every: float = fx.get("bellEvery", 4.0) if fx.get("bell") else fx.pulse.every if fx.get("pulse") != null else 0.0
		if every <= 0.0: return -1.0
		if fx.get("pulse") != null and floorf((s.t - t.builtAt) / every) > t.get("pulses", 0.0): return 1.0  # goes with the next shot
		return fposmod(s.t - t.builtAt, every) / every
	var f = s.back[pad]
	if not Fx.trap_on(f): return -1.0
	var own := Fx.of(s, f.card.name)
	if Cards.bursts(own):
		if f.get("armed"): return 1.0
		return clampf(f.t / own.get("burstEvery", Num.N.trapEvery), 0.0, 0.99 if own.get("caldera") else 1.0)
	var beat := _beat(s, f)
	return clampf(1.0 - beat.left / beat.every, 0.0, 1.0) if beat and beat.every <= FAST else -1.0


## What a building brings with a round (Waves.on_each_wave, Waves.earth_wave). `age`: the rounds it has been at work.
static func _waves(s: Dictionary, out: Array, on: Dictionary, pad: int, age: float, equips: Array) -> void:
	var fx := Fx.of(s, on.card.name)
	var of := { "card": on.card.name }
	var each := _each_wave(s, fx, on)
	if each: _round(s, out, "wave:%s" % J.s(on.uid), of, ", ".join(each), 1.0, 1.0,
		{ "pads": [pad], "good": ["evoMana", "evoAff", "evoDraw", "tithe", "firstFree"].any(func(k): return fx.get(k)) })
	if fx.get("drawEvery"): _round(s, out, "draw:%s" % J.s(on.uid), of, "Draw 1", fx.drawEvery - fmod(age, fx.drawEvery), fx.drawEvery,
		{ "pads": [pad], "good": true })
	for q in equips:
		if not Fx.of(s, q.name).get("growEvery3"): continue
		_round(s, out, "grow:%s" % J.s(q.uid), { "card": q.name }, "Growth", 3.0 - fmod(age, 3.0), 3.0, { "pads": [pad] })


static func _each_wave(s: Dictionary, fx: Dictionary, on: Dictionary) -> Array:
	var out := []
	if fx.get("evoMana"): out.append("+%s mana" % J.s(fx.evoMana))
	if fx.get("evoAff"): out.append("+%s Affinity" % J.s(fx.evoAff))
	if fx.get("evoDraw"): out.append("Draw %s" % J.s(fx.evoDraw))
	if fx.get("tithe"): out.append("+%s Affinity" % J.s(J.rnd(fx.tithe * Waves.growing(s) * Fx.lvl_mult(s, on.lvl))))
	if fx.get("firstFree"): out.append("First card 0")
	if fx.get("sunAltar"): out.append("Stoke %s×" % J.s(Piles.stoke_x(s)))
	if fx.get("quarry") or fx.get("bastion"): out.append("Shield")
	if fx.get("moatUndertow"): out.append("Pull")
	if fx.get("oak") or fx.get("evoGrow"): out.append("Growth")
	if fx.get("repairPerGrow"): out.append("Heals")
	return out


## What waits for something else, on a building or on what it wears.
static func _waiting(s: Dictionary, out: Array, on: Dictionary, pad: int, equips: Array) -> void:
	for c in [on.card] + equips:
		var fx := Fx.of(s, c.name)
		for k in WAITS:
			if not fx.get(k): continue
			var more := { "pads": [pad] }
			if k == "gate" and on.get("gateW") == s.wave and on.get("gateN", 0.0) >= fx.gate: more.used = true
			_wait(out, "wait:" + c.name + (":used" if more.has("used") else ""), { "card": c.name }, WAITS[k][1], WAITS[k][0], more)


# ---------------- the hero ----------------
static func _hero(s: Dictionary, out: Array) -> void:
	var h: Dictionary = s.hero
	if not h.on: return
	var road := not Lane.live(s).is_empty()
	var how := Heroes.healing(s)
	var of := { "hero": 0 }
	var back := { "good": true, "once": true }
	if how:
		_add(out, "hero", SECONDS, of, "Back", how.secs, how.secs / maxf(0.01, 1.0 - how.part), back)
	elif h.get("fell"): _add(out, "hero", SECONDS, of, "Gets up", h.homeUntil - s.t, maxf(h.homeUntil - s.t, HeroFights.UP_AGAIN), back)
	var here := Heroes.here(s)
	var still := { "still": "hero" if not here else "" if road else "road" }
	match s.heroId:
		"halla": _add(out, "freeze", SECONDS, of, "Freeze", h.get("cutAt", 0.0) - s.t, Coldharrow.CUT, still)
		"brask": if Heroes.has(s, "brask", 2): _add(out, "rain", SECONDS, { "hero": 2 }, "Glass Rain", 15.0 - h.get("rain", 0.0), 15.0,
			still)
		"nye": if Heroes.has(s, "nye", 3) and h.get("hedge") and here: _round(s, out, "soil", { "hero": 3 }, "Growth", 3.0 - fmod(h.hedge.grow, 3.0), 3.0)
	for x in HERO.get(s.heroId, []):
		if not Heroes.has(s, s.heroId, x[0]): continue
		var how_: String = x[3] if x.size() > 3 else ""
		var was = h.get(x[2])
		if not how_ and J.t(was): continue  # once a castle
		var more := {}
		if how_ == "count": more.count = x[4] - fmod(J.nn(was, 0.0), x[4])
		elif how_ == "wave" and was == s.wave: more.used = true
		_wait(out, "hero:%d" % x[0], { "hero": x[0] }, "", x[1], more)
	for x in [["midnight", 5], ["keyed", 1], ["roll", 5]]:
		if h.get(x[0], -1.0) > s.t: _add(out, x[0], SECONDS, { "hero": x[1] }, "", h[x[0]] - s.t, h[x[0]] - s.t, { "ends": true })
	if h.get("hedge") and h.hedge.get("oak", -1.0) > s.t: _add(out, "oak", SECONDS, { "hero": 5 }, "", h.hedge.oak - s.t, 10.0, { "ends": true })


# ---------------- spells ----------------
static func _spells(s: Dictionary, out: Array) -> void:
	for l in s.lasting:
		_add(out, "lasts:" + l.name, SECONDS, { "card": l.name }, "", Flow.secs_to(s, l.until), Flow.secs(maxf(1.0, l.until - l.from)), { "ends": true })
	for f in s.fires:
		_add(out, "burns:%s" % J.s(f.uid), SECONDS, { "card": f.get("name", "Burn Line") }, "", Flow.secs_to(s, f.until), Flow.secs(1.0), { "ends": true })
	if s.ownHedge != null: _add(out, "hedge", SECONDS, { "card": "Hedge Laying" }, "", Flow.secs_to(s, s.ownHedge.until), Flow.secs(1.0), { "ends": true })
	if s.gauge != null: _add(out, "gauge", SECONDS, { "card": "Pressure Gauge" }, "", Flow.secs_to(s, s.gauge.until), Flow.secs(1.0), { "ends": true })
	for r in s.rains: _add(out, "rain:" + r.name, SECONDS, { "card": r.name }, "", r.until - s.t, r.until - s.t, { "ends": true })
	if s.hornUntil > s.t:
		var blown: Array = s.recent.filter(func(n): return Fx.of(s, n).get("horn"))
		_add(out, "horn", SECONDS, { "card": blown[-1] if blown else "War Horn" }, "", s.hornUntil - s.t, s.hornUntil - s.t, { "ends": true })
	if s.sp.rallyUntil > s.t: _add(out, "rally", SECONDS, { "flask": "wine" }, "", s.sp.rallyUntil - s.t, 15.0, { "ends": true })
	for i in s.later.size(): _add(out, "echo:%s:%s" % [s.later[i].name, J.s(s.later[i].t)], SECONDS, { "card": s.later[i].name }, "Lands again",
		s.later[i].t - s.t, 5.0, { "once": true })
	if s.echoNext: _wait(out, "echoes", { "card": "Long Echo" }, "Lands again", "spell")
	if s.fallow:
		var draw := "Draw %s" % J.s(s.fallow)
		_add(out, "fallow", SECONDS, { "card": "Fallow Field" }, draw, Flow.secs_to(s, s.fallowAt), Flow.secs(1.0), { "good": true, "once": true })
	if s.fuel: _wait(out, "fuel", { "card": "Fuel the Pyre" }, "+%s mana" % J.s(Fx.of(s, "Fuel the Pyre").get("fuelMana", 1.0)), "cards")
	for m in s.matches: _wait(out, "match:" + m.name, { "card": m.name }, "Blast", "range")
	for c in s.hand:
		var on = Fx.of(s, c.name).get("reflex")
		if on == null: continue
		var used: bool = s.onceW.get("reflex:" + c.name) == s.wave
		_wait(out, "hand:" + c.name, { "card": c.name }, "", REFLEX[on], { "used": true } if used else {})
	if not s.risen:
		var rite = J.find(s.deck + s.discard, func(c): return Fx.of(s, c.name).get("phoenix"))
		if rite != null: _wait(out, "rite", { "card": rite.name }, "", "health")


# ---------------- relics and skills ----------------
static func _relics(s: Dictionary, out: Array) -> void:
	if s.eff.drawEvery: _round(s, out, "bellrope", { "relic": "bellrope" }, "Draw 1", s.eff.drawEvery - fmod(s.sp.calls, s.eff.drawEvery), s.eff.drawEvery,
		{ "good": true })
	if s.eff.freeEvery: _round(s, out, "sunken", { "relic": "sunken" }, "Hand costs 0", s.eff.freeEvery - fmod(s.wave, s.eff.freeEvery), s.eff.freeEvery,
		{ "good": true })
	if s.eff.randFree: _round(s, out, "dice", { "relic": "dice" }, "A card costs 0", 1.0, 1.0, { "good": true })
	for x in [[s.eff.echoHalf, "relic", "conch", "spell", s.sp.echoWave], [s.sk.get("Spell Echo"), "skill", "Spell Echo", "spell", s.echoWave],
			[s.eff.firstTowerDisc, "relic", "lantern", "turret", s.sp.towerWave], [s.sk.get("Salvager"), "skill", "Salvager", "cards", s.salvWave]]:
		if x[0]: _wait(out, x[2], { x[1]: x[2] }, "", x[3], { "used": true } if x[4] == s.wave else {})
	for x in [["fogfin", s.eff.astrayEvery, "Lost"], ["fluke", s.eff.chainEvery, "Chained"], ["maw", s.eff.gulpEvery, "Swallows"]]:
		if not x[1]: continue
		var left: float = s.trophyAt.get(x[0], s.t + x[1]) - s.t
		if x[0] == "maw" and left <= 0.0: _wait(out, "maw", { "relic": "maw" }, x[2], "health")
		else: _add(out, x[0], SECONDS, { "relic": x[0] }, x[2], left, x[1], { "still": "road" if left <= 0.0 else "" })
	if s.eff.surgePull: _wait(out, "wreckcrown", { "relic": "wreckcrown" }, "Pull", "call-wave")
	if s.eff.earlyMana: _wait(out, "drum", { "relic": "drum" }, "+%s mana" % J.s(s.eff.earlyMana), "call-wave")
