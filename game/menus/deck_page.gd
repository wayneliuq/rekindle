class_name DeckPage
extends RefCounted
## Builds the deck: 30 cards of all you own, and the hero with the spells and equips the hero takes along. The 30 may go past
## 30 while choosing, and saving waits for exactly 30; the hero and their cards are kept at once.

const HERO := "hero"  ## the part of the page where the hero is chosen
const SLOT := 134.0

var part := ""
var draft = null  ## the deck being changed, or null while it is the saved one


func enter(_c: Castle) -> void: pass


func tick(_c: Castle) -> void: pass


func cards(c: Castle) -> Array:
	return draft if draft != null else c.d.meta.deck


func build(c: Castle, box: VBoxContainer) -> void:
	var m: Dictionary = c.d.meta
	var mine := Meta.pool(m).filter(func(x): return J.nn(m.owned.get(x.name), 0.0) > 0.0)
	var kinds := []
	if Dynasty.hero_arrived(c.d): kinds.append([HERO, "Hero", "", Parts.DOT if met(c.d) and part != HERO else ""])
	elif part == HERO: part = ""
	kinds.append(["", "All", "", ""])
	for k in [["Turret", "turret"], ["Equip", "equip"], ["Trap", "fort"], ["Monument", "monument"], ["Spell", "spell"]]:
		if mine.any(func(x): return x.type == k[0]): kinds.append([k[0], "", k[1], ""])
	c.bar.add_child(Parts.choices(kinds, part, func(id): part = id; c.go("deck")))
	if part == HERO:
		c.bar.add_child(_taken(c))
		_heroes(c, box)
		_theirs(c, box, mine)
	else:
		var deck := cards(c)
		if Dynasty.hero_arrived(c.d) and part == "": box.add_child(_taken(c))
		box.add_child(_grid(c, mine.filter(func(x): return part == "" or x.type == part), func(x): return deck.has(x.name), func(x): return counter(c, x.name, deck, c.refresh, true)))
	_foot(c, cards(c))


## Cards in the hand's order; the ones that are not taken are dark.
func _grid(c: Castle, list: Array, taken: Callable, under: Callable) -> GridContainer:
	var m: Dictionary = c.d.meta
	var cost := func(x: Dictionary) -> float:
		var v = Cards.ranked_cost(x.name, Meta.rank_of(m, x.name))
		return float(v) if v is float or v is int else 99.0
	list.sort_custom(func(a, b): return [Look.TYPE_ORDER.get(a.type, 9), cost.call(a), a.name] < [Look.TYPE_ORDER.get(b.type, 9), cost.call(b), b.name])
	var grid := Parts.grid()
	var names := list.map(func(x): return x.name)
	for x in list:
		var rank := Meta.rank_of(m, x.name)
		var face := _face(c, x.name)
		face.show_card(J.mix([face.data, { "poor": not taken.call(x), "wait": "Rank " + J.s(rank) if rank > 1.0 else "" }]))
		grid.add_child(Parts.tile(face, c.show_card.bind(x.name, names), under.call(x)))
	return grid


func _face(c: Castle, name: String, width := 250.0) -> CardFace:
	return CardFace.small(name, J.s(Cards.ranked_cost(name, Meta.rank_of(c.d.meta, name))), Words.chips(c.next, name), width)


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


# ---------------- the hero ----------------
## Is there a hero who joined and has not been looked at yet?
static func met(d: Dictionary) -> bool:
	return Dynasty.hero_arrived(d) and Dynasty.heroes_open(d).any(func(id): return id != "tallow" and not Dynasty.learned(d, "hero:" + id))


func rank(c: Castle, id: String) -> int:
	return Heroes.rank_at(id, c.play.hero_deeds(id))


## The spells and equips the chosen hero takes to the next castle.
func kit(c: Castle) -> Array:
	return Meta.kit(c.d.meta, c.d.hero, rank(c, c.d.hero), cards(c))


## The chosen hero, and what they take along: a row of spells and a row of equips, one more of each with every rank.
func _taken(c: Castle) -> Control:
	var id: String = c.d.hero
	var r := rank(c, id)
	var rows := Parts.column(16)
	for kind in ["spell", "equip"]:
		var row := Parts.line([], 12)
		var names := kit(c).filter(func(n): return Heroes.fits(n) == kind)
		for i in HeroCard.RANKS:
			if i < names.size(): row.add_child(Parts.tile(_face(c, names[i], SLOT), c.show_card.bind(names[i], names)))
			else: row.add_child(_slot(c, kind, i + 1, r))
		rows.add_child(row)
	var face := HeroCard.small(id, r, 282.0)
	var open := func() -> void:
		if part == HERO: c.play.explain_hero(id)
		else: c.go("deck:" + HERO)
	return Parts.plate(Parts.line([Parts.tile(face, open), Parts.grow(rows)], 24))


## An empty place, or one that a higher rank opens.
func _slot(c: Castle, kind: String, at: int, r: int) -> Control:
	var b := Look.fill(Look.button("", func():
		if at > r: c.play.explain("Rank %d" % at, ["%s takes 1 spell and 1 equip for each rank. %s." % [Words.hero(c.d.hero).name, Heroes.next_words(c.d.hero, c.play.hero_deeds(c.d.hero))]])
		else: c.go("deck:" + HERO)), Color(Look.INK, 0.75 if at <= r else 0.35), 12)
	b.custom_minimum_size = CardFace.SMALL * SLOT / CardFace.SMALL.x
	var v := Parts.column(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var i := Look.icon(kind, 56)
	i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	i.modulate.a = 0.55 if at <= r else 0.25
	v.add_child(i)
	if at > r:
		var l := Look.label("Rank %d" % at, 28, Look.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	b.add_child(v)
	return b


## Every hero: the ones who joined, the ones a realm brings (face down), and the ones who can be bought.
func _heroes(c: Castle, box: VBoxContainer) -> void:
	var grid := Parts.grid()
	var open := Dynasty.heroes_open(c.d)
	var rest: Array = J.data("heroes.json").map(func(h): return h.id).filter(func(id): return not open.has(id))
	for id in open + rest: grid.add_child(_hero(c, id, open.has(id)))
	box.add_child(grid)


## A tap chooses a hero, one more opens the card.
func _hero(c: Castle, id: String, here: bool) -> Control:
	var sold: bool = Words.hero(id).get("pack") != null
	var face := HeroCard.small(id, rank(c, id), 250.0, not here and not sold)
	var on: bool = here and c.d.hero == id
	if on: face.mark = Look.GOLD
	elif not here and sold: face.modulate = Color(0.6, 0.6, 0.68)
	if here and id != "tallow" and Dynasty.learn(c.d, "hero:" + id) and not Prefs.v.calm: face.turn_up()
	var under: Control = null
	if not here and sold and Castle.tab_open(c.d, "packs"):
		under = Parts.pill([J.loc(Meta.HERO_PRICE), "@embers"])
		under.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return Parts.tile(face, func():
		if not here and sold and under: c.go("packs:" + id)
		elif not here: c.play.explain(Words.titled(id), [Words.hero(id).unlock])
		elif on: c.play.explain_hero(id)
		else:
			c.d.hero = id
			c.changed(), under)


## The cards this hero can use.
func _theirs(c: Castle, box: VBoxContainer, mine: Array) -> void:
	var with := kit(c)
	for kind in [["spell", "Spells"], ["equip", "Equips"]]:
		var list := mine.filter(func(x): return Heroes.fits(x.name) == kind[0])
		if not list: continue
		box.add_child(Parts.title(kind[1], "%d/%d" % [with.filter(func(n): return Heroes.fits(n) == kind[0]).size(), Heroes.slots(rank(c, c.d.hero))]))
		box.add_child(_grid(c, list, func(x): return with.has(x.name), func(x): return hero_counter(c, x.name, Callable(), true)))


## − 1/2 + for the hero's own cards. A copy is either in the 30 or with the hero.
func hero_counter(c: Castle, name: String, after := Callable(), tight := false) -> Control:
	var with := kit(c)
	var kind := Heroes.fits(name)
	var have := with.count(name)
	var free := int(J.nn(c.d.meta.owned.get(name), 0.0)) - cards(c).count(name)
	var full: bool = with.filter(func(n): return Heroes.fits(n) == kind).size() >= Heroes.slots(rank(c, c.d.hero))
	var step := func(by: int) -> void:
		var now := with.duplicate()
		if by > 0: now.append(name)
		else: now.remove_at(now.rfind(name))
		J.dflt(c.d.meta, "kits", {})[c.d.hero] = now
		c.changed()
		if after.is_valid(): after.call()
	return _steps(have, free, " with " + Words.hero(c.d.hero).name, step, have < free and not full, tight)


# ---------------- how many ----------------
## − 2/3 +. `after` runs when the deck has changed.
func counter(c: Castle, name: String, deck: Array, after: Callable, tight := false) -> Control:
	var have := deck.count(name)
	var own := int(J.nn(c.d.meta.owned.get(name), 0.0)) - (kit(c).count(name) if Dynasty.hero_arrived(c.d) else 0)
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
	return _steps(have, own, " in deck", step, have < own, tight)


func _steps(have: int, own: int, words: String, step: Callable, room: bool, tight: bool) -> Control:
	var less := Look.button("−", step.bind(-1))
	var more := Look.button("+", step.bind(1))
	less.disabled = have == 0
	more.disabled = not room
	for b in [less, more]:
		b.custom_minimum_size = Vector2(86, 86) if tight else Vector2(130, 110)
		Look.fill(b, Color(Look.SLATE, 0.3) if b.disabled else Look.SLATE, 20)
	var n := Look.label("%d/%d%s" % [have, own, "" if tight else words], 38, Look.PAPER if have else Look.DIM, Look.bold)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return Parts.line([less, Parts.grow(n), more], 6 if tight else 30)
