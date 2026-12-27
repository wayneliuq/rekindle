extends "res://tests/kit_app.gd"
## The two powers with a sign beside the map: Fresh Orders (a skill) and Second Sight (a mutation).
## tests/powers.gd -- <folder> also takes pictures; that needs a window.


func sign_at(what: String) -> Vector2: return play.hud.zone(what).get_center()


func uids() -> Array:
	return play.s.hand.map(func(c): return c.uid)


func picture(name: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await seconds(1.0)
	RenderingServer.render_loop_enabled = true
	await wait()
	await photo(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false


func go() -> void:
	RenderingServer.render_loop_enabled = false  # only what is photographed is drawn
	await start()
	Dynasty.skip_lessons(d)
	play.start_siege(false, "", false)
	play.castle.close()
	await wait()
	var s: Dictionary = play.s
	ok("nobody sees the signs without the powers", not play.hud.zone("fresh").has_area() and not play.hud.zone("sight").has_area())

	d.level = 10.0
	d.meta.skills = { "Fresh Orders": 1.0 }
	d.meta.bloodlines = ["Second Sight"]
	play.start_siege(false, "", false)
	s = play.s
	await wait()
	await picture("powers")
	var three := Piles.peek(s, 3.0).map(func(c): return c.name)
	await tap(sign_at("sight"))
	var shown: Array = play.sheet.find_children("*", "Label", true, false).map(func(l): return l.text).filter(func(t): return Cards.CARD.has(t))
	ok("Second Sight shows the next 3 cards in the order they are drawn", play.sheet.visible and shown == three)
	await picture("powers-sight")
	play.sheet.close()
	await seconds(0.5)

	var before := uids()
	var all: int = s.hand.size() + s.deck.size()
	await tap(sign_at("fresh"))
	ok("Fresh Orders says what happens before anything does", button("Use") != null and uids() == before)
	await picture("powers-fresh")
	await press("Use")
	ok("then the hand is drawn anew, with as many cards",
		s.hand.size() == before.size() and uids() != before and s.hand.size() + s.deck.size() == all)
	ok("and that is saved", SiegeSave.read(J.load_text(Dynasty.SIEGE_KEY)).freshWave == s.wave)
	await seconds(0.5)
	await tap(sign_at("fresh"))
	ok("not twice in one wave", play.tip.visible and button("Use") == null)
	await picture("powers-used")
	play.tip.close()
	Waves.call_wave(s)
	play.refresh()
	await wait()
	await tap(sign_at("fresh"))
	ok("but again in the next one", button("Use") != null)
	play.tip.close()
