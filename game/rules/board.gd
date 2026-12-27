class_name Board
## The only place that puts turrets, Traps and equips on the pads, changes them and takes them away.


## A tower's health: (cost + 1) × towerHp0 (an All-in tower counts as cost 3), ×1.5 per merged level, +25% per equip, with
## this heir's scaling and heirlooms.
static func tower_hp(s: Dictionary, name: String, lvl := 1.0, equips := 0.0) -> float:
	var cost = Cards.CARD.get(name, {}).get("cost", 2.0)
	var base: float = Num.N.towerHp0 * Fx.of(s, name).get("hpMult", 1.0) * ((3.0 if cost is String else cost) + 1.0)
	return J.rnd(base * Fx.hp_scale(s) * Fx.lvl_mult(s, lvl) * (1.0 + Num.N.equipHp * equips) * s.eff.towerHp * (Omens.FRAIL if Omens.on(s, "twins") else 1.0))


static func rehp(s: Dictionary, t: Dictionary) -> void:
	var add: float = J.reduce(t.equips, 0.0, func(a: float, q): return a + Fx.of(s, q.name).get("hpAdd", 0.0))  # Bark Plating
	t.max = J.rnd(tower_hp(s, t.card.name, t.lvl, t.equips.size()) * Fx.gm(t.get("grow", 0.0)) * (1.0 + add) * (1.0 + 0.15 * t.get("butt", 0.0)))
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


## A card with growth or levels of its own is built with them (Compost, fusion); a fused turret's equip is built in.
static func fit_tower(s: Dictionary, t: Dictionary, c: Dictionary) -> void:
	var fx = Fx.of(s, t.card.name)
	if fx.get("sow") != null:
		return  # a Seed keeps them for the turret it becomes
	if fx.get("built"):
		t.equips.append(half_of(s, t.card, fx.built))
	if c.get("lv0"):
		t.lvl = maxf(t.lvl, c.lv0)
	if c.get("grows0"):
		t.grows = true
	if c.get("grow0"):
		t.grow = t.get("grow", 0.0) + c.grow0
	c.erase("lv0")
	if not Fused.is_fused(c.name):
		c.erase("grows0")
	c.erase("grow0")
	c.erase("lost")


## A fused card's other half as a card of its own on the board (it leaves with the fused card).
static func half_of(s: Dictionary, c: Dictionary, name: String) -> Dictionary:
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0, "vanish": true, "built": true, "pow": Fx.card_pow(s, name) * Fx.extra(s, c) }


## Is this equip only the other half of a fused one? It goes where that one goes.
static func _is_half(q: Dictionary) -> bool:
	return q.get("vanish") and q.get("built") == false


## The equips that can move to another turret: neither what is built into a fused one nor the halves, which attach() makes anew.
static func loose(equips: Array) -> Array:
	return equips.filter(func(q): return not q.get("built") and not _is_half(q))


## These equips, and the halves that go with them, are taken out of a list.
static func _take_off(s: Dictionary, equips: Array, gone: Array) -> Array:
	var left := equips.filter(func(q): return not J.has(gone, q))
	for q in gone:
		var also = Fx.of(s, q.name).get("also")
		if also: left.erase(J.find(left, func(x): return x.name == also and _is_half(x)))
	return left


static func take_off(s: Dictionary, t: Dictionary, gone: Array) -> void:
	t.equips = _take_off(s, t.equips, gone)
	rehp(s, t)


## Moves an equip from one turret to another.
static func hand_over(s: Dictionary, from: Dictionary, to: Dictionary, q: Dictionary) -> void:
	take_off(s, from, [q])
	attach(s, to, q, 0.0)


# What a play does to the pad it lands on, shared by play() and the drop preview, so the preview is the pad after the drop.
## The same card merged on: one level up, the stronger power kept, full health; a fort is rebuilt to its merged duration.
static func level_up(s: Dictionary, on: Dictionary, c: Dictionary, paid: float) -> void:
	var pow_: float = maxf(on.card.get("pow", 1.0), c.get("pow", 1.0) * Fx.of(s, on.card.name).get("evoPow", 1.0))
	if on.has("equips"):
		on.lvl = maxf(on.lvl, c.get("lv0", 0.0)) + 1.0 + Imbue.levels(c)
		c.erase("lv0")
		Omens.stamp(s, on)
		on.copies.append(c)
		on.paid += paid
		on.card.pow = pow_
		if c.get("x"): on.card.x = maxf(on.card.get("x", 0.0), c.x)
		rehp(s, on)
		on.hp = on.max
		return
	var walls_were := worths(s, [on])
	on.lvl = maxf(on.lvl, c.get("lv0", 0.0)) + 1.0
	c.erase("lv0")
	on.copies.append(c)
	on.card.pow = pow_
	if on.get("also") != null:
		on.also.lvl = on.lvl
		on.also.card.pow = Fx.card_pow(s, on.also.card.name) * Fx.extra(s, on.card)
	rewall(s, walls_were)
	on.left = Imbue.FOREVER if Imbue.on(on) != null else fort_dur(s, on.card.name, true)
	start_fresh(s, on)


## A Seed just built: it sprouts after its card's waves (Sow 0: at once).
static func plant(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	var sow = Fx.of(s, t.card.name).get("sow")
	if sow == null:
		fit_trap(s, i)
		return
	t.sowAt = s.wave + sow.n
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
		fit_tower(s, t, t.card)  # what the Seed was planted with (Compost, Graftwork)
	rehp(s, t)
	t.hp = t.max
	if sow != null and sow.get("grown"): grow_tower(s, t, sow.grown)
	fit_trap(s, i)


## A turret grows n: it hits harder, and the health it gains is added to what it has.
static func grow_tower(s: Dictionary, t: Dictionary, n: float) -> void:
	if n <= 0.0:
		return
	var was: float = t.max
	t.grow = t.get("grow", 0.0) + n
	rehp(s, t)
	t.hp = minf(t.max, t.hp + t.max - was)


## Root Anchor: boss skills can't move this turret or strip its growth.
static func anchored(s: Dictionary, t: Dictionary) -> bool:
	return t.equips.any(func(q): return Fx.of(s, q.name).get("anchor"))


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
	if h.get("hot", 0.0) > 0.0:
		h.hot -= dt
		return 0.0
	if Lane.live(s):
		# Bellows Pipe: full Heat sooner, but no sooner an Overheat
		h.heat = minf(1.0, h.get("heat", 0.0) + dt * gain * q.heatFast)
		h.warm = h.get("warm", 0.0) + dt * gain if q.heatFast > 1.0 else h.heat
		if h.warm >= 1.0 and not q.noOverheat and not spare.call():
			h.hot = over
			h.warm = 0.0
			h.heat = 0.0
	else:
		h.heat = maxf(0.0, h.get("heat", 0.0) - dt / Num.N.heatS)
		h.warm = maxf(0.0, h.get("warm", 0.0) - dt / Num.N.heatS)
	return 1.0 + h.get("heat", 0.0) * q.heatTop  # Bellows Pipe rank 3: ×3 at full Heat


## Abyssal Harpoon: an attack that hits a Dragged enemy makes the card stronger, once for each attack.
static func bite(s: Dictionary, equips: Array, hit: Array) -> bool:
	if not Fx.equip_has(s, equips, "bite") or not hit.any(func(e): return Hurt.stacks(s, e, "drag") > 0.0): return false
	for q in equips:
		var gain = Fx.of(s, q.name).get("bite")
		if gain: q.bite = q.get("bite", 0.0) + gain * q.get("pow", 1.0)
	return true


## Trap equips (equips work on turrets and Traps): can this equip go on pad i? A turret takes any; a Trap that isn't
## under a turret takes those that Fused.wears() names. A fused equip needs a place where both its parts work.
static func equip_fits(s: Dictionary, name: String, i: float) -> bool:
	var q := Fx.of(s, name)
	if Fx.has_trap(s, name) and not Lane.on_path(s, i): return false
	if J.at(s.slots, i) != null:
		return true
	var f = J.at(s.back, i)
	if f == null or f.get("under") or q.get("k") != "equip" or Fx.is_monument(s, f.card.name):
		return false
	return [name, q.get("also", name)].all(func(n): return Fused.wears(Fx.of(s, f.card.name), Fx.of(s, n)))


## An equip attached: each one +25% tower health, the new health added to what it has.
static func attach(s: Dictionary, tw: Dictionary, c: Dictionary, paid: float) -> void:
	tw.equips.append(c)
	var also = Fx.of(s, c.name).get("also")
	if also:
		tw.equips.append(J.mix([half_of(s, c, also), { "built": false }]))
	tw.paid += paid
	var was: float = tw.max
	rehp(s, tw)
	tw.hp += tw.max - was
	preheat(s, tw)


## What an equip gives once, as it is put on: Root Anchor's growth.
static func on_worn(s: Dictionary, on: Dictionary, q: Dictionary) -> void:
	var n: float = Fx.of(s, q.name).get("growNow", 0.0)
	if not n: return
	if on.has("equips"): grow_tower(s, on, n)
	else: on.grow = on.get("grow", 0.0) + n


## An equip on a Trap. Bark Plating's extra health is extra waves; Heat Sink rank 3 starts it at full Heat.
static func attach_trap(s: Dictionary, f: Dictionary, c: Dictionary) -> void:
	var also = Fx.of(s, c.name).get("also")
	var add: Array = [c]
	if also: add.append(J.mix([half_of(s, c, also), { "built": false }]))
	J.dflt(f, "gear", []).append_array(add)
	for x in add:
		var e: Dictionary = Fx.of(s, x.name)
		if e.get("hpAdd"): f.left += J.rnd(e.hpAdd * Num.N.gearWaves)
		if e.get("wake"): activate(s, f, s.back.find(f), "armed")  # Tripwire
		if e.get("heatStart"): f.heat = 1.0


## Reinforced Mount rank 3: a replaced tower's equips move to the new turret.
static func kept_equips(s: Dictionary, old) -> Array:
	return old.equips.duplicate() if old != null and Fx.equip_has(s, old.equips, "keepEquips") else []


## A Graft leaves a pad: it goes to the nearest turret (or Trap, with `traps`) with the growth, at rank 2 with the other equips.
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
	var go := loose(worn) if Fx.of(s, graft.name).get("graftEquips") else [graft]
	if t == null: go = go.filter(func(q): return equip_fits(s, q.name, to))
	for q in go:
		if t != null: attach(s, t, q, 0.0)
		else: attach_trap(s, s.back[to], q)
	if t != null: grow_tower(s, t, grow)
	else: s.back[to].grow = s.back[to].get("grow", 0.0) + grow
	return _take_off(s, worn, go)


## A Trap crumbles: its equips come back to your hand (the discard pile takes what doesn't fit), but a Graft moves on.
static func gear_back(s: Dictionary, f: Dictionary, i: float) -> void:
	var gear: Array = f.get("gear", [])
	f.gear = []
	if not gear: return
	Frost.lost(s, gear)
	for c in _graft(s, i, gear, f.get("grow", 0.0), true): Piles.to_pile([c], s.hand if s.hand.size() < s.handMax else s.discard)


## Pad i has no turret any more, nor the Trap that is fused under it. Gives the cards that lay there.
static func lift(s: Dictionary, i: float) -> Array:
	var t = J.at(s.slots, i)
	if t == null: return []
	s.slots[i] = null
	for e in s.enemies: if e.get("tgt") == i: e.tgt = null
	if J.g(J.at(s.back, i), "under"): clear_fort(s, i)
	return [t.card] + t.copies + t.equips


static func clear_tower(s: Dictionary, i: float) -> void:
	Piles.to_pile(lift(s, i), s.discard)


static func clear_fort(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if f == null: return
	s.back[i] = null
	unwall(s, f)
	Piles.to_pile([f.card] + f.copies + f.get("gear", []), s.discard)
	Mana.forts_changed(s)


## A tower or fort at 0 health falls: it goes to the discard pile with its copies and equips.
static func fall_pad(s: Dictionary, i: float) -> void:
	var lost = J.at(s.slots, i)
	# Root and Branch (Reflex): the turret doesn't fall
	if lost != null and lost.get("sowAt") == null and Spells.reflex(s, "fall", i):
		return
	if Landless.falls(s, int(i)): return
	lost = J.at(s.slots, i)
	var fort = J.at(s.back, i)
	if lost != null:
		lost.card.lost = true
		Ledger.note(s.led, "tfall")
		Frost.lost(s, lost.equips)
		s.lastLost = lost.card.sprout if lost.card.get("sprout") else lost.card.name
		lost.equips = _graft(s, i, lost.equips, lost.get("grow", 0.0), false)
		var patch = Fx.of(s, lost.card.name).get("fallPatch")
		if patch: Lane.add_patch(s, Lane.pad_at(s, i), patch)  # Thornback rank 3
		Frost.comes_back(s, lost)
		Imbue.fallen(s, lost)
	clear_tower(s, i)
	clear_fort(s, i)
	if lost != null:
		var vault = J.find(Lane.forts(s), func(p): return Fx.trap_on(p[0]) and Fx.of(s, p[0].card.name).get("seedVault"))
		if vault != null: vault_sow(s, Fx.of(s, vault[0].card.name).seedVault, vault[0].lvl)
	s.fx.append({ "e": "lost", "pad": i, "name": (lost if lost != null else fort).card.name if lost != null or fort != null else "" })


## Seed Vault: plant a Seed of the last turret lost on a free pad (it sprouts in n waves; it leaves the siege when it falls).
static func vault_sow(s: Dictionary, n: float, lvl: float) -> void:
	var name = s.lastLost
	var pad: float = Lane.free_pad(s, name) if name else -1.0
	if pad < 0.0:
		return
	var c: Dictionary = Fx.inst(s, name)
	c.vanish = true
	var t: Dictionary = mk_tower(s, c, 0.0)
	t.erase("toy")  # the Vault built this one, not you
	t.sowAt = s.wave + n
	if lvl > t.lvl:
		t.lvl = lvl
		rehp(s, t)
		t.hp = t.max
	s.slots[pad] = t
	s.fx.append({ "e": "say", "title": "Seed Vault", "text": "Seed Vault planted a Seed of " + Cards.shown(name) + "." })


## A Trap's waves once face-up: the one owner of Trap duration (card, rank, heirlooms and perks; a merge rebuilds it longer).
static func fort_dur(s: Dictionary, name: String, merged := false) -> float:
	var fx := Fx.of(s, name)
	if fx.get("k") != "fort": return 0.0
	return maxf(1.0, J.rnd(fx.get("last", Num.N.trapLast) * s.eff.fortDur * (1.0 + s.eff.fortMergeDur if merged else 1.0)))


## Waves a Trap waits face-down before it arms: its card's delay, 1 sooner at rank 3, never under 1.
static func arm_of(s: Dictionary, name: String) -> float:
	var fx := Fx.of(s, name)
	if fx.get("k") != "fort" or fx.get("monument"): return 0.0
	return maxf(1.0, fx.get("arm", 1.0) - (1.0 if Fx.rank_in(s, name) >= 3.0 else 0.0))


## A fort as built (no board effects yet: mk_fort adds a wall's fortress health). A Trap lies face-down (on false) until wave armAt.
static func new_fort(s: Dictionary, c: Dictionary, active := false) -> Dictionary:
	var f := { "uid": c.uid, "card": c, "t": 0.0, "lvl": 1.0, "copies": [], "armed": true, "left": fort_dur(s, c.name), "on": active,
		"armAt": Lane.own_wave(s) + arm_of(s, c.name) }
	if c.get("grow0"): f.grow = c.grow0
	if c.get("grows0"): f.grows = true
	if c.get("lv0"):
		f.lvl = c.lv0
	if c.get("imb"): f.left = Imbue.FOREVER
	var also = Fx.of(s, c.name).get("also")
	if also:
		f.also = new_fort(s, half_of(s, c, also), active)
		f.also.lvl = f.lvl
	return f


static func mk_fort(s: Dictionary, c: Dictionary, active := false) -> Dictionary:
	var f: Dictionary = new_fort(s, c, active)
	for half in _halves(f): _set_wall(s, half, wall_add(s, half), 0.0)
	c.erase("lv0")
	c.erase("grow0")
	if not Fused.is_fused(c.name):
		c.erase("grows0")
	c.erase("lost")
	return f


## A fused turret's Trap: works under it from now on, for as long as it stands.
static func fit_trap(s: Dictionary, i: float) -> void:
	var t = s.slots[i]
	var trap = Fx.of(s, t.card.name).get("under")
	if not trap or s.back[i] != null:
		return
	var f: Dictionary = new_fort(s, half_of(s, t.card, trap))
	f.under = true
	s.back[i] = f
	activate(s, f, i, "armed")


## Waves until a face-down Trap arms (0 once it works).
static func arms_in(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if Fx.trap_on(f) else maxf(1.0, f.get("armAt", s.wave + 1.0) - Imbue.sooner(s, f) - s.wave)


## Waves still to pass before a face-down Trap activates, as the player counts them: the card's own number when it is set, one
## less as each wave ends, 0 when the next wave called activates it.
static func waves_to_go(s: Dictionary, f: Dictionary) -> float:
	return 0.0 if Fx.trap_on(f) else maxf(0.0, f.get("armAt", s.wave + 1.0) - Imbue.sooner(s, f) - Lane.own_wave(s))


## A Monument placed (or leveled up) between waves gets every wave its card says.
static func start_fresh(s: Dictionary, f: Dictionary) -> void:
	if Fx.is_monument(s, f.card.name) and Lane.field_clear(s):
		f.fresh = true


## Each wave call: face-up Traps spend a wave (at 0 they crumble into the discard pile), then face-down Traps whose wave has
## come flip face-up and work from this wave on.
static func traps_age(s: Dictionary) -> void:
	for i in s.back.size():
		var f = s.back[i]
		if f == null: continue
		if f.get("fresh"):
			f.erase("fresh")
			continue
		if not Fx.trap_on(f) or f.get("under") or s.eff.fortsForever or feasts(s, f) or Landless.founded(s, i): continue
		f.left -= 1.0
		if f.left > 0.0: continue
		f.card.lost = true
		s.fx.append({ "e": "say", "title": "Monument" if Fx.is_monument(s, f.card.name) else "Trap", 
			"text": Cards.shown(f.card.name) + " ran out and is now in your discard pile." })
		gear_back(s, f, i)
		clear_fort(s, i)
		if not Fx.is_monument(s, f.card.name): HeroFights.leftovers(s, i)
	for i in s.back.size():
		var f = s.back[i]
		if f != null and not Fx.trap_on(f) and s.wave >= f.get("armAt", 0.0) - Imbue.sooner(s, f):
			activate(s, f, i, "armed")


## A face-down Trap turns up: its timer, effects and wall health start now.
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
	if fx.get("floodgate"):
		s.nextTurretDisc += fx.get("floodDisc", 1.0)  # Floodgate: Discount 1 on your next turret, when it activates
	if fx.get("seedVault"):
		vault_sow(s, fx.seedVault, f.lvl)  # Seed Vault: a Seed of the last turret lost
	if f.get("also") != null:
		activate(s, f.also, i, why)


## The Old Barrow spends growth instead of one of its waves, if it has enough.
static func feasts(s: Dictionary, f: Dictionary) -> bool:
	var feast = Fx.of(s, f.card.name).get("feast")
	if not feast or f.get("grow", 0.0) < feast: return false
	f.grow -= feast
	return true


## The fortress health this wall is worth at its strength now.
static func wall_add(s: Dictionary, f: Dictionary) -> float:
	var fx = Fx.of(s, f.card.name)
	return J.rnd(Num.fort_max(s.level) * s.fortMult * fx.wall * Fx.f_pow(s, f)) if fx.get("k") == "fort" and fx.get("wall") else 0.0


## A Trap and its fused other half, those of them that work.
static func _halves(f: Dictionary) -> Array:
	return ([f] + ([f.also] if f.get("also") != null else [])).filter(Fx.trap_on)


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
		if f == null: continue
		for half in _halves(f):
			var had := _gave(s, half)
			var more := wall_add(s, half) - had
			if more <= 0.0: continue
			half.wall = had + more
			s.fort.max += more
			s.fort.hp += more


static func unwall(s: Dictionary, f: Dictionary) -> void:
	for half in _halves(f): _set_wall(s, half, 0.0, _gave(s, half))


## Every wall of these Traps with its worth, to be read before something changes how strong they are.
static func worths(s: Dictionary, traps: Array) -> Array:
	var out := []
	for f in traps: if f != null: out.append_array(_halves(f).map(func(half): return [half, wall_add(s, half)]))
	return out


## Those walls have changed (level, form, rank): what each one gives changes by as much as its worth.
static func rewall(s: Dictionary, was: Array) -> void:
	for w in was:
		var had: float = w[0].get("wall", w[1])
		_set_wall(s, w[0], maxf(0.0, had + wall_add(s, w[0]) - w[1]), had)


## The fortress health that walls give now.
static func walls(s: Dictionary) -> float:
	var sum := 0.0
	for f in s.back: if f != null: for half in _halves(f): sum += _gave(s, half)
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
