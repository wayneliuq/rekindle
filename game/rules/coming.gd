class_name Coming
## Everything of a siege that is going to happen by itself, and when: after some seconds, or as soon as something else
## happens. Reads the clocks where the rules keep them and changes nothing.
##
## One entry: "id" (the same as long as it is the same effect), "kind" (one of the two below), "of" (the "card", "relic", "skill", "hero" or
## "boss" that does it), "gives" (what comes, in two or three words), "left" and "every" (seconds), "pads" (where it stands).
## Some have more: "foe" an enemy does it, "ends" it runs out then, "good" it brings cards, mana or Affinity, "once" it does not come
## again, "still" its clock waits, and for what (STILL), "used" it is ready again with the next round, "sign" the icon of what sets it
## off, "seen" the hand or the crystals show it already, so it has no tile of its own,
## "count" how many more of those it takes, "many" how many of the same it stands for.

const SECONDS := "seconds"
const WHEN := "when"

## Clocks up to this many seconds are at their building on the map (ring) and not in the list.
const FAST := 5.0

## The mana of so many seconds shows in the crystals.
const SOON := 10.0

## What a clock that stands still waits for.
const STILL := { "road": "Waits for enemies on the road", "aff": "Waits for Affinity", "hit": "Waits until enemies attack this turret",
	"ice": "Waits until the ice is gone", "hero": "Waits for your hero", "due": "Any moment now" }

## What a trophy that is ready waits for, as an icon.
const READY := { "maw": "health", "cagekey": "hero", "shiftrope": "turret" }

## What sets off a card that is cast from your hand by itself (Spells.reflex), as an icon.
const REFLEX := { "walls": "health", "heat": "burn", "fall": "turret", "big": "boss" }

## Words of buildings and equips that wait for something, the icon of what it is, and what then comes.
const WAITS := { "powder": ["chill", "Blast"], "seedVault": ["turret", "Echo"],
	"store": ["mana", "Affinity pays"], "graft": ["turret", "Growth moves"], "ring": ["spell", "Attacks"] }

## Powers of heroes that wait: rank, the icon of what sets it off, the field of s.hero that says it has happened. "wave": the field holds
## the round in which it did, and it is ready again with the next one. "count": it is every so many of what the field counts.
const HERO := {
	"tallow": [[5, "health", "tide"]], "brask": [[5, "boss", "core"]], "garrow": [[5, "boss", "fuse"]], "nye": [[5, "boss", "old"]],
	"vesper": [[4, "spell", "told", "count", 5.0], [5, "boss", "ninth"]], "odile": [[5, "boss", "last"]],
	"marl": [[4, "turret", "stoneW", "wave"], [5, "turret", "last"]], "dace": [[3, "cards", "coatW", "wave"], [5, "boss", "last"]],
	"linnet": [[5, "boss", "last"]], "wren": [[5, "boss", "last"]], "edda": [[3, "call-wave", "early", "count", 2.0], [5, "boss", "last"]],
	"halla": [[5, "boss", "last"]], "pell": [[5, "boss", ""]] }


## All that is coming, in no order.
static func list(s: Dictionary) -> Array:
	if s.over: return []
	var out: Array = []
	_bosses(s, out)
	_buildings(s, out)
	if s.get("deals"): for d in Deals.made(s): _deal(s, out, d[0], d[1], d[2])
	_hero(s, out)
	_spells(s, out)
	_relics(s, out)
	if Runes.in_debt(s): _add(out, "rune:debt", SECONDS, { "card": s.debtOf }, "Mana comes again", s.debtTo - s.t, Runes.DEBT * 3.0)
	return out


## The mana that comes by itself soon, soonest first, what comes in the same second together: "n" and "left". A payday is told from afar.
static func mana(s: Dictionary) -> Array:
	var out := []
	for x in Flow.mana_ahead(s, SOON):
		if out and ceilf(out[-1].left) == ceilf(x.left): out[-1].n += x.n
		else: out.append({ "n": x.n, "left": x.left })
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
		if e.get("down") != null: _add(out, "back:%s" % J.s(e.id), SECONDS, { "boss": e, "say": "This miner is pulled back up with 40% of his health, "
			+ "unless all three are down." }, "Back up",
			e.down + Coldharrow.PULLED - s.t, Coldharrow.PULLED, { "foe": true })
		if e.spawnAt > s.t: continue
		if Bosses.turns(e.boss): _turn(s, out, e)

## A boss that takes turns: its next one, or the wind-up it is in.
static func _turn(s: Dictionary, out: Array, e: Dictionary) -> void:
	var does := Bosses.power(e)
	var winds: bool = e.has("wind")
	var left: float = (e.windTo if winds else e.get("skillT", 0.0)) - s.t
	if e.has("loot") or e.get("cracks", 0.0) >= Vulkrave.CRACKS or e.y > Num.N.lane: return  # a thief takes one card, a broken mirror stays
	# broken, and above the turrets' part a boss only walks
	_add(out, "%s:turn:%s" % [e.boss, J.s(e.id)], SECONDS, { "boss": e, "say": does.say }, does.word, left,
		does.wind if winds else Num.N.turnS / Bosses.act(e), { "foe": true, "still": "ice" if Frost.frozen(s, e) else "due" if left <= 0.0 else "" })


# ---------------- buildings ----------------
static func _buildings(s: Dictionary, out: Array) -> void:
	var road := not Lane.live(s).is_empty()
	for p in Lane.turrets(s):
		var t: Dictionary = p[0]
		_clocks(s, out, t, p[1], road)
		_waves(s, out, t, p[1], floorf(s.wave - t.get("builtW", 0.0)))
		_waiting(s, out, t, p[1], t.equips)
		_worn(s, out, t.equips, p[1])
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") == null: continue
		var sow: Dictionary = Fx.of(s, t.card.name).get("sow", {})
		_add(out, "sow:%s" % J.s(t.uid), SECONDS, { "card": t.card.name }, sow.get("into", ""), Flow.secs_to(s, t.sowAt),
			Flow.secs(maxf(1.0, sow.get("n", 1.0))), { "pads": [i], "once": true })
	for seed_ in s.sown:
		_add(out, "sown:%s:%s" % [seed_.name, J.s(seed_.at)], SECONDS, { "card": seed_.name }, "Echo", Flow.secs_to(s, seed_.at),
			Flow.secs(seed_.at - seed_.from), { "once": true })
	for p in Lane.forts(s):
		var f: Dictionary = p[0]
		if not Fx.trap_on(f): continue
		_monument(s, out, f, p[1])
		_waves(s, out, f, p[1], 0.0)
		_waiting(s, out, f, p[1], f.get("gear", []))
		_worn(s, out, f.get("gear", []), p[1])


## Turrets that work by the clock (Frost.tick).
static func _clocks(s: Dictionary, out: Array, t: Dictionary, pad: int, road: bool) -> void:
	var fx := Fx.of(s, t.card.name)
	var clock: float = t.get("clock", 0.0)
	var id := "clock:%s" % J.s(t.uid)
	var of := { "card": t.card.name }
	if fx.get("winch"): _add(out, id, SECONDS, of, "Pull", fx.winch.every - clock, fx.winch.every,
		{ "pads": [pad], "still": _stands(s, road, clock >= fx.winch.every, fx.winch.n) })
	if fx.get("tide"): _add(out, id, SECONDS, of, "Pull", fx.tide - clock, fx.tide, { "pads": [pad], "still": "" if road else "road" })
	if fx.get("drawS"): _add(out, id, SECONDS, of, "Draw 1", fx.drawS - t.get("drawT", 0.0), fx.drawS, { "pads": [pad], "good": true })
	if fx.get("pulse") != null and fx.pulse.every > FAST:
		var age: float = s.t - t.builtAt
		var due: bool = floorf(age / fx.pulse.every) > t.get("pulses", 0.0)
		_add(out, id, SECONDS, of, "%s× damage" % J.s(fx.pulse.get("x", 1.0)), 0.0 if due else fx.pulse.every - fposmod(age, fx.pulse.every), fx.pulse.every,
			{ "pads": [pad], "still": "road" if due else "" })
	if fx.get("hitGrow"):
		var hit: bool = s.enemies.any(func(e): return not e.dead and e.get("tgt") != null and float(e.tgt) == float(pad))
		_add(out, id, SECONDS, of, "Growth", fx.hitGrow - t.get("hitT", 0.0), fx.hitGrow, { "pads": [pad], "still": "" if hit else "hit" })


## Why a clock that spends Affinity stands still.
static func _stands(s: Dictionary, road: bool, due: bool, n: float) -> String:
	return "road" if not road else "aff" if due and not _pays(s, n) else ""


static func _pays(s: Dictionary, n: float) -> bool:
	return not s.hold and s.aff >= n


## Equips that work by the clock.
static func _worn(s: Dictionary, out: Array, equips: Array, pad: int) -> void:
	for q in equips:
		var fx := Fx.of(s, q.name)
		var id := "worn:%s" % J.s(q.uid)
		var of := { "card": q.name }
		if Runes.has(q, "Telum"): _add(out, id, SECONDS, of, "Cast", q.get("castAt", 0.0) - s.t, RuneActs.DART, { "pads": [pad],
			"still": "" if q.get("castAt", 0.0) > s.t else "road" })
		if fx.get("jumpS"): _add(out, id, SECONDS, of, "Jumps", fx.jumpS - (s.t - q.get("wornAt", s.t)), fx.jumpS, { "pads": [pad] })
		if fx.get("volleyS"): _add(out, id, SECONDS, of, "All fire", fx.volleyS - fposmod(s.t, fx.volleyS), fx.volleyS, { "pads": [pad] })
		if fx.get("windS"):
			var winds: float = fx.windS - (s.t - s.roundAt)
			if winds > 0.0: _add(out, id, SECONDS, of, "", winds, fx.windS, { "pads": [pad], "ends": true })
			else: _round(s, out, id, of, "Fires %s× as fast" % J.s(fx.windX), 1.0, 1.0, { "pads": [pad] })
		if fx.get("valve"):
			var fast: float = fx.valveS - (s.t - s.spentAt)
			if fast > 0.0: _add(out, id, SECONDS, of, "", fast, fx.valveS, { "pads": [pad], "ends": true })
			else: _wait(out, "wait:" + q.name, of, "Fires %s× as fast" % J.s(1.0 + fx.valve), "soak", { "pads": [pad] })
		if fx.get("standS"):
			var left: float = q.get("standAt", 0.0) - s.t
			if left > 0.0: _add(out, id, SECONDS, of, "Ready", left, fx.standS, { "pads": [pad] })
			else: _wait(out, "wait:" + q.name, of, "Full health", "turret", { "pads": [pad] })


## What the bargain of a building does every 20 seconds (DealActs.round_), and what then comes.
const DEAL_ROUND := { "dealEats": "Eats a card", "dealGate": "Dearest card −3", "dealGreed": "Burns a card", "dealMelts": "Melts an equip",
	"dealThrows": "Throws a card", "dealAudit": "Levels", "dealReaps": "Thorns torn out", "dealQuake": "10 shots" }

## Those with a clock of their own: the word, the field in it with the seconds (or "" when the word is the seconds), and what comes.
const DEAL_CLOCK := [["dealDrinks", "", "Drinks your ◆"], ["dealHunger", "every", "Eats a turret"], ["dealDay", "every", "Burn for all"],
	["dealMoot", "every", "Draw 2"], ["dealDen", "every", "The beast"]]


## The bargains of level 15 that work by the clock.
static func _deal(s: Dictionary, out: Array, on: Dictionary, pad: int, fx: Dictionary) -> void:
	var id := "deal:%s" % J.s(on.uid)
	var of := { "card": on.card.name }
	var at := { "pads": [pad] }
	for k in DEAL_ROUND: if fx.get(k): _round(s, out, id, of, DEAL_ROUND[k], 1.0, 1.0, at)
	for x in DEAL_CLOCK:
		if not fx.get(x[0]): continue
		var every: float = fx[x[0]][x[1]] if x[1] else fx[x[0]]
		_add(out, id, SECONDS, of, x[2], every - on.get("dealC", 0.0), every, at)
	if fx.has("dealClose"):
		if Deals.rests(s, on): _add(out, id, SECONDS, of, "Back", on.restTo - s.t, fx.dealClose.rest, at)
		elif fx.dealClose.every: _add(out, id, SECONDS, of, "Closes", fx.dealClose.every - on.get("sea", 0.0), fx.dealClose.every,
			at.merged({ "still": "" if on.get("sea", 0.0) < fx.dealClose.every else "road" }))
	if fx.has("dealShuts"):
		var every: float = fx.dealShuts.every
		_add(out, id, SECONDS, of, "Closes", every - fposmod(s.t - on.get("dealT", 0.0), every), every, at)
	if fx.has("dealBeat") and not on.has("equips"):
		var beat: Dictionary = fx.dealBeat
		var into: float = fposmod(s.t - on.get("dealT", 0.0), beat.on + beat.off)
		if into < beat.on: _add(out, id, SECONDS, of, "", beat.on - into, beat.on, at.merged({ "ends": true }))
		else: _add(out, id, SECONDS, of, "Awake", beat.on + beat.off - into, beat.off, at)
	if fx.has("dealHolds"): _wait(out, "wait:" + on.card.name, of, "%d× blast" % (on.get("saved", 0.0) * fx.dealHolds), "spell", at)
	if fx.has("dealReturns"): _wait(out, "wait:" + on.card.name, of, "Comes back", "turret", at)


## Monuments that work by the clock (Traps.run).
static func _monument(s: Dictionary, out: Array, f: Dictionary, pad: int) -> void:
	var beat := _beat(s, f)
	if beat.is_empty() or beat.every <= FAST: return
	var fx := Fx.of(s, f.card.name)
	var gives := "Next card −1"
	if fx.get("shaft"): gives = "Falls"
	elif fx.get("moonEvery"): gives = "Water Surge"
	elif fx.get("tithe"): gives = "+%s Affinity" % J.s(J.rnd(fx.tithe * Fx.growing(s) * Fx.lvl_mult(s, f.lvl) * Runes.solo(s, f.card)))
	_add(out, "clock:%s" % J.s(f.uid), SECONDS, { "card": f.card.name }, gives, beat.left, beat.every, { "pads": [pad], "good": true })


## The clock of a Monument in real seconds: a stronger one is faster. Empty without a clock.
static func _beat(s: Dictionary, f: Dictionary) -> Dictionary:
	var fx := Fx.of(s, f.card.name)
	var fast := Fx.f_mult(s, f)
	if fx.get("manaWell"): return { "left": Traps.well_s(s, f, fx) - f.t, "every": Traps.well_s(s, f, fx) }
	if fx.get("tithe"): return { "left": fx.titheS - f.t, "every": fx.titheS }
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
		if every <= 0.0 or every > FAST: return -1.0
		if fx.get("pulse") != null and floorf((s.t - t.builtAt) / every) > t.get("pulses", 0.0): return 1.0  # goes with the next shot
		return fposmod(s.t - t.builtAt, every) / every
	var f = s.back[pad]
	if not Fx.trap_on(f): return -1.0
	var own := Fx.of(s, f.card.name)
	if Cards.bursts(own):
		if f.get("armed"): return 1.0
		return clampf(f.t / Traps.rearms(f, own), 0.0, 0.99 if own.get("caldera") else 1.0)
	var beat := _beat(s, f)
	return clampf(1.0 - beat.left / beat.every, 0.0, 1.0) if beat and beat.every <= FAST else -1.0


## What a building brings with a round (Waves.on_each_wave, Waves.earth_wave). `age`: the rounds it has been at work.
static func _waves(s: Dictionary, out: Array, on: Dictionary, pad: int, age: float) -> void:
	var fx := Fx.of(s, on.card.name)
	var of := { "card": on.card.name }
	var each := _each_wave(s, fx)
	var every: float = fx.get("evoEvery", 1.0)  # rounds
	if each: _round(s, out, "wave:%s" % J.s(on.uid), of, ", ".join(each), every - fmod(maxf(1.0, s.wave), every), every,
		J.mix([{ "pads": [pad], "good": ["evoMana", "evoAff", "evoDraw", "evoFree", "dearLess"].any(func(k): return fx.get(k)) },
			{ "seen": true } if fx.get("evoMana") and each.size() == 1 else {}]))
	if fx.get("drawEvery"): _round(s, out, "draw:%s" % J.s(on.uid), of, "Draw 1", fx.drawEvery - fmod(age, fx.drawEvery), fx.drawEvery,
		{ "pads": [pad], "good": true })


static func _each_wave(s: Dictionary, fx: Dictionary) -> Array:
	var out := []
	if fx.get("evoMana"): out.append("+%s mana" % J.s(fx.evoMana))
	if fx.get("evoAff"): out.append("+%s Affinity" % J.s(fx.evoAff))
	if fx.get("evoDraw"): out.append("Draw %s" % J.s(fx.evoDraw))
	if fx.get("evoFree"): out.append("Next card 0")
	if fx.get("dearLess"): out.append("Dearest card −%s" % J.s(fx.dearLess))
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
			if not fx.get(k) or fx.has("dealHolds"): continue
			_wait(out, "wait:" + c.name, { "card": c.name }, WAITS[k][1], WAITS[k][0], { "pads": [pad] })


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
		if Fx.of(s, l.name).get("field", {}).get("midIce"): _add(out, "ice:" + l.name, SECONDS, { "card": l.name }, "Freeze", s.midIce - s.t,
			Fx.of(s, l.name).field.midIce, { "still": "" if s.midIce > s.t else "road" })
		if Fx.of(s, l.name).get("field", {}).get("relay"): _wait(out, "relay", { "card": l.name }, "Echo", "spell",
			{ "used": true } if s.firstSpellW == s.wave else {})
		if l.until >= Num.N.forever: continue
		_add(out, "lasts:" + l.name, SECONDS, { "card": l.name }, "", Flow.secs_to(s, l.until), Flow.secs(maxf(1.0, l.until - l.from)), { "ends": true })
	for f in s.fires:
		_add(out, "burns:%s" % J.s(f.uid), SECONDS, { "card": f.get("name", "Burn Line") }, "", Flow.secs_to(s, f.until), Flow.secs(Spells.LINE),
			{ "ends": true })
	for r in s.rains: _add(out, "rain:" + r.name, SECONDS, { "card": r.name }, "", r.until - s.t, r.until - s.t, { "ends": true })
	if s.hornUntil > s.t:
		var blown: Array = s.recent.filter(func(n): return Fx.of(s, n).get("horn"))
		_add(out, "horn", SECONDS, { "card": blown[-1] if blown else "War Horn" }, "", s.hornUntil - s.t, s.hornUntil - s.t, { "ends": true })
	for g in Gifts.names():
		var fx := Fx.of(s, g)
		var left: float = (s.sp.rallyUntil if fx.get("rallyS") else s.sp.safeUntil if fx.get("safeS") else -1.0) - s.t
		if left > 0.0: _add(out, "gift:" + g, SECONDS, { "card": g }, "", left, fx.get("rallyS", fx.get("safeS")), { "ends": true })
	for it in s.later: _add(out, "echo:%s:%s" % [it.name, J.s(it.t)], SECONDS, { "card": it.name }, "Takes effect" if it.get("waits") else "Lands again",
		it.t - s.t, Runes.LATER if it.get("waits") else it.get("every", 5.0), { "once": true })
	var laden := range(s.slots.size()).filter(func(i): return s.slots[i] != null and s.slots[i].get("blast"))
	if laden: _wait(out, "blast", { "card": "Keystone" }, "Blast", "turret", { "pads": laden })
	if s.echoNext: _wait(out, "echoes", { "card": "Long Echo" }, "Echo", "spell")
	for m in s.matches: _wait(out, "match:" + m.name, { "card": m.name }, "Blast", "range")
	for c in s.hand:
		if Runes.has(c, "Horologium") and c.has("inAt"): _add(out, "rune:%s" % J.s(c.uid), SECONDS, { "card": c.name }, "Cast", Runes.HOURS - Runes.here(s, c),
			Runes.HOURS, { "still": "" if Runes.here(s, c) < Runes.HOURS else "road" })
		if Runes.has(c, "Custos"): _wait(out, "rune:%s" % J.s(c.uid), { "card": c.name }, "Cast", "health", { "seen": true })
		var on = Fx.of(s, c.name).get("reflex")
		if on == null: continue
		_wait(out, "hand:" + c.name, { "card": c.name }, "", REFLEX[on], J.mix([{ "seen": true }, { "used": true } if Fx.recasts(s, c.name) else {}]))
	if not s.risen:
		var rite = J.find(s.hand + s.deck + s.discard, func(c): return Fx.of(s, c.name).get("phoenix"))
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
	for x in [["fogfin", s.eff.astrayEvery, "Lost"], ["fluke", s.eff.chainEvery, "Chained"], ["maw", s.eff.gulpEvery, "Swallows"],
			["billhook", s.eff.hedgeEvery, "Hedge"], ["driftheart", s.eff.snowEvery, "Snow"], ["reevebell", s.eff.drawSecs, "Draw 1"],
			["cagekey", s.eff.heroBack, "Hero back"], ["shiftrope", s.eff.pulledUp, "Pulled up"]]:
		if not x[1]: continue
		var left: float = s.trophyAt.get(x[0], s.t + x[1]) - s.t
		if READY.has(x[0]) and left <= 0.0: _wait(out, x[0], { "relic": x[0] }, x[2], READY[x[0]])
		else: _add(out, x[0], SECONDS, { "relic": x[0] }, x[2], left, x[1], { "still": "road" if left <= 0.0 else "" })
	if s.eff.surgePull: _wait(out, "wreckcrown", { "relic": "wreckcrown" }, "Pull", "call-wave")
	if s.eff.earlyMana: _wait(out, "drum", { "relic": "drum" }, "+%s mana" % J.s(s.eff.earlyMana), "call-wave")
