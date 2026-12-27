extends SceneTree
## Checks the two powers with a sign beside the map: Fresh Orders (a skill) and Second Sight (a mutation).
## It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/powers.gd [-- <folder for pictures>]

var play: Control
var bad := 0


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait(n := 6) -> void:
	for i in n: await process_frame


func finger(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await process_frame
	await wait()


func button(words: String) -> Button:
	for b in play.find_children("*", "Button", true, false):
		if not b.is_visible_in_tree(): continue
		if b.text == words or b.find_children("*", "Label", true, false).any(func(l): return l.text == words): return b
	return null


func picture(name: String) -> void:
	if OS.get_cmdline_user_args().is_empty(): return
	await wait(40)
	RenderingServer.render_loop_enabled = true
	await wait(4)
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(name + ".png"))
	RenderingServer.render_loop_enabled = false


func _run() -> void:
	RenderingServer.render_loop_enabled = false  # only pictures need drawing; run them with --fixed-fps
	await wait()
	play = current_scene
	Dynasty.skip_lessons(play.d)
	play.start_siege(false, "", false)
	play.castle.close()
	await wait()
	var s: Dictionary = play.s
	ok("nobody sees the signs without the powers", not play.hud.zone("fresh").has_area() and not play.hud.zone("sight").has_area())

	play.d.level = 10.0
	play.d.meta.skills = { "Fresh Orders": 1.0 }
	play.d.meta.bloodlines = ["Second Sight"]
	play.start_siege(false, "", false)
	s = play.s
	await wait()
	await picture("powers")
	var three := Piles.peek(s, 3.0).map(func(c): return c.name)
	await finger(play.hud.zone("sight").get_center())
	var shown: Array = play.sheet.find_children("*", "Label", true, false).map(func(l): return l.text).filter(func(t): return Cards.CARD.has(t))
	ok("Second Sight shows the next 3 cards in the order they are drawn", play.sheet.visible and shown == three)
	await picture("powers-sight")
	play.sheet.close()
	await wait(30)

	var before: Array = s.hand.map(func(c): return c.uid)
	var all: int = s.hand.size() + s.deck.size()
	await finger(play.hud.zone("fresh").get_center())
	ok("Fresh Orders says what happens before anything does", button("Use") != null and s.hand.map(func(c): return c.uid) == before)
	await picture("powers-fresh")
	await finger(button("Use").get_global_rect().get_center())
	ok("then the hand is drawn anew, with as many cards", s.hand.size() == before.size() and s.hand.map(func(c): return c.uid) != before and s.hand.size() + s.deck.size() == all)
	ok("and that is saved", SiegeSave.read(J.load_text(Dynasty.SIEGE_KEY)).freshWave == s.wave)
	await wait(60)
	await finger(play.hud.zone("fresh").get_center())
	ok("not twice in one wave", play.tip.visible and button("Use") == null)
	await picture("powers-used")
	play.tip.close()
	Waves.call_wave(s)
	play.refresh()
	await wait()
	await finger(play.hud.zone("fresh").get_center())
	ok("but again in the next one", button("Use") != null)
	play.tip.close()
	print("%d WRONG" % bad)
	quit(bad)
