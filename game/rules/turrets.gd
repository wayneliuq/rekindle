class_name Turrets
## Turrets at work: how strong each one is now, and its shots.


## What all turrets share this tick.
static func tower_ctx(s: Dictionary) -> Dictionary:
	var names := {}
	var equips := {}
	var roots := []  # The World Root: what each gives the other turrets
	var count := 0
	for t in s.slots:
		if t == null: continue
		count += 1
		names[Evo.base(t.card.name)] = true
		var share = Fx.of(s, t.card.name).get("share")
		if share: roots.append([t.uid, share * (Fx.gm(t.get("grow", 0.0)) - 1.0)])
		for q in t.equips: equips[q.name] = true
	var banner := 0.0
	var all: float = s.green  # First Green, The Undying Forge, The Elder Grove
	var quick := 1.0  # High Tide Shrine
	var armed := 0.0  # Forge of Broken Swords: for turrets with an equip
	var guard := 0.0  # Drowned Bastion: for turrets with a Shield, once however many stand
	var rich := 0.0  # Mother Oak: damage for each wave of growth
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f): continue
		var fx := Fx.of(s, f.card.name)
		if fx.get("dealUnlike") and names.size() < count: continue
		banner += Reach.fort_hits(s, f).banner * (names.size() + (equips.size() if fx.get("bannerEquips") else 0))
		rich += fx.get("rich", 0.0) * Fx.f_mult(s, f)
		var more: float = fx.get("allDmg", 0.0) * Fx.f_mult(s, f)
		if fx.has("dealArmed"): armed += more * fx.dealArmed
		elif not fx.has("dealQuiet") or s.t - s.get("castAt", -99.0) >= fx.dealQuiet: all += more
		guard = maxf(guard, fx.get("guardDmg", 0.0))
		quick += fx.get("allRate", 0.0) * Fx.f_mult(s, f) * Deals.pulse(s, f, fx)
	var heat := Board.heat_of(s)
	var rush: float = 1.5 if s.sk.get("Deep Current") and s.aff >= 20.0 else 1.0
	var stand: float = 1.5 if Fx.has_line(s, "Last Stand") and s.fort.hp < s.fort.max * 0.25 else 1.0
	var c := {
		"banner": banner, "rich": rich, "all": all, "armed": armed, "guard": guard, "roots": roots, "heatGain": heat.heatGain, "overheat": heat.overheat,
		"horn": (RuneActs.ARDOR if s.ardorTo > s.t else 1.0) * Landless.beat(s) * (s.hornRate if s.hornUntil > s.t else 1.0),
		"skillRate": s.eff.towerRate * rush * stand * quick,
		"moored": HeroFights.moored(s), "strong": Frost.strong(s),
	}
	Deals.shared(s, c)
	return c


## How much more a turret deals beside a Watch Fire.
static func watch_x(s: Dictionary, pad: float) -> float:
	if not Lane.placed(s, pad): return 0.0
	var x := 0.0
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f): continue
		var fx := Fx.of(s, f.card.name)
		if not fx.get("watchFire"): continue
		var d := RealmMap.gap(Lane.pad_at(s, pad), Lane.pad_at(s, pair[1]), Num.N.laneWidth)
		if d <= fx.get("watchReach", Num.N.monReach) or Runes.has(f.card, "Oculus"):
			x += fx.get("watchPct", Num.N.watchPct) * Fx.f_mult(s, f) * Deals.warms(s, f, pair[1], int(pad))
	return x


## A turret's numbers before the enemy it hits: damage of a shot, shots a second, statuses, equips and Neighbours. Null where no
## turret stands. `c` is tower_ctx(), for whoever asks for many.
static func tower_calc(s: Dictionary, i: float, c = null):
	var tu = J.at(s.slots, i)
	if tu == null: return null
	var fx := Fx.of(s, tu.card.name)
	if fx.get("k") != "turret": return null
	if c == null: c = tower_ctx(s)
	var k := Reach.HITS.duplicate(true)
	k.merge({
		"tu": tu, "fx": fx,
		"rate": fx.sps * Runes.rate(tu.card) * c.horn * c.skillRate * _kin(s, tu, fx) * (1.0 + fx.get("affRate", 0.0) * s.aff),
		"pierce": fx.get("pierce", 1.0) if fx.hit == "pierce" else 0.0,
		"on": Fx.pow_on(fx.get("on", {}), tu.card.get("pow", 1.0)).duplicate(),
		"vsThorn": fx.get("vsThorned", 0.0), "boom": fx.get("boom", 0.0), "undertowFirst": 0.0, "noOverheat": fx.get("noOverheat", false), "heatTop": 1.0,
	}, true)
	var worn: float = (1.0 if tu.equips else s.eff.bareTowerDmg) * (1.0 + _wear(s, i, k)) * Runes.stands(s, tu.card)
	if Lane.placed(s, i): _neighbours(s, i, k)
	var own := _turret_x(s, i, k, c)
	var aff: float = s.affMax if fx.get("keepAff") else Epic.aff(fx, s.aff) + Deals.aff(s, fx)  # Reef Turret
	var base: float = fx.dmg + fx.get("perAff", 0.0) * aff / fx.sps + fx.get("allIn", 0.0) * tu.card.get("x", 0.0) / fx.sps
	var strong: float = own * Num.N.turretMult * s.eff.towerDmg * worn * tu.card.get("pow", 1.0)
	k.power = (strong * (1.0 + Num.N.mergeBonus * (tu.lvl - 1.0)) * Fx.gm(tu.get("grow", 0.0)))
	k.shotDmg = k.power * base
	# Pyre Engine: +DPS per Burn stack on its target
	k.perBurn = 0.0
	if fx.get("perBurn"):
		k.perBurn = own * fx.perBurn * Num.N.turretMult * s.eff.towerDmg * worn * tu.card.get("pow", 1.0) * Fx.lvl_mult(s, tu.lvl) / fx.sps
	k.mul = (1.0 + c.banner) * (1.0 + watch_x(s, i))
	if s.get("deals"): Deals.on_turret(s, i, k, c)
	return k


## Archer Lofts shoot faster for each other one.
static func _kin(s: Dictionary, tu: Dictionary, fx: Dictionary) -> float:
	if not fx.get("kin"): return 1.0
	var own := Evo.base(tu.card.name)
	return 1.0 + fx.kin * s.slots.filter(func(t): return t != null and t.uid != tu.uid and Evo.base(t.card.name) == own).size()


## Adds up what a turret's equips give it. Returns their damage share.
static func _wear(s: Dictionary, i: float, k: Dictionary) -> float:
	var dmg := 0.0
	var rate := 0.0
	var all := Reach.equips_of(s, i)
	var by: float = Reach.near(s, int(i), Reach.reach_at(s, i)).size() if Lane.placed(s, i) and all.any(func(eq): return Fx.of(s,
		eq.name).get("perNear")) else 0
	for eq in all:
		var q := Fx.of(s, eq.name)
		if q.get("k") != "equip": continue
		var x: float = eq.get("part", 1.0)  # a part of one, through a Crown Gear
		var part: float = minf(1.0, x)
		var a := Reach.equip_adds(q, eq.get("pow", 1.0) * Runes.bond(eq, k.tu.lvl), eq.get("stoke"))
		var now := Reach.worn_now(s, eq, q, k.tu.equips.size(), by)
		dmg += a.dmg + eq.get("bite", 0.0) * x + now.x  # Abyssal Harpoon: what it has gained so far
		rate += a.rate + now.y
		for st in a.on: k.on[st] = k.on.get(st, 0.0) + a.on[st]
		if q.get("noOverheat"): k.noOverheat = true
		if q.get("heatTop"): k.heatTop = maxf(k.heatTop, 1.0 + (q.heatTop - 1.0) * part)
		if q.get("pierce"): k.pierce = maxf(k.pierce, ceilf(q.pierce * x))
		Reach.worn_hits(k, q, x)
		if q.get("undertowFirst"): k.undertowFirst = maxf(k.undertowFirst, 1.0 if q.undertowFirst is bool else q.undertowFirst)
	k.rate *= 1.0 + rate
	return dmg


## Neighbours: turrets within a card's own range. A Tide Bell makes them stronger against Dragged enemies.
static func _neighbours(s: Dictionary, i: float, k: Dictionary) -> void:
	for j in s.slots.size():
		var nb = s.slots[j]
		if nb == null or j == i: continue
		var fx := Fx.of(s, nb.card.name)
		if not fx.get("bell") and nb.equips.is_empty() and not Imbue.on_has(s, nb, "rally"): continue  # it gives its neighbours nothing
		var close: bool = fx.get("k") == "turret" and RealmMap.gap(Lane.pad_at(s, i), Lane.pad_at(s, j), Num.N.laneWidth) <= Reach.reach_t(s, nb)
		if close and Imbue.on_has(s, nb, "rally"): k.rate *= 1.0 + Imbue.RALLY
		if fx.get("bell") and (close or fx.get("bellAll")): k.vsDrag += fx.get("bellBonus", 0.25)


## What makes one turret hit harder than its numbers say; its rate changes along the way.
static func _turret_x(s: Dictionary, i: float, k: Dictionary, c: Dictionary) -> float:
	var x := 1.0
	var tu: Dictionary = k.tu
	# Leviathan Tooth (heirloom): the highest-cost turret fires twice as fast, the others deal less
	if s.eff.topTowerRate != 1.0 or s.eff.otherTowers != 1.0:
		if top_tower(s) == i: k.rate *= s.eff.topTowerRate
		else: x *= s.eff.otherTowers
	if s.sp.rallyUntil > s.t: x *= Gifts.RALLY
	if s.omen: x *= Omens.strength(s, int(i), tu)
	if c.moored == i: k.rate *= HeroFights.MOORED
	if s.lasting: k.rate *= 1.0 + Fx.last_sum(s, "turretRate") + Fx.last_sum(s, "ratePerBig") * s.bigDown + (Fx.last_sum(s,
		"topRate") if Landless.best_turret(s) == int(i) else 0.0)
	if tu.get("builtAt", -99.0) > s.t - s.eff.freshRate: k.rate *= Trophies.FRESH
	if s.eff.bestDmg != 1.0 and Landless.best_turret(s) == int(i): x *= s.eff.bestDmg
	if s.eff.besideDmg != 1.0 and Trophies.beside(s, i): x *= s.eff.besideDmg
	if c.strong: x *= 1.0 + c.strong
	if k.fx.get("lode"): x *= 1.0 + k.fx.lode * s.spentAll
	var all: float = c.all + (c.armed if tu.equips else 0.0) + (c.guard if Shields.of(tu) else 0.0)
	if all: x *= 1.0 + all
	for r in c.roots: if r[0] != tu.uid: x *= 1.0 + r[1]
	if c.rich: x *= 1.0 + c.rich * tu.get("grow", 0.0)
	return x


## The tower with the highest printed cost (Leviathan Tooth).
static func top_tower(s: Dictionary) -> float:
	var best := -1.0
	var most := -1.0
	for i in s.slots.size():
		if s.slots[i] == null:
			continue
		var name: String = s.slots[i].card.name
		var cost: float = 6.0 if Fx.costs_x(name) else Cards.CARD[name].cost
		if cost > most:
			most = cost
			best = i
	return best


## What a crit every Nth shot is worth, averaged over all shots.
static func crit_avg(k: Dictionary) -> float:
	return 1.0 + (k.critMult - 1.0) / k.critEvery if k.critEvery else 1.0


## Shots a second: one a tick at most.
static func pace(k: Dictionary) -> float:
	return minf(k.rate, 1.0 / Num.N.tick)


## What a tower deals per second to a plain enemy (no statuses, no armour), with everything that scales it.
static func dps_of(s: Dictionary, k) -> float:
	return k.shotDmg * pace(k) * k.mul * crit_avg(k) * Hurt.all_x(s) if k != null else 0.0


static func tower_dps(s: Dictionary, i: float) -> float:
	return dps_of(s, tower_calc(s, i))


static func run(s: Dictionary, dt: float) -> void:
	Board.jumps(s)
	_volleys(s, dt)
	var c := tower_ctx(s)
	var from: int = s.fx.size()
	for on in Lane.turrets(s):
		Hurt.lands(s, from)  # what the turret before this one did
		from = s.fx.size()
		_turret_acts(s, on[1], tower_calc(s, on[1], c), c, dt)
	Hurt.lands(s, from)


## Snare Strings: every few seconds its turret and all in range fire at once.
static func _volleys(s: Dictionary, dt: float) -> void:
	for on in Lane.turrets(s):
		for q in on[0].equips:
			var every: float = Fx.of(s, q.name).get("volleyS", 0.0)
			if not every or floorf(s.t / every) <= floorf((s.t - dt) / every): continue
			on[0].cd = 0.0
			for j in Reach.near(s, on[1], Reach.reach_at(s, on[1])): s.slots[j].cd = 0.0


## One turret's tick: it warms up, and fires at what is in range when its next shot is due.
static func _turret_acts(s: Dictionary, i: int, k: Dictionary, c: Dictionary, dt: float) -> void:
	var tu: Dictionary = k.tu
	var fx: Dictionary = k.fx
	if fx.get("bell") and Deals.pulse(s, tu, fx): _ring(s, i, tu, fx, dt)
	if fx.get("drawS"):  # Windmill Battery
		tu.drawT = tu.get("drawT", 0.0) + dt
		if tu.drawT >= fx.drawS:
			var c_ = Piles.draw(s)
			if c_ != null:
				tu.drawT = 0.0
				if fx.has("dealMill"): c_.hotTo = s.t + fx.dealMill
	if k.shotDmg <= 0.0 and not fx.get("perBurn") or c.quiet.has(i) or k.rate <= 0.0: return
	if TurretStatus.stops(s, tu, i): return
	var rate: float = k.rate
	if fx.get("heat") or k.noOverheat or Fx.last_sum(s, "hot"):
		var flares: bool = J.t(fx.get("flare"))  # Sun Colossus: no Overheat, and nothing keeps it from its blast
		var hot := Board.heat_rate(s, tu, dt, c.heatGain, c.overheat, k.merged({ "noOverheat": false }, true) if flares else k,
			func(): return not flares and Spells.reflex(s, "heat", i))
		if flares and tu.get("hot", 0.0) > 0.0:
			tu.hot = 0.0
			Hurt.source(s, "turret", tu.card.name, tu.uid)
			Epic.flare(s, i, k)
		if not hot:
			if fx.has("dealNova") and not tu.get("nova"):
				tu.hot = tu.get("hot", 0.0) * fx.dealNap
				Hurt.source(s, "turret", tu.card.name, tu.uid)
				Epic.flare(s, i, k)
			tu.nova = true
			return
		tu.nova = false
		rate *= hot
	tu.cd = maxf(tu.cd - dt, -dt)  # one shot a step at most, and what is over that is not saved up
	if tu.cd > 0.0: return
	tu.cd += 1.0 / rate
	Hurt.source(s, "turret", tu.card.name, tu.uid)
	var me := Lane.pad_at(s, i)
	var reach := Reach.reach_at(s, i)
	var close := func(e): return RealmMap.gap(Lane.ep(s, e), me, Num.N.laneWidth) <= reach
	var foes: Array = Lane.live(s).filter(close)
	if s.fogs: foes = foes.filter(func(e): return not Vaelbrine.hides(s, e, me, reach))
	if not foes:
		tu.cd = maxf(tu.cd, 0.0)
		return
	if foes.size() >= 3: tu.crowdW = true  # Scythe Wheel grows twice as fast after a wave with a crowd in range
	J.sort(foes, func(a, b): return a.y - b.y)
	if Omens.on(s, "sneak"): foes = foes.filter(func(e): return not e.get("stroll")) + foes.filter(func(e): return e.get("stroll"))  # who harms nobody can wait
	_shoot(s, i, k, foes, c)
	if not k.twice: return
	tu.turns = tu.get("turns", 0.0) + 1.0
	foes = foes.filter(func(e): return not e.dead)
	if fmod(tu.turns, k.twice) == 0.0 and foes: _shoot(s, i, k, foes, c)  # Tripwire


## Tide Bell's own pulse.
static func _ring(s: Dictionary, i: int, tu: Dictionary, fx: Dictionary, dt: float) -> void:
	var every: float = fx.get("bellEvery", 4.0)
	if floorf((s.t - tu.builtAt) / every) <= floorf((s.t - dt - tu.builtAt) / every): return
	for e in Lane.live(s):
		if RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, i), Num.N.laneWidth) > Reach.reach_t(s, tu): continue
		Hurt.apply(s, e, "drag", 2.0, tu.uid)
		if fx.get("bellOn") != null: Hurt.apply_on(s, e, fx.bellOn, tu.uid)


## A turret shoots: at the enemy nearest the walls, unless something makes it choose another.
static func _shoot(s: Dictionary, i: int, k: Dictionary, foes: Array, c: Dictionary) -> void:
	var tu: Dictionary = k.tu
	var fx: Dictionary = k.fx
	var target: Dictionary = foes[0]
	if fx.get("dealBlind"): target = foes[s.r.pick(foes.size())]
	if fx.get("dealToughest"): target = J.sort(foes.duplicate(), func(a, b): return b.hp - a.hp)[0]
	if fx.get("iceAim"): target = J.nn(J.find(foes, func(e): return Frost.frozen(s, e)), target)
	if Fx.equip_has(s, tu.equips, "crowdAim"): target = Frost.crowded(s, foes)
	tu.shots += 1.0
	var shot := k.duplicate()
	if fx.has("dealSpends"): shot.shotDmg *= fx.dealSpends.x if Frost.delve(s, 1.0) else fx.dealSpends.else
	if fx.has("dealBothEnds"): tu.hp = maxf(1.0, tu.hp - tu.max * fx.dealBothEnds.shot)
	var nth: bool = fx.get("nth") and fmod(tu.shots, fx.nth.every) == 0.0  # Water Cannon's big wave
	if nth: shot.on = J.higher(shot.on, fx.nth.on)
	# Glasshouse
	var glass = J.find(s.lasting, func(l): return Fx.of(s, l.name).get("field", {}).get("hotOn") != null) if tu.get("heat", 0.0) >= Num.N.hotAt else null
	shot.hotOn = null
	if glass != null: shot.hotOn = Fx.pow_on(Fx.of(s, glass.name).field.hotOn, glass.pow)
	shot.crit = k.critEvery and fmod(tu.shots, k.critEvery) == 0.0
	# a timed pulse (rank 3 tricks): this shot Splashes or hits several targets, with extra statuses
	shot.pulse = {}
	if fx.get("pulse") != null and floorf((s.t - tu.builtAt) / fx.pulse.every) > tu.get("pulses", 0.0):
		shot.pulse = fx.pulse
		tu.pulses = tu.get("pulses", 0.0) + 1.0
		shot.shotDmg *= fx.pulse.get("x", 1.0)
	shot.watch = watch_x(s, i)
	shot.x = (1.0 + c.banner) * (1.0 + shot.watch)
	shot.hits = 0.0
	var more: float = fx.get("perEquip", 0.0) * tu.equips.size() + (floorf(tu.get("grow", 0.0) / fx.aimGrow) if fx.get("aimGrow") else 0.0)
	shot.many = maxf(shot.pulse.get("multi", 0.0), fx.get("multi", 1.0) + more)
	if shot.many < 2.0: shot.many = 0.0
	shot.area = fx.nth.hit if nth else fx.hit
	var arcs: bool = shot.area == "splash" or shot.area == "bigsplash"
	if arcs and not shot.many and shot.pierce <= 0.0:
		lob(s, i, shot, target, shot.area == "bigsplash")
		return
	var hedge = Thornmarch.in_way(s, target) if s.hedges and not arcs else null
	if hedge != null:
		Thornmarch.cuts(s, hedge, k.shotDmg * (1.0 + c.banner) * (1.0 + shot.watch) * s.mult)
		s.fx.append({ "e": "shot", "slot": i, "x": target.x, "y": hedge.y, "big": false })
		return
	_show_fire(s, i, shot, target)
	_fire(s, shot, target, foes)


static func _show_fire(s: Dictionary, i: int, shot: Dictionary, target: Dictionary) -> void:
	var at := Lane.ep(s, target)
	s.fx.append({ "e": "shot", "slot": i, "x": at.x, "y": at.y, "id": target.id, "way": "many" if shot.many else "line" if shot.pierce > 0.0 else "one",
		"big": shot.fx.hit != "single" or shot.shotDmg >= 40.0 or not shot.pulse.is_empty() })


## A straight shot: at one enemy, at several, or on down the road through a line of them.
static func _fire(s: Dictionary, shot: Dictionary, target: Dictionary, foes: Array) -> void:
	var fx: Dictionary = shot.fx
	var many: float = shot.many
	var hit: Array = [target]
	if many: hit = foes.slice(0, int(many))
	elif shot.pierce > 0.0: hit = foes.filter(func(e): return e.y >= target.y and e.y - target.y < 24.0).slice(0, int(shot.pierce))
	var fork = fx.get("dealFork")
	for n in hit.size():
		var e: Dictionary = hit[n]
		_hit(s, shot if fork == null else shot.merged({ "x": shot.x * fork.first * pow(fork.each, n) }, true), e)
		if not many and shot.pierce > 0.0 and e.armoured and not s.eff.noArmour and not Fire.melts(s, e): break
	# Twin Quivers (heirloom)
	if not many and shot.pierce <= 0.0 and s.eff.volleyEvery and fx.hit == "single" and fmod(shot.tu.shots, s.eff.volleyEvery) == 0.0: _hit(s, shot, target)
	if Frost.lens(s, shot.tu.equips, fx): Frost.through(s, hit, func(e): _hit(s, shot, e))
	if shot.leap: Hurt.leap(s, hit, shot.shotDmg * shot.leap, shot.x)


static func _hit(s: Dictionary, shot: Dictionary, e: Dictionary) -> void:
	var tu: Dictionary = shot.tu
	Board.bite(s, tu.equips, [e], tu.uid)
	if e.dead or Deals.executes(s, shot.fx, e): return
	var x: float = Hurt.vs_statuses(s, e, shot.x, shot) * (shot.critMult / 2.0 if shot.crit else 1.0) * Frost.vs(s, e, shot.fx)
	x *= Deals.vs(shot.fx, e) * Hurt.luck(s, e, shot, tu.uid)
	var dmg: float = shot.shotDmg + shot.perBurn * Hurt.stacks(s, e, "burn") * Deals.burning(shot.fx, e)
	Hurt.damage(s, e, dmg, x, shot.crit)
	Deals.burnt(s, shot.fx, e)
	if shot.fx.get("dealIce"): Frost.freeze(s, e, Frost.SECS, true)
	if e.dead: return Board.slain(s, tu, shot, e, dmg, x * (2.0 if shot.crit else 1.0))
	Hurt.apply_on(s, e, shot.on, tu.uid)
	if shot.hotOn != null: Hurt.apply_on(s, e, shot.hotOn, -30.0)
	if shot.pulse.get("on") != null: Hurt.apply_on(s, e, shot.pulse.on, tu.uid)
	if shot.hits < shot.undertowFirst:
		shot.hits += 1.0
		Hurt.apply(s, e, "undertow", 1.0, tu.uid)


## An area shot arcs to where its target will be, and splashes whoever is there when it lands, `wait` seconds later than usual.
static func lob(s: Dictionary, i: int, shot: Dictionary, target: Dictionary, big: bool, wait := 0.0) -> void:
	var tu: Dictionary = shot.tu
	var flight: float = wait + minf(1.2, 0.35 + RealmMap.gap(Lane.pad_at(s, i), Lane.ep(s, target), Num.N.laneWidth) / 60.0)
	var there := Lane.ahead(target, flight)
	var at := Lane.ep(s, there)
	var wide: float = (Num.N.bigSplash if big else Num.N.splash) * shot.fx.get("splashX", 1.0)
	if shot.fx.get("dealWide"):  # all of its range at once
		at = Lane.pad_at(s, i)
		wide = Reach.reach_at(s, i)
	var on := J.higher(shot.on, shot.pulse.get("on"))
	if shot.hotOn != null: on.burn = on.get("burn", 0.0) + shot.hotOn.burn
	var l := {
		"at": s.t + flight, "x": at.x, "y": at.y, "r": wide,
		"dmg": shot.shotDmg, "perBurn": shot.perBurn, "mul": shot.x, "crit": shot.crit,
		"on": on, "undertow": shot.undertowFirst,
		"uid": tu.uid, "card": tu.card.name, "patch": shot.fx.get("patch"),
	}
	for key in Reach.HITS: l[key] = shot[key]
	s.lobs.append(l)
	s.fx.append({ "e": "lob", "slot": i, "x": at.x, "y": at.y, "flight": flight, "r": wide, "path": target.get("path", 0.0), "left": there.y,
		"side": target.x, "at": s.t + flight, "big": big or shot.shotDmg >= 40.0 })


## Area shots that land now: the enemy nearest the spot takes the full hit, the rest in the splash take N.splashRatio.
static func land_lobs(s: Dictionary) -> void:
	var due: Array = s.lobs.filter(func(l): return l.at <= s.t)
	if not due:
		return
	s.lobs = s.lobs.filter(func(l): return l.at > s.t)
	for l in due: _land(s, l)


static func _land(s: Dictionary, l: Dictionary) -> void:
	Hurt.source(s, "turret", l.card, l.uid)
	l.merge(Reach.HITS)  # one that was in the air in an older save knows less
	var at := { "x": l.x, "y": l.y }
	var hit: Array = Lane.live(s).map(func(e): return [e, RealmMap.gap(Lane.ep(s, e), at, Num.N.laneWidth)]).filter(func(p): return p[1] < l.r)
	J.sort(hit, func(a, b): return a[1] - b[1])
	var from = J.find(s.slots, func(t): return t != null and t.uid == l.uid)
	if from != null:
		if Frost.lens(s, from.equips): Frost.through(s, hit.map(func(h): return h[0]), func(e): hit.append([e, l.r]))
		Board.bite(s, from.equips, hit.map(func(h): return h[0]), l.uid)
	var own := Fx.of(s, l.card)
	var crowd: float = 1.0 + own.get("perHit", 0.0) * hit.size()  # Blast Crew
	for k in hit.size():
		var e: Dictionary = hit[k][0]
		var m: float = Hurt.vs_statuses(s, e, l.mul, l) * (l.critMult / 2.0 if l.crit else 1.0) * crowd * (Frost.vs(s, e,
			own) * Deals.vs(own, e) if own else 1.0) * Hurt.luck(s, e, l, l.uid)
		var dmg: float = (l.dmg + l.perBurn * Hurt.stacks(s, e, "burn") * Deals.burning(own, e)) * (1.0 if k == 0 or own.get("dealWide") else Num.N.splashRatio)
		if e.dead: continue  # an explosion of this very shot
		Hurt.damage(s, e, dmg, m, l.crit)
		Deals.burnt(s, own, e)
		if own.get("dealIce"): Frost.freeze(s, e, Frost.SECS, true)
		if e.dead:
			if from != null: Board.slain(s, from, l, e, l.dmg, m * (2.0 if l.crit else 1.0))
			continue
		Hurt.apply_on(s, e, l.on, l.uid)
		if k < l.undertow:
			Hurt.apply(s, e, "undertow", 1.0, l.uid)
	if l.leap: Hurt.leap(s, hit.map(func(h): return h[0]), l.dmg * l.leap, l.mul)
	if l.get("patch"):
		if own.get("dealWide"): Lane.patches(s, at, l.r, l.patch)
		else: Lane.add_patch(s, at, l.patch)
