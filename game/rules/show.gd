class_name Show
## Numbers for the screens. Nothing in the rules asks for them.


## What the next wave brings, by sign (the numbers the preview shows); k waves further on with k > 0.
static func preview_wave(s: Dictionary, k := 0.0) -> Dictionary:
	return preview_for(s, Waves.plan_of(s, s.wave + 1.0 + k))


static func preview_for(s: Dictionary, plan: Dictionary) -> Dictionary:
	var w: float = plan.w
	var crowd: bool = plan.signs.has("crowd")
	var b: Dictionary = Lane.boss_at(s.realm, w) if fmod(w, 10.0) == 0.0 else {}
	var out := { "w": w, "mobs": Omens.many(s, w, Waves.mobs_for(w, crowd)), "swift": 0.0, "armour": 0.0, "ranged": 0.0,
		"elite": 1.0 if plan.signs.has("elite") and not b else 0.0, "crowd": crowd, "boss": b.get("name", "") }
	for i in ceili(out.mobs):
		var t: Dictionary = Waves.mob_traits(w, i, plan.signs)
		if t.swift: out.swift += 1.0
		if t.armoured: out.armour += 1.0
		if t.ranged: out.ranged += 1.0
	if b.get("swift"): out.swift += b.get("n", 1.0)
	if b.get("armoured"): out.armour += b.get("n", 1.0)
	if Omens.on(s, "giants") and Omens.giants(w): out.giants = true
	if Omens.strolls(s, w): out.stroll = Lane.boss_at(s.realm, w + Omens.EARLY).name
	return out


## Play a card on a copy of the siege, to show what a pick would do: the cards it brings to the hand (with what they'd cost), how
## many enemies it hits and for how much each. Null when it can't be played that way.
static func try_pick(s: Dictionary, uid: float, pick: Dictionary):
	var t = SiegeSave.read(SiegeSave.write(s))
	if t == null:
		return null
	var had: Dictionary = J.set_of(t.hand.map(func(h): return h.uid))
	if not CardPlay.play(t, J.find_ix(t.hand, func(h): return h.uid == uid), -1.0, null, pick):
		return null
	var sum: Dictionary = {}
	for e in t.fx:
		if e.e == "hit" and e.get("id") != null: sum[e.id] = sum.get(e.id, 0.0) + e.dmg
	var got: Array = t.hand.filter(func(h): return not had.has(float(h.uid))).map(func(h): return { "name": h.name, "cost": Piles.cost_of(t, h) })
	return { "got": got, "hits": sum.size(), "dmg": ([0.0] + sum.values()).max() }


## A turret that is only looked at, with what playing it would do: The Warwolf's levels.
static func _as_played(s: Dictionary, t: Dictionary, pad: int) -> Dictionary:
	if Fx.of(s, t.card.name).get("devour"):
		t.lvl += CardPlay.levels(s, pad if pad >= 0 and Evo.same(s.slots[pad], t.card.name) else -1)
		Board.rehp(s, t)
	return t


## The numbers of what stands on a pad: every badge, pad face, popover, detail line and drop preview reads them here.
static func pad_numbers(s: Dictionary, pad: float):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	if t != null:
		var k = Turrets.tower_calc(s, pad)
		if k == null:
			return null
		return { "k": "turret", "dps": Turrets.dps_of(s, k), "reach": Reach.reach_at(s, pad), "pierce": k.pierce, "on": k.on, "hp": t.max, "threat": Enemies.threat_of(s, pad),
			"dur": 0.0, "left": 0.0, "dmg": 0.0, "banner": 0.0 }
	if f != null:
		var h := Reach.fort_hits(s, f)
		return { "k": "fort", "dps": 0.0, "reach": Reach.reach_of(s, f.card.name), "pierce": 0.0, "on": h.on, "hp": 0.0, "threat": 0.0,
			"dur": Imbue.FOREVER if Imbue.lasts(f) else Board.fort_dur(s, f.card.name, f.lvl > 1.0), "left": f.left, "dmg": h.dmg, "banner": h.banner }
	return null


## The card as it would be played now: its own power, an All-in card with the mana it would spend, no Stoke or Blaze (they show
## as their own markers).
static func probe(s: Dictionary, name: String) -> Dictionary:
	var c := { "uid": -1.0, "name": name, "disc": 0.0, "pow": Fx.card_pow(s, name) }
	c.x = Piles.x_paid(s) if Fx.is_x(c) else 0.0
	var own := Imbue.now(name)
	if own:
		c.imb = own.imb
		c.pow *= own.fpow
		if own.get("lv0"): c.lv0 = own.lv0
	return c


## What an imbued card's strength adds to the numbers it shows.
static func shown_x(name: String) -> float:
	return Imbue.now(name).get("fpow", 1.0)


## Reads a board with pad `pad` holding something else (a pad index past the last is an extra pad off the map), then
## puts the board back: the one gateway for numbers of a pad that does not exist yet.
static func suppose(s: Dictionary, pad: float, slot, back, read: Callable):
	var more: bool = pad >= s.slots.size()
	if more:
		s.slots.append(null)
		s.back.append(null)
	var t = s.slots[pad]
	var f = s.back[pad]
	s.slots[pad] = slot
	s.back[pad] = back
	var out = read.call()
	s.slots[pad] = t
	s.back[pad] = f
	if more:
		s.slots.pop_back()
		s.back.pop_back()
	return out


## The numbers of the pad a tower or fort card makes when built now on a free pad (no Neighbours or Watch Fire yet; Banners,
## flasks, heirlooms, Temper and rank all count). Equips and spells: null.
static func card_numbers(s: Dictionary, name: String):
	var kind = Fx.of(s, name).get("k")
	var c := probe(s, name)
	var pad: float = s.slots.size()
	if kind == "turret":
		return suppose(s, pad, _as_played(s, Board.mk_tower(s, c, 0.0), -1), null, func(): return pad_numbers(s, pad))
	if kind == "fort":
		return suppose(s, pad, null, Board.new_fort(s, c), func(): return pad_numbers(s, pad))
	return null


## Dragging a card onto a built pad: the pad's number now and after the drop, each in its own unit (DPS for a tower, seconds left
## for a fort). "After" is the pad as play() would leave it (the same merge, equip and replace steps).
static func drop_preview(s: Dictionary, pad: float, name: String):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	var fx := Fx.of(s, name)
	if fx.is_empty() or (t == null and f == null) or (fx.k == "equip" and Omens.on(s, "smith")):
		return null
	if (fx.k != "turret" and fx.k != "fort" and not (t != null and fx.k == "equip")) or not Lane.fits(s, name, pad):
		return null  # as play() refuses
	var c := probe(s, name)
	var same: bool = Evo.same(t if t != null else f, name) and fx.k != "equip"
	var slot = null
	var back = null
	if fx.k == "equip":
		slot = t.merged({ "card": t.card.duplicate(), "equips": t.equips.duplicate() }, true)
		Board.attach(s, slot, c, 0.0)
	elif same and t != null:
		slot = t.merged({ "card": t.card.duplicate(), "copies": t.copies.duplicate() }, true)
		Board.level_up(s, slot, c, 0.0)
		_as_played(s, slot, int(pad))
	elif same:
		back = f.merged({ "card": f.card.duplicate(), "copies": f.copies.duplicate() }, true)
		Board.level_up(s, back, c, 0.0)
	elif fx.k == "turret":
		slot = _as_played(s, Board.mk_tower(s, c, 0.0), int(pad))
		slot.equips = Board.kept_equips(s, t)
	else:
		back = Board.new_fort(s, c)
	var now: Dictionary = pad_numbers(s, pad)
	var after: Dictionary = suppose(s, pad, slot, back, func(): return pad_numbers(s, pad))
	return { "now": _head(now), "nowIn": _unit(now), "after": _head(after), "afterIn": _unit(after), "replace": not same and fx.k != "equip" }


static func _head(n: Dictionary) -> float:
	return n.dps if n.k == "turret" else ceilf(n.left)


static func _unit(n: Dictionary) -> String:
	return "dps" if n.k == "turret" else "secs"


## A spell's damage per enemy hit, as it would land now (its own power, spell power, research, level, Affinity).
static func spell_hit(s: Dictionary, name: String, base: float) -> float:
	return base * Fx.card_pow(s, name) * shown_x(name) * (1.0 + Num.N.chain * Spells.chain_for(s, name)) * s.eff.spellDmg * s.mult * (1.0 + Num.N.affDmg * s.aff)


## The statuses a spell puts on each enemy it hits, at its own power.
static func spell_on(s: Dictionary, name: String) -> Dictionary:
	var fx = Fx.of(s, name)
	return Fx.pow_on(fx.on, Fx.card_pow(s, name) * shown_x(name)) if fx.get("k") == "spell" and fx.get("on") != null else {}


## What a damage number written on a card is worth now: a spell's as spell_hit, a turret's damage a second with its level, skills
## and equips (the turret on pad `pad`, else one built now).
static func text_scale(s: Dictionary, name: String, pad := -1.0) -> float:
	var kind = Fx.of(s, name).get("k")
	if kind == "spell":
		return spell_hit(s, name, 1.0)
	if kind != "turret":
		return 1.0
	if pad >= 0.0 and s.slots[pad] != null and s.slots[pad].card.name == name:
		return _turret_scale(s, pad)
	var free: float = s.slots.size()
	return suppose(s, free, _as_played(s, Board.mk_tower(s, probe(s, name), 0.0), -1), null, func(): return _turret_scale(s, free))


static func _turret_scale(s: Dictionary, pad: float) -> float:
	var k = Turrets.tower_calc(s, pad)
	return k.power * k.rate / k.fx.sps * k.mul * s.mult if k != null else 1.0


## The damage a Trap's text names, as it lands now: each Burst's, or a second's on a Zone or Rubble (the Trap built on pad `pad`,
## its growth and equips included, else one set now).
static func trap_damage(s: Dictionary, name: String, pad := -1.0) -> float:
	var built = s.back[pad] if pad >= 0.0 else null
	var h := Reach.fort_hits(s, built if built != null and built.card.name == name else Board.new_fort(s, probe(s, name)))
	return (h.dmg if h.dmg else h.dps) * s.mult
