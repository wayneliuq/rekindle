class_name DeckPage
extends CastlePage
## The decks. The open one lies on the table, every card in sight; all other cards are the hand below. A card goes in by its +, by
## dragging, or all copies at once with a double tap; dropped on a card of the deck, the two swap. Holding a card shows what goes with
## it. Every change is kept at once and can be undone; a deck goes to the next castle as soon as it has 40 cards.

const HERO := "hero"  ## the part of the page that is the hero's own page
const SORTS := ["Cost", "Rarity", "Element", "Type"]
const ELEMENTS := ["Water", "Fire", "Earth", "Neutral"]
const RARITY := ["Common", "Uncommon", "Rare"]
const TYPES := [["Turret", "turret"], ["Equip", "equip"], ["Trap", "fort"], ["Monument", "monument"], ["Spell", "spell"]]
const SMALL := 118.0  ## a card on the table smaller than this is hard to hit, so the first tap opens the whole deck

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

var c: Castle
var root: VBoxContainer
var strip: HBoxContainer
var total: Button
var kit_row: HBoxContainer
var kit_box: Control
var felt: PanelContainer
var tiles: Control
var base: HBoxContainer
var rail: DeckRail
var bar: DeckBar:
	get: return rail.bar
var hand: DeckHand
var toast: PanelContainer
var drag: DeckDrag
var history := DeckHistory.new()
var seen := []  ## the cards of the hand: one whose last copy was taken stays, dark, until the hand is sorted or filtered again
var _tight := false
var _say := 0
var _hop := ""
var _room := Vector2.ZERO
var _where := 0.0
static var _said := {}  ## the keywords of each card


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
	return Combos.partners(Runes.card_of(name), J.once(mine(castle).map(Runes.card_of)))


func mine(castle: Castle) -> Array:
	var m: Dictionary = castle.d.meta
	return Runebook.keys(m, Meta.pool(m).map(func(x): return x.name).filter(func(n): return J.nn(m.owned.get(n), 0.0) > 0.0))


## − 2 in deck + for the page of a card.
func counter(castle: Castle, name: String, after: Callable) -> Control:
	return _steps(Decks.open(castle.d).cards.count(name), " in deck", Decks.left(castle.d, name, _rank(castle)) > 0, func(by: int):
		did(castle, (Decks.add if by > 0 else Decks.take).bind(castle.d, name))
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
func did(castle: Castle, act: Callable) -> void:
	_hush()  # what the line over the hand could undo is no longer the last change
	history.change(castle.d, act)
	castle.play.save()


func change(act: Callable) -> void:
	did(c, act)
	draw()


func undo() -> void:
	_hush()
	if not history.undo(c.d): return
	c.play.save()
	seen = []
	draw()


func _deck() -> Dictionary:
	return Decks.open(c.d)


func left(n: String) -> int:
	return Decks.left(c.d, n, _rank(c))


## Can the hero take one more of this card along?
func has_room(n: String) -> bool:
	return Decks.room(c.d, n, _rank(c))


func add(n: String) -> void:
	if left(n) < 1: return
	_hop = n
	Sound.play("lift")
	change(func(): Decks.add(c.d, n))


func add_all(n: String) -> void:
	var k := left(n)
	if k < 1: return
	_hop = n
	Sound.play("lift")
	change(func(): Decks.add(c.d, n, k))
	if k > 1: say("%d × %s" % [k, Runes.said(n)], undo)


func take_all(n: String) -> void:
	var k: int = _deck().cards.count(n)
	change(func(): Decks.take(c.d, n, k))
	if k > 1: say("%d × %s out" % [k, Runes.said(n)], undo)


func swap(n: String, out: String) -> void:
	if left(n) < 1 or n == out: return
	_hop = n
	Sound.play("lift")
	change(func():
		Decks.take(c.d, out)
		Decks.add(c.d, n))
	say("%s for %s" % [Runes.said(n), Runes.said(out)], undo)


## Puts a card that was dragged where it was let go. `to` as DeckDrag gives it.
func drop(n: String, from: String, to: Dictionary) -> void:
	if not to: return
	if to.to == "swap":
		swap(n, to.tile.id)
		return
	_hop = n
	Sound.play("lift")
	change(func():
		if from == "deck": Decks.take(c.d, n)
		if from == "kit": Decks.give(c.d, n, -1, _rank(c))
		if to.to == "kit": Decks.give(c.d, n, 1, _rank(c))
		if to.to == "deck": Decks.add(c.d, n))


func fill() -> void:
	var got := [""]
	change(func(): got[0] = Decks.fill(c.d, _rank(c)))
	Sound.play("learn")
	say("%s deck filled" % got[0] if Decks.full(_deck()) else "You own too few cards to fill the deck", undo)


## Shows what goes with a card: the hand has only those, and the rest of the table goes dark.
func mates(n: String) -> void:
	if partners(c, n).is_empty():
		say("No special partners for " + Runes.card_of(n))
		return
	Prefs.buzz(12)
	show_partners(n)
	again()


## Whatever was filtered before, the page then has only the cards that go with this one.
func show_partners(n: String) -> void:
	_clear()
	mate = Runes.card_of(n)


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
	history.clear()
	mate = ""
	hers = ""
	spread = false
	seen = []
	Decks.pick(c.d, i)
	c.play.save()
	c.refresh()


# ---------------- whole decks ----------------
func fresh() -> void:
	DeckSheet.fresh(self)


func summary() -> void:
	DeckSheet.summary(self)


func rename() -> void:
	DeckSheet.rename(self)


## A new deck, open at once.
func make(id: String, cards: Array) -> void:
	c.pop.close()
	_clear()
	Decks.fresh(c.d, id, cards)
	pick(int(c.d.meta.deckAt))
	await c.get_tree().process_frame
	if is_instance_valid(strip): (strip.get_parent() as ScrollContainer).scroll_horizontal = 9999


func drop_deck() -> void:
	c.pop.close()
	var was := DeckHistory.keep(c.d)
	Decks.drop(c.d)
	pick(int(c.d.meta.deckAt))
	say("Deck deleted", func():
		DeckHistory.put_back(c.d, was)
		c.play.save()
		seen = []
		draw())


# ---------------- the page ----------------
func enter(castle: Castle) -> void:
	seen = []
	if part == HERO:
		part = ""
		if Dynasty.hero_arrived(castle.d): HeroPage.open(castle, Decks.open(castle.d).hero)


func leave() -> void:
	_hush()
	if is_instance_valid(drag): drag.queue_free()


func head(castle: Castle, box: HBoxContainer) -> bool:
	c = castle
	var s := Parts.strip(206)
	strip = Parts.line([], 14)
	s.add_child(strip)
	box.add_child(Parts.grow(s))
	total = Look.fill(Look.button("", summary), Color(Look.PANEL, 0.94))
	total.custom_minimum_size = Vector2(190, 116)
	box.add_child(Parts.middle(total))
	return true


func build(castle: Castle, box: VBoxContainer) -> void:
	c = castle
	if hand: _where = hand.at
	if is_instance_valid(drag): drag.queue_free()
	drag = DeckDrag.new(self)
	c.add_child(drag)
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
	light({})
	rail = DeckRail.new(self)
	hand = DeckHand.new()
	hand.at = _where
	hand.face = face
	hand.count = left
	hand.slid.connect(_mark)
	hand.gui_input.connect(drag.on_hand)
	for n in [kit_box, felt, rail, hand]: root.add_child(n)
	draw()


func face(n: String, wide: float) -> CardFace:
	return face_of(c, n, wide)


func face_of(castle: Castle, n: String, wide: float) -> CardFace:
	return CardFace.small(castle.next, n, cost_of(castle, n), Words.chips(castle.next, Runes.card_of(n), -1.0, Runes.seen(n)), wide)


static func cost_of(castle: Castle, n: String) -> String:
	return Runes.printed(n, Meta.rank_of(castle.d.meta, Runes.card_of(n)))


func _cost(n: String) -> String:
	return cost_of(c, n)


func price(n: String) -> float:
	var v := _cost(n)
	return float(v) if v.is_valid_float() else 99.0


func _group(n: String, by: String) -> int:
	var x: Dictionary = Cards.CARD[Runes.card_of(n)]
	match by:
		"Cost": return mini(5, int(price(n)))
		"Rarity": return RARITY.find(x.rarity)
		"Element": return ELEMENTS.find(Runes.el_of(n))
	return TYPES.map(func(t): return t[0]).find(x.type)


func _order(list: Array, by := sort, rising := up) -> Array:
	var side := 1 if rising else -1
	var keys := {}
	for n in list: keys[n] = [_group(n, by) * side, price(n), _group(n, "Type"), n]
	var out := list.duplicate()
	out.sort_custom(func(a, b): return keys[a] < keys[b])
	return out


## Does a card pass the filters?
func shows(n: String) -> bool:
	var x: Dictionary = Cards.CARD[Runes.card_of(n)]
	if elements and not elements.has(Runes.el_of(n)) or types and not types.has(x.type): return false
	if mate and x.name != mate and Combos.pair(mate, x.name) == 0: return false
	if hers and Heroes.fits(n) != hers: return false
	if word and not keywords(n).has(word): return false
	return not search or ("%s %s %s %s" % [Runes.said(n), x.text, Runes.el_of(n), x.type]).to_lower().contains(search.to_lower())


static func keywords(n: String) -> Array:
	n = Runes.card_of(n)
	if not _said.has(n):
		var out := []
		for m in Words._finder.search_all(J.nn(Cards.CARD[n].text, "")):
			var k: Dictionary = Words._words[m.get_string()]
			if not out.has(k.word) and not k.get("trait") and k.word != "Aim": out.append(k.word)
		_said[n] = out
	return _said[n]


## Draws everything again after a change; the hand stays where it was slid to.
func draw() -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree(): return
	if _deck().cards.is_empty(): spread = false
	_strip()
	kit_box.visible = Dynasty.hero_arrived(c.d)
	if kit_box.visible: _kit()
	felt.visible = not grid
	for n in [rail, hand]: n.visible = not spread
	rail.fill()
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
		var portrait: Control = DeckTile.face(x.hero, Vector2(146, 146)) if Dynasty.hero_arrived(c.d) else null
		var b := _deck_button(portrait, x.name, i == at, summary if i == at else pick.bind(i))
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
	var ink := Look.PAPER if n == int(Meta.DECK_SIZE) else Look.CORAL
	for state in ["font_color", "font_hover_color", "font_pressed_color"]: total.add_theme_color_override(state, ink)


func _deck_button(pic: Control, name: String, on: bool, press: Callable) -> Button:
	var b := Look.fill(Look.button("", press))
	b.custom_minimum_size = Vector2(172, 206)
	var v := Parts.column(4)
	if pic == null:
		pic = Control.new()
		pic.custom_minimum_size = Vector2(146, 146)
		pic.draw.connect(func():
			pic.draw_style_box(Look.flat(Color(Look.PANEL, 0.94), Look.SLATE, 4, 18), Rect2(Vector2.ZERO, pic.size))
			if name == "New": for w in [Vector2(26, 0), Vector2(0, 26)]: pic.draw_line(pic.size * 0.5 - w, pic.size * 0.5 + w, Look.PAPER, 8.0)
			else: pic.draw_texture_rect(Art.icon("cards"), Rect2(pic.size * 0.5 - Vector2(40, 40), Vector2(80, 80)), false))
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if on and pic is DeckTile: pic.chosen = true
	v.add_child(pic)
	var l := Look.label(name, 32, Look.PAPER if on else Look.DIM, Look.bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Look.fit(l, 168.0)
	v.add_child(l)
	Parts.inside(b, v)
	v.offset_top = 14
	return b


## The hero and what they take along.
func _kit() -> void:
	Look.clear(kit_row)
	var id: String = _deck().hero
	var r := _rank(c)
	var with := kit(c)
	var room := Vector2(minf(146.0, (c.size.x - Look.EDGE * 2.0 - 28.0 - 12.0 * r * 2.0) / (1.0 + r * 2.0)), 132)
	var pic := DeckTile.face(id, room)
	pic.gui_input.connect(func(ev): if _is_tap(ev): HeroPage.open(c, id))
	if met(c.d): Parts.badge(pic, Parts.DOT)
	kit_row.add_child(pic)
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
	var t := DeckTile.of(n, Words.stones(c.next, Runes.card_of(n)), _cost(n), copies, room)
	t.modulate.a = 1.0 if shows(n) else 0.25
	t.gui_input.connect(drag.on_tile.bind(t, from))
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
		t.chosen = mate == Runes.card_of(names[i])
		t.size = s
		var row := floori(i / float(columns))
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


## The gold edges that say where a held card would go.
func light(to: Dictionary) -> void:
	for t in tiles.get_children(): if t is DeckTile: t.over = to.get("tile") == t
	var b := Look.box(Color("24332f"), Look.GOLD if to.get("to") == "deck" else Color(Look.BRONZE, 0.5), 5, 34, 22)
	b.content_margin_top = 4
	b.content_margin_bottom = 12
	felt.add_theme_stylebox_override("panel", b)
	kit_box.get_theme_stylebox("panel").border_color = Look.GOLD if to.get("to") == "kit" else Color.TRANSPARENT


## Are the cards on the table too small to be hit? A tap then opens the table first.
func too_small() -> bool:
	return _tight and not spread


func open_table() -> void:
	spread = true
	draw()


## A card on its own page; a swipe there goes through the cards it lay among.
func look_at(n: String, from: String) -> void:
	_hush()
	Sound.play("tap")
	c.show_card(n, seen if from == "hand" else kit(c) if from == "kit" else _order(J.once(_deck().cards), "Cost", true))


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
			curve.draw_style_box(Look.flat(Look.BRONZE, Color.TRANSPARENT, 0, 6), Rect2(x, 66 - h, w, h))
			curve.draw_string(Look.bold, Vector2(x, 99), "5+" if i == 5 else str(i), HORIZONTAL_ALIGNMENT_CENTER, w, 34, Color("d8cba9")))
	base.add_child(Parts.grow(curve))
	if deck.cards and not Decks.full(deck) and deck.cards.size() < int(Meta.DECK_SIZE): base.add_child(Look.deal(["Fill my deck"], fill, true))
	if deck.cards: base.add_child(DeckRail.arrow(not spread, func():
		spread = not spread
		draw()))
	if history.can_undo(c.d):
		var u := DeckRail.sign_button(func(b: Button):
			var m := b.size * 0.5
			b.draw_arc(m + Vector2(2, 8), 20.0, -PI * 0.5, PI * 0.5, 16, Look.PAPER, 6.5, true)
			b.draw_line(m + Vector2(3, -12), m + Vector2(-20, -12), Look.PAPER, 6.5, true)
			b.draw_line(m + Vector2(3, 28), m + Vector2(-8, 28), Look.PAPER, 6.5, true)
			b.draw_polyline([m + Vector2(-9, -25), m + Vector2(-22, -12), m + Vector2(-9, 1)], Look.PAPER, 6.5, true), undo)
		base.add_child(u)


## The keywords of these cards with how often each comes: [[word, times], ...], the most common first.
static func count_words(names: Array) -> Array:
	var n := {}
	for x in names: for k in keywords(x): n[k] = n.get(k, 0) + 1
	var list := n.keys().map(func(k): return [k, n[k]])
	list.sort_custom(func(a, b): return [-a[1], a[0]] < [-b[1], b[0]])
	return list


func show_word(k: String) -> void:
	c.pop.close()
	_clear()
	word = k
	again()


func _done_searching() -> void:
	search = null
	grid = false
	again()


## Slides the hand to the first card of a group.
func jump(g: int) -> void:
	for i in seen.size():
		var k := _group(seen[i], sort)
		if (k >= g) if up else (k <= g):
			hand.to(i)
			return
	hand.to(seen.size() - 1)


## Marks on the bar where the hand is.
func _mark() -> void:
	if bar and seen: bar.show_on(_group(seen[clampi(hand.front(), 0, seen.size() - 1)], sort))


func _hand() -> void:
	var r := _rank(c)
	var free := Decks.spare(c.d, r)
	seen = _order(mine(c).filter(func(n): return shows(n) and (free.has(n) or seen.has(n) or search != null)))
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
	var turn := _say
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
	var y := c.size.y - 420.0 if grid or spread else rail.global_position.y / c.get_global_transform().get_scale().y
	toast.position = Vector2((c.size.x - s.x) * 0.5, y)
	await c.get_tree().create_timer(5.0 if back.is_valid() else 2.4).timeout
	if turn == _say: _hush()


func _hush() -> void:
	if toast and is_instance_valid(toast): toast.queue_free()
	toast = null
