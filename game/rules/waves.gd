class_name Waves
## Which enemies come, and what every round brings.
##
## Bands keep coming, as strong as the hidden Danger. Between them the big ones come by the clock, in turns: an elite, a boss, an elite, a
## boss. The clock to the next one starts when the last one is gone, so two never meet. A boss that gets through the gate comes again.


## Once a tick: enemies come in bands, one every N.bandS seconds. While few are on the road and no boss is, the next one comes at once.
static func run(s: Dictionary) -> void:
	_big_ones(s)
	var foes := Lane.alive(s)
	var few: float = minf(Num.N.fewMost, Num.N.few + s.danger / 5.0)
	if foes.size() < few and s.t >= s.pullAt and not foes.any(func(e): return e.get("boss")):
		s.pullAt = s.t + Num.N.pullS
		if s.queue: s.queue[0].spawnAt = minf(s.queue[0].spawnAt, s.t)
		elif s.bandAt < s.t + Num.N.bandS - Num.N.bandLeast: s.bandAt = s.t
	if s.t < s.bandAt: return
	s.bandAt = s.t + Num.N.bandS
	band(s)


static func surge(b: float) -> bool:
	return b > 0.0 and fmod(b, Num.N.surgeEvery) == 0.0


## The signs of band b: from Danger N.signsFrom on most bands carry one, some two.
static func roll_plan(s: Dictionary, b: float) -> Dictionary:
	var signs: Array = []
	if s.danger < Num.N.signsFrom: return { "w": b, "signs": signs }
	# Ranged counts twice: ranged shooters come only on Ranged bands, and they should stay common
	var pool := ["swift", "armour", "ranged", "ranged", "crowd"]
	var roll: float = s.r.next()
	for j in 0 if roll < 0.15 else (1 if roll < 0.8 else 2):
		var g: String = pool[s.r.pick(pool.size())]
		signs.append(g)
		pool = pool.filter(func(x: String): return x != g)
	return { "w": b, "signs": signs }


# ---------------- the big ones ----------------
## Is it a boss that comes next, and not an elite?
static func boss_next(s: Dictionary) -> bool:
	return fmod(s.came, 2.0) == 1.0


## The elite or the boss that is here now, or null.
static func big_one(s: Dictionary) -> Variant:
	return J.find(s.enemies + s.queue, func(e): return not e.dead and (e.get("boss") or e.get("nth") and e.get("elite")))


## Whole seconds until the next one, 0 while one is here.
static func big_in(s: Dictionary) -> float:
	return maxf(0.0, ceilf(s.comesAt - s.t - 0.001)) if s.begun and big_one(s) == null else 0.0


## How much of that time is over, 0 to 1.
static func big_part(s: Dictionary) -> float:
	if not s.begun: return 0.0
	return 1.0 if big_one(s) != null else clampf(1.0 - (s.comesAt - s.t) / Num.N.bigS, 0.0, 1.0)


static func _big_ones(s: Dictionary) -> void:
	if Omens.strolls(s): _stroll(s)
	if big_one(s) != null: s.comesAt = s.t + Num.N.bigS
	elif s.fights:
		s.fights = false
		if not s.slipped: s.bossAt += 10.0  # beaten: the next one is another
	if boss_next(s) and not s.warned and s.t >= s.comesAt - Num.N.warnS:
		s.warned = true
		s.fx.append({ "e": "boss_soon", "name": Lane.boss_at(s.realm, s.bossAt).name, "left": Num.N.warnS })
	if s.t < s.comesAt: return
	s.warned = false
	if boss_next(s): _spawn_boss(s)
	else: _spawn_elite(s)
	s.came += 1.0
	s.comesAt = s.t + Num.N.bigS


static func _spawn_elite(s: Dictionary) -> void:
	var m: Dictionary = Lane.mob(s, s.danger, s.t)
	m.merge({ "elite": true, "nth": s.came + 1.0, "max": m.max * Num.N.eliteHp, "atk": m.atk * 2.0, "carry": s.sp.cfg != null }, true)
	m.hp = m.max
	s.queue.push_front(m)
	s.fx.append({ "e": "elite" })


## The next N.previewWaves bands' plans, rolled ahead. Keeps the ones still to come; s.plan is the next band's.
static func refill_plans(s: Dictionary) -> Array:
	var out: Array = []
	for k in range(1, floori(Num.N.previewWaves) + 1):
		var b: float = s.band + k
		var old = J.find(s.plans, func(p): return p.w == b)
		out.append(old if old != null else Omens.signs(s, roll_plan(s, b)))
	s.plans = out
	s.plan = out[0]
	return out


static func plan_of(s: Dictionary, b: float) -> Dictionary:
	return J.nn(J.find(s.plans, func(p): return p.w == b), { "w": b, "signs": [] })


## Mobs in a band at Danger w (a Crowd brings ×N.crowdMobs, each weaker; a surge brings many, the bands between it few).
static func mobs_for(w: float, crowd: bool, surges := false) -> float:
	return J.rnd(Num.mobs_in(w) * (Num.N.crowdMobs if crowd else 1.0) * (Num.N.surgeX if surges else Num.N.lullX))


## The traits of mob i in a band at Danger w: Swift bands make every 3rd mob Swift, Armour bands every 4th Armoured, Ranged bands 3 mobs in 4
## ranged (other bands bring none, so the Ranged sign means something).
static func mob_traits(w: float, i: float, signs: Array) -> Dictionary:
	return { "swift": signs.has("swift") and fmod(i, 3.0) == 0.0, "armoured": signs.has("armour") and fmod(i, 4.0) == 1.0,
		"ranged": signs.has("ranged") and w >= Num.N.rangedFrom and fmod(i, 4.0) != 3.0 }


## The next band is on its way: its mobs wait in the queue for their moment.
static func band(s: Dictionary) -> void:
	s.band += 1.0
	var w: float = s.danger
	var early := surge(s.band)
	var signs: Array = plan_of(s, s.band).signs.duplicate()
	var waiting: int = s.queue.size()
	var n: float = Omens.many(s, s.band, signs.has("crowd"))
	var rope := {}
	for i in ceili(n):
		var m := _wave_mob(s, w, i, n, signs)
		# Coldharrow: some miners walk Roped, in threes
		if s.realm == 3.0: rope = Coldharrow.rope_up(s, m, rope)
		s.queue.append(m)
	for m in s.queue.slice(waiting): m.band = s.band
	J.sort(s.queue, func(a, b): return a.spawnAt - b.spawnAt)
	s.batch = { "total": float(s.queue.size() - waiting) }
	if s.sp.dareOn: dare_wave(s)
	Landless.called(s, early, Lane.alive(s).is_empty())
	if early:
		if s.eff.earlyMana: Mana.gain_mana(s, s.eff.earlyMana)  # War Drum (heirloom)
		s.fx.append({ "e": "surge" })
		Trophies.surges(s)
	refill_plans(s)


## Sneak Preview: the next boss walks past, some time before its fight.
static func _stroll(s: Dictionary) -> void:
	var b := Lane.boss_at(s.realm, s.bossAt)
	for i in int(b.get("n", 1.0)):
		var m := _big(s, i, b)
		m.merge({ "atk": 0.0, "stroll": b.name, "ox": float(i) }, true)
		s.queue.append(m)
	s.om.strolled = s.bossAt


## Mob i of the n in a band at Danger w, with its signs: Swift, Armour, Ranged, Crowd (more, weaker mobs).
static func _wave_mob(s: Dictionary, w: float, i: int, n: float, signs: Array) -> Dictionary:
	var m: Dictionary = Lane.mob(s, w, s.t + i / maxf(1.0, n) * Num.N.spawnWindow)
	var traits: Dictionary = mob_traits(w, i, signs)
	if traits.ranged:
		m.ranged = true
		m.max = m.max * Num.N.rangedHp
		m.hp = m.max
	if traits.swift: m.swift = true
	if traits.armoured: m.armoured = true
	if Omens.on(s, "giants"):
		Omens.grown(s, m, n)
	elif signs.has("crowd"):
		m.max = m.max * Num.N.crowdHp
		m.hp = m.max
	# Vulkrave: about a quarter of the glass mobs are Shattering
	if s.realm == 1.0 and s.r.next() < Num.N.shatterChance: m.shatter = 2.0
	# Thornmarch: about a quarter of the mobs are Burrowing: they dig under a stretch of the road and come up further down
	if s.realm == 2.0 and not m.get("ranged") and s.r.next() < Num.N.burrowChance:
		m.burrowAt = Num.N.burrowFrom - s.r.next() * 10.0
		m.burrowTo = m.burrowAt - Num.N.burrowLen
	return m


static func _spawn_boss(s: Dictionary) -> void:
	var b: Dictionary = Lane.boss_at(s.realm, s.bossAt)
	for i in ceili(b.get("n", 1.0)):
		var m := _big(s, i, b)
		m.boss = b.name
		m.hp *= 1.0 - Omens.hurt_before(s, s.bossAt, i)
		if b.get("shatter"): m.shatter = b.shatter
		m.skillT = m.spawnAt + (Bosses.FIRST + 1.5 * i if Bosses.turns(b.name) else 12.0)
		s.queue.append(m)
	s.fights = true
	s.slipped = false
	s.om.erase("hurt")
	s.fx.append({ "e": "boss", "name": b.name })
	if Lane.REALM_BOSS.has(b.name): s.led["f:ko"] = 0.0


## The next boss, the i-th of them, as strong as the Danger is now. "nth": the bosses before it, times 10 (Lane.BOSSES).
static func _big(s: Dictionary, i: int, b: Dictionary) -> Dictionary:
	var m: Dictionary = Lane.mob(s, s.danger, s.t + i * 0.8)
	m.nth = s.bossAt
	m.max = m.max * b.hp * Num.N.bossHp * (1.2 if Fx.has_line(s, "Stormborn") else 1.0) * (Omens.GRAND if Omens.on(s, "sneak") else 1.0)
	m.hp = m.max
	m.atk = m.atk * Num.N.bossAtk
	m.swift = b.get("swift", false)
	m.armoured = b.get("armoured", false)
	return m


## What every round gives: the cards in hand Ripen, and relics pay.
static func gives(s: Dictionary) -> void:
	for h in s.hand:
		h.held = h.get("held", 0.0) + 1.0
		if Piles.ripens(s, h): h.rip = h.get("rip", 0.0) + 1.0
	Omens.payday(s)
	if s.eff.drawEvery and fmod(s.sp.calls, s.eff.drawEvery) == 0.0: Piles.draw_one(s)  # Old Bell Rope (heirloom)
	Imbue.called(s)
	if s.eff.randFree and s.hand: s.hand[s.r.pick(s.hand.size())].disc += 99.0  # Bone Dice (heirloom)
	if s.eff.freeEvery and fmod(s.wave, s.eff.freeEvery) == 0.0: for h in s.hand: h.disc += 99.0  # Sunken Crown (heirloom)


## Fallow Field pays: cards that have Ripened already.
static func fallow(s: Dictionary) -> void:
	var n: float = s.fallow
	s.fallow = 0.0
	for i in ceili(n):
		var d = Piles.draw_one(s)
		if d == null: continue
		d.ripen = true
		d.rip = d.get("rip", 0.0) + 2.0


## The Dare (Spoils): this band is elite, mobs +100% health and one trait; when it is gone there is a pick.
static func dare_wave(s: Dictionary) -> void:
	s.sp.dareOn = false
	var trait_: float = s.r.pick(3.0)
	for m in s.queue:
		if m.band == s.band and not m.get("boss") and not m.get("stroll"):
			m.max = m.max * 2.0
			m.hp = m.max
			m[["swift", "armoured", "ranged"][trait_]] = true
	s.sp.dareWave = s.band
	s.sp.dareNext = s.band + 5.0
	s.fx.append({ "e": "say", "title": "The Dare", "text": "These enemies are elite: they have double health and one trait. Defeat them all to choose a spoil." })


## A knocked-out hero comes back at full health when the time is over.
static func hero_back(s: Dictionary, at: float) -> void:
	var h: Dictionary = s.hero
	if not h.on or h.out <= 0.0 or at < h.get("backAt", 0.0): return
	h.out = 0.0
	h.homeUntil = -1.0
	h.hp = h.max
	s.fx.append({ "e": "hero", "what": "back" })


## Seeds whose time has come (Long Rain: sooner).
static func sprouts(s: Dictionary, at: float) -> void:
	var sooner: float = Fx.last_sum(s, "seedSooner")
	for i in s.slots.size():
		if s.slots[i] != null and s.slots[i].get("sowAt") != null and at >= s.slots[i].sowAt - sooner: Board.sprout(s, i)


## What a building does "every 20s".
static func on_each_wave(s: Dictionary) -> void:
	var aff: float = s.aff
	var kept: float = s.fort.shield
	for t in s.slots: if t != null: Board.preheat(s, t)
	for pair in Lane.forts(s): if Fx.gear_fx(s, pair[0]).any(func(q): return q.get("heatStart")): pair[0].heat = 1.0
	for t in s.slots:
		if t != null and t.get("sowAt") == null: evo_wave(s, t)
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f): continue
		var fx := Fx.of(s, f.card.name)
		if fx.get("bastion"):
			Epic.shield(s, f, fx, aff)
		if fx.get("sunAltar"): Epic.dawn(s, fx)
		if fx.get("moatUndertow"):
			f.t = 0.0  # arms the moat's Undertow for this round
		if fx.get("quarry"):
			# Quarry Wall (rank 3: unbroken Shield adds to it)
			s.fort.shield = maxf(s.fort.shield, Hurt.lives(fx.quarry * Fx.f_pow(s, f)) + minf(kept, Num.N.lives * fx.get("shieldKeep", 0.0)))
		evo_wave(s, f)
		if fx.get("tithe"):
			Mana.gain_affinity(s, J.rnd(fx.tithe * growing(s) * Fx.lvl_mult(s, f.lvl)))  # Tithe Barn: +Affinity for every card of yours that Grows
	s.trapsArmed = true
	for pair in Lane.forts(s): pair[0].armed = true


## Each round turrets and Traps that Grow grow (Scythe Wheel twice after a crowd, Bark Plating twice above half health,
## Gearwork Loader 1 more every 3 rounds), Windmill Battery draws, Elder Hedge mends, patches age and grow.
static func earth_wave(s: Dictionary) -> void:
	var more: float = Fx.last_sum(s, "growMore")  # Long Rain
	var lush: float = 0.0
	for p in Lane.forts(s):
		if Fx.trap_on(p[0]): lush += Fx.of(s, p[0].card.name).get("evoGrow", 0.0)
	var oak := Epic.oak(s)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") != null: continue
		var fx = Fx.of(s, t.card.name)
		var age: float = floorf(s.wave - t.get("builtW", 0.0))
		if Fx.grows_t(s, t) or oak and not fx.get("hitGrow"):
			var own := Reach.equips_of(s, i)
			var n: float = 1.0 + (1.0 if t.get("crowdW") and fx.get("growCrowd") else 0.0)
			if t.hp > t.max / 2.0 and Fx.equip_has(s, own, "growFast"): n += 1.0
			if age > 0.0 and fmod(age, 3.0) == 0.0 and Fx.equip_has(s, own, "growEvery3"): n += 1.0
			Board.grow_tower(s, t, (n + more + lush) * maxf(1.0, oak))
			if more: t.grows = true
		t.crowdW = false
		if fx.get("repairPerGrow") and t.get("grow"):
			t.hp = minf(t.max, t.hp + t.max * fx.repairPerGrow * t.grow)
		if fx.get("drawEvery") and age > 0.0 and fmod(age, fx.drawEvery) == 0.0:
			Piles.draw_one(s)
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		if not Fx.grows_f(s, f): continue
		var gear := Fx.gear_fx(s, f)
		var age: float = floorf(s.wave - f.get("armAt", s.wave))
		f.grow = f.get("grow", 0.0) + 1.0
		if gear.any(func(q): return q.get("growFast")): f.grow += 1.0
		if age > 0.0 and fmod(age, 3.0) == 0.0 and gear.any(func(q): return q.get("growEvery3")): f.grow += 1.0
	for p in s.patches: p.grow += 1.0
	Pads.grows(s)


## What some evolved buildings give each round.
static func evo_wave(s: Dictionary, on: Dictionary) -> void:
	var fx = Fx.of(s, on.card.name)
	if fx.get("evoMana"): Mana.gain_mana(s, fx.evoMana)
	if fx.get("evoAff"): Mana.gain_affinity(s, fx.evoAff)
	for i in int(fx.get("evoDraw", 0.0)): Piles.draw_one(s)


## Cards of yours that Grow (Tithe Barn).
static func growing(s: Dictionary) -> float:
	return s.slots.filter(func(t): return t != null and Fx.grows_t(s, t)).size() + Lane.forts(s).filter(func(p): return Fx.grows_f(s, p[0])).size()
