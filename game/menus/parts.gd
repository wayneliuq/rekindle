class_name Parts
## Pieces the menu pages share.


static func column(gap := 18) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


static func line(list: Array, gap := 18) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in list: h.add_child(c)
	return h


static func grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


static func middle(c: Control) -> Control:
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


## A framed box around `inside`.
static func plate(inside: Control, edge := Color(Look.BRONZE, 0.45), fill := Color(Look.PANEL, 0.94)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(fill, edge, 2, 20, 26))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(inside)
	return p


static func title(words: String, note := "") -> HBoxContainer:
	var h := line([Look.label(words, 56, Look.GOLD, Look.title)])
	if note:
		var n := Look.label(note, 34, Look.DIM)
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(grow(n))
	return h


static func note(words: String, size := 34, color := Look.DIM) -> RichTextLabel:
	return Look.rich(Words.icons(words, size), size, color)


## A thin bar, `share` of it filled.
static func bar(share: float, color := Look.GREEN, height := 14.0) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.value = clampf(share, 0.0, 1.0)
	b.custom_minimum_size.y = height
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", Look.box(Color(Look.INK, 0.9), Color(Look.SLATE, 0.9), 2, 7))
	b.add_theme_stylebox_override("fill", Look.box(color, Color.TRANSPARENT, 0, 7))
	return grow(b)


## A row of equal buttons where one is on. Each item: [id, words, icon or "", badge or ""].
static func choices(list: Array, on: String, press: Callable) -> HBoxContainer:
	var h := line([], 12)
	for it in list:
		var words := []
		if it[2]: words.append("@" + it[2])
		if it[1]: words.append(it[1])
		var b := Look.deal(words, press.bind(it[0]), false, 36)
		b.custom_minimum_size.y = 100
		if it[0] == on:
			for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.BRONZE, 0.4), Look.GOLD, 4, 20, 20))
		if it[3]: badge(b, it[3])
		h.add_child(grow(b))
	return h


## A setting that is on or off, with what it does under its name.
static func switch_(name: String, what: String, on: bool, press: Callable) -> Control:
	var words := column(2)
	words.add_child(Look.label(name, 42, Look.PAPER, Look.bold))
	if what: words.add_child(note(what, 32))
	var b := Look.button("On" if on else "Off", press)
	b.custom_minimum_size = Vector2(170, 100)
	if on:
		for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.BRONZE, 0.4), Look.GOLD, 4, 20, 20))
	return line([grow(words), middle(b)], 24)


## A small red mark in the corner of `c`: something waits there.
static func badge(c: Control, words: String) -> void:
	var p := PanelContainer.new()
	var b := Look.box(Color("c8452f"), Look.INK, 3, 20)
	b.content_margin_left = 12
	b.content_margin_right = 12
	p.add_theme_stylebox_override("panel", b)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(Look.label(words, 28, Color.WHITE, Look.bold))
	c.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	p.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	p.offset_top = -12


## A small card that can be tapped, with something under it.
static func tile(face: CardFace, press: Callable, foot: Control = null) -> VBoxContainer:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.custom_minimum_size = face.size
	for state in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.add_child(face)
	b.pressed.connect(press)
	var v := column(8)
	v.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(b)
	if foot: v.add_child(foot)
	return v


static func grid(columns := 4) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", 24)
	g.add_theme_constant_override("v_separation", 30)
	g.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return g


## Copies owned, out of the most you can have.
static func dots(n: float) -> HBoxContainer:
	var h := line([], 6)
	for i in int(Num.N.maxCopies):
		var p := Panel.new()
		p.custom_minimum_size = Vector2(22, 22)
		p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", Look.box(Look.SEA if i < n else Color(Look.INK, 0.9), Color(Look.SEA, 0.6), 2, 6))
		h.add_child(p)
	return h


## 4:05, or 1h 20m.
static func clock(ms: float) -> String:
	var t := int(ceilf(maxf(0.0, ms) / 1000.0))
	return "%dh %02dm" % [t / 3600, t % 3600 / 60] if t >= 3600 else "%d:%02d" % [t / 60, t % 60]


static func plural(n: float, word: String) -> String:
	return "%s %s%s" % [J.s(n), word, "" if n == 1.0 else "s"]
