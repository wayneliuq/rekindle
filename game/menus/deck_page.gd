class_name DeckPage
extends RefCounted
## Builds the deck: every card you own, in the hand's order. The draft may go past 30 while choosing; saving waits for exactly 30.

var part := ""
var draft = null  ## the deck being changed, or null while it is the saved one


func enter(_c: Castle) -> void: pass


func tick(_c: Castle) -> void: pass


func cards(c: Castle) -> Array:
	return draft if draft != null else c.d.meta.deck


func build(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var m: Dictionary = d.meta
	var pool: Array = Cards.cards_in(m.realms)
	var mine := pool.filter(func(x): return J.nn(m.owned.get(x.name), 0.0) > 0.0)
	var kinds := [["", "All", "", ""]]
	for k in [["Turret", "turret"], ["Equip", "equip"], ["Trap", "fort"], ["Monument", "monument"], ["Spell", "spell"]]:
		if mine.any(func(x): return x.type == k[0]): kinds.append([k[0], "", k[1], ""])
	c.bar.add_child(Parts.choices(kinds, part, func(id): part = id; c.go("deck")))

	box.add_child(Parts.note("Tap a card to read it or rank it up. The numbers are for your next castle, and so are changes to the deck.", 34))
	var deck := cards(c)
	var list := mine.filter(func(x): return part == "" or x.type == part)
	var cost := func(x: Dictionary) -> float:
		var v = Cards.ranked_cost(x.name, Meta.rank_of(m, x.name))
		return float(v) if v is float or v is int else 99.0
	list.sort_custom(func(a, b): return [Look.TYPE_ORDER.get(a.type, 9), cost.call(a), a.name] < [Look.TYPE_ORDER.get(b.type, 9), cost.call(b), b.name])
	var grid := Parts.grid()
	for x in list:
		var rank := Meta.rank_of(m, x.name)
		var face := CardFace.small(x.name, J.s(Cards.ranked_cost(x.name, rank)), Words.chips(c.next, x.name))
		face.show_card(J.mix([face.data, { "poor": not deck.has(x.name), "wait": "Rank " + J.s(rank) if rank > 1.0 else "" }]))
		grid.add_child(Parts.tile(face, c.show_card.bind(x.name), counter(c, x.name, deck, c.refresh, true)))
	box.add_child(grid)
	var missing := pool.size() - mine.size()
	box.add_child(Parts.note("You don't own %s yet. Find them in packs and in today's offer." % Parts.plural(missing, "card") if missing else "You own every card."))
	_foot(c, deck)


func _foot(c: Castle, deck: Array) -> void:
	var m: Dictionary = c.d.meta
	var off := int(Meta.DECK_SIZE) - deck.size()
	var words := "Deck saved" if draft == null else "Ready to save"
	if off > 0: words = "Add %s" % Parts.plural(off, "card")
	elif off < 0: words = "Remove %s" % Parts.plural(-off, "card")
	var state := Parts.line([
		Look.label("%d/%s" % [deck.size(), J.s(Meta.DECK_SIZE)], 56, Look.CORAL if off else Look.GREEN, Look.bold),
		Parts.grow(Look.label(words, 36, Look.PAPER if off else Look.DIM))], 22)
	for l in state.get_children(): l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var starter := Look.button("Starter deck", func():
		draft = Cards.STARTER_DECK.filter(func(n): return J.nn(m.owned.get(n), 0.0) > 0.0)
		c.refresh())
	var save := Look.deal(["Save deck"], func():
		if Meta.deck_problems(m, deck): return
		m.deck = deck.duplicate()
		draft = null
		c.changed(), true)
	save.custom_minimum_size.x = 260
	if draft == null or Meta.deck_problems(m, deck): Look.off(save)
	state.add_child(starter)
	state.add_child(save)
	c.foot.add_child(Parts.plate(state))


## − 2/3 +. `after` runs when the deck has changed.
func counter(c: Castle, name: String, deck: Array, after: Callable, tight := false) -> Control:
	var have := deck.count(name)
	var own := int(J.nn(c.d.meta.owned.get(name), 0.0))
	var step := func(by: int) -> void:
		if draft == null: draft = c.d.meta.deck.duplicate()
		if by > 0: draft.append(name)
		else: draft.remove_at(draft.rfind(name))
		if draft.size() == c.d.meta.deck.size():  # back to the saved deck: nothing to save
			var a: Array = draft.duplicate()
			var b: Array = c.d.meta.deck.duplicate()
			a.sort()
			b.sort()
			if a == b: draft = null
		after.call()
	var less := Look.button("−", step.bind(-1))
	var more := Look.button("+", step.bind(1))
	less.disabled = have == 0
	more.disabled = have >= own
	for b in [less, more]:
		b.custom_minimum_size = Vector2(86, 86) if tight else Vector2(130, 110)
		for state in ["normal", "hover", "pressed", "disabled"]:
			var s: StyleBoxFlat = b.get_theme_stylebox(state).duplicate() if b.is_inside_tree() else Look.box(Color(Look.SLATE, 0.92), Color(Look.BRONZE, 0.35 if state == "disabled" else 1.0), 3, 20)
			b.add_theme_stylebox_override(state, s)
	var n := Look.label("%d/%d" % [have, own] if tight else "%d/%d in deck" % [have, own], 38, Look.PAPER if have else Look.DIM, Look.bold)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Parts.line([less, Parts.grow(n), more], 6 if tight else 30)
