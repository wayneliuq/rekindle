class_name DeckSheet
## The panels about a whole deck: a new one, the open one at a glance, and its new name.


## A new deck: with one of the heroes, or from a code.
static func fresh(page: DeckPage) -> void:
	var c := page.c
	var box := c.pop.page()
	c.pop.head("Choose a hero", 72)
	var g := Parts.grid(4)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for id in Dynasty.heroes_open(c.d): g.add_child(Parts.tile(HeroCard.small(id, page.rank(c, id), 220.0), page.make.bind(id, [])))
	box.add_child(g)
	var f := _entry("Or paste a deck code", "")
	f.text_changed.connect(func(t: String):
		var got := Decks.read(c.d, t)
		if got: page.make(got.hero, got.cards))
	box.add_child(f)


static func rename(page: DeckPage) -> void:
	var c := page.c
	var deck := Decks.open(c.d)
	var box := c.pop.page()
	c.pop.head("Rename", 72)
	var f := _entry("Name", deck.name)
	f.max_length = Decks.LONGEST
	box.add_child(f)
	var done := func():
		var name := f.text.strip_edges()
		c.pop.close()
		if name and name != deck.name: page.change(func(): Decks.open(c.d).name = name)
	f.text_submitted.connect(func(_t): done.call())
	c.pop.act(Look.button("Done", done))
	f.grab_focus()
	f.select_all()


static func _entry(hint: String, now: String) -> LineEdit:
	var f := LineEdit.new()
	f.text = now
	f.placeholder_text = hint
	f.custom_minimum_size.y = 116
	f.add_theme_font_size_override("font_size", 42)
	f.add_theme_color_override("font_color", Look.PAPER)
	for state in ["normal", "focus"]: f.add_theme_stylebox_override(state, Look.box(Look.SLATE, Color.TRANSPARENT, 0, 20, 26))
	return f


## The deck at a glance: kinds, elements, the average cost, what is missing, and its words. `deal` is a hand drawn to try the deck.
static func summary(page: DeckPage, deal := []) -> void:
	var c := page.c
	var deck := Decks.open(c.d)
	var names: Array = deck.cards
	var box := c.pop.page()
	c.pop.head(deck.name, 72)
	var has := func(n: String, what: String) -> String: return Runes.el_of(n) if what == "element" else Cards.CARD[Runes.card_of(n)][what]
	var many := func(what: String, is_: String) -> String: return str(names.filter(func(n): return has.call(n, what) == is_).size())
	box.add_child(_counts(DeckPage.TYPES.map(func(t): return [Look.icon(t[1], 58), many.call("type", t[0])])))
	var costs := names.map(page.price).filter(func(v): return v < 99.0)
	var mean: float = costs.reduce(func(a, b): return a + b, 0.0) / maxf(1.0, costs.size())
	box.add_child(_counts(DeckPage.ELEMENTS.map(func(e): return [_element(e), many.call("element", e)]) + [[Look.icon("mana", 58), "%.1f" % mean]]))
	var lacks := Combos.lacks(names)
	if lacks: box.add_child(_flow(lacks.map(_lack)))
	var said := DeckPage.count_words(names)
	if said: box.add_child(_flow(said.slice(0, 7).map(func(w): return DeckRail.word_button(page, w[0], w[1]))))
	if deal:
		var h := Parts.line(deal.map(func(n): return page.face(n, 186.0)), 14)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_child(h)
	_acts(page, deck)


static func _acts(page: DeckPage, deck: Dictionary) -> void:
	var c := page.c
	var names: Array = deck.cards
	var button := func(words: String, press: Callable, off: bool) -> Button:
		var b := Look.button(words, press)
		b.disabled = off
		return b
	var deal := func():
		var all := names.duplicate()
		all.shuffle()
		summary(page, all.slice(0, 5))
	var copy := func():
		DisplayServer.clipboard_set(Decks.code(deck))
		c.pop.close()
		page.say("Code copied")
	var double := func():
		c.pop.close()
		Decks.double(c.d)
		page.pick(int(c.d.meta.deckAt))
	var empty := func():
		c.pop.close()
		page.change(func():
			deck.cards = []
			deck.kits = {})
		page.say("Deck emptied", page.undo)
	var many := Decks.all(c.d).size()
	c.pop.row([button.call("Test hand", deal, names.size() < 5), button.call("Copy code", copy, names.is_empty())])
	c.pop.row([button.call("Rename", page.rename, false), button.call("Double", double, many >= Decks.MOST),
		button.call("Empty", empty, names.is_empty()), button.call("Delete", page.drop_deck, many < 2)])


## A row of pictures with their numbers: [[picture, words], ...].
static func _counts(list: Array) -> Control:
	var h := Parts.line([], 10)
	for x in list:
		var one := Parts.line([x[0], Look.label(x[1], 44, Look.PAPER if x[1] != "0" else Look.DIM, Look.bold)], 10)
		one.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(Parts.grow(one))
	return h


static func _element(e: String) -> Control:
	var x := Control.new()
	x.custom_minimum_size = Vector2(58, 58)
	x.mouse_filter = Control.MOUSE_FILTER_IGNORE
	x.draw.connect(func(): Art.element_sign(x, e, x.size * 0.5, 58.0))
	x.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return x


static func _flow(list: Array) -> HFlowContainer:
	var h := HFlowContainer.new()
	h.alignment = FlowContainer.ALIGNMENT_CENTER
	for side in ["h_separation", "v_separation"]: h.add_theme_constant_override(side, 14)
	for n in list: h.add_child(n)
	return h


static func _lack(words: String) -> Control:
	var p := PanelContainer.new()
	var b := Look.box(Color.TRANSPARENT, Color(Look.CORAL, 0.6), 3, 34)
	b.content_margin_left = 26
	b.content_margin_right = 26
	p.add_theme_stylebox_override("panel", b)
	p.add_child(Look.label(words, 38, Look.CORAL, Look.bold))
	return p
