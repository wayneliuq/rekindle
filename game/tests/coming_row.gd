extends "res://tests/kit_app.gd"
## Checks the tiles on the castle wall on the real screen: they fit however many effects there are, nothing hides behind them, each opens
## its page at a tap, and an effect that comes is told at its tile. What the tiles say is checked in coming.gd.

var s: Dictionary


func go() -> void:
	many()
	await start_calm()
	d.realm = 3.0
	d.meta.realms = 4.0
	d.sieges = 9.0
	d.hero = "halla"
	play.start_siege(false, "", false)
	play.sheet.close()
	s = play.s
	s.hero.on = true
	s.fx.clear()
	s.begun = true
	s.still = true  # only what the test calls for: enemies that come by themselves would take the gate
	s.sp.picks.clear()  # a spoil to choose opens by itself, in the middle of the taps
	await full()
	await taps()
	await tells()
	await hero()
	await signs()


func made(kind: String, i: int, more := {}) -> Dictionary:
	return J.mix([{ "id": "%s%d" % [kind, i], "kind": kind, "of": { "card": "Mana Well" }, "gives": "", "left": 2.0 + i, "every": 40.0, "pads": [], "many": 1,
		"sign": "health" }, more])


## However many effects of each kind there are: every one has a tile or is counted on the last one, and none takes more than its room.
func many() -> void:
	var wrong := 0
	for most in [4, 7, 9]:
		for a in 12: for b in 6: for c in 6:
			var all := range(a).map(func(i): return made(Coming.SECONDS, i, { "still": "road" if i % 2 else "" }))
			all += range(b).map(func(i): return made(Coming.SECONDS, 20 + i, { "left": 20.0 * (floorf(i / 2.0) + 1.0) }))
			all += range(c).map(func(i): return made(Coming.WHEN, i))
			var tiles := ComingRow.arrange(ComingRow.in_order(all), most)
			var stood := {}
			for t in tiles: for e in t.list: stood[e.id] = true
			if tiles.size() > most or stood.size() != all.size(): wrong += 1
	ok("at most the places there are, and nobody is left out (%d wrong)" % wrong, wrong == 0)
	var next := ComingRow.arrange([made(Coming.SECONDS, 1), made(Coming.WHEN, 2), made(Coming.WHEN, 3, { "used": true })], 9)
	ok("what has happened already has none", next.size() == 2 and next.all(func(t): return t.list.size() == 1))


## Builds a battle with something of every kind.
func full() -> void:
	open_pads(s)
	for n in ["Donkey Engine", "Winding Engine", "Mana Well", "Windmill Battery", "The Elder Grove", "The Undying Forge", "Oak Seed", "Tide Bell"]:
		if not ok("%s stands" % n, put(s, n) >= 0): return
	s.hand = [Fx.inst(s, "Breakwater"), Fx.inst(s, "Counterweight")]
	s.lasting = [{ "name": "Spring Tide", "from": 1.0, "until": 3.0, "uid": 1.0, "pow": 1.0 }]
	s.sp.heirs = ["bellrope", "conch"]
	s.sp.rallyUntil = s.t + 15.0
	s.hornUntil = s.t + 15.0
	s.echoNext = true
	s.eff.drawEvery = 3.0
	s.eff.echoHalf = 0.5
	s.mana = 0.0
	await settle()


func settle() -> void:
	for page in [play.sheet, play.tip]: page.close()
	play.refresh()
	await wait(3)


func taps() -> void:
	var row: ComingRow = play.hud.row
	for name in ["Breakwater", "Counterweight", "The Undying Forge"]:
		var its := row.all.filter(func(e): return e.of.get("card") == name)
		ok("%s has no tile: the hand or the crystals show it" % name, its.size() == 1 and its[0].has("seen")
			and ComingRow.arrange(its, 9).is_empty())
	var signs_ := row.tiles.map(func(t): return play.hud.zone("soon:" + t.key))
	ok("%d tiles, the last one for the rest" % signs_.size(), signs_.size() == 9 and row.tiles[-1].has("more"))
	var bad_ := 0
	for i in signs_.size():
		var r: Rect2 = signs_[i]
		if r.position.x < 20.0 or r.end.x > play.hud.size.x - 20.0 or r.end.y > play.hud.dock_y() + 1.0 or r.size.x < 88.0: bad_ += 1
		if i and signs_[i - 1].end.x > r.position.x + 1.0: bad_ += 1
	ok("they stand side by side between the edges, above the dock", bad_ == 0)
	for t in row.tiles.duplicate():
		await tap(play.hud.zone("soon:" + t.key).get_center())
		var rows: int = play.sheet._box.get_children().filter(func(c): return c is Button).size()
		var wants: int = row.all.size() if t.has("more") else t.list.size() if t.list.size() > 1 else 0
		ok("a tap on %s opens its page (%d of %d)" % [t.key, rows, wants], play.sheet.visible and rows == wants)
		if wants == 0: ok("and its building stands out", play.field.focus == t.list[0].pads)
		await settle()
	ok("closing the page lets the map go", play.field.focus.is_empty())


## An effect that comes: its tile jumps and its word floats up.
func tells() -> void:
	standing(s, 60.0, 1)
	for f in s.back: if f != null and f.card.name == "Mana Well": f.t = Traps.well_s(s, f, Fx.of(s, "Mana Well")) - 0.2
	play.refresh()
	var told := func() -> bool: return play.hud.row._words.any(func(w): return w.say == "Next card −1")
	for i in 60:
		if told.call(): break
		s.enemies[0].y = 60.0
		await wait(1)
	ok("the word is there as the Mana Well works", told.call())
	s.enemies.clear()


func hero() -> void:
	s.hero.hp = s.hero["max"] * 0.2
	s.hero.rest = true
	s.hero.tiredAt = s.hero.hp
	await settle()
	var r: Rect2 = play.hud.zone("soon:hero")
	if not ok("a resting hero has a tile", r.has_area()): return
	await tap(r.get_center())
	ok("which selects the hero", play.field.chosen and play.hero.visible)
	await tap(play.hud.zone("soon:hero").get_center())
	ok("and lets go again", not play.field.chosen)


## No sign of a building lies behind the row, in any realm.
func signs() -> void:
	for realm in 4:
		d.realm = float(realm)
		play.start_siege(false, "", false)
		await settle()
		var top: float = play.hud.row.top()
		var low := 0.0
		for site in RealmMap.map_of(float(realm)).sites.size(): low = maxf(low, play.field.px(play.field.site_art(site)).y)
		ok("realm %d: the lowest building (%.0f) stands above the row (%.0f)" % [realm + 1, low, top], low < top and play.field.sill + 21.0 < top)
