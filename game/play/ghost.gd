class_name Ghost
extends Foil
## The look of a card that Fades: the card itself is half see-through and comes off in mist at its edges (ghost.gdshader), with a pale glow
## behind it, which is this node. It takes the place of the foil and moves with the same slow light, so reduced motion and the battery
## saver hold it still too.

const ROOM := [0.18, 0.34]  ## of the glow, beside and over the card, in card widths


## The glow for a card of this size.
static func around(size_: Vector2, whole := false) -> Ghost:
	var g := new()
	g.show_behind_parent = true
	g.material = _with(preload("res://play/aura.gdshader"), size_.x, whole)
	g.fit(size_)
	return g


## What a card, or a piece of a whole one that lies `at` there, is drawn with.
static func skin(width: float, whole := false, at := Vector2.ZERO) -> ShaderMaterial:
	var m := _with(preload("res://play/ghost.gdshader"), width, whole)
	m.set_shader_parameter("at", at / width)
	return m


static func _with(shader: Shader, width: float, whole: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("width", width)
	m.set_shader_parameter("whole", whole)
	return m


func under(poor: bool, _note: float) -> void:
	self_modulate = Color(0.5, 0.52, 0.58) if poor else Color.WHITE


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size).grow_individual(ROOM[0] * size.x, ROOM[1] * size.x, ROOM[0] * size.x, ROOM[0] * size.x), Color.WHITE)
