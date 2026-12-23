class_name Portrait
extends Control
## An enemy on a dark disc. One not met yet is only a shape.

const MOB := { "vae:mob": "Drowned", "vae:swift": "Mist Eel", "vae:arm": "Reef Crab", "vae:ranged": "Harpooner" }

var _piece := {}
var _met := false


static func of(foe: Dictionary, met: bool) -> Portrait:
	var p := Portrait.new()
	p._piece = Art.man.foes.get(MOB.get(foe.id, foe.id), {})
	p._met = met
	p.custom_minimum_size = Vector2(190, 190)
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _draw() -> void:
	draw_circle(size * 0.5, 94, Color(Look.INK, 0.9))
	draw_arc(size * 0.5, 94, 0, TAU, 48, Color(Look.BRONZE, 0.7), 3, true)
	var t: Texture2D = Art.tex(_piece.file) if _piece else null
	if t == null: return
	var cell := t.get_size() / Vector2(_piece.cols, _piece.rows)
	var k := 164.0 / maxf(cell.x, cell.y)
	draw_texture_rect_region(t, Rect2((size - cell * k) * 0.5, cell * k), Rect2(Vector2.ZERO, cell), Color.WHITE if _met else Color(0.02, 0.04, 0.06))
