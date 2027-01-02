extends "res://tests/kit_app.gd"
## The game forgives a finger that is a blink late or a little off, and says why a card comes back.


func hold(names: Array, mana := 10.0) -> Dictionary:
	play.start_siege(false, "", false)
	play.sheet.close()
	var s: Dictionary = play.s
	s.sp.picks.clear()
	open_pads(s)
	Flow.begin(s)
	s.still = true
	s.mana = mana
	s.hand = names.map(func(n): return Fx.inst(s, n))
	play.paused = true
	play.refresh()
	await wait(20)
	return s


## Takes a card and holds it over a pad until the map has come closer; gives where the finger is then.
func lift(uid: float, pad: int) -> Vector2:
	var from := middle(play.hand.face(uid))
	var to: Vector2 = play.field.pad_px(pad)
	finger(from, true)
	await process_frame
	for i in 6:
		glide(from.lerp(to, i / 6.0), from.lerp(to, (i + 1) / 6.0))
		await process_frame
	await wait(12)
	glide(to, play.field.pad_px(pad))
	await wait(2)
	return play.field.pad_px(pad)


## The first pad on which nothing stands.
func empty_pad(s: Dictionary) -> int: return s.slots.find(null)


func go() -> void:
	await start()
	play.skip_lessons()
	play.sheet.close()
	var s := await hold(["Water Cannon"])
	var uid: float = s.hand[0].uid
	var pad := empty_pad(s)
	var at := await lift(uid, pad)
	ok("a held card shows its pad", play.field.aim.pad == pad)
	var off := at
	while play.field.target(off, { "name": "Water Cannon" }, play.field.aim).pad == pad: off.x += 4.0
	glide(at, off)
	finger(off, false)
	await wait(2)
	ok("slipping off the pad in the last blink still builds there", s.slots[pad] != null)
	ok("the new building falls onto its pad", play.field.pads.fresh.has(pad))
	ghosts()
	await wait(16)
	ok("and comes to rest while the battle holds", play.field.pads.fresh.is_empty())

	s = await hold(["Water Cannon"])
	uid = s.hand[0].uid
	pad = empty_pad(s)
	at = await lift(uid, pad)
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
	await lift(s.hand[0].uid, pad)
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

	await answers()
	await landings()
	await counts()


## The wall, the boss and every button answer, and nobody waits for any of that.
func answers() -> void:
	var s := await hold(["Water Cannon"])
	play.paused = false
	await wait(10)
	var hud: Hud = play.hud
	s.fort.hp = s.fort.max * 0.5
	await wait(2)
	ok("a hit on the wall breaks stones off", play.field.drops.any())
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
	ok("the gate burns as the castle falls", play.field.wall._fell > 0.0 and play.field.drops._shown > 40)


## What the dock counts down: a card that waits, and the next mana.
func counts() -> void:
	var s := await hold(["Kindling", "Kindling", "Water Cannon"], 3.0)
	CardPlay.play(s, 0)
	play.refresh()
	var face: CardFace = play.hand.face(s.hand[0].uid)
	ok("a second Kindling is faded and counts down", face.faded() and face.data.rest > 0.0)
	ok("another card isn't", not play.hand.face(s.hand[1].uid).faded())
	Flow.round_(s)
	play.refresh()
	ok("until it can be played again", not face.faded())
	s.omen = "payday"
	for most in [6.0, 10.0, 12.0, 20.0]:
		for have in [0.0, most - 1.0, most]:
			s.manaMax = most
			s.mana = have
			s.om.saved = 12.0
			play.refresh()
			await wait(3)
			var room: Rect2 = play.hud.zone("mana")
			ok("%s/%s mana and the next stand beside the deck" % [J.s(have), J.s(most)], room.end.x > 200.0 and room.end.x <= play.hud.zone("deck").position.x)


## Every epic card has a moment and a landing of its own. The battle goes slowly for as long as the moment lasts, and the blow
## shows when it hits, also while the battle holds.
func landings() -> void:
	var epics := Cards.CARD.keys().filter(func(n): return Epic.is_epic(n) and Evo.base(n) == n)
	ok("each epic card has its landing", epics.size() == FieldEpics.LANDINGS.size() and FieldEpics.LANDINGS.has_all(epics))
	for name in epics:
		var its: Dictionary = FieldEpics.LANDINGS[name]
		ok("%s has a sky, a line of words and a shape" % name, Summon.SKIES.has(its.sky) and its.say.split(" ").size() in range(3, 8)
			and ResourceLoader.exists("res://art/summon/%s.webp" % Art.slug(name)))
		var s := await hold([name])
		play.paused = false
		standing(s, 50.0, 3)
		await wait(3)
		var uid: float = s.hand[0].uid
		await _lands(s, name, uid)
	await _again()
	await warnings()
	await close_calls()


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
	ok("  its band opens over the battle", play.summon.slows() and epics.list.size() == 1 and epics.list[0].name == name and not play.covered())
	var was: float = s.t
	await wait(20)
	if pad >= 0.0: ok("  and leaves the card's own place in view", absf(_pad_y(pad) - play.summon._middle) > Summon.HALF + 0.09)
	ok("  the battle hardly moves meanwhile", s.t - was < 0.2)
	await wait(14)
	was = s.t
	await wait(6)
	ok("  then it goes on", play.summon.t < 0.0 and s.t - was > 0.15)
	await wait(18)
	ok("  the blow has landed and all is as before", epics.list.is_empty() and not play.field.shots.list.any(func(x): return x.get("real")))


## How high a pad is, in screen widths from the middle of the screen.
func _pad_y(pad: float) -> float:
	return (play.field.px(play.field.pad_art(int(pad))).y - play.size.y * 0.5) / play.size.x


## Every boss is announced with its face and its powers, one at a time. One that was ever beaten has a fast band. An epic card goes first.
func warnings() -> void:
	for realm in Lane.BOSSES: for b in realm.values():
		var its = Words.boss(b.name)
		ok("%s has a face and powers in a few words" % b.name, its != null and its.signs.size() in range(1, 4)
			and its.signs.all(func(x): return x.length() <= 20) and ResourceLoader.exists("res://art/summon/boss-%s.webp" % Art.slug(b.name)))
	var s := await hold(["Inferno"])
	play.paused = false
	d.led.life.erase("b:Drownmother")
	var its: BossBand = play.warning
	for realm in Lane.BOSSES: for b in realm.values():
		its._begins(b.name, 30.0, false)
		ok("  there is time to read every power of %s" % b.name, _readable(its))
	its.start()
	s.fx.append({ "e": "boss_soon", "name": "Drownmother", "left": 30.0 })
	await wait(3)
	ok("a boss is announced over the battle", its.slows() and its._when == "is coming in 30 seconds" and not play.covered())
	ok("  the enemies slow down, they don't stop at once", its.pace(1.0) < 1.0 and its.pace(1.0) > 0.5)
	await wait(15)
	var was: float = s.t
	await wait(20)
	ok("  they hardly move while the words are read", its.slows() and s.t - was > 0.05 and s.t - was < 0.2)
	ok("  at every speed", is_equal_approx(its.pace(4.0), its.pace(1.0)))
	for i in 160: if its.t >= 0.0: await wait(1)  # as long as its words need
	was = s.t
	await wait(10)
	ok("  then all goes on", its.t < 0.0 and s.t - was > 0.4)
	s.fx.append({ "e": "boss_soon", "name": "Drownmother", "left": 30.0 })
	await wait(6)
	ok("a boss that was never beaten has the whole band again", its.slows() and not its.fast)
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	await wait(16)
	its._input(tap)
	ok("  and a tap ends it", not its.slows())
	await wait(12)
	d.led.life["b:Drownmother"] = 1.0
	s.fx.append({ "e": "boss_soon", "name": "Drownmother", "left": 30.0 })
	await wait(6)
	ok("one that was ever beaten has a fast band, and the battle goes on", its.t >= 0.0 and its.fast and its.pace(1.0) == 1.0)
	await wait(32)
	ok("  which is over soon", its.t < 0.0)
	d.led.life.erase("b:Drownmother")
	await wait(12)
	s.mana = 99.0
	CardPlay.play(s, 0, -1.0)
	s.fx.append({ "e": "boss_soon", "name": "Skerrow", "left": 30.0 })
	await wait(8)
	ok("an epic card goes first", play.summon.slows() and its.t < 0.0)
	await wait(42)
	ok("  and then the boss", play.summon.t < 0.0 and its.told("Skerrow"))
	await wait(110)
	Prefs.v.calm = true
	s.fx.append({ "e": "boss_soon", "name": "Hullgrim", "left": 30.0 })
	await wait(90)
	Prefs.v.calm = false
	ok("with less motion too", its.told("Hullgrim"))


## Does each power have the screen for as long as its words need, and stay a while at the end?
func _readable(its: BossBand) -> bool:
	var last := 0.0
	for x in its._signs:
		if x.at < last or x.until - x.at < BossBand.reads(x.say) - 0.01: return false
		last = x.until
	return its._life - its._at.closes - last >= BossBand.REST - 0.01


## A second one is quick, one that only gains a level has no moment, and a tap ends a long one early.
func _again() -> void:
	var s := await hold(["Sun Altar", "Sun Altar", "Sun Altar", "Inferno"])
	play.paused = false
	standing(s, 50.0, 3)
	var pad := float(free_site(s, "Sun Altar"))
	s.mana = 99.0
	CardPlay.play(s, 0, pad)
	await wait(12)
	ok("the first one is long", play.summon.slows())
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	play.summon._input(tap)
	await wait(1)
	ok("a tap ends it, and what waits for it comes sooner", not play.summon.slows() and play.field.epics.list[0].t >= FieldEpics.FROM - 0.01)
	await wait(40)
	s.mana = 99.0
	CardPlay.play(s, 0, pad)
	await wait(2)
	ok("a level has no moment", play.summon.t < 0.0 and play.field.epics.list.is_empty())
	s.mana = 99.0
	CardPlay.play(s, 0, float(free_site(s, "Sun Altar")))
	await wait(2)
	ok("a new building has a quick one", play.summon.t >= 0.0 and play.summon.quick and not play.summon.slows())
	await wait(16)
	ok("  which is over soon", play.summon.t < 0.0)
	Prefs.v.calm = true
	s.mana = 99.0
	CardPlay.play(s, 0, -1.0)
	await wait(10)
	ok("with less motion it has its words too", play.summon.slows() and play.summon._sky.modulate.a > 0.9)
	await wait(50)
	Prefs.v.calm = false


## An enemy about to walk through the gate slows the battle down, once, and not all the time.
func close_calls() -> void:
	var s := await hold([])
	s.enemies.clear()
	play.paused = false
	play.speed = 1.0
	var its: CloseCall = play.close
	its.start()
	var walks := func(y: float, more := {}) -> Dictionary:
		var e := Lane.mob(s, 1.0, s.t)
		e.merge(more, true)
		e.merge({ "id": 900.0 + y + s.enemies.size(), "y": y, "wasY": y, "v": Num.N.enemySpeed, "spawnAt": 0.0 }, true)
		s.enemies.append(e)
		return e
	var one: Dictionary = walks.call(60.0)
	its.tick(s, 0.1)
	ok("an enemy far from the gate slows nothing", not its.slows())
	one.y = Num.N.enemySpeed
	its.tick(s, 0.1)
	ok("one about to go through does", its.slows())
	its.tick(s, CloseCall.LASTS + 0.1)
	ok("  not for longer than its time", not its.slows())
	var two: Dictionary = walks.call(Num.N.enemySpeed)
	its.tick(s, 0.1)
	ok("the next one goes through at full speed", not its.slows())
	two.elite = true
	its.tick(s, 0.1)
	ok("but an elite always slows it", its.slows())
	s.enemies.clear()
	its.tick(s, 0.1)
	ok("  until it is beaten", not its.slows())
	its.tick(s, CloseCall.LASTS + CloseCall.REST)
	walks.call(Num.N.enemySpeed)
	its.tick(s, 0.1)
	ok("later an ordinary one does again", its.slows())
	s.enemies.clear()
	play.paused = true


## A card that Fades looks as if it were only half here, and no other card does, also when a face shows one card after the other.
func ghosts() -> void:
	var s: Dictionary = play.s
	var plain := Hand.shown(Fx.inst(s, "Monsoon"), s)
	var copy := Hand.shown(Fx.inst(s, "Monsoon").merged({ "fade": true }), s)
	var f := CardFace.new()
	var pale := func() -> bool: return f.material != null and f.material.shader.resource_path.ends_with("/ghost.gdshader") and f._foil is Ghost
	for it in [[plain, false], [copy, true], [plain, false]]:
		f.show_card(it[0])
		ok("Monsoon%s looks it" % (", which Fades," if it[1] else ""), it[0].ghost == it[1] and pale.call() == it[1])
	for n in Gifts.names():
		f.show_card(Hand.shown(Fx.inst(s, n), s))
		ok("%s Fades and looks it" % n, pale.call())
	f.burn(0.5)
	ok("it goes in mist, not in fire", pale.call())
	f.free()
