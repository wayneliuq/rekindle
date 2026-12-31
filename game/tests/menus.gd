extends "res://tests/kit_app.gd"
## What the menus remember and forget: undo, filters, scrolling, a card in the hand of the player, and what changes by itself.

var c: Castle
var p: DeckPage


func go() -> void:
	await start()
	Prefs.v.calm = true
	rich()
	c = castle
	p = c.pages.deck
	c.open("deck")
	await wait()
	await _filters()
	await _depth()
	await _evolutions()
	await _undo()
	await _scrolling()
	await _drag()
	await _by_itself()
	await _learning()
	await _ranking()


func rich() -> void:
	Dynasty.skip_lessons(d)
	d.level = 24.0
	d.sieges = 6.0
	d.embers = 90000.0
	d.meta.realms = 4.0
	d.meta.emberEarned = 90000.0
	d.meta.shards = 500.0
	for x in Meta.pool(d.meta): d.meta.owned[x.name] = 3.0


func held_card() -> bool:
	return c.find_children("*", "CardFace", true, false).any(func(f): return is_equal_approx(f.rotation, deg_to_rad(-4)))


func toast_shows() -> bool:
	return p.toast != null and is_instance_valid(p.toast) and not p.toast.is_queued_for_deletion()


func _filters() -> void:
	p.elements = ["Fire"]
	p.spread = true
	p.draw()
	var with := p.partners(c, "Water Cannon").filter(func(n): return Decks.open(d).cards.count(n) < d.meta.owned[n])  # a copy is left
	c.show_card("Water Cannon")
	await wait()
	await press("Goes with this")
	ok("and shows all of those, whatever was filtered before (missing: %s)" % [with.filter(func(n): return not p.seen.has(n))],
		p.hand.visible and with.all(func(n): return p.seen.has(n)))
	p._clear()
	p.again()


## A big card's page shows its subject over the frame and its background behind it; an ordinary card has one picture.
func _depth() -> void:
	for it in [["The Warwolf", 2], ["Water Cannon", 0]]:
		c.show_card(it[0])
		await wait()
		var layers := c.pop.find_children("*", "Depth", true, false)
		ok("%s has %d layers" % it, layers.size() == it[1] and (layers.is_empty() or layers[0].get_index() < layers[1].get_index() - 1))
		c.pop.close()
		await wait()


## A building's page tells what it can become, also that of a Seed; a spell's has nothing of the kind.
func _evolutions() -> void:
	for it in [["Water Cannon", "Water Cannon"], ["Oak Seed", "Warden Oak"], ["Undertow", ""]]:
		c.show_card(it[0])
		await wait()
		var says: String = " ".join(c.pop.find_children("*", "RichTextLabel", true, false).map(func(l): return l.get_parsed_text()))
		var all: Array = Evo.FORMS.get(it[1], []) + DealList.OF.get(it[1], [])
		ok("the page of %s names its %d evolutions" % [it[0], all.size()], all.size() == (4 if it[1] else 0) and says.contains("Rank 2")
			and all.all(func(x): return says.contains(x.name)) and (it[1] != "" or not says.contains("on the map: choose")))
		c.pop.close()
		await wait()


## A card with copies left.
func _other() -> String:
	return J.find(p.seen, func(n): return n != "Firebolt" and p.left(n) > 0)


func _undo() -> void:
	var cards := func() -> Array: return Decks.open(d).cards
	Decks.open(d).cards = cards.call().slice(0, 20)
	p.draw()
	p.add_all("Firebolt")
	ok("all copies at once can be undone from the line above the hand", toast_shows())
	p.add(_other())
	ok("the next change takes that line away, so Undo never means another change", not toast_shows())
	var was: int = cards.call().size()
	p.undo()
	ok("undo takes back the last change", cards.call().size() == was - 1)

	p.add(_other())
	p.rename()
	await wait()
	for f in c.pop.find_children("*", "LineEdit", true, false): f.text = "Mine"
	await press("Done")
	ok("a new name", Decks.open(d).name == "Mine")
	p.add(_other())
	p.undo()
	ok("undoing a card keeps the name", Decks.open(d).name == "Mine")
	was = cards.call().size()
	p.undo()
	ok("the name can be undone too, by itself", Decks.open(d).name == "Starter" and cards.call().size() == was)

	Decks.double(d)
	c.refresh()
	await wait()
	p.summary()
	await wait()
	await press("Delete")
	ok("a deck is deleted, with a way back", d.meta.decks.size() == 1 and toast_shows())
	await press("Undo")
	ok("and comes back", d.meta.decks.size() == 2)

	p.add(_other())
	c.close()
	play.erase()
	await wait()
	Dynasty.skip_lessons(d)
	c.open("deck")
	await wait()
	p.undo()
	ok("undo doesn't reach into the castle that was erased", cards.call().size() == 40)
	rich()
	play.save()


func _scrolling() -> void:
	c.go("packs:rising-tide")
	await wait()
	c._scroll.scroll_vertical = 700
	await wait()
	ok("a long page scrolls", c._scroll.scroll_vertical == 700)
	c.refresh()
	await wait()
	ok("and stays there when it is drawn again", c._scroll.scroll_vertical == 700)
	c.go("lab:skills")
	await wait()
	ok("another tab opens at the top", c._scroll.scroll_vertical == 0)
	c.go("packs:rising-tide")
	await wait()
	c._scroll.scroll_vertical = 700
	await wait()
	c.pages.packs._open(c, 10, "rising-tide")
	await wait()
	ok("so do the cards that were drawn", c._scroll.scroll_vertical == 0)


func _drag() -> void:
	for how in ["the page is drawn again", "the castle closes", "another tab opens"]:
		c.open("deck")
		await wait()
		Decks.open(d).cards = Decks.open(d).cards.slice(0, 20)
		c.refresh()
		await wait()
		var from: Vector2 = p.hand.get_global_transform() * (p.hand.spot(0) + p.hand.card_size() * Vector2(0.4, 0.75))
		var to: Vector2 = p.felt.get_global_rect().get_center()
		finger(from, true)
		for i in 8:
			glide(from.lerp(to, i / 8.0), from.lerp(to, (i + 1) / 8.0))
			await process_frame
		ok("a card is picked up", held_card())
		match how:
			"the page is drawn again": c.refresh()
			"the castle closes": c.close()
			_: c.go("home")
		await wait()
		finger(to, false)
		await wait()
		ok("no card stays on the screen when " + how, not held_card())


func _by_itself() -> void:
	c.open("book:missions")
	await wait()
	d.missions.daily[0].done = Missions.day(J.now()) - 1.0
	d.missions.daily[0].paid = true
	c.refresh()
	await seconds(0.6)
	ok("new missions come at midnight, also while the page is open", d.missions.daily[0].done < 0.0)

	Meta.start_research(d.meta, "Quick Study", J.now(), func(_p): return true)
	c.go("lab:research")
	await wait()
	var first := c._page.get_child(0)
	var at := Vector2(40, 1200)
	finger(at, true)
	d.meta.job = null
	await seconds(0.6)
	ok("nothing is swapped under a finger", is_instance_valid(first) and not first.is_queued_for_deletion() and first.is_inside_tree())
	finger(at, false)
	await seconds(0.6)
	play.tip.close()  # that tap was on a project, which says how long it takes
	ok("the page follows once the finger is up", not is_instance_valid(first) or not first.is_inside_tree())


## A learned skill changes the page in place; what is then on screen is what a page made from nothing shows.
func _learning() -> void:
	d.level = 40.0
	d.meta.skills = {}
	c.go("lab:skills")
	await wait()
	var says := func() -> Array:
		var words := []
		for place in [c.bar, c._page]: words += place.find_children("*", "Label", true, false) + place.find_children("*", "RichTextLabel", true, false)
		return words.map(func(n): return [n.text, n.modulate, n.get_parent().modulate, n.get_theme_color("font_color")])
	var same := true
	for t in Meta.TIERS: for sk in t.skills:
		if Meta.can_learn(d.meta, d.level, sk.name) != null: continue
		c.pages.lab._learn(c, sk.name)
		await wait(2)
		var now: Array = says.call()
		c.refresh()
		await wait(2)
		same = same and now == says.call()
	ok("every skill of level 40 learned, one by one (%d)" % d.meta.skills.size(), d.meta.skills.size() > 8 and Meta.points_free(d.meta, d.level) < 2.0)
	ok("the page always shows what a new page would", same)


## A rank costs what the button says, and counts at once: on the card, in the siege being fought and in the next one.
func _ranking() -> void:
	var name := "Firebolt"
	d.embers = 1e6
	d.meta.shards = 1e4
	c.show_card(name)
	var cost: Dictionary = Meta.rank_cost(name, 2.0)
	var had := [d.embers, d.meta.shards]
	await press("Rank 2 for")
	ok("the price on the button is taken", d.embers == had[0] - cost.embers and d.meta.shards == had[1] - cost.shards)
	ok("the page shows the new rank, and offers the next", button("Rank 3 for", c.pop) != null)
	ok("the running siege and the next one have the rank", [play.s, c.next, play.new_siege()].all(func(s): return Fx.rank_in(s, name) == 2.0))
	c.pop.close()
