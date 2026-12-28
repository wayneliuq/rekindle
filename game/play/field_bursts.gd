class_name FieldBursts
extends FieldPart
## Enemies that were just killed: they light up and swell for a blink, then fly apart in pieces of their own picture. Nothing waits
## for it: to the rules they are gone already.

const HOLD := 0.05  ## seconds in which the enemy swells
const LIFE := 0.6  ## seconds in which its pieces fly, lie and fade
const FAST := 0.3  ## the same while the battle runs faster
const MOST := 24  ## enemies in pieces at once; the rest only leave dust and embers
const PIECES := Vector2i(3, 4)
const BOSS := Vector2i(9, 10)
const FALL := 9.0  ## how fast pieces come down, in heights of the enemy
const WHAT := [Drops.WATER, Drops.FIRE, Drops.EARTH, Drops.SNOW]  ## what flies out of the enemies of each realm

var list: Array[Dictionary] = []


func start() -> void:
	list.clear()


## The enemy that `m` shows flies apart, away from the blow that killed it.
func add(m: Dictionary) -> void:
	var big := Lane.big(m.e) != ""
	var tall: float = m.tall
	var fast: bool = f.pace > 1.5
	var from: Vector2 = m.at - Vector2(0, tall * 0.45)
	var blow: Vector2 = m.get("blow", Vector2.ZERO)
	f.effects.flash(from, tall * 0.8, 0.16, Drops.HUES[WHAT[int(s.realm)]])
	for i in (60 if big else 18):
		var out := Vector2.from_angle(randf() * TAU) * Vector2(1.0, 0.7) + blow * 0.6
		f.drops.drop(from + out * tall * 0.2, out * tall * randf_range(2.0, 5.5) - Vector2(0, tall * 1.6), randf_range(0.3, 0.6),
			randf_range(0.8, 1.9) * (1.5 if big else 1.0), tall * FALL, 1.8, WHAT[int(s.realm)])
	if not m.has("look") or (list.size() >= MOST and not big): return
	list.append({ "at": m.at, "tall": tall, "look": m.look, "t": 0.0, "hold": 0.0 if fast else HOLD * (3.0 if big else 1.0),
		"glow": 0.7 if big else 2.0, "life": FAST if fast and not big else LIFE * (1.6 if big else 1.0),
		"parts": [] if Prefs.v.calm else _break(tall, blow, BOSS if big else PIECES) })


## Runs on the clock on the wall, so that a kill is seen at every speed.
func tick(real: float) -> void:
	for b in list: b.t += real
	list = list.filter(func(b): return b.t < b.hold + b.life)


## Cuts a body into pieces: `was` are the corners of each from the enemy's foot, `mid` its middle, `v` where it flies, `floor` where it
## comes to lie.
static func _break(tall: float, blow: Vector2, many: Vector2i) -> Array:
	var body := Rect2(-tall * 0.6, -tall * 1.12, tall * 1.2, tall * 1.2)
	var cell := body.size / Vector2(many)
	var knots := {}
	for y in many.y + 1:
		for x in many.x + 1:
			var inside := Vector2(0.0 if x in [0, many.x] else 0.3, 0.0 if y in [0, many.y] else 0.3)
			knots[Vector2i(x, y)] = body.position + (Vector2(x, y) + Drops.about(inside.x, inside.y)) * cell
	var out := []
	for y in many.y:
		for x in many.x:
			var was := PackedVector2Array([knots[Vector2i(x, y)], knots[Vector2i(x + 1, y)], knots[Vector2i(x + 1, y + 1)], knots[Vector2i(x, y + 1)]])
			var mid := (was[0] + was[1] + was[2] + was[3]) * 0.25
			var away := (mid - body.get_center()) / tall
			var v := away * randf_range(4.5, 9.0) + blow * randf_range(0.6, 2.0) + Vector2(0, randf_range(-2.6, -1.0))
			out.append({ "was": was, "mid": mid, "v": v * tall, "spin": randf_range(-11.0, 11.0),
				"floor": maxf(mid.y, randf_range(-0.05, 0.22) * tall) })
	return out


func draw() -> void:
	for b in list:
		var look: Dictionary = b.look
		var tint: Color = look.tint
		if b.t < b.hold:
			var t: float = b.t / b.hold
			Art.draw_on(f.air, look.piece, look.frame, b.at, look.k * (1.0 + 0.14 * t), tint * (1.0 + FieldEffects.bright(b.glow * 1.75) * t))
			continue
		var since: float = b.t - b.hold
		var part: float = since / b.life
		tint.a *= 1.0 - smoothstep(0.55, 1.0, part)
		if b.parts.is_empty(): Art.draw_on(f.air, look.piece, look.frame, b.at, look.k, tint)
		else: _draw_parts(b, since, tint * (1.0 + FieldEffects.bright(b.glow) * maxf(0.0, 1.0 - part * 4.0)))


## All pieces of one enemy in one call.
func _draw_parts(b: Dictionary, since: float, tint: Color) -> void:
	var its: Array = Art.frame_of(b.look.piece, b.look.frame, b.look.k)  # the picture, its box from the foot, and its part of the sheet
	if its.is_empty(): return
	var box: Rect2 = its[1]
	var part: Rect2 = its[2]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tris := PackedInt32Array()
	var small: float = 1.0 - 0.45 * since / b.life
	for p in b.parts:
		var mid: Vector2 = p.mid + p.v * since + Vector2(0, 0.5 * FALL * b.tall * since * since)
		var turn: float = p.spin * since
		if mid.y > p.floor: mid.y = p.floor
		var n := pts.size()
		for corner in p.was:
			var q: Vector2 = corner.clamp(box.position, box.end)  # past its edge there is no picture
			pts.append(b.at + mid + (q - p.mid).rotated(turn) * small)
			uvs.append(part.position + (q - box.position) / box.size * part.size)
		tris.append_array([n, n + 1, n + 2, n, n + 2, n + 3])
	RenderingServer.canvas_item_add_triangle_array(f.air.get_canvas_item(), tris, pts, PackedColorArray([tint]), uvs, PackedInt32Array(),
		PackedFloat32Array(), its[0].get_rid())
