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

	var deck := cards(c)
	var list := mine.filter(func(x): return part == "" or x.type == part)
	var cost := func(x: Dictionary) -> float:
		var v = Cards.ranked_cost(x.name, Meta.rank_of(m, x.name))
		return float(v) if v is float or v is int else 99.0
	list.sort_custom(func(a, b): return [Look.TYPE_ORDER.get(a.type, 9), cost.call(a), a.name] < [Look.TYPE_ORDER.get(b.type, 9), cost.call(b), b.name])
	var grid := Parts.grid()
	var names := list.map(func(x): return x.name)
	for x in list:
		var rank := Meta.rank_of(m, x.name)
		var face := CardFace.small(x.name, J.s(Cards.ranked_cost(x.name, rank)), Words.chips(c.next, x.name))
		face.show_card(J.mix([face.data, { "poor": not deck.has(x.name), "wait": "Rank " + J.s(rank) if rank > 1.0 else "" }]))
		grid.add_child(Parts.tile(face, c.show_card.bind(x.name, names), counter(c, x.name, deck, c.refresh, true)))
	box.add_child(grid)
	_foot(c, deck)


func _foot(c: Castle, deck: Array) -> void:
	var m: Dictionary = c.d.meta
	var off := int(Meta.DECK_SIZE) - deck.size()
	var state := Parts.line([Parts.grow(Parts.middle(Look.label("%d/%s" % [deck.size(), J.s(Meta.DECK_SIZE)], 56, Look.CORAL if off else Look.PAPER, Look.bold)))], 22)
	var starter := Look.button("Starter deck", func():
		draft = Cards.STARTER_DECK.filter(func(n): return J.nn(m.owned.get(n), 0.0) > 0.0)
		c.refresh())
	var save := Look.deal(["Save deck"], func():
		if Meta.deck_problems(m, deck): return
		m.deck = deck.duplicate()
		draft = null
		c.changed(), true)
	save.custom_minimum_size.x = 260
	if Meta.deck_problems(m, deck): Look.off(save)
	state.add_child(starter)
	if draft != null: state.add_child(save)
	c.foot.add_child(state)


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
		Look.fill(b, Color(Look.SLATE, 0.3) if b.disabled else Look.SLATE, 20)
	var n := Look.label("%d/%d" % [have, own] if tight else "%d/%d in deck" % [have, own], 38, Look.PAPER if have else Look.DIM, Look.bold)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Parts.line([less, Parts.grow(n), more], 6 if tight else 30)
