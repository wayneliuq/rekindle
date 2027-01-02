extends "res://tests/kit_app.gd"
## Opens packs as a player would: tears them, taps through the cards, hurries, skips.

const LONGEST := { 1: 9.0, 10: 13.0 }  ## seconds an opening may take a player who taps when asked, with 3.5 more for each new epic card after the first
const FLASHES := 3  ## at most this many bursts of light in any second

var c: Castle


## The player has no Rare of this pack yet, so those that are drawn are new.
func lack_epics() -> void:
	for x in Meta.theme_pool("firebreak", 4.0): if x.rarity == "Rare": d.meta.owned.erase(x.name)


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
	var at := c.size * Vector2(0.5, 0.45)
	while not gone() and time < 90.0:
		if taps == "mad": await tap(at, 0)
		elif o.phase == "tear":
			if by_swipe: await drag(at - Vector2(450, 0), at + Vector2(450, 0))
			else: await tap(at, 0)
		elif o.phase == "wait": await tap(at, 0)
		await process_frame
		if gone(): break
		if o._sparks._glows.size() > glows: bursts.append(o._clock)
		glows = o._sparks._glows.size()
		bursts = bursts.filter(func(t): return t > o._clock - 1.0)
		most = maxi(most, bursts.size())
		time = o._clock
	return { "time": time, "flashes": most }


## The large card has turned and waits for a tap: it lies still enough to read, and only floats. How far it leans, and its fastest move in a second.
func floats(o: Node, seconds: float) -> Dictionary:
	var out := { "leans": 0.0, "moves": 0.0, "turns": 0.0 }
	var at: Vector2 = o._now.global_position
	var yaw: float = o._now.yaw
	var clock: float = o._clock
	while o._clock < clock + seconds:
		var was: float = o._clock
		await process_frame
		var dt: float = o._clock - was
		out.leans = maxf(out.leans, absf(o._now.rotation))
		out.moves = maxf(out.moves, o._now.global_position.distance_to(at) / dt)
		out.turns = maxf(out.turns, absf(angle_difference(yaw, o._now.yaw)) / dt)
		at = o._now.global_position
		yaw = o._now.yaw
	return out


## Every card that waits to be read holds still, whether it came at its own pace or was hurried.
func readable(hurried: bool) -> void:
	var how := "hurried" if hurried else "at its own pace"
	var o: Node = await show_haul([epic(0), epic(1), common(0), common(1)], {})
	var seen := 0
	while not gone():
		if o.phase == "tear": o._tear_rest()
		elif o.phase == "wait" and o._now and o._said:
			await wait(16)  # what is left of the burst dies away
			var f := await floats(o, 2.0)
			ok("an epic card, %s, can be read: it leans %.3f and moves %.0f a second" % [how, f.leans, f.moves],
				f.leans < 0.001 and f.moves < 30.0 and f.turns < 0.15)
			seen += 1
			o._go()
		elif o.phase == "wait": o._go()
		elif hurried: o._hurry()
		await process_frame
	ok("both epic cards waited to be read", seen == 2)


func epic(i: int) -> String:
	return Meta.theme_pool("firebreak", 4.0).filter(func(x): return Epic.is_epic(x.name))[i].name


func common(i: int) -> String:
	return Meta.theme_pool("firebreak", 4.0).filter(func(x): return x.rarity == "Common")[i].name


## Opens packs with exactly these cards, for a player who has `owned`.
func show_haul(names: Array, owned: Dictionary) -> Node:
	d.meta.owned = owned
	var p: PacksPage = c.pages.packs
	c.go("packs:firebreak")
	await wait()
	p._drawn = names.map(func(n): return { "name": n, "result": Meta.add_card(d.meta, n) })
	p._count = int(names.size() / Meta.PACK_SIZE)
	c.changed(0)
	PackOpening.open(c, "firebreak", PacksPage.COLOR["firebreak"], p._drawn)
	return c.get_node_or_null("PackOpening")


## How many cards came one by one, tapped and looked at, until the opening was over.
func moments(o: Node) -> int:
	var seen := []
	while not gone():
		if o.phase == "tear": o._tear_rest()
		elif o.phase == "wait":
			if o._now and not seen.has(o._now.get_instance_id()): seen.append(o._now.get_instance_id())
			o._go()
		await process_frame
	return seen.size()


## New cards on top and larger, copies below and close together, and one stack for all that turned into Shards. Only new epics wait.
func sorts() -> void:
	var o: Node = await show_haul([common(0), common(1), epic(0), common(2)], { common(1): 1.0, epic(0): 1.0, common(2): 3.0 })
	var at := {}
	for x in o._cards: at[x.name] = x
	ok("a card that turned into Shards is not among the cards that are dealt", at.size() == 3 and not at.has(common(2)) and o._melted != null)
	ok("a new card lies above the copies and is larger", at[common(0)].at.y < at[common(1)].at.y and at[common(0)].w > at[common(1)].w)
	ok("the stack of Shards lies below them", o._melted.position.y > at[common(1)].at.y)
	ok("an epic card that is owned waits for no tap", await moments(o) == 0)
	await wait()
	ok("the list has the three groups", says("New", c) and says("More copies", c) and says("Turned into Shards", c))
	ok("and the Shards", says("+" + J.s(Meta.shards_for(d.meta, common(2))), c))
	o = await show_haul([epic(0), epic(0), epic(1), common(2)], { epic(1): 3.0, common(2): 3.0 })
	ok("a new epic card waits once, however many copies came", o._cards.size() == 1 and o._cards[0].n == 2 and await moments(o) == 1)
	o = await show_haul([common(0), common(1), common(0), common(1)], { common(0): 3.0, common(1): 3.0 })
	ok("only Shards: one stack, and nothing to tap", o._cards.is_empty() and o._melted != null and await moments(o) == 0 and done())


func done() -> bool:
	return button("Done", c.foot) != null


## The chance a pack's page gives for a card is how often it is drawn.
func odds() -> void:
	const PACKS := 20000
	for theme in Meta.THEMES:
		var said: Dictionary = Meta.draw_odds(d.meta, theme.id)
		var pool := Meta.theme_pool(theme.id, d.meta.realms)
		var r := Rng.new(3.0)
		var drawn := {}
		for i in PACKS: for name in Meta._draw(pool, r): drawn[name] = drawn.get(name, 0.0) + 1.0
		var all := PACKS * Meta.PACK_SIZE
		var off := []
		for name in said.per:  # five times the spread that chance itself has
			var p: float = said.per[name]
			if absf(drawn.get(name, 0.0) - p * all) > 5.0 * sqrt(p * all): off.append(name)
		ok("%s: every card comes as often as the page says %s" % [theme.id, off], off.is_empty() and drawn.size() == said.per.size())
		ok("%s: the chances add up" % theme.id, near(said.fresh + said.copy + said.shards, 1.0, 0.0001))


func go() -> void:
	await start_calm()
	Prefs.v.calm = false
	c = castle
	d.meta.realms = 4.0
	d.meta.freePack = false
	d.meta.wonPacks = 0.0
	d.embers = 1e6
	c.open("packs:")
	await wait()
	ok("every pack has a colour and a picture",
		Meta.THEMES.all(func(t): return PacksPage.COLOR.has(t.id) and PackBag.FACE.has(t.id) and Art.card(PackBag.FACE[t.id]) != null))
	ok("the picture is a card of that pack", Meta.THEMES.all(func(t): return Meta.theme_pool(t.id, 4.0).any(func(x): return x.name == PackBag.FACE[t.id])))
	odds()

	for n in [1, 10]:
		var had: float = d.meta.packs
		lack_epics()
		var o: Node = await buy(n)
		ok("%d: the opening shows" % n, o != null)
		ok("%d: the cards are yours before it starts" % n, d.meta.packs == had + n and o._cards.all(func(x): return d.meta.owned.get(x.name, 0.0) > 0.0))
		var h: PackHaul = o._haul
		var all: float = (h.fresh + h.copies).reduce(func(sum, x): return sum + x.n, 0.0)
		ok("%d: every card is accounted for" % n, o._cards.size() == h.fresh.size() + h.copies.size() and all <= n * Meta.PACK_SIZE
			and (all == n * Meta.PACK_SIZE) == h.melted.is_empty())
		ok("%d: every small card is on the screen" % n,
			o._cards.all(func(x): return Rect2(Vector2.ZERO, c.size).grow(-Look.EDGE + 1.0).encloses(Rect2(x.at - x.face.size * 0.5, x.face.size))))
		var epics: int = o._cards.filter(func(x): return x.moment).size()
		var r := await through(o, "when")
		var most: float = LONGEST[n] + 3.5 * maxi(0, epics - 1)
		ok("%d: it takes %.1f s with %d new epic cards, at most %.1f" % [n, r.time, epics, most], gone() and r.time <= most)
		ok("%d: the list is there afterwards" % n, done())
		o = await buy(n)
		r = await through(o, "when", false)
		ok("%d: a tap tears it too" % n, gone() and done())
		lack_epics()
		o = await buy(n)
		epics = o._cards.filter(func(x): return x.moment).size()
		most = LONGEST[n] + 3.5 * maxi(0, epics - 1)
		r = await through(o, "mad")
		ok("%d: with tap after tap it takes %.1f s with %d new epic cards and flashes %d times a second" % [n, r.time, epics, r.flashes],
			gone() and done() and r.time < most * 0.7 and r.flashes <= FLASHES)

	await sorts()
	await readable(false)
	await readable(true)

	var skipped := 0
	var stayed := []
	for at in [2, 8, 16, 24, 32, 40, 48, 60]:
		var o: Node = await buy(10)
		for i in at:
			if gone(): break
			if o.phase == "tear": o._tear_rest()
			elif o.phase == "wait": o._go()
			await process_frame
		if gone(): continue  # over by itself
		await tap(o._words.get_children().filter(func(x): return x is Button)[0])
		await wait(12)
		skipped += 1
		if not gone() or not done(): stayed.append(at)
	ok("Skip ends it at any moment (%d tried) %s" % [skipped, stayed], stayed.is_empty() and skipped >= 5)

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
