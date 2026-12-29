class_name FieldBosses
extends FieldPart
## What the powers of bosses look like on the map: the mark of a wind-up, fog, the tide, chains, and what they carry off.

const GULP := 0.5  ## seconds in which a turret flies into a mouth
const HOME := 0.75  ## and home again
const THROW := 0.22  ## seconds an anchor flies
const SINKS := 1.3  ## seconds in which a turret goes under
const HEARS := ["balk", "act", "fog", "swallow", "burstout", "digest", "hook", "smash", "unchain", "steal", "loot", "flood", "drown", "called", "astray",
	"chained", "gulp", "pullback"]
const IRON := Color("8d9aa3")
const WARN := Color("ff6a4d")

var sea := ColorRect.new()  ## over the ground, under all that stands
var mist := ColorRect.new()  ## over what stands on it
var flying := {}  ## pad -> a turret on its way home; it does not stand there yet
var _air: Array[Dictionary] = []  ## turrets that fly or sink
var _threw := {}  ## boss -> when its anchor left
var last := {}  ## where each boss is or was: cards fly there and back
var _line := 300.0
var others: FieldPowers  ## those of the other three realms


func _init(field: Field) -> void:
	super(field)
	others = FieldPowers.new(field)
	for its in [[sea, preload("res://play/tide.gdshader")], [mist, preload("res://play/fog.gdshader")]]:
		its[0].size = Field.MAP
		its[0].mouse_filter = Control.MOUSE_FILTER_IGNORE
		its[0].visible = false
		its[0].material = ShaderMaterial.new()
		its[0].material.shader = its[1]


func start() -> void:
	_air.clear()
	flying.clear()
	_threw.clear()
	last.clear()
	_line = 300.0
	sea.visible = false
	mist.visible = false


func tick(dt: float) -> void:
	others.tick(dt)
	for x in _air: x.t += dt
	for x in _air: if x.t >= x.life and x.has("home"):
		flying.erase(x.home)
		f.pads.landed(x.home)
	_air = _air.filter(func(x): return x.t < x.life)
	_sea(dt)
	_mist()
	for e in Lane.alive(s):
		var m = f.foes.seen.get(e.id)
		if m and e.get("boss"): last[int(e.id)] = m.at - Vector2(0, m.tall * 0.4)
		if m and e.has("wind") and dt > 0.0: _gathers(e, m, dt)


## Where a place across the map in the rules is on the picture.
static func _across(x: float) -> float:
	return 260.0 * (0.045 + x * 0.91)


func _sea(dt: float) -> void:
	var to := 300.0
	if s.flood != null and s.flood.until > s.t: to = _across(s.flood.line)
	_line += (to - _line) * (1.0 - exp(-dt * (4.5 if to < _line else 2.2)))
	var warn := 0.0
	for e in Lane.alive(s):
		if e.get("wind") != "tide": continue
		warn = clampf(1.0 - (e.windTo - s.t) / 0.8, 0.35, 1.0)
		sea.material.set_shader_parameter("next", _across(e.shore))
	sea.visible = _line < 292.0 or warn > 0.0
	if not sea.visible: return
	sea.material.set_shader_parameter("line", _line)
	sea.material.set_shader_parameter("warn", warn)
	sea.material.set_shader_parameter("still", 1.0 if Prefs.v.calm else 0.0)
	if dt > 0.0 and s.flood != null: for i in Drops.many(26.0, dt):
		f.drops.drop(Vector2(_line + randf_range(-8, 4), randf_range(4, 300)), Vector2(randf_range(-30, -8), randf_range(-26, -8)),
			randf_range(0.3, 0.6), randf_range(0.7, 1.4), 90.0, 1.6)


func _mist() -> void:
	mist.visible = not s.fogs.is_empty()
	if not mist.visible: return
	var banks := PackedVector3Array()
	for x in s.fogs.slice(-6):
		var at := Road.art(x)
		banks.append(Vector3(at.x, at.y, clampf((s.t - x.from) / 0.7, 0.0, 1.0) * clampf((x.until - s.t) / 0.8, 0.0, 1.0)))
	while banks.size() < 6: banks.append(Vector3.ZERO)
	mist.material.set_shader_parameter("banks", banks)
	mist.material.set_shader_parameter("reach", f.reach(Vaelbrine.FOG_R) * 1.08)
	mist.material.set_shader_parameter("still", 1.0 if Prefs.v.calm else 0.0)


## A boss draws breath: something streams in to it while it winds up.
func _gathers(e: Dictionary, m: Dictionary, dt: float) -> void:
	var mid: Vector2 = m.at - Vector2(0, m.tall * 0.5)
	for i in Drops.many(38.0, dt):
		var way := Vector2.from_angle(randf() * TAU) * Vector2(1.0, 0.75) * randf_range(26, 44)
		if e.wind in ["fog", "swallow"]: f.drops.cloud(mid + way, -way * 1.9, 0.5, randf_range(3, 6), -4.0, Drops.SNOW)
		else: f.drops.drop(mid + way, -way * 2.0, 0.45, randf_range(0.8, 1.5), 0.0, 2.6)


# ---------------- what happened ----------------
func happen(ev: Dictionary) -> void:
	if ev.e in FieldPowers.HEARS: others.happen(ev)
	if ev.e not in HEARS: return
	var m = f.foes.seen.get(ev.get("id"))
	var at: Vector2 = m.at if m else f.pad_art(int(ev.pad)) if ev.has("pad") else f.placed(ev) if ev.has("x") else Vector2(130, 170)
	var mid: Vector2 = at - Vector2(0, (m.tall * 0.55) if m else 10.0)
	match ev.e:
		"balk":
			f.effects.word(mid, "Broken off!", Look.GOLD)
			f.effects.ring(at, Vector2(30, 20), 0.5, Look.GOLD)
			f.effects.flash(mid, 26.0, 0.3, Look.GOLD)
		"act":
			_rings(at, 4, Vector2(46, 30), 0.9, Look.CORAL)
			f.effects.flash(mid, 60.0, 0.45, Color.WHITE)
			_splash(at, 90, 1.3)
			f.effects.shake(1.0)
		"fog": for i in 40: f.drops.cloud(at + Drops.about(10, 6), Vector2.from_angle(randf() * TAU) * Vector2(1.0, 0.8) * randf_range(20, 75),
			randf_range(0.7, 1.4), randf_range(8, 16), 12.0, Drops.SNOW)
		"swallow":
			_carry(s_belly(ev), f.pad_art(int(ev.pad)), mid, GULP, 1.0, 0.4)
			f.effects.puff(f.pad_art(int(ev.pad)), 16)
			f.effects.word(f.pad_art(int(ev.pad)), "%s is swallowed" % ev.name, Look.CORAL)
			f.effects.shake(0.5)
		"burstout":
			flying[int(ev.pad)] = true
			_carry(s.slots[ev.pad], mid, f.pad_art(int(ev.pad)), HOME, 0.4, 1.0, int(ev.pad))
		"digest": f.effects.word(Vector2(130, 270), "Digested", Look.CORAL)
		"hook": _threw[ev.id] = f.now
		"smash": f.effects.shake(0.9)
		"unchain": _snaps(at, mid, f.pad_art(int(ev.pad)) - Vector2(0, 14))
		"steal": f.effects.word(mid, "%s is stolen" % ev.name, Look.CORAL)
		"loot": if ev.back: f.effects.word(mid, "%s is yours again" % ev.name, Look.GOLD)
		"flood": f.effects.shake(0.4)
		"drown":
			sinks(ev.of, at)
			_splash(at, 60, 1.0)
			f.effects.shake(0.8)
		"called":
			_splash(f.placed(ev), 26, 0.8)
			f.effects.ring(f.placed(ev), Vector2(17, 11), 0.7, Drops.HUES[0])
		"astray":
			for i in 10: f.drops.cloud(at + Drops.about(8, 6), Drops.about(9, 5), randf_range(0.8, 1.5), randf_range(6, 11), 7.0, Drops.SNOW)
			f.effects.word(mid, "Lost", Look.GOLD)
		"chained": f.effects.marks.append({ "kind": "shackle", "id": ev.id, "at": at, "t": 0.0, "life": Trophies.CHAINED })
		"gulp":
			_splash(at, 44, 1.0)
			f.effects.word(at - Vector2(0, 20), "Swallowed!", Look.GOLD)
		"pullback": f.effects.marks.append({ "kind": "swell", "t": 0.0, "life": 1.1 })


## A turret flies far over the map, onto pad `home` or away (-1).
func throws(of: Dictionary, from: Vector2, to: Vector2, home: int) -> void:
	_carry(of, from, to, 0.9, 1.0, 1.0, home)
	_air[-1].high = 95.0
	_air[-1].spin = TAU


## A turret goes under, into the sea or down a shaft.
func sinks(of: Dictionary, at: Vector2, dry := false) -> void:
	_air.append({ "of": of, "sinks": true, "dry": dry, "from": at, "to": at, "t": 0.0, "life": SINKS })


## The turret that was swallowed last: it is in the belly by now.
func s_belly(ev: Dictionary) -> Variant:
	var e = J.find(s.enemies, func(x): return x.id == ev.id)
	return e.belly[-1].t if e != null and e.get("belly") else null


func _carry(of: Variant, from: Vector2, to: Vector2, life: float, big: float, small: float, home := -1) -> void:
	if of == null: return
	var x := { "of": of, "from": from, "to": to, "t": 0.0, "life": life, "k0": big, "k1": small }
	if home >= 0: x.home = home
	_air.append(x)


## Rings that run outwards one after the other.
func _rings(at: Vector2, n: int, r: Vector2, life: float, c: Color) -> void:
	for i in n: f.effects.marks.append({ "kind": "ring", "at": at, "r": r * (1.0 + i * 0.65), "t": -0.1 * i, "life": life, "c": c, "grows": true })


func _splash(at: Vector2, n: int, much: float) -> void:
	for i in n:
		f.drops.drop(at + Drops.about(9, 4), Vector2(randf_range(-46, 46), randf_range(-150, -50)) * much,
			randf_range(0.5, 0.95), randf_range(1.0, 2.4), 250.0, 2.0)
	for i in ceili(n / 5.0): f.drops.cloud(at + Drops.about(10, 4), Vector2(randf_range(-20, 20), randf_range(-26, -4)),
		randf_range(0.5, 1.0), randf_range(6, 11), 12.0)


func _snaps(at: Vector2, from: Vector2, to: Vector2) -> void:
	for i in 46:
		var p := from.lerp(to, randf())
		f.drops.drop(p, Vector2(randf_range(-80, 80), randf_range(-110, 10)), randf_range(0.4, 0.9), randf_range(1.2, 2.4), 300.0, 1.4, Drops.STONE)
	f.effects.flash(from.lerp(to, 0.5), 34.0, 0.3, Color.WHITE)
	f.effects.word(at - Vector2(0, 40), "The chain snaps!", Look.GOLD)
	f.effects.puff(at, 24)
	f.effects.shake(0.9)


## Each boss falls in its own way, on top of what all of them do.
func falls(name: String, at: Vector2, tall: float) -> void:
	others.falls(name, at, tall)
	match name:
		"Skerrow", "Skerrow's Brood":
			for i in 46: f.drops.cloud(at - Vector2(0, tall * 0.4) + Drops.about(8, 8), Vector2.from_angle(randf() * TAU) * randf_range(30, 120),
				randf_range(0.8, 1.6), randf_range(7, 15), 9.0, Drops.SNOW)
		"Barnacus":
			_rings(at, 4, Vector2(40, 26), 0.8, Drops.HUES[0])
			_splash(at, 170, 1.5)
		"Hullgrim":
			for i in 90: f.drops.drop(at - Vector2(0, tall * 0.4) + Drops.about(12, 14), Vector2(randf_range(-120, 120), randf_range(-170, 0)),
				randf_range(0.6, 1.3), randf_range(1.4, 3.2), 300.0, 1.3, Drops.STONE)
		"Drownmother":
			_rings(at, 5, Vector2(60, 39), 1.1, Drops.HUES[0])
			for i in 5: _splash(at + Drops.about(16, 8), 60, 1.0 + i * 0.35)


# ---------------- drawing ----------------
## On the ground: whom a boss aims at, and how soon.
func draw_marks() -> void:
	others.draw_marks()
	for e in Lane.alive(s):
		var m = f.foes.seen.get(e.id)
		if m == null or not e.has("wind"): continue
		var its := Bosses.power(e)
		var part := clampf(1.0 - (e.windTo - s.t) / its.wind, 0.0, 1.0)
		var wide := Vector2(clampf(m.tall * 0.45, 13, 30), 0)
		wide.y = wide.x * 0.66
		f.oval(f.under, m.at, wide, Color(WARN, 0.16 + 0.16 * Field.beat()))
		_arc(m.at, wide, part)
		if e.wind == "fog":
			var to := Road.art(Lane.ep(s, e.merged({ "y": maxf(0.0, e.y - 5.0) }, true)))
			f.oval(f.under, to, f.reach(Vaelbrine.FOG_R) * (0.4 + 0.6 * part), Color(0.8, 0.92, 0.95, 0.20))
		if e.get("mark", -1.0) >= 0.0 and int(e.mark) < s.slots.size():
			var at := f.pad_art(int(e.mark))
			f.oval(f.under, at, Vector2(21, 14), Color(WARN, 0.30 + 0.25 * Field.beat()))
			f.oval(f.under, at, Vector2(21, 14) * (2.1 - 1.1 * part), Color(WARN, 0.4 + 0.6 * part), 1.7)
			if e.wind == "drown": _whirl(at, 0.4 + 0.6 * part, 0.8)


## How far a wind-up is, around the boss's feet.
func _arc(at: Vector2, r: Vector2, part: float) -> void:
	f.under.draw_set_transform(at, 0.0, Vector2(1.0, r.y / r.x))
	f.under.draw_arc(Vector2.ZERO, r.x, -PI / 2, -PI / 2 + TAU * part, 48, WARN, 2.2, true)
	f.under.draw_set_transform(Vector2.ZERO)


func _whirl(at: Vector2, much: float, strong: float, on: CanvasItem = f.under) -> void:
	f.oval(on, at, Vector2(24, 16) * much, Color(0.03, 0.22, 0.32, 0.75 * strong))
	for arm in 4:
		var line := PackedVector2Array()
		for i in 15:
			var r := (3.0 + i * 1.55) * much
			line.append(at + Vector2.from_angle(arm * TAU / 4.0 + i * 0.24 - f.now * 5.0) * Vector2(r, r * 0.66))
		on.draw_polyline(line, Color(0.75, 0.98, 0.97, 0.75 * strong), 1.2, true)


## Over what stands on the map.
func draw() -> void:
	others.draw()
	for e in Lane.alive(s):
		var m = f.foes.seen.get(e.id)
		if m == null or not e.get("boss"): continue
		if e.get("belly"): _belly(e, m)
		if e.has("loot"): _loot(e, m)
		if e.get("hook") != null: _chain(e, m)
	for x in _air:
		var t: float = x.t / x.life
		if x.get("sinks"):
			var fade := 1.0 - smoothstep(0.7, 1.0, t)
			if x.dry: f.oval(f.air, x.from, Vector2(23, 15) * (1.0 - 0.3 * t), Color(0.02, 0.03, 0.05, 0.95 * fade))
			else: _whirl(x.from, 1.0 - 0.35 * t, fade, f.air)
			f.air.draw_set_transform(x.from, t * t * 5.0, Vector2.ONE * (1.0 - 0.85 * t))
			f.pads.picture(x.of, Vector2(0, 8.0 * t), 1.0, Color(0.6, 0.85, 1.0, 1.0 - t * t))
			f.air.draw_set_transform(Vector2.ZERO)
			continue
		var e := smoothstep(0.0, 1.0, t)
		var at: Vector2 = x.from.lerp(x.to, e) - Vector2(0, sin(PI * t) * x.get("high", 34.0))
		f.air.draw_set_transform(at, x.spin * e if x.has("spin") else sin(PI * t) * 0.9, Vector2.ONE)
		f.pads.picture(x.of, Vector2.ZERO, lerpf(x.k0, x.k1, e), Color.WHITE)
		f.air.draw_set_transform(Vector2.ZERO)


## What it swallowed glows through its belly and jolts with every shot.
func _belly(e: Dictionary, m: Dictionary) -> void:
	var n: int = e.belly.size()
	var shot: float = clampf(1.0 - (s.t - e.get("bellyT", 0.0) + 1.0) * 4.0, 0.0, 1.0)
	var at: Vector2 = m.at - Vector2(0, m.tall * 0.34)
	f.glow(at, m.tall * 0.36, Color(0.35, 1.0, 0.85, 0.30 + 0.45 * shot))
	if _air.any(func(x): return x.get("k1", 1.0) < 1.0) and n == 1: return  # it is still on its way there
	for i in mini(n, 4):
		var p := at + Vector2((i - (mini(n, 4) - 1) * 0.5) * 9.0, 7.0 + sin(f.now * 2.0 + i) * 1.2 - shot * 2.0)
		f.pads.picture(e.belly[i].t, p, 0.42, Color(0.62, 1.0, 0.92, 0.8))
	if shot > 0.3: f.glow(at + Vector2.from_angle(floorf(s.t) * 2.4) * m.tall * 0.2, 8.0 * shot, Color(1.0, 0.95, 0.7, 0.9))


## The stolen card, in its jaws.
func _loot(e: Dictionary, m: Dictionary) -> void:
	var at: Vector2 = m.at + Vector2(sin(m.heading) * m.tall * 0.42, -m.tall * 0.42)
	f.glow(at, 15.0, Color(Look.GOLD, 0.35 + 0.2 * Field.beat()))
	f.air.draw_set_transform(at, 0.25 * sin(f.now * 7.0) + 0.2)
	f.air.draw_rect(Rect2(-7.6, -9.6, 15.2, 19.2), Look.GOLD)
	f.air.draw_rect(Rect2(-6.8, -8.8, 13.6, 17.6), Look.INK)
	f.air.draw_texture_rect(Art.card(e.loot.name), Rect2(-6.8, -8.8, 13.6, 12.2), false)
	f.air.draw_set_transform(Vector2.ZERO)


## Links from his hand to the anchor on the turret.
func _chain(e: Dictionary, m: Dictionary) -> void:
	var from: Vector2 = m.at - Vector2(0, m.tall * 0.5)
	var to: Vector2 = f.pad_art(int(e.hook.pad)) - Vector2(0, 11)
	var t := clampf((f.now - _threw.get(e.id, -9.0)) / THROW, 0.0, 1.0)
	links(from, from.lerp(to, t), (1.0 - t) * 14.0 + 3.0)
	_anchor(from.lerp(to, t), (to - from).angle() - PI / 2)


func links(from: Vector2, to: Vector2, sag: float) -> void:
	var n := maxi(2, int(from.distance_to(to) / 4.4))
	var was := from
	for i in n:
		var u := (i + 1.0) / n
		var p := from.lerp(to, u) + Vector2(0, sin(PI * u) * sag)
		var turn := (p - was).angle()
		f.air.draw_set_transform((was + p) * 0.5, turn, Vector2(1.0, 0.62 if i % 2 == 0 else 0.22))
		f.air.draw_arc(Vector2.ZERO, 3.1, 0, TAU, 14, Color(0.05, 0.07, 0.09), 3.0, true)
		f.air.draw_arc(Vector2.ZERO, 3.1, 0, TAU, 14, IRON, 1.5, true)
		f.air.draw_arc(Vector2.ZERO, 3.1, PI * 1.1, PI * 1.8, 6, Color(0.88, 0.94, 0.97), 0.8, true)
		was = p
	f.air.draw_set_transform(Vector2.ZERO)


func _anchor(at: Vector2, turn: float) -> void:
	f.air.draw_set_transform(at, turn)
	for pass_ in [[Color(0.05, 0.07, 0.09), 1.6], [IRON, 0.0], [Color(0.80, 0.87, 0.90), -1.3]]:
		var w: float = 2.8 + pass_[1]
		f.air.draw_line(Vector2(0, -11), Vector2(0, 8), pass_[0], w, true)
		f.air.draw_line(Vector2(-5, -7), Vector2(5, -7), pass_[0], w * 0.8, true)
		f.air.draw_arc(Vector2(0, -1), 9.0, PI * 0.1, PI * 0.9, 18, pass_[0], w, true)
		f.air.draw_arc(Vector2(0, -13), 2.4, 0, TAU, 12, pass_[0], w * 0.6, true)
		if pass_[1] < 0.0: continue
		for side in [-1.0, 1.0]:
			var g: float = pass_[1] * 0.6
			var hook := [Vector2(11.5 + g, -3.5 - g), Vector2(5.2 - g, 1.5), Vector2(11.0 + g, 5.0 + g)]
			f.air.draw_colored_polygon(PackedVector2Array(hook.map(func(p): return p * Vector2(side, 1.0))), pass_[0])
	f.air.draw_set_transform(Vector2.ZERO)


## A chain around the feet of an enemy (Hullgrim's Anchor).
func shackle(at: Vector2, t: float) -> void:
	var r := Vector2(11, 6.5) * (1.6 - 0.6 * minf(1.0, t * 8.0))
	for i in 10:
		var a := TAU * i / 10.0
		f.air.draw_set_transform(at + Vector2.from_angle(a) * r, a + PI / 2, Vector2(1.0, 0.6 if i % 2 == 0 else 0.3))
		f.air.draw_arc(Vector2.ZERO, 2.6, 0, TAU, 10, Color(0.05, 0.07, 0.09, 1.0 - t * t), 2.6, true)
		f.air.draw_arc(Vector2.ZERO, 2.6, 0, TAU, 10, Color(IRON, 1.0 - t * t), 1.3, true)
	f.air.draw_set_transform(Vector2.ZERO)
