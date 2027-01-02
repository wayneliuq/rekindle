class_name Traps
## Traps and Monuments at work.



## A hit's bonus against the statuses on an enemy.
static func gear_vs(s: Dictionary, e: Dictionary, g: Dictionary) -> float:
	var x := 1.0
	if g.vsDrag and Hurt.stacks(s, e, "drag") > 0.0: x *= 1.0 + g.vsDrag
	if g.vsSoak and Hurt.stacks(s, e, "soak") > 0.0: x *= 1.0 + g.vsSoak
	if g.vsThorn and Hurt.stacks(s, e, "thorns") > 0.0: x *= 1.0 + g.vsThorn
	if g.perStatus: x *= 1.0 + g.perStatus * Hurt.kinds_on(s, e)
	return x * Hurt.burn_x(s, e, g.vsBurn)  # no Drought: that is for turrets


## An equipped Zone or Rubble's Undertow: its first enemy every N.trapEvery seconds.
static func zone_under(s: Dictionary, f: Dictionary, e: Dictionary, g: Dictionary) -> void:
	if g.under and s.t >= f.get("undT", 0.0):
		f.undT = s.t + Num.N.trapEvery / g.under
		Hurt.apply(s, e, "undertow", 1.0, f.uid)


## Damage that counts for the fortress, whoever's turn it is.
static func fort_damage(s: Dictionary, e: Dictionary, base: float, x := 1.0) -> void:
	var was := Hurt.source(s, "fort")
	Hurt.damage(s, e, base, x)
	s.cast = was


## What stands around a turret and takes a part of its damage: an Elderroot Sanctum, a hero.
static func guard_at(s: Dictionary, i) -> float:
	if i == null:
		return 1.0
	var g: float = 1.0
	for pair in Lane.forts(s):
		var f = pair[0]
		var j = pair[1]
		if not Fx.trap_on(f):
			continue
		var m = Fx.of(s, f.card.name).get("mantlet")
		if m and (Runes.has(f.card, "Oculus") or RealmMap.gap(Lane.pad_at(s, i), Lane.pad_at(s, j), Num.N.laneWidth) <= Num.N.monReach):
			g = minf(g, 1.0 - m * minf(1.6, Fx.f_mult(s, f)))
	g *= Deals.ruin(s, int(i)) * HeroFights.shelter(s, int(i)) * Landless.mortar(s, int(i))
	return maxf(0.2, g)


## Every Trap and Monument, and what each Linchpin copies: at its pad, every different Trap you have built or that is at work, at part
## of its strength, with a timer of its own. One that stands lends its level, growth and equips.
static func at_work(s: Dictionary) -> Array:
	var all := Lane.forts(s)
	var out := all.duplicate()
	for p in all:
		var pin: Dictionary = p[0]
		var fx: Dictionary = Fx.of(s, pin.card.name)
		if not fx.get("mimic") or not Fx.trap_on(pin): continue
		if fx.get("dealUnlike") and Deals.alike(s):
			pin.mimics = []
			continue
		var had: Array = pin.get("mimics", [])
		pin.mimics = []
		var kinds := _kinds(s, all)
		for name in kinds:
			var f: Dictionary = kinds[name]
			var own: Dictionary = Fx.of(s, f.card.name)
			if own.get("monument") or own.get("mimic"): continue
			var m = J.find(had, func(x): return x.get("like") == name)
			if m == null:
				var n: float = pin.get("copied", 0.0) + 1.0
				pin.copied = n
				m = { "like": name, "of": n, "uid": -1000000.0 - pin.uid * 1000.0 - n, "t": 0.0, "armed": true, "on": true, "w": s.wave }
			if m.w != s.wave: m.merge({ "w": s.wave, "t": m.t if own.get("shaft") else 0.0, "armed": true }, true)
			m.card = { "uid": m.uid, "name": f.card.name, "pow": f.card.get("pow", 1.0) * fx.mimic * Fx.f_mult(s, pin) }
			m.lvl = f.lvl
			m.left = Imbue.FOREVER
			m.copies = []
			m.grow = f.get("grow", 0.0)
			m.gear = f.get("gear", []) + pin.get("gear", [])
			m.wide = fx.get("evoReach", 0.0) * Num.N.rangeUnit
			pin.mimics.append(m)
			out.append([m, p[1]])
		pin.t = -J.reduce(pin.mimics, 0.0, func(a: float, m): return a + m.get("shots", 0.0))  # field.gd shows a Trap at work each time its time goes down
	return out


## The different Traps a Linchpin knows, by the name of their card: the strongest that stands, else one as you would build it.
static func _kinds(s: Dictionary, all: Array) -> Dictionary:
	var out := {}
	for p in all:
		var f: Dictionary = p[0]
		var name := Evo.base(f.card.name)
		if Fx.trap_on(f) and (not out.has(name) or Fx.f_mult(s, f) > Fx.f_mult(s, out[name])): out[name] = f
	for name in s.trapNames:
		if not out.has(name): out[name] = { "card": { "name": name, "pow": Fx.card_pow(s, name) }, "lvl": 1.0 }
	return out


## Traps arm again some seconds after they went off, and Monuments give what they give.
static func run(s: Dictionary, dt: float) -> void:
	var heat := Board.heat_of(s)
	var quick := Imbue.sooner(s)
	for pair in at_work(s):
		var f: Dictionary = pair[0]
		if not Fx.trap_on(f) or Deals.rests(s, f): continue
		var fx := Fx.of(s, f.card.name)
		if fx.get("k") != "fort": continue
		if Cards.bursts(fx): _re_arm(s, f, fx, heat, dt * quick * HeroFights.short_fuse(s, pair[1]))
		if fx.get("shaft"): Epic.dig(s, f, fx, pair[1], dt)
		if fx.get("moonEvery") and Deals.awake(s, f, fx.get("dealBeat", { "on": 1.0, "off": 0.0 })): Epic.tide(s, f, fx, dt)
		if not f.has("of"): _monument(s, f, fx, dt)  # a Linchpin copies only what a Trap does to enemies


## The seconds from one burst of a Trap to the next.
static func rearms(f: Dictionary, fx: Dictionary) -> float:
	return Runes.SIGNAL if Runes.has(f.card, "Signum") else fx.get("burstEvery", Num.N.trapEvery)


static func _re_arm(s: Dictionary, f: Dictionary, fx: Dictionary, heat: Dictionary, dt: float) -> void:
	var g := Reach.gear_of(s, f)
	var hot: float = Board.heat_rate(s, f, dt, heat.heatGain, heat.overheat, g, func(): return false) if g.heat else 1.0
	if f.get("armed"): return
	if f.get("extra"):  # Sluice Order: once more at once
		f.extra -= 1.0
		f.armed = true
		return
	f.t += dt * g.rate * hot * s.eff.trapFast * Runes.rate(f.card)
	if f.t >= rearms(f, fx) and (not fx.get("caldera") or Deals.full(f, fx)):
		f.armed = true
		f.t = 0.0
		s.trapsArmed = true


## Mana Well: the seconds from one discount to the next.
static func well_s(s: Dictionary, f: Dictionary, fx: Dictionary) -> float:
	return fx.get("wellEvery", 20.0) / (1.0 + Num.N.wellLevel * (f.lvl - 1.0)) / Runes.solo(s, f.card)


static func _monument(s: Dictionary, f: Dictionary, fx: Dictionary, dt: float) -> void:
	if fx.get("manaWell"):
		f.t += dt
		var every: float = well_s(s, f, fx)
		if f.t >= every:
			f.t -= every
			s.well = maxf(s.well, minf(f.lvl, s.well + 1.0))
	if fx.get("regen"): Hurt.repair(s, fx.regen * dt, 0.0)
	if fx.get("tithe"):  # Tithe Barn: Affinity for every building of yours that Grows
		f.t += dt
		if f.t < fx.titheS: return
		f.t -= fx.titheS
		if fx.has("dealTithe"): Deals.tithes(s, fx.dealTithe)
		Mana.gain_affinity(s, J.rnd(fx.tithe * Fx.growing(s) * Fx.lvl_mult(s, f.lvl) * Runes.solo(s, f.card)))


## Every Burst Trap of these pads goes off now if someone is near, and `more` times again.
static func go_off(s: Dictionary, pads: Array, more := 0.0) -> void:
	for p in at_work(s):
		if not pads.has(p[1]) or not Cards.bursts(Fx.of(s, p[0].card.name)): continue
		p[0].armed = true
		p[0].extra = p[0].get("extra", 0.0) + more
		p[0].pulled = s.t
		spring(s, p[0], p[1])


## An armed Trap goes off when enemies come close to its pad.
static func spring(s: Dictionary, f: Dictionary, pad: float) -> void:
	if not f.get("armed") or not Fx.trap_on(f) or Deals.rests(s, f) or f.get("hot", 0.0) > 0.0: return
	if Runes.has(f.card, "Signum") and s.t > f.get("pulled", -INF): return  # it waits for the player's tap
	var fx := Fx.of(s, f.card.name)
	if fx.get("k") != "fort" or not Cards.bursts(fx) or (fx.get("caldera") and not Deals.full(f, fx)): return
	var at := Lane.pad_at(s, pad)
	var reach := Reach.trap_reach_of(s, f)
	var foes: Array = Lane.alive(s) if fx.get("burrowX") else Lane.live(s)
	var hit: Array = foes.filter(func(e): return not Omens.away(s, e) and RealmMap.gap(Lane.ep(s, e), at, Num.N.laneWidth) <= reach)
	if hit and fx.get("dealAll"): hit = foes
	if hit: burst(s, f, fx, pad, J.sort(hit, func(a, b): return a.y - b.y))


static func burst(s: Dictionary, f: Dictionary, fx: Dictionary, pad: float, hit: Array) -> void:
	var dug: Array = hit.filter(func(e): return Lane.under(s, e))
	for e in dug: Lane.surface(s, e)
	f.armed = false
	f.t = 0.0
	var from: int = s.fx.size()
	s.fx.append({ "e": "burst", "pad": int(pad), "ids": hit.map(func(e): return e.id) })
	var h := Reach.fort_hits(s, f)
	var g := Reach.gear_of(s, f)
	f.shots = f.get("shots", 0.0) + 1.0
	var crit: bool = g.critEvery and fmod(f.shots, g.critEvery) == 0.0  # damage() doubles a crit
	var times: float = (3.0 if f.get("triple") else 1.0) * Deals.thirsty(s, f, fx)  # Last Fuse
	f.erase("triple")
	var hard: float = (g.critMult / 2.0 if crit else 1.0) * times
	var strikes := func(e: Dictionary, dmg: float) -> void:
		if e.dead: return
		var x: float = gear_vs(s, e, g) * Frost.vs(s, e, fx) * Deals.vs(fx, e) * hard * Hurt.luck(s, e, g, f.uid)
		Hurt.damage(s, e, dmg, x, crit)
		if e.dead: Board.slain(s, f, g, e, dmg, x * (2.0 if crit else 1.0))
	# the Trap bonus: against a crowd, or against enemies with the Trap's own sign
	var sign_ = fx.get("sign")
	var crowd_x: float = Num.N.trapBonus if sign_ == "crowd" and hit.size() >= Num.N.crowdAt else 1.0
	crowd_x *= Deals.mob(fx, hit.size())
	Board.bite(s, f.get("gear", []), hit, f.uid)
	if fx.get("floodgate"):
		for e in hit:
			strikes.call(e, h.dmg * crowd_x)
			Hurt.apply_on(s, e, h.on, f.uid)
	Deals.went_off(f, fx)
	if fx.get("caldera"):
		for e in hit:
			strikes.call(e, h.dmg * f.heap)
			Hurt.apply_on(s, e, Fx.pow_on(fx.get("burstOn", {}), Fx.f_mult(s, f)), f.uid)
			Hurt.apply_on(s, e, h.on, f.uid)
		f.heap = floorf(f.heap * fx.get("heapKeep", 0.0))
	if fx.get("cinderTrap"):
		for e in hit:
			Hurt.apply_on(s, e, h.on, f.uid)
			if fx.get("burnDouble"): Hurt.double(s, e, "burn", -60.0)
			if fx.get("dealEmbers"): strikes.call(e, DealActs.embers(s, e, fx))
	if fx.get("dealSwallow"): Deals.swallows(s, f, hit)
	if fx.get("single"): hit = J.sort(hit.duplicate(), func(a, b): return b.hp - a.hp).slice(0, 1)  # the toughest one
	if fx.get("spikes"):
		var crowd: float = 1.0 + fx.get("perOther", 0.0) * (hit.size() - 1.0)
		for e in hit:
			var own: float = Num.N.trapBonus if sign_ and sign_ != "crowd" and Fx.has_sign(e, sign_) else 1.0
			strikes.call(e, h.dmg * crowd * own * (fx.get("spikesBoss", 1.0) if e.get("boss") else 1.0) * (fx.get("burrowX", 0.0) if J.has(dug, e) else 1.0))
			if fx.get("burstOn") != null: Hurt.apply_on(s, e, Deals.pulls(fx, Fx.pow_on(fx.burstOn, Fx.f_mult(s, f))), f.uid)
			Hurt.apply_on(s, e, fx.get("evoOn", {}), f.uid)
			Hurt.apply_on(s, e, g.on, f.uid)
		if fx.get("pump"): _pumps(s, f, fx)
	if Frost.lens(s, f.get("gear", [])): Frost.through(s, hit.duplicate(), func(e): strikes.call(e, h.dmg))
	if g.leap: Hurt.leap(s, hit, h.dmg * g.leap, hard * (2.0 if crit else 1.0))
	for e in hit.slice(0, int(g.under)): Hurt.apply(s, e, "undertow", 1.0, f.uid)  # Harpoon Rig
	if g.twice:  # Tripwire: each Burst goes off twice
		f.echo = not f.get("echo")
		if f.echo: f.armed = true
	Hurt.lands(s, from)


## Twin Pump: once more at once, for its price.
static func _pumps(s: Dictionary, f: Dictionary, fx: Dictionary) -> void:
	f.more = f.get("more", 0.0) + 1.0
	f.armed = f.more <= fx.get("dealPumps", { "n": 1.0 }).n and Frost.delve(s, fx.pump)
	if not f.armed: f.more = 0.0
