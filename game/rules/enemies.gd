class_name Enemies
## What enemies do in a step: walk, dig, fight turrets, shoot, and the bosses' skills.

static var _near := {}  ## the places of the road that lie closest to the pads


## What this tick's walk looks up again and again. "foes" are those on the road now: whoever dies later in the tick stays in it.
static func survey(s: Dictionary) -> Dictionary:
	var foes := Lane.alive(s)
	var road := { "foes": foes, "watches": [], "zones": [], "walls": [], "trenches": [], "pulls": [], "held": 0.0 }
	for pair in Traps.at_work(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f) or Deals.rests(s, f): continue
		var fx := Fx.of(s, f.card.name)
		var on := { "f": f, "fx": fx, "p": Lane.pad_at(s, pair[1]), "g": Reach.gear_of(s, f), "r": Reach.trap_reach_of(s, f) }
		if fx.get("watchFire"): road.watches.append(on)
		if ["moat", "bank", "barrow", "zone", "cairn"].any(func(k): return fx.get(k)) or fx.get("caldera") and fx.get("on"): road.zones.append(on)
		if fx.get("trench"): road.trenches.append(on)
		if Fx.is_wall(f.card.name): road.walls.append(on)
	for pair in Lane.forts(s):
		if Fx.trap_on(pair[0]) and Imbue.on_has(s, pair[0], "drag"):
			road.pulls.append({ "f": pair[0], "p": Lane.pad_at(s, pair[1]), "r": Reach.trap_reach_of(s, pair[0]) })
	road.pads = range(s.slots.size()).map(func(i): return Lane.pad_at(s, i))
	road.stops = range(s.slots.size()).filter(func(i): return s.slots[i] != null and stop_n(s, s.slots[i]) > 0.0)
	road.hold = Heroes.holds(s) if s.hero.on and s.hero.homeUntil < s.t and Heroes.HOLDS.has(s.heroId) else 0.0  # enemies the hero can stop
	return road


## Watch Fire: Burrowing enemies within its range come up.
static func look_out(s: Dictionary, road: Dictionary) -> void:
	for on in road.watches:
		for e in road.foes:
			if Lane.under(s, e) and RealmMap.gap(Lane.ep(s, e), on.p, Num.N.laneWidth) <= on.fx.get("watchReach", Num.N.monReach):
				Lane.surface(s, e)


static func move_all(s: Dictionary, road: Dictionary, dt: float) -> void:
	road.coulter = J.find(road.foes, func(e): return e.get("boss") == "Coulter the Ploughman")
	for e in J.sort(road.foes, func(a, b): return a.y - b.y):
		if not e.dead: _move(s, road, e, dt)


## One enemy's tick: what it walks through, who stops it, whom it hits; and if nobody does, it walks on.
static func _move(s: Dictionary, road: Dictionary, e: Dictionary, dt: float) -> void:
	var at := Lane.ep(s, e)
	if Omens.down(s, e): return
	if e.get("gone"):
		e.y -= Num.N.enemySpeed * Omens.RUNS * dt
		if e.y <= 0.0: Omens.walked_past(s, e)
		return
	if Lane.under(s, e):
		_dig_on(s, road, e, dt)
		return
	if e.get("boss") == "The Gleaners": _glean(s, road, at)
	_walk_patches(s, e, at, dt)
	if e.dead: return
	_walk_zones(s, road, e, at, dt)
	if e.dead: return
	if e.has("goOn") and Hurt.held(s, e): e.goOn += dt  # it walks on for its full time
	if Frost.frozen(s, e):
		strike(s, e, dt)  # Thorns go on hurting
		return
	if road.cold or e.get("astray", -1.0) > s.t:  # Fog Lantern: it has lost its way
		Omens.back_off(s, e, dt)
		return
	if e.has("dash"):
		Bosses.dashes(s, e, dt)
		return
	var stroll := e.has("stroll")
	e.blocked = _blocked(s, road, e, stroll)
	if e.blocked:
		s.hero.hp -= Frost.might(s, e) * dt
		strike(s, e, dt)
		return
	if Hurt.stacks(s, e, "stun") > 0.0: return
	if e.get("hook") != null: return Vaelbrine.hauls(s, e, dt)
	if e.get("boss") and (Bosses.turns(e.boss) and Bosses.stands(e) or Vulkrave.hunts(s, e, dt)): return
	if not stroll and (_at_hedge(s, e, dt) or HeroFights.hedged(s, e, dt)): return
	if e.get("ranged"):
		if Omens.shot_at(s, e, dt): return
		if not e.get("boss") and _shoots(s, road, e, at, dt): return
	if _fights(s, road, e, at, stroll, dt): return
	if s.get("deals") and Deals.shut(s, e): return
	_walk(s, road, e, stroll, dt)


## Under the road an enemy only walks: nothing there touches it.
static func _dig_on(s: Dictionary, road: Dictionary, e: Dictionary, dt: float) -> void:
	if road.cold:
		Omens.back_off(s, e, dt)
		return
	e.blocked = false
	e.tgt = null
	if e.get("down") != null: return
	e.y = maxf(0.0, e.y - Num.N.enemySpeed * Hurt.slow(s, e) * Lane.gait(e) * dt)


## The Gleaners eat thorn patches, and Seeds.
static func _glean(s: Dictionary, road: Dictionary, at: Dictionary) -> void:
	var left: Array = s.patches.filter(func(p): return RealmMap.gap(at, p, Num.N.laneWidth) > Num.N.patchR)
	if left.size() < s.patches.size(): Ledger.note(s.led, "f:glean")
	s.patches = left
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and t.get("sowAt") != null and RealmMap.gap(at, road.pads[i], Num.N.laneWidth) <= Num.N.bossContact * 2.0:
			Ledger.note(s.led, "f:glean")
			Board.fall_pad(s, i)


## Thorn patches: Drag 1, Thorns and damage while an enemy walks through (they grow each wave).
static func _walk_patches(s: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> void:
	for p in s.patches:
		if RealmMap.gap(at, p, Num.N.laneWidth) <= Num.N.patchR:
			Hurt.apply_on(s, e, { "drag": 1.0, "thorns": maxf(1.0, J.rnd(Fx.gm(p.grow))) }, p.uid, 1.0)
			Traps.fort_damage(s, e, Num.N.patchDps * Fx.gm(p.grow) * dt)


## What a Trap does to each enemy in reach: worked out once a step, and again after a death, which can make it stronger.
static func _hits(s: Dictionary, on: Dictionary) -> Dictionary:
	if on.get("kills") != s.kills:
		on.kills = s.kills
		on.hits = Reach.fort_hits(s, on.f)
	return on.hits


## Moats, zones, walls and trenches: an enemy that passes close gets their statuses and damage.
static func _walk_zones(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> void:
	for on in road.zones:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h := _hits(s, on)
		Traps.zone_under(s, on.f, e, on.g)
		var bare: bool = on.fx.get("dealMirror") and not Frost.frozen(s, e)  # The Cruel Mirror
		Hurt.apply_on(s, e, _twice_drag(h.on) if e.swift else h.on, on.f.uid, 1.5)
		if not e.moated and on.fx.get("moatUndertow") and on.f.t == 0.0:
			on.f.t = 1.0
			Hurt.apply(s, e, "undertow", 1.0, on.f.uid)
		if not bare: Traps.fort_damage(s, e, h.dps * dt, Traps.gear_vs(s, e, on.g))
		e.moated = true
	for on in road.pulls:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) <= on.r: Hurt.apply(s, e, "drag", 1.0, on.f.uid + 0.5, 1.5)
	for on in road.walls:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h := _hits(s, on)
		Traps.zone_under(s, on.f, e, on.g)
		Hurt.apply_on(s, e, h.on, on.f.uid, 1.0)
		Traps.fort_damage(s, e, h.dps * dt, Traps.gear_vs(s, e, on.g))
	for on in road.trenches:
		if RealmMap.gap(at, on.p, Num.N.laneWidth) > on.r: continue
		var h: Dictionary = _hits(s, on).on
		var burn: float = h.burn * (Num.N.trapBonus if e.swift else 1.0)
		if Hurt.stacks(s, e, "burn") < burn: Hurt.apply(s, e, "burn", burn, on.f.uid, 9999.0 if on.fx.get("dealForever") else Num.N.statusS)
		for k in h: if k != "burn": Hurt.apply(s, e, k, h[k], on.f.uid)
		Traps.zone_under(s, on.f, e, on.g)


## The Trap bonus of moats doubles their Drag.
static func _twice_drag(on: Dictionary) -> Dictionary:
	return on.merged({ "drag": on.drag * Num.N.trapBonus }, true) if on.get("drag") else on


## Does the hero hold this enemy, or an Omen?
static func _blocked(s: Dictionary, road: Dictionary, e: Dictionary, stroll: bool) -> bool:
	if stroll: return false
	if road.held < road.hold and Lane.near(s, e, Num.N.heroHold) and e.y > 0.0:
		road.held += 1.0
		return true
	return Omens.held(s, e)


## Your own hedge (Hedge Laying) and blocks of stone (Falling Masonry): nothing on foot passes them until they break.
static func _at_hedge(s: Dictionary, e: Dictionary, dt: float) -> bool:
	if s.ownHedge == null and not s.blocks or _pushes_on(s, e): return false
	var h = s.ownHedge if s.ownHedge != null and _meets(e, s.ownHedge.y) else null
	if h == null: h = J.find(s.blocks, func(b): return _meets(e, b.ys.get(J.k(e.get("path", 0.0)))))
	if h == null: return false
	e.tgt = null
	h.hp -= Frost.might(s, e) * Num.N.towerAtk * dt
	strike(s, e, dt)
	if h.thorns: Hurt.apply(s, e, "thorns", h.thorns, h.uid)
	if h.hp > 0.0: return true
	if is_same(h, s.ownHedge): s.ownHedge = null
	else: s.blocks.erase(h)
	return true


static func _meets(e: Dictionary, y: Variant) -> bool:
	return y != null and e.y <= y + 1.0 and e.y >= y - 3.0


## Whether a ranged enemy with a turret in reach stands and shoots. It walks on for a while when nothing has hit it for
## N.rangedUnhit seconds or it has stood for N.rangedStand, so no wave can stand still forever.
static func stands(s: Dictionary, e: Dictionary) -> bool:
	if s.t < e.get("goOn", 0.0): return false
	if s.t - e.get("stoodAt", -9.0) > 0.5: e.stand = { "from": s.t, "hit": s.t, "hp": e.hp }
	e.stoodAt = s.t
	var st: Dictionary = e.stand
	if e.hp < st.hp: st.hit = s.t
	st.hp = e.hp
	if s.t - st.hit < Num.N.rangedUnhit and s.t - st.from < Num.N.rangedStand: return true
	e.goOn = s.t + Num.N.rangedGoOn
	return false


## How much a pad draws enemies: towers 10, low-profile siege towers 4; forts and empty pads 0 (forts can't be attacked).
static func threat_of(s: Dictionary, i: float) -> float:
	var t = J.at(s.slots, i)
	if t == null or t.get("sowAt") != null:
		return 0.0  # enemies ignore a Seed
	return Num.N.threatTaunt if Fx.of(s, t.card.name).get("taunt") else tower_threat(t.card.name)


static func tower_threat(name: String) -> float:
	return Num.N.threatLow if Fx.is_low(name) else Num.N.threatTower


## The turret with the highest Threat within `reach` of a spot (the nearest on a tie), -1 for none.
static func _prey(s: Dictionary, road: Dictionary, at: Dictionary, reach: float) -> float:
	var best := -1.0
	var most := 0.0
	var least := 1e9
	for i in road.pads.size():
		var d := RealmMap.gap(at, road.pads[i], Num.N.laneWidth)
		if d > reach: continue
		var threat := threat_of(s, i)
		if threat > most or (threat and threat == most and d < least):
			best = i
			most = threat
			least = d
	return best


## A ranged enemy stops to shoot a turret. It keeps to the turret it started on until one of
## them falls or it is moved out of reach.
static func _shoots(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, dt: float) -> bool:
	var pad: float = e.lock if e.get("lock") != null else -1.0
	if pad < 0.0 or s.slots[pad] == null or s.slots[pad].uid != e.get("lockUid") or RealmMap.gap(at, road.pads[pad], Num.N.laneWidth) > Num.N.rangedReach:
		pad = _prey(s, road, at, Num.N.rangedReach)
	if pad >= 0.0 and not Omens.star(s) and stands(s, e):
		var t: Dictionary = s.slots[pad]
		e.lock = pad
		e.lockUid = t.uid
		Hurt.hurt_turret(s, t, Frost.might(s, e) * Num.N.towerAtk * Num.N.rangedAtk * dt * Traps.guard_at(s, pad))
		strike(s, e, dt, t)
		_show_shot(s, e, at, road.pads[pad])
		if t.hp <= 0.0: Board.fall_pad(s, pad)
		return true
	return false


static func _show_shot(s: Dictionary, e: Dictionary, at: Dictionary, to: Dictionary) -> void:
	if s.t < e.get("shotT", 0.0): return
	e.shotT = s.t + 1.0
	s.fx.append({ "e": "eshot", "id": e.id, "x": at.x, "y": at.y, "x2": to.x, "y2": to.y })


## Most enemies hit a turret as they walk by. Armoured ones, Elites and bosses stop until it falls. Swift ones run past. Traps are never attacked and never block.
static func _fights(s: Dictionary, road: Dictionary, e: Dictionary, at: Dictionary, stroll: bool, dt: float) -> bool:
	e.tgt = null
	if (e.swift and not e.get("boss") and not road.stops) or s.t < e.get("goOn", 0.0) or stroll or Omens.star(s):
		return false
	var pad := _called(s, road, e)
	var stops := pad >= 0.0
	if not stops: pad = -1.0 if e.swift and not e.get("boss") else _prey(s, road, at, Num.N.bossContact if e.get("boss") else Num.N.contact)
	if pad < 0.0:
		return false
	var t: Dictionary = s.slots[pad]
	e.tgt = pad
	Hurt.hurt_turret(s, t, Frost.might(s, e) * Num.N.towerAtk * dt * Traps.guard_at(s, pad))
	strike(s, e, dt, t)
	if t.hp <= 0.0: Board.fall_pad(s, pad)
	if e.armoured or e.get("boss") or e.get("elite") or stops: return true
	e.by = s.t  # it strikes as it goes by
	return false


## Buttressed Base, Elder Hedge: so many enemies at a time stop at this turret to fight it.
static func stop_n(s: Dictionary, t: Dictionary) -> float:
	return J.reduce(t.equips, Fx.of(s, t.card.name).get("stopN", 0.0), func(a: float, q): return a + Fx.of(s, q.name).get("stopN", 0.0))


## The turret that makes this enemy stop where the road comes closest to it, or -1. The turret has to have that place in range.
static func _called(s: Dictionary, road: Dictionary, e: Dictionary) -> float:
	for i in road.stops:
		if s.slots[i] == null: continue
		var y := _closest(s, i, e.get("path", 0.0))
		if y >= 0.0 and e.y <= y + 1.0 and e.y >= y - 4.0 and _stops(s, s.slots[i], e): return i
	return -1.0


## How far down this road the place is that lies closest to a pad, -1 if the turret there doesn't reach it.
static func _closest(s: Dictionary, i: int, path: float) -> float:
	var key := "%s:%s:%s" % [RealmMap.map_of(s.realm).name, s.padIds[i], path]
	if not _near.has(key):
		var m := RealmMap.map_of(s.realm)
		var to := Lane.pad_at(s, i)
		var best := { "y": 0.0, "gap": INF }
		for y in range(4, 92):
			var gap := RealmMap.gap(RealmMap.point_at(m.paths[int(path)], y, 0.0, Num.N.laneWidth), to, Num.N.laneWidth)
			if gap < best.gap: best = { "y": float(y), "gap": gap }
		_near[key] = best
	return _near[key].y if _near[key].gap <= Reach.reach_at(s, i) else -1.0


static func _stops(s: Dictionary, t: Dictionary, e: Dictionary) -> bool:
	if _pushes_on(s, e): return false
	var most := stop_n(s, t)
	if not most: return false
	if t.get("stopT") != s.t:
		t.stopT = s.t
		t.stops = 0.0
	t.stops += 1.0
	return t.stops <= most


## Thorns: an enemy striking a turret, the hero or the walls takes N.thornDps a second per stack; one striking a turret also gets
## the turret's own strike statuses, and Elder Hedge grows every hitGrow seconds of hits.
static func strike(s: Dictionary, e: Dictionary, dt: float, on = null) -> void:
	var th: float = Hurt.stacks(s, e, "thorns")
	if th:
		var was := Hurt.source(s, "status")
		Hurt.damage(s, e, Num.N.thornDps * th * dt)
		s.cast = was
	if on == null:
		return
	var fx = Fx.of(s, on.card.name)
	if fx.get("strikeOn") != null:
		Hurt.apply_on(s, e, fx.strikeOn, on.uid)
	if fx.get("hitGrow"):
		on.hitT = on.get("hitT", 0.0) + dt
		while on.hitT >= fx.hitGrow:
			on.hitT -= fx.hitGrow
			Board.grow_tower(s, on, 1.0)


static func _walk(s: Dictionary, road: Dictionary, e: Dictionary, stroll: bool, dt: float) -> void:
	var speed: float = Num.N.enemySpeed * _haste(s, road, e) * Hurt.slow(s, e)
	# Coulter's furrow: enemies just behind him walk faster
	var ahead_of = road.coulter
	if ahead_of != null and not is_same(ahead_of, e) and e.y > ahead_of.y and e.y - ahead_of.y < 20.0: speed *= 1.3
	if e.get("by", -1.0) == s.t: speed *= Num.N.passing
	speed *= Lane.gait(e) * _restless(s, e)
	if s.get("deals"): speed *= Deals.haste(s, e)
	var to: float = maxf(0.0, e.y - speed * dt)
	e.y = Frost.held_at(s, e, to, road.ice) if road.ice else to
	if e.y > Num.N.lane: e.anew = s.t  # its time on the road counts from where turrets can stand
	if e.y > 0.0:
		return
	if stroll:
		Omens.walked_past(s, e)
		return
	_through(s, e)


## It is through the gate: it costs lives and is gone, without a reward. A boss comes back later.
static func _through(s: Dictionary, e: Dictionary) -> void:
	var hurt: float = 0.0 if Trophies.gulps(s, e) else costs(s, e) * s.eff.fortTaken
	if e.get("boss"):
		s.slipped = true
		Bosses.ends(s, e, false)
	e.dead = true
	e.hp = 0.0
	Ledger.note(s.led, "through")
	Hurt.hit_fort(s, hurt)
	s.fx.append({ "e": "through", "id": e.id, "dmg": hurt, "path": J.nn(e.get("path"), 0.0), "boss": J.t(e.get("boss")) })


## The lives an enemy costs when it gets through. Bosses that come as a group cost as much together as one alone.
static func costs(s: Dictionary, e: Dictionary) -> float:
	if e.get("boss"): return Num.N.leakRealmBoss if Lane.REALM_BOSS.has(e.boss) else ceilf(Num.N.leakBoss / Lane.boss_at(s.realm, s.bossAt).get("n", 1.0))
	if e.get("elite"): return Num.N.leakElite
	return Num.N.leak * (0.3 if e.get("shard") else e.get("pay", 1.0))


## Whoever is on the road for long pushes on, faster and faster. A boss does once its turns are over.
static func _restless(s: Dictionary, e: Dictionary) -> float:
	var calm: float = Lane.turns(e.boss) * Num.N.turnS if e.get("boss") else Num.N.calmS
	return 1.0 + maxf(0.0, Lane.been(s, e) - calm) / Num.N.restlessS


## Nothing you build stops such an enemy any more, or a wall that is repaired all the time would hold a siege for ever.
static func _pushes_on(s: Dictionary, e: Dictionary) -> bool:
	return _restless(s, e) > 1.0


## A Swift boss has its haste in its turns: slowed, it walks like the others.
static func _haste(s: Dictionary, road: Dictionary, e: Dictionary) -> float:
	if Lane.big(e): return minf(1.0, Lane.turns(Lane.big(e)) / 3.0) if e.swift and _slowed(s, road, e) else 1.0
	if not e.swift or _slowed(s, road, e): return 1.0
	return Num.N.swiftMult


## Swift enemies walk like others near a Watch Fire.
static func _slowed(s: Dictionary, road: Dictionary, e: Dictionary) -> bool:
	return road.watches.any(func(on): return RealmMap.gap(Lane.ep(s, e), on.p, Num.N.laneWidth) < on.fx.get("watchReach", Num.N.monReach) + 5.0)


## Enemies walk around each other: one that comes up behind a slower or standing one moves to the freer side of the road.
## Nothing ever stops for the enemy in front; without room it passes through.
static func _walk_around(s: Dictionary, dt: float) -> void:
	var all := Lane.alive(s)
	for e in all:
		if e.get("boss") or e.get("v", 0.0) <= 0.0: continue
		var push := 0.0
		var y: float = e.y
		for o in all:
			var up: float = y - o.y
			if up < -1.0 or up > 6.0 or o.get("v", 0.0) >= e.v or is_same(o, e) or o.get("path", 0.0) != e.get("path", 0.0): continue
			var side: float = e.x - (0.5 if o.get("boss") else o.x)
			if absf(side) >= 0.4: continue
			push += (1.0 if side > 0.0 or (side == 0.0 and int(e.id) % 2 == 0) else -1.0) * (0.4 - absf(side))
		if push == 0.0: continue
		if (push < 0.0 and e.x < 0.05) or (push > 0.0 and e.x > 0.95): push = -push  # at the edge: the other way round
		e.x = clampf(e.x + signf(push) * dt * 0.5, 0.0, 1.0)


static func watch_walk(s: Dictionary, dt: float) -> void:
	_walk_around(s, dt)
	for e in s.enemies:
		if e.dead or e.spawnAt > s.t: continue
		e.v = clampf((e.get("wasY", e.y) - e.y) / dt, -Num.N.enemySpeed * 3.0 if Omens.cold(s) else 0.0, Num.N.enemySpeed * 3.0)
		e.wasY = e.y
