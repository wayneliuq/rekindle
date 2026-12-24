class_name Heroes
## How a hero moves, fights and ranks up. Where a hero stands is measured like an enemy: which road, and how much of it (0..100) is
## left to the walls. Each hero has a habit of their own; a place the player chose comes before it.

const LIMIT := 60.0  ## how far up the road a hero goes: to the middle of the map, where the first turrets on the road stand, or just before one of those
const POST := { "tallow": 10.0, "brask": 6.0 }  ## where a hero waits, before the gate
const SPEED := { "tallow": 9.0, "brask": 10.0 }
const TIRED := 0.3  ## a hero with less health than this walks home to rest
const RESTED := 0.8  ## and comes back with this much
const REST := 0.05  ## share of the health that comes back each second of rest
const LOB := 42.0  ## how far Brask throws
const AWAY := 14.0  ## how much road Brask keeps between himself and the next enemy
const BEHIND := 9.0  ## and how far he stays behind the first turret or Trap
const STILL := 0.45  ## seconds a hero stands still after a hit
const STEP := 5.0  ## how far from the middle of a turret on the road a hero stands, so that both are seen
const MOOR := 16.0  ## how close Tallis must stand to a turret to moor it
const MOORED := 1.25
const SPOT := 1.2
const SHARDS := 6.0
const SHARD_R := 14.0

## What each rank takes: enemies Soaked for Tallis, bosses defeated for Brask.
const RANKS := { "tallow": [0.0, 500.0, 3000.0, 15000.0, 60000.0], "brask": [0.0, 10.0, 45.0, 200.0, 600.0] }

static var _forks := {}


# ---------------- ranks ----------------
static func rank_at(id: String, deeds: float) -> int:
	return RANKS[id].filter(func(n): return deeds >= n).size()


## The rank in this siege. It counts what was done before and what is being done now.
static func rank(s: Dictionary) -> int:
	return 1 if Siege.one_pace else rank_at(s.heroId, deeds(s))


static func deeds(s: Dictionary) -> float:
	return s.hero.get("before", 0.0) + s.hero.get("done", 0.0)


## What a hero has done in all castles before this one.
static func known(d: Dictionary, id: String) -> float:
	return J.dflt(d.meta, "heroes", {}).get(id, 0.0)


## The castle fell: what its hero did is kept.
static func bank(d: Dictionary, s: Dictionary) -> void:
	J.dflt(d.meta, "heroes", {})[s.heroId] = known(d, s.heroId) + s.hero.get("done", 0.0)
	s.hero.before = deeds(s)
	s.hero.done = 0.0


static func did(s: Dictionary, id: String) -> void:
	if Siege.one_pace or not s.hero.on or s.heroId != id: return
	var was := rank(s)
	s.hero.done = s.hero.get("done", 0.0) + 1.0
	if rank(s) > was: s.fx.append({ "e": "hero", "what": "rank", "n": rank(s) })


## How far the next rank is, in words.
static func next_words(id: String, done: float) -> String:
	var r := rank_at(id, done)
	var what: String = { "tallow": "Soaked", "brask": "bosses" }[id]
	return "Highest rank" if r >= RANKS[id].size() else "%s / %s %s" % [Look.short(done), Look.short(RANKS[id][r]), what]


## The damage of one hit, before anything about the enemy.
static func attack(s: Dictionary) -> float:
	return (Num.N.braskDmg if s.heroId == "brask" else Num.N.heroDmg) * s.mult * s.eff.heroDmg * (s.heroBoost if s.heroBoostUntil > s.t else 1.0)


static func has(s: Dictionary, id: String, at: int) -> bool:
	return s.hero.on and s.heroId == id and not Siege.one_pace and rank(s) >= at


# ---------------- where they go ----------------
static func here(s: Dictionary) -> bool:
	return s.hero.on and s.hero.homeUntil < s.t and s.hero.hp > 0.0


static func resting(s: Dictionary) -> bool:
	return J.t(s.hero.get("rest"))


## How many enemies the hero holds.
static func holds(s: Dictionary) -> float:
	return 0.0 if resting(s) else 6.0 if has(s, "tallow", 4) else Num.N.heroBlock


static func at(s: Dictionary) -> float:
	return s.hero.get("at", POST[s.heroId])


static func way(s: Dictionary) -> float:
	return s.hero.get("path", 0.0)


static func point(s: Dictionary, path: float, left: float) -> Dictionary:
	return RealmMap.point_at(RealmMap.map_of(s.realm).paths[path], left, 0.0, Num.N.laneWidth)


## Sends the hero to a place on the road, to stay there.
static func send(s: Dictionary, path: float, left: float) -> void:
	s.hero.order = { "path": path, "at": _beside(s, path, clampf(left, 3.0, LIMIT)) }


## Not where a turret stands on the road, but next to it: Tallis on the side the enemies come from, Brask behind it.
static func _beside(s: Dictionary, path: float, left: float, side := -1.0 if s.heroId == "brask" else 1.0) -> float:
	for i in s.slots.size():
		if s.slots[i] == null: continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]]:
			if stop.path == path and absf(stop.at - left) < STEP: return maxf(3.0, stop.at + side * STEP)
	return left


## Lets the hero go back to their habit.
static func roam(s: Dictionary) -> void:
	s.hero.erase("order")


## How much of the road all paths still share before the walls: where a hero can change from one to another.
static func fork(realm: float) -> float:
	if _forks.has(realm): return _forks[realm]
	var paths: Array = RealmMap.map_of(realm).paths
	var out := 100.0
	for p in paths.slice(1):
		var l := 0.0
		while l < out and RealmMap.gap(RealmMap.point_at(paths[0], l + 1.0, 0.0, Num.N.laneWidth), RealmMap.point_at(p, l + 1.0, 0.0, Num.N.laneWidth), Num.N.laneWidth) < 0.5: l += 1.0
		out = l
	_forks[realm] = out
	return out


static func _walk(s: Dictionary, to: Dictionary, far: float) -> void:
	var h: Dictionary = s.hero
	var shared := fork(s.realm)
	var now := at(s)
	if way(s) != to.path and now <= shared: h.path = to.path
	var goal: float = to.at if way(s) == to.path else shared
	h.at = move_toward(now, goal, far)
	h.path = way(s)
	h.merge(point(s, h.path, h.at), true)


## Before a siege's first step, and while knocked out.
static func home(s: Dictionary) -> void:
	s.hero.at = POST[s.heroId]
	s.hero.path = way(s)
	s.hero.merge(point(s, s.hero.path, s.hero.at), true)


static func _goal(s: Dictionary, foes: Array) -> Dictionary:
	var post := { "path": way(s), "at": POST[s.heroId] }
	if resting(s): return post
	if s.hero.get("order"): return s.hero.order
	if foes.is_empty(): return post
	var next: Dictionary = foes.reduce(func(a, b): return b if b.y < a.y else a)
	if s.heroId == "tallow":  # to the front of the wave
		if foes.any(func(e): return e.blocked): return { "path": way(s), "at": at(s) }
		var on: float = J.nn(next.get("path"), 0.0)
		return { "path": on, "at": _beside(s, on, clampf(next.y, 3.0, LIMIT)) }
	# to where the toughest enemy can be hit, behind the first turret or Trap and away from the next enemy
	var top := clampf(minf(front(s) - BEHIND, next.y - AWAY), post.at, LIMIT)
	var prey := _prey(s, foes)
	var big: Dictionary = Siege.ep(s, prey)
	if at(s) <= top and RealmMap.gap(big, s.hero, Num.N.laneWidth) <= LOB: return { "path": way(s), "at": at(s) }
	var path: float = J.nn(prey.get("path"), 0.0)
	var l: float = post.at
	while l < top and RealmMap.gap(big, point(s, path, l), Num.N.laneWidth) > LOB * 0.9: l += 1.0
	return { "path": path, "at": minf(l, top) }


## The enemy Brask hunts: the toughest one, until it falls or a boss comes. If he changed his mind with every hit, he would walk to and fro.
static func _prey(s: Dictionary, foes: Array) -> Dictionary:
	var now = J.find(foes, func(e): return e.id == s.hero.get("prey", -1.0))
	var boss = J.find(foes, func(e): return J.t(e.get("boss")))
	if now == null or (boss != null and not now.get("boss")):
		now = boss if boss != null else toughest(foes)
		s.hero.prey = now.id
	return now


static func toughest(foes: Array) -> Dictionary:
	return foes.reduce(func(a, b): return b if b.hp > a.hp else a)


## How far up the road the first turret or Trap stands.
static func front(s: Dictionary) -> float:
	var m: Dictionary = RealmMap.map_of(s.realm)
	var places: Array = m.padAt + m.lockedAt + m.offAt
	var out := 0.0
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: out = maxf(out, places[s.padIds[i]].at)
	return out


# ---------------- the tick ----------------
static func tick(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	if h.homeUntil >= s.t: return home(s)
	if h.hp <= 0.0:
		Siege.note_ko(s)
		h.homeUntil = 1000000000000.0
		h.rest = false
		h.out = (Num.N.braskOutWaves if s.heroId == "brask" else Num.N.heroOutWaves) + (1.0 if Siege.has_line(s, "Iron Will") else 0.0)
		s.fx.append({ "e": "hero", "what": "home" })
		return
	if resting(s):
		if at(s) <= POST[s.heroId]: h.hp = minf(h.max, h.hp + h.max * REST * dt)
		if h.hp >= h.max * RESTED: h.rest = false
	elif h.hp < h.max * TIRED:
		h.rest = true
		s.fx.append({ "e": "hero", "what": "tired" })
	var foes := Siege.live(s)
	if resting(s) or h.swing >= STILL: _walk(s, _goal(s, foes), SPEED[s.heroId] * (1.4 if resting(s) else 1.0) * dt)
	h.swing += dt
	if s.heroId == "brask": _brask(s, foes, dt)
	else: _tallis(s, foes)


static func _power(s: Dictionary, e: Dictionary) -> float:
	var hook: bool = Siege.stacks(s, e, "drag") > 0.0 and s.slots.any(func(tu): return J.t(J.arr(J.g(tu, "equips")).any(func(q): return J.t(Siege.fx_of(s, q.name).get("heroVsDrag")))))
	return s.eff.heroDmg * (s.heroBoost if s.heroBoostUntil > s.t else 1.0) * (1.45 if hook else 1.0)


## Tallis: every sweep hits and Soaks all enemies around him.
static func _tallis(s: Dictionary, foes: Array) -> void:
	var h: Dictionary = s.hero
	if has(s, "tallow", 4):  # Breakwater
		for e in foes: if e.blocked: Siege.apply(s, e, "drag", 2.0, -6.0)
	if h.swing < Num.N.heroSwing: return
	var hit := foes.filter(func(e): return Siege.near(s, e, Num.N.heroReach))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	for e in hit:
		Siege.damage(s, e, Num.N.heroDmg * _power(s, e))
		Siege.apply(s, e, "soak", 2.0 + s.eff.heroSoak, -1.0)
	if has(s, "tallow", 3) and fmod(h.sweeps, 3.0) == 0.0:  # Riptide Hook
		for e in hit: Siege.apply(s, e, "undertow", 2.0, -1.0)
	hit.sort_custom(func(a, b): return RealmMap.gap(Siege.ep(s, a), h, Num.N.laneWidth) < RealmMap.gap(Siege.ep(s, b), h, Num.N.laneWidth))
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	while h.soaks >= 20.0:  # Lantern Wake
		h.soaks -= 20.0
		Siege.gain_affinity(s, 1.0)


## Brask: lobs molten glass at the toughest enemy he can reach, harder with each hit in a row on the same one.
static func _brask(s: Dictionary, foes: Array, dt: float) -> void:
	var h: Dictionary = s.hero
	for e in foes:
		if Siege.near(s, e, 5.0): h.hp -= e.atk * dt
		if e.get("boss") and e.hp < e.max * 0.5 and not h.get("core") and has(s, "brask", 5):  # Molten Core
			h.core = true
			Siege.apply(s, e, "burn", 10.0, -7.0)
	h.rain = h.get("rain", 0.0) + dt
	if h.swing < Num.N.braskSwing: return
	var near := foes.filter(func(e): return e.y < 97.0 and Siege.near(s, e, LOB))
	if near.is_empty(): return
	h.swing = 0.0
	var prey = J.find(near, func(e): return e.id == h.get("prey", -1.0))
	var target: Dictionary = prey if prey != null else toughest(near)
	var f: Dictionary = s.heroFocus
	f.n = minf(10.0, f.n + 1.0) if f.id == target.id else 0.0
	f.id = target.id
	f.lobs += 1.0
	var tempered: bool = fmod(f.lobs, 5.0) == 0.0
	var lob: float = Num.N.braskDmg * (1.0 + 0.1 * f.n) * (3.0 if tempered else 1.0) * (1.0 + h.get("glass", 0.0))
	h.glass = 0.0
	var p := Siege.ep(s, target)
	s.fx.append({ "e": "shot", "slot": -1.0, "x": p.x, "y": p.y, "id": target.id, "big": tempered })
	Siege.damage(s, target, lob * _power(s, target), 1.0, tempered)
	Siege.apply(s, target, "burn", 1.0, -4.0)
	if s.eff.heroSoak: Siege.apply(s, target, "soak", s.eff.heroSoak, -5.0)  # Keeper's Lamp
	h.sweeps += 1.0
	if has(s, "brask", 2) and h.rain >= 15.0:  # Glass Rain
		var by := foes.filter(func(e): return not e.dead and e.id != target.id and RealmMap.gap(Siege.ep(s, e), p, Num.N.laneWidth) <= SHARD_R)
		if by.is_empty(): return
		h.rain = 0.0
		for e in by.slice(0, int(SHARDS)):
			var q := Siege.ep(s, e)
			s.fx.append({ "e": "shard", "x": p.x, "y": p.y, "x2": q.x, "y2": q.y, "id": e.id })
			Siege.damage(s, e, Num.N.braskDmg * 0.5 * _power(s, e))


# ---------------- powers that act elsewhere ----------------
## Moorings: the turret nearest to Tallis, if he stands close to it.
static func moored(s: Dictionary) -> int:
	if not has(s, "tallow", 2) or not here(s) or resting(s): return -1
	var best := -1
	var far := MOOR
	for i in s.slots.size():
		if s.slots[i] == null: continue
		var gap := RealmMap.gap(Siege.pad_at(s, i), s.hero, Num.N.laneWidth)
		if gap <= far:
			far = gap
			best = i
	return best


## Spotter: turrets hit Brask's target harder.
static func spotted(s: Dictionary, e: Dictionary) -> bool:
	return e.id == s.heroFocus.id and has(s, "brask", 3) and here(s)


## Annealing: a card that cost 4 or more heats the next lob.
static func played(s: Dictionary, cost: float) -> void:
	if cost >= 4.0 and has(s, "brask", 4): s.hero.glass = 0.5 * cost


## Last Tide: once a siege, when the fortress would fall. Tallis is knocked out by it.
static func last_tide(s: Dictionary) -> bool:
	if s.hero.get("tide") or not has(s, "tallow", 5) or not here(s): return false
	s.hero.tide = true
	for e in Siege.live(s): Siege.apply(s, e, "undertow", 100.0, -1.0)
	s.fort.hp = s.fort.max * 0.3
	s.hero.hp = 0.0
	s.fx.append({ "e": "say", "title": "Last Tide", "text": "Tallis drags every enemy back" })
	return true
