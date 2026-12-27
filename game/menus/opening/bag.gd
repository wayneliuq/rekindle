class_name PackBag
extends Control
## A card pack you can tear open. Its middle is where it stands; `tear` goes from 0 to 1.

const RATIO := 1.52
## The card on the wrapper.
const FACE := { "rising-tide": "The Great Fountain", "firebreak": "Phoenix Rite", "long-furrow": "Elder Hedge", "deep-seam": "Strongroom" }
const LINE := 0.108  ## where it tears, from the top

var tear := 0.0: set = _torn
var light := Color.WHITE  ## what shines out of it
var _body: ColorRect
var _strip: ColorRect
var _leak: ColorRect
var _tint: Color


func _init(theme_: Dictionary, tint: Color, width: float, seed_ := 0.0) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_tint = tint
	size = Vector2(width, width * RATIO)
	pivot_offset = size * 0.5
	_body = _quad(Rect2(0, 0, 1, 1), seed_)
	add_child(_body)
	var name_ := Look.label(theme_.name, int(width * 0.155), Look.PAPER, Look.title)
	name_.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	name_.add_theme_constant_override("shadow_offset_y", int(width * 0.008))
	name_.add_theme_constant_override("shadow_outline_size", int(width * 0.03))
	Look.fit(name_, width * 0.84)
	var count := Look.label("%s cards" % J.s(Meta.PACK_SIZE), int(width * 0.055), Look.PAPER, Look.bold)
	count.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	count.add_theme_constant_override("shadow_outline_size", int(width * 0.02))
	for l in [[name_, 0.21], [count, 0.885]]:
		add_child(l[0])
		l[0].horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l[0].vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l[0].size = Vector2(width, width * 0.2)
		l[0].position = Vector2(0, size.y * l[1] - width * 0.1)


## Middle of the pack on its parent.
func put(at: Vector2) -> void:
	position = at - size * 0.5


func _quad(area: Rect2, seed_: float) -> ColorRect:
	var q := ColorRect.new()
	q.mouse_filter = MOUSE_FILTER_IGNORE
	q.position = area.position * size
	q.size = area.size * size
	var m := ShaderMaterial.new()
	m.shader = preload("res://menus/opening/bag.gdshader")
	var its := { "art": Art.card(FACE.values()[0]), "tint": Vector3(_tint.r, _tint.g, _tint.b), "seed": seed_,
		"area": Vector4(area.position.x, area.position.y, area.size.x, area.size.y) }
	for k in its: m.set_shader_parameter(k, its[k])
	q.material = m
	return q


func face(id: String) -> PackBag:
	_body.material.set_shader_parameter("art", Art.card(FACE.get(id, FACE.values()[0])))
	return self


func _torn(to: float) -> void:
	tear = clampf(to, 0.0, 1.0)
	if tear > 0.0 and not _strip: _start()
	if not _strip: return
	for m in [_body.material, _strip.material, _leak.material]: m.set_shader_parameter("tear", tear * 1.06)


func _start() -> void:
	var rgb := Vector3(light.r, light.g, light.b)
	_strip = _quad(Rect2(0, -0.3, 1, 0.45), _body.material.get_shader_parameter("seed"))
	_strip.material.set_shader_parameter("strip", true)
	_strip.material.set_shader_parameter("art", _body.material.get_shader_parameter("art"))
	_strip.pivot_offset = Vector2(size.x, size.y * 0.35)
	_body.material.set_shader_parameter("cut", true)
	for q in [_body, _strip]: q.material.set_shader_parameter("inside", rgb)
	_leak = ColorRect.new()
	_leak.mouse_filter = MOUSE_FILTER_IGNORE
	_leak.size = Vector2(size.x * 2.0, size.x * 1.5)
	_leak.position = Vector2(-size.x * 0.5, size.y * LINE - _leak.size.y + 4.0)
	_leak.material = ShaderMaterial.new()
	_leak.material.shader = preload("res://menus/opening/leak.gdshader")
	_leak.material.set_shader_parameter("light", rgb)
	_leak.material.set_shader_parameter("from", 0.10)
	_leak.material.set_shader_parameter("to", 0.90)
	add_child(_leak)
	add_child(_strip)


## How bright the light out of the pack is, and the time its rays move by.
func shine(power: float, clock: float) -> void:
	if not _leak: return
	_leak.material.set_shader_parameter("power", power)
	_leak.material.set_shader_parameter("clock", clock)


## The strip comes off and flies away.
func rip(tw: Tween) -> void:
	tw.set_parallel()
	tw.tween_property(_strip, "position", _strip.position + Vector2(size.x * 0.75, -size.x * 0.55), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_strip, "rotation", 1.5, 0.5)
	tw.tween_property(_strip, "modulate:a", 0.0, 0.22).set_delay(0.28)
