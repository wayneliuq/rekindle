class_name Epic
## Epic cards: what every one of them promises, and the blow each lands with.
##
## The three promises, which no epic card repeats in its text (a tap on the word Epic tells them):
## 1. It lands with a blow: its "blow" in cards.gd happens each time it is played.
## 2. It stands firm: a turret can't be destroyed for FIRM rounds (100 s), a Trap or Monument works at once, an equip comes back
##    to your hand when what wears it is gone, and a spell adds a free copy of itself that Fades.
## 3. What costs 6 or more gets cheaper as you play its "theme".

const FIRM := 5.0
const ZONE := 3.0  ## the seconds of a Zone or Rubble that a Linchpin sets off at once


static func is_epic(name: String) -> bool:
	return Cards.CARD.get(name, {}).get("epic", false)


# ---------------- the promises ----------------
## The cost of a card after what its theme takes off.
static func price(s: Dictionary, fx: Dictionary, base: float) -> float:
	var theme = fx.get("theme")
	if theme == null or base <= theme.least: return base
	var n := 0.0
	match theme.by:
		"turrets": n = Lane.turrets(s).size()
		"cards": n = Spells.mustered(s)
		"surges": n = s.blazes
		"spent": n = s.spentAll
	return maxf(theme.least, base - floorf(n / theme.each))


## A turret that can't be destroyed yet, or not while you Hold the Line.
static func firm(s: Dictionary, t: Variant) -> bool:
	return t != null and (t.get("firmTo", 0.0) > Flow.now(s) or Gifts.safe(s))


## The rounds for which it still can't.
static func firm_for(s: Dictionary, t: Dictionary) -> float:
	return maxf(0.0, t.get("firmTo", 0.0) - Flow.now(s))


## What wore them is gone: the epic equips among `worn` come back to the hand at their full cost, with the damage they gained. With a
## full hand one goes on top of the deck: then it is the next card you draw. Gives the rest.
static func home(s: Dictionary, worn: Array, pad: float) -> Array:
	for q in worn:
		if not comes_back(q.name): continue
		var c = Piles.fetch(s, q)
		if c == null: continue  # a twin's or a Vault's leaves with it
		var bite: float = q.get("bite", 0.0) + (c.get("bite", 0.0) if c.uid != q.uid else 0.0)
		c = Piles.clean(c)
		if bite: c.bite = bite
		var room: bool = s.hand.size() < s.handMax
		(s.hand if room else s.deck).append(c)
		s.fx.append({ "e": "comeback", "pad": pad, "name": c.name, "room": room })
	return worn.filter(func(q): return not comes_back(q.name))


static func comes_back(name: String) -> bool:
	return is_epic(name) and Cards.FX[name].k == "equip"


## You cast an epic spell: a copy comes to the hand that costs nothing and Fades. It counts the mana that this one spent, and makes no
## copy of its own. It takes the place the spell left in the hand, before the spell draws anything.
static func copies(s: Dictionary, c: Dictionary, paid: float) -> void:
	if not is_epic(c.name) or c.get("fade"): return
	var copy := Piles.clean(c.duplicate(true)).merged({ "uid": J.post(s, "uid", 1.0), "vanish": true, "fade": true }, true)
	if Fx.is_x(c): copy.counts = paid
	Piles.to_hand(s, copy)


# ---------------- the blow ----------------
## The growth a turret lands with. The screen shows it before you play the card, so it is part of building it.
static func grown(s: Dictionary, t: Dictionary, fx: Dictionary) -> void:
	Board.grow_tower(s, t, fx.get("blow", {}).get("growNow", 0.0))


## An epic card was played: the screen shows how it lands, and its blow strikes. `pad` is -1 for a spell, whose effect is its blow.
static func land(s: Dictionary, c: Dictionary, fx: Dictionary, pad := -1.0) -> void:
	var from: int = s.fx.size()
	var name := Evo.base(c.name)
	s.fx.append({ "e": "epic", "name": name, "pad": pad, "again": s.landed.has(name) })
	if not s.landed.has(name): s.landed.append(name)
	if pad < 0.0: return
	var on: Dictionary = J.nn(s.slots[pad], s.back[pad])
	if fx.k == "turret": on.firmTo = Flow.now(s) + FIRM
	var was := Hurt.source(s, "fort" if s.slots[pad] == null else "turret", on.card.name, on.uid)
	var blow: Dictionary = fx.get("blow", {})
	_on_foes(s, on, pad, blow)
	_on_traps(s, on, pad, blow)
	_on_yours(s, on, blow)
	s.cast = was
	Hurt.lands(s, from)


## What it does to the enemies.
static func _on_foes(s: Dictionary, on: Dictionary, pad: float, blow: Dictionary) -> void:
	var foes := Lane.live(s)
	if blow.get("on"): for e in foes: Hurt.apply_on(s, e, blow.on, on.uid)
	if blow.get("haul") and foes: Hurt.apply_on(s, _toughest(foes)[0], blow.haul, on.uid)
	if blow.get("volley"): _volley(s, on, pad, blow.volley)
	if blow.get("flare"): flare(s, pad, Turrets.tower_calc(s, pad))
	if blow.get("boulders"): _boulders(s, on, pad, blow.boulders * maxf(1.0, on.get("ate", 0.0)))
	on.erase("ate")
	if blow.get("patch"): patches(s, blow.patch)


## What only a Trap does.
static func _on_traps(s: Dictionary, on: Dictionary, pad: float, blow: Dictionary) -> void:
	var fx := Fx.of(s, on.card.name)
	if blow.get("gather"): _gather(s, on, fx, pad, blow.gather)
	if blow.get("spring"): _spring_all(s)
	if blow.get("fall"):
		var foes := _toughest(Lane.live(s))
		if foes: _drop(s, on, fx, foes[0])
	if blow.get("shield"): shield(s, on, fx, s.aff)
	if blow.get("perKill"): on.grow = on.get("grow", 0.0) + floorf(s.kills * blow.perKill)


## What it gives you.
static func _on_yours(s: Dictionary, on: Dictionary, blow: Dictionary) -> void:
	if blow.get("growAll"): for p in Lane.turrets(s): Board.grow_tower(s, p[0], blow.growAll)
	if blow.get("gainAff"): Mana.gain_affinity(s, blow.gainAff)
	if blow.get("surge"): Mana.swell(s)
	if blow.get("stoke"): dawn(s, Fx.of(s, on.card.name))
	for k in int(blow.get("takes", 0.0)): Piles.take(s, s.deck, J.find_ix(s.deck, func(d): return Fx.of(s, d.name).get("k") == "equip"))


static func _toughest(foes: Array) -> Array:
	return J.sort(foes.duplicate(), func(a, b): return b.hp - a.hp)


## Every enemy is hit by the turret's own shot, so many times as strong.
static func _volley(s: Dictionary, t: Dictionary, pad: float, times: float) -> void:
	var k: Dictionary = Turrets.tower_calc(s, pad)
	for e in Lane.live(s):
		Hurt.damage(s, e, k.shotDmg * times, k.mul)
		Hurt.apply_on(s, e, k.on, t.uid)


## Sun Colossus: every enemy in range burns up at once. That is what its Heat comes to.
static func flare(s: Dictionary, pad: float, k: Dictionary) -> void:
	var at := Lane.pad_at(s, pad)
	var r := Reach.reach_at(s, pad)
	var star: float = k.fx.get("dealStar", 0.0)
	s.fx.append({ "e": "quake", "pad": pad, "r": 200.0 if star else r })
	for e in Lane.live(s) if star else Lane.in_area(s, at, r):
		Hurt.damage(s, e, J.nn(k.fx.get("flare"), k.fx.get("dealNova", 0.0)) * k.power * (star if star else 1.0), k.mul)
	if not star: return
	if not Gifts.safe(s): k.tu.hp -= k.tu.max * k.fx.dealStarCost
	if k.tu.hp <= 0.0: Board.fall_pad(s, pad)


## The Warwolf: boulders fall on the enemies with the most health, one after the other.
static func _boulders(s: Dictionary, t: Dictionary, pad: float, n: float) -> void:
	var foes := _toughest(Lane.live(s))
	if not foes: return
	var shot: Dictionary = Turrets.tower_calc(s, pad)
	shot.merge({ "x": shot.mul, "hotOn": null, "pulse": {}, "crit": false })
	for i in int(n): Turrets.lob(s, int(pad), shot, foes[i % foes.size()], true, 0.35 + 0.12 * i)
	t.shots += n


## Rootwork Mortar: thorns along every road, as many patches as there can be.
static func patches(s: Dictionary, waves: float) -> void:
	var roads: int = RealmMap.map_of(s.realm).paths.size()
	for i in int(Num.N.patchMax):
		Lane.add_patch(s, Lane.ep(s, { "path": float(i % roads), "x": 0.5, "y": 92.0 - 84.0 * i / Num.N.patchMax }), waves)


# ---------------- Traps and Monuments ----------------
## The Affinity a card counts: what you hold, and at least what its text says.
static func aff(fx: Dictionary, held: float) -> float:
	return maxf(held, fx.get("affLeast", 0.0))


## Drowned Bastion's Shield.
static func shield(s: Dictionary, f: Dictionary, fx: Dictionary, held: float) -> void:
	s.fort.shield = maxf(s.fort.shield, Hurt.lives(fx.get("bastionPct", 0.04) * aff(fx, held) * Fx.f_pow(s, f)))
	if fx.get("dealWrath"): s.fort.blast = fx.dealWrath * s.fort.shield


## A Sun Altar gives its Stoke.
static func dawn(s: Dictionary, fx: Dictionary) -> void:
	s.stoke = maxf(s.stoke, fx.get("stokeN", 1.0))
	Fire.stoke(s)


## Moonwheel: what a Water Surge does to every enemy. Levels make the surges come faster, not stronger.
static func wash(s: Dictionary, f: Dictionary, on: Dictionary) -> void:
	for e in Lane.live(s): for st in on: Hurt.apply(s, e, st, on[st] * Fx.of(s, f.card.name).get("dealPull", 1.0) * f.card.get("pow", 1.0), f.uid)
	f.t = maxf(0.0, f.t - 0.05)  # the map shows it at work when its clock goes back


## Moonwheel: a Water Surge by the clock, which stands still while nobody is on the map.
static func tide(s: Dictionary, f: Dictionary, fx: Dictionary, dt: float) -> void:
	if not Lane.live(s): return
	f.t += dt * Fx.f_mult(s, f)
	if f.t < fx.moonEvery: return
	f.t = 0.0
	Mana.swell(s)


## How many times as fast the turrets Grow, or 0 without a Mother Oak. Her levels raise the damage for each Growth: both at once would
## multiply.
static func oak(s: Dictionary) -> float:
	var more := 0.0
	for p in Lane.forts(s): if Fx.trap_on(p[0]): more += Fx.of(s, p[0].card.name).get("oak", 0.0) * p[0].card.get("pow", 1.0)
	return 1.0 + more if more else 0.0


## Caldera lands: all Burn on the map goes into it, and it Bursts on everyone.
static func _gather(s: Dictionary, f: Dictionary, fx: Dictionary, pad: float, more: float) -> void:
	var foes := Lane.live(s)
	for e in foes:
		more += Hurt.stacks(s, e, "burn")
		e.st.burn = []
	Hurt.collect(s, more)
	if foes: Traps.burst(s, f, fx, pad, foes)


## Linchpin lands: every Trap goes off, itself with what it copies. One with nobody in range reaches for the closest enemy.
static func _spring_all(s: Dictionary) -> void:
	for p in Traps.at_work(s):
		var f: Dictionary = p[0]
		var fx := Fx.of(s, f.card.name)
		if not Fx.trap_on(f) or fx.get("monument") or fx.get("mimic") or (fx.get("caldera") and not f.get("heap")): continue
		var foes := Lane.front(s, INF)
		if not foes: return
		var at := Lane.pad_at(s, p[1])
		var hit := foes.filter(func(e): return RealmMap.gap(Lane.ep(s, e), at, Num.N.laneWidth) <= Reach.trap_reach_of(s, f))
		if not hit: hit = [Lane.enemy_at(s, at)]
		if Cards.bursts(fx):
			Traps.burst(s, f, fx, p[1], hit)
			continue
		var h := Reach.fort_hits(s, f)
		s.fx.append({ "e": "burst", "pad": p[1], "ids": hit.map(func(e): return e.id) })
		for e in hit:
			Hurt.damage(s, e, h.dps * ZONE)
			Hurt.apply_on(s, e, h.on, f.uid)


## Open Shaft: by the clock, the closest enemy in range falls.
static func dig(s: Dictionary, f: Dictionary, fx: Dictionary, pad: float, dt: float) -> void:
	f.t = minf(fx.shaftEvery, f.t + dt * Fx.f_mult(s, f))
	if f.t < fx.shaftEvery: return
	var at := Lane.pad_at(s, pad)
	var foes := Lane.front(s, INF).filter(func(e): return Lane.large(e)) if fx.get("dealKings") else Lane.front(s, INF)
	var foe = J.find(foes, func(e): return RealmMap.gap(Lane.ep(s, e), at, Num.N.laneWidth) <= Reach.trap_reach_of(s, f))
	if foe == null: return
	f.t = 0.0
	var was := Hurt.source(s, "fort", f.card.name, f.uid)
	_drop(s, f, fx, foe)
	s.cast = was


static func _drop(s: Dictionary, f: Dictionary, fx: Dictionary, e: Dictionary) -> void:
	if e.get("boss"): Hurt.damage(s, e, Reach.fort_hits(s, f).dmg * fx.get("dealKings", 1.0), Traps.gear_vs(s, e, Reach.gear_of(s, f)))
	elif not DealActs.drops(s, f, fx, e): Frost.fall(s, e, fx)
