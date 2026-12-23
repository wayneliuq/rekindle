class_name Field
extends Control
## The battlefield: draws the siege and turns touches into places on the map. It never changes the siege itself.
## The world is drawn in art units (the map is 260 x 353 of them); text and bars are drawn on top in screen pixels, so they stay sharp.

const MAP := Vector2(260, 353)
const SHOWN := 353.7  ## how much of its height must be above the dock
const TILT := deg_to_rad(50.0)  ## the camera looks down at this angle
const FPS := 24.0
const GOLD := Color("f1c56c")
const AIM := Color("8fe0ff")
## Where shots leave a turret, from its foot. Turrets that are not listed fire from a bit above their middle.
const MUZZLE := { "Spray Tower": Vector2(-19, -33), "Water Cannon": Vector2(-12, -26), "Archer Loft": Vector2(-8, -30), "Trebuchet": Vector2(0, -52), "The Great Fountain": Vector2(0, -36), "Reef Turret": Vector2(0, -34) }
const LAUNCH := { "Spray Tower": "water", "Water Cannon": "water", "The Great Fountain": "water", "Reef Turret": "water", "Lock Keeper": "water", "Tide Bell": "ring" }
const MONUMENT := 0.72  ## stand-in monuments are drawn smaller than their pixel art

var s: Dictionary
var left := 0.0
var top := 0.0  ## where the map starts, in screen pixels
var k := 1.0  ## screen pixels per art unit
var aim: Dictionary = {}  ## the card being dragged: name, pad, site, at (screen pixels)
var picked := -1  ## a tapped pad shows its reach
var focus: Array = []  ## pads a Fuse card can take
var running := true

var _seen := {}  ## enemy id -> where it is drawn, its heading, its flash and the damage number collecting on it
var _towers := {}  ## turret uid -> when it last fired
var _shots: Array[Dictionary] = []
var _marks: Array[Dictionary] = []  ## rings, words and puffs that fade
var _nums := {}  ## pad -> the turret's damage number
var _nums_at := -9.0
var _now := 0.0
var _hero := { "at": Vector2.ZERO, "hit": -9.0, "walk": 0.0 }
var _shake := 0.0

var _world := Node2D.new()
var _ground := Sprite2D.new()
var _floor := Node2D.new()
var _units := Node2D.new()
var _air := Node2D.new()
var _drops := Drops.new()
var _over := Control.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	_ground.centered = false
	_ground.texture = Art.tex("map.webp")
	_ground.scale = MAP / _ground.texture.get_size()
	_ground.material = ShaderMaterial.new()
	_ground.material.shader = load("res://battle/sea.gdshader")
	_ground.material.set_shader_parameter("mask", Art.tex("mask.webp"))
	for n in [_ground, _floor, _units, _air, _drops]: _world.add_child(n)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_over)
	_floor.draw.connect(_draw_floor)
	_units.draw.connect(_draw_units)
	_air.draw.connect(_draw_air)
	_over.draw.connect(_draw_over)


## Fits the map between `head` (the least room above it) and `foot`. It fills the width, unless the screen is too short for that.
func place(head: float, foot: float, room: float) -> void:
	var wide := get_parent_control().size.x
	k = minf(wide / MAP.x, (foot - head) / SHOWN)
	left = (wide - MAP.x * k) * 0.5
	top = minf(room, foot - SHOWN * k)


func start(siege: Dictionary) -> void:
	s = siege
	_seen.clear()
	_towers.clear()
	_shots.clear()
	_marks.clear()
	_nums_at = -9.0


# ---------------- places ----------------
static func art(p: Dictionary) -> Vector2:
	return Vector2(260.0 * (0.045 + p.x * 0.91), 10.6667 + 368.6667 * (1.0 - p.y / 100.0))


func px(at: Vector2) -> Vector2:
	return at * k + Vector2(left, top)


func pad_px(i: int) -> Vector2:
	return px(art(Siege.pad_at(s, i)))


## A touch as a place on the rules' map, or null when it is off the map.
func spot(at: Vector2) -> Variant:
	var a := (at - Vector2(left, top)) / k
	if a.y < 0.0 or a.y > MAP.y - 8.0 or a.x < 0.0 or a.x > MAP.x: return null
	return { "x": (a.x / 260.0 - 0.045) / 0.91, "y": 100.0 * (1.0 - (a.y - 10.6667) / 368.6667) }


## The pad or hidden site a card would land on, near a touch.
func target(at: Vector2, name: String) -> Dictionary:
	var kind := Siege.target_kind(name)
	var out := { "pad": -1, "site": -1 }
	var best := 46.0 * k * 0.72
	for i in s.slots.size():
		if kind == "turret" and not Siege.equip_fits(s, name, i): continue
		if kind == "back" and not Siege.fits(s, name, i): continue
		var d := pad_px(i).distance_to(at)
		if d < best:
			best = d
			out = { "pad": i, "site": -1 }
	if kind == "slot" or kind == "back":
		for site in Siege.candidates(s):
			var st: Dictionary = RealmMap.map_of(s.realm).sites[site]
			if kind == "back" and st.on == Siege.is_monument(s, name): continue
			var d := px(art(st.pt)).distance_to(at)
			if d < best:
				best = d
				out = { "pad": -1, "site": int(site) }
	return out


func pad_near(at: Vector2) -> int:
	var best := 40.0 * k * 0.7
	var out := -1
	for i in s.slots.size():
		var d := (pad_px(i) - Vector2(0, 10 * k)).distance_to(at)
		if d < best:
			best = d
			out = i
	return out


func site_near(at: Vector2) -> int:
	for site in Siege.candidates(s):
		if px(art(RealmMap.map_of(s.realm).sites[site].pt)).distance_to(at) < 28.0 * k: return int(site)
	return -1


# ---------------- what happened ----------------
func eat(ev: Dictionary) -> void:
	match ev.e:
		"shot": _shoot(ev, 0.0)
		"lob": _shoot(ev, ev.flight)
		"eshot":
			var to := art({ "x": ev.x2, "y": maxf(ev.y2, 1.0) })
			_shots.append({ "kind": "harpoon", "from": art(ev) - Vector2(0, 12), "to": to - Vector2(0, 10), "t": 0.0, "life": 0.28 })
		"hit":
			var m = _seen.get(ev.get("id"))
			if m:
				m.flash = 1.0
				m.sum += ev.dmg
				m.crit = m.crit or J.t(ev.get("crit"))
				if m.sum_t <= 0.0: m.sum_t = 0.45
		"kill":
			var at := art(ev)
			for i in (26 if ev.boss else 7):
				var a := randf() * TAU
				_drops.add(at + Vector2(cos(a) * 3, -randf_range(2, 14)), Vector2(cos(a) * 22, sin(a) * 9 - 14), randf_range(0.4, 0.9), randf_range(3, 7) * (2.0 if ev.boss else 1.0), 1, 10.0)
			if ev.boss: shake(1.0)
		"spell": pass
		"aim":
			var at := art(ev)
			var r := _reach(ev.r)
			_marks.append({ "kind": "ring", "at": at, "r": r, "t": 0.0, "life": 0.6 })
			for i in 90:
				var p := at + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * r
				_drops.add(p + Vector2(0, -2), Vector2(randf_range(-12, 12), randf_range(-190, -70)), randf_range(0.4, 0.8), randf_range(0.9, 2.2), 0, 0.0, 360.0, 2.6)
			for i in 14:
				var p := at + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * r
				_drops.add(p, Vector2(0, -12), randf_range(0.5, 0.9), randf_range(6, 12), 1, 14.0)
			shake(0.35)
		"swell": _marks.append({ "kind": "swell", "t": 0.0, "life": 1.1 })
		"lost":
			var at := art(Siege.pad_at(s, ev.pad))
			for i in 24: _drops.add(at + Vector2(randf_range(-12, 12), randf_range(-24, 4)), Vector2(randf_range(-30, 30), randf_range(-40, 0)), randf_range(0.5, 1.1), randf_range(5, 11), 1, 12.0)
			word(at, ev.name + " is destroyed", Look.CORAL)
			shake(0.7)
		"hero": if ev.what == "sweep": _hero.hit = _now
		"steam":
			for i in 8: _drops.add(art(ev) - Vector2(0, 8), Vector2(randf_range(-20, 20), randf_range(-40, -10)), 0.8, randf_range(5, 9), 1, 12.0)
		"skip": word(Vector2(130, 70), "Waves %s to %s skipped" % [J.s(ev.from), J.s(ev.to - 1.0)], GOLD)


## A turret or Trap was placed.
func landed(pad: int) -> void:
	var at := art(Siege.pad_at(s, pad))
	_marks.append({ "kind": "ring", "at": at, "r": Vector2(26, 17), "t": 0.0, "life": 0.45, "c": GOLD })
	for i in 14:
		var a := randf() * TAU
		_drops.add(at + Vector2(cos(a) * 14, sin(a) * 8), Vector2(cos(a) * 26, sin(a) * 14 - 8), randf_range(0.35, 0.7), randf_range(4, 8), 1, 10.0)
	_nums_at = -9.0


func word(at: Vector2, text: String, color: Color) -> void:
	_marks.append({ "kind": "word", "at": at, "text": text, "c": color, "t": 0.0, "life": 1.7 })


func shake(n: float) -> void:
	_shake = maxf(_shake, n)


func _shoot(ev: Dictionary, flight: float) -> void:
	var to := art(ev) - Vector2(0, 8)
	if ev.slot < 0.0:
		_hero.hit = _now
		return
	var t = J.at(s.slots, ev.slot)
	if t == null: return
	var name := Art.art_name(t.card.name)
	if _now - _towers.get(t.uid, -9.0) > 0.42: _towers[t.uid] = _now
	var piece := Art.turret(name)
	var from: Vector2 = art(Siege.pad_at(s, ev.slot)) + MUZZLE.get(name, Vector2(-5, -(piece.get("ay", 150.0) / 4.8) * 0.62))
	var kind: String = LAUNCH.get(name, "stone" if flight > 0.0 else "bolt")
	var life := flight if flight > 0.0 else clampf(from.distance_to(to) / 420.0, 0.09, 0.3)
	_shots.append({ "kind": kind, "from": from, "to": to, "t": 0.0, "life": life, "big": J.t(ev.get("big")), "lob": flight > 0.0 })
	if kind == "water":
		var turn := (to - from).angle()
		for i in 7: _drops.add(from, Vector2.from_angle(turn + randf_range(-0.4, 0.4)) * randf_range(50, 170), randf_range(0.15, 0.32), randf_range(0.7, 1.5), 0, 0.0, 200.0, 2.3)


## A radius in the rules' units as an ellipse on the map.
func _reach(r: float) -> Vector2:
	return Vector2(r * 260.0 * 0.91 / 60.0, r * 3.6867)


# ---------------- every frame ----------------
## `dt` is battle time (0 while the battle holds), `real` is the clock on the wall.
func tick(dt: float, real: float) -> void:
	if s.is_empty(): return
	_now += dt
	_shake = maxf(0.0, _shake - real * 2.2)
	_world.scale = Vector2.ONE * k
	_world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 14.0 + Vector2(left, top)
	var here := {}
	for e in Siege.alive(s):
		var at := art(Siege.ep(s, e))
		var m = _seen.get(e.id)
		if m == null: m = { "at": at, "heading": 0.0, "row": 0, "flash": 0.0, "sum": 0.0, "sum_t": 0.0, "crit": false, "was": at }
		var move: Vector2 = at - m.was
		m.was = m.was.lerp(at, minf(1.0, dt * 6.0))
		m.at = m.at.lerp(at, 1.0 - exp(-dt * 14.0))
		if move.length() > 0.15: m.heading = lerp_angle(m.heading, atan2(move.x, move.y / sin(TILT)), minf(1.0, dt * 6.0))
		m.flash = maxf(0.0, m.flash - dt * 5.0)
		if m.sum_t > 0.0:
			m.sum_t -= dt
			if m.sum_t <= 0.0:
				if m.sum >= maxf(1.0, e.max * 0.02): _marks.append({ "kind": "num", "at": m.at + Vector2(randf_range(-5, 5), -36), "text": Look.short(m.sum), "c": GOLD if m.crit else Look.PAPER, "t": 0.0, "life": 0.8 })
				m.sum = 0.0
				m.crit = false
		here[e.id] = m
	_seen = here
	for shot in _shots: _fly(shot, dt)
	_shots = _shots.filter(func(x): return x.t < x.life)
	for m in _marks: m.t += dt if running else real
	_marks = _marks.filter(func(m): return m.t < m.life)
	for r in s.rains:
		var at = r.get("at")
		var c := art(at) if at is Dictionary else Vector2(130, 170)
		var reach := _reach(J.nn(r.get("r"), 40.0))
		for i in (6 if dt > 0.0 else 0):
			var p := c + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * reach
			_drops.add(p + Vector2(14, -70), Vector2(-52, 260), 0.27, randf_range(0.9, 1.4), 0, 0.0, 0.0, 5.0)
	if _now - _nums_at > 0.6 or dt == 0.0 and _nums_at < 0.0:
		_nums_at = _now
		_nums.clear()
		for i in s.slots.size():
			if s.slots[i] != null: _nums[i] = Look.short(Siege.tower_dps(s, i))
	for n in [_floor, _units, _air, _over]: n.queue_redraw()


func _fly(x: Dictionary, dt: float) -> void:
	x.t += dt
	x.p = _path(x, minf(1.0, x.t / x.life))
	if x.kind == "water" and dt > 0.0:
		var dir: Vector2 = (_path(x, minf(1.0, x.t / x.life + 0.05)) - x.p).normalized()
		for i in (7 if x.big else 4): _drops.add(x.p + Vector2(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6)), dir * randf_range(30, 90), randf_range(0.1, 0.26), randf_range(1.0, 2.4 if x.big else 1.8), 0, 0.0, 60.0, 2.6)
	if x.t < x.life: return
	match x.kind:
		"water":
			for i in (22 if x.big else 8):
				var a := randf() * TAU
				_drops.add(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(10, 60), sin(a) * 20 - randf_range(25, 100)), randf_range(0.25, 0.5), randf_range(0.6, 1.5), 0, 0.0, 330.0, 2.0)
			if x.big: _marks.append({ "kind": "ring", "at": x.to + Vector2(0, 8), "r": Vector2(20, 12), "t": 0.0, "life": 0.35 })
		"stone":
			for i in 12:
				var a := randf() * TAU
				_drops.add(x.to + Vector2(0, 6), Vector2(cos(a) * 26, sin(a) * 12 - 14), randf_range(0.3, 0.6), randf_range(3, 7), 1, 12.0)
			_marks.append({ "kind": "ring", "at": x.to + Vector2(0, 8), "r": Vector2(26, 16) if x.big else Vector2(18, 11), "t": 0.0, "life": 0.35, "c": Look.PAPER })


func _path(x: Dictionary, t: float) -> Vector2:
	var p: Vector2 = x.from.lerp(x.to, t)
	if x.get("lob"): p.y -= sin(t * PI) * (22.0 + x.from.distance_to(x.to) * 0.28)
	return p


# ---------------- drawing ----------------
func _oval(c: CanvasItem, at: Vector2, r: Vector2, color: Color, width := 0.0, dashed := false) -> void:
	c.draw_set_transform(at, 0.0, Vector2(1.0, r.y / r.x))
	if width <= 0.0: c.draw_circle(Vector2.ZERO, r.x, color)
	elif dashed:
		var n := maxi(12, int(r.x * 0.9))
		for i in n: c.draw_arc(Vector2.ZERO, r.x, TAU * i / n, TAU * (i + 0.6) / n, 4, color, width, true)
	else: c.draw_arc(Vector2.ZERO, r.x, 0, TAU, 48, color, width, true)
	c.draw_set_transform(Vector2.ZERO)


func _glyph(at: Vector2, light: float) -> void:
	var c := Color(GOLD, light)
	for r in [14.0, 11.4]: _oval(_floor, at, Vector2(r, r * 0.68), c, 0.7)
	_floor.draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(0, -2.7), at + Vector2(4, 0), at + Vector2(0, 2.7), at + Vector2(-4, 0)]), c, 0.7, true)


func _draw_floor() -> void:
	if left > 0.0:  # a short screen: the map's sides fade into the dark
		for edge in [0.0, MAP.x]:
			var inner := absf(edge - 14.0)
			var clear := Color(Look.INK, 0.0)
			_floor.draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(inner, 0), Vector2(inner, MAP.y), Vector2(edge, MAP.y)]), PackedColorArray([Look.INK, clear, clear, Look.INK]))
	if s.is_empty(): return
	var kind := Siege.target_kind(aim.name) if aim else "none"
	var beat := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)
	var painted: Array = RealmMap.map_of(s.realm).start
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: continue
		var at := art(Siege.pad_at(s, i))
		var fits: bool = kind == "slot" or (kind == "back" and Siege.fits(s, aim.name, i))
		if fits:
			_oval(_floor, at, Vector2(18, 12), Color(GOLD, 0.22 + 0.2 * beat))
			_glyph(at, 1.0)
		elif not painted.has(s.padIds[i]): _glyph(at, 0.65)
	for site in Siege.candidates(s):
		var at := art(RealmMap.map_of(s.realm).sites[site].pt)
		_glyph(at, 0.25 + 0.35 * beat)
		_floor.draw_line(at - Vector2(3, 0), at + Vector2(3, 0), Color(GOLD, 0.9), 1.2, true)
		_floor.draw_line(at - Vector2(0, 3), at + Vector2(0, 3), Color(GOLD, 0.9), 1.2, true)
	# flat Traps lie on the road; a working Trap or Monument tints the ground it reaches
	for i in s.back.size():
		var f = s.back[i]
		if f == null or s.slots[i] != null: continue
		var name := Art.art_name(f.card.name)
		var at := art(Siege.pad_at(s, i))
		if not Siege.trap_on(f): Art.draw_on(_floor, Art.prop("Face-down"), 0, at + Vector2(0, 5))
		elif name == "Moat" or name == "Sinking Sand": _wall(_floor, name, i, at)
	if picked >= 0:
		var on = J.nn(J.at(s.slots, picked), J.at(s.back, picked))
		if on: _range(art(Siege.pad_at(s, picked)), Siege.trap_reach_of(s, on) if s.slots[picked] == null and not Siege.is_monument(s, on.card.name) else Siege.circle_of(s, on.card.name))
	if aim and (aim.pad >= 0 or aim.site >= 0):
		_range(art(Siege.pad_at(s, aim.pad)) if aim.pad >= 0 else art(RealmMap.map_of(s.realm).sites[aim.site].pt), Siege.circle_of(s, aim.name))
	for i in focus: _oval(_floor, art(Siege.pad_at(s, i)), Vector2(20, 13), Color(AIM, 0.3 + 0.3 * beat))


func _range(at: Vector2, r: float) -> void:
	if r <= 0.0: return
	_oval(_floor, at, _reach(r), Color(GOLD, 0.10))
	_oval(_floor, at, _reach(r), Color(GOLD, 0.85), 0.8, true)


## Walls and channels cross the road; their place comes with their picture.
func _wall(c: CanvasItem, name: String, pad: int, at: Vector2) -> void:
	var site := int(s.padIds[pad])
	var piece := Art.prop("%s:%d" % [name, site])
	var place_ = J.g(J.g(J.at(Art.man.spans, site), "walls"), name)
	if piece.is_empty() or place_ == null: return
	Art.draw_on(c, piece, 0, Vector2(place_[0] + piece.ax / piece.unit, place_[1]))


func _draw_units() -> void:
	if s.is_empty(): return
	var all: Array = []
	for i in s.slots.size():
		var at := art(Siege.pad_at(s, i))
		if s.slots[i] != null: all.append([at.y + 4.0, _draw_turret.bind(i, at)])
		elif s.back[i] != null and Siege.trap_on(s.back[i]): all.append([at.y + 2.0, _draw_fort.bind(i, at)])
	for e in Siege.alive(s):
		var m = _seen.get(e.id)
		if m: all.append([m.at.y, _draw_foe.bind(e, m)])
	if s.hero.on and s.hero.homeUntil < s.t:
		var at := art(s.hero)
		all.append([at.y, _draw_hero.bind(at)])
	all.sort_custom(func(a, b): return a[0] < b[0])
	for a in all: a[1].call()


func _draw_turret(i: int, at: Vector2) -> void:
	var t: Dictionary = s.slots[i]
	var piece := Art.turret(t.card.name)
	if piece.is_empty():
		_token(t.card.name, at)
		return
	var since: float = (_now - _towers.get(t.uid, -9.0)) * FPS
	var frame: int = int(piece.idle) + int(since) if since < piece.fire else (int(_now * FPS) + int(t.uid) * 5) % int(piece.idle)
	Art.draw_on(_units, piece, frame, at, 1.0, _dim(i))


func _dim(pad: int) -> Color:
	return Color(0.45, 0.45, 0.5) if focus and not focus.has(pad) else Color.WHITE


func _draw_fort(i: int, at: Vector2) -> void:
	var name := Art.art_name(s.back[i].card.name)
	if name == "Moat" or name == "Sinking Sand": return
	if Art.man.props.has(name): Art.draw_on(_units, Art.prop(name), 0, at + Vector2(0, 5), MONUMENT if Siege.is_monument(s, name) else 1.0, _dim(i))
	elif Art.man.props.has(name + ":0"): _wall(_units, name, i, at)
	else: _token(name, at)


## Something with no picture of its own on the map: its card's picture on a bronze disc.
func _token(name: String, at: Vector2) -> void:
	_oval(_units, at, Vector2(15, 10), Look.INK)
	var t := Art.card(name)
	if t: _units.draw_texture_rect(t, Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), false)
	_units.draw_rect(Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), Look.BRONZE, false, 1.0)


func _draw_foe(e: Dictionary, m: Dictionary) -> void:
	var piece := Art.foe(e)
	var frame := int(_now * 6.0 + e.id) % int(piece.frames)
	if piece.has("headings"):
		var row := 0
		for i in piece.headings.size():
			if absf(piece.headings[i] - m.heading) < absf(piece.headings[row] - m.heading): row = i
		frame = row * int(piece.frames) + int((_now * 0.85 + e.id * 0.37) * FPS) % int(piece.frames)
	else: _oval(_units, m.at, Vector2(piece.tall * 0.42, piece.tall * 0.2), Color(0, 0, 0, 0.35))
	var tint := Color.WHITE
	if Siege.stacks(s, e, "soak") > 0.0: tint = Color(0.72, 0.92, 1.12)
	if e.get("elite"): tint = Color(1.25, 1.02, 0.7)
	tint = tint * (1.0 + m.flash * 0.8)
	tint.a = clampf((100.0 - e.y) / 4.0, 0.0, 1.0)
	if e.get("elite"): _oval(_units, m.at, Vector2(15, 9), Color(GOLD, 0.22))
	if Siege.stacks(s, e, "drag") > 0.0: _oval(_units, m.at, Vector2(9, 5.4), Color(0.5, 0.95, 0.92, 0.55), 0.9)
	Art.draw_on(_units, piece, frame, m.at, 1.4 if e.get("elite") else 1.0, tint)


func _draw_hero(at: Vector2) -> void:
	var move: float = at.distance_to(_hero.at)
	_hero.at = at
	_hero.walk = maxf(0.0, _hero.walk - 0.1) if move < 0.02 else 1.0
	_oval(_units, at, Vector2(22, 13), Color(1.0, 0.8, 0.42, 0.13))
	_oval(_units, at, Vector2(9, 5), Color(0, 0, 0, 0.4))
	var since: float = _now - _hero.hit
	if since < 0.45: Art.draw_on(_units, Art.prop("tallow:attack"), mini(2, int(since / 0.15)), at)
	elif _hero.walk > 0.0: Art.draw_on(_units, Art.prop("tallow:walk"), int(_now * 6.0) % 4, at)
	else: Art.draw_on(_units, Art.prop("tallow:idle"), int(_now * 2.0) % 2, at)


func _draw_air() -> void:
	if s.is_empty(): return
	for x in _shots:
		if not x.has("p"): continue
		var dir: Vector2 = (_path(x, minf(1.0, x.t / x.life + 0.04)) - _path(x, x.t / x.life)).normalized()
		match x.kind:
			"bolt":
				var n := 11.0 if x.big else 7.0
				_air.draw_line(x.p - dir * n, x.p, Color("6b4a2c"), 1.5 if x.big else 0.9, true)
				_air.draw_line(x.p, x.p + dir * 2.6, Color("cfd8dc"), 1.9 if x.big else 1.2, true)
				_air.draw_line(x.p - dir * n * 2.2, x.p - dir * n, Color(1, 1, 1, 0.22), 0.8, true)
			"harpoon":
				_air.draw_line(x.p - dir * 9.0, x.p, Color("c9b48a"), 1.1, true)
				_air.draw_line(x.p, x.p + dir * 3.0, Color("f0785a"), 1.7, true)
			"stone":
				var r := 3.4 if x.big else 2.6
				_air.draw_circle(x.p, r, Color("4d4a4b"), true, -1.0, true)
				_air.draw_circle(x.p + Vector2(-0.8, -0.9), r * 0.6, Color("86807c"), true, -1.0, true)
	for m in _marks:
		var t: float = m.t / m.life
		if m.kind == "ring": _oval(_air, m.at, m.r * (0.55 + 0.45 * sqrt(t)), Color(m.get("c", AIM), 0.9 * (1.0 - t)), 1.6)
		elif m.kind == "swell":
			var y := 353.0 * (1.0 - t)
			_air.draw_rect(Rect2(0, y, 260, 40), Color(0.44, 0.88, 0.77, 0.30 * (1.0 - t)))
			_air.draw_line(Vector2(0, y), Vector2(260, y), Color(0.85, 1.0, 0.97, 0.7 * (1.0 - t)), 1.5)
	if aim and Siege.target_kind(aim.name) == "none": _draw_aim()


func _draw_aim() -> void:
	var at = spot(aim.at)
	if at == null: return
	var hit: Array = []
	match Siege.spell_aim(aim.name):
		"area":
			var r := Siege.aim_radius(s, aim.name)
			_oval(_air, art(at), _reach(r), Color(AIM, 0.14))
			_oval(_air, art(at), _reach(r), AIM, 0.9, true)
			hit = Siege.in_area(s, at, r)
		"enemy":
			var e = Siege.enemy_at(s, at)
			if e: hit = [e]
		_: _air.draw_rect(Rect2(2, 2, 256, 330), Color(AIM, 0.55), false, 1.6)
	aim.count = hit.size() if Siege.spell_aim(aim.name) != "map" else Siege.live(s).size()
	for e in hit:
		var m = _seen.get(e.id)
		if m: _oval(_air, m.at, Vector2(12, 7.4), AIM, 1.0)


## Bars, numbers and words, in screen pixels.
func _draw_over() -> void:
	if s.is_empty(): return
	for e in Siege.alive(s):
		var m = _seen.get(e.id)
		if m == null or e.get("boss"): continue
		var tall: float = Art.foe(e).tall * (1.4 if e.get("elite") else 1.0)
		var at := px(m.at - Vector2(0, tall + 3.0))
		var wide := 92.0 if e.get("elite") else 62.0
		if e.hp < e.max: _bar(at, wide, 9.0, e.hp / e.max, Look.GOLD if e.get("elite") else Look.CORAL)
		var pips := []
		for st in Words.STATUS:
			if e.st.has(st) and Siege.stacks(s, e, st) > 0.0: pips.append(st)
		for i in pips.size(): _over.draw_texture_rect(Art.icon(pips[i]), Rect2(at + Vector2((i - pips.size() * 0.5) * 30.0, -38), Vector2(28, 28)), false)
	for i in s.slots.size(): _draw_pad(i)
	if s.hero.on and s.hero.homeUntil < s.t and s.hero.hp < s.hero.max: _bar(px(art(s.hero) - Vector2(0, 36)), 84.0, 11.0, s.hero.hp / s.hero.max, Look.GOLD)
	for m in _marks:
		if m.kind != "num" and m.kind != "word": continue
		var t: float = m.t / m.life
		var big: bool = m.kind == "word"
		_text(px(m.at) - Vector2(0, 60.0 * t), m.text, 44 if big else 34, Color(m.c, 1.0 - t * t))
	if aim and aim.get("count", -1) >= 0 and Siege.target_kind(aim.name) == "none" and spot(aim.at) != null:
		var chip: Array = Words.chips(s, aim.name).filter(func(c): return c.icon == "spell")
		if chip: _text(aim.at + Vector2(0, -190), "%s × %d" % [chip[0].t, aim.count], 52, AIM if aim.count else Look.DIM)


func _draw_pad(i: int) -> void:
	var t = s.slots[i]
	var f = s.back[i]
	var on = J.nn(t, f)
	if on == null: return
	var at := pad_px(i) + Vector2(0, 13 * k)
	var parts := []
	if t: parts = [["damage", _nums.get(i, "")]]
	elif Siege.trap_on(f): parts = [["timer", J.s(f.left)]]
	else: parts = [["asleep", J.s(Siege.waves_to_go(s, f))], ["timer", J.s(f.left)]]
	var gear: Array = t.equips if t else J.arr(f.get("gear"))
	if gear: parts.append(["equip", str(gear.size())])
	_row(at, parts)
	if on.lvl > 1.0:
		var b := pad_px(i) + Vector2(-15 * k, -4 * k)
		_over.draw_circle(b, 26, Look.INK, true, -1.0, true)
		_over.draw_arc(b, 26, 0, TAU, 32, Look.GOLD, 4, true)
		_text(b + Vector2(0, 13), J.s(on.lvl), 36, Look.GOLD)
	if t and t.hp < t.max: _bar(pad_px(i) + Vector2(0, 6.6 * k), 110.0, 11.0, t.hp / t.max, Look.GREEN if t.hp > t.max * 0.35 else Look.CORAL)
	if aim and aim.pad == i:
		var p = Siege.drop_preview(s, i, aim.name)
		if p == null: return
		var same: bool = p.nowIn == p.afterIn
		var text := "Replaces %s" % on.card.name if p.replace else ("Level up" if on.card.name == aim.name else "Attach")
		var y := pad_px(i) - Vector2(0, 58 * k)
		_text(y, text, 40, Look.GOLD)
		if same: _text(y + Vector2(0, 46), "%s → %s" % [Look.short(p.now), Look.short(p.after)], 44, Look.GREEN if p.after >= p.now else Look.CORAL)


func _bar(at: Vector2, w: float, h: float, part: float, color: Color) -> void:
	var r := Rect2(at - Vector2(w * 0.5, 0), Vector2(w, h))
	_over.draw_rect(r.grow(2.5), Color(0.02, 0.05, 0.08, 0.85))
	r.size.x *= clampf(part, 0.0, 1.0)
	_over.draw_rect(r, color)


## Icons with numbers, on one dark strip.
func _row(at: Vector2, parts: Array) -> void:
	var w := 14.0
	for p in parts: w += 36.0 + Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0
	var x := at.x - w * 0.5
	_over.draw_style_box(_strip(), Rect2(x, at.y - 21, w, 42))
	x += 9.0
	for p in parts:
		_over.draw_texture_rect(Art.icon(p[0]), Rect2(x, at.y - 16, 32, 32), false)
		x += 36.0
		_over.draw_string(Look.bold, Vector2(x, at.y + 11), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Look.PAPER)
		x += Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0


static var _strip_box: StyleBoxFlat
static func _strip() -> StyleBoxFlat:
	if _strip_box == null: _strip_box = Look.box(Color(0.04, 0.08, 0.12, 0.78), Color.TRANSPARENT, 0, 12)
	return _strip_box


func _text(at: Vector2, text: String, size_: int, color: Color) -> void:
	var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var p := Vector2(clampf(at.x - w * 0.5, 16.0, size.x - w - 16.0), at.y)
	_over.draw_string_outline(Look.bold, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 10, Color(0.02, 0.05, 0.08, color.a))
	_over.draw_string(Look.bold, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)
