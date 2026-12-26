class_name Landless
## How the heroes from no realm fight who joined after Garrow, Vesper and Pell: Odile, Marl, Dace, Linnet, Wren and Edda. What all
## heroes share (walking, resting, ranks, cards) is in heroes.gd, and so are the numbers in its tables.

const COPY := 0.4  ## how strong Odile's clockwork is, beside the turret it copies
const TIGHT := 0.55  ## the same with Tight Spring
const KEYED := 10.0  ## seconds the clockwork runs faster after a level
const MIDNIGHT := 12.0
const MEND := 0.03  ## share of a turret's health Marl puts back each second
const HURT := 0.95  ## a turret with less health than this needs Marl
const NEAR := 16.0  ## how close Marl stands to a turret to work on it
const CARD := 30.0  ## damage of a card Dace throws, for each mana it costs and one more
const FLASK := 10.0  ## how wide a flask of Linnet's splashes
const FLASK_FAR := 46.0
const GIVES := { "Water": "soak", "Fire": "burn", "Earth": "thorns", "Frost": "chill" }
const BEAT := 0.05  ## turret speed for each wave called early, with Edda
const QUICK := 0.08
const LOUD := 0.3
const LOUDER := 0.4
const DRUM := 14.0
const ROLL := 10.0  ## seconds of Last Drumroll
const PREY := 1.15

static var _by := {}


## The hero's place on the road closest to a pad.
static func beside(s: Dictionary, i: int) -> Dictionary:
	var key := "%s %s" % [s.realm, s.padIds[i]]
	if not _by.has(key):
		var pad := Siege.pad_at(s, i)
		var best := { "path": 0.0, "at": 10.0 }
		var far := INF
		for path in RealmMap.map_of(s.realm).paths.size():
			for l in range(4, int(Heroes.LIMIT) + 1):
				var gap := RealmMap.gap(Heroes.point(s, path, l), pad, Num.N.laneWidth)
				if gap < far - 0.01:
					far = gap
					best = { "path": float(path), "at": float(l) }
		_by[key] = best
	var to: Dictionary = _by[key]
	return { "path": to.path, "at": Heroes._beside(s, to.path, to.at) }


static func goal(s: Dictionary, foes: Array) -> Dictionary:
	var post := { "path": Heroes.way(s), "at": Heroes.POST[s.heroId] }
	match s.heroId:
		"wren": return post
		"odile":
			var i := best_turret(s)
			return beside(s, i) if i >= 0 else post
		"marl":
			var i := worst_turret(s)
			if i >= 0: return beside(s, i)
	if foes.is_empty(): return post
	var next: Dictionary = foes.reduce(func(a, b): return b if b.y < a.y else a)
	var path: float = J.nn(next.get("path"), 0.0)
	return { "path": path, "at": Heroes._beside(s, path, clampf(minf(Heroes.front(s) - 4.0, next.y - Heroes.AWAY), Heroes.POST[s.heroId], Heroes.LIMIT)) }


static func tick(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	Heroes._pressed(s, foes, dt)
	var boss = J.find(foes, func(e): return J.t(e.get("boss")))
	if boss != null and not s.hero.get("last") and Heroes.has(s, s.heroId, 5) and s.heroId != "marl":
		s.hero.last = _boss_comes(s, boss, foes, g)
	match s.heroId:
		"odile": _odile(s, foes, dt)
		"marl": _marl(s, dt)
		"dace": _dace(s, foes, g)
		"linnet": _linnet(s, foes, g)
		"wren": _wren(s, foes, g)
		"edda": _edda(s, foes, g)
		"halla": Coldharrow.halla(s, foes, g)


## The fifth power of five of them: once a castle, when a boss comes. True once it has happened.
static func _boss_comes(s: Dictionary, boss: Dictionary, foes: Array, g: Dictionary) -> bool:
	match s.heroId:
		"odile":
			if not s.hero.get("clock") or not foes.any(func(e): return e.get("boss") and e.y < 90.0): return false
			s.hero.midnight = s.t + MIDNIGHT
			s.fx.append({ "e": "say", "title": "Midnight", "text": "The clockwork runs at full strength for 12s" })
		"dace":
			if boss.y > 80.0: return false
			for c in s.discard.slice(0, 20): _throw(s, foes, c.name, boss, g)
			s.fx.append({ "e": "say", "title": "Clean Getaway", "text": "Dace throws your whole discard pile" })
		"linnet":
			if not Siege.near(s, boss, FLASK_FAR): return false
			s.fx.append(J.mix([_shot(s, boss, true), { "flask": "burn" }]))
			for k in GIVES.values(): Siege.apply(s, boss, k, 5.0, -8.0)
			s.fx.append({ "e": "say", "title": "Kill or Cure", "text": "The boss gets Soak, Burn and Thorns 5" })
		"wren":
			if boss.y > 80.0: return false
			s.fx.append(_swoop(s, boss))
			Siege.damage(s, boss, boss.max * 0.08 / s.mult)
			Siege.apply(s, boss, "stun", 3.0, -8.0)
			s.fx.append({ "e": "say", "title": "Stoop", "text": "The falcon drops on the boss" })
		"halla": return Coldharrow.deep_winter(s, boss)
		"edda":
			if boss.y > 80.0: return false
			s.hero.roll = s.t + ROLL
			s.fx.append({ "e": "say", "title": "Last Drumroll", "text": "All turrets attack twice as fast for 10s" })
	return true


static func _shot(s: Dictionary, e: Dictionary, big := false) -> Dictionary:
	var p := Siege.ep(s, e)
	return { "e": "shot", "slot": -1.0, "x": p.x, "y": p.y, "id": e.id, "big": big }


# ---------------- Odile ----------------
## The turrets that fight, highest level first; of two alike, the one that hits hardest.
static func ranked(s: Dictionary) -> Array:
	var out := range(s.slots.size()).filter(func(i): return s.slots[i] != null and s.slots[i].get("sowAt") == null and Siege.fx_of(s, s.slots[i].card.name).k == "turret")
	out.sort_custom(func(a, b): return s.slots[a].lvl > s.slots[b].lvl if s.slots[a].lvl != s.slots[b].lvl else s.slots[a].paid > s.slots[b].paid if s.slots[a].paid != s.slots[b].paid else a < b)
	return out


static func best_turret(s: Dictionary) -> int:
	var all := ranked(s)
	return all[0] if all else -1


## The clockwork stands where Odile stands still, and moves along when Odile does.
static func _odile(s: Dictionary, foes: Array, dt: float) -> void:
	var h: Dictionary = s.hero
	var all := ranked(s)
	if all.is_empty(): h.clock = null
	elif h.get("clock") and (h.clock.path != Heroes.way(s) or absf(h.clock.at - Heroes.at(s)) > 4.0): h.clock = null
	elif not h.get("clock"):
		var to := Heroes._goal(s, foes)
		if Heroes.way(s) == to.path and absf(Heroes.at(s) - to.at) < 1.0:
			h.clock = { "path": to.path, "at": Heroes.at(s), "x": h.x, "y": h.y, "cd": [0.5, 0.5], "n": 0.0 }
			s.fx.append({ "e": "hero", "what": "lay" })
	if not h.get("clock"): return
	h.clock.of = s.slots[all[0]].card.name
	var top: float = s.slots[all[0]].lvl
	if Heroes.has(s, "odile", 1) and h.get("lvl", top) < top and h.get("lvlOf", all[0]) == all[0]: h.keyed = s.t + KEYED  # Spare Key
	h.lvl = top
	h.lvlOf = all[0]
	var full: bool = h.get("midnight", -1.0) > s.t
	var part := 1.0 if full else TIGHT if Heroes.has(s, "odile", 2) else COPY
	_clockwork(s, foes, dt, 0, all[0], part)
	if all.size() > 1 and Heroes.has(s, "odile", 4): _clockwork(s, foes, dt, 1, all[1], part * 0.5)  # Twin Movement


static func _clockwork(s: Dictionary, foes: Array, dt: float, n: int, i: int, part: float) -> void:
	var clock: Dictionary = s.hero.clock
	clock.cd[n] -= dt
	if clock.cd[n] > 0.0: return
	var k = Siege.tower_calc(s, i)
	if k == null or k.shotDmg <= 0.0: return
	var reach: float = Siege.reach_t(s, s.slots[i])
	var near := foes.filter(func(e): return not e.dead and RealmMap.gap(Siege.ep(s, e), clock, Num.N.laneWidth) <= reach)
	if near.is_empty(): return
	clock.cd[n] = 1.0 / (k.rate * (2.0 if s.hero.get("keyed", -1.0) > s.t else 1.0))
	near.sort_custom(func(a, b): return a.y < b.y)
	clock.n += 1.0
	var crit: bool = (k.critEvery and fmod(clock.n, k.critEvery) == 0.0) or (Heroes.has(s, "odile", 3) and fmod(clock.n, 5.0) == 0.0)  # Fine Adjustment
	var first: Dictionary = near[0]
	var hit := [first]
	if k.pierce: hit = near.slice(0, int(k.pierce))
	elif k.fx.hit in ["splash", "bigsplash"]:
		var at := Siege.ep(s, first)
		hit = near.filter(func(e): return RealmMap.gap(Siege.ep(s, e), at, Num.N.laneWidth) <= (Num.N.bigSplash if k.fx.hit == "bigsplash" else Num.N.splash))
	var p := Siege.ep(s, first)
	s.fx.append({ "e": "shot", "slot": -2.0, "x": p.x, "y": p.y, "id": first.id, "way": "line" if k.pierce else "one", "big": crit })
	for e in hit:
		Siege.damage(s, e, k.shotDmg * k.mul * part * gear_x(s, e), k.critMult * 0.5 if crit else 1.0, crit)
		for st in k.on: Siege.apply(s, e, st, k.on[st], -8.0)
	Heroes.did(s, "odile")


static func gear_x(s: Dictionary, e: Dictionary) -> float:
	return Heroes._power(s, e) * Heroes._worth(s, e, Heroes.gear(s))


# ---------------- Marl ----------------
static func worst_turret(s: Dictionary) -> int:
	var at := -1
	var least := HURT
	var now: int = s.hero.get("job", -1)
	if now >= 0 and now < s.slots.size() and s.slots[now] != null and s.slots[now].hp < s.slots[now].max: return now  # finishes what was begun
	for i in s.slots.size():
		if s.slots[i] == null or s.slots[i].get("sowAt") != null: continue
		var share: float = s.slots[i].hp / s.slots[i].max
		if share < least:
			least = share
			at = i
	return at


static func _marl(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	var i := worst_turret(s)
	if i != h.get("job", -1): h.job = i
	h.works = false
	if i < 0 or RealmMap.gap(Siege.pad_at(s, i), h, Num.N.laneWidth) > NEAR: return
	h.works = true
	var t: Dictionary = s.slots[i]
	t.hp += t.max * MEND * dt * (Omens.STAR if Omens.on(s, "star") else 1.0) * Heroes.gear(s).rate * Heroes.gear(s).dmg * Siege.gm(h.get("grow", 0.0))
	if h.swing >= Heroes.SWING.marl:
		h.swing = 0.0
		h.sweeps += 1.0
		s.fx.append({ "e": "hero", "what": "mend", "slot": i })
	if t.hp < t.max: return
	h.job = -1
	Heroes.did(s, "marl")
	if Heroes.has(s, "marl", 2) and t.get("butt", 0.0) < 3.0 and t.get("buttW") != s.wave:  # Buttress
		t.butt = t.get("butt", 0.0) + 1.0
		t.buttW = s.wave
		Siege.rehp(s, t)
	t.hp = t.max


## Wet Mortar: the turret Marl works on takes less damage.
static func mortar(s: Dictionary, i: int) -> float:
	return 0.75 if Heroes.has(s, "marl", 1) and s.hero.get("works") and s.hero.get("job", -1) == i else 1.0


## Good Foundations: every 2nd wave, the Traps and Monuments close to Marl don't lose a wave.
static func founded(s: Dictionary, i: int) -> bool:
	return Heroes.has(s, "marl", 3) and Heroes.here(s) and fmod(s.wave, 2.0) == 0.0 and RealmMap.gap(Siege.pad_at(s, i), s.hero, Num.N.laneWidth) <= NEAR


## A turret falls. True if Marl holds it up: Not Today, once a castle.
static func falls(s: Dictionary, i: int) -> bool:
	if s.heroId != "marl" or s.slots[i] == null or not Heroes.here(s): return false
	if Heroes.has(s, "marl", 5) and not s.hero.get("last"):
		s.hero.last = true
		s.slots[i].hp = s.slots[i].max
		s.fx.append({ "e": "say", "title": "Not Today", "text": "Marl holds up the %s" % s.slots[i].card.name })
		return true
	if Heroes.has(s, "marl", 4) and s.hero.get("stoneW") != s.wave:  # Salvaged Stone
		s.hero.stoneW = s.wave
		Siege.gain_mana(s, 3.0)
	return false


# ---------------- Dace ----------------
static func _dace(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < Heroes.SWING.dace: return
	var near := foes.filter(func(e): return Siege.near(s, e, Heroes.LOB))
	if near.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var foe: Dictionary = near.reduce(func(a, b): return b if b.y < a.y else a)
	s.fx.append(_shot(s, foe))
	Heroes._swung(s, [foe], g)
	for e in [foe] + Heroes._behind(s, foes, foe, g): Heroes._hit(s, e, Heroes.DAMAGE.dace, g)


## You discarded a card for mana: Dace throws it, and slips the first one of each wave into a pocket.
static func discarded(s: Dictionary, c: Dictionary) -> void:
	if s.heroId != "dace" or not Heroes.here(s) or Siege.one_pace: return
	var h: Dictionary = s.hero
	if h.get("coatW") != s.wave and not h.get("coat"):
		h.coatW = s.wave
		h.coat = c
		s.discard.erase(c)
		if Heroes.has(s, "dace", 3): Siege.gain_mana(s, 1.0)  # Cut the Deck
	var foes := Siege.live(s)
	if foes.is_empty(): return
	var was: String = s.src
	s.src = "hero"
	var from: int = s.fx.size()
	_throw(s, foes, c.name, Heroes.toughest(foes), Heroes.gear(s))
	Siege.lands(s, from)
	s.src = was


static func _throw(s: Dictionary, foes: Array, name: String, foe: Dictionary, g: Dictionary) -> void:
	var cost: float = 6.0 if Cards.CARD[name].cost is String else Cards.CARD[name].cost
	var hit := [foe]
	if Heroes.has(s, "dace", 2):  # Marked Cards
		var at := Siege.ep(s, foe)
		hit += foes.filter(func(e): return e.id != foe.id and not e.dead and RealmMap.gap(Siege.ep(s, e), at, Num.N.laneWidth) <= 14.0).slice(0, 2)
	s.fx.append(J.mix([_shot(s, foe, cost >= 4.0), { "card": name }]))
	for e in hit:
		if e.dead: continue
		Heroes._hit(s, e, CARD * (cost + 1.0) * (1.0 if e.id == foe.id else 0.5), g)
		if cost >= 4.0 and Heroes.has(s, "dace", 4): Siege.apply(s, e, "stun", 2.0, -8.0)  # Contraband
	Heroes.did(s, "dace")


## A new wave: the card from the pocket is back, if the hand has room.
static func _pocket(s: Dictionary) -> void:
	var c = s.hero.get("coat")
	if not c: return
	s.hero.coat = null
	if s.hand.size() >= s.handMax:
		s.discard.append(c)
		return
	if Heroes.has(s, "dace", 1): c.disc = J.nn(c.get("disc"), 0.0) + 1.0  # Deep Pockets
	s.hand.append(c)


# ---------------- Linnet ----------------
## You played a card: its element is in the next flasks (Chill for one of ice).
static func played(s: Dictionary, name: String) -> void:
	if s.heroId != "linnet" or Siege.one_pace: return
	var h: Dictionary = s.hero
	var el: String = Cards.look(name)
	if el != h.get("el", ""):
		h.elWas = h.get("el", "")
		h.el = el
	if Heroes.has(s, "linnet", 1): h.swing = maxf(h.swing, Heroes.SWING.linnet)  # Shake Well


static func in_flask(s: Dictionary) -> Dictionary:
	var h: Dictionary = s.hero
	var n := 2.0 if Heroes.has(s, "linnet", 2) else 1.0  # Double Dose
	var on := { GIVES.get(h.get("el", ""), "drag"): n }
	if Heroes.has(s, "linnet", 3) and h.get("elWas"): on[GIVES.get(h.elWas, "drag")] = n  # Mixed Drinks
	return on


static func _linnet(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < Heroes.SWING.linnet: return
	var near := foes.filter(func(e): return Siege.near(s, e, FLASK_FAR))
	if near.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var foe: Dictionary = near.reduce(func(a, b): return b if b.y < a.y else a)
	var at := Siege.ep(s, foe)
	var on := in_flask(s)
	var hit := foes.filter(func(e): return not e.dead and RealmMap.gap(Siege.ep(s, e), at, Num.N.laneWidth) <= FLASK + g.reach * Heroes.WIDER)
	s.fx.append(J.mix([_shot(s, foe, true), { "flask": on.keys()[0] }]))
	Heroes._swung(s, hit, g)
	for e in hit:
		Heroes._hit(s, e, Heroes.DAMAGE.linnet, g)
		for k in on: Siege.apply(s, e, k, on[k], -8.0)
	Heroes.did(s, "linnet")
	if not Heroes.has(s, "linnet", 4): return
	var worst = null  # House Call
	for t in s.slots: if t != null and t.hp < t.max and (worst == null or t.hp / t.max < worst.hp / worst.max): worst = t
	if worst != null: worst.hp = minf(worst.max, worst.hp + worst.max * 0.02)


# ---------------- Wren ----------------
static func _swoop(s: Dictionary, e: Dictionary) -> Dictionary:
	var p := Siege.ep(s, e)
	return { "e": "falcon", "x": p.x, "y": p.y, "id": e.id }


## The falcon goes anywhere: after Swift and ranged enemies first, then after the one closest to the walls.
static func _wren(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < Heroes.SWING.wren: return
	var all := foes.filter(func(e): return e.y < 97.0)
	if Heroes.has(s, "wren", 2):  # Sharp Eyes
		for e in Siege.alive(s): if Siege.under(s, e) and not Omens.away(s, e) and e.y < 90.0 and all.size() < 40:
			Siege.surface(s, e)
			all.append(e)
	if all.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	all.sort_custom(func(a, b):
		var x := _wanted(a)
		var y := _wanted(b)
		return x > y if x != y else a.y < b.y)
	var hit := all.slice(0, 2 if Heroes.has(s, "wren", 3) else 1)  # Second Bird
	Heroes._swung(s, hit, g)
	for e in hit:
		s.fx.append(_swoop(s, e))
		var fresh: bool = not e.get("struck")
		e.struck = true
		if Heroes.has(s, "wren", 4): e.marked = s.t + 3.0  # Marked Prey
		Heroes._hit(s, e, Heroes.DAMAGE.wren * (2.0 if fresh and Heroes.has(s, "wren", 1) else 1.0), g)  # Hood Off
		for x in Heroes._behind(s, foes, e, g): Heroes._hit(s, x, Heroes.DAMAGE.wren, g)
		Heroes.did(s, "wren")


static func _wanted(e: Dictionary) -> int:
	return 1 if e.get("swift") or e.get("ranged") else 0


static func marked(s: Dictionary, e: Dictionary) -> bool:
	return e.get("marked", -1.0) > s.t


# ---------------- Edda ----------------
static func _edda(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < Heroes.SWING.edda: return
	var hit := foes.filter(func(e): return Siege.near(s, e, DRUM + g.reach * Heroes.WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	Heroes._swung(s, hit, g)
	for e in hit: Heroes._hit(s, e, Heroes.DAMAGE.edda, g)


static func loudest(s: Dictionary) -> float:
	return LOUDER if Heroes.has(s, "edda", 2) else LOUD


## The beat all turrets fire to: 1 without Edda.
static func beat(s: Dictionary) -> float:
	if s.heroId != "edda" or Siege.one_pace or not Heroes.here(s): return 1.0
	return (1.0 + s.hero.get("beat", 0.0)) * (2.0 if s.hero.get("roll", -1.0) > s.t else 1.0)


## A wave is called: early, and the beat gets faster; onto a clear road, and it has ended.
static func called(s: Dictionary, early: bool) -> void:
	if s.heroId != "edda" or not s.hero.on or Siege.one_pace: return
	var h: Dictionary = s.hero
	if not early:
		h.beat = h.get("beat", 0.0) * 0.5 if Heroes.has(s, "edda", 4) else 0.0  # Hold the Beat
		return
	h.beat = minf(loudest(s), h.get("beat", 0.0) + (QUICK if Heroes.has(s, "edda", 2) else BEAT))
	h.early = h.get("early", 0.0) + 1.0
	Heroes.did(s, "edda")
	s.fx.append({ "e": "hero", "what": "sweep" })
	if Heroes.has(s, "edda", 1):  # Downbeat
		for t in s.slots: if t != null: t.cd = 0.0
	if Heroes.has(s, "edda", 3) and fmod(h.early, 2.0) == 0.0: Siege.gain_mana(s, 1.0)  # Marching Pay


static func wave(s: Dictionary) -> void:
	if s.heroId == "dace": _pocket(s)
