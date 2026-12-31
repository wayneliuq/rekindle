class_name FieldPowers
extends FieldPart
## What the powers of the bosses of Vulkrave, Thornmarch and Coldharrow look like on the map. FieldBosses has what all bosses share (the mark
## of a wind-up, turrets that fly) and Vaelbrine's; it hands the rest on to here.

const HEARS := ["trip", "dash", "jam", "shed", "mend", "mirror", "crack", "stung", "pounce", "bite", "heatwave", "noon", "scorch", "charge", "toss",
	"rage", "crow", "crowoff", "plough", "tear", "sack", "spill", "hedgeup", "hedgecut", "step", "shell", "prick", "lift", "locked", "slide", "collapse",
	"shaft", "ring", "shaftdown", "whistle", "glass", "snowall", "pulledup", "crowback", "twice"]
const SAND := Color("e6bd7a")
const SUN := Color("ffd27a")
const GLASS := Color("bff3ff")
const LEAF := Color("8fbf4a")
const ICE := Color("dff1ff")
const LAMP := Color("ffc56b")
const HAND := Vector2(130, 345)  ## where cards fly to, below the map

var _rung := {}  ## boss -> when his bell rang last, and how often


func start() -> void: _rung.clear()


func _at(e: Dictionary, y: float) -> Vector2: return Road.of(s.realm).at(int(J.nn(e.get("path"), 0.0)), y)


func _seen(id: Variant) -> Variant: return f.foes.seen.get(id)


## What streams while a power lasts.
func tick(dt: float) -> void:
	if dt <= 0.0: return
	for e in Lane.alive(s):
		var m = _seen(e.id)
		if m == null: continue
		if e.has("dash"):
			for i in Drops.many(70.0, dt): f.drops.cloud(m.at + Drops.about(7, 4), Drops.about(14, 10), randf_range(0.5, 1.1), randf_range(5, 10), 12.0,
				_dust())
		if e.has("mends"): for i in Drops.many(5.0, dt): f.drops.drop(m.at + Drops.about(6, 8), Drops.about(5, 12), 0.5, 1.2, 0.0, 1.0, Drops.SNOW)
		if e.get("ploughs"):
			for i in Drops.many(60.0, dt):
				f.drops.drop(m.at + Drops.about(9, 3), Vector2(randf_range(-40, 40), randf_range(-70, -20)), 0.6, randf_range(1.4, 3.0), 240.0, 1.0,
					Drops.EARTH)
	if s.beam != null:
		var x := FieldBosses._across(Vulkrave.beam_x(s))
		for i in Drops.many(60.0, dt): f.drops.drop(Vector2(x + randf_range(-9, 9), randf_range(0, 320)), Vector2(0, randf_range(-34, -12)), 0.7, 1.1,
			0.0, 2.0, Drops.FIRE)


func _dust() -> int: return Drops.EARTH if s.realm < 3.0 else Drops.SNOW


# ---------------- what happened ----------------
func happen(ev: Dictionary) -> void:
	var m = _seen(ev.get("id"))
	var at: Vector2 = m.at if m else f.pad_art(int(ev.pad)) if ev.has("pad") else Vector2(130, 170)
	var mid: Vector2 = at - Vector2(0, (m.tall * 0.55) if m else 10.0)
	match int(s.realm):
		1: _desert(ev, m, at, mid)
		2: _harvest(ev, m, at, mid)
		3: _mine(ev, m, at, mid)
	match ev.e:
		"trip":
			f.effects.word(mid, "Tripped!", Look.GOLD)
			f.effects.puff(at, 30)
			f.effects.shake(0.8)
		"glass": _shards(f.placed(ev), 16, 0.7)
		"snowall":
			for i in 70: f.drops.cloud(Vector2(randf_range(0, 260), randf_range(0, 300)), Vector2(randf_range(-20, 20), 40), randf_range(0.8, 1.6), 9.0,
				9.0, Drops.SNOW)
		"pulledup":
			f.effects.word(mid, "Pulled back up", Look.GOLD)
			f.effects.flash(mid, 30.0, 0.4, Look.GOLD)
		"crowback": _crows(Vector2(130, 330), 3)
		"twice": f.effects.word(Vector2(130, 150), "Twice!", Look.GOLD)


func _desert(ev: Dictionary, m: Variant, at: Vector2, mid: Vector2) -> void:
	match ev.e:
		"dash": f.effects.shake(0.5)
		"jam": for i in 14: f.drops.cloud(at + Drops.about(10, 8), Drops.about(12, 14), randf_range(0.5, 1.0), randf_range(4, 9), 9.0, Drops.EARTH)
		"shed":
			_shards(mid, 60, 1.3)
			f.effects.word(mid, "Falls apart", Look.CORAL)
			f.effects.shake(0.6)
		"mend":
			f.effects.flash(mid, 34.0, 0.4, GLASS)
			f.effects.word(mid, "Mended", Look.CORAL)
		"mirror":
			f.effects.flash(mid, 40.0, 0.35, GLASS)
			f.effects.ring(at, Vector2(34, 22), 0.5, GLASS)
		"crack":
			_shards(mid, 70 if ev.last else 34, 1.2)
			f.effects.word(mid, "The mirror breaks!" if ev.last else "Crack!", Look.GOLD)
			f.effects.shake(0.9 if ev.last else 0.5)
		"stung":
			var to := f.pad_art(int(ev.pad)) - Vector2(0, 10)
			f.effects.marks.append({ "kind": "glint", "at": mid, "to": to, "t": 0.0, "life": 0.22 })
			f.effects.flash(to, 11.0, 0.2, Look.CORAL)
		"bite":
			var on: Vector2 = f.pad_art(int(ev.pad)) if ev.has("pad") else f.hero.place()
			f.effects.marks.append({ "kind": "claws", "at": on - Vector2(0, 10), "t": 0.0, "life": 0.4 })
			f.effects.shake(0.5)
		"heatwave":
			var pad := f.pad_art(int(ev.pad))
			f.effects.flash(pad, 40.0, 0.5, SUN)
			for i in 50: f.drops.drop(pad + Drops.about(10, 8), Vector2(randf_range(-30, 30), randf_range(-60, 40)), randf_range(0.5, 1.0),
				randf_range(1.2, 2.6), -20.0, 1.6, Drops.FIRE)
			f.effects.word(pad - Vector2(0, 12), "%s is red hot" % ev.name, Look.CORAL)
			f.effects.marks.append({ "kind": "comet", "at": pad, "to": HAND, "t": 0.0, "life": 0.5 })
			if m: _rays(m, 0.7)
		"noon": f.effects.shake(0.3)
		"scorch": f.effects.word(Vector2(130, 300), "%s is burnt" % ev.name, Look.CORAL)


func _harvest(ev: Dictionary, m: Variant, at: Vector2, mid: Vector2) -> void:
	match ev.e:
		"charge": f.effects.shake(0.5)
		"toss":
			var from := f.pad_art(int(ev.pad))
			f.effects.puff(from, 26)
			f.effects.shake(1.0)
			f.effects.word(from - Vector2(0, 14), "%s is tossed" % ev.name, Look.CORAL)
			if ev.to >= 0: f.bosses.flying[int(ev.to)] = true
			f.bosses.throws(ev.of, from, f.pad_art(int(ev.to)) if ev.to >= 0 else HAND, int(ev.to))
		"rage":
			f.effects.word(mid, "Furious!", Look.CORAL)
			f.bosses._rings(at, 3, Vector2(30, 20), 0.7, Look.CORAL)
		"crow": f.effects.marks.append({ "kind": "crow", "at": mid, "to": HAND, "t": 0.0, "life": 0.6 })
		"crowoff": _crows(HAND - Vector2(0, 14), 1)
		"plough":
			f.effects.puff(at, 30)
			f.effects.shake(0.6)
		"tear":
			var pad := f.pad_art(int(ev.pad))
			for i in 60: f.drops.drop(pad + Drops.about(9, 5), Vector2(randf_range(-70, 70), randf_range(-160, -40)), randf_range(0.5, 1.0),
				randf_range(1.6, 3.4), 280.0, 1.0, Drops.EARTH)
			f.effects.flash(pad, 34.0, 0.35, SUN)
			f.effects.word(pad - Vector2(0, 14), "%s is torn out" % ev.name, Look.CORAL)
			f.effects.shake(1.0)
		"sack": f.effects.marks.append({ "kind": "gem", "at": Vector2(40, 345), "to": mid, "t": 0.0, "life": 0.55 })
		"spill":
			f.effects.word(mid, "+%s mana" % J.s(ev.n), Look.GOLD)
			for i in int(ev.n): f.effects.marks.append({ "kind": "gem", "at": mid, "to": Vector2(40, 345), "t": -0.08 * i, "life": 0.55 })
		"hedgeup": _leaves(_at(m.e if m else {}, ev.y), 34, 1.0)
		"hedgecut":
			for on in f.across(ev.y): _leaves(on[0], 44, 1.3)
			f.effects.word(f.across(ev.y)[0][0] if f.across(ev.y) else mid, "Cut down", Look.GOLD)
		"step":
			for y in [ev.from, ev.to]: _leaves(_at(m.e if m else {}, y), 40, 1.2)
			f.effects.word(mid, "He heals", Look.CORAL)
		"shell":
			for y in ev.ys: for on in f.across(y): f.effects.marks.append({ "kind": "leafball", "at": on[0], "id": ev.id, "t": 0.0, "life": 0.5 })
			f.effects.shake(0.5)
		"prick": f.effects.marks.append({ "kind": "thorn", "at": mid, "to": f.pad_art(int(ev.pad)) - Vector2(0, 8), "t": 0.0, "life": 0.2 })


func _mine(ev: Dictionary, m: Variant, at: Vector2, mid: Vector2) -> void:
	match ev.e:
		"lift":
			f.effects.flash(mid, 34.0, 0.5, LAMP)
			f.effects.puff(at, 18)
		"locked":
			f.effects.word(mid, "Your hero is locked in", Look.CORAL)
			f.effects.shake(0.6)
		"slide":
			var from := 0.0 if ev.side < 0.0 else 130.0
			for i in 170: f.drops.cloud(Vector2(from + randf_range(0, 130), randf_range(-20, 270)), Vector2(ev.side * 26.0 + randf_range(-12, 12),
				randf_range(40, 130)),
				randf_range(0.6, 1.5), randf_range(9, 20), 14.0, Drops.SNOW)
			f.effects.shake(1.2)
		"collapse":
			for i in 80: f.drops.cloud(mid + Drops.about(16, 14), Vector2.from_angle(randf() * TAU) * randf_range(10, 70), randf_range(0.6, 1.4),
				randf_range(7, 14), 12.0, Drops.SNOW)
			f.effects.word(mid, "Buried!", Look.GOLD)
			f.effects.shake(1.0)
		"shaft":
			f.effects.puff(_at(m.e if m else {}, ev.y), 40)
			f.effects.shake(0.8)
		"ring": _rung[ev.id] = [f.now, 1]
		"shaftdown":
			_rung[ev.id] = [f.now, 2]
			f.bosses.sinks(ev.of, f.pad_art(int(ev.pad)), true)
			f.effects.puff(f.pad_art(int(ev.pad)), 24)
			f.effects.word(f.pad_art(int(ev.pad)) - Vector2(0, 14), "%s goes down" % ev.name, Look.CORAL)
			f.effects.shake(0.9)
		"whistle":
			f.bosses._rings(mid, 6, Vector2(60, 60), 1.0, Color.WHITE)
			f.effects.shake(0.4)


func _shards(at: Vector2, n: int, much: float) -> void:
	for i in n: f.drops.drop(at + Drops.about(8, 8), Vector2(randf_range(-90, 90), randf_range(-130, 30)) * much, randf_range(0.4, 0.9), randf_range(1.0,
		2.6), 260.0, 1.7, Drops.SNOW)
	f.effects.flash(at, 26.0 * much, 0.25, GLASS)


func _leaves(at: Vector2, n: int, much: float) -> void:
	for i in n: f.drops.drop(at + Drops.about(16, 7), Vector2(randf_range(-50, 50), randf_range(-90, -10)) * much, randf_range(0.5, 1.2), randf_range(1.4,
		2.8), 110.0, 1.6, Drops.EARTH)


func _crows(at: Vector2, n: int) -> void:
	for i in n: f.effects.marks.append({ "kind": "crow", "at": at, "to": Vector2(randf_range(-30, 290), -20), "t": -0.1 * i, "life": 1.1 })


func _rays(m: Dictionary, life: float) -> void:
	f.effects.marks.append({ "kind": "rays", "at": m.at - Vector2(0, m.tall * 0.7), "t": 0.0, "life": life })


## Each boss falls in its own way (FieldBosses.falls).
func falls(name: String, at: Vector2, tall: float) -> void:
	var mid := at - Vector2(0, tall * 0.4)
	match name:
		"Sirocco", "Sirocco's Pack":
			for i in 60: f.drops.cloud(mid + Drops.about(10, 8), Vector2.from_angle(randf() * TAU) * randf_range(20, 110), randf_range(0.7, 1.4),
				randf_range(5, 12), 10.0, Drops.EARTH)
		"Shardmaw", "Vitrex": for i in 3: _shards(mid, 60, 1.0 + 0.4 * i)
		"Solmara":
			f.bosses._rings(at, 6, Vector2(56, 36), 1.1, SUN)
			for i in 150: f.drops.drop(mid, Vector2.from_angle(randf() * TAU) * randf_range(40, 190), randf_range(0.7, 1.5), randf_range(1.4, 3.0), 0.0,
				2.6, Drops.FIRE)
		"The Tattered Man": _crows(mid, 14)
		"The Yoke", "Coulter the Ploughman", "The Gleaners": for i in 70: f.drops.drop(mid + Drops.about(12, 10),
			Vector2(randf_range(-90, 90), randf_range(-140, -10)), randf_range(0.6, 1.2), randf_range(1.6, 3.4), 260.0, 1.2, Drops.EARTH)
		"The Hayward":
			f.bosses._rings(at, 5, Vector2(52, 34), 1.1, LEAF)
			for i in 4: _leaves(mid + Drops.about(16, 14), 45, 1.2 + 0.4 * i)
		"The Drift": for i in 130: f.drops.cloud(mid + Drops.about(20, 16), Vector2.from_angle(randf() * TAU) * randf_range(10, 120), randf_range(0.8,
			1.9), randf_range(9, 20), 12.0, Drops.SNOW)
		"The Cage", "Auger", "The Day Shift": for i in 80: f.drops.drop(mid + Drops.about(12, 12),
			Vector2(randf_range(-120, 120), randf_range(-160, 0)), randf_range(0.6, 1.3), randf_range(1.4, 3.2), 300.0, 1.3, Drops.STONE)
		"The Pitreeve":
			f.bosses._rings(mid, 7, Vector2(50, 50), 1.4, LAMP)
			for i in 90: f.drops.drop(mid + Drops.about(14, 16), Vector2(randf_range(-110, 110), randf_range(-170, 0)), 1.2, randf_range(1.6, 3.4), 300.0,
				1.3, Drops.STONE)


# ---------------- on the ground ----------------
func draw_marks() -> void:
	for h in s.hedges: for on in f.across(h.y):
		f.glow(on[0], 40.0, Color(LEAF, 0.45 + 0.2 * Field.beat()), f.under)
		f.oval(f.under, on[0], Vector2(28, 14), Color(LEAF, 0.8), 1.6, true)
	for h in s.shafts: _shaft(_at({ "path": h.path }, h.y), clampf((s.t - h.at) / 0.5, 0.0, 1.0))
	for e in Lane.alive(s):
		var m = _seen(e.id)
		if m == null: continue
		if e.has("mends"): _thread(e, m)
		if e.has("wind"): _winds(e, _wound(e))


## How far a boss is with what it gets ready for, 0 to 1.
func _wound(e: Dictionary) -> float: return clampf(1.0 - (e.windTo - s.t) / Bosses.power(e).wind, 0.0, 1.0)


func _winds(e: Dictionary, part: float) -> void:
	match e.wind:
		"dash": _chevrons(e, e.y, maxf(4.0, e.y - Vulkrave.RUSH), part, SAND)
		"charge": if e.get("mark", -1.0) >= 0.0: _chevrons(e, e.y, Lane.stop_of(s, e.mark), part, FieldBosses.WARN)
		"plough": _chevrons(e, e.y, maxf(4.0, e.y - 16.0), part, Color("8a6236"))
		"pounce": if e.get("prey") == "hero": f.oval(f.under, f.hero.place(), Vector2(17, 11) * (2.1 - 1.1 * part), Color(FieldBosses.WARN,
			0.4 + 0.6 * part), 1.7)
		"noon":
			for i in 4:
				var u := fmod(f.now * 0.7 + i * 0.25, 1.0)
				f.under.draw_rect(Rect2(u * 70.0 - 20.0, 0, 12, 353), Color(SUN, 0.20 * part * (1.0 - u)))
		"hedge": for on in f.across(maxf(5.0, e.y - Thornmarch.AHEAD)):
			f.oval(f.under, on[0], Vector2(26, 13) * (0.5 + 0.5 * part), Color(LEAF, 0.35 * part + 0.15))
			f.oval(f.under, on[0], Vector2(28, 14), Color(LEAF, 0.9), 1.6, true)
		"step":
			var to = J.reduce(s.hedges, null, func(a, h): return h if a == null or h.y < a.y else a)
			if to != null: for on in f.across(to.y): f.oval(f.under, on[0], Vector2(26, 14) * (1.8 - 0.8 * part), Color(FieldBosses.WARN,
				0.4 + 0.6 * part), 1.7)
		"slide":
			var from: float = 0.0 if e.side < 0.0 else 130.0
			var snow := Color(0.80, 0.92, 1.0, 0.10 + 0.22 * part * Field.beat())
			var edge := from + (155.0 if e.side < 0.0 else -25.0)  # fades out over the middle of the map
			var out := 0.0 if e.side < 0.0 else 260.0
			f.under.draw_polygon(PackedVector2Array([Vector2(out, 0), Vector2(edge, 0), Vector2(edge, 353), Vector2(out, 353)]),
				PackedColorArray([snow, Color(snow, 0.0), Color(snow, 0.0), snow]))
			for i in 9:
				var u := fmod(f.now * 0.9 + i * 0.37, 1.0)
				var p := Vector2(from + 8.0 + fmod(i * 47.0, 116.0), u * 330.0)
				f.under.draw_line(p, p + Vector2(e.side * 5.0, 17.0), Color(1, 1, 1, 0.55 * part * sin(u * PI)), 1.6, true)
		"drill": _shaft(_at(e, maxf(22.0, e.y - Pit.DRILLS)), 0.35 * part)
		"two": if e.get("mark", -1.0) >= 0.0: _hole(f.pad_art(int(e.mark)), 0.35 + 0.65 * part)


## Arrows along the road, brighter the sooner it runs there.
func _chevrons(e: Dictionary, from: float, to: float, part: float, c: Color) -> void:
	var n := maxi(2, int((from - to) / 4.5))
	for i in n:
		var u := (i + 0.5) / n
		var at := _at(e, lerpf(from, to, u))
		var way := (_at(e, lerpf(from, to, u) - 0.8) - at).normalized()
		var side := way.orthogonal() * 8.5
		var lit := 0.25 + 0.75 * maxf(0.0, cos((u - f.now * 1.6) * TAU)) * part
		f.under.draw_polyline(PackedVector2Array([at - way * 4.0 + side, at + way * 3.0, at - way * 4.0 - side]), Color(c, lit), 3.0, true)


## From a chunk back to the boss it belongs to.
func _thread(e: Dictionary, m: Dictionary) -> void:
	var to = _seen(e.to)
	if to == null: return
	f.under.draw_dashed_line(m.at, to.at, Color(GLASS, 0.75), 1.2, 4.0, true)
	f.oval(f.under, m.at, Vector2(12, 8), Color(GLASS, 0.35 + 0.35 * Field.beat()))


func _hole(at: Vector2, much: float) -> void:
	f.oval(f.under, at, Vector2(22, 14.5) * much, Color(0.02, 0.03, 0.05, 0.92))
	f.oval(f.under, at, Vector2(22, 14.5) * much, Color(LAMP, 0.55), 1.4)


## A shaft of Auger's: a black hole with beams around, and a lamp down there.
func _shaft(at: Vector2, much: float) -> void:
	if much <= 0.0: return
	_hole(at, much * 1.1)
	f.glow(at + Vector2(0, 3), 15.0 * much, Color(LAMP, 0.35 + 0.15 * Field.beat()), f.under)
	if much < 0.6: return
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var p := at + Vector2.from_angle(a) * Vector2(23, 15) * much
		f.under.draw_line(p - Vector2.from_angle(a + PI / 2) * 6.0, p + Vector2.from_angle(a + PI / 2) * 6.0, Color("3b2a1c"), 4.0, true)
		f.under.draw_line(p - Vector2.from_angle(a + PI / 2) * 5.0, p + Vector2.from_angle(a + PI / 2) * 5.0, Color("8a623c"), 2.0, true)


# ---------------- over all that stands ----------------
func draw() -> void:
	for e in Lane.alive(s):
		var m = _seen(e.id)
		if m == null or not e.get("boss"): continue
		if e.get("wind") in ["heat", "mask"]: _rays_at(m.at - Vector2(0, m.tall * 0.7), _wound(e), 0.6)
		if e.has("mirrorTo"): _mirror(e, m)
		if e.get("sack"): _sack(e, m)
		if e.has("shellTo"): _shell(e, m)
		if e.boss == "The Tattered Man": _circling(m)
		if e.boss == "The Pitreeve": _bell(e, m)
		if e.boss == "The Cage" and Pit.locked(s) and s.hero.get("lockedBy") == e.id: _bars(m)
		if e.get("down") != null: _rope(e, m)
	if s.beam != null: _beam(FieldBosses._across(Vulkrave.beam_x(s)))
	for x in f.effects.marks: if x.t >= 0.0: _flies(x, x.t / x.life)


## What flies from here to there.
func _flies(x: Dictionary, t: float) -> void:
	match x.kind:
		"glint", "thorn":
			var c := GLASS if x.kind == "glint" else LEAF
			f.air.draw_line(x.at.lerp(x.to, maxf(0.0, t - 0.45)), x.at.lerp(x.to, minf(1.0, t + 0.2)), Color(c, 0.95), 1.8, true)
		"claws":
			for i in 3:
				var from: Vector2 = x.at + Vector2(-8 + i * 7, -10)
				f.air.draw_line(from, from + Vector2(5, 20) * minf(1.0, t * 3.0), Color(1.0, 0.92, 0.86, 1.0 - t), 2.2, true)
		"comet":
			var at: Vector2 = x.at.lerp(x.to, t * t)
			for i in 7: f.glow(x.at.lerp(x.to, maxf(0.0, t - i * 0.04) ** 2.0), 15.0 - i * 1.7, Color(1.0, 0.55, 0.2, 0.6 - i * 0.07))
			f.glow(at, 9.0, Color.WHITE)
		"gem":
			var at: Vector2 = x.at.lerp(x.to, smoothstep(0.0, 1.0, t)) - Vector2(0, sin(PI * t) * 26.0)
			f.glow(at, 9.0, Color(Look.GOLD, 0.5))
			_gem(at, 5.0)
		"crow": crow(f.air, x.at.lerp(x.to, t) - Vector2(0, sin(PI * t) * 24.0), 7.0, f.now * 16.0 + x.life * 9.0, signf(x.to.x - x.at.x))
		"leafball": if _seen(x.id): f.glow(x.at.lerp(_seen(x.id).at - Vector2(0, 14), t * t), 16.0, Color(LEAF, 0.85))
		"rays": _rays_at(x.at, 1.0, 1.0 - t)


func _gem(at: Vector2, r: float) -> void:
	f.air.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.75, 0), at + Vector2(0, r), at + Vector2(-r * 0.75, 0)]), Look.GOLD)
	f.air.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r * 0.75, 0), at]), Color(1.0, 0.95, 0.75))


## A crow in flight, whose wing isn't seen when it is edge-on (a flat shape can't be drawn), or with `flap` under 0 one that sits. Also drawn on cards (CardFace).
static func crow(on: CanvasItem, at: Vector2, r: float, flap: float, way := 1.0) -> void:
	var dark := Color(0.06, 0.06, 0.09)
	var wing := sin(flap) if flap >= 0.0 else -0.35
	var put := func(points: Array) -> PackedVector2Array: return PackedVector2Array(points.map(func(p): return at + Vector2(p.x * way, p.y) * r))
	on.draw_colored_polygon(put.call([Vector2(-1.5, 0.3), Vector2(-0.4, -0.35), Vector2(0.55, -0.35), Vector2(0.8, 0.1), Vector2(0.1, 0.45)]), dark)
	on.draw_circle(at + Vector2(0.75 * way, -0.3) * r, 0.4 * r, dark, true, -1.0, true)
	on.draw_colored_polygon(put.call([Vector2(1.05, -0.42), Vector2(1.65, -0.15), Vector2(1.05, -0.08)]), Color("c98a2e"))
	if flap >= 0.0:
		var up: PackedVector2Array = put.call([Vector2(-0.55, -0.1), Vector2(0.45, -0.1), Vector2(-0.1, -1.7 * wing), Vector2(-1.1, -1.5 * wing)])
		if absf(wing - 0.063) > 0.03: on.draw_colored_polygon(up, Color(0.13, 0.13, 0.18))
	else: on.draw_colored_polygon(put.call([Vector2(-1.35, 0.3), Vector2(-0.2, -0.25), Vector2(0.4, 0.05), Vector2(-0.3, 0.35)]), Color(0.15, 0.15, 0.21))
	on.draw_circle(at + Vector2(0.85 * way, -0.36) * r, 0.11 * r, Color("ffb648"), true, -1.0, true)


func _circling(m: Dictionary) -> void:
	for i in 4:
		var a: float = f.now * 1.7 + i * TAU / 4.0
		crow(f.air, m.at + Vector2(cos(a) * 27.0, -m.tall * 0.75 + sin(a) * 8.0), 4.6, f.now * 11.0 + i * 1.7, -signf(sin(a)))


## The raised mirror: a bright oval before him, light that runs over it, and every crack it has.
func _mirror(e: Dictionary, m: Dictionary) -> void:
	var at: Vector2 = m.at + Vector2(sin(m.heading) * m.tall * 0.16, -m.tall * 0.42)
	var r := Vector2(m.tall * 0.30, m.tall * 0.42)
	f.glow(at, r.y * 1.7, Color(GLASS, 0.45))
	f.oval(f.air, at, r, Color(0.55, 0.80, 0.90, 0.55))
	f.oval(f.air, at, r, Color(0.94, 1.0, 1.0, 0.95), 2.4)
	var u := fmod(f.now * 0.9, 1.4) - 0.2
	for i in 2:
		var x := lerpf(-1.0, 1.0, u + i * 0.14)
		if absf(x) >= 0.96: continue
		var high := sqrt(1.0 - x * x) * r.y
		f.air.draw_line(at + Vector2(x * r.x, -high), at + Vector2(x * r.x, high), Color(1, 1, 1, 0.65 - 0.3 * i), 3.4 - i * 1.6, true)
	for k in int(e.get("cracks", 0.0)):
		var from := at + Vector2.from_angle(1.1 + k * 2.3) * r * 0.25
		for i in 6:
			var way := Vector2.from_angle(k * 2.0 + i * TAU / 6.0)
			f.air.draw_polyline(PackedVector2Array([from, from + way * r * 0.3 + way.orthogonal() * 2.0, from + way * r * 0.55]), Color(0.1, 0.2, 0.28,
				0.9), 1.2, true)


## The beam of the sun, and a roof over whoever stands in the shade.
func _beam(x: float) -> void:
	for its in [[17.0, Color(1.0, 0.72, 0.30, 0.42)], [7.0, Color(1.0, 0.93, 0.70, 0.75)]]:
		for side in [-1.0, 1.0]:
			var none := Color(its[1], 0.0)
			f.air.draw_polygon(PackedVector2Array([Vector2(x, -10), Vector2(x + side * its[0], -10), Vector2(x + side * its[0], 330), Vector2(x, 330)]),
				PackedColorArray([its[1], none, none, its[1]]))
	for p in Lane.turrets(s):
		if not Vulkrave.shaded(s, p[1]): continue
		var at := f.pad_art(p[1]) - Vector2(0, 30)
		f.air.draw_arc(at + Vector2(0, 5), 9.0, PI, TAU, 14, Color(0.72, 0.86, 0.92, 0.9), 2.4, true)


func _rays_at(at: Vector2, part: float, strong: float) -> void:
	f.glow(at, 46.0 * part, Color(SUN, 0.75 * strong))
	for i in 12:
		var a := TAU * i / 12.0 + f.now * 0.5
		f.air.draw_line(at + Vector2.from_angle(a) * 14.0, at + Vector2.from_angle(a) * (18.0 + 22.0 * part), Color(SUN, 0.75 * strong * part), 2.2, true)


## A sack over the shoulder, and how many crystals are in it.
func _sack(e: Dictionary, m: Dictionary) -> void:
	var at: Vector2 = m.at - Vector2(0, m.tall * 0.95)
	f.air.draw_circle(at, 7.5, Color("3a2a1a"), true, -1.0, true)
	f.air.draw_circle(at, 6.4, Color("a37a48"), true, -1.0, true)
	f.air.draw_line(at + Vector2(-3, -6), at + Vector2(3, -6), Color("e9c98d"), 2.0, true)
	for i in mini(3, int(e.sack)): _gem(at + Vector2(-3.4 + i * 3.4, 0.5), 3.2)


## A coat of thorns.
func _shell(e: Dictionary, m: Dictionary) -> void:
	var mid: Vector2 = m.at - Vector2(0, m.tall * 0.42)
	var r := Vector2(m.tall * 0.42, m.tall * 0.50)
	f.glow(mid, r.y * 1.3, Color(LEAF, 0.28 + 0.12 * Field.beat()))
	var n := 14 + int(e.shell) * 6
	for i in n:
		var a := TAU * i / n + sin(f.now * 0.6) * 0.2
		var from := mid + Vector2.from_angle(a) * r
		var out := Vector2.from_angle(a + 0.35)
		f.air.draw_colored_polygon(PackedVector2Array([from - out.orthogonal() * 1.9, from + out * (9.0 + 3.0 * sin(i * 2.4)),
			from + out.orthogonal() * 1.9]), Color("55702f"))
		f.air.draw_line(from, from + out * 7.0, Color(LEAF, 0.9), 0.8, true)
	for k in 2: f.oval(f.air, mid, r * (1.0 - 0.07 * k), Color([Color("3c5222"), Color("6f8c3c")][k], 0.85), 2.6 - k)


## His bell swings over him while he rings, once or twice.
func _bell(e: Dictionary, m: Dictionary) -> void:
	var since: float = f.now - _rung.get(e.id, [-9.0, 1])[0]
	var many: int = _rung.get(e.id, [-9.0, 1])[1]
	var winds: bool = e.has("wind") and e.wind != "shift"
	if not winds and since > 1.4: return
	var at: Vector2 = m.at - Vector2(0, m.tall + 9.0)
	var turn := sin(f.now * (9.0 if since < 1.4 else 4.0)) * (0.6 if since < 1.4 else 0.25)
	f.glow(at, 20.0, Color(LAMP, 0.5))
	f.air.draw_set_transform(at, turn)
	for its in [[Color("2b1c0c"), 1.18], [Color("d59a3a"), 1.0]]:
		var k: float = its[1]
		f.air.draw_colored_polygon(PackedVector2Array([Vector2(-3, -7) * k, Vector2(3, -7) * k, Vector2(5, 1) * k, Vector2(8, 6) * k, Vector2(-8, 6) * k,
			Vector2(-5, 1) * k]), its[0])
	f.air.draw_line(Vector2(-2, -4), Vector2(-3.4, 3), Color("ffe2a0"), 1.6, true)
	f.air.draw_circle(Vector2(sin(f.now * 9.0) * 2.0, 8), 2.0, Color("2b1c0c"), true, -1.0, true)
	f.air.draw_set_transform(Vector2.ZERO)
	for i in 2 if e.get("wind") == "two" or many == 2 and since < 1.4 else 1:
		var u := fmod(f.now * 1.2 + i * 0.25, 1.0)
		f.air.draw_arc(at, 10.0 + u * 26.0, 0, TAU, 32, Color(LAMP, 0.7 * (1.0 - u)), 1.8, true)


## The hero's light behind the bars of The Cage.
func _bars(m: Dictionary) -> void:
	var mid: Vector2 = m.at - Vector2(0, m.tall * 0.42)
	f.glow(mid, 24.0, Color(Look.GOLD, 0.6 + 0.3 * Field.beat()))
	f.glow(mid, 8.0, Color.WHITE)
	for i in 5:
		var x := (i - 2) * 6.0
		f.air.draw_line(mid + Vector2(x, -17), mid + Vector2(x, 17), Color(0.06, 0.07, 0.09), 3.4, true)
		f.air.draw_line(mid + Vector2(x - 0.4, -17), mid + Vector2(x - 0.4, 17), FieldBosses.IRON, 1.5, true)
	for y in [-17.0, 17.0]: f.air.draw_line(mid + Vector2(-15, y), mid + Vector2(15, y), Color(0.10, 0.11, 0.14), 3.6, true)


## The others hold the rope of the one who lies there, and it gets tighter.
func _rope(e: Dictionary, m: Dictionary) -> void:
	var part := clampf((s.t - e.down) / Coldharrow.PULLED, 0.0, 1.0)
	for x in Lane.alive(s):
		var o = _seen(x.id)
		if o == null or x.get("boss") != e.boss or x.get("down") != null: continue
		var from: Vector2 = o.at - Vector2(0, o.tall * 0.4)
		var line := PackedVector2Array()
		for i in 13: line.append(from.lerp(m.at - Vector2(0, 4), i / 12.0) + Vector2(0, sin(PI * i / 12.0) * 22.0 * (1.0 - part)))
		f.air.draw_polyline(line, Color("2a1d12"), 3.4, true)
		f.air.draw_polyline(line, Color("c9a267").lerp(Look.CORAL, part * 0.6), 1.7, true)
	f.air.draw_arc(m.at, 15.0, -PI / 2, -PI / 2 + TAU * part, 32, Look.CORAL, 2.0, true)
