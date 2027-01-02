class_name Parts
## Pieces the menu pages share.
## House rules: a button has a label and nothing under it. What waits behind it is a red dot, or a small pill when the word matters.
## Explanations open on a tap. Nothing takes a whole row unless it fills it.

const DOT := "dot"
const ON := Color("6a5230")  ## the fill of the choice that is on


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


## A row that slides sideways, `tall` high.
static func strip(tall: float) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 16
	s.custom_minimum_size.y = tall
	return s


## Puts `inside` over the whole of a button that has its own content, with room left at the sides.
static func inside(b: Button, content: Control, left := 0.0, right := left) -> Button:
	b.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = left
	content.offset_right = -right
	return b


## A question with one way back and one way on.
static func ask(pop: Sheet, title_: String, words: String, yes: String, act: Callable, size := 80, color := Look.GOLD) -> void:
	pop.page(true, false, 0.72, false)
	pop.head(title_, size, color)
	pop.say(words, 40)
	pop.row([Look.button("Not now", pop.close), Look.button(yes, func():
		pop.close()
		act.call())])


## A button for what can't be taken back: the first tap asks on the button itself, the second one does it.
static func twice(words: Array, act: Callable, gold := false, size := 40) -> Button:
	var b := Look.deal(words, func(): pass, gold, size)
	var face: Control = b.get_child(0)
	var sure := Look.label("Sure?", size, Color("2a1a08") if gold else Look.GOLD, Look.bold)
	sure.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sure.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	sure.visible = false
	inside(b, sure)
	b.pressed.connect(func():
		if b.has_meta("sure"): return act.call()
		if sure.visible: return  # a double tap is no answer
		sure.visible = true
		face.visible = false
		var t := b.create_tween()
		t.tween_callback(b.set_meta.bind("sure", true)).set_delay(Sheet.CALM)
		t.tween_callback(func():
			b.remove_meta("sure")
			sure.visible = false
			face.visible = true).set_delay(4.0))
	return b


## A framed box around something.
static func plate(what: Control, edge := Color.TRANSPARENT, fill := Color(Look.PANEL, 0.94)) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Look.box(fill, edge, 3 if edge.a else 0, 24, 28))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(what)
	return p


static func title(words: String, more := "") -> HBoxContainer:
	var h := line([Look.label(words, 56, Look.GOLD, Look.title)])
	if more:
		var n := Look.label(more, 34, Look.DIM)
		n.size_flags_vertical = Control.SIZE_SHRINK_END
		n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		h.add_child(grow(n))
	return h


static func note(words: String, size := 34, color := Look.DIM) -> RichTextLabel:
	return Look.rich(Words.icons(words, size), size, color)


## Numbers side by side. Each: [the number, what it counts, its icon or ""].
static func totals(list: Array) -> HBoxContainer:
	var h := line([], 24)
	for t in list:
		var v := column(4)
		var top := line([Look.icon(t[2], 54)] if t[2] else [], 4)
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		top.add_child(Look.label(t[0], 60, Look.PAPER, Look.bold))
		v.add_child(top)
		var l := Look.label(t[1], 32, Look.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		h.add_child(v)
	return h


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
		if it[0] == on: Look.fill(b, ON)
		if it[3]: badge(b, it[3])
		h.add_child(grow(b))
	return h


## A setting that is on or off. The whole row can be tapped.
static func switch_(name: String, on: bool, press: Callable) -> Button:
	var b := Look.fill(Look.button("", press))
	b.custom_minimum_size.y = 96
	b.draw.connect(func():
		var r := Rect2(b.size.x - 124.0, b.size.y * 0.5 - 34.0, 124, 68)
		b.draw_style_box(Look.flat(Look.GOLD if on else Look.SLATE, Color.TRANSPARENT, 0, 34), r)
		b.draw_circle(r.position + Vector2(90.0 if on else 34.0, 34), 26.0, Look.INK if on else Look.DIM, true, -1, true))
	var l := Look.label(name, 42, Look.PAPER, Look.bold)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	b.add_child(l)
	return b


## A small rounded label: a price, or what is free. "@embers" stands for that icon.
static func pill(words: Array, on := true) -> PanelContainer:
	var p := PanelContainer.new()
	var s := Look.box(Look.GOLD if on else Look.SLATE, Color.TRANSPARENT, 0, 27)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := line([], 6)
	for w in words:
		if w.begins_with("@"): row.add_child(Look.icon(w.substr(1), 38))
		else: row.add_child(Look.label(w, 34, Color("2a1a08") if on else Look.DIM, Look.bold))
	p.add_child(row)
	return p


## A button of half the page's width: a name, what it gives, and a last line (a pill, a time). It grows with its text.
static func entry(name: String, bb: String, last: Array, press: Callable, dim := false, tapped := Callable()) -> Button:
	var b := Look.button("", Look.not_on_word(press) if press.is_valid() else func(): pass)
	b.disabled = not press.is_valid()
	Look.fill(b, Color(Look.PANEL, 0.94), 24)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := column(8)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 28)
	var head := Look.label(name, 40, Look.DIM if dim else Look.PAPER, Look.bold)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(head)
	var text := Look.rich(bb, 34, Look.DIM if dim else Color(Look.PAPER, 0.85), tapped)
	text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(text)
	if last: v.add_child(line(last, 16))
	b.add_child(v)
	var fit := func() -> void: b.custom_minimum_size.y = v.get_combined_minimum_size().y + 56.0
	v.minimum_size_changed.connect(fit)
	b.ready.connect(fit)
	return b


## Entries two to a row.
static func pairs() -> GridContainer:
	var g := grid(2)
	for side in ["h_separation", "v_separation"]: g.add_theme_constant_override(side, 20)
	return g


## A small red mark in the corner of `c`: something waits there. A plain dot, unless the words say something the player needs.
static func badge(c: Control, words: String) -> void:
	if words == DOT:
		var dot := Panel.new()
		dot.add_theme_stylebox_override("panel", Look.box(Color("d8492f"), Look.INK, 4, 17))
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.add_child(dot)
		dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		dot.offset_left = -34
		dot.offset_right = 0
		dot.offset_top = 0
		dot.offset_bottom = 34
		return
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


## A button that shows nothing of its own, to lay pictures on.
static func bare(press: Callable) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for state in ["normal", "hover", "pressed", "disabled", "focus"]: b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	b.pressed.connect(press)
	return Look.springs(b)


## A small card that can be tapped, with something under it.
static func tile(face: Control, press: Callable, foot: Control = null) -> VBoxContainer:
	var b := bare(press)
	b.custom_minimum_size = face.size
	b.add_child(face)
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
	var t := ceilf(maxf(0.0, ms) / 1000.0)
	return "%dh %02dm" % [t / 3600.0, fmod(t, 3600.0) / 60.0] if t >= 3600.0 else "%d:%02d" % [t / 60.0, fmod(t, 60.0)]


static func plural(n: float, word: String) -> String:
	return "%s %s%s" % [J.s(n), word, "" if n == 1.0 else "s"]
