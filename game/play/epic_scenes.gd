class_name EpicScenes
## What happens around an epic card while it lands: waves, fronts of fire and snow, chains, roots, lightning. `x` is the landing
## (FieldEpics.land), `p` how far this scene is, from 0 to 1, `d` its line in LANDINGS.

const GROUND := 0.64  ## a circle on the ground is this much shorter from top to bottom
const WIDE := 6  ## pieces in which a wave is drawn across the road
const MOST := 14  ## enemies or cards that get a line of their own

var e: FieldEpics
var f: Field


func _init(epics: FieldEpics) -> void:
	e = epics
	f = epics.f


## What flies about, on the clock on the wall.
func throws(what: String, x: Dictionary, p: float, dt: float, d: Array) -> void:
	match what:
		"wave": _spray(x, p, dt)
		"front": _sparks(x, p, dt, d[3])
		"geyser":
			for i in Drops.many(520.0, dt): f.drops.drop(x.at + Drops.about(9, 4) - Vector2(0, 12),
				Vector2(randf_range(-55, 55), randf_range(-300, -130)), randf_range(0.5, 1.0), randf_range(1.2, 3.0), 380.0, 2.2, x.paint)
			for i in Drops.many(40.0, dt): f.drops.cloud(x.at + Drops.about(12, 6), Vector2(randf_range(-20, 20), -50), 0.8, 8.0, 22.0, x.paint)
		"gather": _gathers(x, dt, d[3])
		"thorns":
			for i in Drops.many(480.0, dt):
				var to := _road(randi(), randf_range(6, 98), randf_range(-1, 1))
				f.drops.drop(to - Vector2(20, 130), Vector2(60, 390), 0.33, randf_range(1.4, 2.6), 0.0, 4.0, Drops.EARTH)
			for i in Drops.many(60.0, dt): f.drops.cloud(_road(randi(), randf_range(6, 98), randf_range(-1, 1)), Vector2(0, -14), 0.5, 5.0, 12.0, Drops.EARTH)
		"march": for i in Drops.many(70.0, dt):
			f.drops.cloud(_road(randi(), p * 110.0 - randf_range(0, 40), randf_range(-1, 1)), Vector2(0, -12), 0.5, 5.0, 12.0)
		"shade": for t in _turrets(x): for i in Drops.many(26.0, dt): f.drops.drop(t + Drops.about(12, 5) - Vector2(0, randf_range(10, 34)),
				Vector2(randf_range(-14, 14), randf_range(-16, 14)), 0.8, randf_range(1.4, 2.4), 12.0, 1.4, Drops.EARTH)
		"pit": for i in Drops.many(160.0, dt):
			var way := Vector2.from_angle(randf() * TAU) * Vector2(1.0, GROUND)
			f.drops.drop(x.at + way * 46.0, -way * 90.0, 0.4, randf_range(1.0, 2.2), 0.0, 1.6, Drops.SNOW)
		"clouds": for i in Drops.many(500.0 * p, dt):
			f.drops.drop(Vector2(randf() * 290.0, randf_range(-20, 300)), Vector2(-60, 330), 0.22, randf_range(0.8, 1.4), 0.0, 6.0)


## What is drawn over the map.
func draws(what: String, x: Dictionary, p: float, d: Array) -> void:
	match what:
		"wave": _wave(x, p)
		"chains", "links", "roots": _reaches(what, x, p, _turrets(x) if d[3] == "turrets" else _traps(x))
		"tethers":
			for side in [Vector2(-62, 6), Vector2(62, 6), Vector2(-40, -30), Vector2(40, -30)]:
				_chain(x.at + side, x.at - Vector2(0, 60), minf(1.0, p * 2.5), 1.0 - p * p)
		"orbit": _orbit(x, p)
		"march": _march(p)
		"cracks": for m in _foes(): _bolt(f.air, x.at, m.at, x.seed + m.e.id, Color(x.hue, 1.0 - p * p), 2.2, minf(1.0, p * 3.0))
		"pit":
			var open := smoothstep(0.0, 0.3, p) * (1.0 - smoothstep(0.85, 1.0, p))
			f.oval(f.air, x.at, Vector2(44, 44 * GROUND) * open + Vector2(0.1, 0.1), Color(0.01, 0.02, 0.05, 0.9))
			f.glow(x.at + Vector2(0, 14.0 * p - 6.0), 26.0 * open, Color(1.0, 0.78, 0.4, 0.7 * (1.0 - p)))
		"clouds":
			for i in 22:
				var at := Vector2(fposmod(i * 97.0, 300.0) - 20.0, -50.0 + fposmod(i * 41.0, 90.0) + 60.0 * smoothstep(0.0, 0.5, p))
				f.glow(at, 46.0, Color(0.07, 0.11, 0.17, 0.85 * smoothstep(0.0, 0.25, p) * (1.0 - smoothstep(0.75, 1.0, p))))
		"rope": _harpoon(x, 1.0 - p * p * p)
		"dome": _dome(x, p)
		"shade": f.oval(f.air, x.at + Vector2(10, 4), Vector2(190, 190 * GROUND) * sqrt(p), Color(0.03, 0.1, 0.03, 0.4 * (1.0 - p)))


## Light in front of that.
func lights(what: String, x: Dictionary, p: float, d: Array) -> void:
	match what:
		"front": _front(x, p, d[3])
		"lightning":
			var tip: Vector2 = x.at - Vector2(0, FieldEpics.TALL * 1.3)
			var beat: float = x.seed + floorf(x.t * 20.0)
			_bolt(e.shine, Vector2(tip.x + 30.0, -30), tip, beat, Color(x.hue, 1.0 - p), 6.0)
			f.glow(tip, 40.0 * (1.0 - p) + 10.0, Color(1, 0.9, 0.7, 1.0 - p), e.shine)
			for m in _foes(): _bolt(e.shine, tip, m.at - Vector2(0, 8), beat + m.e.id, Color(x.hue, 1.0 - p), 3.0)
		"volley": for m in _foes():
			var to: Vector2 = m.at - Vector2(0, 8)
			var from: Vector2 = x.at - Vector2(0, 40)
			var head := from.lerp(to, minf(1.0, p * 2.2))
			_ray(from.lerp(to, maxf(0.0, p * 2.2 - 0.9)), head, 16.0, Color(x.hue, 1.0 * (1.0 - p)))
			f.glow(head, 14.0, Color(1, 1, 1, 1.0 - p), e.shine)
		"sunbeam":
			var from: Vector2 = x.at - Vector2(0, FieldEpics.TALL)
			var turn := lerpf(-PI * 1.05, PI * 0.5, smoothstep(0.0, 0.8, p))
			var bright := smoothstep(0.0, 0.1, p) * (1.0 - smoothstep(0.75, 1.0, p))
			for k in [[0.24, 0.35], [0.1, 0.55]]: _cone(from, turn, k[0], 420.0, Color(1.0, 0.72, 0.32, k[1] * bright))
			f.glow(from, 60.0, Color(1.0, 0.7, 0.3, 0.7 * bright), e.shine)
		"moonlight": _cone(Vector2(x.at.x, -60), PI * 0.5, 0.16, 90.0 + x.at.y, Color(0.6, 0.85, 1.0, 0.35 * sin(p * PI)), true)


# ---------------- places ----------------
## A place on one of the roads: how much of the way is left there, and how far to the side.
func _road(path: int, left: float, side: float) -> Vector2:
	return Road.of(f.s.realm).at(path % RealmMap.map_of(f.s.realm).paths.size(), left, side)


func _turrets(x: Dictionary) -> Array:
	return range(f.s.slots.size()).filter(func(i): return i != x.pad and f.s.slots[i] != null).map(f.pad_art)


func _traps(x: Dictionary) -> Array:
	var out := []
	for i in f.s.back.size():
		if i == x.pad or f.s.slots[i] != null or f.s.back[i] == null: continue
		if not Fx.is_monument(f.s, f.s.back[i].card.name): out.append(f.pad_art(i))
	return out


func _foes() -> Array:
	return f.foes.seen.values().slice(0, MOST)


# ---------------- water, fire and snow ----------------
## Water runs up the road from the wall: a bow of foam in front, and behind it a sheet that thins out to its sides and its end.
func _wave(x: Dictionary, p: float) -> void:
	var fade := 1.0 - smoothstep(0.85, 1.0, p)
	for path in RealmMap.map_of(f.s.realm).paths.size():
		var was := _across(path, p * 118.0, 0.0)
		for k in range(1, 15):
			var row := _across(path, p * 118.0, k * 2.4)
			if row and was:
				for j in WIDE:
					var c := func(k_: int, j_: int) -> Color:
						var side := 1.0 - pow(absf(j_ * 2.0 / WIDE - 1.0), 2.0)
						var ripple := 0.8 + 0.2 * sin(k_ * 1.9 + j_ * 2.3 + x.t * 16.0)
						return Color(x.hue.lerp(Color.WHITE, 0.75 * exp(-k_ * 0.7)), 0.8 * side * ripple * pow(1.0 - k_ / 14.0, 1.4) * fade)
					f.air.draw_primitive(PackedVector2Array([was[j], was[j + 1], row[j + 1], row[j]]),
						PackedColorArray([c.call(k - 1, j), c.call(k - 1, j + 1), c.call(k, j + 1), c.call(k, j)]), PackedVector2Array())
			if k == 1 and was:
				f.air.draw_polyline(was, Color(x.hue, 0.4 * fade), 6.0, true)
				f.air.draw_polyline(was, Color(1, 1, 1, 0.9 * fade), 1.8, true)
			was = row


## A bow across the road, so far behind the front of a wave; nothing when it isn't on the road.
func _across(path: int, head: float, behind: float) -> PackedVector2Array:
	var row := PackedVector2Array()
	if head - behind < 0.0 or head - behind > 104.0: return row
	for j in WIDE + 1:
		var side := j * 2.0 / WIDE - 1.0
		row.append(_road(path, maxf(0.0, head - behind - 3.5 * side * side), side * 2.1) - Vector2(0, 7.0 * exp(-behind * 0.4) * (1.0 - side * side)))
	return row


func _spray(x: Dictionary, p: float, dt: float) -> void:
	for i in Drops.many(420.0, dt):
		var at := _road(randi(), p * 118.0, randf_range(-1.8, 1.8))
		f.drops.drop(at - Vector2(0, 9), Vector2(randf_range(-40, 40), randf_range(-120, -40)),
			randf_range(0.3, 0.6), randf_range(0.9, 2.2), 300.0, 2.0, x.paint)


## Where the front of a wall of fire or snow is.
static func _line(p: float, way: String) -> float:
	return lerpf(-30.0, 400.0, p) if way == "down" else lerpf(345.0, -80.0, p)


## A wall of fire or snow as wide as the map. Behind it the ground glows for a while.
func _front(x: Dictionary, p: float, way: String) -> void:
	var y := _line(p, way)
	var back := -1.0 if way == "down" else 1.0
	var fade := 1.0 - smoothstep(0.85, 1.0, p)
	var hot: Color = x.hue
	for layer in [[120.0, 0.4, 1.0], [55.0, 0.5, 1.7], [22.0, 0.7, 2.6]]:
		var clear := Color(hot, 0.0)
		var c := Color(hot.lerp(Color.WHITE, (layer[2] - 1.0) * 0.3), layer[1] * fade)
		var tip := func(at_x: float) -> float:
			return y - back * (10.0 * absf(sin(at_x * 0.055 + x.t * 6.0 + layer[2])) + 8.0 * absf(sin(at_x * 0.031 * layer[2] - x.t * 9.0)))
		for i in 54:
			var a := i * 5.0 - 5.0
			var b := a + 5.0
			var end: float = y + back * layer[0]
			e.shine.draw_primitive(PackedVector2Array([Vector2(a, tip.call(a)), Vector2(b, tip.call(b)), Vector2(b, end), Vector2(a, end)]),
				PackedColorArray([c, c, clear, clear]), PackedVector2Array())


func _sparks(x: Dictionary, p: float, dt: float, way: String) -> void:
	var y := _line(p, way)
	var on := 1.0 if way == "down" else -1.0
	for i in Drops.many(620.0, dt): f.drops.drop(Vector2(randf() * 260.0, y + randf_range(-10, 10)),
		Vector2(randf_range(-30, 30), on * randf_range(40, 200) - 30.0), randf_range(0.3, 0.7), randf_range(1.2, 3.0), 60.0, 1.8, x.paint)
	for i in Drops.many(110.0, dt): f.drops.cloud(Vector2(randf() * 260.0, y - on * 14.0), Vector2(randf_range(-10, 10), on * 40.0), 0.6, 9.0, 24.0, x.paint)


## Embers of every Burn, souls of the dead or the timbers of taken-down turrets fly into the card.
func _gathers(x: Dictionary, dt: float, from: String) -> void:
	for i in Drops.many(260.0, dt):
		var at := _road(randi(), randf_range(2, 98), randf_range(-1, 1))
		match from:
			"foes": if f.foes.seen: at = f.foes.seen.values().pick_random().at
			"fell": if x.fell: at = x.fell.pick_random()
		at += Drops.about(8, 6) - Vector2(0, 10)
		var life := randf_range(0.3, 0.45)
		var up := randf_range(60, 160)  # it rises first, and comes down on the card
		f.drops.drop(at, (x.at - Vector2(0, 18) - at) / life - Vector2(0, up), life, randf_range(1.4, 3.4 if from == "fell" else 2.4), 2.0 * up / life, 1.6,
			Drops.SNOW if from == "road" else x.paint)


# ---------------- lines ----------------
## Lightning, or a crack in the ground: it has another shape for each `seed_`, and reaches as far as `part`.
func _bolt(c: CanvasItem, from: Vector2, to: Vector2, seed_: float, color: Color, wide: float, part := 1.0) -> void:
	var line := PackedVector2Array()
	var out := (to - from).orthogonal().normalized() * minf(from.distance_to(to) * 0.07, 8.0)
	var n := clampi(int(from.distance_to(to) / 9.0), 6, 26)
	for i in n + 1:
		var t := i / float(n)
		if t > part: break
		line.append(from.lerp(to, t) + out * (sin(seed_ * 12.9 + i * 78.2) + 1.3 * sin(seed_ * 3.7 + t * 7.0)) * sin(t * PI))
	if line.size() < 2: return
	c.draw_polyline(line, Color(color, color.a * 0.45), wide * 2.4, true)
	c.draw_polyline(line, color.lerp(Color(1, 1, 1, color.a), 0.6), wide * 0.6, true)


## A stripe of light, thin at its tail.
func _ray(from: Vector2, to: Vector2, wide: float, color: Color) -> void:
	var out := (to - from).orthogonal().normalized() * wide * 0.5
	var clear := Color(color, 0.0)
	for side in [1.0, -1.0]:
		e.shine.draw_primitive(PackedVector2Array([from, to, to + out * side]), PackedColorArray([clear, color, clear]), PackedVector2Array())


## A beam that gets wider and paler from `from` on; `falls` when it is pale where it begins instead.
func _cone(from: Vector2, turn: float, wide: float, far: float, color: Color, falls := false) -> void:
	var clear := Color(color, 0.0)
	var mid := from + Vector2.from_angle(turn) * far
	for side in [-wide, wide]:
		e.shine.draw_primitive(PackedVector2Array([from, mid, from + Vector2.from_angle(turn + side) * far]),
			PackedColorArray([clear if falls else color, color if falls else clear, clear]), PackedVector2Array())


func _chain(from: Vector2, to: Vector2, part: float, seen: float) -> void:
	var n := int(from.distance_to(to) * part / 6.0)
	var way := (to - from).normalized()
	for i in n:
		var at := from + way * (i + 0.5) * 6.0
		f.air.draw_set_transform(at, way.angle(), Vector2(1.0, 0.62 if i % 2 else 0.3))
		f.air.draw_arc(Vector2.ZERO, 3.6, 0, TAU, 10, Color(0.1, 0.09, 0.08, seen), 3.4)
		f.air.draw_arc(Vector2.ZERO, 3.6, 0, TAU, 10, Color(0.86, 0.72, 0.45, seen), 1.7)
	f.air.draw_set_transform(Vector2.ZERO)


## Chains, light or roots run from the card to each of these places, which light up when they get there.
func _reaches(what: String, x: Dictionary, p: float, places: Array) -> void:
	var seen := 1.0 - smoothstep(0.75, 1.0, p)
	for i in places.size():
		var to: Vector2 = places[i]
		var part := clampf(p * 3.2 - 0.12 * i, 0.0, 1.0)
		if part <= 0.0: continue
		match what:
			"chains": _chain(x.at, to, part, seen)
			"links":
				var head: Vector2 = x.at.lerp(to, part)
				f.air.draw_line(x.at, head, Color(x.hue, 0.35 * seen), 5.0)
				f.air.draw_line(x.at, head, Color(x.hue.lightened(0.5), 0.9 * seen), 1.6)
				f.glow(head, 14.0, Color(x.hue, seen))
			"roots": _root(x, to, part, seen, i)
		if part < 1.0: continue
		var since := clampf((p * 3.2 - 0.12 * i - 1.0) * 1.4, 0.0, 1.0)
		f.glow(to - Vector2(0, 12), 38.0, Color(x.hue, 0.9 * (1.0 - since)))
		f.oval(f.air, to, Vector2(14, 14 * GROUND) * (1.0 + 1.6 * since), Color(x.hue, 1.0 - since), 1.6)


func _root(x: Dictionary, to: Vector2, part: float, seen: float, i: int) -> void:
	var out: Vector2 = (to - x.at).orthogonal() * 0.09
	var line := PackedVector2Array()
	for k in 25:
		var t := k / 24.0
		if t > part: break
		line.append(x.at.lerp(to, t) + out * (sin(t * 9.0 + i * 2.0) + 0.5 * sin(t * 21.0 + i)) * sin(t * PI))
	if line.size() < 2: return
	for look in [[8.0, Color(0.08, 0.05, 0.03)], [5.6, Color(0.36, 0.25, 0.14)], [1.8, x.hue]]: f.air.draw_polyline(line, Color(look[1], seen), look[0], true)


## The harpoon flies from the wall into the toughest enemy, on a chain.
func _harpoon(x: Dictionary, seen: float) -> void:
	var from := FieldEpics.GATE - Vector2(0, 14)
	var on := clampf((x.t - 0.12) / (x.its.hit - 0.12), 0.0, 1.0)
	var tip: Vector2 = x.foe.at - Vector2(0, 8) if x.hit and x.foe.has("at") else from.lerp(x.to, on * on)
	var way := (tip - from).normalized()
	if way == Vector2.ZERO: return
	_chain(from, tip - way * 44.0, 1.0, seen)
	f.air.draw_set_transform(tip, way.angle(), Vector2.ONE)
	for look in [[2.0, Color(0.03, 0.08, 0.12, seen)], [0.0, Color(x.hue.lightened(0.45), seen)]]:
		var g: float = look[0]
		f.air.draw_line(Vector2(-46 - g, 0), Vector2(-8, 0), look[1], 3.4 + 2.0 * g)
		f.air.draw_colored_polygon(PackedVector2Array([Vector2(5 + g, 0), Vector2(-20 - g, 11 + g), Vector2(-11, 0), Vector2(-20 - g, -11 - g)]), look[1])
	f.air.draw_set_transform(Vector2.ZERO)
	if not x.hit: f.glow(tip, 30.0, Color(x.hue, 0.8 * seen))


# ---------------- the rest ----------------
## A small card, seen as light.
func _ghost(name: String, at: Vector2, wide: float, seen: float) -> void:
	var box := Rect2(at - Vector2(wide, wide * 0.9) * 0.5, Vector2(wide, wide * 0.9))
	f.glow(at, wide, Color(Look.GOLD, 0.5 * seen))
	f.air.draw_rect(box.grow(1.0), Color(Look.GOLD, seen))
	f.air.draw_texture_rect(Art.card(name), box, false, Color(1, 1, 1, seen))


## The equips that a Crown Gear brings its turret come in from around it.
func _orbit(x: Dictionary, p: float) -> void:
	var on = f.s.slots[x.pad]
	var names: Array = J.once(on.equips.map(func(q): return q.name)) if on else [x.name]
	for i in mini(names.size(), MOST):
		var a: float = TAU * i / names.size() + p * 5.0
		var at: Vector2 = x.at - Vector2(0, 22) + Vector2.from_angle(a) * Vector2(1.0, GROUND) * lerpf(110.0, 12.0, p * p)
		_ghost(names[i], at, 20.0, minf(1.0, p * 5.0) * (1.0 - smoothstep(0.85, 1.0, p)))


## Every card you have played rises from the wall and charges up the road.
func _march(p: float) -> void:
	var names: Array = f.s.led.keys().filter(func(k): return k.begins_with("pc:")).map(func(k): return k.substr(3))
	names = names.filter(func(n): return Cards.CARD.has(n))
	names = names.slice(-MOST)
	for i in names.size():
		var left := p * 150.0 - 4.5 * i
		if left <= 0.0 or left >= 100.0: continue
		var at := _road(i, left, 0.7 * (-1.0 if i % 2 else 1.0)) - Vector2(0, 12.0 + 4.0 * absf(sin(p * 30.0 + i)))
		_ghost(names[i], at, 21.0, minf(1.0, left / 8.0) * minf(1.0, (100.0 - left) / 12.0))


## A Shield closes over every turret.
func _dome(x: Dictionary, p: float) -> void:
	for at in _turrets(x): _shell(x, at + Vector2(0, 8), p)


func _shell(x: Dictionary, at: Vector2, p: float) -> void:
	var r := Vector2(30, 36) * (0.6 + 0.4 * sqrt(minf(1.0, p * 2.0)))
	var seen := smoothstep(0.0, 0.2, p) * (1.0 - smoothstep(0.6, 1.0, p))
	for i in 24:
		var a := PI + PI * i / 24.0
		var b := a + PI / 24.0
		var rim := Color(x.hue, seen * (0.75 + 0.25 * sin(i * 0.9 - p * 14.0)))
		f.air.draw_primitive(PackedVector2Array([at + Vector2.from_angle(a) * r, at + Vector2.from_angle(b) * r, at + Vector2.from_angle(b) * r * 0.72,
			at + Vector2.from_angle(a) * r * 0.72]), PackedColorArray([rim, rim, Color(rim, 0.05), Color(rim, 0.05)]), PackedVector2Array())
