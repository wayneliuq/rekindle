class_name Portrait
extends Control
## An enemy or a hero on a dark disc. An enemy not met yet is only a shape.

var _piece := {}
var _met := false
var _close := false


static func of(foe: Dictionary, met: bool) -> Portrait: return _new(Art.foe_by_id(foe.id), met, 190.0)


static func hero(id: String, wide: float) -> Portrait:
	var p := _new(Art.prop(id + ":idle"), true, wide)
	p._close = p._piece.has("tall")
	return p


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
	var from := Rect2(Vector2.ZERO, cell)
	var side := maxf(cell.x, cell.y)
	if _close:  # only the figure, not the empty ground or the shadow around it
		side = _piece.tall * _piece.unit * 1.06
		from = Rect2(_piece.ax - side * 0.5, _piece.ay - side * 0.98, side, side)
	var k := custom_minimum_size.x * 0.86 / side
	var seen := from.intersection(Rect2(Vector2.ZERO, cell))  # never into the next frame
	draw_texture_rect_region(t, Rect2((size - from.size * k) * 0.5 + (seen.position - from.position) * k, seen.size * k), seen, Color.WHITE if _met else Color(0.02, 0.04, 0.06))
