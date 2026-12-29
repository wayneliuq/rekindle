class_name FieldShots
extends FieldPart
## Everything on its way to an enemy: shots, spells coming down, a hero's swing. The rules settle a blow at once; here it takes its
## time, carries what came of it, and lets that happen when it gets there.

var list: Array[Dictionary] = []


func start() -> void:
	list.clear()


func tick(dt: float, real: float) -> void:
	for x in list.duplicate(): _fly(x, real if x.get("real") else dt)
	list = list.filter(func(x): return x.t < x.life or x.has("cargo") and not x.get("landed"))


## The blow on its way that this came of. A shot that goes on to more enemies gets one more stop, or a twin, for each.
func carrier(ev: Dictionary) -> Dictionary:
	if not ev.get("by"): return {}
	var id: float = ev.get("id", -1.0)
	var lead := {}
	for x in list:
		if x.get("landed"): continue
		if x.get("n") == ev.by:
			if x.id == id: return x
			if not x.get("twin"): lead = x
		elif x.has("cargo") and x.cargo.any(func(c): return c.get("n") == ev.by): return x  # that blow starts when this one lands
	if lead.is_empty() or id < 0.0 or ev.e == "shard" or not f.foes.seen.has(id): return lead
	match lead.get("way", "one"):
		"line":
			for stop in lead.stops: if stop.id == id: return stop
			lead.stops.append({ "id": id, "cargo": [] })
			return lead.stops[-1]
		"many":
			var to: Vector2 = f.foes.seen[id].at - Vector2(0, 8)
			var twin: Dictionary = lead.duplicate()
			twin.merge({ "id": id, "to": to, "t": 0.0, "cargo": [], "stops": [], "twin": true, "life": flight_time(lead.from, to, lead.pace) }, true)
			list.append(twin)
			return twin
	return lead


## Is this blow still on its way to this enemy?
static func bound(x: Dictionary, id: float) -> bool:
	if not x.has("cargo") or x.get("landed"): return false
	return x.id == id or x.get("ids", []).has(id) or x.cargo.any(func(c): return c.get("id") == id) or x.stops.any(func(stop): return stop.id == id)


## A blow with nothing that flies: a spell coming down, a Trap springing, a hero's swing. An epic card lands on the clock on the wall
## (`real`), also while the battle holds.
func strike(ev: Dictionary, life: float, real := false) -> void:
	if ev.has("n"): list.append({ "kind": "blow", "n": ev.n, "id": ev.get("id", -1.0), "ids": ev.get("ids", []), "cargo": [], "stops": [],
		"from": Vector2.ZERO, "to": Vector2.ZERO, "t": 0.0, "life": life, "big": false, "lob": false, "real": real })


## Blows that wait on the clock on the wall land so much sooner.
func hurry(secs: float) -> void:
	for x in list: if x.get("real"): x.t += secs


static func flight_time(from: Vector2, to: Vector2, pace: float) -> float:
	return clampf(from.distance_to(to) / pace, Arms.FLIGHT.x, Arms.FLIGHT.y)


## Every shot carries what it does, and may have more enemies to go to.
func launch(ev: Dictionary, x: Dictionary) -> void:
	list.append(J.mix([{ "n": ev.get("n", -1.0), "id": ev.get("id", -1.0), "way": ev.get("way", "one"), "cargo": [], "stops": [], "t": 0.0,
		"big": J.t(ev.get("big")), "lob": false, "r": Vector2.ZERO }, x]))


## The blow with this number is there: what it did is seen now, but for what waits for a blow that starts here.
func _deliver(cargo: Array, n: float) -> void:
	for ev in cargo:
		var m = f.foes.seen.get(ev.get("id"))
		if ev.e == "hit" and m: m.owed -= ev.get("all", ev.dmg)
		if ev.by == n: ev.erase("by")
		f.eat(ev)


## A turret, the hero or the clockwork shoots. `flight` is how long a lob takes; 0 is a straight shot.
func shoot(ev: Dictionary, flight: float) -> void:
	var lob := flight > 0.0
	# a lob comes down on the ground where the rules say; a straight shot follows the enemy it is for, at the height of its chest
	var to := _landing(ev) if lob else f.foes.spot_of(ev) - Vector2(0, 8)
	if ev.slot == -2.0: return f.hero.clock_fires(ev, to)
	if ev.slot < 0.0: return _throw(ev, to)
	var t = J.at(s.slots, ev.slot)
	if t == null: return
	var name := Art.art_name(t.card.name)
	var from: Vector2 = f.pads.fire(int(ev.slot), name, to)
	var kind := Arms.kind(name, lob)
	var own: Dictionary = Arms.SHOT[kind]
	var pace: float = Arms.pace(name, kind)
	var strong: bool = lob or J.t(ev.get("big"))
	Sound.play(own.get("sound", kind))
	if kind in ["ring", "blade"]:  # all around the turret
		var at := f.pad_art(ev.slot)
		var r := f.reach(Reach.reach_t(s, t))
		launch(ev, { "kind": kind, "from": at, "to": to, "life": r.x / pace, "pace": pace, "way": "around", "r": r })
		f.effects.marks.append({ "kind": "ring", "grows": true, "at": at, "r": r, "t": 0.0, "life": r.x / pace, "c": own.get("hue", Look.PAPER) })
	else:
		var shot := { "kind": kind, "from": from, "to": to, "life": flight_time(from, to, pace), "pace": pace, "lob": lob }
		if lob: shot.merge({ "life": maxf(0.05, ev.get("at", s.t + flight) - s.t), "r": f.reach(ev.r) }, true)
		if ev.has("at"): shot.at = ev.at
		launch(ev, shot)
		f.effects.flash(from, 9.0 if strong else 5.5, 0.18, own.get("hue", Look.PAPER))
	f.pads.recoil(t, (from - to).normalized() * Vector2(1.0, sin(Field.TILT)) * (4.0 if strong else 2.4))
	if kind == "water":
		var turn := (to - from).angle()
		for i in 7: f.drops.drop(from, Vector2.from_angle(turn + randf_range(-0.4, 0.4)) * randf_range(50, 170), randf_range(0.15, 0.32), randf_range(0.7, 1.5),
			200.0, 2.3)


## The hero throws something.
func _throw(ev: Dictionary, to: Vector2) -> void:
	f.hero.hits(ev.get("id", -1.0))
	var hand := f.hero.place() - Vector2(0, 16)
	var sheet = FieldHero.figure(s.heroId).get("turn", {}).get("h")
	if sheet and sheet.get("muzzle") and f.hero.state.at != Vector2.INF:
		hand = f.hero.state.at + Field.muzzle(sheet, Field.toward(to - f.hero.state.at))
	var what: String = "card" if ev.get("card") else "flask" if ev.get("flask") else Arms.THROWS.get(s.heroId, "slag")
	var pace: float = Arms.SHOT[what].pace
	launch(ev, { "kind": what, "what": ev.get("card", ev.get("flask", "")), "from": hand, "to": to,
		"life": flight_time(hand, to, pace), "pace": pace, "arc": 14.0 })


## Where a lob comes down: in the lane of the enemy it was meant for, as far along the road as the rules say.
func _landing(ev: Dictionary) -> Vector2:
	return f.by_wall(Road.of(s.realm).at(int(ev.path), ev.left, FieldFoes.lane(ev.side)))


## The number of the newest blow on its way to this enemy, or 0.
func coming(id: float) -> float:
	for i in range(list.size() - 1, -1, -1): if bound(list[i], id): return list[i].n
	return 0.0


func lands_later(n: float, id: float) -> bool:
	return n != 0.0 and list.any(func(x): return x.get("n") == n and bound(x, id))


func _fly(x: Dictionary, dt: float) -> void:
	x.t += dt
	if x.has("at"): x.t = maxf(x.life, x.t) if s.t >= x.at else minf(x.t, x.life - 0.001)  # a lob is there when the rules say so
	if x.kind == "blow":
		if x.t >= x.life: _land(x)
		return
	if x.get("way") == "around": return _spread(x)
	var m = f.foes.seen.get(x.id)
	if m: x.to = m.at - Vector2(0, m.get("tall", 20.0) * 0.45)
	x.p = _path(x, minf(1.0, x.t / x.life))
	if x.kind == "water" and dt > 0.0 and not x.get("twin"):
		var dir: Vector2 = (_path(x, minf(1.0, x.t / x.life + 0.05)) - x.p).normalized()
		for i in Drops.many(420.0 if x.get("big") else 240.0, dt): f.drops.drop(x.p + Drops.about(1.6, 1.6), dir * randf_range(30, 90),
			randf_range(0.1, 0.26), randf_range(1.0, 2.4 if x.get("big") else 1.8), 60.0, 2.6)
	if x.kind in ["ember", "slag"] and dt > 0.0:
		for i in Drops.many(120.0, dt): f.drops.drop(x.p + Drops.about(1, 1), Vector2(randf_range(-10, 10), randf_range(-18, 4)),
			randf_range(0.15, 0.35), randf_range(0.8, 1.7), 0.0, 1.0, Drops.FIRE)
	if x.t < x.life: return
	_shows_hit(x)
	if x.has("cargo"): _land(x)


## The shot is there: it does what it does, and goes on if there is more in its way.
func _land(x: Dictionary) -> void:
	var cargo: Array = x.cargo
	for ev in cargo:  # which way the blow throws them
		var hit = f.foes.seen.get(ev.get("id"))
		if hit and x.kind != "blow": hit.blow = (x.to - x.from).normalized()
	if x.stops:
		var stop: Dictionary = x.stops.pop_front()
		var m = f.foes.seen.get(stop.id)
		var to: Vector2 = m.at - Vector2(0, m.get("tall", 20.0) * 0.45) if m else x.to
		x.merge({ "id": stop.id, "cargo": stop.cargo, "from": x.to, "to": to, "t": 0.0, "life": maxf(0.02, x.to.distance_to(to) / x.pace), "arc": 0.0 }, true)
	else: x.landed = true
	_deliver(cargo, x.n)


## A ring or a blade runs outwards, and hits each enemy when it gets to them.
func _spread(x: Dictionary) -> void:
	var now := []
	var later := []
	for ev in x.cargo:
		var m = f.foes.seen.get(ev.get("id"))
		(now if x.t >= x.life or m and ((m.at - x.from) / x.r).length() <= x.t / x.life else later).append(ev)
	x.cargo = later
	if x.t >= x.life: x.landed = true
	x.id = -1.0  # it is on its way to those in its cargo only
	_deliver(now, x.n)


## What a shot looks like where it hits.
func _shows_hit(x: Dictionary) -> void:
	var hit := Art.prop(Arms.SHOT[x.kind].get("hit", ""))
	if x.lob: return _splash(x, hit)
	if x.kind == "falcon":
		f.effects.marks.append({ "kind": "falcon", "at": x.to, "t": 0.0, "life": f.hero.flight(x.to) * 1.5 })
		for i in 6: f.drops.cloud(x.to, Vector2(randf_range(-22, 22), randf_range(-30, 6)), randf_range(0.3, 0.6), randf_range(1.2, 2.4), 8.0)
	if x.kind == "flask": _shatter(x)
	if hit: f.effects.marks.append({ "kind": "spell", "piece": hit, "at": x.to + Vector2(0, 6), "t": 0.0, "life": hit.frames / 24.0, "low": true,
		"k": 1.4 if x.get("big") else 1.0 })
	match x.kind:
		"ember", "thorn", "acorn":
			if not x.big: return
			for i in 18:
				var a := randf() * TAU
				f.drops.drop(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(8, 45), sin(a) * 16 - randf_range(15, 70)), randf_range(0.2, 0.45),
					randf_range(0.7, 1.6), 200.0, 1.8, Arms.SHOT[x.kind].paint)
		"water":
			for i in (22 if x.big else 8):
				var a := randf() * TAU
				f.drops.drop(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(10, 60), sin(a) * 20 - randf_range(25, 100)), randf_range(0.25, 0.5),
					randf_range(0.6, 1.5), 330.0, 2.0)
		"stone", "slag", "bomb":
			for i in 12:
				var a := randf() * TAU
				f.drops.cloud(x.to + Vector2(0, 6), Vector2(cos(a) * 26, sin(a) * 12 - 14), randf_range(0.3, 0.6), randf_range(3, 7), 12.0)


## Linnet's flask breaks.
func _shatter(x: Dictionary) -> void:
	f.effects.ring(x.to + Vector2(0, 6), f.reach(Landless.FLASK), 0.5, Arms.FLASK[x.what])
	var paint: int = { "burn": Drops.FIRE, "thorns": Drops.EARTH }.get(x.what, Drops.WATER)
	for i in 22:
		var a := randf() * TAU
		f.drops.drop(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(10, 55), sin(a) * 18 - randf_range(20, 80)), randf_range(0.25, 0.5),
			randf_range(0.7, 1.7), 260.0, 1.9, paint)


## A lob comes down: everything it shows fills the circle in which it hits, no more and no less.
func _splash(x: Dictionary, hit: Dictionary) -> void:
	Sound.play("crash")
	var r: Vector2 = x.r
	var own: Dictionary = Arms.SHOT[x.kind]
	var paint: int = own.get("paint", Drops.WATER)
	f.effects.ring(x.to, r, 0.4, own.get("splash", Look.PAPER))
	if hit: f.effects.marks.append({ "kind": "spell", "piece": hit, "at": x.to, "t": 0.0, "life": hit.frames / 24.0, "low": true, "k": r.x * 1.3 / hit.wide })
	var solid: bool = x.kind in ["stone", "slag", "bomb"]
	for i in int(r.x * (0.7 if solid else 1.1)):
		var a := randf() * TAU
		var out := Vector2(cos(a), sin(a)) * sqrt(randf())
		if solid: f.drops.cloud(x.to + out * r * 0.8, out * r * 0.5 - Vector2(0, 12), randf_range(0.3, 0.6), randf_range(3, 7), 12.0, paint)
		else: f.drops.drop(x.to + out * r * 0.35, out * r * 2.2 - Vector2(0, randf_range(30, 95)),
			randf_range(0.28, 0.45), randf_range(0.7, 1.7), 330.0, 2.0, paint)


func _path(x: Dictionary, t: float) -> Vector2:
	var p: Vector2 = x.from.lerp(x.to, t)
	if x.get("arc"): p.y -= sin(t * PI) * x.arc
	if x.get("lob"): p.y -= sin(t * PI) * (22.0 + x.from.distance_to(x.to) * 0.28)
	return p


# ---------------- drawing ----------------
func draw() -> void:
	for x in list:
		if not x.has("p") or x.kind == "blow" or x.get("way") == "around": continue
		var part: float = x.t / x.life
		var dir: Vector2 = (_path(x, minf(1.0, part + 0.04)) - _path(x, part)).normalized()
		if x.kind in ["card", "flask", "falcon"]:
			_draw_thrown(x, dir)
			continue
		var own: Dictionary = Arms.SHOT[x.kind]
		var big := Arms.size(x)
		var hue: Color = own.get("hue", Look.PAPER)
		if x.lob: f.oval(f.air, x.from.lerp(x.to, minf(1.0, part)), Vector2(6, 3.6) * big, Color(0, 0, 0, 0.28))  # its shadow runs along the ground
		else: f.air.draw_line(_path(x, maxf(0.0, part - 0.22)), x.p, Color(hue, 0.45), 1.3 * big)
		f.glow(x.p, 8.0 * big, Color(hue, 0.5 if own.has("hue") else 0.22))
		var spin := int(f.now * 26.0) if x.kind == "pick" else 0  # a thrown pick turns over and over
		var turn := posmod(spin + roundi(atan2(-dir.y / sin(Field.TILT), dir.x) / PI * 8.0), 16)
		Art.draw_on(f.air, Art.prop(own.art), turn, x.p, big, Color(0.78, 1.12, 1.2) if x.kind == "water" else Color.WHITE)


## What a hero throws that is no shot of a turret: a discarded card, a flask, the falcon.
func _draw_thrown(x: Dictionary, dir: Vector2) -> void:
	match x.kind:
		"falcon": f.hero.draw_falcon(x.p, dir)
		"flask":
			var c: Color = Arms.FLASK[x.what]
			f.glow(x.p, 13.0, Color(c, 0.55))
			f.air.draw_circle(x.p, 3.6, c.darkened(0.25))
			f.air.draw_circle(x.p + Vector2(-1.1, -1.2), 1.3, Color(1, 1, 1, 0.75))
			f.air.draw_line(x.p, x.p + Vector2.from_angle(x.t * 16.0) * 6.4, c.lightened(0.45), 2.0)
		"card":
			f.glow(x.p, 12.0, Color(Look.GOLD, 0.45))
			f.air.draw_set_transform(x.p, x.t * 15.0, Vector2.ONE * (1.3 if x.big else 1.0))
			f.air.draw_rect(Rect2(-4.6, -6.4, 9.2, 12.8), Look.GOLD)
			f.air.draw_texture_rect(Art.card(x.what), Rect2(-3.8, -5.6, 7.6, 11.2), false)
			f.air.draw_set_transform(Vector2.ZERO)
