class_name FusePage
## Two slots, the seven cards their element can make, and the one they do make. `play` is play.gd; `play._ask.parts` has where the
## cards in the two slots are: { hand } or { pad }, null for an empty slot. `play._ask.into` is the result that was tapped.

const MADE := 560.0  ## the width of the card they make; less on a short screen
const SLOT := 230.0
const ROW := 990.0


static func show(play: Control, c: Dictionary, fx: Dictionary) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var parts: Array = play._ask.parts
	var all := Fusion.part_list(s, c)
	var two := parts.map(func(at): return Fusion.part_at(all, at))
	var way = Fusion.settle(s, c, fx, play._ask) if not null in two else null
	var slots := HBoxContainer.new()
	slots.alignment = BoxContainer.ALIGNMENT_CENTER
	slots.add_theme_constant_override("separation", 40)
	slots.add_child(_slot(play, two, 0))
	slots.add_child(_total(fx.fuse, two, way))
	slots.add_child(_slot(play, two, 1))
	sheet.add(slots)
	var one = two[0] if two[0] != null else two[1]
	var other = two[1] if two[0] != null else null
	var el: String = Fusion.element(s, fx.fuse, one, other) if one != null else (fx.fuse.el if fx.fuse.el in Cards.AFF_ELEMENTS else "")
	if el: _results(play, el, Fusion.options(s, c, fx.fuse, two[0], two[1]) if not null in two else [], way)
	var seen: String = way.into if way != null else play._ask.get("into", "")
	if seen:
		var made := Fusion.made(way) if way != null else { "name": seen, "disc": 0.0 }
		var wide := clampf(MADE - (2500.0 - play.size.y) * 0.7, 420.0, MADE)
		var card := CardFace.whole(s, seen, J.s(Cards.CARD[seen].cost), wide, play.keyword, made)
		card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		if way == null: card.modulate.a = 0.6
		sheet.add(card)
		sheet.add(CardFace.numbers(Words.chips(s, seen, -1.0, made)))
	for p in two: if p != null and p.card.get("imb"): sheet.say("%s loses the powers of its imbuing." % p.name, 36, Look.DIM)
	_cards(play, c, fx, all)
	Look.off(sheet.act(Look.button("Fuse", play._play_ask.bind({ "parts": parts, "into": play._ask.get("into", "") }), true)), way == null)


## What the two count together, and the Affinity that makes them count so.
static func _total(how: Dictionary, two: Array, way: Variant) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size.x = 170
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if null in two:
		var plus := Look.label("+", 90, Look.DIM, Look.bold)
		plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(plus)
		return v
	v.add_child(_count(Look.icon("mana", 76), J.s(way.total if way != null else two[0].cost + two[1].cost), 76, Look.PAPER))
	if way != null and way.spend:
		var drop := Control.new()
		drop.custom_minimum_size = Vector2(50, 50)
		drop.draw.connect(func(): Art.element_sign(drop, how.el, Vector2(25, 32), 50))
		v.add_child(_count(drop, "−" + J.s(how.zero), 50, Look.CORAL))
	return v


static func _count(icon: Control, n: String, size: int, color: Color) -> Control:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(icon)
	h.add_child(Look.label(n, size, color, Look.bold))
	return h


## The seven cards of the element, each under the totals that make it. The one that comes is lit; a tap reads one, or chooses it where
## the Fuse card can count in more than one way.
static func _results(play: Control, el: String, can: Array, way: Variant) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	var names := Fusion.results(el)
	for k in names.size():
		var name: String = names[k]
		var from: float = Cards.CARD[name].total
		var to: float = Cards.CARD[names[k + 1]].total - 1.0 if k + 1 < names.size() else INF
		var lit: bool = way != null and way.into == name
		var open := can.any(func(o): return o.into == name)
		var v := VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_PASS
		var band := J.s(from) + ("+" if to == INF else "–" + J.s(to) if to > from else "")
		var l := Look.label(band, 40, Look.GOLD if lit else Look.PAPER if open else Look.DIM, Look.bold)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var face := CardFace.small(name, J.s(Cards.CARD[name].cost), [], ROW / names.size() - 10.0)
		if lit: face.show_card(J.mix([face.data, { "mark": Look.GOLD }]))
		elif open: face.show_card(J.mix([face.data, { "mark": Look.SEA }]))
		elif can or play._ask.get("into", "") != name: face.modulate.a = 0.55
		_tap(play, face, func(): play._ask.into = name)
		v.add_child(face)
		row.add_child(v)
	play.sheet.add(row)


## The cards of the hand and the map that are in no slot; those that can't be used now are dimmed.
static func _cards(play: Control, c: Dictionary, fx: Dictionary, all: Array) -> void:
	var s: Dictionary = play.s
	var parts: Array = play._ask.parts
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	var places := range(s.hand.size()).filter(func(i): return not is_same(s.hand[i], c))
	var order := func(i: int) -> Array: return Look.order(s.hand[i].name, Piles.printed_cost(s, s.hand[i])) + [i]
	places.sort_custom(func(a, b): return order.call(a) < order.call(b))
	places = places.map(func(i): return { "hand": i }) + all.map(func(p): return p.at).filter(func(p): return p.has("pad"))
	play.field.focus = []
	var slot_of := {}
	for at in places: slot_of[at] = slot_for(s, c, fx, all, parts, at)
	places = places.filter(func(at): return not at in parts and (slot_of[at] >= 0 or at.has("hand")))
	var in_row := maxi(5, ceili(places.size() / ceilf(places.size() / 7.0)))
	for at in places:
		var slot: int = slot_of[at]
		var part = Fusion.part_at(all, at)
		var face := _face(s, s.hand[at.hand] if part == null else part.card, part, minf(170.0, ROW / in_row - 18.0))
		if at.has("pad"):
			face.show_card(J.mix([face.data, { "wait": "On the map" }]))
			play.field.focus.append(int(at.pad))
		if slot >= 0: _tap(play, face, func(): _put(play, slot, at))
		else: face.modulate.a = 0.35
		grid.add_child(face)
	play.sheet.add(grid)


## Which slot a tapped card goes to: the empty one, or else the second; -1 when it goes with nothing.
static func slot_for(s: Dictionary, c: Dictionary, fx: Dictionary, all: Array, parts: Array, at: Dictionary) -> int:
	var p = Fusion.part_at(all, at)
	if p == null: return -1
	var slot := 0 if parts[0] == null else 1
	var other = Fusion.part_at(all, parts[1 - slot])
	if other != null: return slot if Fusion.options(s, c, fx.fuse, p, other) else -1
	return slot if all.any(func(q): return Fusion.options(s, c, fx.fuse, p, q)) else -1


## A card as a small face, with what it counts in the fusion.
static func _face(s: Dictionary, card: Dictionary, part: Variant, width: float) -> CardFace:
	return CardFace.small(card.name, J.s(part.cost) if part != null else Hand.cost(s, card), Words.chips(s, card.name, -1.0, card), width)


static func _put(play: Control, slot: int, at: Variant) -> void:
	play._ask.parts[slot] = at
	play._ask.erase("into")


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


## One slot: the card in it, with the sign that it will be spent. A tap takes the card out.
static func _slot(play: Control, two: Array, k: int) -> Control:
	if two[k] == null:
		var p := Panel.new()
		p.custom_minimum_size = CardFace.SMALL * SLOT / CardFace.SMALL.x
		p.mouse_filter = Control.MOUSE_FILTER_PASS
		p.add_theme_stylebox_override("panel", Look.flat(Color(Look.INK, 0.6), Color(Look.GOLD, 0.6), 5, 24))
		return p
	var face := _face(play.s, two[k].card, two[k], SLOT)
	_tap(play, face, func(): _put(play, k, null))
	var gone := Look.icon("spent", 80)
	gone.position = Vector2(SLOT - 64, -20)
	gone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.add_child(gone)
	return face
