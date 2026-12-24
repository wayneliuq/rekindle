class_name Sheet
extends Control
## A panel over the battle. The battle holds while one is open. Pages scroll when they are longer than the screen.

signal closed

var shut := true  ## a tap beside the panel closes it
var _dim := ColorRect.new()
var _scroll := ScrollContainer.new()
var _panel := PanelContainer.new()
var _box := VBoxContainer.new()
var _x := Look.fill(Look.button("", close))  ## closes the panel, in its corner
var _cross := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dim.gui_input.connect(func(ev): if shut and ev is InputEventMouseButton and not ev.pressed: close())
	add_child(_dim)
	add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_panel.mouse_filter = MOUSE_FILTER_PASS
	_scroll.add_child(_panel)
	_box.add_theme_constant_override("separation", 26)
	_box.mouse_filter = MOUSE_FILTER_PASS
	_panel.add_child(_box)
	var x := Look.icon("close", 44)
	x.set_anchors_and_offsets_preset(PRESET_CENTER)
	_x.add_child(x)
	_x.size = Vector2(110, 110)
	_x.custom_minimum_size = _x.size
	add_child(_x)


## Starts an empty page and returns its column. `bare` leaves the panel's box out (for a card that floats). `cross` is the X in the
## corner; a page that asks something has buttons for each answer instead.
func page(can_shut := true, bare := false, dark := 0.72, cross := true) -> VBoxContainer:
	Look.clear(_box)
	shut = can_shut
	_cross = can_shut and cross
	_dim.color = Color(0.02, 0.04, 0.07, dark)
	_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if bare else Look.box(Color(Look.PANEL, 0.98), Color.TRANSPARENT, 0, 36, 44))
	if not visible:
		visible = true
		modulate.a = 0.0
		create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	_scroll.scroll_vertical = 0
	_fit.call_deferred()
	return _box


func _process(_dt: float) -> void:
	if visible: _fit()


func _fit() -> void:
	var w := size.x - Look.EDGE * 2
	var most := size.y - 330.0
	var h := minf(_panel.get_combined_minimum_size().y, most)
	_scroll.size = Vector2(w, h)
	_scroll.position = Vector2(Look.EDGE, 200.0 + (most - h) * 0.5)
	_x.visible = _cross
	_x.position = _scroll.position + Vector2(w - _x.size.x - 6.0, 6.0)


func close() -> void:
	if not visible: return
	visible = false
	Look.clear(_box)
	closed.emit()


# ---------------- pieces a page is built from ----------------
func head(words: String, size_ := 84, color := Look.GOLD) -> Label:
	var l := Look.label(words, size_, color, Look.title)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var side := StyleBoxEmpty.new()  # room for the X
	side.content_margin_left = 70
	side.content_margin_right = 70
	l.add_theme_stylebox_override("normal", side)
	_box.add_child(l)
	return l


## The one thing to do on this page, as wide as its words need.
func act(b: Button) -> Button:
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = maxf(b.custom_minimum_size.x, 480.0)
	_box.add_child(b)
	return b


func say(bb: String, size_ := 38, color := Look.PAPER, tapped := Callable(), centre := true) -> RichTextLabel:
	var r := Look.rich(("[center]%s[/center]" % bb) if centre else bb, size_, color, tapped)
	_box.add_child(r)
	return r


func row(list: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 24)
	h.mouse_filter = MOUSE_FILTER_PASS
	for b in list:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		h.add_child(b)
	_box.add_child(h)
	return h


## Big numbers side by side: [number, what it is, icon].
func totals(list: Array) -> void:
	var h := row([])
	for t in list:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		var top := HBoxContainer.new()
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		if t[2]: top.add_child(Look.icon(t[2], 54))
		top.add_child(Look.label(t[0], 60, Look.PAPER, Look.bold))
		v.add_child(top)
		var l := Look.label(t[1], 32, Look.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		h.add_child(v)


## Words in pills that explain themselves at a tap, in the middle of a page.
func tags(list: Array, tapped: Callable) -> void:
	if list.is_empty(): return
	var h := Parts.line(list.map(func(w): return Tag.of(w, tapped)))
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_child(h)


## A choice that shows its whole effect: picture, name, pills that say what it is, its kind, numbers and text.
func offer(pic: Texture2D, name_: String, kind: String, bb: String, chips: Array, press: Callable, tapped := Callable(), off := false, tags_ := []) -> Button:
	var b := Look.button("", press)
	b.disabled = off
	b.mouse_filter = MOUSE_FILTER_PASS
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + side, 24)
	m.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(m)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	m.add_child(h)
	if pic:
		var t := TextureRect.new()
		t.texture = pic
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(230, 207)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		t.mouse_filter = MOUSE_FILTER_IGNORE
		h.add_child(t)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.size_flags_vertical = SIZE_SHRINK_CENTER
	v.add_theme_constant_override("separation", 8)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(v)
	for l in [[name_, 46, Look.PAPER], [kind, 32, Look.BRONZE]]:
		if not l[0]: continue
		var words := Look.label(l[0], l[1], l[2], Look.bold)
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if l[1] == 46 or tags_.is_empty(): v.add_child(words)
		else:
			words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			v.add_child(Parts.line(tags_.map(func(w): return Tag.of(w, tapped)) + [Parts.grow(words)]))
	if tags_ and not kind: v.add_child(Parts.line(tags_.map(func(w): return Tag.of(w, tapped))))
	if chips:
		var c := HBoxContainer.new()
		c.add_theme_constant_override("separation", 22)
		c.mouse_filter = MOUSE_FILTER_IGNORE
		for x in chips:
			var one := HBoxContainer.new()
			one.mouse_filter = MOUSE_FILTER_IGNORE
			one.add_child(Look.icon(x.icon, 38))
			one.add_child(Look.label(x.t, 36, Look.PAPER, Look.bold))
			c.add_child(one)
		v.add_child(c)
	v.add_child(Look.rich(bb, 35, Color(Look.PAPER, 0.92), tapped))
	# a button does not grow with what is inside it, so it is told how tall that is
	var fit := func() -> void: b.custom_minimum_size.y = maxf(150.0, h.get_combined_minimum_size().y + 48.0)
	h.minimum_size_changed.connect(fit)
	b.ready.connect(fit)
	_box.add_child(b)
	return b
