class_name Drops
extends MultiMeshInstance2D
## Drops, clouds and impact rings of water, fire, earth or snow, drawn together in one call.

const MAX := 1400
var _p: Array[PackedFloat32Array] = []  ## each: x, y, vx, vy, left, life, size, grow, gravity, stretch, shape, paint
const PAINTS := { "Water": 0, "Fire": 1, "Earth": 2, "Frost": 3 }
var colors := [Color(0.25, 0.78, 0.84), Color(0.80, 0.97, 0.96), Color(1.0, 0.48, 0.14), Color(0.42, 0.34, 0.32), Color(0.50, 0.66, 0.26), Color(0.62, 0.52, 0.38), Color(0.93, 0.97, 1.0), Color(0.80, 0.89, 0.98)]  ## drop and cloud of each paint
var paint := 0  ## what is added next is made of this


func _ready() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	multimesh = MultiMesh.new()
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MAX
	material = ShaderMaterial.new()
	material.shader = preload("res://battle/drops.gdshader")


func count() -> int:
	return _p.size()


func add(at: Vector2, v: Vector2, life: float, size: float, shape := 0, grow := 0.0, gravity := 0.0, stretch := 1.0) -> void:
	if _p.size() < MAX: _p.append(PackedFloat32Array([at.x, at.y, v.x, v.y, life, life, size, grow, gravity, stretch, shape, paint]))


func splash(at: Vector2) -> void:
	for i in 34:
		var a := randf() * TAU
		var s := randf_range(15, 75)
		add(at + Vector2(0, 3), Vector2(cos(a) * s, sin(a) * s * 0.55 - randf_range(35, 130)), randf_range(0.3, 0.65), randf_range(0.6, 1.6), 0, 0.0, 330.0, 2.0)
	for i in 9:
		var a := randf() * TAU
		add(at + Vector2(cos(a) * 3, 4), Vector2(cos(a) * 26, sin(a) * 14 - 8), randf_range(0.35, 0.7), randf_range(3, 6), 1, 12.0)
	add(at + Vector2(0, 8), Vector2.ZERO, 0.5, 5, 2, 36.0)


func jet(at: Vector2, angle: float) -> void:
	for i in 26:
		add(at, Vector2.from_angle(angle + randf_range(-0.42, 0.42)) * randf_range(60, 240), randf_range(0.18, 0.42), randf_range(0.7, 1.7), 0, 0.0, 260.0, 2.4)


func _process(dt: float) -> void:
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
		var tall := size * (0.62 if shape == 0 else 1.0 if shape == 1 else 0.6)
		multimesh.set_instance_transform_2d(n, Transform2D(turn, Vector2(size * p[9], tall), 0.0, Vector2(p[0], p[1])))
		var c: Color = colors[int(p[11]) * 2 + (0 if shape == 0 else 1)]
		c.a = minf(1.0, k * 3.0) if shape == 0 else k * 0.5
		multimesh.set_instance_color(n, c)
		multimesh.set_instance_custom_data(n, Color(shape, 0, 0, 0))
		n += 1
	_p.resize(n)
	multimesh.visible_instance_count = n
