class_name Waves
## Which enemies come, calling the next wave, and what happens at every new wave.


## The plans rolled so far; an older save may know the next wave's only.
static func _plans(s: Dictionary) -> Array:
	return s.plans if s.plans != null else ([s.plan] if s.plan != null else [])


## Roll wave w's signs: from wave N.signsFrom most waves carry one sign, some two; boss waves carry Elite (and the boss's own traits).
static func roll_plan(s: Dictionary, w: float, ahead := []) -> Dictionary:
	var signs: Array = []
	if fmod(w, 10.0) == 0.0:
		var b: Dictionary = Lane.boss_at(s.realm, w)
		signs.append("elite")
		if b.get("swift"):
			signs.append("swift")
		if b.get("armoured"):
			signs.append("armour")
		return { "w": w, "signs": signs }
	# Spoils from hard waves: every N.spoilEvery waves fought bring an elite that carries a bonus pick;
	# once Spoils are open, elites come only then (so picks keep their pace)
	var carry: bool = elite_due(s, w) and not ahead.any(func(p): return p.w < w and fmod(p.w, 10.0) != 0.0 and p.signs.has("elite") and elite_due(s, p.w))
	if carry:
		signs.append("elite")
	if w < Num.N.signsFrom:
		return { "w": w, "signs": signs }
	# Ranged counts twice: ranged shooters come only on Ranged waves, and they should stay common
	var pool := ["swift", "armour", "ranged", "ranged", "crowd"]
	if s.sp.cfg == null: pool.append("elite")
	var roll: float = s.r.next()
	var more := 0 if roll < 0.15 else (1 if roll < 0.8 else 2)
	if carry: more = 0 if roll < 0.5 else 1
	for j in more:
		var g: String = pool[s.r.pick(pool.size())]
		signs.append(g)
		pool = pool.filter(func(x: String): return x != g)
	return { "w": w, "signs": signs }


## Wave w's elite carries a bonus pick: Spoils are open and w is (or is past) the next N.spoilEvery-th wave fought. Never a boss wave.
static func elite_due(s: Dictionary, w: float) -> bool:
	return s.sp.cfg != null and Num.N.spoilEvery > 0.0 and fmod(w, 10.0) != 0.0 and w - s.start + 1.0 >= s.sp.eliteDue


## The next N.previewWaves waves' plans, rolled ahead (Traps arm in waves, so you plan them a few waves out).
## Keeps the ones still to come and rolls the rest; s.plan is the next wave's.
static func refill_plans(s: Dictionary) -> Array:
	var keep: Array = J.sort(_plans(s).filter(func(p): return p.w > s.wave), func(a, b): return a.w - b.w)
	var out: Array = []
	for k in range(1, floori(Num.N.previewWaves) + 1):
		var w: float = s.wave + k
		var old = J.find(keep, func(p): return p.w == w)
		out.append(old if old != null else Omens.signs(s, roll_plan(s, w, out)))
	s.plans = out
	s.plan = out[0]
	return out


static func plan_of(s: Dictionary, w: float) -> Dictionary:
	return J.nn(J.find(_plans(s), func(p): return p.w == w), { "w": w, "signs": [] })


## Mobs in wave w (a Crowd wave brings ×N.crowdMobs, each weaker).
static func mobs_for(w: float, crowd: bool) -> float:
	return J.rnd(Num.mobs_in(w) * (Num.N.crowdMobs if crowd else 1.0))


## The traits of mob i in wave w: Swift waves make every 3rd mob Swift, Armour waves every 4th Armoured, Ranged waves 3 mobs in 4
## ranged (other waves bring none, so the Ranged sign means something).
static func mob_traits(w: float, i: float, signs: Array) -> Dictionary:
	return { "swift": signs.has("swift") and fmod(i, 3.0) == 0.0, "armoured": signs.has("armour") and fmod(i, 4.0) == 1.0,
		"ranged": signs.has("ranged") and w >= Num.N.rangedFrom and fmod(i, 4.0) != 3.0 }


## The next wave is on its way: its mobs wait in the queue for their moment.
static func spawn_wave(s: Dictionary) -> void:
	s.wave += 1.0
	var w: float = s.wave
	var signs: Array = plan_of(s, w).signs
	var n: float = Omens.many(s, w, mobs_for(w, signs.has("crowd")))
	var waiting: int = s.queue.size()
	var rope := {}
	for i in ceili(n):
		var m := _wave_mob(s, w, i, n, signs)
		# Coldharrow: some miners walk Roped, in threes
		if s.realm == 3.0: rope = Coldharrow.rope_up(s, m, rope)
		s.queue.append(m)
	s.wg[J.k(w)] = { "xp": 0.0, "sparks": 0.0, "boss": Lane.boss_at(s.realm, w).name if fmod(w, 10.0) == 0.0 else "", "spoil": false }
	if fmod(w, 10.0) == 0.0: _spawn_boss(s, w)
	if Omens.strolls(s, w):
		var b := Lane.boss_at(s.realm, w + Omens.EARLY)
		for i in int(b.get("n", 1.0)):
			var m := _big(s, w + Omens.EARLY, i, b)
			m.merge({ "wave": w, "atk": 0.0, "stroll": b.name, "ox": float(i) }, true)
			s.queue.append(m)
	s.batch = { "total": float(s.queue.size() - waiting) }
	s.fx.append({ "e": "wave", "wave": s.wave })


## Mob i of the n in wave w, with the wave's signs: Swift, Armour, Ranged, Crowd (more, weaker mobs), Elite (one mob ×N.eliteHp).
static func _wave_mob(s: Dictionary, w: float, i: int, n: float, signs: Array) -> Dictionary:
	var m: Dictionary = Lane.mob(s, w, s.t + i / maxf(1.0, n) * Num.N.spawnWindow)
	var traits: Dictionary = mob_traits(w, i, signs)
	if traits.ranged:
		m.ranged = true
		m.max = m.max * Num.N.rangedHp
		m.hp = m.max
	if traits.swift: m.swift = true
	if traits.armoured: m.armoured = true
	var elite: bool = i == 0 and signs.has("elite") and fmod(w, 10.0) != 0.0
	if Omens.on(s, "giants"):
		if not elite: Omens.grown(m, w, n)
	elif signs.has("crowd"):
		m.max = m.max * Num.N.crowdHp
		m.hp = m.max
	if elite:
		m.elite = true
		m.max = m.max * Num.N.eliteHp
		m.hp = m.max
		m.atk *= 2.0
		if elite_due(s, w):
			m.carry = true
			_next_elite(s, w)
	# Vulkrave: about a quarter of the glass mobs are Shattering
	if s.realm == 1.0 and s.r.next() < Num.N.shatterChance: m.shatter = 2.0
	# Thornmarch: about a quarter of the mobs are Burrowing: they dig under a stretch of the road and come up further down
	if s.realm == 2.0 and not m.get("ranged") and s.r.next() < Num.N.burrowChance:
		m.burrowAt = Num.N.burrowFrom - s.r.next() * 10.0
		m.burrowTo = m.burrowAt - Num.N.burrowLen
	return m


static func _next_elite(s: Dictionary, w: float) -> void:
	while s.sp.eliteDue <= w - s.start + 1.0: s.sp.eliteDue += Num.N.spoilEvery


static func _spawn_boss(s: Dictionary, w: float) -> void:
	var b: Dictionary = Lane.boss_at(s.realm, w)
	if s.sp.cfg != null: _next_elite(s, w)  # a boss pays its own pick: its wave's elite turn passes
	for i in ceili(b.get("n", 1.0)):
		var m := _big(s, w, i, b)
		m.boss = b.name
		m.hp *= 1.0 - Omens.hurt_before(s, w, i)
		if b.get("shatter"): m.shatter = b.shatter
		m.skillT = m.spawnAt + 12.0
		s.queue.append(m)
	s.fx.append({ "e": "boss", "name": b.name })
	if Lane.REALM_BOSS.has(b.name): s.led["f:ko"] = 0.0


## The boss of wave w, the i-th of them, halfway through the wave that comes now.
static func _big(s: Dictionary, w: float, i: int, b: Dictionary) -> Dictionary:
	var m: Dictionary = Lane.mob(s, w, s.t + Num.N.spawnWindow * 0.5 + i * 0.8)
	m.max = m.max * b.hp * (1.2 if Fx.has_line(s, "Stormborn") else 1.0) * (Omens.GRAND if Omens.on(s, "sneak") else 1.0)
	m.hp = m.max
	m.atk = m.atk * Num.N.bossAtk
	m.swift = b.get("swift", false)
	m.armoured = b.get("armoured", false)
	return m


## Call the next wave: it spawns now, and you get mana and cards. Calls can stack, but never past a living boss.
static func call_wave(s: Dictionary) -> bool:
	if Imbue.waiting(s) and not s.over: Imbue.auto(s)
	if s.over or Lane.boss_alive(s) or Piles.over_hand(s) > 0.0:
		return false
	var early: bool = not Lane.field_clear(s) and s.wave > 0.0
	if s.fort.hp < s.fort.max * 0.1 and s.wave > 0.0:
		Ledger.note(s.led, "low")
	Ledger.note(s.led, "w")
	Ledger.top(s.led, "mx:aff", s.aff)
	if Piles.building_ahead(s):  # what is left over of a head start's mana counts as Affinity, like all mana over the limit
		s.ahead.draws = 0.0
		var over: float = maxf(0.0, s.mana - s.manaMax)
		s.mana -= over
		Mana.gain_mana(s, over)
	var dare: bool = s.sp.dareOn and fmod(s.wave + 1.0, 10.0) != 0.0
	s.sp.dareOn = false
	if early:  # waves that are done leave the count when the next one comes
		for k in s.road.keys(): if not s.wg.has(k): s.road.erase(k)
	else: s.road = {}
	var before := Lane.road_left(s)
	spawn_wave(s)
	Ledger.top(s.led, "mx:wave", s.wave)
	if dare:
		dare_wave(s)
	s.road[J.k(s.wave)] = Lane.road_left(s) - before
	s.sp.calls += 1.0
	s.chain = 0.0
	s.ownHedge = null
	s.gauge = null
	if s.omen: Omens.called(s)
	s.lasting = s.lasting.filter(func(l): return l.until >= s.wave)
	s.fires = s.fires.filter(func(f): return f.w >= s.wave)
	s.walk = s.walk.filter(func(w): return w.to >= s.wave and not (w.get("until") and w.until < s.t))
	_call_pays(s, early)
	Landless.called(s, early)
	hero_wave(s)
	earth_wave(s)
	on_each_wave(s)
	refill_plans(s)
	Board.traps_age(s)
	return true


## What a call gives: the cards in hand Ripen, mana, new cards.
static func _call_pays(s: Dictionary, early: bool) -> void:
	# Ripen: +1 a wave in hand
	for h in s.hand:
		h.held = h.get("held", 0.0) + 1.0
		if Piles.ripens(s, h): h.rip = h.get("rip", 0.0) + 1.0
	# Wellspring (skill): +1 mana per call; Hoarder (skill): +1 card per call but 1 less mana
	Mana.gain_mana(s, Omens.wage(s, Num.N.manaPerWave + s.eff.manaPerWave))
	for i in ceili(Num.N.drawPerWave + s.eff.drawPerWave): Piles.draw_one(s)
	if s.eff.drawEvery and fmod(s.sp.calls, s.eff.drawEvery) == 0.0: Piles.draw_one(s)  # Old Bell Rope (heirloom)
	if early and s.eff.earlyMana: Mana.gain_mana(s, s.eff.earlyMana)  # War Drum (heirloom)
	# Fallow Field
	if s.fallow:
		var n: float = s.fallow
		s.fallow = 0.0
		for i in ceili(n):
			var d = Piles.draw_one(s)
			if d == null: continue
			d.ripen = true
			d.rip = d.get("rip", 0.0) + 2.0
	Imbue.called(s)
	if s.eff.randFree and s.hand: s.hand[s.r.pick(s.hand.size())].disc += 99.0  # Bone Dice (heirloom)
	if s.eff.freeEvery and fmod(s.wave, s.eff.freeEvery) == 0.0: for h in s.hand: h.disc += 99.0  # Sunken Crown (heirloom)


## The Dare (Spoils): this wave is elite, mobs +100% health and one trait; clearing it offers a pick.
static func dare_wave(s: Dictionary) -> void:
	var trait_: float = s.r.pick(3.0)
	for m in s.queue:
		if m.wave == s.wave and not m.get("boss") and not m.get("stroll"):
			m.max = m.max * 2.0
			m.hp = m.max
			m[["swift", "armoured", "ranged"][trait_]] = true
	s.sp.dareWave = s.wave
	s.sp.dareNext = s.wave + 5.0
	s.fx.append({ "e": "say", "title": "The Dare", "text": "This wave is elite: enemies have double health and one trait. Clear the wave to choose a spoil." })


## A knocked-out hero sits out the wave it fell in and comes back at full health when the next wave is called.
static func hero_wave(s: Dictionary) -> void:
	var h: Dictionary = s.hero
	HeroFights.wave(s)
	if not h.on or h.out <= 0.0:
		return
	h.out -= 1.0
	if h.out <= 0.0:
		h.homeUntil = -1.0
		h.hp = h.max
		s.fx.append({ "e": "hero", "what": "back" })


## "Each wave" effects fire once per called wave.
static func on_each_wave(s: Dictionary) -> void:
	var aff: float = s.aff
	var kept: float = s.fort.shield
	for t in s.slots: if t != null: Board.preheat(s, t)
	for pair in Lane.forts(s): if Fx.gear_fx(s, pair[0]).any(func(q): return q.get("heatStart")): pair[0].heat = 1.0
	Frost.on_wave(s)
	for t in s.slots:
		if t != null and t.get("sowAt") == null: evo_wave(s, t)
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f): continue
		var fx := Fx.of(s, f.card.name)
		if fx.get("bastion"):
			s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.get("bastionPct", 0.04) * aff * Fx.f_pow(s, f))
		if fx.get("moatUndertow"):
			f.t = 0.0  # arms the moat's Undertow for this wave
		if fx.get("quarry"):
			# Quarry Wall (rank 3: unbroken Shield adds to it)
			s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.quarry * Fx.f_pow(s, f) + minf(kept, s.fort.max * fx.get("shieldKeep", 0.0)))
		evo_wave(s, f)
		if fx.get("tithe"):
			Mana.gain_affinity(s, J.rnd(fx.tithe * growing(s) * Fx.lvl_mult(s, f.lvl)))  # Tithe Barn: +Affinity for every card of yours that Grows
	s.trapsArmed = true
	for pair in Lane.forts(s): pair[0].armed = true


## Each wave call: turrets and Traps that Grow grow (Scythe Wheel twice after a crowd, Bark Plating twice above half health,
## Gearwork Loader 1 more every 3 waves), Seeds sprout, Windmill Battery draws, Elder Hedge mends, patches age and grow.
static func earth_wave(s: Dictionary) -> void:
	# Long Rain
	var more: float = Fx.last_sum(s, "growMore")
	var sooner: float = Fx.last_sum(s, "seedSooner")
	var lush: float = 0.0
	for p in Lane.forts(s):
		if Fx.trap_on(p[0]): lush += Fx.of(s, p[0].card.name).get("evoGrow", 0.0)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null:
			continue
		if t.get("sowAt") != null:
			if s.wave >= t.sowAt - sooner:
				Board.sprout(s, i)
			continue
		if not t.get("grows") and Reach.equips_of(s, i).any(func(q): return Fx.of(s, q.name).get("giveGrow")):
			t.grows = true  # a fused Trap's equip gives it too
		var fx = Fx.of(s, t.card.name)
		var age: float = s.wave - t.get("builtW", 0.0)
		if Fx.grows_t(s, t):
			var own := Reach.equips_of(s, i)
			var n: float = 1.0 + (1.0 if t.get("crowdW") and fx.get("growCrowd") else 0.0)
			if t.hp > t.max / 2.0 and Fx.equip_has(s, own, "growFast"): n += 1.0
			if age > 0.0 and fmod(age, 3.0) == 0.0 and Fx.equip_has(s, own, "growEvery3"): n += 1.0
			Board.grow_tower(s, t, n + more + lush)
			if more: t.grows = true
		t.crowdW = false
		if fx.get("repairPerGrow") and t.get("grow"):
			t.hp = minf(t.max, t.hp + t.max * fx.repairPerGrow * t.grow)
		if fx.get("drawEvery") and age > 0.0 and fmod(age, fx.drawEvery) == 0.0:
			for k in int(fx.get("drawN", 1.0)): Piles.draw_one(s)
	Guests.wave(s)
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.grows_f(s, f): continue
		var gear := Fx.gear_fx(s, f)
		var age: float = s.wave - f.get("armAt", s.wave)
		f.grow = f.get("grow", 0.0) + 1.0
		if f.left > Board.fort_dur(s, f.card.name) / 2.0 and gear.any(func(q): return q.get("growFast")): f.grow += 1.0
		if age > 0.0 and fmod(age, 3.0) == 0.0 and gear.any(func(q): return q.get("growEvery3")): f.grow += 1.0
	_oaks(s)
	for p in s.patches: p.left -= 1.0
	s.patches = s.patches.filter(func(p): return p.left > 0.0)
	for p in s.patches: p.grow += 1.0


## What some evolved buildings give each wave.
static func evo_wave(s: Dictionary, on: Dictionary) -> void:
	var fx = Fx.of(s, on.card.name)
	if fx.get("evoMana"): Mana.gain_mana(s, fx.evoMana)
	if fx.get("evoAff"): Mana.gain_affinity(s, fx.evoAff)
	for i in int(fx.get("evoDraw", 0.0)): Piles.draw_one(s)


## Cards of yours that Grow (Tithe Barn).
static func growing(s: Dictionary) -> float:
	return s.slots.filter(func(t): return t != null and Fx.grows_t(s, t)).size() + Lane.forts(s).filter(func(p): return Fx.grows_f(s, p[0])).size()


## Mother Oak: what the turret that grew most gained since the last wave goes to all. What the Oak gives doesn't count next time.
static func _oaks(s: Dictionary) -> void:
	var most := 0.0
	for t in s.slots: if t != null: most = maxf(most, t.get("grow", 0.0) - t.get("oak", 0.0))
	var give := 0.0
	for p in Lane.forts(s):
		var oak = Fx.of(s, p[0].card.name).get("oak")
		if not oak or not Fx.trap_on(p[0]): continue
		give += J.rnd(oak * maxf(2.0, most) * Fx.f_mult(s, p[0]))
		p[0].t -= 1.0  # seen at work
	for t in s.slots:
		if t == null or t.get("sowAt") != null: continue
		Board.grow_tower(s, t, give)
		t.oak = t.get("grow", 0.0)
