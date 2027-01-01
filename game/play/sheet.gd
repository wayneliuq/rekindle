class_name Sheet
extends Control
## A panel over the battle. The battle holds while one is open. Pages scroll when they are longer than the screen.
## A page is for what the player has to decide, or opened to look closer. What only has to be said is a line on the map (crier.gd), what
## was won flies to where it is kept (gains.gd, hud.gd), and what a word or number means is a bubble() beside the finger.
## Every page is listed in tools/lint/lint.py with what it asks.

signal closed

const RISE := 70.0
const BUBBLE := 860.0  ## how wide a bubble is
const GAP := 60.0  ## between a bubble and the finger
const TOP := 110.0  ## what stays free at the top and the bottom of the screen
const CALM := 0.4  ## seconds until a button that can't be undone works

var shut := true  ## a tap beside the panel closes it
static var touched := Vector2.INF  ## where a finger last came down
var _dim := ColorRect.new()
var _scroll := ScrollContainer.new()
var _panel := PanelContainer.new()
var _box := VBoxContainer.new()
var _x := Look.fill(Look.button("", close))  ## closes the panel, in its corner
var _cross := false
var _other: Button  ## a second button, in the corner across from the X
var _fan: CardFan  ## the cards of a page that a finger slides through
var _among := []  ## what those cards are
var _go := Callable()  ## opens the page of another one of them
var _from := Vector2.INF
var _last := Vector2.ZERO
var _sliding := false
var _rise := 0.0  ## how far below its place the page still is
var _by := Vector2.INF  ## the place on the screen a bubble is about
var _deaf := 0.0  ## seconds in which the page doesn't take a finger yet
var _moved := false  ## the page changes because the cards were slid, not because the card did


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dim.gui_input.connect(func(ev): if shut and Look.let_go(ev): close())
	add_child(_dim)
	add_child(_scroll)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	_panel.mouse_filter = MOUSE_FILTER_PASS
	_panel.gui_input.connect(_on_bubble)
	_scroll.add_child(_panel)
	_box.add_theme_constant_override("separation", 26)
	_box.mouse_filter = MOUSE_FILTER_PASS
	_panel.add_child(_box)
	_in_corner(_x, "close", 44)
	add_to_group("sheets")


## A tap on a bubble closes it too, unless it was on a word or a button in it.
func _on_bubble(ev: InputEvent) -> void:
	if _by != Vector2.INF and Look.let_go(ev):
		if (_panel.get_global_transform() * ev.position).distance_to(touched) < 30.0: Look.not_on_word(close).call()


func _in_corner(b: Button, icon: String, wide: float) -> void:
	var i := Look.icon(icon, wide)
	i.set_anchors_and_offsets_preset(PRESET_CENTER)
	b.add_child(i)
	b.size = Vector2(110, 110)
	b.custom_minimum_size = b.size
	add_child(b)


## A small button in the corner across from the X, for what can't be undone. It works a moment after the page has opened, so that
## a double tap on the map never presses it.
func corner(icon: String, press: Callable) -> void:
	_other = Look.fill(Look.button("", press))
	_in_corner(_other, icon, 56)
	_other.mouse_filter = MOUSE_FILTER_IGNORE
	_other.create_tween().tween_property(_other, "mouse_filter", MOUSE_FILTER_PASS, 0.0).set_delay(CALM)


## Is this the panel in front? What comes later in the tree lies on top.
func _in_front() -> bool:
	return get_tree().get_nodes_in_group("sheets").filter(func(n): return n.is_visible_in_tree()).back() == self


## Starts an empty page and returns its column. `bare` leaves the panel's box out (for a card that floats). `cross` is the X in the
## corner; a page that asks something has buttons for each answer instead.
func page(can_shut := true, bare := false, dark := 0.72, cross := true) -> VBoxContainer:
	if _fan and _fan.get_parent(): _fan.get_parent().remove_child(_fan)  # the next page may be about another of the same cards
	_drop_fan.call_deferred()
	Look.clear(_box)
	shut = can_shut
	_by = Vector2.INF
	_cross = can_shut and cross
	if _other: _other.queue_free()
	_other = null
	_dim.color = Color(0.02, 0.04, 0.07, dark)
	var frame: StyleBox = StyleBoxEmpty.new()
	if not bare: frame = Look.box(Color(Look.PANEL, 0.98), Color.TRANSPARENT, 0, 36, 44)
	_panel.add_theme_stylebox_override("panel", frame)
	if not visible:
		visible = true
		modulate.a = 0.0
		_rise = 0.0 if Prefs.v.calm else RISE
		create_tween().tween_property(self, "modulate:a", 1.0, 0.12)
	_scroll.scroll_vertical = 0
	_fit.call_deferred()
	return _box


## Makes the page that was just started a bubble beside the finger, for a few words about what was tapped. Nothing goes dark, and a tap
## anywhere closes it.
func bubble() -> void:
	_by = touched if touched != Vector2.INF else size * 0.5
	_cross = false
	_dim.color.a = 0.0
	_panel.add_theme_stylebox_override("panel", Look.box(Color("1b2b3b"), Color(Look.GOLD, 0.7), 3, 28, 32))


## How far the open page is scrolled. A page that is built again after a tap goes back there with scroll_to().
func scrolled() -> int:
	return _scroll.scroll_vertical if visible else 0


func scroll_to(y: int) -> void:
	_scroll.set_deferred("scroll_vertical", y)


## The page opened by itself: a finger that comes down in the next moment was meant for what was there before.
func wait_for_eyes() -> void:
	_deaf = 0.2


func _process(dt: float) -> void:
	_deaf = maxf(0.0, _deaf - dt)
	_rise *= exp(-dt * 18.0)
	if visible: _fit()


## A bubble stands above the finger, or below when there is more room.
func _fit_bubble() -> void:
	var w := minf(BUBBLE, size.x - Look.EDGE * 2)
	var up := _by.y - GAP - TOP
	var down := size.y - _by.y - GAP - TOP
	var h := _panel.get_combined_minimum_size().y
	var under := h > up and down > up
	h = minf(h, down if under else up)
	_scroll.size = Vector2(w, h)
	_scroll.position = Vector2(clampf(_by.x - w * 0.5, Look.EDGE, size.x - Look.EDGE - w), _by.y + GAP if under else _by.y - GAP - h)
	_x.visible = false


func _fit() -> void:
	if _by != Vector2.INF: return _fit_bubble()
	var fan := _fan != null and _fan.is_inside_tree()
	var side := 0.0 if fan else Look.EDGE  # cards beside the front one reach the edge of the screen
	var w := size.x - side * 2
	var over := CardFan.OVER if fan else 0.0
	var most := size.y - 330.0 + over
	var h := minf(_panel.get_combined_minimum_size().y, most)
	_scroll.size = Vector2(w, h)
	_scroll.position = Vector2(side, 200.0 - over + minf(230.0 if fan else INF, (most - h) * 0.5) + _rise)
	_x.visible = _cross
	_x.position = Vector2(size.x - Look.EDGE - _x.size.x - 6.0, _scroll.position.y + (over - 124.0 if fan else 6.0))
	if _other: _other.position = Vector2(Look.EDGE + 6.0, _x.position.y)
	if fan:
		for c in _box.get_children():
			if c != _fan: c.modulate.a = 1.0 if _fan.front() == _fan.shown else 0.25


## Whole cards to slide through, one in front: `among` is what they are, `make` gives the card at a place, `go` opens the page of another.
func cards(among: Array, at: int, make: Callable, go: Callable) -> void:
	_go = go
	if _fan and (_among != among or _fan.shown != at): _drop_fan(true)
	if _fan:
		_box.add_child(_fan)
		if not _moved: _fan.renew(make)
		return
	_among = among.duplicate()
	_fan = CardFan.of(among.size(), at, make)
	_fan.settled.connect(func(to: int):
		_moved = true
		_go.call(to)
		_moved = false)
	_box.add_child(_fan)


func _drop_fan(always := false) -> void:
	if _fan == null or (_fan.get_parent() and not always): return
	_fan.queue_free()
	_fan = null


## A finger that moves to the side slides the cards; a tap on one beside the front card brings it to the front.
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT: touched = ev.position
	if _deaf > 0.0 and visible and ev is InputEventMouseButton and ev.pressed: return get_viewport().set_input_as_handled()
	if _fan == null or not _fan.is_inside_tree() or not is_visible_in_tree() or not _in_front(): return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_from = ev.position
			return
		var tap: bool = _from != Vector2.INF and not _sliding and ev.position.distance_to(_from) < 30.0 and not _x.get_global_rect().has_point(ev.position)
		var on := _fan.card_at(ev.position) if tap else -1
		if _sliding: _fan.drop()
		elif on >= 0 and on != _fan.front(): _fan.bring(on)
		else:
			_from = Vector2.INF
			return
		_from = Vector2.INF
		_sliding = false
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and _from != Vector2.INF:
		var go: Vector2 = ev.position - _from
		if not _sliding and absf(go.x) > 24.0 and absf(go.x) > absf(go.y) * 1.3:
			_sliding = true
			_last = ev.position
			_fan.grab()
		if _sliding:
			_fan.pull(ev.position.x - _last.x)
			_last = ev.position
			get_viewport().set_input_as_handled()


func close() -> void:
	_from = Vector2.INF
	_sliding = false
	if not visible: return
	if not Prefs.v.calm: _drops_away()
	visible = false
	_drop_fan(true)
	Look.clear(_box)
	closed.emit()


## What was on the page sinks and fades, while the battle already goes on. Nobody can touch it.
func _drops_away() -> void:
	var gone := Control.new()
	gone.name = "Leaving"
	gone.z_index = z_index
	gone.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	var plate := Panel.new()
	plate.add_theme_stylebox_override("panel", _panel.get_theme_stylebox("panel"))
	plate.position = _scroll.position
	plate.size = _scroll.size
	gone.add_child(plate)
	add_sibling(gone)
	var t := gone.create_tween().set_parallel()
	t.tween_property(gone, "position:y", RISE, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(gone, "modulate:a", 0.0, 0.12)
	t.chain().tween_callback(gone.queue_free)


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


## Anything else, at the end of the page.
func add(c: Control) -> void:
	_box.add_child(c)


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


## A picture on its own line.
func pic(t: Texture2D, n: float) -> void:
	_box.add_child(_picture(t, Vector2(n, n)))


## A picture with its words to the right.
func beside(face: Variant, bb: String, size_ := 38, n := 150.0, keyword := Callable()) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 28)
	h.mouse_filter = MOUSE_FILTER_PASS
	if face is Control: face.size_flags_horizontal = SIZE_SHRINK_CENTER
	h.add_child(face if face is Control else _picture(face, Vector2(n, n)))
	var r := Look.rich(bb, size_, Look.PAPER, keyword)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	r.size_flags_vertical = SIZE_SHRINK_CENTER
	h.add_child(r)
	_box.add_child(h)


static func _picture(t: Texture2D, room: Vector2) -> TextureRect:
	var r := Look.picture(t, room)
	r.size_flags_vertical = SIZE_SHRINK_CENTER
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


## A choice that shows its whole effect: picture (or any piece of the screen, such as a small card), name, pills that say what it is, its
## kind, numbers and text.
func offer(face: Variant, name_: String, kind: String, bb: String, chips: Array, press: Callable,
		tapped := Callable(), off := false, tags_ := []) -> Button:
	var b := Look.button("", Look.not_on_word(press))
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
	if face: h.add_child(face if face is Control else _picture(face, Vector2(230, 207)))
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
	var says := Look.rich(bb, 35, Color(Look.PAPER, 0.92), tapped)
	v.add_child(says)
	# a button does not grow with what is inside it, so it is told how tall that is
	var fit := func() -> void: b.custom_minimum_size.y = maxf(150.0, h.get_combined_minimum_size().y + 48.0)
	h.minimum_size_changed.connect(fit)
	b.ready.connect(fit)
	_box.add_child(b)
	return b
