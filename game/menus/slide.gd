class_name Slide
extends Control
## A volume line with a few steps. A tap or a drag sets it.

signal moved(to: float)

var steps := 3.0
var at := 0.0
var _down := false


func _init(now := 0.0, most := 3.0) -> void:
	at = now
	steps = most
	custom_minimum_size = Vector2(480, 96)


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT: _down = ev.pressed
	if not _down or not ev is InputEventMouse: return
	accept_event()
	var to := roundf(clampf((ev.position.x - 30.0) / (size.x - 60.0), 0.0, 1.0) * steps)
	if to == at: return
	at = to
	queue_redraw()
	moved.emit(at)


func _draw() -> void:
	var y := size.y * 0.5
	var x := 30.0 + (size.x - 60.0) * at / steps
	draw_line(Vector2(30, y), Vector2(size.x - 30, y), Look.SLATE, 12.0, true)
	draw_line(Vector2(30, y), Vector2(x, y), Look.GOLD, 12.0, true)
	draw_circle(Vector2(x, y), 28.0, Look.PAPER, true, -1, true)
