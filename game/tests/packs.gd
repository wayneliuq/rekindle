extends SceneTree
## Opens packs as a player would: tears them, taps through the cards, hurries, skips. It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 --fixed-fps 20 -s tests/packs.gd

const LONGEST := { 1: 9.0, 10: 13.0 }  ## seconds an opening may take a player who taps when asked, with 3.5 more for each Rare after the first
const FLASHES := 3  ## at most this many bursts of light in any second

var play: Control
var c: Castle
var bad := 0


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func press(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func tap(p: Vector2) -> void:
	press(p, true)
	await process_frame
	press(p, false)


func swipe(from: Vector2, to: Vector2) -> void:
	press(from, true)
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		root.push_input(e, true)
		await process_frame
	press(to, false)


func wait(n := 4) -> void:
	for i in n: await process_frame


func buy(n: int, id := "firebreak") -> Node:
	c.go("packs:" + id)
	await wait()
	c.pages.packs._open(c, n, id)
	return c.get_node_or_null("PackOpening")


func gone() -> bool:
	return c.get_node_or_null("PackOpening") == null


## Goes through a whole opening and gives how long it took. `taps`: when = only when asked, mad = every other frame.
func through(o: Node, taps: String, by_swipe := true) -> Dictionary:
	var time := 0.0
	var bursts := []
	var glows := 0
	var most := 0
	var at := size() * Vector2(0.5, 0.45)
	while not gone() and time < 90.0:
		if taps == "mad": await tap(at)
		elif o.phase == "tear":
			if by_swipe: await swipe(at - Vector2(450, 0), at + Vector2(450, 0))
			else: await tap(at)
		elif o.phase == "wait": await tap(at)
		await process_frame
		if gone(): break
		if o._sparks._glows.size() > glows: bursts.append(o._clock)
		glows = o._sparks._glows.size()
		bursts = bursts.filter(func(t): return t > o._clock - 1.0)
		most = maxi(most, bursts.size())
		time = o._clock
	return { "time": time, "flashes": most }


func size() -> Vector2:
	return c.size


func done() -> bool:
	return not c.foot.find_children("*", "Label", true, false).filter(func(l): return l.text == "Done").is_empty()


func _run() -> void:
	for i in 4: await process_frame
	play = current_scene
	c = play.castle
	Dynasty.skip_lessons(play.d)
	Prefs.v.calm = false
	var d: Dictionary = play.d
	d.meta.realms = 4.0
	d.meta.freePack = false
	d.meta.wonPacks = 0.0
	d.embers = 1e6
	c.open("packs:")
	await wait()
	ok("every pack has a colour and a picture", Meta.THEMES.all(func(t): return PacksPage.COLOR.has(t.id) and PackBag.FACE.has(t.id) and Art.card(PackBag.FACE[t.id]) != null))
	ok("the picture is a card of that pack", Meta.THEMES.all(func(t): return Meta.theme_pool(t.id, 4.0).any(func(x): return x.name == PackBag.FACE[t.id])))

	for n in [1, 10]:
		var had: float = d.meta.packs
		var o: Node = await buy(n)
		ok("%d: the opening shows" % n, o != null)
		ok("%d: the cards are yours before it starts" % n, d.meta.packs == had + n and o._cards.all(func(x): return d.meta.owned.get(x.name, 0.0) > 0.0))
		var ranks: Array = o._cards.map(func(x): return PackOpening.ORDER.find(x.rarity))
		var in_order := ranks.duplicate()
		in_order.sort()
		ok("%d: sorted by rarity, all %d cards" % [n, ranks.size()], ranks == in_order and ranks.size() == n * int(Meta.PACK_SIZE))
		ok("%d: every small card is on the screen" % n, o._cards.all(func(x): return Rect2(Vector2.ZERO, size()).grow(-Look.EDGE + 1.0).encloses(Rect2(x.at - x.face.size * 0.5, x.face.size))))
		var rares: int = ranks.count(0)
		var r := await through(o, "when")
		var most: float = LONGEST[n] + 3.5 * maxi(0, rares - 1)
		ok("%d: it takes %.1f s with %d Rares, at most %.1f" % [n, r.time, rares, most], gone() and r.time <= most)
		ok("%d: the list is there afterwards" % n, done())
		o = await buy(n)
		r = await through(o, "when", false)
		ok("%d: a tap tears it too" % n, gone() and done())
		o = await buy(n)
		rares = o._cards.filter(func(x): return x.rarity == "Rare").size()
		most = LONGEST[n] + 3.5 * maxi(0, rares - 1)
		r = await through(o, "mad")
		ok("%d: with tap after tap it takes %.1f s with %d Rares and flashes %d times a second" % [n, r.time, rares, r.flashes], gone() and done() and r.time < most * 0.7 and r.flashes <= FLASHES)

	# Skip ends it at any moment
	var worst := true
	for at in [2, 8, 20, 40, 60, 90, 130]:
		var o: Node = await buy(10)
		for i in at:
			if o.phase == "tear": o._tear_rest()
			elif o.phase == "wait": o._go()
			await process_frame
		if gone(): continue
		var skip: Button = o._words.get_children().filter(func(x): return x is Button)[0]
		await tap(skip.get_global_rect().get_center())
		await wait(12)
		worst = worst and gone() and done()
	ok("Skip ends it at any moment", worst)

	var o: Node = await buy(10)
	await wait(20)
	c.close()
	await wait()
	ok("closing the castle ends it", gone())
	c.open("packs:")
	Prefs.v.calm = true
	o = await buy(10)
	ok("Reduce motion goes straight to the cards", o == null and done())
	Prefs.v.calm = false

	print("packs: %d WRONG" % bad)
	quit(1 if bad else 0)
