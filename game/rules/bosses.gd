class_name Bosses
## What the powers of all bosses have in common. Each power comes once a turn (N.turnS, the time between two of your cards). First it winds up,
## with a mark on the map where it will strike; whoever stuns or freezes it in that time has broken it. Then it acts.
##
## What a boss does is told by the file of its realm (Vaelbrine, Vulkrave, Thornmarch, Pit), and all four are built alike:
## DOES       its powers by boss, in the order of its acts: "wind" seconds of wind-up, "heavy" the share of its health that breaks the wind-up
##            when it is lost in that time, "still": it stands while it winds up, "word" and "say" for the row of what is coming, "act" the
##            title when a realm boss begins it
## begins()   picks the target. Gives the power, another one of its own, or "" when there is nothing to do it to
## acts()     does it, breaks() what else happens when it was broken off
## arrives()  a dash (see there) is over
## touched()  a card was played on a pad
## passes()   once a step, lives() once a step for each boss, ends() when it is dead or through the gate
## On the boss: "skillT" when its next turn begins, "wind" the power it winds up for, "windTo" until when, "mark" the pad it aims at.

const FIRST := 4.0  ## seconds from its arrival to its first turn
const AGAIN := 1.0  ## seconds until it looks again when there was nothing to do
const LIES := 4.0  ## seconds a boss lies there when it was tripped
const TRIPS := 6.0  ## how close a dash comes to a hero or a Trap that trips it

static var _files := {}  ## by boss


static func _files_of() -> Array: return [Vaelbrine, Vulkrave, Thornmarch, Pit]


static func file(name: String) -> Variant:
	if not _files: for f in _files_of(): for b in f.DOES: _files[b] = f
	return _files.get(name)


static func does(e: Dictionary) -> Dictionary: return file(e.boss).DOES[e.boss]


## Does this boss take turns? The others still have clocks of their own (Enemies.boss_skills).
static func turns(name: String) -> bool:
	return file(name) != null


## What its next turn, or the one it winds up for, will be.
static func power(e: Dictionary) -> Dictionary:
	return does(e)[e.get("wind", next(e))]


## The power of its next turn. They go round, the newest first when an act begins.
static func next(e: Dictionary) -> String:
	var all: Array = does(e).keys()
	var n := act(e)
	if e.get("fresh"): return all[n - 1]
	return all[int(e.get("turn", 0.0)) % n]


# ---------------- acts ----------------
## A realm boss has a health bar for each of its powers. Which one it is on, from 1: its acts add up, so it has that many of its powers.
static func act(e: Dictionary) -> int:
	return int(e.get("act", 1.0))


static func bars(e: Dictionary) -> int:
	return does(e).size() if e.get("boss") and turns(e.boss) else 1


## No hit goes past the end of a bar. There the next act begins at once, with its new power.
static func holds(s: Dictionary, e: Dictionary) -> void:
	var n := bars(e)
	if act(e) >= n: return
	var least: float = e.max * (1.0 - act(e) / float(n))
	if e.hp > least: return
	e.hp = least
	e.act = act(e) + 1.0
	e.fresh = true
	e.skillT = minf(e.get("skillT", 0.0), s.t + AGAIN)
	s.fx.append({ "e": "act", "id": e.id, "what": does(e).keys()[act(e) - 1], "boss": e.boss })


# ---------------- turns ----------------
static func run(s: Dictionary) -> void:
	for f in _files_of(): f.passes(s)
	for e in Lane.alive(s):
		if not e.get("boss") or not turns(e.boss): continue
		file(e.boss).lives(s, e)
		if not e.dead: _turn(s, e)


static func _turn(s: Dictionary, e: Dictionary) -> void:
	holds(s, e)
	if e.y > Num.N.lane:  # its powers are made for where turrets stand: its first turn waits until it gets there
		e.skillT = e.get("skillT", 0.0) + Num.N.tick
		return
	var held := Frost.frozen(s, e) or Hurt.stacks(s, e, "stun") > 0.0
	if held and e.has("dash") and not e.dash.get("sure"): trips(s, e)
	if e.has("wind"):
		var its := power(e)
		if held or its.get("heavy") and e.windHp - e.hp >= e.max * its.heavy: breaks(s, e)
		elif s.t >= e.windTo:
			var what: String = e.wind
			e.erase("wind")
			file(e.boss).acts(s, e, what)
		return
	if held or s.t < e.get("skillT", 0.0) or Omens.away(s, e) or e.has("dash"): return
	var what := _begins(s, e)
	if not what:
		e.skillT = s.t + AGAIN
		return
	e.wind = what
	e.windTo = s.t + power(e).wind
	e.windHp = e.hp
	e.skillT = s.t + Num.N.turnS / act(e)  # each of its powers comes once a turn
	s.fx.append({ "e": "windup", "id": e.id, "what": what, "pad": e.get("mark", -1.0), "secs": power(e).wind })


static func _begins(s: Dictionary, e: Dictionary) -> String:
	var what := next(e)
	e.fresh = false
	e.turn = float((does(e).keys().find(what) + 1) % act(e))
	e.mark = -1.0
	return file(e.boss).begins(s, e, what)


static func breaks(s: Dictionary, e: Dictionary) -> void:
	var what: String = e.wind
	s.fx.append({ "e": "balk", "id": e.id, "what": what })
	e.erase("wind")
	Ledger.note(s.led, "balk")
	file(e.boss).breaks(s, e, what)


## Does it stand while it winds up?
static func stands(e: Dictionary) -> bool:
	return e.has("wind") and power(e).get("still", false)


# ---------------- dashes ----------------
## e.dash: it rushes along the road "to" a place at "speed". A stun, ice, a Trap at work or your hero on its way trips it, and it lies there.
## A "sure" one is a leap: nothing trips it.
static func dashes(s: Dictionary, e: Dictionary, dt: float) -> void:
	var d: Dictionary = e.dash
	e.tgt = null
	e.y = move_toward(e.y, d.to, d.speed * dt)
	if not d.get("sure"):
		if Heroes.here(s) and Lane.near(s, e, TRIPS): return trips(s, e)
		var at := Lane.ep(s, e)
		for p in Lane.forts(s):
			if not Fx.trap_on(p[0]) or Fx.is_monument(s, p[0].card.name) or e.get("tripped", []).has(p[0].uid): continue
			if RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth) > TRIPS: continue
			J.dflt(e, "tripped", []).append(p[0].uid)  # each Trap does it once
			return trips(s, e)
	file(e.boss).dashing(s, e)
	if e.y != d.to: return
	e.erase("dash")
	file(e.boss).arrives(s, e, d)


static func trips(s: Dictionary, e: Dictionary) -> void:
	e.erase("dash")
	Hurt.apply(s, e, "stun", LIES * 2.0, -45.0)
	Ledger.note(s.led, "f:trip")
	s.fx.append({ "e": "trip", "id": e.id })


# ---------------- whom they strike ----------------


## Turrets a boss may take: no Seed, no epic that still stands firm, and never the last one. Gives [turret, pad].
static func prey(s: Dictionary) -> Array:
	var all := Lane.turrets(s)
	if all.size() < 2: return []
	return all.filter(func(p): return not Epic.firm(s, p[0]))


## The turret a boss aimed at, if it still stands there and may be taken.
static func marked(s: Dictionary, e: Dictionary) -> int:
	var hit = J.find(prey(s), func(p): return p[1] == int(e.get("mark", -1.0)) and p[0].uid == e.get("markUid"))
	return hit[1] if hit != null else -1


## The turret it comes to next, on the road or beside it, at most `far` ahead. Aims at that one.
static func ahead(s: Dictionary, e: Dictionary, far: float) -> bool:
	var left := func(p): return e.y - Lane.stop_of(s, p[1])
	var on: Array = J.sort(prey(s).filter(func(p): return left.call(p) > 4.0 and left.call(p) <= far), func(a, b): return left.call(a) - left.call(b))
	if on: aim(e, on[0])
	return not on.is_empty()


## The turret nearest to it, at most `far` away. Aims at that one.
static func nearest(s: Dictionary, e: Dictionary, far: float) -> bool:
	var gap := func(p): return RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, p[1]), Num.N.laneWidth)
	var near: Array = J.sort(prey(s).filter(func(p): return gap.call(p) <= far), func(a, b): return gap.call(a) - gap.call(b))
	if near: aim(e, near[0])
	return not near.is_empty()


## The turret that deals the most damage. Aims at that one.
static func strongest(s: Dictionary, e: Dictionary) -> bool:
	var best := []
	var most := -1.0
	for p in prey(s):
		var dps := Turrets.tower_dps(s, p[1])
		if dps <= most: continue
		most = dps
		best = p
	if best: aim(e, best)
	return not best.is_empty()


static func aim(e: Dictionary, p: Array) -> void:
	e.mark = float(p[1])
	e.markUid = p[0].uid


## The cards that bosses carry off right now.
static func carried(s: Dictionary) -> Array:
	var out := []
	for e in s.enemies:
		if e.dead: continue
		if e.has("loot"): out.append(e.loot)
		for x in e.get("belly", []): out.append_array([x.t.card] + x.t.copies + x.t.equips)
	return out


## A card was played on this pad.
static func touched(s: Dictionary, pad: float) -> void:
	for e in Lane.alive(s): if e.get("boss") and turns(e.boss): file(e.boss).touched(s, e, pad)


## It is dead, or through the gate.
static func ends(s: Dictionary, e: Dictionary, beaten: bool) -> void:
	if turns(e.boss): file(e.boss).ends(s, e, beaten)
