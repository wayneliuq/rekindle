class_name Lasting
## What works on by itself: spells that wait, rain or repeat, and cards that cast on their own.

const FLIES := 30.0  ## how far a flock flies in a second, in map units


## What new enemies walk in with: the statuses of Spring Tide, and Scorching Sun's.
static func walk_in(s: Dictionary, e: Dictionary) -> void:
	var dur: float = Num.N.spellStatusS * (1.5 if s.sk.get("Tidecaller's Oath") else 1.0)
	for l in s.lasting:
		var fx := Fx.of(s, l.name)
		var on = fx.get("next", {}).get("on")
		if on != null:
			Hurt.apply_on(s, e, Fx.pow_on(on, l.pow), l.uid, dur)
	for w in s.walk:
		if w.until > s.t:
			Hurt.apply_on(s, e, w.on, w.uid, dur)


## Spells that wait on the road: Long Fuse, Burn Line; and Drought, under which no Burn runs out.
static func road_spells(s: Dictionary) -> void:
	if Fx.last_sum(s, "burnStays"):
		for e in s.enemies:
			for b in e.st.burn:
				if b.until > s.t:
					b.until = maxf(b.until, s.t + 0.5)
	if not s.matches and not s.fires:
		return
	var was: Dictionary = s.cast
	s.matches = s.matches.filter(func(m):
		var hit: Array = Lane.in_area(s, m, m.r)
		if hit.size() < m.at and not hit.any(func(e): return e.get("boss")):
			return true
		Hurt.source(s, "spell:" + m.name, m.name)
		s.fx.append({ "e": "aim", "x": m.x, "y": m.y, "r": m.r })
		for e in hit:
			Hurt.damage(s, e, (m.dmg + m.per * floorf(Flow.now(s) - m.w)) * m.pow)
		return false
	)
	for f in s.fires:
		for e in Lane.live(s):
			if absf(Lane.ep(s, e).y - f.y) <= Num.N.lineWide:
				Hurt.apply_on(s, e, f.on, f.uid, Num.N.spellStatusS)
	s.cast = was


## Spells that rain for some seconds.
static func rain(s: Dictionary, dt: float) -> void:
	s.rains = s.rains.filter(func(r): return r.until > s.t)
	for r in s.rains:
		Hurt.source(s, "spell:" + r.name, r.name, 0.0, { "rain": true })
		var hit := Lane.live(s)
		if r.get("roams") and hit:  # Murmuration flies to the biggest crowd
			var to := Lane.ep(s, Frost.crowded(s, hit))
			var far := RealmMap.gap(r.at, to, Num.N.laneWidth)
			var by: float = 1.0 if far <= FLIES * dt else FLIES * dt / far
			r.at = { "x": lerpf(r.at.x, to.x, by), "y": lerpf(r.at.y, to.y, by) }
		var focus := 1.0  # fewer enemies than drops: the first one gets the rest
		if r.get("front"):
			hit = Lane.in_area(s, r.at, r.get("r", 20.0)) if r.get("at") != null else Lane.front(s, r.front)
			focus = maxf(1.0, r.front - hit.size() + 1.0)
		for i in hit.size():
			Hurt.damage(s, hit[i], r.dps * dt * r.pow * (focus if i == 0 else 1.0))
			if r.get("soak"): Hurt.apply(s, hit[i], "soak", 1.0, -2.0)


## Spells that Long Echo repeats land when their time comes.
static func echoes(s: Dictionary) -> void:
	if not s.later: return
	for it in s.later.filter(func(x): return x.t <= s.t):
		s.later.erase(it)
		if it.get("waits"): Spells.late(s, it)
		else: Spells.again(s, { "fx": Fx.of(s, it.name) }.merged(it, true), -0.8, it.at)


## Reflex triggers looked for once a tick: an enemy at the walls; a boss or Elite on the road, or N.reflexCrowd enemies.
static func triggers(s: Dictionary) -> void:
	if not s.hand:
		return
	var l_: Array = Lane.live(s)
	if not l_:
		return
	if l_.any(func(e): return e.y <= Num.N.gateNear):
		RuneActs.guards(s)
		if Spells.reflex(s, "walls"): return
	if l_.size() >= Num.N.reflexCrowd or l_.any(func(e): return e.get("boss") or e.get("elite")):
		Spells.reflex(s, "big")
