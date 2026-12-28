class_name SiegeSave
## A siege as text, and back.


## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped).
static func write(s: Dictionary) -> String:
	var o: Dictionary = J.mix([s, { "r": { "seed": s.r.start, "state": s.r.state() }, "fx": [] }])
	# what TestFlight build 40 looks for: a siege may move to a device that still has it
	o.back = s.back.map(_as_before)
	o = _named(o, _name_before)
	o.lastLost = BEFORE.get(Evo.base(o.lastLost), o.lastLost)
	o.batch = J.mix([{ "start": s.t, "size": 1.0, "killed": 0.0, "boss": false }, s.batch])
	for k in ["ahead", "gave"]: if s[k] == null: o.erase(k)
	return J.json(o)


static func _as_before(f: Variant) -> Variant:
	if f == null: return null
	return J.mix([{ "hp": 1.0, "max": 1.0 }, f])


## The same data with every card in it changed by `with`: cards, and what a card left on the road, have a name.
static func _named(v: Variant, with: Callable) -> Variant:
	if v is Array: return v.map(func(x): return _named(x, with)) if v.any(func(x): return x is Array or x is Dictionary) else v
	if not v is Dictionary: return v
	var out := {}
	for k in v: out[k] = _named(v[k], with) if v[k] is Array or v[k] is Dictionary else v[k]
	if out.get("name") is String: with.call(out)
	return out


## Cards that build 40 doesn't know, each as one it can play in its place.
const BEFORE := { "Fusion": "Welding Rig", "Still Water": "Scout's Report", "Riverheart": "Tide Lens", "Cross Current": "Undertow",
	"Confluence": "Water Cannon", "The Undertide": "Reef Spikes", "High Tide Shrine": "Royal Banner", "The Drowned King": "Water Cannon",
	"First Spark": "Kindling", "Coalheart": "Ember Coil", "Flashover": "Flame Wave", "Twinfire Tower": "Furnace Mortar",
	"The Crucible": "Slag Pit", "The Undying Forge": "Royal Banner", "The Second Sun": "Furnace Mortar", "First Green": "Scout's Report",
	"Heartwood": "Root Anchor", "Briar Burst": "Thornburst", "Twin Oak": "Bramble Post", "The Deep Thicket": "Furrow Mine",
	"The Elder Grove": "Royal Banner", "The World Root": "Bramble Post" }


static func _name_before(c: Dictionary) -> void:
	var known = BEFORE.get(Evo.base(c.name))
	if known == null: return
	c.whole = [c.name, c.get("sprout")]
	c.name = known
	c.erase("sprout")


static func _name_now(c: Dictionary) -> void:
	if not c.has("whole"): return
	c.name = c.whole[0]
	if c.whole[1] != null: c.sprout = c.whole[1]
	c.erase("whole")


## Until fusion went by mana, a fused card was both its cards at once, "Spray Tower + Undertow · Water Fusion". Each becomes what the
## two make now, and is a card in a pile again.
static func _unfuse(s: Dictionary) -> void:
	for on in s.slots + s.back:
		if on == null: continue
		on.erase("under")
		if on.get("also") != null and on.also.get("wall"): Board.unwall(s, on.also)
		on.erase("also")
		var worn: String = "equips" if on.has("equips") else "gear"
		var old: Array = on.get(worn, []).filter(func(q): return q.name.contains(BY))
		if not old: continue
		on[worn] = on[worn].filter(func(q): return not J.has(old, q) and q.get("built") != false)
		Piles.to_pile(old, s.discard)
	for i in s.slots.size():
		if s.slots[i] != null and s.slots[i].card.name.contains(BY): Board.clear_tower(s, i)
		if s.back[i] != null and (s.back[i].card.name.contains(BY) or s.back[i].card.get("built")): Board.clear_fort(s, i)
	for k in ["later", "lasting"]: s[k] = s[k].filter(func(x): return not x.name.contains(BY))
	if s.lastLost.contains(BY): s.lastLost = ""
	for pile in [s.hand, s.deck, s.discard]: for c in pile: if c.name.contains(BY): _result(s, c)


const BY := " · "


static func _result(s: Dictionary, c: Dictionary) -> void:
	var two: Array = c.name.left(c.name.find(BY)).split(" + ")
	var total := 0.0
	for n in two: total += J.num(Cards.ranked_cost(n, Fx.rank_in(s, n))) if not Fx.costs_x(n) else 0.0
	var el = J.find(two.map(Cards.element_of), func(x): return x != "Neutral")
	for k in ["pdisc", "fpow", "deep", "lv0", "grow0", "grows0", "ripen", "sprout", "vanish"]: c.erase(k)
	c.name = Fusion.result(el if el != null else Fusion.home(s), total)
	if Fusion.level(total) > 1.0: c.start = Fusion.level(total)


static func read(json: String):
	var o = J.parse(json)
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if o.over or not o.wave is float or o.r == null or not o.slots is Array or not o.back is Array or o.slots.size() != o.back.size(): return null
	if o.slots.any(func(t): return t != null and not t.hp is float): return null
	o = _named(o, _name_now)
	# what sieges got after this one was saved starts as in a new siege
	var fresh := Siege.new_siege({ "seed": 1.0, "level": o.get("level", 1.0), "hero": false, "deck": [] })
	fresh.padIds = range(o.slots.size()).map(func(i): return float(i))
	fresh.manaBase = o.get("manaMax", fresh.manaBase)
	for k in fresh: if not o.has(k): o[k] = fresh[k]
	var s: Dictionary = J.mix([o, { "r": Rng.new(o.r.seed, o.r.state), "fx": [] }])
	if s.affEl == "Frost": s.affEl = "Water"  # an element of its own in some saves
	s.handMax = Num.N.handMax
	s.eff = Effects.fill_eff(s.eff)
	s.sp = J.mix([Spoils.new_sp(), s.sp])
	_unfuse(s)
	Waves.refill_plans(s)
	return s
