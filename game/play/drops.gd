class_name Drops
extends MultiMeshInstance2D
## Drops and clouds of water, fire, earth or snow, drawn together in one call. Each is written down once, when it is made; the graphics chip
## moves it from there (drops.gdshader), so a thousand in the air cost no more than one.

enum { WATER, FIRE, EARTH, SNOW, STONE }  ## what they are made of
const MAX := 1400
var now := 0.0  ## seconds this has run
var last := 0.0  ## when the last of them is gone
var _next := 0  ## the place the next one takes; when all are used, the oldest makes room
var _shown := 0
const PAINTS := { "Water": WATER, "Fire": FIRE, "Earth": EARTH, "Frost": SNOW }
const HUES := [Color("9fe9f2"), Color("ffb066"), Color("d9cf8a"), Color("dcefff")]  ## the light that goes with each paint
## The colour of drops and of clouds, for each paint.
var colors := [Color(0.25, 0.78, 0.84), Color(0.80, 0.97, 0.96), Color(1.0, 0.48, 0.14), Color(0.42, 0.34, 0.32), Color(0.50, 0.66, 0.26),
	Color(0.62, 0.52, 0.38), Color(0.93, 0.97, 1.0), Color(0.80, 0.89, 0.98), Color(0.60, 0.60, 0.62), Color(0.58, 0.55, 0.50)]


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MAX
	multimesh.visible_instance_count = 0
	multimesh.custom_aabb = AABB(Vector3(-200, -200, -1), Vector3(700, 800, 2))  # else it is worked out again for every new drop
	material = ShaderMaterial.new()
	material.shader = preload("res://play/drops.gdshader")
	material.set_shader_parameter("colors", colors.map(func(c: Color): return Vector4(c.r, c.g, c.b, 1.0)))


## A random step at most this far to the side and up or down.
static func about(wide: float, high: float) -> Vector2:
	return Vector2(randf_range(-wide, wide), randf_range(-high, high))


## How many to make in this step to have so many a second, whatever the frame rate.
static func many(a_second: float, dt: float) -> int:
	return floori(a_second * dt + randf())


func drop(at: Vector2, v: Vector2, life: float, size: float, gravity := 0.0, stretch := 1.0, paint := WATER) -> void:
	_add(at, Color(v.x, v.y, gravity, size), Color(now, life, stretch, paint * 2.0))


## A soft round cloud; `grow` is how fast it gets larger.
func cloud(at: Vector2, v: Vector2, life: float, size: float, grow: float, paint := WATER) -> void:
	_add(at, Color(v.x, v.y, grow, size), Color(now, life, 1.0, paint * 2.0 + 1.0))


func _add(at: Vector2, way: Color, its: Color) -> void:
	multimesh.set_instance_transform_2d(_next, Transform2D(0.0, at))
	multimesh.set_instance_color(_next, way)
	multimesh.set_instance_custom_data(_next, its)
	last = maxf(last, now + its.g)
	_next += 1
	if _next > _shown:
		_shown = _next
		multimesh.visible_instance_count = _shown
	if _next == MAX: _next = 0


## Is there any in the air?
func any() -> bool:
	return _shown > 0


## Runs on battle time, so that a trail is as long at every speed.
func tick(dt: float) -> void:
	if _shown == 0: return
	now += dt
	if now >= last:  # all are gone: the clock and the places begin again
		now = 0.0
		last = 0.0
		_next = 0
		_shown = 0
		multimesh.visible_instance_count = 0
	material.set_shader_parameter("now", now)
