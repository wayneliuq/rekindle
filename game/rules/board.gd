class_name Board
## The only place that puts turrets, Traps and equips on the pads, changes them and takes them away.


## What stands on pad i, a turret, a Trap or a Monument; or null.
static func stands(s: Dictionary, i: float) -> Variant:
	var t = J.at(s.slots, i)
	return t if t != null else J.at(s.back, i)


## A building gets stronger: whole again, and a wall gives as much more as it is worth.
static func stronger(s: Dictionary, b: Dictionary, n: float) -> void:
	if n <= 0.0: return
	if b.has("equips"):
		b.lvl += n
		rehp(s, b)
		b.hp = b.max
		return
	var walls_were := worths(s, [b])
	b.lvl += n
	rewall(s, walls_were)


## A tower's health: (cost + 1) × towerHp0 (an All-in tower counts as cost 3), ×1.5 per merged level, +25% per equip, with
## this heir's scaling and heirlooms.
static func tower_hp(s: Dictionary, name: String, lvl := 1.0, equips := 0.0) -> float:
	var cost = Cards.CARD.get(name, {}).get("cost", 2.0)
	var base: float = Num.N.towerHp0 * Fx.of(s, name).get("hpMult", 1.0) * ((3.0 if cost is String else cost) + 1.0)
	var frail: float = Deals.frail(s, name) * (Omens.FRAIL if Omens.on(s, "twins") else 1.0)
	return J.rnd(base * Fx.hp_scale(s) * Fx.lvl_mult(s, lvl) * (1.0 + Num.N.equipHp * equips) * s.eff.towerHp * frail)


static func rehp(s: Dictionary, t: Dictionary) -> void:
	t.max = J.rnd(tower_hp(s, t.card.name, t.lvl, t.equips.size()) * Fx.gm(t.get("grow", 0.0)) * (1.0 + 0.15 * t.get("butt", 0.0)))
	t.hp = minf(t.hp, t.max)


## Towers' health changed (Barnacle Plate): every tower's health grows by the same share.
static func retower(s: Dictionary, by: float) -> void:
	for t in s.slots:
		if t != null:
			rehp(s, t)
			t.hp = minf(t.max, t.hp * by)


static func mk_tower(s: Dictionary, c: Dictionary, paid: float) -> Dictionary:
	var t := { "uid": c.uid, "card": c, "equips": [], "cd": 0.3, "shots": 0.0, "builtAt": s.t, "builtW": s.wave, "lvl": 1.0, "copies": [],
		"paid": paid, "hp": 0.0, "max": 0.0 }
	Omens.stamp(s, t)
	t.lvl += Imbue.levels(c)
	fit_tower(s, t, c)
	if Piles.building_ahead(s): t.lvl += Num.N.aheadLevel
	rehp(s, t)
	t.hp = t.max
	return t


## A card with growth or levels of its own is built with them (Compost, an imbued card that fell, a fused showpiece).
static func fit_tower(s: Dictionary, t: Dictionary, c: Dictionary) -> void:
	var fx = Fx.of(s, t.card.name)
	var more: float = c.get("more", 0.0)  # from a Stoke
	c.erase("more")
	if fx.get("sow") != null:
		t.lvl += more
		return  # a Seed keeps the rest for the turret it becomes
	if c.get("lv0"):
		t.lvl = maxf(t.lvl, c.lv0)
	t.lvl = maxf(t.lvl, c.get("start", 1.0)) + more
	if c.get("grows0"):
		t.grows = true
	if c.get("grow0"):
		t.grow = t.get("grow", 0.0) + c.grow0
	for k in ["lv0", "grows0", "grow0", "lost"]: c.erase(k)


static func take_off(s: Dictionary, t: Dictionary, gone: Array) -> void:
	t.equips = t.equips.filter(func(q): return not J.has(gone, q))
	rehp(s, t)


## Moves an equip from one turret to another.
static func hand_over(s: Dictionary, from: Dictionary, to: Dictionary, q: Dictionary) -> void:
	take_off(s, from, [q])
	attach(s, to, q, 0.0)


# What a play does to the pad it lands on, shared by play() and the drop preview, so the preview is the pad after the drop.
## The same card merged on: a level up or more, the stronger power kept, full health. The mana of an All-in card is added: each counts
## as much as on a new building, and the level raises only what was there.
static func level_up(s: Dictionary, on: Dictionary, c: Dictionary, paid: float) -> void:
	if c.get("rune"): on.card.rune = c.rune
	var pow_: float = maxf(on.card.get("pow", 1.0), c.get("pow", 1.0) * Fx.of(s, on.card.name).get("evoPow", 1.0))
	var more: float = c.get("more", 0.0)
	if on.has("equips"):
		on.lvl = maxf(on.lvl, c.get("lv0", 0.0)) + c.get("start", 1.0) + Imbue.levels(c) + more  # showpieces add their levels
		c.erase("lv0")
		if c.get("x"): on.card.x = on.card.get("x", 0.0) + c.x / Fx.lvl_mult(s, on.lvl)
		Omens.stamp(s, on)
		_spare(s, on, c)
		on.paid += paid
		on.card.pow = pow_
		rehp(s, on)
		on.hp = on.max
		return
	var walls_were := worths(s, [on])
	on.lvl = maxf(on.lvl, c.get("lv0", 0.0)) + 1.0 + more
	c.erase("lv0")
	_spare(s, on, c)
	on.card.pow = pow_
	rewall(s, walls_were)


## The card that made a building stronger goes to the discard pile. An imbued one stays, or its powers would leave with it.
static func _spare(s: Dictionary, on: Dictionary, c: Dictionary) -> void:
	if c.get("imb"): on.copies.append(c)
	else: Piles.to_pile([c], s.discard)


## A Seed just built: it sprouts after its card's time (Sow 0: at once).
static func plant(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	var sow = Fx.of(s, t.card.name).get("sow")
	if sow == null: return
	t.sowAt = Flow.now(s) + sow.n
	if sow.n <= 0.0:
		sprout(s, i)


## A Seed sprouts into its turret (a token that turns back into the Seed card when it leaves the board).
static func sprout(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	var sow = Fx.of(s, t.card.name).get("sow")
	t.erase("sowAt")
	t.builtW = s.wave
	t.builtAt = s.t
	if sow != null:
		var seed_: String = t.card.name
		t.card = J.lay([t.card, { "name": sow.into, "disc": 0.0, "pow": t.card.get("pow", 1.0) * sow.get("pow", 1.0), "sprout": seed_ }])
		if sow.get("lvl"): t.lvl = maxf(t.lvl, sow.lvl)
		s.fx.append({ "e": "say", "title": "Grown", "text": seed_ + " grew into a " + sow.into + "." })
		fit_tower(s, t, t.card)  # what the Seed was planted with (Compost)
	rehp(s, t)
	t.hp = t.max
	if sow != null and sow.get("grown"): grow_tower(s, t, sow.grown)


## A turret grows n: it hits harder, and the health it gains is added to what it has.
static func grow_tower(s: Dictionary, t: Dictionary, n: float) -> void:
	if n <= 0.0:
		return
	var root = Deals.with(s, "dealRoots")
	if root != null and not is_same(root[0], t):  # Rootbound takes it
		n *= root[2].dealRoots
		t = root[0]
	var was: float = t.max
	t.grow = t.get("grow", 0.0) + n
	rehp(s, t)
	t.hp = minf(t.max, t.hp + t.max - was)


## Heat Sink rank 3: its turret starts at full Heat, when it is equipped and at each wave.
static func preheat(s: Dictionary, t: Dictionary) -> void:
	if t.get("sowAt") == null and t.equips.any(func(q): return Fx.of(s, q.name).get("heatStart")):
		t.heat = 1.0


## How fast Heat builds and how long an Overheat lasts (skills, research).
static func heat_of(s: Dictionary) -> Dictionary:
	var bellows: float = 2.0 if s.sk.get("Bellows Doctrine") else 1.0
	return { "heatGain": Meta.research_mult(s.rs, "Forge Bellows") * bellows / Num.N.heatS,
		"overheat": Num.N.overheatS * (1.0 / 3.0 if s.sk.get("Quick Fuse") else 1.0) * bellows }


## Heat (a turret's, or an equipped Trap's): its rate multiplier now, or 0 while it Overheats.
static func heat_rate(s: Dictionary, h: Dictionary, dt: float, gain: float, over: float, q: Dictionary, spare: Callable) -> float:
	if h.has("lvl") and Fx.last_sum(s, "hot"):  # Glasshouse
		h.heat = 1.0
		h.hot = 0.0
		return 1.0 + q.heatTop
	if h.get("hot", 0.0) > 0.0:
		h.hot -= dt
		return 0.0
	if Lane.live(s):
		h.heat = minf(1.0, h.get("heat", 0.0) + dt * gain)
		if h.heat >= 1.0 and not q.noOverheat and not spare.call():
			h.hot = over
			h.heat = 0.0
	else:
		h.heat = maxf(0.0, h.get("heat", 0.0) - dt / Num.N.heatS)
	return 1.0 + h.get("heat", 0.0) * q.heatTop  # Heat Sink: 3× at full Heat


## Abyssal Harpoon: each enemy that is hit without the Drag of `uid`, the turret or Trap that wears it, makes the card stronger. One
## counts again once that Drag has worn off. Called before the hit gives its Drag.
static func bite(s: Dictionary, equips: Array, hit: Array, uid: float) -> void:
	if not Fx.equip_has(s, equips, "bite"): return
	var free := func(e: Dictionary) -> bool: return not e.dead and not e.st.get("drag", []).any(func(x): return x.src == uid and x.until > s.t)
	var fresh := hit.filter(free).size()
	for q in equips: if Fx.of(s, q.name).get("bite"): q.bite = q.get("bite", 0.0) + Fx.of(s, q.name).bite * q.get("pow", 1.0) * fresh


## A turret or a Trap defeated this enemy with a hit of `dmg` × `x`: what its equips make of that.
static func slain(s: Dictionary, on: Dictionary, g: Dictionary, e: Dictionary, dmg: float, x: float) -> void:
	on.kills = on.get("kills", 0.0) + 1.0
	if g.killMana:  # Cutpurse
		if on.get("purseW") != s.wave:
			on.purseW = s.wave
			on.purse = 0.0
		if on.purse < g.killMana:
			on.purse += 1.0
			Mana.gain_mana(s, 1.0)
	if g.refire:  # Steel Feathers
		if on.has("cd"): on.cd = 0.0
		else: on.armed = true
	var own := Fx.of(s, on.card.name)
	if own.has("dealBothEnds"): on.hp = minf(on.max, on.hp + on.max * own.dealBothEnds.kill)
	if g.boom and own.has("dealChain"): DealActs.chain(s, e, dmg * g.boom, x, own.dealChain)
	elif g.boom: Hurt.boom(s, e, dmg * g.boom, x)


## Loose Screw: by the clock it jumps to another turret.
static func jumps(s: Dictionary) -> void:
	for t in s.slots.duplicate():
		if t == null: continue
		for q in t.equips.duplicate():
			var every: float = Fx.of(s, q.name).get("jumpS", 0.0)
			if not every or s.t - q.get("wornAt", s.t) < every: continue
			var to: Array = s.slots.filter(func(o): return o != null and o.uid != t.uid and o.get("sowAt") == null)
			q.wornAt = s.t
			if to: hand_over(s, t, to[s.r.pick(to.size())], q)


## What an equip only does for attacks, so its Trap has to Burst; and what only a turret can do.
const FOR_BURSTS := ["bite", "rate", "critEvery", "dice", "firstX", "twice", "refire", "boom", "killMana", "leap", "anyOn", "latelyRate", "rateGrow",
	"windS", "perNear"]
const FOR_TURRETS := ["crown", "stopN", "standS", "jumpS", "volleyS"]


## Trap equips (equips work on turrets and Traps): can this equip go on pad i? A turret takes any. What only changes attacks needs a
## Trap that Bursts. A Linchpin's equips work on every Trap it copies. A Monument wears none.
static func equip_fits(s: Dictionary, name: String, i: float, c := {}) -> bool:
	if J.at(s.slots, i) != null:
		return not s.slots[i].equips or not Fx.of(s, s.slots[i].card.name).get("dealHermit")
	if Runes.has(c, "Telum"): return false
	var f = J.at(s.back, i)
	var q := Fx.of(s, name)
	if f == null or q.get("k") != "equip" or FOR_TURRETS.any(func(k): return q.has(k)) or Fx.is_monument(s, f.card.name):
		return false
	var trap := Fx.of(s, f.card.name)
	if q.get("bite"): return Cards.bursts(trap)
	return trap.get("mimic") or Cards.bursts(trap) or q.get("on") != null or q.get("pierce") or not FOR_BURSTS.any(func(k): return q.has(k))


## An equip attached: each one +25% tower health, the new health added to what it has.
static func attach(s: Dictionary, tw: Dictionary, c: Dictionary, paid: float) -> void:
	tw.equips.append(c)
	c.wornAt = s.t
	Runes.ties(c, tw.lvl)
	tw.paid += paid
	var was: float = tw.max
	rehp(s, tw)
	tw.hp += tw.max - was
	preheat(s, tw)


## What an equip gives once, as it is put on.
static func on_worn(s: Dictionary, on: Dictionary, q: Dictionary) -> void:
	var n: float = Fx.of(s, q.name).get("growNow", 0.0)
	if not n: return
	if on.has("equips"): grow_tower(s, on, n)
	else: on.grow = on.get("grow", 0.0) + n


## An equip on a Trap. Heat Sink rank 3 starts it at full Heat.
static func attach_trap(s: Dictionary, f: Dictionary, c: Dictionary) -> void:
	J.dflt(f, "gear", []).append(c)
	c.wornAt = s.t
	Runes.ties(c, f.lvl)
	var e: Dictionary = Fx.of(s, c.name)
	if e.get("heatStart"): f.heat = 1.0


## A Graft leaves a pad: it goes to the nearest turret (or Trap, with `traps`) with the growth and all other equips.
## Gives the equips that stay behind.
static func _graft(s: Dictionary, i: float, worn: Array, grow: float, traps: bool) -> Array:
	var graft = J.find(worn, func(q): return Fx.of(s, q.name).get("graft"))
	if graft == null: return worn
	var takes := func(j: int) -> bool:
		if s.slots[j] != null: return s.slots[j].get("sowAt") == null
		return traps and s.back[j] != null and equip_fits(s, graft.name, j)
	var to: float = Lane.nearest_pad(s, i, takes)
	if to < 0.0: return worn
	var t = s.slots[to]
	var go := worn.duplicate()
	grow += Fx.of(s, graft.name).get("graftGrow", 0.0)
	if t == null: go = go.filter(func(q): return equip_fits(s, q.name, to))
	for q in go:
		if t != null: attach(s, t, q, 0.0)
		else: attach_trap(s, s.back[to], q)
	if t != null: grow_tower(s, t, grow)
	else: s.back[to].grow = s.back[to].get("grow", 0.0) + grow
	return worn.filter(func(q): return not J.has(go, q))


## A Trap crumbles: its equips come back to your hand, but a Graft moves on.
static func gear_back(s: Dictionary, f: Dictionary, i: float) -> void:
	var gear: Array = f.get("gear", [])
	f.gear = []
	if not gear: return
	for c in _graft(s, i, gear, f.get("grow", 0.0), true): Piles.to_pile([c], s.hand)


## Pad i has no turret any more. Gives the cards that lay there.
static func lift(s: Dictionary, i: float) -> Array:
	var t = J.at(s.slots, i)
	if t == null: return []
	s.slots[i] = null
	for e in s.enemies: if e.get("tgt") == i: e.tgt = null
	return [t.card] + t.copies + t.equips


## A boss takes the turret of pad i as it is, with all it wears, and may put it back.
static func taken(s: Dictionary, i: float) -> Dictionary:
	var t: Dictionary = s.slots[i]
	lift(s, i)
	return t


static func put_back(s: Dictionary, i: float, t: Dictionary, hp: float = t.max) -> void:
	t.hp = hp
	t.cd = 0.0
	s.slots[i] = t


## A building goes to another pad as it is, and takes the place of what stood there. That one leaves its equips to it, if they fit, and
## its levels if it is the same card.
static func move(s: Dictionary, from: int, to: int) -> void:
	var b: Dictionary = stands(s, from)
	var was = stands(s, to)
	var left: Array = was.get("equips", was.get("gear", [])) if was != null else []
	if was != null and Evo.same(was, Evo.base(b.card.name)): for k in int(was.lvl): level_up(s, b, { "name": was.card.name }, 0.0)
	for k in ["equips", "gear"]: if was != null and was.has(k): was[k] = []
	clear_tower(s, to)
	clear_fort(s, to)
	var row: Array = s.slots if s.slots[from] != null else s.back
	row[from] = null
	row[to] = b
	for e in s.enemies: if e.get("tgt") == float(from): e.tgt = null
	for q in left:
		if not equip_fits(s, q.name, to): Piles.to_pile([q], s.discard)
		elif b.has("equips"): attach(s, b, q, 0.0)
		else: attach_trap(s, b, q)
	Pads.built(s, to)


static func clear_tower(s: Dictionary, i: float) -> void:
	Piles.to_pile(lift(s, i), s.discard)


static func clear_fort(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if f == null: return
	s.back[i] = null
	unwall(s, f)
	Piles.to_pile([f.card] + f.copies + f.get("gear", []), s.discard)
	Mana.forts_changed(s)


## The player takes down what stands on pad i: all its cards go to the discard pile. No fall, so nothing "when destroyed" happens.
static func take_down(s: Dictionary, i: float) -> bool:
	if s.over or (J.at(s.slots, i) == null and J.at(s.back, i) == null): return false
	clear_tower(s, i)
	clear_fort(s, i)
	s.fx.append({ "e": "down_pad", "pad": i })
	return true


## A tower or fort at 0 health falls: it goes to the discard pile with its copies and equips.
static func fall_pad(s: Dictionary, i: float) -> void:
	var lost = J.at(s.slots, i)
	if Epic.firm(s, lost):
		lost.hp = maxf(1.0, lost.hp)
		return
	if lost != null and lost.get("sowAt") == null and Spells.reflex(s, "fall", i):
		return
	if Landless.falls(s, int(i)): return
	if lost != null and (Trophies.saves(s, lost, int(i)) or _stands_up(s, lost, i)): return
	lost = J.at(s.slots, i)
	var fort = J.at(s.back, i)
	if lost != null and s.get("deals"):
		DealActs.last_blow(s, lost, int(i))
		if DealActs.returns(s, lost, int(i)): return
	if lost != null:
		lost.card.lost = true
		Ledger.note(s.led, "tfall")
		s.lastLost = lost.card.sprout if lost.card.get("sprout") else lost.card.name
		lost.equips = _graft(s, i, lost.equips, lost.get("grow", 0.0), false)
		Imbue.fallen(s, lost)
	clear_tower(s, i)
	clear_fort(s, i)
	if lost != null:
		DealActs.fell(s, lost)
		var vault = J.find(Lane.forts(s), func(p): return Fx.trap_on(p[0]) and Fx.of(s, p[0].card.name).get("seedVault"))
		if vault != null: vault_sow(s, Fx.of(s, vault[0].card.name).seedVault, vault[0].lvl)
	s.fx.append({ "e": "lost", "pad": i, "name": (lost if lost != null else fort).card.name if lost != null or fort != null else "" })


## Livery Coat: its turret is whole again, once in a while.
static func _stands_up(s: Dictionary, t: Dictionary, i: float) -> bool:
	for q in t.equips:
		var every: float = Fx.of(s, q.name).get("standS", 0.0)
		if not every or s.t < q.get("standAt", 0.0): continue
		q.standAt = s.t + every
		t.hp = t.max
		s.fx.append({ "e": "pulledup", "pad": i })
		return true
	return false


## Seed Vault: plant a Seed of the last turret lost on a free pad (it sprouts in n rounds; it leaves the siege when it falls).
static func vault_sow(s: Dictionary, n: float, lvl: float) -> void:
	var name = s.lastLost
	var pad: float = Lane.free_pad(s) if name else -1.0
	if pad < 0.0:
		return
	var c: Dictionary = Fx.inst(s, name)
	c.vanish = true
	var t: Dictionary = mk_tower(s, c, 0.0)
	t.erase("toy")  # the Vault built this one, not you
	t.sowAt = Flow.now(s) + n
	if lvl > t.lvl:
		t.lvl = lvl
		rehp(s, t)
		t.hp = t.max
	s.slots[pad] = t
	s.fx.append({ "e": "say", "title": "Seed Vault", "text": "Seed Vault planted a Seed of " + name + "." })


## A fort as built (no board effects yet: activate() adds a wall's lives and all else it brings).
static func new_fort(c: Dictionary, active := false) -> Dictionary:
	var f := { "uid": c.uid, "card": c, "t": 0.0, "lvl": 1.0, "copies": [], "armed": true, "left": Imbue.FOREVER, "on": active }
	if c.get("grow0"): f.grow = c.grow0
	if c.get("grows0"): f.grows = true
	if c.get("lv0"):
		f.lvl = c.lv0
	f.lvl += c.get("more", 0.0)
	return f


static func mk_fort(s: Dictionary, c: Dictionary, active := false) -> Dictionary:
	var f: Dictionary = new_fort(c, active)
	if Fx.trap_on(f): _set_wall(s, f, wall_add(s, f), 0.0)
	for k in ["lv0", "grows0", "grow0", "lost", "more"]: c.erase(k)
	return f


## Traps that lay inactive in an older save get to work.
static func wake_traps(s: Dictionary) -> void:
	for i in s.back.size(): if s.back[i] != null: activate(s, s.back[i], i, "armed")


## A Trap or Monument starts to work: its timer, effects and wall health.
static func activate(s: Dictionary, f: Dictionary, i: float, why: String) -> void:
	if Fx.trap_on(f):
		return
	f.on = true
	f.t = 0.0
	f.armed = true
	s.trapsArmed = true
	_set_wall(s, f, wall_add(s, f), 0.0)
	Mana.forts_changed(s)
	Ledger.note(s.led, "trap:on")
	s.fx.append({ "e": "trap", "pad": i, "name": f.card.name, "why": why })
	var fx = Fx.of(s, f.card.name)
	if not fx.get("monument"): HeroFights.leftovers(s, int(i))
	if fx.get("floodgate"):
		s.nextTurretDisc = maxf(s.nextTurretDisc, fx.get("floodDisc", 1.0))  # Floodgate: your next turret costs 1 less
	if fx.get("seedVault"):
		vault_sow(s, fx.seedVault, f.lvl)  # Seed Vault: a Seed of the last turret lost


## The fortress health this wall is worth at its strength now.
static func wall_add(s: Dictionary, f: Dictionary) -> float:
	var fx = Fx.of(s, f.card.name)
	return minf(Num.N.wallMost, Fx.whole(s, f, Num.N.lives * Num.N.wallLives * fx.wall * Fx.f_pow(s, f))) if fx.get("k") == "fort" and fx.get("wall") else 0.0


## The fortress health this wall added. Known from the wall itself, so it is taken back whole however the wall changed.
static func _gave(s: Dictionary, f: Dictionary) -> float:
	return f.wall if f.has("wall") else wall_add(s, f)


## The one owner of the fortress health that walls give: this wall gives `want` from now on, all of it whole.
static func _set_wall(s: Dictionary, f: Dictionary, want: float, had: float) -> void:
	f.wall = want
	s.fort.hp = minf(s.fort.hp, s.fort.max - had) + want
	s.fort.max += want - had


## A wall that got stronger while it stands (growth, Temper) gives more, and never less than it gave.
static func raise_walls(s: Dictionary) -> void:
	for f in s.back:
		if f == null or not Fx.trap_on(f): continue
		var had := _gave(s, f)
		var more := wall_add(s, f) - had
		if more <= 0.0: continue
		f.wall = had + more
		s.fort.max += more
		s.fort.hp += more


static func unwall(s: Dictionary, f: Dictionary) -> void:
	if Fx.trap_on(f): _set_wall(s, f, 0.0, _gave(s, f))


## Every wall of these Traps with its worth, to be read before something changes how strong they are.
static func worths(s: Dictionary, traps: Array) -> Array:
	return traps.filter(Fx.trap_on).map(func(f): return [f, wall_add(s, f)])


## Those walls have changed (level, form, rank): what each one gives changes by as much as its worth.
static func rewall(s: Dictionary, was: Array) -> void:
	for w in was:
		var had: float = w[0].get("wall", w[1])
		_set_wall(s, w[0], maxf(0.0, had + wall_add(s, w[0]) - w[1]), had)


## The fortress health that walls give now.
static func walls(s: Dictionary) -> float:
	var sum := 0.0
	for f in s.back: if Fx.trap_on(f): sum += _gave(s, f)
	return sum


static func note_merge(s: Dictionary, lvl: float, tower: bool) -> void:
	Ledger.note(s.led, "merge")
	if tower and lvl >= 4.0:
		Ledger.note(s.led, "lv4")
		Ledger.top(s.led, "mx:lv4now", s.slots.filter(func(t): return t != null and t.lvl >= 4.0).size())


## Full House: every open site built (once per siege).
static func note_full(s: Dictionary) -> void:
	if s.led.get("f:full"): return
	for i in s.slots.size():
		if s.slots[i] == null and s.back[i] == null: return
	s.led["f:full"] = 1.0
	Ledger.note(s.led, "full")


## Lives paid for good: the castle has fewer from now on.
static func shrink(s: Dictionary, n: float) -> void:
	s.fort.hp -= n
	s.fort.max -= n


## A turret appears on an empty pad without being played.
static func stand(s: Dictionary, pad: float, t: Dictionary) -> void:
	s.slots[pad] = t
