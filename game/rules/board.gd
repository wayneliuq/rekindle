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
		t.equips.append(half_of(s, t.card, fx.built, 2.0))
	if c.get("lv0"):
		t.lvl = maxf(t.lvl, c.lv0)
	if c.get("grows0"):
		t.grows = true
	if c.get("grow0"):
		t.grow = t.get("grow", 0.0) + c.grow0
	c.erase("lv0")
	if not Fusion.is_fused(c.name):
		c.erase("grows0")
	c.erase("grow0")
	c.erase("lost")


## A fused card's other half as a card of its own on the board (it leaves with the fused card).
static func half_of(s: Dictionary, c: Dictionary, name: String, mul := 1.0) -> Dictionary:
	return { "uid": J.post(s, "uid", 1.0), "name": name, "disc": 0.0, "vanish": true, "built": true, "pow": Fx.card_pow(s, name) * Fx.extra(s, c) * mul }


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
	var was: Dictionary = t.card
	if sow != null:
		t.card = { "uid": was.uid, "name": sow.into, "disc": 0.0, "pow": was.get("pow", 1.0) * sow.get("pow", 1.0), "sprout": was.name, "vanish": was.get("vanish") }
		if sow.get("lvl"): t.lvl = maxf(t.lvl, sow.lvl)
		s.fx.append({ "e": "say", "title": "Grown", "text": was.name + " grew into a " + sow.into + "." })
		fit_tower(s, t, was)  # what the Seed was planted with (Compost, Graftwork)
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
		var bite = Fx.of(s, q.name).get("bite")
		if bite: q.bite = q.get("bite", 0.0) + bite * q.get("pow", 1.0)
	return true


## Trap equips (equips work on turrets and Traps): can this equip go on pad i? A turret takes any; a Trap that isn't
## under a turret takes any too, except that the ones that only make things faster (and Crits) need a Trap that Bursts.
static func equip_fits(s: Dictionary, name: String, i: float) -> bool:
	if J.at(s.slots, i) != null:
		return true
	var f = J.at(s.back, i)
	var q := Fx.of(s, name)
	if f == null or f.get("under") or q.get("k") != "equip" or Fx.is_monument(s, f.card.name):
		return false
	if q.get("crown"): return false
	if q.get("bite"): return Fx.bursts(Fx.of(s, f.card.name))
	if Fx.of(s, f.card.name).get("mimic") or Fx.bursts(Fx.of(s, f.card.name)): return true  # what a Linchpin wears works on every Trap it copies
	var faster_only: bool = (q.get("rate") or q.get("crit4") or q.get("heatFast")) and q.get("on") == null and not q.get("pierce") and not q.get("mult")
	return not faster_only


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


## Takes the Graft out of a list of equips, rank 2 all the others with it.
static func _grafted(s: Dictionary, equips: Array, graft: float) -> Array:
	return J.splice(equips, 0.0, equips.size(), []) if Fx.of(s, equips[graft].name).get("graftEquips") else J.splice(equips, graft, 1.0, [])


## A Trap crumbles: its equips come back to your hand (the discard pile takes what doesn't fit); a Graft instead goes to the nearest
## turret or Trap with the growth (rank 2: and the other equips).
static func gear_back(s: Dictionary, f: Dictionary, i: float) -> void:
	var gear: Array = f.get("gear", [])
	f.gear = []
	if not gear:
		return
	Frost.lost(s, gear)
	var graft: float = J.find_ix(gear, func(q): return Fx.of(s, q.name).get("graft"))
	var to: float = -1.0
	if graft >= 0.0:
		to = Lane.nearest_pad(s, i, func(j: int): return s.slots[j].get("sowAt") == null if s.slots[j] != null else s.back[j] != null and equip_fits(s, gear[graft].name, j))
	if to >= 0.0:
		var t = s.slots[to]
		for q in _grafted(s, gear, graft):
			if t != null: attach(s, t, q, 0.0)
			elif equip_fits(s, q.name, to): attach_trap(s, s.back[to], q)
			else: gear.append(q)
		if t != null: grow_tower(s, t, f.get("grow", 0.0))
		else: s.back[to].grow = s.back[to].get("grow", 0.0) + f.get("grow", 0.0)
	for c in Piles.home(gear):
		c.disc = 0.0
		c.pow = 1.0
		c.erase("stoke")
		(s.hand if s.hand.size() < s.handMax else s.discard).append(c)


static func clear_tower(s: Dictionary, i: float) -> void:
	var t = J.at(s.slots, i)
	if t == null:
		return
	s.slots[i] = null
	s.discard.append_array(Piles.home([t.card] + t.copies + t.equips))
	if J.g(J.at(s.back, i), "under"):
		clear_fort(s, i)


static func clear_fort(s: Dictionary, i: float) -> void:
	var f = J.at(s.back, i)
	if f == null:
		return
	s.back[i] = null
	unwall(s, f)
	var cards := Piles.home([f.card] + f.copies + f.get("gear", []))
	for c in cards: c.erase("stoke")
	s.discard.append_array(cards)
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
	for on in [lost, fort]:
		if on == null: continue
		for c in [on.card] + on.copies + on.get("equips", []):
			c.disc = 0.0
			c.pow = 1.0
			c.erase("stoke")
	if lost != null:
		lost.card.lost = true
		Ledger.note(s.led, "tfall")
		Frost.lost(s, lost.equips)
		s.lastLost = lost.card.sprout if lost.card.get("sprout") else lost.card.name
		# Graft: the growth (rank 2: and the other equips) passes to the nearest turret, and the Graft goes with it
		var graft: float = J.find_ix(lost.equips, func(q): return Fx.of(s, q.name).get("graft"))
		var to: float = Lane.nearest_pad(s, i, func(j: int): return s.slots[j] != null and s.slots[j].get("sowAt") == null) if graft >= 0.0 else -1.0
		if to >= 0.0:
			for q in _grafted(s, lost.equips, graft): attach(s, s.slots[to], q, 0.0)
			grow_tower(s, s.slots[to], lost.get("grow", 0.0))
		var patch = Fx.of(s, lost.card.name).get("fallPatch")
		if patch: Lane.add_patch(s, Lane.pad_at(s, i), patch)  # Thornback rank 3
		Frost.comes_back(s, lost)
		Imbue.fallen(s, lost)
	clear_tower(s, i)
	clear_fort(s, i)
	if lost != null:
		var vault = J.find(Lane.forts(s), func(p): return Fx.trap_on(p[0]) and Fx.of(s, p[0].card.name).get("seedVault"))
		if vault != null: vault_sow(s, Fx.of(s, vault[0].card.name).seedVault, vault[0].lvl)
	for e in s.enemies:
		if e.get("tgt") == i:
			e.tgt = null
	s.fx.append({ "e": "lost", "pad": i, "name": (lost if lost != null else fort).card.name if lost != null or fort != null else "" })


## Seed Vault: plant a Seed of the last turret lost on a free pad (it sprouts in n waves; it leaves the siege when it falls).
static func vault_sow(s: Dictionary, n: float, lvl: float) -> void:
	var name = s.lastLost
	var pad: float = Lane.free_pad(s)
	if not name or pad < 0.0:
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
	s.fx.append({ "e": "say", "title": "Seed Vault", "text": "Seed Vault planted a Seed of " + name + "." })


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
	if not Fusion.is_fused(c.name):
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
		s.fx.append({ "e": "say", "title": "Monument" if Fx.is_monument(s, f.card.name) else "Trap", "text": f.card.name + " ran out and is now in your discard pile." })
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


## The fortress health this wall added. It is kept, because a wall that grows or is tempered while it stands adds no more.
static func _gave(s: Dictionary, f: Dictionary) -> float:
	return f.wall if f.has("wall") else wall_add(s, f)


## The one owner of the fortress health that walls give: this wall gives `want` from now on, all of it whole.
static func _set_wall(s: Dictionary, f: Dictionary, want: float, had: float) -> void:
	f.wall = want
	s.fort.hp = minf(s.fort.hp, s.fort.max - had) + want
	s.fort.max += want - had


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
