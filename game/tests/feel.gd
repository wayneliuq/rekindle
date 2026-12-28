extends "res://tests/kit_app.gd"
## The game forgives a finger that is a blink late or a little off, and says why a card comes back.


func hold(names: Array, mana := 10.0) -> Dictionary:
	play.start_siege(false, "", false)
	play.sheet.close()
	var s: Dictionary = play.s
	s.sp.picks.clear()
	s.mana = mana
	s.hand = names.map(func(n): return Fx.inst(s, n))
	play.paused = true
	play.refresh()
	await wait(20)
	return s


func lift(uid: float, to: Vector2) -> void:
	var from := middle(play.hand.face(uid))
	finger(from, true)
	await process_frame
	for i in 6:
		glide(from.lerp(to, i / 6.0), from.lerp(to, (i + 1) / 6.0))
		await process_frame


## The first pad on which nothing stands.
func empty_pad(s: Dictionary) -> int: return s.slots.find(null)


func go() -> void:
	await start()
	play.skip_lessons()
	play.sheet.close()
	var s := await hold(["Water Cannon"])
	var uid: float = s.hand[0].uid
	var pad := empty_pad(s)
	var at: Vector2 = play.field.pad_px(pad)
	await lift(uid, at)
	ok("a held card shows its pad", play.field.aim.pad == pad)
	var off := at
	while play.field.target(off, "Water Cannon", play.field.aim).pad == pad: off.x += 4.0
	glide(at, off)
	finger(off, false)
	await wait(2)
	ok("slipping off the pad in the last blink still builds there", s.slots[pad] != null)
	ok("the new building falls onto its pad", play.field.pads.fresh.has(pad))
	await wait(16)
	ok("and comes to rest while the battle holds", play.field.pads.fresh.is_empty())

	s = await hold(["Water Cannon"])
	uid = s.hand[0].uid
	pad = empty_pad(s)
	at = play.field.pad_px(pad)
	await lift(uid, at)
	glide(at, off)
	await wait(8)
	finger(off, false)
	await process_frame
	ok("after that it is a miss", s.slots[pad] == null and s.hand.size() == 1)
	ok("the player reads where the card goes", says("Drop on a pad"))
	var face: CardFace = play.hand.face(uid)
	ok("the card flies back from the finger", face.visible and face.modulate.a > 0.5 and middle(face).y < play.hud.dock_y() + 200.0)
	await wait(20)
	ok("into the hand", middle(face).y > play.hud.dock_y())

	s = await hold(["Water Cannon"], 0.0)
	pad = empty_pad(s)
	await lift(s.hand[0].uid, play.field.pad_px(pad))
	finger(play.field.pad_px(pad), false)
	await wait(2)
	ok("without mana the card comes back and says so", s.hand.size() == 1 and says("Not enough mana"))

	s = await hold(["Water Cannon"])
	s.sp.picks.clear()
	play.sheet.page()
	play.sheet.wait_for_eyes()
	finger(Vector2(20, 1200), true)
	finger(Vector2(20, 1200), false)
	await process_frame
	ok("a tap meant for the battle doesn't close a page that just opened", play.sheet.visible)
	await wait(6)
	await tap(Vector2(20, 1200))
	ok("a later one does", not play.sheet.visible)

	s = await hold([])
	play.paused = false
	s.wave = 9.0
	Waves.call_wave(s)
	s.hand.clear()
	await wait(2)
	await tap(play.hud.zone("call").get_center(), 1)
	ok("a tap on Boss! does nothing while the boss lives", s.wave == 10.0)
	s.queue.clear()
	s.enemies.clear()
	await wait(3)
	ok("but counts if the boss falls right after", s.wave == 11.0)
	await answers()
	await landings()


## The wall, the boss and every button answer, and nobody waits for any of that.
func answers() -> void:
	var s := await hold(["Water Cannon"])
	play.paused = false
	await wait(10)
	var hud: Hud = play.hud
	s.fort.hp = s.fort.max * 0.5
	await wait(2)
	ok("a hit on the wall breaks stones off", play.field.drops._p.size() > 0)
	ok("the lost health stays pale for a moment", hud._pale > 0.9)
	await wait(60)
	ok("and then drains", is_equal_approx(hud._pale, 0.5))
	play.field.boss_falls(Vector2(130, 100))
	ok("Sparks fly from a fallen boss", hud._motes.size() == 14)
	await wait(24)
	ok("and arrive", hud._motes.is_empty())
	s.mana = 0.0
	await wait(20)
	s.mana = 5.0
	await wait(2)
	ok("mana comes gem by gem", hud._gems[0] > 0.0 and hud._gems[4] == 0.0)
	await wait(20)
	ok("until all are there", hud._gems[4] == 1.0)

	var page: VBoxContainer = play.sheet.page()
	var b := Look.button("Go", play.sheet.close)
	page.add_child(b)
	await wait(12)
	finger(middle(b), true)
	await wait(3)
	ok("a button gives under the finger", b.scale.x < 0.98)
	finger(middle(b), false)
	await process_frame
	ok("a page that closes is out of the way at once", not play.covered() and play.has_node("Leaving"))
	await wait(8)
	ok("and leaves nothing behind", not play.has_node("Leaving"))

	play.castle.open()
	await wait(10)
	var gates := Castle.TABS.filter(func(x): return Castle.tab_open(d, x[0]))
	if gates.size() > 1:
		play.castle.go(gates[1][0])
		await wait(12)
		ok("a new tab ends up in its place", play.castle._scroll.modulate.a == 1.0 and is_zero_approx(play.castle._scroll.position.x))
	play.castle.close()
	Siege.fall(s)
	await wait(4)
	ok("the gate burns as the castle falls", play.field.wall._fell > 0.0 and play.field.drops._p.size() > 40)


## Every epic card has a landing of its own. Its blow shows when it hits, also while the battle holds, and nothing stands still for it.
func landings() -> void:
	var epics := Cards.CARD.keys().filter(func(n): return Epic.is_epic(n) and Evo.base(n) == n)
	ok("each epic card has its landing", epics.size() == FieldEpics.LANDINGS.size() and FieldEpics.LANDINGS.has_all(epics))
	for name in epics:
		var s := await hold([name])
		play.paused = false
		standing(s, 50.0, 3)
		await wait(3)
		var uid: float = s.hand[0].uid
		await _lands(s, name, uid)


func _lands(s: Dictionary, name: String, uid: float) -> void:
	var epics: FieldEpics = play.field.epics
	var pad := -1.0
	if Cards.CARD[name].type == "Equip":
		put(s, "Water Cannon")
		s.hand = [Fx.inst(s, name)]
		uid = s.hand[0].uid
		pad = float(range(s.slots.size()).find_custom(func(i): return s.slots[i] != null))
	elif Fx.target_kind(name) != "none": pad = float(free_site(s, name))
	s.mana = 10.0
	ok("%s can be played" % name, CardPlay.play(s, play._index(uid), pad))
	await wait(2)
	ok("  the map goes dark for it", epics.list.size() == 1 and epics.list[0].name == name and not play.covered())
	var was: float = s.t
	await wait(8)
	ok("  while the battle goes on", s.t > was)
	await wait(24)
	ok("  the blow has landed and all is as before", epics.list.is_empty() and epics.stage.get_child_count() == 0
		and not play.field.shots.list.any(func(x): return x.get("real")))
