class_name Drops
extends MultiMeshInstance2D
## Drops and clouds of water, fire, earth or snow, drawn together in one call.

enum { WATER, FIRE, EARTH, SNOW, STONE }  ## what they are made of
const MAX := 1400
var _p: Array[PackedFloat32Array] = []  ## each: x, y, vx, vy, left, life, size, grow, gravity, stretch, shape, paint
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
	material = ShaderMaterial.new()
	material.shader = preload("res://play/drops.gdshader")


## A random step at most this far to the side and up or down.
static func about(wide: float, high: float) -> Vector2:
	return Vector2(randf_range(-wide, wide), randf_range(-high, high))


## How many to make in this step to have so many a second, whatever the frame rate.
static func many(a_second: float, dt: float) -> int:
	return floori(a_second * dt + randf())


func drop(at: Vector2, v: Vector2, life: float, size: float, gravity := 0.0, stretch := 1.0, paint := WATER) -> void:
	if _p.size() < MAX: _p.append(PackedFloat32Array([at.x, at.y, v.x, v.y, life, life, size, 0.0, gravity, stretch, 0, paint]))


## A soft round cloud; `grow` is how fast it gets larger.
func cloud(at: Vector2, v: Vector2, life: float, size: float, grow: float, paint := WATER) -> void:
	if _p.size() < MAX: _p.append(PackedFloat32Array([at.x, at.y, v.x, v.y, life, life, size, grow, 0.0, 1.0, 1, paint]))


## Runs on battle time, so that a trail is as long at every speed.
func tick(dt: float) -> void:
	var n := 0
	for i in _p.size():
		var p := _p[i]
		p[4] -= dt
		if p[4] <= 0.0: continue
		p[3] += p[8] * dt
		p[0] += p[2] * dt
		p[1] += p[3] * dt
		p[6] += p[7] * dt
		_p[n] = p
		var k := p[4] / p[5]
		var shape := int(p[10])
		var size := p[6] * (0.35 + 0.65 * sqrt(k) if shape == 0 else 1.0)
		var turn := atan2(p[3], p[2]) if shape == 0 else 0.0
		var tall := size * (0.62 if shape == 0 else 1.0)
		multimesh.set_instance_transform_2d(n, Transform2D(turn, Vector2(size * p[9], tall), 0.0, Vector2(p[0], p[1])))
		var c: Color = colors[int(p[11]) * 2 + (0 if shape == 0 else 1)]
		c.a = minf(1.0, k * 3.0) if shape == 0 else k * 0.5
		multimesh.set_instance_color(n, c)
		multimesh.set_instance_custom_data(n, Color(shape, 0, 0, 0))
		n += 1
	_p.resize(n)
	multimesh.visible_instance_count = n
