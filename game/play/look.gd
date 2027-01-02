class_name Look
## The game's look outside the map: colours, fonts and the ready-made pieces every screen is built from.

const INK := Color("0b131c")
const PANEL := Color("121d29")
const SLATE := Color("2a394b")
const BRONZE := Color("c4934a")
const GOLD := Color("f1c56c")
const PAPER := Color("efe3c8")
const DIM := Color("9fb0b8")
const SEA := Color("6fe0d0")
const CORAL := Color("f0785a")
const SHIELD := Color("8fb8ff")
const GREEN := Color("7fe0a0")
const HERO := Color("8a6bb0")  ## the violet of hero cards
const HERO_DARK := Color("1c1026")
const HERO_PALE := Color("cdb8e6")
const EDGE := 40.0  ## space kept free at the sides of the screen
const TYPE_ORDER := { "Turret": 0, "Equip": 1, "Trap": 2, "Monument": 3, "Spell": 4 }
const TYPE_COLOR := { "Turret": Color("e8b65a"), "Equip": Color("d99a66"), "Trap": Color("c77a5c"), "Monument": Color("b9b6c9"), "Spell": Color("6fd3cf") }

static var title: Font
static var text: Font
static var bold: Font
static var _flat := {}
static var _word_at := -1  ## the frame in which a keyword was tapped


## By type, cost and name: the order of the hand and of every list of cards.
static func order(name: String, cost: Variant) -> Array:
	return [TYPE_ORDER.get(Cards.CARD[name].type, 9), float(cost) if cost is float or cost is int else 99.0, name]


static func in_order(names: Array) -> Array:
	var at := func(n: String) -> Array: return order(Runes.card_of(n), Cards.CARD[Runes.card_of(n)].cost)
	names.sort_custom(func(a, b): return at.call(a) < at.call(b))
	return names


static func boot() -> void:
	if text: return
	title = load("res://ui/fonts/rekindle-title-700.woff2")
	text = load("res://ui/fonts/rekindle-text-400.woff2")
	bold = load("res://ui/fonts/rekindle-text-600.woff2")


## A theme for the plain controls (labels, buttons, scroll bars), so each screen only sets what is special to it.
static func theme() -> Theme:
	boot()
	var t := Theme.new()
	t.default_font = text
	t.default_font_size = 38
	t.set_color("font_color", "Label", PAPER)
	t.set_color("default_color", "RichTextLabel", PAPER)
	t.set_font("normal_font", "RichTextLabel", text)
	t.set_font("bold_font", "RichTextLabel", bold)
	for kind in ["Button"]:
		t.set_font("font", kind, bold)
		t.set_font_size("font_size", kind, 40)
		t.set_color("font_color", kind, PAPER)
		t.set_color("font_disabled_color", kind, Color(PAPER, 0.4))
		t.set_color("font_pressed_color", kind, GOLD)
		t.set_color("font_hover_color", kind, PAPER)
		t.set_stylebox("normal", kind, box(SLATE, Color.TRANSPARENT, 0, 22, 26))
		t.set_stylebox("hover", kind, box(SLATE, Color.TRANSPARENT, 0, 22, 26))
		t.set_stylebox("pressed", kind, box(Color("1c2938"), Color.TRANSPARENT, 0, 22, 26))
		t.set_stylebox("disabled", kind, box(Color(SLATE, 0.35), Color.TRANSPARENT, 0, 22, 26))
		t.set_stylebox("focus", kind, StyleBoxEmpty.new())
	return t


static func box(color: Color, edge := Color.TRANSPARENT, width := 0, round_ := 20, pad := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.border_color = edge
	b.set_border_width_all(width)
	b.set_corner_radius_all(round_)
	b.set_content_margin_all(pad)
	b.anti_aliasing_size = 1.5
	return b


## The same for drawing with draw_style_box: made once for each look, and shared, so never change it.
static func flat(color: Color, edge := Color.TRANSPARENT, width := 0, round_ := 20) -> StyleBoxFlat:
	var key := [color, edge, width, round_]
	if not _flat.has(key):
		if _flat.size() > 300: _flat.clear()  # looks that glide from one to another
		_flat[key] = box(color, edge, width, round_)
	return _flat[key]


static func label(words: String, size := 38, color := PAPER, font: Font = null) -> Label:
	var l := Label.new()
	l.text = words
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font: l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Text that wraps, with icons and tappable keywords. `tapped` gets the keyword.
static func rich(bb: String, size := 36, color := PAPER, tapped := Callable()) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", color)
	r.meta_underlined = true
	r.mouse_filter = Control.MOUSE_FILTER_PASS if tapped.is_valid() else Control.MOUSE_FILTER_IGNORE
	if tapped.is_valid():
		r.meta_clicked.connect(func(_word): _word_at = Engine.get_process_frames())
		r.meta_clicked.connect(tapped)
	r.text = bb
	return r


## For a button with keywords in its text: a tap on one of them reaches the button too, and must not press it.
static func not_on_word(press: Callable) -> Callable:
	return func(): if _word_at != Engine.get_process_frames(): press.call()


## Makes the letters of a label smaller until it fits this width.
static func fit(l: Label, width: float) -> Label:
	var f: Font = l.get_theme_font("font") if l.has_theme_font_override("font") else text
	var fs: int = l.get_theme_font_size("font_size")
	var w := f.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > width: l.add_theme_font_size_override("font_size", int(fs * width / w))
	return l


static func button(words: String, press: Callable, big := false) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS  # so a page can be scrolled by a drag that starts on a button
	b.custom_minimum_size.y = 150 if big else 116
	if big:
		b.add_theme_font_override("font", title)
		b.add_theme_font_size_override("font_size", 72)
		b.add_theme_color_override("font_color", Color("2a1a08"))
		b.add_theme_color_override("font_hover_color", Color("2a1a08"))
		b.add_theme_stylebox_override("normal", gold_box())
		b.add_theme_stylebox_override("hover", gold_box())
		b.add_theme_stylebox_override("pressed", gold_box(0.82))
	b.pressed.connect(Sound.play.bind("tap"))
	b.pressed.connect(press)
	return springs(b)


## A button that gives under the finger and springs back.
static func springs(b: Button) -> Button:
	var to := func(big: float, time: float, how: Tween.TransitionType) -> void:
		if Prefs.v.calm or not b.is_inside_tree(): return
		b.pivot_offset = b.size * 0.5
		b.create_tween().tween_property(b, "scale", Vector2.ONE * big, time).set_trans(how).set_ease(Tween.EASE_OUT)
	b.button_down.connect(to.bind(0.95, 0.05, Tween.TRANS_QUAD))
	b.button_up.connect(to.bind(1.0, 0.18, Tween.TRANS_BACK))
	return b


## A button whose words mix with icons: "@shards" stands for that icon.
static func deal(words: Array, press: Callable, gold := false, size := 40) -> Button:
	var b := button("", press)
	var ink := Color("2a1a08") if gold else PAPER
	if gold:
		for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, box(GOLD, Color.TRANSPARENT, 0, 22, 26))
		b.add_theme_stylebox_override("pressed", box(BRONZE, Color.TRANSPARENT, 0, 22, 26))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for w in words:
		if w.begins_with("@"): h.add_child(icon(w.substr(1), size + 4.0))
		else: h.add_child(label(w, size, ink, bold))
	b.add_child(h)
	# a button does not grow with what is inside it, so it is told how wide that is
	var widen := func() -> void: b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, h.get_combined_minimum_size().x + 44.0)
	h.minimum_size_changed.connect(widen)
	h.ready.connect(widen)
	return b


## Turns a button off and fades what is written on it.
static func off(b: Button, yes := true) -> Button:
	b.disabled = yes
	if not yes: return b
	for row in b.get_children():
		row.modulate.a = 0.45
		for c in row.get_children():
			if c is Label: c.add_theme_color_override("font_color", PAPER)  # gold buttons have dark words
	return b


## Gives a button this fill in every state, or none.
static func fill(b: Button, color := Color.TRANSPARENT, round_ := 22) -> Button:
	for state in ["normal", "hover", "pressed", "disabled"]: b.add_theme_stylebox_override(state, box(color, Color.TRANSPARENT, 0, round_, 0))
	return b


## The settings wheel.
static func gear(press: Callable) -> Button:
	var b := fill(button("", press))
	b.custom_minimum_size = Vector2(100, 92)
	b.draw.connect(func():
		var m := b.size * 0.5
		for i in 8: b.draw_line(m, m + Vector2.from_angle(TAU * i / 8.0) * 31.0, PAPER, 12.0, true)
		b.draw_circle(m, 24.0, PAPER, true, -1, true)
		b.draw_circle(m, 10.0, INK, true, -1, true))
	return b


static func gold_box(light := 1.0) -> StyleBoxFlat:
	var b := box(Color("e0a94c") * Color(light, light, light), Color("6b4517"), 5, 26, 20)
	b.shadow_color = Color(1.0, 0.72, 0.3, 0.22)
	b.shadow_size = 18
	return b


static func icon(name: String, size := 48.0) -> TextureRect:
	return picture(Art.icon(name), Vector2(size, size))


## A picture as large as its room.
static func picture(t: Texture2D, room: Vector2, stretch := TextureRect.STRETCH_KEEP_ASPECT_CENTERED) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = stretch
	r.custom_minimum_size = room
	r.size = room
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## A finger or the mouse button was lifted on purpose: a touch that iOS takes back (a swipe from the edge) is none.
static func let_go(ev: InputEvent) -> bool:
	return ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed and not ev.canceled


static func short(n: float) -> String: return J.short(n)


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()
