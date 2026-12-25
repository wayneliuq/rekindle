class_name Coldharrow
## Who comes down the road in Coldharrow: miners on a rope and the five bosses. And Halla, who joins there.

const ROPED := 0.2  ## how often a miner starts a rope
const LIFT := 12.0  ## seconds between two stops of The Cage
const PASSENGER := 0.4  ## health of a miner it lets off, beside one of the wave
const RIDES := 20.0  ## stops of The Cage until nobody is left to let off
const BURY := 15.0  ## seconds between two turrets The Drift buries
const SNOW_S := 8.0
const SNOWED := 0.5  ## how fast a buried turret fires
const JAM := 6.0  ## Stun when Auger drills through ice
const PULLED := 10.0  ## seconds until one of The Day Shift is pulled back up
const UP_WITH := 0.4  ## and the health that comes back
const BELL := 20.0  ## seconds between two bells of The Pitreeve

const CUT := 12.0  ## seconds between two enemies Halla freezes
const BREATH := 6.0  ## the least time between two Halla shatters
const LAST := 0.35  ## how long before the ice melts
const REACH := 48.0
const CHIP := 0.05  ## share of a boss's or an Elite's health
const DEEP := 0.15
const SHOVE := 8.0
const THICK := 2.0
const NEAR := 24.0

static var sharing := false


# ---------------- Roped ----------------
## Every now and then the next three miners of a wave are on one rope. `rope` is the one being filled.
static func rope_up(s: Dictionary, m: Dictionary, rope: Dictionary) -> Dictionary:
	if m.get("ranged") or m.get("elite") or m.swift or m.armoured: return rope
	if rope.is_empty():
		if s.r.next() >= ROPED: return rope
		s.ropes = s.get("ropes", 0.0) + 1.0
		rope = { "id": s.ropes, "n": 0.0, "at": m.spawnAt }
	m.rope = rope.id
	m.spawnAt = rope.at + 0.4 * rope.n
	rope.n += 1.0
	return {} if rope.n >= 3.0 else rope


static func _mates(s: Dictionary, e: Dictionary) -> Array:
	return s.enemies.filter(func(x): return not x.dead and x.get("rope") == e.rope and x.spawnAt <= s.t and not Siege.under(s, x))


## Damage to one of them is split between all who are left on the rope.
static func split(s: Dictionary, e: Dictionary, base: float, extra: float, crit: bool) -> float:
	var all := _mates(s, e)
	if not all.has(e): all = [e]
	var sum := 0.0
	sharing = true
	for x in all: sum += Siege.damage(s, x, base / all.size(), extra, crit)
	sharing = false
	return sum


static func share(s: Dictionary, e: Dictionary, give: Callable) -> void:
	sharing = true
	for x in _mates(s, e): give.call(x)
	sharing = false


# ---------------- bosses ----------------
static func skills(s: Dictionary) -> void:
	for e in s.enemies:
		if e.get("down") != null and s.t - e.down >= PULLED: _pulled_up(s, e)
	for e in Siege.alive(s):
		if not e.get("boss") or Frost.frozen(s, e) or s.t < J.nn(e.get("skillT"), 0.0): continue
		match e.boss:
			"The Cage":
				e.skillT = s.t + LIFT
				if e.get("stops", 0.0) < RIDES: _let_off(s, e, 2, func(_k): return maxf(4.0, e.y - 3.0), PASSENGER)
				e.stops = e.get("stops", 0.0) + 1.0
				s.fx.append({ "e": "lift", "id": e.id })
			"The Drift":
				var i := _nearest_turret(s, e)
				if i < 0: continue
				e.skillT = s.t + BURY
				s.slots[i].snowed = s.t + SNOW_S
				s.fx.append({ "e": "say", "title": "The Drift", "text": "Snow buries " + s.slots[i].card.name + "." })
			"The Pitreeve":
				e.skillT = s.t + BELL
				_let_off(s, e, 5 if e.hp < e.max * 0.5 else 3, func(_k): return clampf(e.y - 6.0 - s.r.next() * 26.0, 14.0, 90.0), PASSENGER)
				s.fx.append({ "e": "say", "title": "The Pitreeve", "text": "The bell rings, and miners climb out of the road." })


## Enemies who join the wave on the road, with a part of its health.
static func _let_off(s: Dictionary, e: Dictionary, n: int, where: Callable, part: float) -> void:
	for k in n:
		var m := Siege.mob(s, e.wave, s.t)
		m.max *= part
		m.hp = m.max
		m.y = where.call(k)
		m.path = e.get("path")
		m.shard = true  # worth as little as a Shardling
		m.climbs = s.t
		s.queue.append(m)


static func _nearest_turret(s: Dictionary, e: Dictionary) -> int:
	var best := -1
	var far := INF
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") != null or Siege.anchored(s, t) or t.get("snowed", -1.0) > s.t: continue
		var gap := RealmMap.gap(Siege.ep(s, e), Siege.pad_at(s, i), Num.N.laneWidth)
		if gap < far:
			far = gap
			best = i
	return best


## Auger reaches a frozen enemy: the ice breaks, and the drill jams.
static func drills(s: Dictionary, e: Dictionary, w: Dictionary) -> bool:
	var ice = J.find(s.enemies, func(x): return x.id == w.id)
	if ice == null: return false
	Frost._thaw(s, ice)
	Siege.apply(s, e, "stun", JAM, -44.0)
	e.jammed = s.t + JAM * 0.5
	Ledger.note(s.led, "f:drill")
	s.fx.append({ "e": "say", "title": "Auger", "text": "The drill breaks the ice and jams." })
	return true


## One of The Day Shift is beaten while another stands: he lies there until he is pulled up. When the last one falls, all of them die.
static func goes_down(s: Dictionary, e: Dictionary) -> bool:
	if e.get("let_go"): return false
	var crew: Array = s.enemies.filter(func(x): return not x.dead and x.get("boss") == e.boss and x.wave == e.wave) + s.queue.filter(func(x): return x.get("boss") == e.boss)
	if crew.any(func(x): return not is_same(x, e) and x.get("down") == null):
		e.down = s.t
		e.hp = 1.0
		for k in e.st: e.st[k] = []  # the lists stay: the rest of the rules read them
		e.iceUntil = -1.0
		s.fx.append({ "e": "say", "title": "The Day Shift", "text": "One is down. The others pull him back up in 10s." })
		return true
	for x in crew:
		if is_same(x, e): continue
		x.erase("down")
		x.let_go = true
		x.hp = 0.0
		Siege.kill(s, x)
	return false


static func _pulled_up(s: Dictionary, e: Dictionary) -> void:
	var other = J.find(s.enemies, func(x): return not x.dead and x.get("boss") == e.boss and x.get("down") == null)
	if other == null: return
	e.erase("down")
	e.hp = e.max * UP_WITH
	e.y = minf(Num.N.lane, other.y + 2.0)
	e.path = other.get("path")
	Ledger.note(s.led, "f:pulled")
	s.fx.append({ "e": "say", "title": "The Day Shift", "text": "One of them is back on his feet." })


## A boss of the realm is dead: was it done the clever way?
static func beaten(s: Dictionary, e: Dictionary) -> void:
	match e.boss:
		"The Cage": if e.get("stops", 0.0) < 3.0: Ledger.note(s.led, "sk:cage")
		"The Drift": if s.slots.any(func(t): return t != null and t.get("snowed", -1.0) > s.t): Ledger.note(s.led, "sk:drift")
		"Auger": if e.get("jammed", -1.0) > s.t: Ledger.note(s.led, "sk:auger")
		"The Day Shift": if not s.led.get("f:pulled") and not e.get("let_go"): Ledger.note(s.led, "sk:shift")
		"The Pitreeve": if s.aff >= 30.0: Ledger.note(s.led, "sk:reeve")


# ---------------- Halla ----------------
static func halla(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if s.t >= h.get("cutAt", 0.0):
		var e = J.find(Siege.front(s, INF), func(x): return x.y < 92.0 and Siege.near(s, x, REACH) and Frost.can(s, x))
		if e != null and Frost.freeze(s, e):
			h.cutAt = s.t + CUT
			s.fx.append({ "e": "hero", "what": "ice", "id": e.id })
	if s.t >= h.get("breakAt", 0.0):
		var e = J.find(foes, func(x): return Frost.frozen(s, x) and x.iceUntil - s.t <= LAST and (x.get("deep") or Siege.near(s, x, REACH)))
		if e != null: _shatter(s, e)
	if h.swing < Heroes.SWING.halla: return
	var near := foes.filter(func(e): return not e.dead and Siege.near(s, e, 34.0))
	if near.is_empty(): return
	var first: Dictionary = near.reduce(func(a, b): return b if b.y < a.y else a)
	h.swing = 0.0
	h.sweeps += 1.0
	var hit: Array = [first] + Heroes._behind(s, near, first, g)
	Heroes._swung(s, hit, g)
	for e in hit: Heroes._hit(s, e, Heroes.DAMAGE.halla, g)
	s.fx.append(J.mix([Landless._shot(s, first), { "chip": true }]))


static func _shatter(s: Dictionary, e: Dictionary) -> void:
	s.hero.breakAt = s.t + BREATH
	if Heroes.has(s, "halla", 4): Frost.heave(s, e, SHOVE)  # Heave
	var held := Frost.pile(s, e)
	var p := Siege.ep(s, e)
	s.fx.append({ "e": "shatter", "id": e.id, "x": p.x, "y": p.y })
	Heroes.did(s, "halla")
	Ledger.note(s.led, "shatter")
	if e.get("boss") or e.get("elite"):
		var part: float = DEEP if e.get("deep") else CHIP
		e.deep = false
		Frost._thaw(s, e)
		Siege.damage(s, e, e.max * part / s.mult)
	else:
		Frost._thaw(s, e)  # it may get up again (Second Helping), and then without the ice
		e.hp = 0.0
		Siege.kill(s, e)
	if Heroes.has(s, "halla", 1): for x in held: Siege.apply(s, x, "chill", 2.0, -8.5, Num.N.spellStatusS)  # Splinters
	if Heroes.has(s, "halla", 2): Siege.gain_affinity(s, 1.0)  # Clean Cut


## Deep Winter: the first boss who reaches the middle of the road. True once it has happened.
static func deep_winter(s: Dictionary, boss: Dictionary) -> bool:
	if boss.y > Num.N.lane / 2.0 or not Frost.can(s, boss, true): return false
	Frost.freeze(s, boss, 6.0 / Frost.BOSS - _more(s, boss), true)
	boss.deep = true
	s.hero.breakAt = 0.0
	s.fx.append({ "e": "say", "title": "Deep Winter", "text": "Halla freezes the boss for 6s" })
	return true


static func _more(s: Dictionary, e: Dictionary) -> float:
	return Siege.last_sum(s, "iceLonger") + thick(s, e)


## Thick Ice: seconds more for an enemy that freezes close to Halla.
static func thick(s: Dictionary, e: Dictionary) -> float:
	return THICK if Heroes.has(s, "halla", 3) and Heroes.here(s) and Siege.near(s, e, NEAR) else 0.0
