class_name FusePage
## Two slots and the card they make. The Base gives the type, the picture and the place; the Essence adds its whole effect. `play` is
## play.gd; `play._ask.parts` has where the cards in the two slots are: { hand } or { pad }, null for an empty slot.

const SLOTS := [["Base", "Becomes the card", Look.GOLD], ["Essence", "Adds all of its effect", Look.ESSENCE]]
const MADE := 640.0  ## the width of the card they make; less on a short screen


static func show(play: Control, c: Dictionary, fx: Dictionary) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var parts: Array = play._ask.parts
	var pair = Fusion.valid_parts(s, c, fx, parts) if not null in parts else null
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 44)
	slots.add_child(_slot(play, 0))
	slots.add_child(_swap(play, c, fx))
	slots.add_child(_slot(play, 1))
	sheet.add(slots)
	var made: Dictionary = Fusion.made(s, c, fx.fuse, pair[0], pair[1]) if pair else {}
	var wide := clampf(MADE - (2300.0 - play.size.y) * 0.7, 460.0, MADE)
	var card := _empty(CardFace.WHOLE * wide / CardFace.WHOLE.x, Look.DIM, "") if made.is_empty() else (
		CardFace.whole(s, made.name, Hand.cost(s, made), wide, play.keyword, made))
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sheet.add(card)
	_cards(play, c)
	Look.off(sheet.act(Look.button("Fuse", play._play_ask.bind({ "parts": parts }), true)), pair == null)


## The cards of the hand and the map that are in no slot; those that can't be used now are dimmed.
static func _cards(play: Control, c: Dictionary) -> void:
	var s: Dictionary = play.s
	var parts: Array = play._ask.parts
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	var places := range(s.hand.size()).filter(func(i): return not is_same(s.hand[i], c))
	var order := func(i: int) -> Array: return Look.order(s.hand[i].name, Piles.printed_cost(s, s.hand[i])) + [i]
	places.sort_custom(func(a, b): return order.call(a) < order.call(b))
	places = places.map(func(i): return { "hand": i }) + Fusion.part_list(s, c).map(func(p): return p.at).filter(func(p): return p.has("pad"))
	play.field.focus = []
	var slot_of := {}
	for p in places: slot_of[p] = Fusion.slot_for(s, c, parts, p)
	places = places.filter(func(p): return not p in parts and (slot_of[p] >= 0 or p.has("hand")))
	var in_row := maxi(5, ceili(places.size() / ceilf(places.size() / 7.0)))
	for p in places:
		var slot: int = slot_of[p]
		var card := _card_at(s, p)
		var face := CardFace.small(card.name, Hand.cost(s, card), Words.chips(s, card.name, -1.0, card), minf(176.0, 990.0 / in_row - 18.0))
		if p.has("pad"):
			face.show_card(J.mix([face.data, { "wait": "On the map" }]))
			play.field.focus.append(int(p.pad))
		if slot >= 0: _tap(play, face, func(): parts[slot] = p)
		else: face.modulate.a = 0.35
		grid.add_child(face)
	play.sheet.add(grid)


static func _card_at(s: Dictionary, p: Dictionary) -> Dictionary:
	return s.hand[p.hand] if p.has("hand") else J.nn(s.slots[p.pad], s.back[p.pad]).card


## A tap changes something, and the page shows what came of it.
static func _tap(play: Control, on: Control, does: Callable) -> void:
	on.mouse_filter = Control.MOUSE_FILTER_PASS
	on.gui_input.connect(func(ev):
		if not Look.let_go(ev): return
		Sound.play("tap")
		does.call()
		var y: int = play.sheet.scrolled()
		(func():
			ChoicePage.show(play)
			play.sheet.scroll_to(y)).call_deferred())


## One slot with its name: the card in it, with the sign that it will be spent, or what belongs there. A tap takes the card out.
static func _slot(play: Control, k: int) -> Control:
	var s: Dictionary = play.s
	var parts: Array = play._ask.parts
	var color: Color = SLOTS[k][2]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	var name := Look.label(SLOTS[k][0], 44, color, Look.bold)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(name)
	if parts[k] == null:
		v.add_child(_empty(CardFace.SMALL * 270.0 / CardFace.SMALL.x, color, SLOTS[k][1]))
		return v
	var card := _card_at(s, parts[k])
	var face := CardFace.small(card.name, Hand.cost(s, card), Words.chips(s, card.name, -1.0, card), 270)
	face.show_card(J.mix([face.data, { "mark": color }]))
	_tap(play, face, func(): parts[k] = null)
	var gone := Look.icon("spent", 84)
	gone.position = Vector2(270 - 74, -22)
	gone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(gone)
	v.add_child(face)
	return v


static func _empty(room: Vector2, color: Color, words: String) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = room
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override("panel", Look.flat(Color(Look.INK, 0.6), Color(color, 0.6), 5, 24))
	var says := Look.label(words, 36, Look.DIM)
	says.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 22)
	says.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	says.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	says.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(says)
	return p


## The button between the slots: the Base becomes the Essence and the Essence the Base.
static func _swap(play: Control, c: Dictionary, fx: Dictionary) -> Control:
	var parts: Array = play._ask.parts
	var other := [parts[1], parts[0]]
	var can: bool = Fusion.valid_parts(play.s, c, fx, other) != null if not null in parts else false
	var b := Control.new()
	b.custom_minimum_size = Vector2(110, 110)
	b.draw.connect(func():
		b.draw_style_box(Look.flat(Look.SLATE, Color.TRANSPARENT, 0, 26), Rect2(Vector2.ZERO, b.size))
		for way in [-1.0, 1.0]:
			var from := b.size * 0.5 + Vector2(-27 * way, -13 * way)
			var to := from + Vector2(54 * way, 0)
			b.draw_line(from, to, Look.PAPER, 6, true)
			b.draw_polyline([to + Vector2(-15 * way, -13), to, to + Vector2(-15 * way, 13)], Look.PAPER, 6, true))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if can: _tap(play, b, func(): play._ask.parts = other)
	else: b.modulate.a = 0.25
	return b
