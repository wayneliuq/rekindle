class_name DeckPage
extends RefCounted
## The decks. The open one lies on the table, every card in sight; all other cards are the hand below. A card goes in by its +, by
## dragging, or all copies at once with a double tap; dropped on a card of the deck, the two swap. Holding a card shows what goes with
## it. Every change is kept at once and can be undone; a deck goes to the next castle as soon as it has 30 cards.

const HERO := "hero"  ## the part of the page that is the hero's own page
const SORTS := ["Cost", "Rarity", "Element", "Type"]
const ELEMENTS := ["Water", "Fire", "Earth", "Frost", "Neutral"]
const RARITY := ["Common", "Uncommon", "Rare"]
const TYPES := [["Turret", "turret"], ["Equip", "equip"], ["Trap", "fort"], ["Monument", "monument"], ["Spell", "spell"]]
const HOLD := 0.43
const TWICE := 0.25  ## seconds in which a second tap makes a double tap
const SMALL := 118.0  ## a card on the table smaller than this is hard to hit, so the first tap opens the whole deck

var part := ""
var sort := "Cost"
var up := true
var elements := []
var types := []
var word := ""  ## a keyword all cards shown must have
var mate := ""  ## the card whose partners are shown
var hers := ""  ## spell or equip: the cards the hero can take along
var search = null  ## what is typed, or null while not searching
var grid := false  ## the hand fills the page
var spread := false  ## the deck fills the page
var past := []

var c: Castle
var root: VBoxContainer
var strip: HBoxContainer
var total: Button
var kit_row: HBoxContainer
var kit_box: Control
var felt: PanelContainer
var tiles: Control
var base: HBoxContainer
var filters: HBoxContainer
var rail: HBoxContainer
var words: ScrollContainer
var bar: DeckBar
var hand: DeckHand
var toast: PanelContainer
var menu: Control
var ghost: Control
var field: LineEdit
var seen := []  ## the cards of the hand: one whose last copy was taken stays, dark, until the hand is sorted or filtered again
var _press := {}
var _tapped := {}
var _tight := false
var _say := 0
var _hop := ""
var _room := Vector2.ZERO
var _where := 0.0


# ---------------- what other pages ask ----------------
## Is there a hero who joined and has not been looked at yet?
static func met(d: Dictionary) -> bool:
	return Dynasty.hero_arrived(d) and Dynasty.heroes_open(d).any(func(id): return id != "tallow" and not Dynasty.learned(d, "hero:" + id))


func rank(castle: Castle, id: String) -> int:
	return Heroes.rank_at(id, castle.play.hero_deeds(id))


func _rank(castle: Castle) -> int:
	return rank(castle, Decks.open(castle.d).hero)


func kit(castle: Castle) -> Array:
	return Decks.kit(castle.d, _rank(castle))


## The owned cards that go with this one.
func partners(castle: Castle, name: String) -> Array:
	return Combos.partners(name, _mine(castle))


func _mine(castle: Castle) -> Array:
	var m: Dictionary = castle.d.meta
	return Meta.pool(m).map(func(x): return x.name).filter(func(n): return J.nn(m.owned.get(n), 0.0) > 0.0)


## − 2 in deck + for the page of a card.
func counter(castle: Castle, name: String, after: Callable) -> Control:
	return _steps(Decks.open(castle.d).cards.count(name), " in deck", Decks.left(castle.d, name, _rank(castle)) > 0, func(by: int):
		did(castle, func(): Decks.add(castle.d, name) if by > 0 else Decks.take(castle.d, name))
		after.call())


func hero_counter(castle: Castle, name: String, after: Callable) -> Control:
	var r := _rank(castle)
	var more := Decks.left(castle.d, name, r) > 0 and Decks.room(castle.d, name, r)
	return _steps(kit(castle).count(name), " with " + Words.hero(Decks.open(castle.d).hero).name, more, func(by: int):
		did(castle, func(): Decks.give(castle.d, name, by, r))
		after.call())


func _steps(have: int, text: String, more: bool, step: Callable) -> Control:
	var less := Look.button("−", step.bind(-1))
	var plus := Look.button("+", step.bind(1))
	less.disabled = have == 0
	plus.disabled = not more
	for b in [less, plus]:
		b.custom_minimum_size = Vector2(130, 110)
		Look.fill(b, Color(Look.SLATE, 0.3) if b.disabled else Look.SLATE, 20)
	var n := Look.label("%d%s" % [have, text], 40, Look.PAPER if have else Look.DIM, Look.bold)
	n.custom_minimum_size.x = 380
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Parts.line([less, n, plus], 30)


# ---------------- changes ----------------
func did(castle: Castle, change: Callable) -> void:
	var m: Dictionary = castle.d.meta
	Decks.all(castle.d)
	past.append([m.decks.duplicate(true), m.deckAt, m.deckGo])
	if past.size() > 60: past.pop_front()
	change.call()
	Decks.touch(castle.d)
	castle.play.save()


func _did(change: Callable) -> void:
	did(c, change)
	draw()


func undo() -> void:
	if past.is_empty(): return
	var was: Array = past.pop_back()
	var m: Dictionary = c.d.meta
	m.decks = was[0]
	m.deckAt = was[1]
	m.deckGo = was[2]
	Decks.touch(c.d)
	c.play.save()
	seen = []
	draw()


func _deck() -> Dictionary: return Decks.open(c.d)


func left(n: String) -> int: return Decks.left(c.d, n, _rank(c))


func add(n: String) -> void:
	if left(n) < 1: return
	_hop = n
	Sound.play("lift")
	_did(func(): Decks.add(c.d, n))


func add_all(n: String) -> void:
	var k := left(n)
	if k < 1: return
	_hop = n
	Sound.play("lift")
	_did(func(): Decks.add(c.d, n, k))
	if k > 1: say("%d × %s" % [k, n], undo)


func take_all(n: String) -> void:
	var k: int = _deck().cards.count(n)
	_did(func(): Decks.take(c.d, n, k))
	if k > 1: say("%d × %s out" % [k, n], undo)


func swap(n: String, out: String) -> void:
	if left(n) < 1 or n == out: return
	_hop = n
	Sound.play("lift")
	_did(func():
		Decks.take(c.d, out)
		Decks.add(c.d, n))
	say("%s for %s" % [n, out], undo)


func fill() -> void:
	var got := [""]
	_did(func(): got[0] = Decks.fill(c.d, _rank(c)))
	Sound.play("learn")
	say("%s deck filled" % got[0] if Decks.full(_deck()) else "You own too few cards to fill the deck", undo)


## Shows what goes with a card: the hand has only those, and the rest of the table goes dark.
func mates(n: String) -> void:
	if partners(c, n).is_empty():
		say("No special partners for " + n)
		return
	Prefs.buzz(12)
	_clear()
	mate = n
	again()


func _clear() -> void:
	word = ""
	mate = ""
	hers = ""
	search = null
	elements = []
	types = []
	grid = false
	spread = false


func pick(i: int) -> void:
	_hush()
	past = []
	mate = ""
	hers = ""
	spread = false
	seen = []
	Decks.pick(c.d, i)
	c.play.save()
	c.refresh()


# ---------------- the page ----------------
func enter(castle: Castle) -> void:
	if c != castle: past = []
	seen = []
	if part == HERO:
		part = ""
		if Dynasty.hero_arrived(castle.d): HeroPage.open(castle, Decks.open(castle.d).hero)


func head(castle: Castle, box: HBoxContainer) -> void:
	c = castle
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	s.scroll_deadzone = 16
	s.custom_minimum_size.y = 206
	strip = Parts.line([], 14)
	s.add_child(strip)
	box.add_child(Parts.grow(s))
	total = Look.fill(Look.button("", summary), Color(Look.PANEL, 0.94))
	total.custom_minimum_size = Vector2(190, 116)
	box.add_child(Parts.middle(total))


func build(castle: Castle, box: VBoxContainer) -> void:
	c = castle
	if hand: _where = hand.at
	_press = {}
	_room = Vector2.ZERO
	root = Parts.column(16)
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(root)
	kit_row = Parts.line([], 12)
	kit_box = PanelContainer.new()
	kit_box.add_theme_stylebox_override("panel", Look.box(Color("2a1a3d"), Color.TRANSPARENT, 5, 26, 14))
	kit_box.add_child(kit_row)
	felt = PanelContainer.new()
	felt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_lit(felt, false)
	var inside := Parts.column(8)
	var deck := Look.label("Deck", 34, Color(Look.DIM, 0.8), Look.bold)
	deck.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inside.add_child(deck)
	tiles = Control.new()
	tiles.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tiles.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tiles.resized.connect(func(): if tiles.size != _room: _tiles())
	inside.add_child(tiles)
	base = Parts.line([], 14)
	base.custom_minimum_size.y = 104
	inside.add_child(base)
	felt.add_child(inside)
	filters = Parts.line([], 10)
	rail = Parts.line([], 14)
	words = ScrollContainer.new()
	words.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	words.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	words.scroll_deadzone = 16
	words.custom_minimum_size.y = 84
	hand = DeckHand.new()
	hand.at = _where
	hand.face = func(n: String, w: float) -> CardFace: return CardFace.small(n, _cost(n), Words.chips(c.next, n), w)
	hand.count = left
	hand.slid.connect(_mark)
	hand.gui_input.connect(_hand_input)
	for n in [kit_box, felt, filters, rail, words, hand]: root.add_child(n)
	draw()


func _cost(n: String) -> String:
	return J.s(Cards.ranked_cost(n, Meta.rank_of(c.d.meta, n)))


func _price(n: String) -> float:
	var v := _cost(n)
	return float(v) if v.is_valid_float() else 99.0


func _group(n: String, by: String) -> int:
	var x: Dictionary = Cards.CARD[n]
	match by:
		"Cost": return mini(5, int(_price(n)))
		"Rarity": return RARITY.find(x.rarity)
		"Element": return ELEMENTS.find(x.element)
	return TYPES.map(func(t): return t[0]).find(x.type)


func _order(list: Array, by := sort, rising := up) -> Array:
	var side := 1 if rising else -1
	var keys := {}
	for n in list: keys[n] = [_group(n, by) * side, _price(n), _group(n, "Type"), n]
	var out := list.duplicate()
	out.sort_custom(func(a, b): return keys[a] < keys[b])
	return out


## Does a card pass the filters?
func shows(n: String) -> bool:
	var x: Dictionary = Cards.CARD[n]
	if elements and not elements.has(x.element) or types and not types.has(x.type): return false
	if mate and n != mate and Combos.pair(mate, n) == 0: return false
	if hers and Heroes.fits(n) != hers: return false
	if word and not _keywords(n).has(word): return false
	return not search or ("%s %s %s %s" % [n, x.text, x.element, x.type]).to_lower().contains(search.to_lower())


static var _said := {}
static func _keywords(n: String) -> Array:
	if not _said.has(n):
		var out := []
		for m in Words._finder.search_all(J.nn(Cards.CARD[n].text, "")):
			var k: String = Words._words[m.get_string()].word
			if not out.has(k) and not k in ["Aim", "Status", "Lasts", "Spent", "Activates in", "Countdown", "Swift", "Armoured", "Shattering", "Burrowing"]: out.append(k)
		_said[n] = out
	return _said[n]


## Draws everything again after a change; the hand stays where it was slid to.
func draw() -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree(): return
	if _deck().cards.is_empty(): spread = false
	_close_menu()
	_strip()
	kit_box.visible = Dynasty.hero_arrived(c.d)
	if kit_box.visible: _kit()
	felt.visible = not grid
	for n in [filters, rail, hand]: n.visible = not spread
	words.visible = search != null and not word and not spread
	_filters()
	_rail()
	if words.visible: _words()
	if felt.visible: _tiles()
	_hand()
	_hop = ""


## The same, from the start of the hand.
func again() -> void:
	seen = []
	if hand: hand.at = 0.0
	draw()


func _strip() -> void:
	Look.clear(strip)
	var list := Decks.all(c.d)
	var at := int(c.d.meta.deckAt)
	for i in list.size():
		var x: Dictionary = list[i]
		var b := _deck_button(DeckTile.face(x.hero, Vector2(146, 146)) if Dynasty.hero_arrived(c.d) else null, x.name, i == at, func(): summary() if i == at else pick(i))
		if not Decks.full(x):
			Parts.badge(b, str(x.cards.size()))
			b.get_child(-1).offset_top = 0
		elif i == int(c.d.meta.deckGo) and list.size() > 1:
			var home := Parts.pill(["@house"], false)
			b.add_child(home)
			home.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
			home.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		strip.add_child(b)
	if list.size() < Decks.MOST: strip.add_child(_deck_button(null, "New", false, fresh))
	var n: int = _deck().cards.size()
	total.text = "%d/%s" % [n, J.s(Meta.DECK_SIZE)]
	total.add_theme_font_size_override("font_size", 52)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]: total.add_theme_color_override(state, Look.PAPER if n == int(Meta.DECK_SIZE) else Look.CORAL)


func _deck_button(face: Control, name: String, on: bool, press: Callable) -> Button:
	var b := Look.fill(Look.button("", press))
	b.custom_minimum_size = Vector2(172, 206)
	var v := Parts.column(4)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_top = 14
	if face == null:
		face = Control.new()
		face.custom_minimum_size = Vector2(146, 146)
		face.draw.connect(func():
			face.draw_style_box(Look.box(Color(Look.PANEL, 0.94), Look.SLATE, 4, 18), Rect2(Vector2.ZERO, face.size))
			if name == "New": for w in [Vector2(26, 0), Vector2(0, 26)]: face.draw_line(face.size * 0.5 - w, face.size * 0.5 + w, Look.PAPER, 8.0)
			else: face.draw_texture_rect(Art.icon("cards"), Rect2(face.size * 0.5 - Vector2(40, 40), Vector2(80, 80)), false))
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if on and face is DeckTile: face.chosen = true
	v.add_child(face)
	var l := Look.label(name, 32, Look.PAPER if on else Look.DIM, Look.bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Look.fit(l, 168.0)
	v.add_child(l)
	b.add_child(v)
	return b


## The hero and what they take along.
func _kit() -> void:
	Look.clear(kit_row)
	var id: String = _deck().hero
	var r := _rank(c)
	var with := kit(c)
	var room := Vector2(minf(146.0, (c.size.x - Look.EDGE * 2.0 - 28.0 - 12.0 * r * 2.0) / (1.0 + r * 2.0)), 132)
	var face := DeckTile.face(id, room)
	face.gui_input.connect(func(ev): if _is_tap(ev): HeroPage.open(c, id))
	if met(c.d): Parts.badge(face, Parts.DOT)
	kit_row.add_child(face)
	for kind in ["spell", "equip"]:
		var names := with.filter(func(n): return Heroes.fits(n) == kind)
		for i in r:
			if i < names.size(): kit_row.add_child(_tile(names[i], 1, "kit", room))
			else:
				var e := DeckTile.empty(kind, room)
				e.gui_input.connect(func(ev): if _is_tap(ev):
					_clear()
					hers = kind
					again()
					say("Drag a card here"))
				kit_row.add_child(e)


func _is_tap(ev: InputEvent) -> bool:
	return ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed


func _tile(n: String, copies: int, from: String, room: Vector2) -> DeckTile:
	var t := DeckTile.of(n, _cost(n), copies, room)
	t.modulate.a = 1.0 if shows(n) else 0.25
	t.gui_input.connect(_tile_input.bind(t, from))
	return t


## Every card of the deck in sight, at the largest size at which all of them fit without covering each other: [width, height].
static func fit(n: int, room: Vector2, gap: float, few: int, tall: float) -> Vector2:
	var best := Vector2.ZERO
	var top := 0.0
	for columns in range(few, 12):
		var rows := ceilf(n / float(columns))
		var w := floorf((room.x - gap * (columns - 1)) / columns)
		var h := minf(w * tall, floorf((room.y - gap * (rows - 1)) / rows))
		var good := minf(w, h * 1.25)
		if good > top:
			top = good
			best = Vector2(minf(w, floorf(h * 1.3)), h)
	return best


func _tiles() -> void:
	_room = tiles.size
	Look.clear(tiles)
	var deck := _deck()
	var names := _order(J.once(deck.cards), "Cost", true)
	var gap := 26.0 if spread else 20.0
	var s := fit(names.size(), tiles.size - Vector2(0, 8), gap, 4 if spread else 5, 1.3 if spread else 0.97) if names else Vector2.ZERO
	_tight = minf(s.x, s.y) < SMALL
	var columns := maxi(1, int((tiles.size.x + gap) / (s.x + gap)))
	for i in names.size():
		var t := _tile(names[i], deck.cards.count(names[i]), "deck", s)
		t.named = spread
		t.chosen = mate == names[i]
		t.size = s
		var row := i / columns
		var here := mini(columns, names.size() - row * columns)
		t.position = Vector2((tiles.size.x - here * (s.x + gap) + gap) * 0.5 + (i % columns) * (s.x + gap), 8 + row * (s.y + gap))
		tiles.add_child(t)
		if _hop == names[i] and not Prefs.v.calm:
			t.pivot_offset = s * 0.5
			t.scale = Vector2(1.18, 1.18)
			t.create_tween().tween_property(t, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if names.is_empty():
		var l := Look.label("Drag your favorite cards up here", 46, Color(Look.DIM, 0.9))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tiles.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_base()


## Under the cards: how many there are of each cost, and what can be done with the deck.
func _base() -> void:
	Look.clear(base)
	var deck := _deck()
	var by := [0, 0, 0, 0, 0, 0]
	for n in deck.cards: by[_group(n, "Cost")] += 1
	var curve := Look.fill(Look.button("", summary))
	curve.custom_minimum_size.y = 104
	curve.draw.connect(func():
		var w := (curve.size.x - 5 * 14.0) / 6.0
		for i in 6:
			var h := maxf(5.0, 62.0 * by[i] / maxf(8.0, by.max()))
			var x := i * (w + 14.0)
			curve.draw_style_box(Look.box(Look.BRONZE, Color.TRANSPARENT, 0, 6), Rect2(x, 66 - h, w, h))
			curve.draw_string(Look.bold, Vector2(x, 99), "5+" if i == 5 else str(i), HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color("d8cba9")))
	base.add_child(Parts.grow(curve))
	if deck.cards and not Decks.full(deck) and deck.cards.size() < int(Meta.DECK_SIZE): base.add_child(Look.deal(["Fill my deck"], fill, true))
	if deck.cards: base.add_child(_arrow(not spread, func():
		spread = not spread
		draw()))
	if past:
		var u := _sign(func(b: Button):
			var m := b.size * 0.5
			b.draw_arc(m + Vector2(2, 8), 20.0, -PI * 0.5, PI * 0.5, 16, Look.PAPER, 6.5, true)
			b.draw_line(m + Vector2(3, -12), m + Vector2(-20, -12), Look.PAPER, 6.5, true)
			b.draw_line(m + Vector2(3, 28), m + Vector2(-8, 28), Look.PAPER, 6.5, true)
			b.draw_polyline([m + Vector2(-9, -25), m + Vector2(-22, -12), m + Vector2(-9, 1)], Look.PAPER, 6.5, true), undo)
		base.add_child(u)


## A square button with a drawing.
func _sign(art: Callable, press: Callable) -> Button:
	var b := Look.fill(Look.button("", press), Look.SLATE, 20)
	b.custom_minimum_size = Vector2(112, 104)
	b.draw.connect(art.bind(b))
	return b


func _arrow(down: bool, press: Callable) -> Button:
	var y := 9.0 if down else -9.0
	return _sign(func(b: Button): b.draw_polyline([b.size * 0.5 + Vector2(-20, -y), b.size * 0.5 + Vector2(0, y), b.size * 0.5 + Vector2(20, -y)], Look.PAPER, 7.0, true), press)


func _filters() -> void:
	Look.clear(filters)
	var mine := _mine(c)
	for e in ELEMENTS:
		if not mine.any(func(n): return Cards.CARD[n].element == e): continue
		filters.add_child(_filter(elements, e, func(b: Button): Art.element_sign(b, e, b.size * 0.5, 74.0)))
	for t in TYPES:
		if not mine.any(func(n): return Cards.CARD[n].type == t[0]): continue
		filters.add_child(_filter(types, t[0], func(b: Button): b.draw_texture_rect(Art.icon(t[1]), Rect2(b.size * 0.5 - Vector2(33, 33), Vector2(66, 66)), false)))


func _filter(on: Array, what: String, art: Callable) -> Button:
	var b := _sign(art, func():
		if on.has(what): on.erase(what)
		else: on.append(what)
		again())
	b.custom_minimum_size = Vector2(40, 104)
	if on.has(what): Look.fill(b, Look.GOLD.darkened(0.25), 20)
	return Parts.grow(b)


## Sorting, a bar to jump along the hand, searching, and the whole collection.
func _rail() -> void:
	if search != null and field and is_instance_valid(field) and field.is_inside_tree(): return  # the keyboard stays
	Look.clear(rail)
	field = null
	bar = null
	if search != null:
		field = LineEdit.new()
		field.text = search
		field.placeholder_text = "Name or word"
		field.custom_minimum_size.y = 104
		field.add_theme_font_size_override("font_size", 44)
		field.add_theme_color_override("font_color", Look.PAPER)
		for state in ["normal", "focus"]: field.add_theme_stylebox_override(state, Look.box(Look.SLATE, Look.GOLD, 4, 20, 24))
		field.text_changed.connect(func(t: String):
			search = t
			again())
		rail.add_child(Parts.grow(field))
		var x := Look.fill(Look.deal(["@close"], _done_searching), Look.SLATE, 20)
		x.custom_minimum_size = Vector2(112, 104)
		rail.add_child(x)
		return
	var by := Look.fill(Look.deal([sort, "▲" if up else "▼"], _sorts), Look.SLATE, 20)
	by.custom_minimum_size = Vector2(200, 104)
	rail.add_child(by)
	bar = DeckBar.new()
	bar.groups = { "Cost": ["0", "1", "2", "3", "4", "5+"], "Rarity": RARITY, "Element": ELEMENTS, "Type": TYPES.map(func(t): return "@" + t[1]) }[sort]
	bar.down = not up
	bar.jumped.connect(func(g: int):
		for i in seen.size():
			var k := _group(seen[i], sort)
			if (k >= g) if up else (k <= g):
				hand.to(i)
				return
		hand.to(seen.size() - 1))
	rail.add_child(Parts.grow(bar))
	if word or mate or hers:
		var chip := Look.deal([word if word else "", "@close"], func():
			word = ""
			mate = ""
			hers = ""
			again(), true, 36)
		if mate or hers:
			var f := DeckTile.of(mate, "", 1, Vector2(76, 76)) if mate else DeckTile.face(_deck().hero, Vector2(76, 76))
			f.mouse_filter = Control.MOUSE_FILTER_IGNORE
			f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			chip.get_child(0).get_child(0).replace_by(f)
		chip.custom_minimum_size.y = 104
		rail.add_child(chip)
	else:
		rail.add_child(_sign(func(b: Button):
			var m := b.size * 0.5
			b.draw_arc(m + Vector2(-5, -5), 17.0, 0, TAU, 24, Look.PAPER, 6.5, true)
			b.draw_line(m + Vector2(8, 8), m + Vector2(22, 22), Look.PAPER, 7.5, true), func():
				search = ""
				grid = true
				again()
				field.grab_focus()))
	rail.add_child(_arrow(grid, func():
		grid = not grid
		again()))
	_mark()


func _done_searching() -> void:
	search = null
	grid = false
	Look.clear(rail)
	again()


func _mark() -> void:
	if bar and is_instance_valid(bar) and seen: bar.show_on(_group(seen[clampi(hand.front(), 0, seen.size() - 1)], sort))


func _sorts() -> void:
	if menu:
		_close_menu()
		return
	var v := Parts.column(8)
	for s in SORTS:
		var b := Look.fill(Look.deal([s] + (["▲" if up else "▼"] if s == sort else []), func():
			if s == sort: up = not up
			else:
				sort = s
				up = true
			_close_menu()
			again()), Parts.ON if s == sort else Look.SLATE, 18)
		b.custom_minimum_size = Vector2(300, 104)
		v.add_child(b)
	menu = Control.new()  # a tap beside the choices closes them
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu.gui_input.connect(func(ev): if _is_tap(ev): _close_menu())
	var p := Parts.plate(v)
	p.get_theme_stylebox("panel").set_content_margin_all(12)
	menu.add_child(p)
	c.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.position = c.get_global_transform().affine_inverse() * rail.global_position - Vector2(0, p.get_combined_minimum_size().y + 12)


func _close_menu() -> void:
	if menu and is_instance_valid(menu): menu.queue_free()
	menu = null


## The words most of your cards have, to search by with one tap.
func _words() -> void:
	if words.get_child_count(): return
	var n := {}
	for x in _mine(c): for k in _keywords(x): n[k] = n.get(k, 0) + 1
	var list := n.keys()
	list.sort_custom(func(a, b): return [-n[a], a] < [-n[b], b])
	words.add_child(Parts.line(list.slice(0, 20).map(func(k): return _word(k, n[k])), 12))


func _word(k: String, n: int) -> Button:
	var b := Look.fill(Look.deal([k, str(n)], show_word.bind(k), false, 36), Look.SLATE, 40)
	b.custom_minimum_size.y = 84
	b.get_child(0).get_child(1).add_theme_color_override("font_color", Look.GOLD)
	return b


func show_word(k: String) -> void:
	c.pop.close()
	_clear()
	word = k
	Look.clear(rail)
	again()


func _hand() -> void:
	var r := _rank(c)
	var free := Decks.spare(c.d, r)
	seen = _order(_mine(c).filter(func(n): return shows(n) and (free.has(n) or seen.has(n) or search != null)))
	hand.size_flags_vertical = Control.SIZE_EXPAND_FILL if grid else Control.SIZE_FILL
	hand.custom_minimum_size.y = 0.0 if grid else 470.0 if c.size.y > 2300.0 else 372.0
	hand.count = func(n: String) -> int: return free.get(n, 0)
	hand.show_cards(seen, grid)
	if hand.has_node("none"): hand.get_node("none").free()
	if seen.is_empty():
		var l := Look.label("No cards here", 44, Look.DIM)
		l.name = "none"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hand.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_mark()


## A short line over the hand, with a way back.
func say(text: String, back := Callable()) -> void:
	_hush()
	_say += 1
	var mine := _say
	var row := Parts.line([Look.label(text, 40, Look.PAPER, Look.bold)], 30)
	if back.is_valid():
		var b := Look.fill(Look.button("Undo", func():
			_hush()
			back.call()))
		b.custom_minimum_size.y = 84
		b.add_theme_color_override("font_color", Look.GOLD)
		row.add_child(b)
	toast = Parts.plate(row, Color(Look.BRONZE, 0.7), Color("24364a"))
	for side in ["top", "bottom"]: toast.get_theme_stylebox("panel").set("content_margin_" + side, 10)
	row.custom_minimum_size.y = 84
	c.add_child(toast)
	c.move_child(toast, c.pop.get_index())
	var s := toast.get_combined_minimum_size()
	var over: Control = hand if grid or spread else filters
	var y := c.size.y - 420.0 if grid or spread else over.global_position.y / c.get_global_transform().get_scale().y
	toast.position = Vector2((c.size.x - s.x) * 0.5, y)
	await c.get_tree().create_timer(5.0 if back.is_valid() else 2.4).timeout
	if mine == _say: _hush()


func _hush() -> void:
	if toast and is_instance_valid(toast): toast.queue_free()
	toast = null


# ---------------- fingers ----------------
## Every card listens the same way: a tap opens the card, two move all copies, holding shows partners, and a drag takes the card along.
func _tile_input(ev: InputEvent, t: DeckTile, from: String) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		_press = { "name": t.id, "from": from, "at": t.get_global_transform() * ev.position, "node": t, "time": 0.0, "how": "" }
	else: _follow(ev, t)


func _hand_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed:
		var i := hand.under(ev.position)
		hand.speed = 0.0
		_press = { "name": seen[i] if i >= 0 else "", "i": i, "from": "hand", "at": hand.get_global_transform() * ev.position, "node": hand, "time": 0.0, "how": "", "plus": i >= 0 and left(seen[i]) > 0 and hand.on_plus(i, ev.position) }
	elif ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if ev.pressed: hand.slide(120.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -120.0)
	else: _follow(ev, hand)


func _follow(ev: InputEvent, on: Control) -> void:
	if _press.is_empty() or not ev is InputEventMouse: return
	var p: Vector2 = on.get_global_transform() * ev.position
	var go: Vector2 = p - _press.at
	if ev is InputEventMouseMotion:
		if _press.how == "":
			if go.length() < 26.0: return
			var across := absf(go.x) > absf(go.y) * 1.1
			if _press.from == "hand" and (grid or across or not _press.name): _press.how = "slide"
			elif _press.from == "hand" and (go.y > 0.0 or left(_press.name) < 1): _press.how = "none"
			else:
				_press.how = "drag"
				_lift(_press.name)
		if _press.how == "slide":
			var by: float = ev.relative.y if grid else ev.relative.x
			hand.slide(by)
			hand.speed = 0.0
			_press.speed = ev.velocity.y if grid else ev.velocity.x
			_press.moved = Time.get_ticks_msec()
		elif _press.how == "drag": _carry(p)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
		var was := _press
		_press = {}
		match was.how:
			"slide": if Time.get_ticks_msec() - was.get("moved", 0) < 60: hand.speed = clampf(was.get("speed", 0.0), -6000.0, 6000.0)
			"drag": _drop(was, p)
			"": _tap(was)


func _tap(was: Dictionary) -> void:
	if not was.name: return
	if was.get("plus"):
		add(was.name)
		return
	if was.from == "deck" and _tight and not spread:
		spread = true
		draw()
		return
	if _tapped and _tapped.name == was.name and _tapped.from == was.from and was.from != "kit":
		_tapped = {}
		if was.from == "hand": add_all(was.name)
		else: take_all(was.name)
		return
	_tapped = { "name": was.name, "from": was.from, "time": TWICE }


func tick(_c: Castle) -> void: pass


## Once a frame: holding, and a tap that stays a single one.
func frame(dt: float) -> void:
	if _press and _press.how == "" and _press.name:
		_press.time += dt
		if _press.time > HOLD:
			var n: String = _press.name
			_press.how = "none"
			mates(n)
	if _tapped:
		_tapped.time -= dt
		if _tapped.time <= 0.0:
			var was := _tapped
			_tapped = {}
			_hush()
			Sound.play("tap")
			c.show_card(was.name, seen if was.from == "hand" else kit(c) if was.from == "kit" else _order(J.once(_deck().cards), "Cost", true))


func _lift(n: String) -> void:
	ghost = CardFace.small(n, _cost(n), Words.chips(c.next, n), 300.0)
	ghost.rotation = deg_to_rad(-4)
	c.add_child(ghost)
	Sound.play("lift")
	Prefs.buzz(8)


func _carry(p: Vector2) -> void:
	ghost.position = c.get_global_transform().affine_inverse() * p - ghost.size * Vector2(0.5, 0.8)
	var to := _target(p)
	for t in tiles.get_children(): if t is DeckTile: t.over = to.get("tile") == t
	_lit(felt, to.get("to") == "deck")
	kit_box.get_theme_stylebox("panel").border_color = Look.GOLD if to.get("to") == "kit" else Color.TRANSPARENT


func _lit(box: PanelContainer, on: bool) -> void:
	var b := Look.box(Color("24332f"), Look.GOLD if on else Color(Look.BRONZE, 0.5), 5, 34, 22)
	b.content_margin_top = 4
	b.content_margin_bottom = 12
	box.add_theme_stylebox_override("panel", b)


## Where a card would go if it were let go here.
func _target(p: Vector2) -> Dictionary:
	if _press.is_empty(): return {}
	var n: String = _press.name
	var from: String = _press.from
	if kit_box.visible and kit_box.get_global_rect().grow(10).has_point(p):
		return { "to": "kit" } if from != "kit" and Decks.room(c.d, n, _rank(c)) else {}
	if felt.visible and felt.get_global_rect().has_point(p):
		if from == "deck": return {}
		if from == "hand":
			for t in tiles.get_children():
				if t is DeckTile and t.id != n and t.get_global_rect().grow(10).has_point(p): return { "to": "swap", "tile": t }
		return { "to": "deck" }
	return { "to": "hand" } if from != "hand" and p.y > felt.get_global_rect().end.y else {}


func _drop(was: Dictionary, p: Vector2) -> void:
	_press = was
	var to := _target(p)
	_press = {}
	_let_go()
	match to.get("to", ""):
		"": return
		"swap": swap(was.name, to.tile.id)
		var where:
			_hop = was.name
			Sound.play("lift")
			_did(func():
				if was.from == "deck": Decks.take(c.d, was.name)
				if was.from == "kit": Decks.give(c.d, was.name, -1, _rank(c))
				if where == "kit": Decks.give(c.d, was.name, 1, _rank(c))
				if where == "deck": Decks.add(c.d, was.name))


func _let_go() -> void:
	if ghost and is_instance_valid(ghost): ghost.queue_free()
	ghost = null
	_lit(felt, false)
	kit_box.get_theme_stylebox("panel").border_color = Color.TRANSPARENT
	for t in tiles.get_children(): if t is DeckTile: t.over = false


# ---------------- whole decks ----------------
func fresh() -> void:
	var box := c.pop.page()
	c.pop.head("Choose a hero", 72)
	var open := Dynasty.heroes_open(c.d)
	var g := Parts.grid(4)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id in open: g.add_child(Parts.tile(HeroCard.small(id, rank(c, id), 220.0), _make.bind(id, [])))
	box.add_child(g)
	var f := _entry("Or paste a deck code", "")
	f.text_changed.connect(func(t: String):
		var got := Decks.read(c.d, t)
		if got: _make(got.hero, got.cards))
	box.add_child(f)


func _entry(hint: String, now: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = now
	f.placeholder_text = hint
	f.custom_minimum_size.y = 116
	f.add_theme_font_size_override("font_size", 42)
	f.add_theme_color_override("font_color", Look.PAPER)
	for state in ["normal", "focus"]: f.add_theme_stylebox_override(state, Look.box(Look.SLATE, Color.TRANSPARENT, 0, 20, 26))
	return f


func _make(id: String, cards: Array) -> void:
	c.pop.close()
	_clear()
	Decks.fresh(c.d, id, cards)
	pick(int(c.d.meta.deckAt))
	await c.get_tree().process_frame
	if is_instance_valid(strip): (strip.get_parent() as ScrollContainer).scroll_horizontal = 9999


## The deck at a glance: kinds, elements, the average cost, what is missing, and its words. `deal` is a hand drawn to try the deck.
func summary(deal := []) -> void:
	var deck := _deck()
	var names: Array = deck.cards
	var box := c.pop.page()
	c.pop.head(deck.name, 72)
	var many := func(what: String, is_: String) -> String: return str(names.filter(func(n): return Cards.CARD[n][what] == is_).size())
	var row := func(list: Array) -> void:
		var h := Parts.line([], 10)
		for x in list:
			var one := Parts.line([x[0], Look.label(x[1], 44, Look.PAPER if x[1] != "0" else Look.DIM, Look.bold)], 10)
			one.alignment = BoxContainer.ALIGNMENT_CENTER
			h.add_child(Parts.grow(one))
		box.add_child(h)
	row.call(TYPES.map(func(t): return [Look.icon(t[1], 58), many.call("type", t[0])]))
	var costs := names.map(_price).filter(func(v): return v < 99.0)
	var mean: float = costs.reduce(func(a, b): return a + b, 0.0) / maxf(1.0, costs.size())
	var elements_ := ELEMENTS.filter(func(e): return many.call("element", e) != "0" or e != "Frost")
	row.call(elements_.map(func(e): return [_element(e), many.call("element", e)]) + [[Look.icon("mana", 58), "%.1f" % mean]])
	var lacks := Combos.lacks(names)
	if lacks:
		var h := HFlowContainer.new()
		h.alignment = FlowContainer.ALIGNMENT_CENTER
		for side in ["h_separation", "v_separation"]: h.add_theme_constant_override(side, 14)
		for l in lacks:
			var p := PanelContainer.new()
			var b := Look.box(Color.TRANSPARENT, Color(Look.CORAL, 0.6), 3, 34)
			b.content_margin_left = 26
			b.content_margin_right = 26
			p.add_theme_stylebox_override("panel", b)
			p.add_child(Look.label(l, 38, Look.CORAL, Look.bold))
			h.add_child(p)
		box.add_child(h)
	var said := {}
	for n in names: for k in _keywords(n): said[k] = said.get(k, 0) + 1
	var top := said.keys()
	top.sort_custom(func(a, b): return [-said[a], a] < [-said[b], b])
	if top:
		var h := HFlowContainer.new()
		h.alignment = FlowContainer.ALIGNMENT_CENTER
		for side in ["h_separation", "v_separation"]: h.add_theme_constant_override(side, 14)
		for k in top.slice(0, 7): h.add_child(_word(k, said[k]))
		box.add_child(h)
	if deal:
		var h := Parts.line(deal.map(func(n): return CardFace.small(n, _cost(n), Words.chips(c.next, n), 186.0)), 14)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(h)
	var off := func(b: Button, yes: bool) -> Button:
		b.disabled = yes
		return b
	c.pop.row([off.call(Look.button("Test hand", func():
		var all := names.duplicate()
		all.shuffle()
		summary(all.slice(0, 5))), names.size() < 5),
		off.call(Look.button("Copy code", func():
		DisplayServer.clipboard_set(Decks.code(deck))
		c.pop.close()
		say("Code copied")), names.is_empty())])
	var many_decks := Decks.all(c.d).size()
	c.pop.row([Look.button("Rename", rename),
		off.call(Look.button("Double", func():
		c.pop.close()
		Decks.double(c.d)
		pick(int(c.d.meta.deckAt))), many_decks >= Decks.MOST),
		off.call(Look.button("Empty", func():
		c.pop.close()
		_did(func():
			deck.cards = []
			deck.kits = {})
		say("Deck emptied", undo)), names.is_empty()),
		off.call(Look.button("Delete", _delete), many_decks < 2)])


func _element(e: String) -> Control:
	var x := Control.new()
	x.custom_minimum_size = Vector2(58, 58)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.draw.connect(func(): Art.element_sign(x, e, x.size * 0.5, 58.0))
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return x


func _delete() -> void:
	c.pop.close()
	var m: Dictionary = c.d.meta
	var was := [m.decks.duplicate(true), m.deckAt, m.deckGo]
	Decks.drop(c.d)
	pick(int(m.deckAt))
	say("Deck deleted", func():
		past.append(was)
		undo()
		past = []
		draw())


func rename() -> void:
	var box := c.pop.page()
	c.pop.head("Rename", 72)
	var f := _entry("Name", _deck().name)
	f.max_length = Decks.LONGEST
	box.add_child(f)
	var done := func():
		if f.text.strip_edges(): _deck().name = f.text.strip_edges()
		c.play.save()
		c.pop.close()
		draw()
	f.text_submitted.connect(func(_t): done.call())
	c.pop.act(Look.button("Done", done))
	f.grab_focus()
	f.select_all()
