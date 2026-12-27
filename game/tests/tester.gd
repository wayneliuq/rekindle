extends SceneTree
## The tester menu: presses its buttons, and checks that the real castle and iCloud stay as they were and that nothing of the menu
## is there in a build without the feature. It replaces the save, so give it an empty data folder, like taps.gd.

const REAL := ["rekindle-v1", "rekindle-siege-v1"]

var play: Control
var bad := 0


func _initialize() -> void:
	Cloud.HERE = true
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait(n := 6) -> void:
	for i in n: await process_frame


func at(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func touch(p: Vector2) -> void:
	at(p, true)
	await process_frame
	at(p, false)
	await wait()


func pill() -> Vector2:
	return play.tester.pill.get_global_rect().get_center()


## Presses the button with these words on the menu: the first, or the nth.
func press(words: String, n := 0) -> void:
	var all: Array = play.tester.sheet.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion() and (b.text == words or b.find_children("*", "Label", true, false).any(func(l): return l.text == words)))
	if all.size() <= n: return ok("there is a button " + words, false)
	all[n].pressed.emit()
	await wait()


## Time in a battle, without panels in the way.
func fight(seconds: float) -> void:
	for i in int(seconds / Num.N.tick):
		Siege.step(play.s, Num.N.tick)
		if play.s.over: return


func restart() -> void:
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	change_scene_to_file("res://play/play.tscn")
	await wait()
	play = current_scene


func real() -> Array:
	return REAL.map(func(k): return J.load_text(k))


func _run() -> void:
	await wait()
	play = current_scene
	Prefs.v.calm = true
	var t: Tester = play.tester
	# the first moments of the tutorial cover the screen, and the button still works
	await create_timer(1.0).timeout
	await touch(pill())
	ok("the button opens the menu, over the tutorial", t.sheet.visible and not play.guide.visible)
	ok("opening starts no test", not Tester.on)
	t.sheet.close()
	play.skip_lessons()
	play.d.embers = 777.0
	play.d.level = 12.0
	play.d.sieges = 5.0
	play.start_siege(false, "", false)
	play.s.aheadTo = 1.0
	Siege.call_wave(play.s)
	play.save()
	play._to_cloud(true)
	var was := real()
	var up = J.load_text(Cloud.OUT)
	ok("a castle, a siege and a copy in iCloud to look after", was[0] != null and was[1] != null and up != null)

	t.open()
	await press("Copy my castle")
	ok("the test begins on a copy", Tester.on and play.d.embers == 777.0 and play.d.level == 12.0 and play.s.wave == 1.0)
	ok("iCloud is off", not Cloud.on)
	was[0] = J.load_text(REAL[0])  # saved once more as the test began
	was[1] = J.load_text(REAL[1])
	var d: Dictionary = play.d
	t.open()
	await wait()

	# waves
	await press("+10")
	ok("ten waves up", play.s.wave == 11.0 and play.s.enemies.is_empty())
	await press("−1")
	ok("one down", play.s.wave == 10.0)
	await press("Boss 20")
	ok("to the boss", play.s.wave == 19.0 and play._call_view().kind == "boss")
	var trap := Siege.mk_fort(play.s, Siege.inst(play.s, "Tripwire"), false)
	trap.armAt = play.s.wave + 2.0
	play.s.back[0] = trap
	await press("−10")
	ok("ten down, and a Trap still needs as long", play.s.wave == 9.0 and trap.armAt == 11.0)
	for i in 12: await press("−10")
	ok("never below the first wave", play.s.wave == 0.0)
	Siege.clear_fort(play.s, 0.0)

	# level and reincarnations, in the siege being fought
	var s: Dictionary = play.s
	for step in [["+10", 1], ["−10", 1], ["−1", 1], ["+1", 2]]: await press(step[0], step[1])
	ok("up and down to the same level", d.level == 12.0 and s.level == 12.0)
	var clean: Dictionary = play.new_siege()
	ok("the same damage and health as a new siege %s %s" % [s.mult, clean.mult], is_equal_approx(s.mult, clean.mult) and absf(s.fort.max / clean.fort.max - 1.0) < 0.01)
	await press("+10", 1)
	await press("+1", 3)  # after those of waves, cards and levels
	clean = play.new_siege()
	ok("a higher level works at once", d.level == 22.0 and is_equal_approx(s.mult, clean.mult) and absf(s.fort.max / clean.fort.max - 1.0) < 0.01 and absf(s.hero.max / clean.hero.max - 1.0) < 0.01)
	ok("a reincarnation too", d.meta.rebirths == 1.0 and s.xpMult == 1.5)
	await press("−1", 2)
	for i in 9: await press("+10", 1)
	ok("never past the highest level", d.level == Meta.level_cap(d.meta))

	# purse and what is open
	await press("+10k")
	await press("+1k")
	ok("Sparks and Shards", d.embers >= 10777.0 and d.meta.shards >= 1000.0)
	await press("Realms")
	await press("Cards")
	await press("Heroes")
	await press("Menus")
	ok("four realms, all cards, all heroes", d.meta.realms == 4.0 and Meta.pool(d.meta).all(func(c): return c.get("token") or d.meta.owned.get(c.name) == 3.0) and Meta.for_sale().all(func(h): return Meta.has_hero(d.meta, h.id)))
	ok("every menu is open", Castle.TABS.all(func(x): return Castle.tab_open(d, x[0])) and Unlocks.UNLOCKS.all(func(u): return Unlocks.is_open(d, u.id)))
	Meta.start_research(d.meta, "Masonry", J.now(), func(_p): return true)
	await press("Research")
	ok("research is finished", d.meta.job == null and Meta.lv(d.meta, "Masonry") == 1.0)
	Missions.refresh(d, s)
	await press("Missions")
	ok("all six missions are done", Missions.waiting(d).size() == 6)
	s.sp.picks.clear()
	await press("Spoil")
	await press("Relic")
	ok("a spoil and a relic", s.sp.picks.size() == 2 and s.sp.picks[1].offers.all(func(o): return o.t == "heir"))
	s.sp.picks.clear()
	await press("Empty")
	ok("an empty purse", d.embers < 100.0 and d.meta.shards == 0.0 and Meta.free_packs(d.meta) == 0.0)

	# it can't fall
	await press("The castle can't fall")
	t.sheet.close()
	play.sheet.close()
	Tester.power(d, s, 0.0, 0.0)
	Tester.jump(s, 95.0)
	while Siege.over_hand(s) > 0.0: Siege.salvage(s, 0)
	Siege.call_wave(s)
	fight(90.0)
	ok("wave 95 breaks every wall and the castle stands %s" % [[s.fort.hp, s.fort.max, s.wave, s.over]], not s.over and s.fort.hp >= 1.0 and s.fort.hp < s.fort.max)
	Tester.safe = false
	s.cantFall = false

	# every realm, every boss
	for r in Cards.REALMS.size():
		play.tester.realm(float(r))
		await wait()
		s = play.s
		s.cantFall = true
		ok("a castle in realm %d" % (r + 1), s.realm == float(r) and s.wave == 0.0 and play.ended.is_empty())
		var beaten := true
		for w in range(10, 101, 10):
			Tester.jump(s, float(w))
			while Siege.over_hand(s) > 0.0: Siege.salvage(s, 0)
			if not Siege.call_wave(s): beaten = false
			fight(2.0)
			Tester.win(s)
			fight(0.5)
			if not s.bossKills.has(Siege.boss_at(s.realm, float(w)).name) or not Siege.field_clear(s): beaten = false
			s.sp.picks.clear()
		ok("each boss of realm %d comes and is beaten" % (r + 1), beaten)
	s.cantFall = false
	play.sheet.close()
	t.open()
	await press("Fall")
	await create_timer(1.6).timeout
	ok("the castle falls and pays", not play.ended.is_empty() and play.sheet.visible)
	await touch(pill())
	ok("the menu opens after a fall, without the battle's buttons", t.sheet.visible)
	play.tester.realm(1.0)
	await wait()
	ok("and starts another castle", play.ended.is_empty() and play.s.realm == 1.0)

	# the settings can't erase a castle while testing
	play.castle.open("home")
	play.castle.pages.home.settings(play.castle)
	await wait()
	ok("no Erase everything while testing", play.castle.pop.find_children("*", "Button", true, false).all(func(b): return b.text != "Erase everything"))
	await touch(pill())
	ok("the menu opens over the castle's pages", t.sheet.visible)
	t.sheet.close()

	# a restart goes on testing, and the real castle was never written
	await restart()
	t = play.tester
	ok("a restart goes on with the test", Tester.on and play.d.meta.realms == 4.0 and play.s.realm == 1.0)
	ok("the real castle was not written", real() == was)
	ok("nothing went to iCloud", J.load_text(Cloud.OUT) == up or J.parse(J.load_text(Cloud.OUT)).castle == J.parse(up).castle or J.parse(J.parse(J.load_text(Cloud.OUT)).castle).embers == 777.0)
	t.open()
	await press("Your castle")
	ok("back in the real castle", not Tester.on and play.d.embers == 777.0 and play.d.level == 12.0 and play.d.meta.realms == 1.0 and play.s.wave == 1.0 and not play.s.get("cantFall"))
	ok("iCloud is on again", Cloud.on)
	t.open()
	await press("Go on testing")
	ok("the test castle was kept", Tester.on and play.d.meta.realms == 4.0)
	t.open()
	await press("Start over")
	await press("New castle")
	ok("a new test castle", Tester.on and play.d.sieges == 0.0 and play.d.level == 0.0 and not Dynasty.learned(play.d, "deck"))

	# a build without the feature: a test that was running is left, and there is no way in
	Tester.allowed = false
	await restart()
	t = play.tester
	ok("a store build plays the real castle", not Tester.on and play.d.embers == 777.0 and Cloud.on)
	await touch(pill())
	t.open()
	t.begin("new")
	ok("and has no menu", not t.visible and not t.sheet.visible and not Tester.on)
	print("tester: %d WRONG" % bad)
	quit(1 if bad else 0)
