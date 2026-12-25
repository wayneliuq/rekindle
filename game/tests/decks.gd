extends SceneTree
## Several decks and the page that makes them: what a save keeps, filling a deck, deck codes, and every way a finger moves a card.
## It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/decks.gd

var play: Control
var c: Castle
var p: DeckPage
var d: Dictionary
var bad := 0
var _last := Vector2.ZERO


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait(n := 4) -> void:
	for i in n: await process_frame


func finger(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	_last = at
	root.push_input(e, true)


func move(from: Vector2, to: Vector2) -> void:
	finger(from, true)
	await process_frame
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		e.relative = e.position - _last
		_last = e.position
		root.push_input(e, true)
		await process_frame
	finger(to, false)
	await wait()


func tap(at: Vector2) -> void:
	finger(at, true)
	await process_frame
	finger(at, false)
	await wait(2)


func press(n: Control) -> void:
	await tap(n.get_global_rect().get_center())
	await wait()


func in_hand(i: int) -> Vector2:
	return p.hand.get_global_transform() * (p.hand.spot(i) + p.hand.card_size() * Vector2(0.4, 0.75))


func on_table(i: int) -> Vector2:
	return p.tiles.get_child(i).get_global_rect().get_center()


func cards() -> Array:
	return Decks.open(d).cards


func button(words: String, n: Node) -> Button:
	for b in n.find_children("*", "Button", true, false):
		if b.is_queued_for_deletion() or not b.is_visible_in_tree(): continue
		if b.text == words or b.find_children("*", "Label", true, false).any(func(l): return l.text == words): return b
	return null


func _run() -> void:
	await wait()
	play = current_scene
	Prefs.v.calm = true
	c = play.castle
	p = c.pages.deck
	play.skip_lessons()
	d = play.d
	d.level = 24.0; d.sieges = 6.0; d.meta.realms = 4.0
	for x in Meta.pool(d.meta): d.meta.owned[x.name] = 3.0
	saves()
	fills()
	kits()
	await page()
	await hero()
	print("decks: %d WRONG" % bad)
	quit(1 if bad else 0)


# ---------------- the rules ----------------
func saves() -> void:
	var old: Dictionary = J.parse(J.json(d))
	for k in ["decks", "deckAt", "deckGo"]: old.meta.erase(k)
	old.hero = "brask"
	old.meta.kits = { "brask": ["Firebolt"] }
	var now := Dynasty.load_dynasty(J.json(old))
	ok("an old save gets its deck, its hero and the hero's cards", now.meta.decks.size() == 1 and now.meta.decks[0].cards == old.meta.deck and now.meta.decks[0].hero == "brask" and now.meta.decks[0].kits.brask == ["Firebolt"] and now.meta.decks[0].name == "Starter")
	Decks.fresh(d, "nye", ["Firebolt"])
	var back := Dynasty.load_dynasty(J.json(d))
	ok("decks come back from a save", back.meta.decks.size() == 2 and back.meta.deckAt == 1.0 and back.meta.deckGo == 0.0 and back.meta.decks[1].cards == ["Firebolt"] and back.meta.decks[1].hero == "nye")
	for broken in [7.0, "x", {}, [], [null, 3.0, { "cards": "no" }], [{ "name": 5.0, "hero": "nobody", "cards": ["No Such Card", "Firebolt", null], "kits": [1.0] }]]:
		var hurt: Dictionary = J.parse(J.json(d))
		hurt.meta.decks = broken
		hurt.meta.deckAt = 9.0
		hurt.meta.deckGo = "x"
		var fixed := Dynasty.load_dynasty(J.json(hurt))
		ok("damaged decks load: %s" % str(broken).left(40), fixed.meta.decks.size() == 1 and Decks.open(fixed).hero in ["tallow", d.hero] and Decks.open(fixed).cards.all(func(n): return Cards.CARD.has(n)))
	ok("an unfinished deck changes nothing in play", d.meta.deck.size() == 30 and d.hero == "tallow")
	Decks.drop(d)
	ok("a deck can go, the last one can't", d.meta.decks.size() == 1 and Decks.open(d).cards.size() == 30)
	Decks.drop(d)
	ok("one deck stays", d.meta.decks.size() == 1)


## Every card a player can own fills to a legal deck of one element, from a full collection and from the first cards.
func fills() -> void:
	var all := {}
	for x in Meta.pool(d.meta): all[x.name] = 3
	var off := []
	for n in all:
		var rest := all.duplicate()
		rest[n] -= 1
		var r := Combos.fill([n], rest)
		var most: int = r.deck.reduce(func(a, x): return maxi(a, r.deck.count(x)), 0)
		var others := r.deck.filter(func(x): return not Cards.CARD[x].element in [r.element, "Neutral"]).size() as int
		var turrets := r.deck.filter(func(x): return Cards.CARD[x].type == "Turret").size() as int
		if r.deck.size() != 30 or most > 3 or others or turrets < 7 or r.deck[0] != n: off.append(n)
	ok("every card fills to 30 of one element, with turrets %s" % [off], off.is_empty())
	var few := {}
	for n in Cards.STARTER_DECK: few[n] = few.get(n, 0) + 1
	few["Spray Tower"] -= 1
	ok("the first cards fill to 30 too", Combos.fill(["Spray Tower"], few).deck.size() == 30)
	few = { "Firebolt": 1 }
	ok("too few cards stop short", Combos.fill(["Firebolt"], few).deck.size() == 2)
	ok("combos: what Burns goes with what likes burning enemies", Combos.pair("Brazier Tower", "Pyre Engine") > 0)
	ok("and what Chills with what likes frozen ones", Combos.pair("Rime Sprayer", "Frost Lance") > 0)
	var lonely := Cards.CARDS.filter(func(x): return not x.get("token") and x.element != "Neutral" and Combos.partners(x.name, all.keys()).is_empty()).size() as int
	print("     %d cards of an element have no partner" % lonely)


func kits() -> void:
	var deck := Decks.open(d)
	var code := Decks.code(deck)
	var read := Decks.read(d, code)
	var a: Array = read.cards.duplicate()
	var b: Array = deck.cards.duplicate()
	a.sort()
	b.sort()
	ok("a deck code brings the deck back", a == b and read.hero == deck.hero)
	ok("other text is no code", Decks.read(d, "hello") == {} and Decks.read(d, "") == {})
	d.meta.owned["Riptide"] = 1.0
	ok("codes bring only owned cards", Decks.read(d, "RK1.tallow.riptide-3").cards == ["Riptide"])
	d.meta.owned["Riptide"] = 3.0
	Decks.fresh(d, "tallow")
	Decks.give(d, "Riptide", 1, 1)
	ok("the hero has one copy, two are left", Decks.kit(d, 1) == ["Riptide"] and Decks.left(d, "Riptide", 1) == 2 and not Decks.room(d, "Riptide", 1))
	Decks.drop(d)


# ---------------- the page ----------------
func page() -> void:
	c.open("deck")
	await wait(8)
	ok("no card of the deck covers another", _clear_table())
	ok("the box says Deck", p.felt.find_children("*", "Label", true, false).any(func(l): return l.text == "Deck"))
	var first: String = p.seen[0]
	await tap(p.hand.get_global_transform() * (p.hand.spot(0) + Vector2(p.hand.card_size().x - 30, 20)))
	ok("+ adds one", cards().size() == 31 and cards().has(first))
	ok("31 cards don't go to the castle", d.meta.deck.size() == 30 and not d.meta.deck.has(first))
	p.undo()
	await wait()
	ok("undo takes the card back", cards().size() == 30 and not cards().has(first))
	await tap(in_hand(1))
	await create_timer(0.4).timeout
	ok("one tap opens the card, among the hand", c.pop.visible and cards().size() == 30 and c.pop._fan.many == p.seen.size())
	await press(button("+", c.pop))
	ok("+ on its page adds one", cards().size() == 31 and c.pop.visible)
	c.pop.close()
	p.undo()
	await wait()
	var n: String = p.seen[2]
	await tap(in_hand(2))
	await tap(in_hand(2))
	await wait()
	ok("two quick taps add all copies", cards().count(n) == 3 and not c.pop.visible)
	var at := -1
	for i in p.tiles.get_child_count(): if p.tiles.get_child(i).id == n: at = i
	await tap(on_table(at))
	await tap(on_table(at))
	await wait()
	ok("and take all out again", cards().count(n) == 0 and cards().size() == 30)
	var out: String = p.tiles.get_child(4).id
	var had := cards().count(out)
	await move(in_hand(1), on_table(4))
	ok("a card dropped on another swaps with one copy", cards().size() == 30 and cards().count(out) == had - 1 and d.meta.deck == cards())
	p.undo()
	await wait()
	await move(in_hand(1), p.base.get_global_rect().position + Vector2(60, 20))
	ok("dropped beside the cards, the card is added", cards().size() == 31)
	p.undo()
	await wait()
	out = p.tiles.get_child(4).id
	await move(on_table(4), in_hand(1))
	ok("a card dragged to the hand leaves the deck", cards().size() == 29 and cards().count(out) == had - 1)
	p.undo()
	await wait()
	var x: float = p.hand.at
	await move(in_hand(2), in_hand(2) - Vector2(500, 10))
	ok("sideways slides the hand and moves no card", p.hand.at > x + 200.0 and cards().size() == 30)
	p.hand.to(0)
	finger(on_table(2), true)
	await create_timer(0.7).timeout
	finger(on_table(2), false)
	await wait()
	ok("holding a card shows what goes with it", p.mate != "" and not c.pop.visible and p.seen.size() > 0 and p.seen.all(func(y): return y == p.mate or Combos.pair(p.mate, y) > 0))
	p._clear()
	p.again()
	p.bar.jumped.emit(3)
	await wait()
	ok("the bar jumps to a cost", p._group(p.seen[p.hand.front()], "Cost") == 3)
	p.elements = ["Frost"]
	p.types = ["Trap"]
	p.again()
	ok("filters", p.seen.size() > 3 and p.seen.all(func(y): return Cards.CARD[y].element == "Frost" and Cards.CARD[y].type == "Trap"))
	p._clear()
	p.search = "BURN"
	p.grid = true
	p.again()
	ok("search reads the cards' words", p.seen.has("Firebolt") and not p.seen.has("Spray Tower"))
	p._done_searching()
	for s in DeckPage.SORTS:
		p.sort = s
		p.again()
		var g := p.seen.map(func(y): return p._group(y, s))
		var sorted := g.duplicate()
		sorted.sort()
		ok("sorted by " + s, g == sorted)
	p.sort = "Cost"
	p.again()
	await decks()


func _clear_table() -> bool:
	var r := p.tiles.get_children().filter(func(t): return t is DeckTile).map(func(t): return t.get_global_rect())
	for i in r.size():
		if not p.tiles.get_global_rect().grow(3).encloses(r[i]): return false
		for j in i: if r[i].intersects(r[j]): return false
	return r.size() > 0


func decks() -> void:
	p.fresh()
	await wait()
	await press(c.pop.find_children("*", "Control", true, false).filter(func(n): return n is HeroCard and n.id == "brask")[0].get_parent())
	ok("a new deck is empty and has its hero", d.meta.decks.size() == 2 and cards().is_empty() and Decks.open(d).hero == "brask" and d.hero == "tallow")
	ok("an empty deck has nothing to fill", button("Fill my deck", p.base) == null)
	p.add("Firebolt")
	await wait()
	await press(button("Fill my deck", p.base))
	ok("Fill my deck: 30 cards, and they go to the next castle with their hero", cards().size() == 30 and cards().has("Firebolt") and d.meta.deck == cards() and d.hero == "brask" and _clear_table())
	p.undo()
	await wait()
	ok("undo empties what was filled", cards() == ["Firebolt"])
	p.fill()
	await wait()
	p.summary()
	await wait()
	ok("the summary opens", button("Test hand", c.pop) != null)
	await press(button("Double", c.pop))
	ok("a double", d.meta.decks.size() == 3 and cards().size() == 30 and Decks.open(d).name == "Brask 2")
	p.summary()
	await wait()
	await press(button("Delete", c.pop))
	ok("deleted", d.meta.decks.size() == 2)
	await press(button("Undo", p.toast))
	ok("and back", d.meta.decks.size() == 3 and Decks.open(d).name == "Brask 2")
	Decks.open(d).cards = Meta.pool(d.meta).slice(0, 30).map(func(y): return y.name)
	p.draw()
	await wait()
	ok("30 different cards don't cover each other", _clear_table() and p.tiles.get_child_count() == 30)
	p.spread = true
	p.draw()
	await wait()
	ok("nor when the deck is opened up", _clear_table() and not p.hand.visible)
	for i in 9: if d.meta.decks.size() < Decks.MOST: Decks.fresh(d, "tallow")
	c.go("deck")
	await wait()
	ok("six decks at most, each with its own name", button("New", p.strip) == null and J.once(d.meta.decks.map(func(y): return y.name)).size() == Decks.MOST)
	p.pick(1)
	await wait()


func hero() -> void:
	c.go("deck:hero")
	await wait()
	var h: HeroPage = c.get_node("HeroPage")
	ok("the hero's page opens", h.id == "brask" and button("Take Brask", h) == null)
	h.show_hero("halla")
	await wait()
	await press(button("Take Halla", h))
	ok("another hero joins the deck", Decks.open(d).hero == "halla" and d.hero == "halla" and c.get_node_or_null("HeroPage") == null)
	p.undo()
	ok("which can be undone", d.hero == "brask")
	for x in J.data("heroes.json"):
		h = null
		HeroPage.open(c, x.id)
		await wait(2)
		h = c.get_node("HeroPage")
		if not h._here(x.id) and button("Take " + x.name, h): ok(x.name + " hasn't joined and can't be taken", false)
	await press(h.get_node("Back"))
	ok("back to the deck", c.get_node_or_null("HeroPage") == null)
