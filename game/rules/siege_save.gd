class_name SiegeSave
## A siege as text, and back.


## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped).
static func write(s: Dictionary) -> String:
	return J.json(J.mix([s, { "r": { "seed": s.r.start, "state": s.r.state() }, "fx": [] }]))


static func read(json: String):
	var o = J.parse(json)
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if o.over or not o.wave is float or o.r == null or not o.slots is Array or not o.back is Array or o.slots.size() != o.back.size(): return null
	if o.slots.any(func(t): return t != null and not t.hp is float): return null
	# what sieges got after this one was saved starts as in a new siege
	var fresh := Siege.new_siege({ "seed": 1.0, "level": o.get("level", 1.0), "hero": false, "deck": [] })
	fresh.padIds = range(o.slots.size()).map(func(i): return float(i))
	fresh.manaBase = o.get("manaMax", fresh.manaBase)
	for k in fresh: if not o.has(k): o[k] = fresh[k]
	var s: Dictionary = J.mix([o, { "r": Rng.new(o.r.seed, o.r.state), "fx": [] }])
	# fused cards are known by their names: register the ones this siege holds
	var held: Array = s.hand + s.deck + s.discard
	for x in s.slots + s.back: if x != null: held += [x.card] + x.get("equips", x.get("gear", []))
	for c in held: if Fusion.is_fused(c.name): Fusion.learn_fusion(s, c.name)
	if s.affEl == "Frost": s.affEl = "Water"  # an element of its own in some saves
	s.handMax = Num.N.handMax
	s.eff = Effects.fill_eff(s.eff)
	s.sp = J.mix([Spoils.new_sp(), s.sp])
	Waves.refill_plans(s)
	return s
