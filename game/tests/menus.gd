extends SceneTree
## Checks what the menus remember and forget: undo, filters, scrolling, a card in the hand of the player, and what changes by itself.
## It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/menus.gd

var play: Control
var c: Castle
var p: DeckPage
var bad := 0


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait(n := 6) -> void:
	for i in n: await process_frame


func finger(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	e.global_position = at
	root.push_input(e, true)


func slide(from: Vector2, to: Vector2) -> void:
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		e.relative = (to - from) / 8.0
		root.push_input(e, true)
		await process_frame


func press(words: String) -> bool:
	for l in play.find_children("*", "", true, false):
		if not (l is Label or l is Button) or l.text != words or not l.is_visible_in_tree(): continue
		var n: Node = l
		while n and not n is Button: n = n.get_parent()
		if n == null: continue
		var at: Vector2 = n.get_global_transform() * (n.size * 0.5)
		finger(at, true)
		await process_frame
		finger(at, false)
		await wait()
		return true
	return false


func rich() -> void:
	var d: Dictionary = play.d
	Dynasty.skip_lessons(d)
	d.level = 24.0; d.sieges = 6.0; d.meta.realms = 4.0; d.embers = 90000.0; d.meta.emberEarned = 90000.0; d.meta.shards = 500.0
	for x in Meta.pool(d.meta): d.meta.owned[x.name] = 3.0


func held_card() -> bool:
	return c.find_children("*", "CardFace", true, false).any(func(f): return is_equal_approx(f.rotation, deg_to_rad(-4)))


func toast_shows() -> bool:
	return p.toast != null and is_instance_valid(p.toast) and not p.toast.is_queued_for_deletion()


func _run() -> void:
	await wait(10)
	play = current_scene
	Prefs.v.calm = true
	rich()
	c = play.castle
	p = c.pages.deck
	c.open("deck")
	await wait()
	await _filters()
	await _undo()
	await _scrolling()
	await _drag()
	await _by_itself()
	await _learning()
	print("menus: %d WRONG" % bad)
	quit(1 if bad else 0)


func _filters() -> void:
	p.elements = ["Fire"]
	p.spread = true
	p.draw()
	var with := p.partners(c, "Spray Tower")
	c.show_card("Spray Tower")
	await wait()
	ok("a card says what goes with it", await press("Goes with this"))
	ok("and shows all of those, whatever was filtered before (%d of %d)" % [p.seen.size(), with.size()], p.hand.visible and with.all(func(n): return p.seen.has(n)))
	p._clear()
	p.again()


## A card with copies left.
func _other() -> String:
	return J.find(p.seen, func(n): return n != "Firebolt" and p.left(n) > 0)


func _undo() -> void:
	var d: Dictionary = play.d
	var cards := func() -> Array: return Decks.open(play.d).cards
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
	Dynasty.skip_lessons(play.d)
	c.open("deck")
	await wait()
	p.undo()
	ok("undo doesn't reach into the castle that was erased", cards.call().size() == 30)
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
		Decks.open(play.d).cards = Decks.open(play.d).cards.slice(0, 20)
		c.refresh()
		await wait()
		var from: Vector2 = p.hand.get_global_transform() * (p.hand.spot(0) + p.hand.card_size() * Vector2(0.4, 0.75))
		var to: Vector2 = p.felt.get_global_rect().get_center()
		finger(from, true)
		await slide(from, to)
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
	var d: Dictionary = play.d
	c.open("book:missions")
	await wait()
	d.missions.daily[0].done = Missions.day(J.now()) - 1.0
	d.missions.daily[0].paid = true
	c.refresh()
	await create_timer(0.6).timeout
	ok("new missions come at midnight, also while the page is open", d.missions.daily[0].done < 0.0)

	Meta.start_research(d.meta, "Quick Study", J.now(), func(_p): return true)
	c.go("lab:research")
	await wait()
	var first := c._page.get_child(0)
	var at := Vector2(40, 1200)
	finger(at, true)
	d.meta.job = null
	await create_timer(0.6).timeout
	ok("nothing is swapped under a finger", is_instance_valid(first) and not first.is_queued_for_deletion() and first.is_inside_tree())
	finger(at, false)
	await create_timer(0.6).timeout
	ok("the page follows once the finger is up", not is_instance_valid(first) or not first.is_inside_tree())


## A learned skill changes the page in place; what is then on screen is what a page made from nothing shows.
func _learning() -> void:
	var d: Dictionary = play.d
	d.level = 40.0
	d.meta.skills = {}
	c.go("lab:skills")
	await wait()
	var says := func() -> Array:
		return (c.bar.find_children("*", "", true, false) + c._page.find_children("*", "", true, false)).filter(func(n): return n is Label or n is RichTextLabel).map(func(n): return [n.text, n.modulate, n.get_parent().modulate, n.get_theme_color("font_color")])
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
