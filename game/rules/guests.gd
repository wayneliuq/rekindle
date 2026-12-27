class_name Guests
## What works on the map without a pad of its own: the Essence of a fused card whose Base is something else. A turret or a Trap works
## beside the Trap, or the wearer of the equip, that brought it, for as long as that one stands; one that a spell brought stands on the
## road for one wave. Nobody can attack them.
##
## `s.guests` has them: { by (uid of the card that brought it), name, pad (-1 on the road), x, y, until (its last wave, or -1), turret or trap }.
## The rules find guest k at pad Lane.GUEST + k.


## Who should be here now: those of the working Traps and of the equips that are worn.
static func _hosts(s: Dictionary) -> Array:
	var out := []
	var brings := func(c: Dictionary, on: Dictionary, pad: int) -> void:
		var name = Fx.of(s, c.name).get("guest")
		if name: out.append({ "by": c.uid, "name": name, "pad": float(pad), "card": c, "lvl": on.lvl, "grow": on.get("grow", 0.0) if on.get("grows") else 0.0 })
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and t.get("sowAt") == null: for q in t.equips: brings.call(q, t, i)
		var f = s.back[i]
		if f == null or not Fx.trap_on(f): continue
		brings.call(f.card, f, i)
		for q in f.get("gear", []): brings.call(q, f, i)
	return out


## Once a tick: guests come and go with what brings them, and take over its level and its growth.
static func tick(s: Dictionary) -> void:
	var hosts := _hosts(s)
	for g in s.guests.duplicate():
		var stays: bool = g.until >= s.wave if g.until >= 0.0 else hosts.any(func(h): return h.by == g.by and h.name == g.name)
		if not stays: _leave(s, g)
	for h in hosts:
		var g = J.find(s.guests, func(x): return x.by == h.by and x.name == h.name)
		if g == null: g = _come(s, h.card, h.name, h.pad, Lane.pad_at(s, h.pad), -1.0, h.lvl)
		g.pad = h.pad
		g.merge(Lane.pad_at(s, h.pad), true)
		var it: Dictionary = who(g)
		var walls := Board.worths(s, [g.get("trap")])
		it.lvl = maxf(it.lvl, h.lvl)
		it.grow = maxf(it.get("grow", 0.0), h.grow)
		Board.rewall(s, walls)
	for t in s.slots: if t != null and t.equips.any(_over.bind(s)): Board.take_off(s, t, t.equips.filter(_over.bind(s)))


static func _over(q: Dictionary, s: Dictionary) -> bool:
	return q.has("until") and q.until < s.wave


## The turret or Trap that a guest is.
static func who(g: Dictionary) -> Dictionary:
	return g.turret if g.get("turret") != null else g.trap


static func _come(s: Dictionary, c: Dictionary, name: String, pad: float, at: Dictionary, until: float, lvl: float) -> Dictionary:
	var half := Board.half_of(s, c, name)
	var g := { "by": c.uid, "name": name, "pad": pad, "x": at.x, "y": at.y, "until": until }
	s.guests.append(g)
	if Fx.of(s, name).k == "turret":
		g.turret = Board.mk_tower(s, half, 0.0)
		g.turret.erase("toy")  # you did not play this one
		g.turret.lvl = lvl + Frost.delved(s, Fx.of(s, name)).get("lvl", 0.0)
	else:
		g.trap = Board.new_fort(s, half)
		g.trap.lvl = lvl
		Board.activate(s, g.trap, Lane.GUEST + s.guests.size() - 1, "armed")
	return g


static func _leave(s: Dictionary, g: Dictionary) -> void:
	s.guests.erase(g)
	if g.get("trap") == null: return
	Board.unwall(s, g.trap)
	Mana.forts_changed(s)


## A spell brings its Essence for this wave: a turret or a Trap to where it landed, an equip to your strongest turret.
static func invite(s: Dictionary, c: Dictionary, name: String, at: Dictionary) -> void:
	var until := Lane.own_wave(s)
	if Fx.of(s, name).k != "equip":
		_come(s, c, name, -1.0, at, until, 1.0)
		return
	var pad := strongest(s)
	if pad < 0: return
	var q := J.mix([Board.half_of(s, c, name), { "built": false, "until": until }])
	Board.attach(s, s.slots[pad], q, 0.0)
	Board.on_worn(s, s.slots[pad], q)


## The pad of the turret that deals most damage, or -1.
static func strongest(s: Dictionary) -> int:
	var best := -1
	var most := -1.0
	for i in s.slots.size():
		if s.slots[i] == null or s.slots[i].get("sowAt") != null: continue
		var d := Turrets.tower_dps(s, i)
		if d > most:
			most = d
			best = i
	return best


## A new wave: guest turrets grow and draw as those on pads do.
static func wave(s: Dictionary) -> void:
	for g in s.guests:
		var t = g.get("turret")
		if t == null: continue
		var fx := Fx.of(s, t.card.name)
		if Fx.grows_t(s, t): Board.grow_tower(s, t, 1.0)
		var age: float = s.wave - t.builtW
		if fx.get("drawEvery") and age > 0.0 and fmod(age, fx.drawEvery) == 0.0: Piles.draw_one(s)
