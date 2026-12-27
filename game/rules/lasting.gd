class_name Lasting
## What works on by itself: spells that wait, rain or repeat, and cards that cast on their own.


## What new enemies walk in with: the statuses of Squall, Scarecrow and Spring Tide, and Scorching Sun's.
static func walk_in(s: Dictionary, e: Dictionary) -> void:
	var dur: float = Num.N.spellStatusS * (1.5 if s.sk.get("Tidecaller's Oath") else 1.0)
	for l in s.lasting:
		var fx := Fx.of(s, l.name)
		var on = fx.get("field", {}).get("walkOn")
		if on == null: on = fx.get("next", {}).get("on")
		if on != null and e.wave >= l.from:
			Hurt.apply_on(s, e, Fx.pow_on(on, l.pow), l.uid, dur)
	for w in s.walk:
		if e.wave >= w.from and e.wave <= w.to and not (w.get("until") and w.until < s.t):
			Hurt.apply_on(s, e, w.on, w.uid, dur)


## Spells that wait on the road: Slow Match, Burn Line; and Drought, under which no Burn runs out.
static func road_spells(s: Dictionary) -> void:
	if Fx.last_sum(s, "burnStays"):
		for e in s.enemies:
			for b in e.st.burn:
				if b.until > s.t:
					b.until = maxf(b.until, s.t + 0.5)
	if not s.matches and not s.fires:
		return
	var was: Dictionary = { "src": s.src, "card": s.srcCard }
	s.matches = s.matches.filter(func(m):
		var hit: Array = Lane.in_area(s, m, m.r)
		if hit.size() < m.at and not hit.any(func(e): return e.get("boss")):
			return true
		s.src = "spell:" + m.name
		s.srcCard = m.name
		s.fx.append({ "e": "aim", "x": m.x, "y": m.y, "r": m.r })
		for e in hit:
			Hurt.damage(s, e, (m.dmg + m.per * (s.wave - m.w)) * m.pow)
		return false
	)
	for f in s.fires:
		for e in Lane.live(s):
			if absf(Lane.ep(s, e).y - f.y) <= Num.N.lineWide:
				Hurt.apply_on(s, e, f.on, f.uid, Num.N.spellStatusS)
	s.src = was.src
	s.srcCard = was.card


## Spells that rain for some seconds.
static func rain(s: Dictionary, dt: float) -> void:
	s.rains = s.rains.filter(func(r): return r.until > s.t)
	for r in s.rains:
		var hit := Lane.live(s)
		var focus := 1.0  # fewer enemies than drops: the first one gets the rest
		if r.get("front"):
			hit = Lane.in_area(s, r.at, r.get("r", 20.0)) if r.get("at") != null else Lane.front(s, r.front)
			focus = maxf(1.0, r.front - hit.size() + 1.0)
		for i in hit.size():
			s.src = "spell:" + r.name
			Hurt.damage(s, hit[i], r.dps * dt * r.pow * (focus if i == 0 else 1.0))
			if r.get("soak"): Hurt.apply(s, hit[i], "soak", 1.0, -2.0)


## Spells that Long Echo repeats land when their time comes.
static func echoes(s: Dictionary) -> void:
	if not s.later: return
	for it in s.later.filter(func(x): return x.t <= s.t):
		s.later.erase(it)
		var fx: Dictionary = Fx.of(s, it.name)
		Spells.small_cast(s, it.name, it.pow / Fx.card_pow(s, it.name), -0.8, fx.has("match") or fx.has("line"), it.at)


## Fused turrets and Traps cast their spell once a wave, when there is a crowd or a boss to hit (or the last of the wave).
static func fused_casts(s: Dictionary) -> void:
	var foes: Array = Lane.live(s)
	if not foes or not (foes.size() >= 4 or not s.queue or foes.any(func(e): return e.get("boss"))):
		return
	var go: Callable = func(on):
		var cast = Fx.of(s, on.card.name).get("cast")
		if cast == null or on.get("castW") == s.wave:
			return
		on.castW = s.wave
		Spells.small_cast(s, cast.name, cast.pow * Fx.extra(s, on.card) * Fx.lvl_mult(s, on.lvl), on.uid)
	for t in s.slots:
		if t != null and t.get("sowAt") == null:
			go.call(t)
	for pair in Lane.forts(s):
		var f = pair[0]
		if Fx.trap_on(f):
			go.call(f)


## Reflex triggers looked for once a tick: an enemy at the walls; a boss or Elite on the road, or N.reflexCrowd enemies.
static func triggers(s: Dictionary) -> void:
	if not s.hand:
		return
	var l_: Array = Lane.live(s)
	if not l_:
		return
	if l_.any(func(e): return e.y <= (Num.N.rangedWallY if e.get("ranged") else 0.0)) and Spells.reflex(s, "walls"):
		return
	if l_.size() >= Num.N.reflexCrowd or l_.any(func(e): return e.get("boss") or e.get("elite")):
		Spells.reflex(s, "big")


## Standing Order: is the fortress being damaged now, or was it in the last 5 s?
static func alarm(s: Dictionary) -> void:
	var now: float = s.fort.hp + s.fort.shield
	if now < s.fortWas - 0.01: s.alarmUntil = s.t + 5.0
	s.fortWas = now
