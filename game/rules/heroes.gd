class_name Heroes
## How a hero moves, fights and ranks up. Where a hero stands is measured like an enemy: which road, and how much of it (0..100) is
## left to the walls. Each hero has a habit of their own; a place the player chose comes before it.

const LIMIT := 60.0  ## how far up the road a hero goes: to the middle of the map, where the first turrets on the road stand, or just before one of those
const POST := { "tallow": 10.0, "brask": 6.0, "garrow": 8.0, "vesper": 7.0, "pell": 11.0, "nye": 9.0, "odile": 7.0, "marl": 8.0, "dace": 6.0, "linnet": 7.0, "wren": 4.0, "edda": 7.0, "halla": 7.0 }  ## where a hero waits, before the gate
const SPEED := { "tallow": 9.0, "brask": 10.0, "garrow": 12.0, "vesper": 6.0, "pell": 13.0, "nye": 8.0, "odile": 8.0, "marl": 12.0, "dace": 11.0, "linnet": 9.0, "wren": 8.0, "edda": 9.0, "halla": 9.0 }
const HEALTH := { "tallow": 1.0, "brask": 0.6, "garrow": 0.6, "vesper": 0.6, "pell": 0.7, "nye": 0.8, "odile": 0.6, "marl": 1.0, "dace": 0.7, "linnet": 0.6, "wren": 0.5, "edda": 0.8, "halla": 0.7 }  ## times the health every hero starts from
const DAMAGE := { "garrow": 70.0, "vesper": 16.0, "pell": 26.0, "nye": 10.0, "marl": 0.0, "odile": 0.0, "dace": 16.0, "linnet": 18.0, "wren": 40.0, "edda": 14.0, "halla": 18.0 }
const SWING := { "garrow": 4.0, "vesper": 3.0, "pell": 0.6, "nye": 1.5, "odile": 1.0, "marl": 1.0, "dace": 1.2, "linnet": 2.5, "wren": 1.8, "edda": 2.0, "halla": 2.0 }  ## seconds between two attacks
const MANA := { "tallow": 8.0, "brask": 7.0, "garrow": 7.0, "vesper": 5.0, "pell": 10.0, "nye": 6.0, "odile": 8.0, "marl": 6.0, "dace": 7.0, "linnet": 6.0, "wren": 7.0, "edda": 9.0, "halla": 7.0 }  ## seconds of battle for 1 mana
const HOLDS := { "tallow": 3.0, "pell": 1.0 }  ## how many enemies a hero stops
const BEHIND_IT := ["brask", "vesper", "nye", "odile", "dace", "linnet", "edda", "halla"]  ## who stands behind a turret on the road; the others stand before it
const LATER := ["odile", "marl", "dace", "linnet", "wren", "edda", "halla"]  ## how these fight is in landless.gd, and Halla in coldharrow.gd
const PURSE := 6.0  ## the most mana a hero saves up
const TIRED := 0.3  ## a hero with less health than this turns into a light and goes home to rest
const RESTED := 0.8  ## and comes back with this much
const REST := 0.05  ## share of the health that comes back each second of rest
const HOMEWARD := 1.4  ## how much faster than on foot they get there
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
const WIDER := 3.0  ## Pierce, for a hero who hits all around
const CHARGES := 5  ## how many charges Garrow keeps on the road
const FUSE := 3.0  ## how close an enemy comes before a charge goes off
const BLAST := 12.0
const TOLL := 20.0  ## how far Vesper's bell is heard
const ECHO := 0.3
const UP_AGAIN := 6.0  ## seconds until Pell gets up
const FALL_COST := 0.04
const TENDS := 16.0  ## how close to Nye the turrets are that Nye looks after
const HAND := ["draw", "shift", "hazard", "copy", "mana", "nextDisc", "discountRand", "gainAff", "spendAff", "perAff", "seek", "recall", "dig", "spare", "gauge", "fuse", "ripenHand", "fallow", "perRip", "tinker", "stoke", "fuelPyre", "rot", "revive", "search", "lookKeep", "choose", "allIn", "chainStart", "echoNext", "toll", "lastMore", "muster"]  ## what a spell does to your hand, deck or mana: no hero can do that for you
const GEAR := ["on", "rate", "mult", "pierce", "crit4", "vsDragged", "vsSoaked", "vsBurn", "vsThorned", "undertowFirst", "giveGrow", "hpAdd"]  ## what an equip can do for a hero

## What each rank takes: enemies Soaked for Tallis, bosses defeated for Brask, enemies hit by charges for Garrow, spells cast for
## Vesper, times Pell got up, enemies stopped by Nye's hedge, shots of Odile's clockwork, turrets Marl brought back to full health,
## cards Dace threw, Linnet's flasks, strikes of Wren's falcon, waves called early for Edda.
const RANKS := { "tallow": [0.0, 500.0, 3000.0, 15000.0, 60000.0], "brask": [0.0, 10.0, 45.0, 200.0, 600.0], "garrow": [0.0, 50.0, 270.0, 1100.0, 3200.0],
	"vesper": [0.0, 80.0, 420.0, 1700.0, 5000.0], "pell": [0.0, 4.0, 20.0, 80.0, 250.0], "nye": [0.0, 25.0, 130.0, 500.0, 1600.0],
	"odile": [0.0, 2500.0, 10000.0, 40000.0, 120000.0], "marl": [0.0, 10.0, 50.0, 200.0, 600.0], "dace": [0.0, 60.0, 300.0, 1200.0, 3600.0],
	"linnet": [0.0, 600.0, 3000.0, 12000.0, 38000.0], "wren": [0.0, 1400.0, 6000.0, 26000.0, 80000.0], "edda": [0.0, 80.0, 350.0, 1500.0, 5000.0], "halla": [0.0, 40.0, 200.0, 800.0, 2400.0] }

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
	var what: String = { "tallow": "Soaked", "brask": "bosses", "garrow": "blasted", "vesper": "spells", "pell": "times up", "nye": "stopped", "odile": "shots",
		"marl": "mended", "dace": "thrown", "linnet": "flasks", "wren": "strikes", "edda": "early waves", "halla": "shattered" }[id]
	return "Highest rank" if r >= RANKS[id].size() else "%s / %s %s" % [Look.short(done), Look.short(RANKS[id][r]), what]


## The damage of one hit, before anything about the enemy.
static func attack(s: Dictionary) -> float:
	return _base(s.heroId) * s.mult * s.eff.heroDmg * (s.heroBoost if s.heroBoostUntil > s.t else 1.0) * gear(s).dmg * Siege.gm(s.hero.get("grow", 0.0)) * (_risen(s) if s.heroId == "pell" else 1.0)


static func _base(id: String) -> float:
	return DAMAGE[id] if DAMAGE.has(id) else Num.N.braskDmg if id == "brask" else Num.N.heroDmg


static func has(s: Dictionary, id: String, at: int) -> bool:
	return s.hero.on and s.heroId == id and not Siege.one_pace and rank(s) >= at


# ---------------- where they go ----------------
## On the map. A hero who rests or is knocked out is a light inside the fortress: nothing reaches them there, and they reach nothing.
static func here(s: Dictionary) -> bool:
	return s.hero.on and s.hero.homeUntil < s.t and s.hero.hp > 0.0 and not resting(s)


## How far a hero in the fortress is with healing (0..1), and what is left in words: seconds of rest, or waves after a knockout. Empty for a hero on the map.
static func healing(s: Dictionary) -> Dictionary:
	var h: Dictionary = s.hero
	if not h.on or here(s) or h.get("fell"): return {}
	if h.hp > 0.0 and resting(s):
		var from: float = h.get("tiredAt", 0.0)
		var left: float = maxf(0.0, h.max * RESTED - h.hp) / (h.max * REST) + maxf(0.0, at(s) - POST[s.heroId]) / (SPEED[s.heroId] * HOMEWARD)
		return { "part": clampf((h.hp - from) / maxf(0.01, h.max * RESTED - from), 0.0, 1.0), "left": "%ds" % maxi(1, ceili(left)) }
	var all: float = maxf(h.out, h.get("outs", h.out))
	var missed: float = h.get("outFrom", 0.0)  # the wave they fell in had begun
	return { "part": clampf((all - h.out + Siege.road_done(s) - missed) / maxf(0.01, all - missed), 0.0, 1.0), "left": "Next wave" if h.out <= 1.0 else "%d waves" % int(h.out) }


static func resting(s: Dictionary) -> bool:
	return J.t(s.hero.get("rest"))


## How many enemies the hero holds.
static func holds(s: Dictionary) -> float:
	return 0.0 if resting(s) else 6.0 if has(s, "tallow", 4) else HOLDS.get(s.heroId, 0.0)


static func at(s: Dictionary) -> float:
	return s.hero.get("at", POST[s.heroId])


static func way(s: Dictionary) -> float:
	return s.hero.get("path", 0.0)


static func point(s: Dictionary, path: float, left: float) -> Dictionary:
	return RealmMap.point_at(RealmMap.map_of(s.realm).paths[path], left, 0.0, Num.N.laneWidth)


## Sends the hero to a place on the road, to stay there.
static func send(s: Dictionary, path: float, left: float) -> void:
	s.hero.order = { "path": path, "at": _beside(s, path, clampf(left, 3.0, LIMIT)) }
	if s.heroId != "nye" or not s.hero.get("hedge"): return
	if has(s, "nye", 4): s.hero.cuttings = s.hero.get("cuttings", []) + [J.mix([s.hero.hedge, { "left": 3.0 }])]
	s.hero.hedge = null


## Not where a turret stands on the road, but next to it: on the side the enemies come from, or behind it.
static func _beside(s: Dictionary, path: float, left: float, side := -1.0 if BEHIND_IT.has(s.heroId) else 1.0) -> float:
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
	if s.heroId == "nye" and s.hero.get("hedge"): return { "path": s.hero.hedge.path, "at": maxf(3.0, s.hero.hedge.at - 4.0) }
	if s.heroId == "garrow": return _garrow_goal(s, foes)
	if LATER.has(s.heroId): return Landless.goal(s, foes)
	if foes.is_empty(): return post
	var next: Dictionary = foes.reduce(func(a, b): return b if b.y < a.y else a)
	if s.heroId == "nye": return { "path": J.nn(next.get("path"), 0.0), "at": _beside(s, J.nn(next.get("path"), 0.0), clampf(front(s) + 6.0, 20.0, LIMIT)) }
	if s.heroId == "vesper": return _vesper_goal(s, foes, next)
	if HOLDS.has(s.heroId):  # to the front of the wave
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
	if s.heroId == "garrow":
		_last_fuse(s, Siege.live(s))
		_fuses(s, Siege.live(s))
	if h.homeUntil >= s.t:
		if s.heroId != "pell": home(s)
		return
	if h.hp <= 0.0 and s.heroId == "pell" and h.get("fell"): _get_up(s)
	if h.hp <= 0.0:
		Siege.note_ko(s)
		if s.heroId == "pell": return _pell_falls(s)
		h.homeUntil = 1000000000000.0
		h.rest = false
		h.grow = 0.0
		h.out = (Num.N.braskOutWaves if s.heroId == "brask" else Num.N.heroOutWaves) + (1.0 if Siege.has_line(s, "Iron Will") else 0.0)
		h.outs = h.out
		h.outFrom = Siege.road_done(s)
		h.erase("clock")
		s.fx.append({ "e": "hero", "what": "home" })
		return
	if resting(s):
		_walk(s, _goal(s, []), SPEED[s.heroId] * HOMEWARD * dt)
		if at(s) <= POST[s.heroId]: h.hp = minf(h.max, h.hp + h.max * REST * dt)
		if h.hp < h.max * RESTED: return
		h.rest = false
		s.fx.append({ "e": "hero", "what": "back" })
	elif h.hp < h.max * TIRED and s.heroId != "pell":
		h.rest = true
		h.tiredAt = h.hp
		h.works = false
		h.erase("clock")
		s.fx.append({ "e": "hero", "what": "tired" })
		return
	var foes := Siege.live(s)
	if h.swing >= STILL: _walk(s, _goal(s, foes), SPEED[s.heroId] * dt)
	var g := gear(s)
	h.swing += dt * g.rate
	match s.heroId:
		"brask": _brask(s, foes, dt, g)
		"garrow": _garrow(s, foes, dt, g)
		"vesper": _vesper(s, foes, dt, g)
		"pell": _pell(s, foes, g)
		"nye": _nye(s, foes, dt, g)
		"tallow": _tallis(s, foes, g)
		_: Landless.tick(s, foes, dt, g)
	_cast(s, foes, dt)


static func _power(s: Dictionary, e: Dictionary) -> float:
	var hook: bool = Siege.stacks(s, e, "drag") > 0.0 and s.slots.any(func(tu): return J.t(J.arr(J.g(tu, "equips")).any(func(q): return J.t(Siege.fx_of(s, q.name).get("heroVsDrag")))))
	return s.eff.heroDmg * (s.heroBoost if s.heroBoostUntil > s.t else 1.0) * (1.45 if hook else 1.0)


# ---------------- what a hero carries ----------------
## Can a hero cast this spell alone? Only what happens on the map: a hero can't draw, pay or choose for you.
static func can_cast(name: String) -> bool:
	var fx = Cards.FX.get(name)
	return fx != null and fx.k == "spell" and not J.eq(Cards.CARD[name].cost, "X") and not HAND.any(func(k): return fx.has(k))


## Does this equip do anything for a hero?
static func can_wear(name: String) -> bool:
	var fx = Cards.FX.get(name)
	return fx != null and fx.k == "equip" and GEAR.any(func(k): return fx.has(k))


## Which of the hero's rows a card goes in: "spell", "equip" or none.
static func fits(name: String) -> String:
	return "spell" if can_cast(name) else "equip" if can_wear(name) else ""


## One spell and one equip for each rank.
static func slots(rank_: int) -> int:
	return rank_


## A new castle's hero takes their cards along.
static func pack(s: Dictionary, names: Array) -> void:
	s.hero.book = names.filter(func(n): return fits(n) == "spell")
	s.hero.gear = names.filter(func(n): return fits(n) == "equip").map(func(n): return { "name": n })
	s.hero.mana = 0.0
	s.hero.turn = 0.0
	var tough := 1.0
	for q in s.hero.gear: tough += J.nn(Siege.fx_of(s, q.name).get("hpAdd"), 0.0)
	s.hero.max *= tough
	s.hero.hp = s.hero.max
	for q in s.hero.gear: s.hero.grow = s.hero.get("grow", 0.0) + J.nn(Siege.fx_of(s, q.name).get("growNow"), 0.0)


## The names of the spells and equips the hero took along.
static func carried(s: Dictionary) -> Array:
	return s.hero.get("book", []) + s.hero.get("gear", []).map(func(q): return q.name)


## What the equips add up to, in the same numbers as on a Trap.
static func gear(s: Dictionary) -> Dictionary:
	return Siege.gear_of(s, s.hero)


## Pays for the next spell of the row and casts it, once there is something for it to do.
static func _cast(s: Dictionary, foes: Array, dt: float) -> void:
	var h: Dictionary = s.hero
	if not h.get("book") or foes.is_empty(): return
	h.mana = minf(PURSE, h.get("mana", 0.0) + dt / MANA[s.heroId])
	if h.mana < 1.0 or foes.all(func(e): return e.y > 88.0): return
	for i in h.book.size():
		var at := int(fposmod(h.get("turn", 0.0) + i, h.book.size()))
		var name: String = h.book[at]
		if not _worthwhile(s, name): continue
		var cost := maxf(1.0, Siege.cost_n(s, name))
		if h.mana < cost: return  # saves up for this one
		h.mana -= cost
		h.turn = fmod(at + 1.0, h.book.size())
		s.fx.append({ "e": "hero", "what": "cast", "name": name })
		Siege.mini_(s, name, 1.0, -0.1 * (at + 1.0))
		s.src = "hero"
		return


static func _worthwhile(s: Dictionary, name: String) -> bool:
	var fx: Dictionary = Siege.fx_of(s, name)
	if not Siege.castable(s, { "name": name }, fx): return false
	if fx.get("field") or fx.get("next"): return not Siege.is_lasting(s, name)
	if fx.get("horn"): return s.hornUntil <= s.t
	if fx.get("line"): return s.fires.is_empty()
	if fx.get("dmg") or fx.get("on") or fx.get("rain") or fx.get("match"): return true
	if fx.get("towerRepair") or fx.get("repair") or fx.get("shield"):
		return s.fort.hp < s.fort.max * 0.95 or s.slots.any(func(t): return t != null and t.hp < t.max * 0.8)
	return true


## A hero hits one enemy: damage, then the statuses of the equips.
static func _hit(s: Dictionary, e: Dictionary, base: float, g: Dictionary) -> void:
	var crit: bool = g.critEvery and fmod(s.hero.get("hits", 0.0), g.critEvery) == 0.0
	Siege.damage(s, e, base * _power(s, e) * _worth(s, e, g) * (g.critMult * 0.5 if crit else 1.0), 1.0, crit)
	_marks(s, e, g)


static func _worth(s: Dictionary, e: Dictionary, g: Dictionary) -> float:
	return g.dmg * Siege.gear_vs(s, e, g) * Siege.gm(s.hero.get("grow", 0.0))


static func _marks(s: Dictionary, e: Dictionary, g: Dictionary) -> void:
	for k in g.on: Siege.apply(s, e, k, g.on[k], -8.0)


## Counts an attack, and drags back the first enemies it hits.
static func _swung(s: Dictionary, hit: Array, g: Dictionary) -> void:
	s.hero.hits = s.hero.get("hits", 0.0) + 1.0
	for e in hit.slice(0, int(g.under)): Siege.apply(s, e, "undertow", 1.0, -8.0)


## Pierce, for a hero who hits one enemy: the ones beside it.
static func _behind(s: Dictionary, foes: Array, first: Dictionary, g: Dictionary) -> Array:
	if not g.reach: return []
	var at := Siege.ep(s, first)
	return foes.filter(func(e): return not e.dead and e.id != first.id and RealmMap.gap(Siege.ep(s, e), at, Num.N.laneWidth) <= 8.0).slice(0, int(g.reach) * 2)


## Enemies who reach a hero who doesn't hold them hurt that hero in passing.
static func _pressed(s: Dictionary, foes: Array, dt: float) -> void:
	for e in foes:
		if Siege.near(s, e, 5.0) and not e.blocked: s.hero.hp -= e.atk * dt  # one who was stopped strikes already


# ---------------- how each of them fights ----------------
## Tallis: every sweep hits and Soaks all enemies around him.
static func _tallis(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if has(s, "tallow", 4):  # Breakwater
		for e in foes: if e.blocked: Siege.apply(s, e, "drag", 2.0, -6.0)
	if h.swing < Num.N.heroSwing: return
	var hit := foes.filter(func(e): return Siege.near(s, e, Num.N.heroReach + g.reach * WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var first: Dictionary = hit.reduce(func(a, b): return b if RealmMap.gap(Siege.ep(s, b), h, Num.N.laneWidth) < RealmMap.gap(Siege.ep(s, a), h, Num.N.laneWidth) else a)
	s.fx.append({ "e": "hero", "what": "sweep", "id": first.id })
	_swung(s, hit, g)
	for e in hit:
		_hit(s, e, Num.N.heroDmg, g)
		Siege.apply(s, e, "soak", 2.0 + s.eff.heroSoak, -1.0)
	if has(s, "tallow", 3) and fmod(h.sweeps, 3.0) == 0.0:  # Riptide Hook
		for e in hit: Siege.apply(s, e, "undertow", 2.0, -1.0)
	while h.soaks >= 20.0:  # Lantern Wake
		h.soaks -= 20.0
		Siege.gain_affinity(s, 1.0)


## Brask: lobs molten glass at the toughest enemy he can reach, harder with each hit in a row on the same one.
static func _brask(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	for e in foes:
		if Siege.near(s, e, 5.0) and not e.blocked: h.hp -= e.atk * dt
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
	_swung(s, [target], g)
	if g.critEvery and fmod(h.hits, g.critEvery) == 0.0: lob *= g.critMult
	Siege.damage(s, target, lob * _power(s, target) * _worth(s, target, g), 1.0, tempered)
	_marks(s, target, g)
	for e in _behind(s, foes, target, g): _hit(s, e, lob * 0.5, g)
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
			_hit(s, e, Num.N.braskDmg * 0.5, g)


## Garrow walks ahead of the wave to the next Trap, or to the first turret, and lays the charges there.
static func _garrow_goal(s: Dictionary, foes: Array) -> Dictionary:
	var next: float = 100.0
	var path := way(s)
	for e in foes:
		if e.y < next:
			next = e.y
			path = J.nn(e.get("path"), 0.0)
	var spot := clampf(front(s), 20.0, LIMIT)
	for f in Siege.forts(s):
		if Siege.is_monument(s, f[0].card.name): continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[f[1]]]:
			if stop.path == path and stop.at < next - AWAY: spot = clampf(stop.at, 12.0, LIMIT)
	return { "path": path, "at": clampf(minf(spot, next - AWAY), POST.garrow, LIMIT) }


static func charges(s: Dictionary) -> Array:
	return J.dflt(s.hero, "charges", [])


static func _garrow(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	_pressed(s, foes, dt)
	if h.swing >= SWING.garrow and charges(s).size() < CHARGES and not foes.any(func(e): return Siege.near(s, e, AWAY * 0.7)):
		var goal := _goal(s, foes)
		if absf(at(s) - goal.at) < 2.0:
			h.swing = 0.0
			lay(s, way(s), at(s) + [5.0, 2.0, 8.0, -1.0, 11.0][charges(s).size()])
			s.fx.append({ "e": "hero", "what": "lay" })


static func lay(s: Dictionary, path: float, left: float) -> void:
	var c := { "path": path, "at": clampf(left, 4.0, LIMIT + 8.0) }
	c.merge(point(s, path, c.at))
	charges(s).append(c)


## Charges lie on the road also while Garrow is away. One goes off when an enemy steps on it.
static func _fuses(s: Dictionary, foes: Array) -> void:
	var all := charges(s)
	if all.is_empty(): return
	var g := gear(s)
	var i := 0
	while i < all.size():
		var c: Dictionary = all[i]
		if foes.any(func(e): return not e.dead and RealmMap.gap(Siege.ep(s, e), c, Num.N.laneWidth) <= FUSE * 2.0):
			all.remove_at(i)
			blast(s, foes, c, g, 1.0)
			i = 0
		else: i += 1


static func blast(s: Dictionary, foes: Array, c: Dictionary, g: Dictionary, times: float) -> void:
	s.fx.append({ "e": "blast", "x": c.x, "y": c.y })
	var hit := foes.filter(func(e): return not e.dead and RealmMap.gap(Siege.ep(s, e), c, Num.N.laneWidth) <= BLAST + g.reach * WIDER)
	_swung(s, hit, g)
	var more := _powder(s, c) if has(s, "garrow", 2) else {}
	for e in hit:
		_hit(s, e, DAMAGE.garrow * times, g)
		for k in more: Siege.apply(s, e, k, more[k], -9.0)
		did(s, "garrow")
	if not has(s, "garrow", 4): return
	var all := charges(s)  # Chain Blast
	for i in all.size():
		if RealmMap.gap(all[i], c, Num.N.laneWidth) <= BLAST: return blast(s, foes, all.pop_at(i), g, times * 1.25)


## Packed Powder: the statuses of the Trap a charge lies beside.
static func _powder(s: Dictionary, c: Dictionary) -> Dictionary:
	for f in Siege.forts(s):
		if not Siege.trap_on(f[0]) or Siege.is_monument(s, f[0].card.name) or RealmMap.gap(Siege.pad_at(s, f[1]), c, Num.N.laneWidth) > BLAST: continue
		var on: Dictionary = Siege.fort_hits(s, f[0]).on.duplicate()
		on.merge(J.nn(Siege.fx_of(s, f[0].card.name).get("burstOn"), {}))
		if on: return on
	return {}


## Last Fuse: once a castle, when a boss comes to the middle of the road.
static func _last_fuse(s: Dictionary, foes: Array) -> void:
	if s.hero.get("fuse") or not has(s, "garrow", 5) or not foes.any(func(e): return e.get("boss") and e.y <= 50.0): return
	s.hero.fuse = true
	var g := gear(s)
	for c in charges(s).duplicate():
		charges(s).erase(c)
		blast(s, foes, c, g, 3.0)
	for f in Siege.forts(s):
		if Siege.trap_on(f[0]) and Siege.bursts(Siege.fx_of(s, f[0].card.name)):
			f[0].armed = true
			f[0].triple = true
	s.trapsArmed = true
	s.fx.append({ "e": "say", "title": "Last Fuse", "text": "Every charge and Burst Trap goes off" })


## Vesper stands where the bell reaches most enemies, behind the first turret and out of their reach, and moves on only when none hear it.
static func _vesper_goal(s: Dictionary, foes: Array, next: Dictionary) -> Dictionary:
	var stay := { "path": way(s), "at": at(s) }
	if next.y > 85.0: return { "path": way(s), "at": maxf(at(s), POST.vesper) }
	if foes.any(func(e): return Siege.near(s, e, TOLL * 0.8)) and not foes.any(func(e): return Siege.near(s, e, 6.0)): return stay
	var path: float = J.nn(next.get("path"), 0.0)
	return { "path": path, "at": clampf(minf(front(s) + 4.0, next.y - 8.0), 5.0, LIMIT) }


static func _vesper(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	_pressed(s, foes, dt)
	if not h.get("ninth") and h.get("last") and has(s, "vesper", 5):  # The Ninth Bell
		if foes.any(func(e): return e.get("boss") and Siege.near(s, e, TOLL)):
			h.ninth = true
			for it in h.last.duplicate(): _ring(s, it[0], it[1], true)
			s.fx.append({ "e": "say", "title": "The Ninth Bell", "text": "Your last 3 aimed spells land around Vesper" })
	if h.swing < SWING.vesper: return
	var hit := foes.filter(func(e): return Siege.near(s, e, TOLL + g.reach * WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	_swung(s, hit, g)
	for e in hit:
		_hit(s, e, DAMAGE.vesper, g)
		if has(s, "vesper", 2): Siege.apply(s, e, "drag", 1.0, -6.0)  # Low Bell


## You cast a spell: Vesper counts it, and an aimed one lands around Vesper too.
static func spell(s: Dictionary, name: String, pow_: float) -> void:
	if Siege.one_pace or not s.hero.on: return
	did(s, "vesper")
	if s.heroId != "vesper": return
	var h: Dictionary = s.hero
	h.told = h.get("told", 0.0) + 1.0
	if Siege.spell_aim(name) != "area": return
	h.last = (J.dflt(h, "last", []) + [[name, pow_]]).slice(-3)
	if not here(s): return
	var full: bool = fmod(h.told, 5.0) == 0.0 and has(s, "vesper", 4)
	_ring(s, name, pow_ * (1.0 if full else ECHO), has(s, "vesper", 3))


static func _ring(s: Dictionary, name: String, pow_: float, statuses: bool) -> void:
	var fx: Dictionary = Siege.fx_of(s, name)
	var only := { "k": "spell" }
	for k in ["front", "nearest", "dmg", "vsSoaked", "perStack", "perAff", "perGrow", "rain", "vsBurning"]:
		if fx.has(k): only[k] = fx[k]
	if statuses and fx.has("on"): only.on = fx.on
	if fx.has("rain") and not statuses: only.rain = J.mix([fx.rain, { "soak": null }])
	var was := [s.src, s.srcCard, Siege.cur_aim, s.chain]
	s.src = "spell:" + name
	s.srcCard = name
	Siege.cur_aim = { "x": s.hero.x, "y": s.hero.y }
	s.chain = 0.0
	Siege.cast_spell(s, { "uid": -0.9, "name": name, "disc": 0.0, "vanish": true }, only, Siege.cost_n(s, name), pow_)
	s.src = was[0]
	s.srcCard = was[1]
	Siege.cur_aim = was[2]
	s.chain = was[3]
	s.fx.append({ "e": "hero", "what": "sweep" })


## Resonance: once a wave, a spell that would break the Chain doesn't.
static func keeps_chain(s: Dictionary) -> bool:
	if not has(s, "vesper", 1) or not here(s) or s.hero.get("reso", -1.0) == s.wave: return false
	s.hero.reso = s.wave
	return true


## Pell hits 20% harder for each time they got up.
static func _risen(s: Dictionary) -> float:
	return 1.0 + 0.2 * s.hero.get("risen", 0.0)


static func _pell(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < SWING.pell: return
	var near := foes.filter(func(e): return Siege.near(s, e, Num.N.heroReach))
	if near.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var now = J.find(near, func(e): return e.blocked)
	var foe: Dictionary = now if now != null else near.reduce(func(a, b): return b if b.y < a.y else a)
	s.fx.append({ "e": "hero", "what": "sweep", "id": foe.id })
	_swung(s, [foe], g)
	for e in [foe] + _behind(s, foes, foe, g):
		_hit(s, e, DAMAGE.pell * _risen(s), g)


## A card brings the hero back at full health; Pell gets up as after any fall.
static func heal(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.get("fell"): return _get_up(s)
	h.hp = h.max
	h.rest = false


static func _pell_falls(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	h.homeUntil = s.t + UP_AGAIN
	h.fell = true
	h.falls = h.get("falls", 0.0) + 1.0
	var cost: float = s.fort.max * FALL_COST
	if has(s, "pell", 3):  # House Silver
		var paid := minf(cost, s.fort.shield)
		s.fort.shield -= paid
		cost -= paid
	s.fort.hp = maxf(1.0, s.fort.hp - cost)  # a fall never ends the castle
	if h.falls <= 2.0 and has(s, "pell", 1): Siege.gain_mana(s, 1.0)  # At Your Service
	var foe = J.find(Siege.live(s), func(e): return e.blocked)
	if foe != null:
		h.grudge = foe.id
		if foe.get("boss") and not foe.get("dismissed") and has(s, "pell", 5):  # Dismissed
			foe.dismissed = true
			foe.hp -= foe.max * 0.1
	s.fx.append({ "e": "hero", "what": "falls" })


static func _get_up(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	h.fell = false
	h.homeUntil = -1.0
	h.hp = h.max
	h.risen = h.get("risen", 0.0) + 1.0
	did(s, "pell")
	s.fx.append({ "e": "hero", "what": "up" })


## Nye raises a hedge across the road where they stand and looks after it from behind.
static func _nye(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	_pressed(s, foes, dt)
	var hedge = h.get("hedge")
	if hedge:
		if absf(at(s) - hedge.at) < 10.0 and way(s) == hedge.path: hedge.hp = minf(hedge.max, hedge.hp + hedge.max * 0.02 * dt)
		if not h.get("old") and has(s, "nye", 5) and foes.any(func(e): return e.get("boss") and absf(e.y - hedge.at) < 6.0):  # Old Growth
			h.old = true
			hedge.oak = s.t + 10.0
			s.fx.append({ "e": "say", "title": "Old Growth", "text": "The hedge can't break for 10s" })
	elif h.get("bare", -1.0) != s.wave and not foes.is_empty():
		var goal := _goal(s, foes)
		if way(s) == goal.path and absf(at(s) - goal.at) < 1.0:
			h.hedge = _raise(s, way(s), at(s) + 4.0, h.get("kept", 0.0))
			h.kept = 0.0
			s.fx.append({ "e": "hero", "what": "lay" })
	if h.swing < SWING.nye: return
	var hit := foes.filter(func(e): return Siege.near(s, e, Num.N.heroReach + g.reach * WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	_swung(s, hit, g)
	for e in hit: _hit(s, e, DAMAGE.nye, g)


static func _raise(s: Dictionary, path: float, left: float, grow: float) -> Dictionary:
	var hp: float = Num.N.towerHp0 * Num.N.hedgeOwn * 0.5 * Siege.hp_scale(s) * s.eff.towerHp * Siege.gm(grow)
	var out := { "path": path, "at": minf(left, LIMIT + 4.0), "hp": hp, "max": hp, "grow": grow }
	out.merge(point(s, path, out.at))
	return out


## Every hedge of Nye's on the road: the one Nye looks after and the ones left behind.
static func hedges(s: Dictionary) -> Array:
	if s.heroId != "nye": return []
	return ([s.hero.hedge] if s.hero.get("hedge") else []) + s.hero.get("cuttings", [])


## An enemy at a hedge fights it instead of walking on. True while it does.
static func hedged(s: Dictionary, e: Dictionary, dt: float) -> bool:
	for h in hedges(s):
		if e.y > h.at + 1.0 or e.y < h.at - 3.0 or h.hp <= 0.0: continue
		if J.nn(e.get("path"), 0.0) != h.path and h.at > fork(s.realm): continue
		e.tgt = null
		if not e.get("hedged"):
			e.hedged = true
			did(s, "nye")
		Siege.strike(s, e, dt)
		var oak: bool = h.get("oak", -1.0) > s.t
		if not oak: h.hp -= e.atk * Num.N.towerAtk * dt
		Siege.apply(s, e, "thorns", 10.0 if oak else maxf(1.0, roundf(Siege.gm(h.grow))), -7.0)
		if h.hp <= 0.0: _breaks(s, h)
		return true
	return false


static func _breaks(s: Dictionary, h: Dictionary) -> void:
	s.fx.append({ "e": "hedge", "x": h.x, "y": h.y })
	if not is_same(h, s.hero.get("hedge")):
		s.hero.cuttings.erase(h)
		return
	s.hero.hedge = null
	s.hero.bare = s.wave
	s.hero.kept = floorf(h.grow * 0.5) if has(s, "nye", 1) else 0.0  # Deep Roots


## A new wave: what grows, and what a hero starts over with.
static func wave(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	if not h.on or Siege.one_pace: return
	if h.get("gear") and here(s) and h.gear.any(func(q): return J.t(Siege.fx_of(s, q.name).get("giveGrow"))): h.grow = h.get("grow", 0.0) + 1.0
	if s.heroId == "pell":
		h.falls = 0.0
		h.grudge = -1.0
		h.risen = floorf(h.get("risen", 0.0) * 0.5) if has(s, "pell", 4) else 0.0  # Long Memory
	Landless.wave(s)
	if s.heroId != "nye": return
	for c in h.get("cuttings", []): c.left -= 1.0
	h.cuttings = h.get("cuttings", []).filter(func(c): return c.left > 0.0)
	if not h.get("hedge") or not here(s): return
	h.hedge.grow += 1.0
	var more: float = _raise(s, h.hedge.path, h.hedge.at, h.hedge.grow).max
	h.hedge.hp += more - h.hedge.max
	h.hedge.max = more
	if has(s, "nye", 3) and fmod(h.hedge.grow, 3.0) == 0.0:  # Good Soil
		for i in s.slots.size():
			if not tended(s, i): continue
			if s.slots[i] != null and s.slots[i].get("sowAt") == null:
				s.slots[i].grows = true
				Siege.grow_tower(s, s.slots[i], 1.0)
			if s.back[i] != null and not Siege.is_monument(s, s.back[i].card.name):
				s.back[i].grows = true
				s.back[i].grow = J.nn(s.back[i].get("grow"), 0.0) + 1.0


## Does the turret or Trap on this pad stand close to Nye?
static func tended(s: Dictionary, i: int) -> bool:
	return s.heroId == "nye" and here(s) and RealmMap.gap(Siege.pad_at(s, i), s.hero, Num.N.laneWidth) <= TENDS


# ---------------- powers that act elsewhere ----------------
## Windbreak: turrets near Nye take less damage.
static func shelter(s: Dictionary, i: int) -> float:
	return 0.7 if has(s, "nye", 2) and tended(s, i) else 1.0


## Grudge: the enemy that knocked Pell down.
static func grudge(s: Dictionary, e: Dictionary) -> bool:
	return s.heroId == "pell" and e.id == s.hero.get("grudge", -1.0) and has(s, "pell", 2)


## Short Fuse: a Trap set close to Garrow activates 1 wave sooner.
static func short_fuse(s: Dictionary, i: int) -> bool:
	return has(s, "garrow", 1) and here(s) and RealmMap.gap(Siege.pad_at(s, i), s.hero, Num.N.laneWidth) <= MOOR


## Leftovers: a Trap that ran out leaves 3 charges.
static func leftovers(s: Dictionary, i: int) -> void:
	if not has(s, "garrow", 3): return
	for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]].slice(0, 1):
		for by in [-4.0, 0.0, 4.0]: lay(s, stop.path, stop.at + by)


## Moorings: the turret nearest to Tallis, if he stands close to it.
static func moored(s: Dictionary) -> int:
	if not has(s, "tallow", 2) or not here(s): return -1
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
