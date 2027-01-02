class_name SiegeSave
## A siege as text, and back.


## A siege as plain JSON, to resume after a reload (the generator's position included; effects to draw are dropped). It is all in one
## field: TestFlight build 40, where a siege may move to, sees none in it and starts a new one instead of a broken one.
static func write(s: Dictionary) -> String:
	var o: Dictionary = J.mix([s, { "r": { "seed": s.r.start, "state": s.r.state() }, "fx": [] }])
	for k in ["ahead", "gave"]: if s[k] == null: o.erase(k)
	return J.json({ "siege": o })


## The same data with every card in it changed by `with`: cards, and what a card left on the road, have a name.
static func _named(v: Variant, with: Callable) -> Variant:
	if v is Array: return v.map(func(x): return _named(x, with)) if v.any(func(x): return x is Array or x is Dictionary) else v
	if not v is Dictionary: return v
	var out := {}
	for k in v: out[k] = _named(v[k], with) if v[k] is Array or v[k] is Dictionary else v[k]
	if out.get("name") is String: with.call(out)
	return out


## Cards that build 40 doesn't know were saved under another name, with their own in "whole".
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
	var two: Array = Array(c.name.left(c.name.find(BY)).split(" + ")).map(Moved.now)
	var total := 0.0
	for n in two: total += J.num(Cards.ranked_cost(n, Fx.rank_in(s, n))) if not Fx.costs_x(n) else 0.0
	var el = J.find(two.map(Cards.element_of), func(x): return x != "Neutral")
	for k in ["pdisc", "fpow", "deep", "lv0", "grow0", "grows0", "ripen", "sprout", "vanish"]: c.erase(k)
	c.name = Fusion.result(el if el != null else Fusion.home(s), total)
	if Fusion.level(total) > 1.0: c.start = Fusion.level(total)


static func read(json: String):
	var o = J.parse(json)
	if o is Dictionary and o.get("siege") is Dictionary: o = o.siege
	if not (o is Dictionary and o.has_all(["over", "wave", "r", "slots", "back"])): return null
	if o.over or not o.wave is float or o.r == null or not o.slots is Array or not o.back is Array or o.slots.size() != o.back.size(): return null
	if o.slots.any(func(t): return t != null and not t.hp is float): return null
	o = Moved.names(_named(o, _name_now))
	# what sieges got after this one was saved starts as in a new siege
	var fresh := Siege.new_siege({ "seed": 1.0, "level": o.get("level", 1.0), "hero": false, "deck": [] })
	fresh.manaBase = o.get("manaMax", fresh.manaBase)
	if not o.has("begun"): _from_waves(o)
	for k in fresh: if not o.has(k): o[k] = fresh[k]
	var s: Dictionary = J.mix([o, { "r": Rng.new(o.r.seed, o.r.state), "fx": [] }])
	if s.affEl == "Frost": s.affEl = "Water"  # an element of its own in some saves
	s.eff = Effects.fill_eff(s.eff)
	s.sp = J.mix([Spoils.new_sp(), s.sp])
	if not s.fort.has("wear"): _to_lives(s)
	s.fort = J.mix([fresh.fort, s.fort])
	for k in ["shield", "blast"]: s.fort.erase(k)  # the castle had a Shield once
	_unfuse(s)
	Moved.settle(s)
	Deals.settle(s)
	RealmMap.use(s.realm, s.road)
	Waves.refill_plans(s)
	return s


## The fortress of an older save had health that grew with the level: it keeps the same share of its lives.
static func _to_lives(s: Dictionary) -> void:
	var part: float = clampf(s.fort.hp / maxf(1.0, s.fort.max), 0.0, 1.0)
	for f in s.back: if f != null: f.erase("wall")
	var most: float = Num.N.lives + s.eff.lives + Board.walls(s)
	s.fort = { "hp": maxf(1.0, ceilf(part * most)), "max": most, "wear": 0.0, "mend": 0.0 }


## A siege from when enemies came in waves that the player called: the waves are its Danger and its rounds, all that lasted waves lasts
## rounds now, and its pads are at the places closest to where they were.
static func _from_waves(o: Dictionary) -> void:
	var w: float = o.wave
	var realm: float = o.get("realm", 0.0)
	var old: Array = RealmMap.map_of(realm).old
	var ids: Array = J.nn(o.get("padIds"), range(o.slots.size()))
	var pads := []
	for id in ids:
		var was: Dictionary = old[mini(int(id), old.size() - 1)]
		pads.append(RealmMap.closest(realm, was, was.on, pads))
	o.padIds = pads
	o.ground = pads.map(func(_id): return "plain")
	o.pads = Pads.fresh(realm)
	o.pads.free = J.nn(o.get("padPicks"), 0.0)
	o.begun = w > 0.0
	o.danger = w
	o.bossAt = maxf(1.0, ceilf((w + 1.0) / 10.0)) * 10.0
	o.roundAt = o.t
	o.band = w
	o.bandAt = o.t + Num.N.bandS
	o.plans = []
	o.room = 0.0
	for e in o.get("enemies", []) + o.get("queue", []): e.band = e.wave
	for k in ["lasting", "fires"]:
		for x in J.arr(o.get(k)): x.until = J.nn(x.get("until", x.get("w")), w) + 1.0
	for x in J.arr(o.get("patches")): x.until = w + J.nn(x.get("left"), 1.0)
	o.walk = J.arr(o.get("walk")).filter(func(x): return x.get("until"))
	for c in o.get("hand", []): if c.get("cheapTo") != null: c.cheapTo += 1.0
	for f in o.back: if f != null: f.left = Imbue.FOREVER
	var h = o.get("hero")
	if h != null and h.get("out", 0.0) > 0.0: h.backAt = w + h.out
	for k in ["wg", "road", "padPicks"]: o.erase(k)
