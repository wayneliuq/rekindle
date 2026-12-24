class_name Tag
extends Button
## A word in a pill that says what it means when it is tapped, like the keywords in a card's text.

const REACH := 26.0  ## how far beside the pill a finger still counts


static func of(word: String, press: Callable) -> Tag:
	var t := Tag.new()
	t.text = word
	t.focus_mode = FOCUS_NONE
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	t.add_theme_font_size_override("font_size", 32)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]: t.add_theme_color_override(state, Color("9fe6dc"))
	for state in ["normal", "hover", "pressed"]:
		var b := Look.box(Color("1c3a40") if state != "pressed" else Color("2b5a5e"), Color("4fa79f"), 2, 28)
		b.content_margin_left = 22
		b.content_margin_right = 22
		b.content_margin_top = 5
		b.content_margin_bottom = 5
		t.add_theme_stylebox_override(state, b)
	t.pressed.connect(Sound.play.bind("tap"))
	t.pressed.connect(press.bind(word))
	return t


func _has_point(at: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).grow(REACH).has_point(at)
