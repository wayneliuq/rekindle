class_name HeroFights
## How each of the first six heroes fights. The later ones are in landless.gd and coldharrow.gd.

const CHARGES := 5  ## how many charges Garrow keeps on the road
const FUSE := 3.0  ## how close an enemy comes before a charge goes off
const BLAST := 12.0
const TOLL := 20.0  ## how far Vesper's bell is heard
const ECHO := 0.3
const UP_AGAIN := 6.0  ## seconds until Pell gets up
const FALL_COST := 0.04
const TENDS := 16.0  ## how close to Nye the turrets are that Nye looks after
const MOOR := 16.0  ## how close Tallis must stand to a turret to moor it
const MOORED := 1.25
const LOB := 42.0  ## how far Brask throws
const SHARDS := 6.0
const SHARD_R := 14.0
const SPOT := 1.2


## Tallis: every sweep hits and Soaks all enemies around him.
static func tallis(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if Heroes.has(s, "tallow", 4):  # Breakwater
		for e in foes: if e.blocked: Hurt.apply(s, e, "drag", 2.0, -6.0)
	if h.swing < Num.N.heroSwing: return
	var hit := foes.filter(func(e): return Lane.near(s, e, Num.N.heroReach + g.reach * Heroes.WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var first: Dictionary = hit.reduce(func(a, b): return b if RealmMap.gap(Lane.ep(s, b), h, Num.N.laneWidth) < RealmMap.gap(Lane.ep(s, a), h, Num.N.laneWidth) else a)
	s.fx.append({ "e": "hero", "what": "sweep", "id": first.id })
	Heroes.swung(s, hit, g)
	for e in hit:
		Heroes.hit(s, e, Num.N.heroDmg, g)
		Hurt.apply(s, e, "soak", 2.0 + s.eff.heroSoak, -1.0)
	if Heroes.has(s, "tallow", 3) and fmod(h.sweeps, 3.0) == 0.0:  # Riptide Hook
		for e in hit: Hurt.apply(s, e, "undertow", 2.0, -1.0)
	while h.soaks >= 20.0:  # Lantern Wake
		h.soaks -= 20.0
		Mana.gain_affinity(s, 1.0)


## Moorings: the turret nearest to Tallis, if he stands close to it.
static func moored(s: Dictionary) -> int:
	if not Heroes.has(s, "tallow", 2) or not Heroes.here(s): return -1
	var best := -1
	var far := MOOR
	for i in s.slots.size():
		if s.slots[i] == null: continue
		var gap := RealmMap.gap(Lane.pad_at(s, i), s.hero, Num.N.laneWidth)
		if gap <= far:
			far = gap
			best = i
	return best


## Brask: lobs molten glass at the toughest enemy he can reach, harder with each hit in a row on the same one.
static func brask(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	for e in foes:
		if Lane.near(s, e, 5.0) and not e.blocked: h.hp -= e.atk * dt
		if e.get("boss") and e.hp < e.max * 0.5 and not h.get("core") and Heroes.has(s, "brask", 5):  # Molten Core
			h.core = true
			Hurt.apply(s, e, "burn", 10.0, -7.0)
	h.rain = h.get("rain", 0.0) + dt
	if h.swing < Num.N.braskSwing: return
	var near := foes.filter(func(e): return e.y < 97.0 and Lane.near(s, e, LOB))
	if near.is_empty(): return
	h.swing = 0.0
	var prey = J.find(near, func(e): return e.id == h.get("prey", -1.0))
	var target: Dictionary = prey if prey != null else Heroes.toughest(near)
	var f: Dictionary = s.heroFocus
	f.n = minf(10.0, f.n + 1.0) if f.id == target.id else 0.0
	f.id = target.id
	f.lobs += 1.0
	var tempered: bool = fmod(f.lobs, 5.0) == 0.0
	var lob: float = Num.N.braskDmg * (1.0 + 0.1 * f.n) * (3.0 if tempered else 1.0) * (1.0 + h.get("glass", 0.0))
	h.glass = 0.0
	var p := Lane.ep(s, target)
	s.fx.append({ "e": "shot", "slot": -1.0, "x": p.x, "y": p.y, "id": target.id, "big": tempered })
	Heroes.swung(s, [target], g)
	if g.critEvery and fmod(h.hits, g.critEvery) == 0.0: lob *= g.critMult
	Hurt.damage(s, target, lob * Heroes.power(s, target) * Heroes.worth(s, target, g), 1.0, tempered)
	Heroes.marks(s, target, g)
	for e in Heroes.behind(s, foes, target, g): Heroes.hit(s, e, lob * 0.5, g)
	Hurt.apply(s, target, "burn", 1.0, -4.0)
	if s.eff.heroSoak: Hurt.apply(s, target, "soak", s.eff.heroSoak, -5.0)  # Keeper's Lamp
	h.sweeps += 1.0
	if Heroes.has(s, "brask", 2) and h.rain >= 15.0:  # Glass Rain
		var by := foes.filter(func(e): return not e.dead and e.id != target.id and RealmMap.gap(Lane.ep(s, e), p, Num.N.laneWidth) <= SHARD_R)
		if by.is_empty(): return
		h.rain = 0.0
		for e in by.slice(0, int(SHARDS)):
			var q := Lane.ep(s, e)
			s.fx.append({ "e": "shard", "x": p.x, "y": p.y, "x2": q.x, "y2": q.y, "id": e.id })
			Heroes.hit(s, e, Num.N.braskDmg * 0.5, g)


## Spotter: turrets hit Brask's target harder.
static func spotted(s: Dictionary, e: Dictionary) -> bool:
	return e.id == s.heroFocus.id and Heroes.has(s, "brask", 3) and Heroes.here(s)


## Garrow walks ahead of the wave to the next Trap, or to the first turret, and lays the charges there.
static func garrow_goal(s: Dictionary, foes: Array) -> Dictionary:
	var next: float = 100.0
	var path := Heroes.way(s)
	for e in foes:
		if e.y < next:
			next = e.y
			path = e.get("path", 0.0)
	var spot := clampf(Heroes.front(s), 20.0, Heroes.LIMIT)
	for f in Lane.forts(s):
		if Fx.is_monument(s, f[0].card.name): continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[f[1]]]:
			if stop.path == path and stop.at < next - Heroes.AWAY: spot = clampf(stop.at, 12.0, Heroes.LIMIT)
	return { "path": path, "at": clampf(minf(spot, next - Heroes.AWAY), Heroes.POST.garrow, Heroes.LIMIT) }


static func charges(s: Dictionary) -> Array:
	return J.dflt(s.hero, "charges", [])


static func garrow(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	Heroes.pressed(s, foes, dt)
	if h.swing >= Heroes.SWING.garrow and charges(s).size() < CHARGES and not foes.any(func(e): return Lane.near(s, e, Heroes.AWAY * 0.7)):
		var goal := Heroes.goal(s, foes)
		if absf(Heroes.at(s) - goal.at) < 2.0:
			h.swing = 0.0
			lay(s, Heroes.way(s), Heroes.at(s) + [5.0, 2.0, 8.0, -1.0, 11.0][charges(s).size()])
			s.fx.append({ "e": "hero", "what": "lay" })


static func lay(s: Dictionary, path: float, left: float) -> void:
	var c := { "path": path, "at": clampf(left, 4.0, Heroes.LIMIT + 8.0) }
	c.merge(Heroes.point(s, path, c.at))
	charges(s).append(c)


## Charges lie on the road also while Garrow is away. One goes off when an enemy steps on it.
static func fuses(s: Dictionary, foes: Array) -> void:
	var all := charges(s)
	if all.is_empty(): return
	var g := Heroes.gear(s)
	var i := 0
	while i < all.size():
		var c: Dictionary = all[i]
		if foes.any(func(e): return not e.dead and RealmMap.gap(Lane.ep(s, e), c, Num.N.laneWidth) <= FUSE * 2.0):
			all.remove_at(i)
			blast(s, foes, c, g, 1.0)
			i = 0
		else: i += 1


static func blast(s: Dictionary, foes: Array, c: Dictionary, g: Dictionary, times: float) -> void:
	s.fx.append({ "e": "blast", "x": c.x, "y": c.y })
	var hit := foes.filter(func(e): return not e.dead and RealmMap.gap(Lane.ep(s, e), c, Num.N.laneWidth) <= BLAST + g.reach * Heroes.WIDER)
	Heroes.swung(s, hit, g)
	var more := _powder(s, c) if Heroes.has(s, "garrow", 2) else {}
	for e in hit:
		Heroes.hit(s, e, Heroes.DAMAGE.garrow * times, g)
		for k in more: Hurt.apply(s, e, k, more[k], -9.0)
		Heroes.did(s, "garrow")
	if not Heroes.has(s, "garrow", 4): return
	var all := charges(s)  # Chain Blast
	for i in all.size():
		if RealmMap.gap(all[i], c, Num.N.laneWidth) <= BLAST: return blast(s, foes, all.pop_at(i), g, times * 1.25)


## Packed Powder: the statuses of the Trap a charge lies beside.
static func _powder(s: Dictionary, c: Dictionary) -> Dictionary:
	for f in Lane.forts(s):
		if not Fx.trap_on(f[0]) or Fx.is_monument(s, f[0].card.name) or RealmMap.gap(Lane.pad_at(s, f[1]), c, Num.N.laneWidth) > BLAST: continue
		var on: Dictionary = Reach.fort_hits(s, f[0]).on.duplicate()
		on.merge(Fx.of(s, f[0].card.name).get("burstOn", {}))
		if on: return on
	return {}


## Last Fuse: once a castle, when a boss comes to the middle of the road.
static func last_fuse(s: Dictionary, foes: Array) -> void:
	if s.hero.get("fuse") or not Heroes.has(s, "garrow", 5) or not foes.any(func(e): return e.get("boss") and e.y <= 50.0): return
	s.hero.fuse = true
	var g := Heroes.gear(s)
	for c in charges(s).duplicate():
		charges(s).erase(c)
		blast(s, foes, c, g, 3.0)
	for f in Lane.forts(s):
		if Fx.trap_on(f[0]) and Fx.bursts(Fx.of(s, f[0].card.name)):
			f[0].armed = true
			f[0].triple = true
	s.trapsArmed = true
	s.fx.append({ "e": "say", "title": "Last Fuse", "text": "Every charge and Burst Trap goes off" })


## Short Fuse: a Trap set close to Garrow activates 1 wave sooner.
static func short_fuse(s: Dictionary, i: int) -> bool:
	return Heroes.has(s, "garrow", 1) and Heroes.here(s) and RealmMap.gap(Lane.pad_at(s, i), s.hero, Num.N.laneWidth) <= MOOR


## Vesper stands where the bell reaches most enemies, behind the first turret and out of their reach, and moves on only when none hear it.
static func vesper_goal(s: Dictionary, foes: Array, next: Dictionary) -> Dictionary:
	var stay := { "path": Heroes.way(s), "at": Heroes.at(s) }
	if next.y > 85.0: return { "path": Heroes.way(s), "at": maxf(Heroes.at(s), Heroes.POST.vesper) }
	if foes.any(func(e): return Lane.near(s, e, TOLL * 0.8)) and not foes.any(func(e): return Lane.near(s, e, 6.0)): return stay
	var path: float = next.get("path", 0.0)
	return { "path": path, "at": clampf(minf(Heroes.front(s) + 4.0, next.y - 8.0), 5.0, Heroes.LIMIT) }


static func vesper(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	Heroes.pressed(s, foes, dt)
	if not h.get("ninth") and h.get("last") and Heroes.has(s, "vesper", 5):  # The Ninth Bell
		if foes.any(func(e): return e.get("boss") and Lane.near(s, e, TOLL)):
			h.ninth = true
			for it in h.last.duplicate(): _ring(s, it[2] if it.size() > 2 else { "name": it[0], "pow": it[1] }, 1.0, true)
			s.fx.append({ "e": "say", "title": "The Ninth Bell", "text": "Your last 3 aimed spells land around Vesper" })
	if h.swing < Heroes.SWING.vesper: return
	var hit := foes.filter(func(e): return Lane.near(s, e, TOLL + g.reach * Heroes.WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	Heroes.swung(s, hit, g)
	for e in hit:
		Heroes.hit(s, e, Heroes.DAMAGE.vesper, g)
		if Heroes.has(s, "vesper", 2): Hurt.apply(s, e, "drag", 1.0, -6.0)  # Low Bell


## You cast a spell: Vesper counts it, and an aimed one lands around Vesper too.
static func spell(s: Dictionary, what: Dictionary) -> void:
	if not s.hero.on: return
	Heroes.did(s, "vesper")
	if s.heroId != "vesper": return
	var h: Dictionary = s.hero
	h.told = h.get("told", 0.0) + 1.0
	if Aim.spell_aim(s, what.name) != "area": return
	h.last = (J.dflt(h, "last", []) + [[what.name, what.pow, what]]).slice(-3)
	if not Heroes.here(s): return
	var full: bool = fmod(h.told, 5.0) == 0.0 and Heroes.has(s, "vesper", 4)
	_ring(s, what, 1.0 if full else ECHO, Heroes.has(s, "vesper", 3))


static func _ring(s: Dictionary, what: Dictionary, x: float, statuses: bool) -> void:
	var fx: Dictionary = what.get("fx", Fx.of(s, what.name))
	var around := _around(fx, statuses)
	if fx.get("both") != null:
		around.halves = {}
		for name in fx.both: around.halves[name] = _around(fx.get("halves", {}).get(name, Fx.of(s, name)), statuses)
	Spells.again(s, what.merged({ "fx": around, "pow": what.pow * x }, true), -0.9, { "x": s.hero.x, "y": s.hero.y })
	s.fx.append({ "e": "hero", "what": "sweep" })


## Of a spell, what lands in its circle.
static func _around(fx: Dictionary, statuses: bool) -> Dictionary:
	if fx.get("both") == null and not Aim.area_n(fx): return { "k": "spell" }
	var out := J.lay([fx, { "everyone": null, "unburrow": null, "match": null, "line": null, "repair": null }])
	if statuses: return out
	out.erase("on")
	if fx.get("rain") != null: out.rain = J.lay([fx.rain, { "soak": null }])
	return out


## Resonance: once a wave, a spell that would break the Chain doesn't.
static func keeps_chain(s: Dictionary) -> bool:
	if not Heroes.has(s, "vesper", 1) or not Heroes.here(s) or s.hero.get("reso", -1.0) == s.wave: return false
	s.hero.reso = s.wave
	return true


## Pell hits 20% harder for each time they got up.
static func risen(s: Dictionary) -> float:
	return 1.0 + 0.2 * s.hero.get("risen", 0.0)


static func pell(s: Dictionary, foes: Array, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.swing < Heroes.SWING.pell: return
	var near := foes.filter(func(e): return Lane.near(s, e, Num.N.heroReach))
	if near.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	var now = J.find(near, func(e): return e.blocked)
	var foe: Dictionary = now if now != null else near.reduce(func(a, b): return b if b.y < a.y else a)
	s.fx.append({ "e": "hero", "what": "sweep", "id": foe.id })
	Heroes.swung(s, [foe], g)
	for e in [foe] + Heroes.behind(s, foes, foe, g):
		Heroes.hit(s, e, Heroes.DAMAGE.pell * risen(s), g)


## A card brings the hero back at full health; Pell gets up as after any fall.
static func heal(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	if h.get("fell"): return get_up(s)
	h.hp = h.max
	h.rest = false


static func pell_falls(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	h.homeUntil = s.t + UP_AGAIN
	h.fell = true
	h.falls = h.get("falls", 0.0) + 1.0
	var cost: float = s.fort.max * FALL_COST
	if Heroes.has(s, "pell", 3):  # House Silver
		var paid := minf(cost, s.fort.shield)
		s.fort.shield -= paid
		cost -= paid
	s.fort.hp = maxf(1.0, s.fort.hp - cost)  # a fall never ends the castle
	if h.falls <= 2.0 and Heroes.has(s, "pell", 1): Mana.gain_mana(s, 1.0)  # At Your Service
	var foe = J.find(Lane.live(s), func(e): return e.blocked)
	if foe != null:
		h.grudge = foe.id
		if foe.get("boss") and not foe.get("dismissed") and Heroes.has(s, "pell", 5):  # Dismissed
			foe.dismissed = true
			foe.hp -= foe.max * 0.1
	s.fx.append({ "e": "hero", "what": "falls" })


static func get_up(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	h.fell = false
	h.homeUntil = -1.0
	h.hp = h.max
	h.risen = h.get("risen", 0.0) + 1.0
	Heroes.did(s, "pell")
	s.fx.append({ "e": "hero", "what": "up" })


## Last Tide: once a siege, when the fortress would fall. Tallis is knocked out by it.
static func last_tide(s: Dictionary) -> bool:
	if s.hero.get("tide") or not Heroes.has(s, "tallow", 5) or not Heroes.here(s): return false
	s.hero.tide = true
	for e in Lane.live(s): Hurt.apply(s, e, "undertow", 100.0, -1.0)
	s.fort.hp = s.fort.max * 0.3
	s.hero.hp = 0.0
	s.fx.append({ "e": "say", "title": "Last Tide", "text": "Tallis drags every enemy back" })
	return true


## Nye raises a hedge across the road where they stand and looks after it from behind.
static func nye(s: Dictionary, foes: Array, dt: float, g: Dictionary) -> void:
	var h: Dictionary = s.hero
	Heroes.pressed(s, foes, dt)
	var hedge = h.get("hedge")
	if hedge:
		if absf(Heroes.at(s) - hedge.at) < 10.0 and Heroes.way(s) == hedge.path: hedge.hp = minf(hedge.max, hedge.hp + hedge.max * 0.02 * dt)
		if not h.get("old") and Heroes.has(s, "nye", 5) and foes.any(func(e): return e.get("boss") and absf(e.y - hedge.at) < 6.0):  # Old Growth
			h.old = true
			hedge.oak = s.t + 10.0
			s.fx.append({ "e": "say", "title": "Old Growth", "text": "The hedge can't break for 10s" })
	elif h.get("bare", -1.0) != s.wave and not foes.is_empty():
		var goal := Heroes.goal(s, foes)
		if Heroes.way(s) == goal.path and absf(Heroes.at(s) - goal.at) < 1.0:
			h.hedge = _raise(s, Heroes.way(s), Heroes.at(s) + 4.0, h.get("kept", 0.0))
			h.kept = 0.0
			s.fx.append({ "e": "hero", "what": "lay" })
	if h.swing < Heroes.SWING.nye: return
	var hit := foes.filter(func(e): return Lane.near(s, e, Num.N.heroReach + g.reach * Heroes.WIDER))
	if hit.is_empty(): return
	h.swing = 0.0
	h.sweeps += 1.0
	s.fx.append({ "e": "hero", "what": "sweep", "id": hit[0].id })
	Heroes.swung(s, hit, g)
	for e in hit: Heroes.hit(s, e, Heroes.DAMAGE.nye, g)


static func _raise(s: Dictionary, path: float, left: float, grow: float) -> Dictionary:
	var hp: float = Num.N.towerHp0 * Num.N.hedgeOwn * 0.5 * Fx.hp_scale(s) * s.eff.towerHp * Fx.gm(grow)
	var out := { "path": path, "at": minf(left, Heroes.LIMIT + 4.0), "hp": hp, "max": hp, "grow": grow }
	out.merge(Heroes.point(s, path, out.at))
	return out


## Every hedge of Nye's on the road: the one Nye looks after and the ones left behind.
static func hedges(s: Dictionary) -> Array:
	if s.heroId != "nye": return []
	return ([s.hero.hedge] if s.hero.get("hedge") else []) + s.hero.get("cuttings", [])


## An enemy at a hedge fights it instead of walking on. True while it does.
static func hedged(s: Dictionary, e: Dictionary, dt: float) -> bool:
	for h in hedges(s):
		if e.y > h.at + 1.0 or e.y < h.at - 3.0 or h.hp <= 0.0: continue
		if e.get("path", 0.0) != h.path and h.at > Heroes.fork(s.realm): continue
		e.tgt = null
		if not e.get("hedged"):
			e.hedged = true
			Heroes.did(s, "nye")
		Enemies.strike(s, e, dt)
		var oak: bool = h.get("oak", -1.0) > s.t
		if not oak: h.hp -= e.atk * Num.N.towerAtk * dt
		Hurt.apply(s, e, "thorns", 10.0 if oak else maxf(1.0, roundf(Fx.gm(h.grow))), -7.0)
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
	s.hero.kept = floorf(h.grow * 0.5) if Heroes.has(s, "nye", 1) else 0.0  # Deep Roots


## A new wave: what grows, and what a hero starts over with.
static func wave(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	if not h.on: return
	if h.get("gear") and Heroes.here(s) and h.gear.any(func(q): return J.t(Fx.of(s, q.name).get("giveGrow"))): h.grow = h.get("grow", 0.0) + 1.0
	if s.heroId == "pell":
		h.falls = 0.0
		h.grudge = -1.0
		h.risen = floorf(h.get("risen", 0.0) * 0.5) if Heroes.has(s, "pell", 4) else 0.0  # Long Memory
	Landless.wave(s)
	if s.heroId != "nye": return
	for c in h.get("cuttings", []): c.left -= 1.0
	h.cuttings = h.get("cuttings", []).filter(func(c): return c.left > 0.0)
	if not h.get("hedge") or not Heroes.here(s): return
	h.hedge.grow += 1.0
	var more: float = _raise(s, h.hedge.path, h.hedge.at, h.hedge.grow).max
	h.hedge.hp += more - h.hedge.max
	h.hedge.max = more
	if Heroes.has(s, "nye", 3) and fmod(h.hedge.grow, 3.0) == 0.0:  # Good Soil
		for i in s.slots.size():
			if not tended(s, i): continue
			if s.slots[i] != null and s.slots[i].get("sowAt") == null:
				s.slots[i].grows = true
				Board.grow_tower(s, s.slots[i], 1.0)
			if s.back[i] != null and not Fx.is_monument(s, s.back[i].card.name):
				s.back[i].grows = true
				s.back[i].grow = s.back[i].get("grow", 0.0) + 1.0


## Does the turret or Trap on this pad stand close to Nye?
static func tended(s: Dictionary, i: int) -> bool:
	return s.heroId == "nye" and Heroes.here(s) and RealmMap.gap(Lane.pad_at(s, i), s.hero, Num.N.laneWidth) <= TENDS


## Windbreak: turrets near Nye take less damage.
static func shelter(s: Dictionary, i: int) -> float:
	return 0.7 if Heroes.has(s, "nye", 2) and tended(s, i) else 1.0


## Grudge: the enemy that knocked Pell down.
static func grudge(s: Dictionary, e: Dictionary) -> bool:
	return s.heroId == "pell" and e.id == s.hero.get("grudge", -1.0) and Heroes.has(s, "pell", 2)


## Leftovers: a Trap that ran out leaves 3 charges.
static func leftovers(s: Dictionary, i: int) -> void:
	if not Heroes.has(s, "garrow", 3): return
	for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]].slice(0, 1):
		for by in [-4.0, 0.0, 4.0]: lay(s, stop.path, stop.at + by)
