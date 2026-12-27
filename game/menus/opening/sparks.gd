class_name Sparks
extends Control
## Points of light, rings and glows over an opening. Light only swells once and fades, it never flickers.

const MOST := 300

static var _dot: GradientTexture2D
var _all: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _glows: Array[Dictionary] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	material = CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	if _dot: return
	var g := Gradient.new()
	g.offsets = [0.0, 0.18, 0.45, 1.0]
	g.colors = [Color.WHITE, Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)]
	_dot = GradientTexture2D.new()
	_dot.gradient = g
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = 128
	_dot.height = 128


func _add(at: Vector2, v: Vector2, color: Color, wide: float, life: float, fall := 0.0, drag := 1.0, to: Variant = null) -> void:
	if _all.size() < MOST: _all.append({ "at": at, "from": at, "v": v, "c": color, "w": wide, "t": 0.0, "life": life, "fall": fall, "drag": drag, "to": to })


## Flies apart from a point. `flat` keeps most of it to the sides and up.
func burst(at: Vector2, n: int, color: Color, speed := 1500.0, room := Vector2.ZERO) -> void:
	for i in n:
		var way := Vector2.from_angle(randf() * TAU)
		var hot := color.lerp(Color.WHITE, randf() * 0.6)
		var from := at + way * room * 0.5 * randf_range(0.7, 1.0)
		_add(from, way * speed * (0.15 + 0.85 * randf() * randf()), hot, randf_range(14.0, 44.0), randf_range(0.6, 1.5), 700.0, 2.6)


## Drawn in towards a point, over `time` seconds.
func gather(at: Vector2, n: int, color: Color, reach: float, time: float) -> void:
	for i in n:
		var from := at + Vector2.from_angle(randf() * TAU) * reach * randf_range(0.7, 1.25)
		var hot := color.lerp(Color.WHITE, randf() * 0.4)
		_add(from, Vector2.ZERO, hot, randf_range(14.0, 34.0), time * randf_range(0.55, 1.0), 0.0, 0.0, at)


## One slow ember that rises.
func ember(color: Color) -> void:
	var from := Vector2(randf() * size.x, size.y * randf_range(0.35, 1.05))
	var up := Vector2(randf_range(-40, 40), randf_range(-150, -60))
	_add(from, up, Color(color, 0.5), randf_range(8.0, 20.0), randf_range(2.0, 4.0), 0.0, 0.0)


func ring(at: Vector2, color: Color, reach: float, life := 0.7, late := 0.0) -> void:
	_rings.append({ "at": at, "c": color, "r": reach, "t": -late, "life": life })


func glow(at: Vector2, color: Color, reach: float, life := 0.8) -> void:
	_glows.append({ "at": at, "c": color, "r": reach, "t": 0.0, "life": life })


func step(dt: float) -> void:
	for m in _all:
		m.t += dt
		if m.to != null: m.at = m.from.lerp(m.to, pow(minf(m.t / m.life, 1.0), 2.4))
		else:
			m.v = m.v * exp(-m.drag * dt) + Vector2(0, m.fall * dt)
			m.at += m.v * dt
	for m in _rings + _glows: m.t += dt
	for list in [_all, _rings, _glows]:
		for i in range(list.size() - 1, -1, -1): if list[i].t >= list[i].life: list.remove_at(i)
	queue_redraw()


func _draw() -> void:
	for g in _glows:
		var k: float = g.t / g.life
		var r: float = g.r * (0.7 + 0.5 * sqrt(k))
		draw_texture_rect(_dot, Rect2(g.at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(g.c, g.c.a * smoothstep(0.0, 0.08, k) * pow(1.0 - k, 1.6)))
	for g in _rings:
		if g.t < 0.0: continue
		var k: float = g.t / g.life
		draw_arc(g.at, g.r * (0.25 + 0.75 * (1.0 - pow(1.0 - k, 3.0))), 0.0, TAU, 96, Color(g.c, g.c.a * (1.0 - k) * (1.0 - k)), 26.0 * (1.0 - k) + 3.0, true)
	for m in _all:
		var k: float = m.t / m.life
		var fade := smoothstep(0.0, 0.25, k) if m.to != null else 1.0 - k * k
		var way: Vector2 = m.v if m.to == null else (m.to - m.from) * k * 2.0
		var long := clampf(way.length() / 700.0, 0.0, 1.6)
		draw_set_transform(m.at, way.angle(), Vector2(1.0 + long * 1.6, 1.0 - long * 0.25))
		draw_texture_rect(_dot, Rect2(-Vector2(m.w, m.w) * 0.5, Vector2(m.w, m.w)), false, Color(m.c, m.c.a * fade))
	draw_set_transform(Vector2.ZERO)
