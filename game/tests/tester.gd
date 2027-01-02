extends "res://tests/kit_app.gd"
## The tester menu: presses its buttons, and checks that the real castle and iCloud stay as they were and that nothing of the menu
## is there in a build without the feature.

const REAL := ["rekindle-v1", "rekindle-siege-v1"]


func boot() -> void: Cloud.HERE = true


## Presses a button of the menu: the first with these words, or the nth.
func push(words: String, n := 0) -> void:
	await wait()
	var all := buttons(words, play.tester.sheet)
	if ok("there is a button %s" % words, all.size() > n): await reach(all[-1 - n])


## Time in a battle, without panels in the way.
func fight(seconds: float) -> void:
	for i in int(seconds / Num.N.tick):
		Siege.step(play.s, Num.N.tick)
		if play.s.over: return


func restart() -> void:
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await start()


func real() -> Array:
	return REAL.map(func(k): return J.load_text(k))


func go() -> void:
	await start()
	Prefs.v.calm = true
	var t: Tester = play.tester
	# the first moments of the tutorial cover the screen, and the button still works
	await seconds(1.0)
	await tap(play.tester.pill)
	ok("the button opens the menu, over the tutorial", t.sheet.visible and not play.guide.visible)
	ok("opening starts no test", not Tester.on)
	t.sheet.close()
	play.skip_lessons()
	d.embers = 777.0
	d.level = 12.0
	d.sieges = 5.0
	play.start_siege(false, "", false)
	play.s.aheadTo = 1.0
	Flow.begin(play.s)
	play.save()
	play._to_cloud(true)
	var was := real()
	var up = J.load_text(Cloud.OUT)
	ok("a castle, a siege and a copy in iCloud to look after", was[0] != null and was[1] != null and up != null)

	t.open()
	await push("Copy my castle")
	ok("the test begins on a copy", Tester.on and d.embers == 777.0 and d.level == 12.0 and play.s.danger == 1.0)
	ok("iCloud is off", not Cloud.on)
	was[0] = J.load_text(REAL[0])  # saved once more as the test began
	was[1] = J.load_text(REAL[1])
	t.open()
	await wait()

	# Danger
	await push("+10")
	ok("ten up", play.s.danger == 11.0 and play.s.enemies.is_empty())
	await push("−1")
	ok("one down", play.s.danger == 10.0)
	await push("Next boss")
	ok("to the boss", Waves.boss_next(play.s) and Waves.big_in(play.s) == 0.0)
	Tester.jump(play.s, 20.0)
	var plant := Board.mk_tower(play.s, Fx.inst(play.s, "Oak Seed"), 1.0)
	plant.sowAt = Flow.now(play.s) + 2.0
	Pads.add(play.s, 0.0, "plain")
	play.s.slots[0] = plant
	await push("−10")
	ok("ten down, and a Seed still needs as long", play.s.danger == 10.0 and absf(plant.sowAt - Flow.now(play.s) - 2.0) < 0.1)
	for i in 12: await push("−10")
	ok("never below 1", play.s.danger == 1.0)
	Board.clear_fort(play.s, 0.0)

	# level and reincarnations, in the siege being fought
	var s: Dictionary = play.s
	for step in [["+10", 1], ["−10", 1], ["−1", 1], ["+1", 2]]: await push(step[0], step[1])
	ok("up and down to the same level", d.level == 12.0 and s.level == 12.0)
	var clean: Dictionary = play.new_siege()
	ok("the same damage and health as a new siege %s %s" % [s.mult, clean.mult],
		is_equal_approx(s.mult, clean.mult) and s.fort.max == clean.fort.max)
	await push("+10", 1)
	await push("+1", 3)  # after those of Danger, cards and levels
	clean = play.new_siege()
	ok("a higher level works at once",
		d.level == 22.0 and is_equal_approx(s.mult, clean.mult) and s.fort.max == clean.fort.max
		and absf(s.hero.max / clean.hero.max - 1.0) < 0.01)
	ok("a reincarnation too", d.meta.rebirths == 1.0 and s.xpMult == 1.5)
	await push("−1", 2)
	for i in 9: await push("+10", 1)
	ok("never past the highest level", d.level == Meta.level_cap(d.meta))

	# purse and what is open
	await push("+10k")
	await push("+1k")
	ok("Sparks and Shards", d.embers >= 10777.0 and d.meta.shards >= 1000.0)
	await push("Realms")
	await push("Cards")
	await push("Heroes")
	await push("Menus")
	ok("four realms, all cards, all heroes",
		d.meta.realms == 4.0 and Meta.pool(d.meta).all(func(c): return c.get("token") or d.meta.owned.get(c.name) == 3.0)
		and Meta.for_sale().all(func(h): return Meta.has_hero(d.meta, h.id)))
	ok("every menu is open", Castle.TABS.all(func(x): return Castle.tab_open(d, x[0])) and Unlocks.UNLOCKS.all(func(u): return Unlocks.is_open(d, u.id)))
	Meta.start_research(d.meta, "Masonry", J.now(), func(_p): return true)
	await push("Research")
	ok("research is finished", d.meta.job == null and Meta.lv(d.meta, "Masonry") == 1.0)
	Missions.refresh(d, s)
	await push("Missions")
	ok("all six missions are done", Missions.waiting(d).size() == 6)
	s.sp.picks.clear()
	await push("Spoil")
	await push("Relic")
	ok("a spoil and a relic", s.sp.picks.size() == 2 and s.sp.picks[1].offers.all(func(o): return o.t == "heir"))
	s.sp.picks.clear()
	await push("Empty")
	ok("an empty purse", d.embers < 100.0 and d.meta.shards == 0.0 and Meta.free_packs(d.meta) == 0.0)

	var now: float = s.danger
	Tester.jump(s, now + 21.0)
	ok("a jump", s.danger == now + 21.0)
	Tester.jump(s, now)

	# it can't fall
	await push("The castle can't fall")
	t.sheet.close()
	play.sheet.close()
	Tester.power(d, s, 0.0, 0.0)
	Tester.jump(s, 95.0)
	fight(150.0)
	ok("Danger 95 breaks every wall and the castle stands %s" % [[s.fort.hp, s.fort.max, s.danger, s.over]],
		not s.over and s.fort.hp >= 1.0 and s.fort.hp < s.fort.max)
	Tester.safe = false
	s.cantFall = false

	# every realm, every boss
	for r in Cards.REALMS.size():
		play.tester.realm(float(r))
		await wait()
		s = play.s
		s.cantFall = true
		ok("a castle in realm %d" % (r + 1), s.realm == float(r) and s.danger == 0.0 and play.ended.is_empty())
		var beaten := true
		for w in range(10, 101, 10):
			Tester.boss(s, float(w))
			s.still = false
			fight(2.0)
			Tester.win(s)
			fight(0.5)
			if not s.bossKills.has(Lane.boss_at(s.realm, float(w)).name) or not Lane.field_clear(s): beaten = false
			s.sp.picks.clear()
		ok("each boss of realm %d comes and is beaten" % (r + 1), beaten)
	s.cantFall = false
	play.sheet.close()
	t.open()
	await push("Fall")
	await seconds(1.6)
	ok("the castle falls and pays", not play.ended.is_empty() and play.sheet.visible)
	await tap(play.tester.pill)
	ok("the menu opens after a fall, without the battle's buttons", t.sheet.visible)
	play.tester.realm(1.0)
	await wait()
	ok("and starts another castle", play.ended.is_empty() and play.s.realm == 1.0)

	await longer_roads()

	# the settings can't erase a castle while testing
	play.castle.open("home")
	play.castle.pages.home.settings(play.castle)
	await wait()
	ok("no Erase everything while testing", play.castle.pop.find_children("*", "Button", true, false).all(func(b): return b.text != "Erase everything"))
	await tap(play.tester.pill)
	ok("the menu opens over the castle's pages", t.sheet.visible)
	t.sheet.close()

	# a restart goes on testing, and the real castle was never written
	await restart()
	t = play.tester
	ok("a restart goes on with the test", Tester.on and d.meta.realms == 4.0 and play.s.realm == 1.0)
	ok("the real castle was not written", real() == was)
	ok("iCloud has the real castle, not the test", J.parse(J.parse(J.load_text(Cloud.OUT)).castle).embers == 777.0)
	t.open()
	await push("Your castle")
	ok("back in the real castle",
		not Tester.on and d.embers == 777.0 and d.level == 12.0 and d.meta.realms == 1.0 and play.s.wave == 1.0
		and not play.s.get("cantFall"))
	ok("iCloud is on again", Cloud.on)
	t.open()
	await push("Go on testing")
	ok("the test castle was kept", Tester.on and d.meta.realms == 4.0)
	t.open()
	await push("Start over")
	await push("New castle")
	ok("a new test castle", Tester.on and d.sieges == 0.0 and d.level == 0.0 and not Dynasty.learned(d, "deck"))

	# a build without the feature: a test that was running is left, and there is no way in
	Tester.allowed = false
	await restart()
	t = play.tester
	ok("a store build plays the real castle", not Tester.on and d.embers == 777.0 and Cloud.on)
	await tap(play.tester.pill)
	t.open()
	t.begin("new")
	ok("and has no menu", not t.visible and not t.sheet.visible and not Tester.on)


## Each longer road opens in each realm, and its map comes closer while a card for a pad is held over it.
func longer_roads() -> void:
	var t: Tester = play.tester
	for r in Cards.REALMS.size():
		t.realm(float(r))
		for kind in [["Straight", "straight"], ["Winding", "winding"], ["Two roads", "two"]]:
			t.open()
			await push(kind[0])
			ok("realm %d: %s" % [r + 1, kind[1]], play.s.realm == float(r) and play.s.road == kind[1] and not t.sheet.visible)
	var s: Dictionary = play.s
	var f: Field = play.field
	s.sp.picks.clear()
	s.hand[0] = Fx.inst(s, "Archer Loft")
	s.hand[1] = Fx.inst(s, "Tidal Volley")
	s.mana = 9.0
	var pad := int(Pads.add(s, RealmMap.closest(s.realm, { "x": 0.5, "y": 50.0 }, false, s.padIds), "plain"))
	Flow.begin(s)
	s.askOmen = false
	for i in 3:  # what the new realm has to say comes once the crier is done: it is closed before the card is taken
		while play.crier.busy(): await wait()
		await seconds(0.3)
		play.sheet.close()
	play.refresh()
	await wait(20)
	var far := f.k
	for i in [1, 0]:
		var from := middle(play.hand.face(s.hand[i].uid))
		finger(from, true)
		await process_frame
		var to := f.pad_px(pad)
		for step in 8:
			glide(from.lerp(to, step / 8.0), from.lerp(to, (step + 1) / 8.0))
			await process_frame
		await seconds(0.5)
		if i == 1:
			ok("a spell sees the whole map", f.k == far)
			play.drag.cancel()
			finger(from, false)
			await wait()
			continue
		ok("a building card brings the map closer", f.k > far * 1.4)
		glide(to, f.pad_px(pad))
		await wait()
		finger(f.pad_px(pad), false)
		await seconds(0.5)
		ok("the card is built where it was let go", s.slots[pad] != null and s.slots[pad].card.name == "Archer Loft")
		ok("and the map goes back", f.k == far)
	Tester.road = ""
	t.realm(1.0)
	await wait()
