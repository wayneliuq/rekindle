class_name Portrait
extends Control
## An enemy or a hero on a dark disc. An enemy not met yet is only a shape.

var _piece := {}
var _met := false


static func of(foe: Dictionary, met: bool) -> Portrait: return _new(Art.foe_by_id(foe.id), met, 190.0)


static func hero(id: String, wide: float) -> Portrait: return _new(Art.prop(id + ":idle"), true, wide)


static func _new(piece: Dictionary, met: bool, wide: float) -> Portrait:
	var p := Portrait.new()
	p._piece = piece
	p._met = met
	p.custom_minimum_size = Vector2(wide, wide)
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	p.size_flags_vertical = SIZE_SHRINK_CENTER
	p.mouse_filter = MOUSE_FILTER_IGNORE
	return p


func _draw() -> void:
	draw_circle(size * 0.5, custom_minimum_size.x * 0.495, Color(Look.INK, 0.9))
	var t: Texture2D = Art.tex(_piece.file) if _piece else null
	if t == null: return
	var cell := t.get_size() / Vector2(_piece.cols, _piece.rows)
	var k := custom_minimum_size.x * 0.86 / maxf(cell.x, cell.y)
	draw_texture_rect_region(t, Rect2((size - cell * k) * 0.5, cell * k), Rect2(Vector2.ZERO, cell), Color.WHITE if _met else Color(0.02, 0.04, 0.06))
