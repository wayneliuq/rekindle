class_name DeckBar
extends Control
## Where the hand is: one part for each cost, rarity, element or kind. A tap or a slide along the bar jumps there.

signal jumped(group: int)

var groups := []
var down := false  ## from the last group to the first
var _on := -1
var _held := false
var _last := -1


func _init() -> void:
	custom_minimum_size.y = 104


func show_on(g: int) -> void:
	if g != _on:
		_on = g
		queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_held = ev.pressed
		_last = -1
	if not _held or not ev is InputEventMouse: return
	accept_event()
	var i := clampi(int(ev.position.x / size.x * groups.size()), 0, groups.size() - 1)
	if i == _last: return
	_last = i
	jumped.emit(groups.size() - 1 - i if down else i)


func _draw() -> void:
	draw_style_box(Look.flat(Color(Look.INK, 0.6), Color.TRANSPARENT, 0, 20), Rect2(Vector2.ZERO, size))
	var w := size.x / groups.size()
	for i in groups.size():
		var g := groups.size() - 1 - i if down else i
		var r := Rect2(i * w, 0, w, size.y)
		if g == _on: draw_style_box(Look.flat(Look.SLATE.lightened(0.12), Color.TRANSPARENT, 0, 20), r)
		var words: String = groups[g]
		if words.begins_with("@"): draw_texture_rect(Art.icon(words.substr(1)), Rect2(r.get_center() - Vector2(29, 29), Vector2(58, 58)), false)
		elif DeckPage.ELEMENTS.has(words): Art.element_sign(self, words, r.get_center(), 60.0)
		else:
			var fs := mini(40, int(40.0 * (w - 10.0) / Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x))
			if fs <= 0: continue  # the bar has no width yet
			var ink := Look.PAPER if g == _on else Look.DIM
			draw_string(Look.bold, Vector2(r.position.x, size.y * 0.5 + fs * 0.33), words, HORIZONTAL_ALIGNMENT_CENTER, w, fs, ink)
