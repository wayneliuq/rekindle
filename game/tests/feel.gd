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
