class_name Frost
## Coldharrow's rules: Chill and ice, Affinity that is spent (Delve) or kept (Stockpile), and what its cards and enemies do.
## A frozen enemy is a wall: nobody behind it on the same road gets past until the ice melts or the enemy dies.
## Nothing here runs for the recordings of the web game (Siege.one_pace).

## Chill stacks that freeze an enemy, and how many it takes on a Soaked one.
const CHILL := 5.0
const CHILL_SOAKED := 3.0
## Each Chill stack makes an enemy hit this much weaker, up to CHILL stacks.
const WEAK := 0.1
## What a card's effect has when it spends Affinity.
const SPENDS := ["delve", "winch", "lode", "pump", "store", "valve"]
## Seconds a freeze lasts, seconds before the same enemy can freeze again, and a boss's share of both a freeze and its bonuses.
const SECS := 3.0
const AGAIN := 6.0
const BOSS := 0.5
## Cold Snap: the Affinity spent for each, seconds of ice for the front enemy, and how many can wait for an enemy to come.
const SNAP_EVERY := 5.0
const SNAP := 4.0
const SNAPS := 3.0
## A road can stay closed for this long. Once the ice is gone, the road stays open for OPEN seconds before the next wall.
const CLOSED := 8.0
const OPEN := 2.0
## Those held up stand in rows behind the ice.
const GAP := 2.0
const ROW := 2.2
const ABREAST := 3.0
## Ice saves the damage its enemy takes. When it goes, everyone this close or held up behind it takes that times BREAK, and Chill.
const BREAK := 2.0
const BREAK_FAR := 20.0
const BREAK_ON := { "chill": 2.0 }
## Soak for everyone piled up when the ice melts from Burn.
const MELT := { "soak": 2.0 }


# ---------------- ice ----------------
static func frozen(s: Dictionary, e: Dictionary) -> bool:
	return e.get("iceUntil", -1.0) > s.t


## What an enemy hits with now: Chill makes it weaker.
static func might(s: Dictionary, e: Dictionary) -> float:
	if not e.st.get("chill"): return e.atk
	return e.atk * (1.0 - WEAK * minf(CHILL, Siege.stacks(s, e, "chill")))


static func _road(s: Dictionary, e: Dictionary) -> Dictionary:
	return J.dflt(J.dflt(s, "roads", {}), J.k(J.nn(e.get("path"), 0.0)), { "from": null, "open": 0.0 })


## Can this enemy freeze now? A freeze that was paid for with Affinity doesn't wait for the road.
static func can(s: Dictionary, e: Dictionary, paid := false) -> bool:
	if e.dead or Siege.under(s, e) or s.t < e.get("iceFree", 0.0): return false
	if paid: return true
	var road := _road(s, e)
	return s.t >= road.open and (road.from == null or s.t - road.from < CLOSED)


## The Chill it takes to freeze this enemy where it stands.
static func needs(s: Dictionary, e: Dictionary) -> float:
	var n := CHILL_SOAKED if Siege.stacks(s, e, "soak") > 0.0 else CHILL
	for p in Siege.forts(s):
		var fx = Siege.fx_of(s, p[0].card.name)
		if fx.get("cairn") and Siege.trap_on(p[0]) and _in_reach(s, p, e): return maxf(1.0, n - fx.cairn)
	return n


static func _in_reach(s: Dictionary, p: Array, e: Dictionary) -> bool:
	return RealmMap.gap(Siege.ep(s, e), Siege.pad_at(s, p[1]), Num.N.laneWidth) <= Siege.trap_reach_of(s, p[0])


## Chill or Soak landed on an enemy: enough of it freezes the enemy.
static func check(s: Dictionary, e: Dictionary) -> void:
	var n := Siege.stacks(s, e, "chill")
	if n > 0.0 and n >= CHILL_SOAKED - 1.0 and can(s, e) and n >= needs(s, e): freeze(s, e)


static func freeze(s: Dictionary, e: Dictionary, secs := SECS, paid := false) -> bool:
	if not can(s, e, paid): return false
	if e.get("rope") and not Coldharrow.sharing:
		Coldharrow.share(s, e, func(x): freeze(s, x, secs, paid))
		return frozen(s, e)
	secs += Siege.last_sum(s, "iceLonger") + Coldharrow.thick(s, e)
	if e.get("boss"): secs *= BOSS
	e.iceFrom = s.t
	e.iceUntil = s.t + secs
	e.iceFree = e.iceUntil + AGAIN
	e.iceHeld = 0.0
	e.blocked = false
	e.tgt = null
	e.st.chill = []
	Siege._collect(s, Siege.stacks(s, e, "burn"))  # the ice puts out its Burn
	e.st.burn = []
	var road := _road(s, e)
	if road.from == null: road.from = s.t
	Ledger.note(s.led, "frozen")
	s.fx.append({ "e": "ice", "id": e.id })
	_on_ice(s, e)
	return true


## What Traps do when an enemy freezes near them.
static func _on_ice(s: Dictionary, e: Dictionary) -> void:
	var was: Array = [s.src, Siege.src_uid]
	s.src = "fort"
	for p in Siege.at_work(s):
		if e.dead: break
		var f: Dictionary = p[0]
		var fx = Siege.fx_of(s, f.card.name)
		if not (fx.get("powder") or fx.get("shaft")) or not Siege.trap_on(f) or not _in_reach(s, p, e): continue
		var h: Dictionary = Siege.fort_hits(s, f)
		var g: Dictionary = Siege.gear_of(s, f)
		f.t -= 1.0  # seen at work
		if fx.get("powder"):
			var at: Dictionary = Siege.pad_at(s, p[1])
			s.fx.append({ "e": "blast", "x": at.x, "y": at.y, "r": Siege.trap_reach_of(s, f) })
			for x in Siege.live(s): if _in_reach(s, p, x): Siege.damage(s, x, h.dmg, Siege.gear_vs(s, x, g))
		elif e.get("boss"): Siege.damage(s, e, h.dmg, Siege.gear_vs(s, e, g))
		elif not e.get("fell"): _fall(s, e, fx)
	s.src = was[0]
	Siege.src_uid = was[1]


## Open Shaft: the enemy drops out of the road and starts again at the top. Each enemy falls only once.
static func _fall(s: Dictionary, e: Dictionary, fx: Dictionary) -> void:
	var p: Dictionary = Siege.ep(s, e)
	s.fx.append({ "e": "fell", "id": e.id, "x": p.x, "y": p.y })
	Ledger.note(s.led, "fell")
	e.fell = true
	_break(s, e)
	e.iceUntil = s.t
	e.y = Num.N.lane
	e.hp = minf(e.hp, e["max"] * J.nn(fx.get("fallHp"), 0.5))
	e.wasY = e.y
	if fx.get("fallOn"): Siege.apply_on(s, e, fx.fallOn, -41.0, 60.0)


## Burn landed on a frozen enemy: the ice is gone at once, and everyone piled up behind it is Soaked.
static func melt(s: Dictionary, e: Dictionary) -> void:
	var held := pile(s, e)
	_thaw(s, e)
	Ledger.note(s.led, "rx:melt")
	for x in held: Siege.apply_on(s, x, MELT, -42.0, Num.N.spellStatusS)


static func _thaw(s: Dictionary, e: Dictionary) -> void:
	e.iceUntil = s.t
	e.iceFree = s.t + AGAIN
	s.fx.append({ "e": "thaw", "id": e.id })
	_break(s, e)


## The ice is gone, or its enemy died in it: what it saved hits everyone around. Once for each ice.
static func _break(s: Dictionary, e: Dictionary) -> void:
	if e.get("iceHeld") == null: return
	var dmg: float = e.iceHeld * BREAK
	e.erase("iceHeld")
	var near := Siege.live(s).filter(func(x): return not is_same(x, e) and (stuck(s, x) and x.stuck == e.id or Siege.dist(s, x, e) <= BREAK_FAR))
	if near.is_empty(): return
	var p: Dictionary = Siege.ep(s, e)
	Ledger.note(s.led, "broken")
	s.fx.append({ "e": "icebreak", "x": p.x, "y": p.y, "r": BREAK_FAR, "dmg": dmg })
	var was: Array = [s.src, Siege.src_uid, s.srcCard]
	s.src = "ice"
	Siege.src_uid = 0.0
	s.srcCard = ""
	for x in near:
		if dmg > 0.0: Siege.damage(s, x, dmg / s.mult)
		if not x.dead: Siege.apply_on(s, x, BREAK_ON, -44.0)
	s.src = was[0]
	Siege.src_uid = was[1]
	s.srcCard = was[2]


## The enemies on the road that are held up behind this frozen one.
static func pile(s: Dictionary, e: Dictionary) -> Array:
	return Siege.live(s).filter(func(x): return not is_same(x, e) and stuck(s, x) and x.stuck == e.id)


static func stuck(s: Dictionary, e: Dictionary) -> bool:
	return s.t - e.get("stuckT", -9.0) < 0.3


## The frozen enemies on the road, the furthest back first: what stands in the way this tick.
static func walls(s: Dictionary) -> Array:
	var out: Array = s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t and frozen(s, e))
	out.sort_custom(func(a, b): return a.y > b.y)
	return out.map(func(e): return { "id": e.id, "y": e.y, "path": J.nn(e.get("path"), 0.0), "n": 0.0 })


## Where an enemy that wants to walk to `to` gets: ice on its road holds it up.
static func held_at(s: Dictionary, e: Dictionary, to: float, ice: Array) -> float:
	for w in ice:
		if w.y >= e.y or w.id == e.id or not _same_road(s, e, w): continue
		var stop: float = w.y + GAP + ROW * floorf(w.n / ABREAST)
		if to >= stop: return to
		if e.get("boss") == "Auger" and Coldharrow.drills(s, e, w): return e.y
		w.n += 1.0
		e.stuck = w.id
		e.stuckT = s.t
		return minf(e.y, stop)
	return to


## Two roads that share a stretch are one road there.
static func _same_road(s: Dictionary, e: Dictionary, w: Dictionary) -> bool:
	var path: float = J.nn(e.get("path"), 0.0)
	if path == w.path: return true
	var paths: Array = RealmMap.map_of(s.realm).paths
	return RealmMap.gap(RealmMap.point_at(paths[path], w.y, 0.0, Num.N.laneWidth), RealmMap.point_at(paths[w.path], w.y, 0.0, Num.N.laneWidth), Num.N.laneWidth) < 4.0


## Pulls a frozen enemy back up the road, and everyone behind it with it.
static func heave(s: Dictionary, e: Dictionary, by: float) -> void:
	for x in pile(s, e): x.y = minf(Num.N.lane, x.y + by)
	e.y = minf(Num.N.lane, e.y + by)


## The front enemy that can freeze, on the road already.
static func _front(s: Dictionary) -> Variant:
	return J.find(Siege.front(s, INF), func(e): return can(s, e) and e.y < Num.N.lane - 4.0)


## Cold Snap: what spending water Affinity brings. The freeze waits for an enemy that can freeze.
static func snap(s: Dictionary) -> void:
	s.snaps = minf(SNAPS, s.get("snaps", 0.0) + 1.0)
	s.fx.append({ "e": "snap" })
	Ledger.note(s.led, "snap")


# ---------------- Affinity ----------------
## Affinity earned since you began on this element: what you hold and what you spent. The element's bonus counts this.
static func earned(s: Dictionary) -> float:
	return s.aff + (0.0 if Siege.one_pace else s.get("spent", 0.0))


## Spends Affinity, whatever it is for.
static func spend(s: Dictionary, n: float) -> void:
	n = minf(n, s.aff)
	if n <= 0.0: return
	s.aff -= n
	if Siege.one_pace: return
	s.spent = s.get("spent", 0.0) + n
	s.spentAt = s.t
	J.dflt(s, "spends", []).append({ "n": n, "t": s.t })
	for t in s.slots:
		if t != null and J.g(Siege.fx_of(s, t.card.name), "lode"): t.lode = J.nn(t.get("lode"), 0.0) + n
	Ledger.note(s.led, "spent", n)
	s.fx.append({ "e": "spend", "n": n })
	if s.affEl == "Water": for k in int(floorf(s.spent / SNAP_EVERY) - floorf((s.spent - n) / SNAP_EVERY)): snap(s)


## Is there anything in this deck that spends Affinity? Then a tap on the Affinity ring holds it back.
static func can_hold(s: Dictionary) -> bool:
	if s.get("hold"): return true
	var all: Array = J.cat([s.hand, s.deck, s.discard])
	for t in s.slots: if t != null: all = J.cat([all, [t.card], t.equips])
	for f in s.back: if f != null: all = J.cat([all, [f.card], J.arr(f.get("gear"))])
	return all.any(func(c): return c.get("deep") or SPENDS.any(func(k): return J.t(J.g(Siege.fx_of(s, c.name), k))))


## Delve: spends n Affinity if you have it and don't hold it.
static func delve(s: Dictionary, n: float) -> bool:
	if s.get("hold") or s.aff < n: return false
	spend(s, n)
	Ledger.note(s.led, "delve")
	return true


## A card's effect as it is played: the dearest Delve you can pay changes it.
static func delved(s: Dictionary, fx: Dictionary, aim = null) -> Dictionary:
	for d in J.arr(fx.get("delve")):
		if d.get("ice") and not _ice_target(s, fx, aim): continue  # nobody there can freeze: the Affinity stays
		if delve(s, d.n): return J.mix([fx, d])
	return fx


static func _ice_target(s: Dictionary, fx: Dictionary, aim) -> bool:
	if fx.get("all"): return Siege.live(s).any(func(e): return can(s, e, true))
	var e = _toughest(s, aim)
	return e != null and can(s, e, true)


static func _toughest(s: Dictionary, aim) -> Variant:
	return Siege.enemy_at(s, aim) if aim != null else J.at(J.sort(Siege.live(s), func(a, b): return b.hp - a.hp), 0.0)


## Cold Weld: what the fused card's own Delve makes it stronger by.
static func deep(s: Dictionary, c: Dictionary) -> float:
	return c.deep.x if c.get("deep") and delve(s, c.deep.n) else 1.0


## Stockpile: the card's effect while you hold enough. The highest step you reach counts.
static func stocked(s: Dictionary, fx: Dictionary) -> Dictionary:
	for step in fx.stock:
		if s.aff < step.at: continue
		return J.mix([fx, step.fx])
	return fx


## Ice House: the share of your Affinity that stays when you play another element.
static func kept(s: Dictionary) -> float:
	var best := 0.0
	for p in Siege.forts(s):
		var loss = J.g(Siege.fx_of(s, p[0].card.name), "loss")
		if loss and Siege.trap_on(p[0]): best = maxf(best, 1.0 - loss / Siege.lvl_mult(s, p[0].lvl))
	return best


## Company Store: the Affinity that pays for one missing mana, or 0 without a store.
static func store(s: Dictionary) -> float:
	if Siege.one_pace or s.get("hold"): return 0.0
	var best := 0.0
	for p in Siege.forts(s):
		var rate = J.g(Siege.fx_of(s, p[0].card.name), "store")
		if rate and Siege.trap_on(p[0]): best = minf(best, rate) if best else rate
	return best


## The Affinity it takes to pay a cost your mana doesn't cover, or -1 when it can't be paid.
static func shortfall(s: Dictionary, cost: float) -> float:
	var short := ceilf(cost - s.mana)
	if short <= 0.0: return 0.0
	var rate := store(s)
	var n := ceilf(short * rate)
	return n if rate and s.aff >= n else -1.0


## Strongroom: the bonus of all turrets for the Affinity you hold (rank 3: and what you spent a moment ago).
static func strong(s: Dictionary) -> float:
	var sum := 0.0
	for p in Siege.forts(s):
		var fx = Siege.fx_of(s, p[0].card.name)
		if not fx.get("strong") or not Siege.trap_on(p[0]): continue
		var aff: float = s.aff
		if fx.get("strongS"): for x in s.get("spends", []): if s.t - x.t < fx.strongS: aff += x.n
		sum += fx.strong * aff * Siege.f_mult(s, p[0])
	return sum


## Pressure Valve: how much faster this equip makes its turret or Trap now.
static func valve(s: Dictionary, q: Dictionary) -> float:
	return q.valve if q.get("valve") and s.t - s.get("spentAt", -99.0) < q.valveS else 0.0


# ---------------- turrets ----------------
## What a turret's shot is multiplied by for the ice around its target.
static func vs(s: Dictionary, e: Dictionary, fx: Dictionary) -> float:
	var x := 1.0
	if fx.get("vsFrozen") and frozen(s, e): x *= fx.vsFrozen
	if fx.get("vsStuck") and stuck(s, e): x *= fx.vsStuck
	return x


## Miner's Lamp: the enemy in range with the most others around it.
static func crowded(s: Dictionary, l_: Array) -> Dictionary:
	var best: Dictionary = l_[0]
	var most := -1
	var at: Array = l_.map(func(e): return Siege.ep(s, e))
	for i in l_.size():
		var n := 0
		for p in at: if RealmMap.gap(at[i], p, Num.N.laneWidth) <= Num.N.splash: n += 1
		if n > most:
			most = n
			best = l_[i]
	return best


## The Ice Lens among these equips, as its effect.
static func lens(s: Dictionary, equips: Array) -> Variant:
	for q in equips:
		var fx = Siege.fx_of(s, q.name)
		if J.g(fx, "lens"): return fx
	return null


## Ice Lens: a hit on a frozen enemy goes on to everyone behind it. `again` hits one more enemy. Every few hits freeze the target.
static func through(s: Dictionary, q: Dictionary, hit: Array, shots: float, again: Callable) -> void:
	for e in hit.duplicate():
		if not frozen(s, e): continue
		for x in pile(s, e):
			if hit.any(func(h): return is_same(h, x)): continue
			hit.append(x)
			again.call(x)
			if q.get("lensOn"): Siege.apply_on(s, x, q.lensOn, -43.0)
	if fmod(shots, q.iceEvery) == 0.0 and not hit.is_empty() and not hit[0].dead: freeze(s, hit[0])


# ---------------- the tick ----------------
static func tick(s: Dictionary, dt: float) -> void:
	for e in s.enemies.duplicate():  # ice that breaks can kill, and some come back in pieces
		if e.dead or e.get("iceHeld") == null or frozen(s, e): continue
		s.fx.append({ "e": "thaw", "id": e.id })
		_break(s, e)
	for k in s.get("roads", {}):
		var road: Dictionary = s.roads[k]
		if road.from != null and not s.enemies.any(func(e): return not e.dead and frozen(s, e) and J.k(J.nn(e.get("path"), 0.0)) == k):
			road.from = null
			road.open = s.t + OPEN
	if s.get("spends"): s.spends = s.spends.filter(func(x): return s.t - x.t < 20.0)
	var foes := Siege.live(s)
	if foes.is_empty(): return
	if s.get("snaps", 0.0) > 0.0 and not foes.any(func(e): return frozen(s, e)):
		var e = _front(s)
		if e != null and freeze(s, e, SNAP): s.snaps -= 1.0
	if s.get("midIce") != s.wave and Siege.last_sum(s, "midIce"):
		for e in foes:
			if e.y <= Num.N.lane / 2.0 and e.wave == s.wave and freeze(s, e):
				s.midIce = s.wave
				break
	# buildings that work by the clock do so while there are enemies on the road
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") != null: continue
		var fx = Siege.fx_of(s, t.card.name)
		if fx.get("winch"):
			t.clock = J.nn(t.get("clock"), 0.0) + dt
			if t.clock >= fx.winch.every and s.aff >= fx.winch.n and delve(s, fx.winch.n):
				t.clock = 0.0
				var e: Dictionary = Siege.front(s, 1.0)[0]
				Siege.apply_on(s, e, fx.winchOn, t.uid)
				s.fx.append({ "e": "winch", "slot": i, "id": e.id })
		if fx.get("donkey"):
			t.clock = J.nn(t.get("clock"), 0.0) + dt
			if t.clock >= fx.donkey:
				t.clock -= fx.donkey
				Siege.gain_affinity(s, J.nn(fx.get("donkeyN"), 1.0))
		_valves(s, t.equips, dt)
	for f in s.back: if f != null and Siege.trap_on(f): _valves(s, J.arr(f.get("gear")), dt)


static func _valves(s: Dictionary, equips: Array, dt: float) -> void:
	for c in equips:
		var q = Siege.fx_of(s, c.name)
		if not J.g(q, "valve"): continue
		c.clock = J.nn(c.get("clock"), 0.0) + dt
		if c.clock >= q.valveEvery and delve(s, 1.0): c.clock = 0.0


## A new wave: Motherlodes dig.
static func on_wave(s: Dictionary) -> void:
	for t in s.slots:
		if t != null and J.g(Siege.fx_of(s, t.card.name), "lode"): delve(s, 3.0)


# ---------------- Traps ----------------
## An enemy died: its ice breaks, and a Toll Gate in range takes its toll.
static func died(s: Dictionary, e: Dictionary) -> void:
	_break(s, e)
	for p in Siege.forts(s):
		var gate = J.g(Siege.fx_of(s, p[0].card.name), "gate")
		if not gate or not Siege.trap_on(p[0]) or not _in_reach(s, p, e): continue
		var f: Dictionary = p[0]
		if f.get("gateW") != s.wave:
			f.gateW = s.wave
			f.gateN = 0.0
		if f.gateN >= gate: continue
		f.gateN += 1.0
		f.t -= 0.01
		Siege.gain_affinity(s, 1.0)


## Cold Storage: its turret was destroyed or its Trap ran out.
static func lost(s: Dictionary, equips: Array) -> void:
	for c in equips:
		var bank = J.g(Siege.fx_of(s, c.name), "bank")
		if bank: Siege.gain_affinity(s, bank)


## Rank 3: Cold Storage comes back to your hand when its turret is destroyed.
static func comes_back(s: Dictionary, t: Dictionary) -> void:
	for c in t.equips.filter(func(q): return J.g(Siege.fx_of(s, q.name), "comeback")):
		if s.hand.size() >= s.handMax: return
		t.equips.erase(c)
		s.hand.append_array(Siege.home([J.mix([c, { "disc": 0.0, "pow": 1.0 }])]))


# ---------------- spells ----------------
## What the pack's spells do beyond damage and statuses.
static func cast(s: Dictionary, c: Dictionary, fx: Dictionary, targets: Array) -> void:
	if fx.get("ice"): for e in targets: freeze(s, e, fx.ice, true)
	if fx.get("shift"):
		var n: float = s.hand.size() + J.nn(fx.get("shiftMore"), 0.0)
		s.discard.append_array(Siege.home(s.hand).map(func(h): return J.mix([h, { "rip": 0.0, "disc": 0.0 }])))
		s.hand = []
		for k in int(n):
			var d = Siege.draw_one(s)
			if k == 0 and d != null and fx.get("shiftDisc"): d.disc += fx.shiftDisc
	if fx.get("hazard"): Siege.gain_mana(s, minf(fx.hazard, floorf(Siege.live(s).size() / 3.0)))
	if fx.get("mark"): s.onceW[c.name] = s.wave


## Is now a good time for Auto to cast this one?
static func bot_wants(s: Dictionary, fx: Dictionary) -> bool:
	var foes := Siege.live(s)
	if fx.get("shift"): return s.hand.size() >= 4 and not s.hand.any(func(h): return Siege.can_afford(s, h) and not J.g(Siege.fx_of(s, h.name), "shift"))
	if fx.get("hazard"): return foes.size() >= 3.0 * minf(2.0, fx.hazard)
	if fx.get("mark") and fx.get("draw"): return s.hand.size() <= 6
	if fx.get("all") and J.g(fx.get("on"), "chill"): return foes.size() >= 5 or foes.any(func(e): return J.t(e.get("boss")))
	return true
