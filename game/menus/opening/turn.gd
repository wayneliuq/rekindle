class_name CardTurn
extends Control
## One whole card that can turn in space, back and front. Its middle is its place.

const ROOM := Vector2(1.7, 1.35)  ## the quad is larger than the card, for the corner that comes closer

var yaw := PI: set = _yawed  ## PI = the back, 0 = the front
var pitch := 0.0: set = _pitched
var heat := 0.0: set = _heated
var _quad := ColorRect.new()


func _init(front: Control, plate: Texture2D, light: Color) -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	var card := front.custom_minimum_size
	var view := SubViewport.new()
	view.size = Vector2i(card.ceil())
	view.transparent_bg = true
	view.disable_3d = true
	view.gui_disable_input = true
	view.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	front.theme = Look.theme()  # a viewport of its own does not inherit one
	front.size = card
	view.add_child(front)
	add_child(view)
	_quad.mouse_filter = MOUSE_FILTER_IGNORE
	_quad.size = card * ROOM
	_quad.position = -_quad.size * 0.5
	var m := ShaderMaterial.new()
	m.shader = preload("res://menus/opening/turn.gdshader")
	var its := { "front": view.get_texture(), "back": Art.tex("ui/card-back.webp"), "plate": plate, "card": Vector2.ONE / ROOM,
		"high": card.y / card.x, "yaw": yaw, "light": Vector3(light.r, light.g, light.b) }
	for k in its: m.set_shader_parameter(k, its[k])
	_quad.material = m
	add_child(_quad)


func _yawed(to: float) -> void:
	yaw = to
	_quad.material.set_shader_parameter("yaw", to)


func _pitched(to: float) -> void:
	pitch = to
	_quad.material.set_shader_parameter("pitch", to)


func _heated(to: float) -> void:
	heat = to
	_quad.material.set_shader_parameter("heat", to)
