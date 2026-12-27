class_name SiegeSave
## A siege as text, and back.


## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped).
static func write(s: Dictionary) -> String:
	var o: Dictionary = J.mix([s, { "r": { "seed": s.r.start, "state": s.r.state() }, "fx": [] }])
	# what TestFlight build 40 looks for: a siege may move to a device that still has it
	o.back = s.back.map(_as_before)
	o = _named(o, _name_before)
	o.batch = J.mix([{ "start": s.t, "size": 1.0, "killed": 0.0, "boss": false }, s.batch])
	for k in ["ahead", "gave"]: if s[k] == null: o.erase(k)
	return J.json(o)


static func _as_before(f: Variant) -> Variant:
	if f == null: return null
	return J.mix([{ "hp": 1.0, "max": 1.0 }, f])


## Build 40 has other rules for fused cards: the type that comes first here leads, whichever card is named first.
const LED := { "Turret": 0, "Trap": 1, "Monument": 1, "Equip": 2, "Spell": 3 }


## Would build 40 take this fused card for another type than its Base's?
static func _turned(name: String) -> bool:
	var p = Fused.parts_of(name)
	return p != null and LED.get(Cards.CARD.get(p.a, {}).get("type"), 0) > LED.get(Cards.CARD.get(p.b, {}).get("type"), 0)


## The same data with every fused card in it changed by `with`, which takes the card (or null for a name alone) and its name.
static func _named(v: Variant, with: Callable) -> Variant:
	if v is Array: return v.map(func(x): return _named(x, with)) if v.any(func(x): return x is Array or x is Dictionary or x is String) else v
	if not v is Dictionary: return v
	var out := {}
	for k in v: out[k] = _named(v[k], with) if v[k] is Array or v[k] is Dictionary else v[k]
	return with.call(out) if out.get("name") is String else out


## A card that build 40 would play as another type is only its Base there, and keeps its name aside.
static func _name_before(c: Dictionary) -> Dictionary:
	if not _turned(c.name): return c
	c.whole = c.name
	c.name = Fused.parts_of(c.name).a
	return c


## A fused card by its name of today. In saves of build 40 the leading part may stand second, and `old` ones were used only once.
static func _name_now(c: Dictionary, old: bool) -> Dictionary:
	if c.has("whole"):
		c.name = c.whole
		c.erase("whole")
	elif _turned(c.name):
		var p: Dictionary = Fused.parts_of(c.name)
		c.name = Fused.joined(p.b, p.a, p.by)
	if old and Fused.is_fused(c.name) and not c.get("twin"): c.erase("vanish")
	return c


static func read(json: String):
	var o = J.parse(json)
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if o.over or not o.wave is float or o.r == null or not o.slots is Array or not o.back is Array or o.slots.size() != o.back.size(): return null
	if o.slots.any(func(t): return t != null and not t.hp is float): return null
	o = _named(o, _name_now.bind(not o.has("ash")))
	# what sieges got after this one was saved starts as in a new siege
	var fresh := Siege.new_siege({ "seed": 1.0, "level": o.get("level", 1.0), "hero": false, "deck": [] })
	fresh.padIds = range(o.slots.size()).map(func(i): return float(i))
	fresh.manaBase = o.get("manaMax", fresh.manaBase)
	for k in fresh: if not o.has(k): o[k] = fresh[k]
	var s: Dictionary = J.mix([o, { "r": Rng.new(o.r.seed, o.r.state), "fx": [] }])
	for name in Fused.names_in(s): Fx.of(s, name)  # so that every fused card in it is known
	if s.affEl == "Frost": s.affEl = "Water"  # an element of its own in some saves
	s.handMax = Num.N.handMax
	s.eff = Effects.fill_eff(s.eff)
	s.sp = J.mix([Spoils.new_sp(), s.sp])
	Waves.refill_plans(s)
	return s
