class_name Heroes
## What all heroes share: how they walk, rest, hit, rise in rank and use their cards. How each one fights is in hero_fights.gd (the first
## six), landless.gd and coldharrow.gd (Halla).

const LIMIT := 60.0  ## how far up the road a hero goes: the middle of the map, where the first turrets on the road stand

const POST := { "tallow": 10.0, "brask": 6.0, "garrow": 8.0, "vesper": 7.0, "pell": 11.0, "nye": 9.0, "odile": 7.0, "marl": 8.0, "dace": 6.0,
	"linnet": 7.0, "wren": 4.0, "edda": 7.0, "halla": 7.0 }  ## where a hero waits, before the gate
const SPEED := { "tallow": 9.0, "brask": 10.0, "garrow": 12.0, "vesper": 6.0, "pell": 13.0, "nye": 8.0, "odile": 8.0, "marl": 12.0, "dace": 11.0,
	"linnet": 9.0, "wren": 8.0, "edda": 9.0, "halla": 9.0 }
const HEALTH := { "tallow": 1.0, "brask": 0.6, "garrow": 0.6, "vesper": 0.6, "pell": 0.7, "nye": 0.8, "odile": 0.6, "marl": 1.0, "dace": 0.7,
	"linnet": 0.6, "wren": 0.5, "edda": 0.8, "halla": 0.7 }  ## times the health every hero starts from
const DAMAGE := { "garrow": 70.0, "vesper": 16.0, "pell": 26.0, "nye": 10.0, "marl": 0.0, "odile": 0.0, "dace": 16.0, "linnet": 18.0, "wren": 40.0,
	"edda": 14.0, "halla": 18.0 }
const SWING := { "garrow": 4.0, "vesper": 3.0, "pell": 0.6, "nye": 1.5, "odile": 1.0, "marl": 1.0, "dace": 1.2, "linnet": 2.5, "wren": 1.8,
	"edda": 2.0, "halla": 2.0 }  ## seconds between two attacks
const MANA := { "tallow": 8.0, "brask": 7.0, "garrow": 7.0, "vesper": 5.0, "pell": 10.0, "nye": 6.0, "odile": 8.0, "marl": 6.0, "dace": 7.0,
	"linnet": 6.0, "wren": 7.0, "edda": 9.0, "halla": 7.0 }  ## seconds of battle for 1 mana
const HOLDS := { "tallow": 3.0, "pell": 1.0 }  ## how many enemies a hero stops
## Who stands behind a turret on the road; the others stand before it.
const BEHIND_IT := ["brask", "vesper", "nye", "odile", "dace", "linnet", "edda", "halla"]
## How far a hero's attack goes. Whoever isn't here reaches as far as Num.N.heroReach.
const REACH := { "brask": HeroFights.LOB, "dace": HeroFights.LOB, "vesper": HeroFights.TOLL, "edda": Landless.DRUM, "linnet": Landless.FLASK_FAR,
	"halla": Coldharrow.CHIP_FAR, "wren": INF }
const AROUND := ["tallow", "vesper", "nye", "edda"]  ## who hits all around: Pierce makes their attack go further
const LATER := ["odile", "marl", "dace", "linnet", "wren", "edda", "halla"]  ## who fights by landless.gd

const PURSE := 6.0  ## the most mana a hero saves up
const TIRED := 0.3  ## a hero with less health than this turns into a light and goes home to rest
const RESTED := 0.8  ## and comes back with this much
const REST := 0.05  ## share of the health that comes back each second of rest
const HOMEWARD := 1.4  ## how much faster than on foot they get there
const AWAY := 14.0  ## how much road Brask keeps between himself and the next enemy
const BEHIND := 9.0  ## and how far he stays behind the first turret or Trap
const STILL := 0.45  ## seconds a hero stands still after a hit
const STEP := 5.0  ## how far from the middle of a turret on the road a hero stands, so that both are seen
const FAR_OFF := 85.0  ## an enemy with more road than this before it has just come into sight
const LULL := 3.0  ## seconds without an enemy before a hero walks back to their post
const WIDER := 3.0  ## Pierce, for a hero who hits all around

## What a spell does to your hand, deck or mana: no hero can do that for you.
const HAND := ["draw", "shift", "hazard", "copy", "mana", "discPer", "gainAff", "spendAff", "perAff", "seek", "recall", "dig",
	"gauge", "fuse", "ripenHand", "perRip", "tinker", "stoke", "rot", "search", "lookKeep", "choose", "allIn", "echoNext", "toll", "muster", "killBack"]
## What an equip can do for a hero.
const GEAR := ["on", "rate", "mult", "pierce", "critEvery", "vsBurn", "perStatus", "undertowFirst", "giveGrow", "tough"]

## What each rank takes: enemies Soaked for Tallis, bosses defeated for Brask, enemies hit by charges for Garrow, spells cast for
## Vesper, times Pell got up, enemies stopped by Nye's hedge, shots of Odile's clockwork, turrets Marl brought back to full health,
## cards Dace threw, Linnet's flasks, strikes of Wren's falcon, waves called early for Edda.
const RANKS := { "tallow": [0.0, 500.0, 3000.0, 15000.0, 60000.0], "brask": [0.0, 10.0, 45.0, 200.0, 600.0], "garrow": [0.0, 50.0, 270.0, 1100.0, 3200.0],
	"vesper": [0.0, 80.0, 420.0, 1700.0, 5000.0], "pell": [0.0, 4.0, 20.0, 80.0, 250.0], "nye": [0.0, 25.0, 130.0, 500.0, 1600.0],
	"odile": [0.0, 2500.0, 10000.0, 40000.0, 120000.0], "marl": [0.0, 10.0, 50.0, 200.0, 600.0], "dace": [0.0, 60.0, 300.0, 1200.0, 3600.0],
	"linnet": [0.0, 600.0, 3000.0, 12000.0, 38000.0], "wren": [0.0, 1400.0, 6000.0, 26000.0, 80000.0], "edda": [0.0, 80.0, 350.0, 1500.0, 5000.0],
	"halla": [0.0, 40.0, 200.0, 800.0, 2400.0] }

static var _shared := {}


## Pierce, for a hero who hits one enemy: the ones beside it.
static func behind(s: Dictionary, foes: Array, first: Dictionary, g: Dictionary) -> Array:
	if not g.reach: return []
	var spot := Lane.ep(s, first)
	var by := func(e: Dictionary) -> bool: return not e.dead and e.id != first.id and RealmMap.gap(Lane.ep(s, e), spot, Num.N.laneWidth) <= 8.0
	return foes.filter(by).slice(0, int(g.reach) * 2)


## Not where a turret stands on the road, but next to it: on the side the enemies come from, or behind it.
static func beside(s: Dictionary, path: float, left: float, side := -1.0 if BEHIND_IT.has(s.heroId) else 1.0) -> float:
	for i in s.slots.size():
		if s.slots[i] == null: continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]]:
			if stop.path == path and absf(stop.at - left) < STEP: return maxf(3.0, stop.at + side * STEP)
	return left


## The enemies a hero walks for. One that has just come into sight on another road doesn't count yet: many fall right there, and the hero
## would run from one road to the other for each of them.
static func minded(s: Dictionary, foes: Array) -> Array:
	return foes.filter(func(e): return e.y < FAR_OFF or e.get("path", 0.0) == way(s))


static func goal(s: Dictionary, all: Array) -> Dictionary:
	var foes := minded(s, all)
	var post := { "path": way(s), "at": POST[s.heroId] }
	if resting(s): return post
	if s.hero.get("order"): return s.hero.order
	if s.heroId == "nye" and s.hero.get("hedge"): return { "path": s.hero.hedge.path, "at": maxf(3.0, s.hero.hedge.at - 4.0) }
	if s.heroId == "garrow": return HeroFights.garrow_goal(s, foes)
	if LATER.has(s.heroId): return Landless.goal(s, foes)
	if foes.is_empty(): return waits(s)
	var next := closest(foes)
	if s.heroId == "nye": return { "path": next.get("path", 0.0), "at": beside(s, next.get("path", 0.0), clampf(front(s) + 6.0, 20.0, LIMIT)) }
	if s.heroId == "vesper": return HeroFights.vesper_goal(s, foes, next)
	if HOLDS.has(s.heroId):  # to the front of the wave
		if foes.any(func(e): return e.blocked): return { "path": way(s), "at": at(s) }
		var on: float = next.get("path", 0.0)
		return { "path": on, "at": beside(s, on, clampf(next.y, 3.0, LIMIT)) }
	# to where the toughest enemy can be hit, behind the first turret or Trap and away from the next enemy
	var top := clampf(minf(front(s) - BEHIND, next.y - AWAY), post.at, LIMIT)
	var prey := _prey(s, foes)
	var big: Dictionary = Lane.ep(s, prey)
	if at(s) <= top and RealmMap.gap(big, s.hero, Num.N.laneWidth) <= HeroFights.LOB: return { "path": way(s), "at": at(s) }
	var path: float = prey.get("path", 0.0)
	var l: float = post.at
	while l < top and RealmMap.gap(big, point(s, path, l), Num.N.laneWidth) > HeroFights.LOB * 0.9: l += 1.0
	return { "path": path, "at": minf(l, top) }


## Where a hero waits while there is no enemy to be seen: where they are, and at their post once the wave is over and no other follows it.
## Else a castle that defeats each enemy as it comes would have them turn around after every one.
static func waits(s: Dictionary) -> Dictionary:
	return { "path": way(s), "at": POST[s.heroId] if Lane.field_clear(s) and s.hero.get("lull", 0.0) >= LULL else at(s) }


static func reach(s: Dictionary, g: Dictionary) -> float:
	return REACH.get(s.heroId, Num.N.heroReach) + (g.reach * WIDER if AROUND.has(s.heroId) else 0.0)


## A hero hits one enemy: damage, then the statuses of the equips.
static func hit(s: Dictionary, e: Dictionary, base: float, g: Dictionary) -> void:
	var crit: bool = g.critEvery and fmod(s.hero.get("hits", 0.0), g.critEvery) == 0.0
	Hurt.damage(s, e, base * power(s) * worth(s, e, g) * (g.critMult * 0.5 if crit else 1.0), 1.0, crit)
	marks(s, e, g)


static func marks(s: Dictionary, e: Dictionary, g: Dictionary) -> void:
	for k in g.on: Hurt.apply(s, e, k, g.on[k], -8.0)


static func power(s: Dictionary) -> float:
	return s.eff.heroDmg * Trophies.in_pack(s)


## The enemies within reach of a hero who is ready to attack, and the time to the next attack begins. None: it isn't time yet, or nobody is near.
static func strike(s: Dictionary, foes: Array, g: Dictionary) -> Array:
	var h: Dictionary = s.hero
	if h.swing < every(s.heroId): return []
	var far := reach(s, g)
	var near := foes.filter(func(e): return not e.dead and Lane.near(s, e, far))
	if near.is_empty(): return []
	h.swing = 0.0
	h.sweeps += 1.0
	return near


## An attack that hits everyone within reach, and gives them these statuses.
static func sweep(s: Dictionary, foes: Array, g: Dictionary, on := {}) -> void:
	var near := strike(s, foes, g)
	if near.is_empty(): return
	s.fx.append({ "e": "hero", "what": "sweep", "id": near[0].id })
	swung(s, near, g)
	for e in near:
		Heroes.hit(s, e, DAMAGE[s.heroId], g)
		for k in on: Hurt.apply(s, e, k, on[k], -6.0)


## Enemies who reach a hero who doesn't hold them hurt that hero in passing.
static func pressed(s: Dictionary, foes: Array, dt: float) -> void:
	for e in foes:
		if Lane.near(s, e, 5.0) and not e.blocked: s.hero.hp -= e.atk * dt  # one who was stopped strikes already


## Counts an attack, and drags back the first enemies it hits.
static func swung(s: Dictionary, struck: Array, g: Dictionary) -> void:
	s.hero.hits = s.hero.get("hits", 0.0) + 1.0
	for e in struck.slice(0, int(g.under)): Hurt.apply(s, e, "undertow", 1.0, -8.0)


static func worth(s: Dictionary, e: Dictionary, g: Dictionary) -> float:
	return g.dmg * Traps.gear_vs(s, e, g) * Fx.gm(s.hero.get("grow", 0.0))


static func rank_at(id: String, done: float) -> int:
	return RANKS[id].filter(func(n): return done >= n).size()


## The rank in this siege. It counts what was done before and what is being done now.
static func rank(s: Dictionary) -> int:
	return rank_at(s.heroId, deeds(s))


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
	if not s.hero.on or s.heroId != id: return
	var was := rank(s)
	s.hero.done = s.hero.get("done", 0.0) + 1.0
	if rank(s) > was: s.fx.append({ "e": "hero", "what": "rank", "n": rank(s) })


## How far the next rank is, in words.
static func next_words(id: String, done: float) -> String:
	var r := rank_at(id, done)
	var what: String = { "tallow": "Soaked", "brask": "bosses", "garrow": "blasted", "vesper": "spells", "pell": "times up", "nye": "stopped", "odile": "shots",
		"marl": "mended", "dace": "thrown", "linnet": "flasks", "wren": "strikes", "edda": "surges", "halla": "shattered" }[id]
	return "Highest rank" if r >= RANKS[id].size() else "%s / %s %s" % [J.short(done), J.short(RANKS[id][r]), what]


## The damage of one hit, before anything about the enemy.
static func attack(s: Dictionary) -> float:
	var out: float = _base(s.heroId) * Hurt.all_x(s) * s.eff.heroDmg
	out = out * gear(s).dmg * Fx.gm(s.hero.get("grow", 0.0))
	return out * HeroFights.risen(s) if s.heroId == "pell" else out


## Seconds between two attacks.
static func every(id: String) -> float:
	return SWING.get(id, Num.N.braskSwing if id == "brask" else Num.N.heroSwing)


static func _base(id: String) -> float:
	return DAMAGE[id] if DAMAGE.has(id) else Num.N.braskDmg if id == "brask" else Num.N.heroDmg


static func has(s: Dictionary, id: String, least: int) -> bool:
	return s.hero.on and s.heroId == id and rank(s) >= least


## On the map. A hero who rests or is knocked out is a light inside the fortress: nothing reaches them there, and they reach nothing.
static func here(s: Dictionary) -> bool:
	return s.hero.on and s.hero.homeUntil < s.t and s.hero.hp > 0.0 and not resting(s) and not Pit.locked(s)


## How far a hero in the fortress is with healing (0..1), and what is left in words: seconds of rest (also as "secs"), or of the time
## after a knockout. Empty for a hero on the map.
static func healing(s: Dictionary) -> Dictionary:
	var h: Dictionary = s.hero
	if not h.on or here(s) or h.get("fell"): return {}
	if Pit.locked(s): return { "part": clampf(1.0 - (h.lockedTo - s.t) / Pit.LOCKED_S, 0.0, 1.0), "secs": h.lockedTo - s.t,
		"left": "%ds" % ceili(h.lockedTo - s.t) }
	if h.hp > 0.0 and resting(s):
		var from: float = h.get("tiredAt", 0.0)
		var left: float = maxf(0.0, h.max * RESTED - h.hp) / (h.max * REST) + maxf(0.0, at(s) - POST[s.heroId]) / (SPEED[s.heroId] * HOMEWARD)
		return { "part": clampf((h.hp - from) / maxf(0.01, h.max * RESTED - from), 0.0, 1.0), "secs": left, "left": "%ds" % maxi(1, ceili(left)) }
	var secs := maxf(1.0, Flow.secs_to(s, h.get("backAt", 0.0)))
	return { "part": clampf(1.0 - secs / Flow.secs(maxf(h.out, h.get("outs", h.out))), 0.0, 1.0), "secs": secs, "left": "%ds" % int(secs) }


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


## How far up the road a hero can be sent: into the wilds, where there are some.
static func limit(s: Dictionary, path: float) -> float:
	var m := RealmMap.map_of(s.realm)
	return RealmMap.top(m, path) - 12.0 if m.has("tops") else LIMIT


## Sends the hero to a place on the road, to stay there.
static func send(s: Dictionary, path: float, left: float) -> void:
	s.hero.order = { "path": path, "at": beside(s, path, clampf(left, 3.0, limit(s, path))) }
	if s.heroId != "nye" or not s.hero.get("hedge"): return
	if has(s, "nye", 4): s.hero.cuttings = s.hero.get("cuttings", []) + [J.mix([s.hero.hedge, { "left": 3.0 }])]
	s.hero.hedge = null


## Lets the hero go back to their habit.
static func roam(s: Dictionary) -> void:
	s.hero.erase("order")


## The stretches that both roads of a map share, as [how much is left where it ends, where it begins]: there a hero can change from one to
## the other. Each map has one before the walls; with wilds there may be one further up too.
static func shared(realm: float) -> Array:
	var m := RealmMap.map_of(realm)
	if _shared.has(m.name): return _shared[m.name]
	var out := []
	var wide: float = Num.N.laneWidth
	var low := INF
	var end := minf(RealmMap.top(m, 0.0), RealmMap.top(m, m.paths.size() - 1.0)) if m.has("tops") else LIMIT
	for l in int(end) + 1:
		if RealmMap.gap(RealmMap.point_at(m.paths[0], l, 0.0, wide), RealmMap.point_at(m.paths[-1], l, 0.0, wide), wide) >= 0.5: continue
		if low != l - 1.0: out.append([float(l), float(l)])
		low = l
		out[-1][1] = low
	_shared[m.name] = out
	return out


## Do both roads run as one from one of these places to the other?
static func one_road(realm: float, a: float, b: float) -> bool:
	return shared(realm).any(func(x): return minf(a, b) >= x[0] and maxf(a, b) <= x[1])


## Enemies come without a pause, so a hero who stood still for every hit would hardly get to where they are sent.
static func _on_the_way(s: Dictionary) -> bool:
	var to = s.hero.get("order")
	return to != null and (way(s) != to.path or not is_equal_approx(at(s), to.at))


static func _walk(s: Dictionary, to: Dictionary, far: float) -> void:
	var h: Dictionary = s.hero
	var now := at(s)
	var there: float = to.at
	if way(s) != to.path:
		var least := INF
		for x in shared(s.realm):  # the shortest way round
			var cross := clampf(now, x[0], x[1])
			var long: float = absf(now - cross) + absf(to.at - cross)
			if long < least:
				least = long
				there = cross
		if is_equal_approx(there, now):
			h.path = to.path
			there = to.at
	h.at = move_toward(now, there, far)
	h.path = way(s)
	h.merge(point(s, h.path, h.at), true)


## Before a siege's first step, and while knocked out.
static func home(s: Dictionary) -> void:
	s.hero.at = POST[s.heroId]
	s.hero.path = way(s)
	s.hero.merge(point(s, s.hero.path, s.hero.at), true)


## The enemy Brask hunts: the toughest one, until it falls or a boss comes. If he changed his mind with every hit, he would walk to and fro.
static func _prey(s: Dictionary, foes: Array) -> Dictionary:
	var now = J.find(foes, func(e): return e.id == s.hero.get("prey", -1.0))
	var boss = J.find(foes, func(e): return e.get("boss"))
	if now == null or (boss != null and not now.get("boss")):
		now = boss if boss != null else toughest(foes)
		s.hero.prey = now.id
	return now


## The enemy closest to the fortress.
static func closest(foes: Array) -> Dictionary:
	return foes.reduce(func(a, b): return b if b.y < a.y else a)


static func toughest(foes: Array) -> Dictionary:
	return foes.reduce(func(a, b): return b if b.hp > a.hp else a)


## How far up the road the first turret or Trap stands.
static func front(s: Dictionary) -> float:
	var places: Array = RealmMap.map_of(s.realm).sites
	var out := 0.0
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: out = maxf(out, places[s.padIds[i]].at)
	return out


static func tick(s: Dictionary, dt: float) -> void:
	var h: Dictionary = s.hero
	if s.heroId == "garrow":
		HeroFights.last_fuse(s)
		HeroFights.fuses(s)
	if h.homeUntil >= s.t:
		if s.heroId != "pell": home(s)
		return
	if Pit.locked(s): return
	if h.hp <= 0.0 and s.heroId == "pell" and h.get("fell"): HeroFights.get_up(s)
	if h.hp <= 0.0 and Trophies.revives(s): return
	if h.hp <= 0.0:
		Hurt.note_ko(s)
		if s.heroId == "pell": return HeroFights.pell_falls(s)
		h.homeUntil = 1000000000000.0
		h.rest = false
		h.grow = 0.0
		h.out = (Num.N.braskOutWaves if s.heroId == "brask" else Num.N.heroOutWaves) + (1.0 if Fx.has_line(s, "Iron Will") else 0.0)
		h.outs = h.out
		h.backAt = Flow.now(s) + h.out
		h.erase("clock")
		s.fx.append({ "e": "hero", "what": "home" })
		return
	if resting(s):
		_walk(s, goal(s, []), SPEED[s.heroId] * HOMEWARD * dt)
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
	var foes := Lane.live(s)
	h.lull = 0.0 if foes else h.get("lull", 0.0) + dt
	if h.swing >= STILL or _on_the_way(s): _walk(s, goal(s, foes), SPEED[s.heroId] * dt)
	var g := gear(s)
	h.swing += dt * g.rate
	match s.heroId:
		"brask": HeroFights.brask(s, foes, dt, g)
		"garrow": HeroFights.garrow(s, foes, dt, g)
		"vesper": HeroFights.vesper(s, foes, dt, g)
		"pell": HeroFights.pell(s, foes, g)
		"nye": HeroFights.nye(s, foes, dt, g)
		"tallow": HeroFights.tallis(s, foes, g)
		_: Landless.tick(s, foes, dt, g)
	_cast(s, foes, dt)


## Can a hero cast this spell alone? Only what happens on the map: a hero can't draw, pay or choose for you.
static func can_cast(name: String) -> bool:
	var fx = Cards.FX.get(name)
	return fx != null and fx.k == "spell" and not Fx.costs_x(name) and not HAND.any(func(k): return fx.has(k))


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
	for q in s.hero.gear: tough /= 1.0 - Fx.of(s, q.name).get("tough", 0.0)
	s.hero.max *= tough
	s.hero.hp = s.hero.max
	for q in s.hero.gear: s.hero.grow = s.hero.get("grow", 0.0) + Fx.of(s, q.name).get("growNow", 0.0)


## The names of the spells and equips the hero took along.
static func carried(s: Dictionary) -> Array:
	return s.hero.get("book", []) + s.hero.get("gear", []).map(func(q): return q.name)


## What the equips add up to, in the same numbers as on a Trap.
static func gear(s: Dictionary) -> Dictionary:
	return Reach.gear_of(s, s.hero)


## Pays for the next spell of the row and casts it, once there is something for it to do.
static func _cast(s: Dictionary, foes: Array, dt: float) -> void:
	var h: Dictionary = s.hero
	if not h.get("book") or foes.is_empty(): return
	h.mana = minf(PURSE, h.get("mana", 0.0) + dt / MANA[s.heroId])
	if h.mana < 1.0 or foes.all(func(e): return e.y > 88.0): return
	for i in h.book.size():
		var next := int(fposmod(h.get("turn", 0.0) + i, h.book.size()))
		var name: String = h.book[next]
		if not _worthwhile(s, name): continue
		var cost := maxf(1.0, Fx.cost_n(s, name))
		if h.mana < cost: return  # saves up for this one
		h.mana -= cost
		h.turn = fmod(next + 1.0, h.book.size())
		s.fx.append({ "e": "hero", "what": "cast", "name": name })
		Spells.small_cast(s, name, 1.0, -0.1 * (next + 1.0))
		return


static func _worthwhile(s: Dictionary, name: String) -> bool:
	var fx: Dictionary = Fx.of(s, name)
	if not Spells.castable(s, { "name": name }, fx): return false
	if fx.get("field") or fx.get("next"): return not Lane.is_lasting(s, name)
	if fx.get("horn"): return s.hornUntil <= s.t
	if fx.get("line"): return s.fires.is_empty()
	if fx.get("dmg") or fx.get("on") or fx.get("rain") or fx.get("match"): return true
	if fx.get("shield") and not fx.get("dmg"): return s.slots.any(func(t): return t != null and t.hp < t.max)
	if fx.get("repair"):
		return s.fort.hp < s.fort.max * 0.95 or s.slots.any(func(t): return t != null and t.hp < t.max * 0.8)
	return true


## Annealing: a card that cost 4 or more heats the next lob.
static func played(s: Dictionary, cost: float) -> void:
	if cost >= 4.0 and has(s, "brask", 4): s.hero.glass = 0.5 * cost
