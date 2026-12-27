extends SceneTree
## Plays the first castle the way the tutorial shows it, with a finger, and checks that each step comes, shows a move that works
## and leaves. It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/guide.gd [-- folder for pictures]

var play: Control
var guide: Guide
var bad := 0
var to := ""
var seen := []


func _initialize() -> void:
	if OS.get_cmdline_user_args(): to = OS.get_cmdline_user_args()[0]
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
	await frames(2)
	press(p, false)
	await frames(3)


func drag(from: Vector2, goal: Vector2) -> void:
	press(from, true)
	for i in 12:
		await process_frame
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(goal, (i + 1) / 12.0)
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
		if i == 8 and to and seen.size() < 2: await shot("dragging")
	await process_frame
	press(goal, false)
	await frames(3)


func frames(n: int) -> void:
	for i in n: await process_frame


func shot(name_: String) -> void:
	if not to: return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [to, name_])


## Lets time pass until this step shows.
func comes(step: String, most := 4000) -> bool:
	for i in most:
		play.d.tut.erase("clock")  # how long it may take is for pace.gd
		for x in play.s.slots: if x: x.hp = x["max"]  # a lost turret would only put its lessons off
		await process_frame
		if play.s.sp.picks and not guide.visible:  # a spoil won on the way
			play.s.sp.picks.clear()
			play.sheet.close()
		if guide.visible and (play.sheet.visible or play.tip.visible): ok("nothing is taught under a panel (%s)" % guide.step, false); return false
		if guide.visible and guide.step == step and guide._age > 0.9:
			ok("%s: %s" % [step, guide.view.words], guide.view.words.split(" ").size() <= 14)
			var bubble := Rect2(guide._bubble.position, guide._bubble.size)
			ok("  its words are on the screen", Rect2(Vector2.ZERO, play.size).encloses(bubble))
			ok("  its words hide nothing it shows", not guide.view.holes.any(func(h): return h[0].intersects(bubble)))
			seen.append(step)
			await shot("%02d-%s" % [seen.size(), step])
			return true
	ok(step + " comes", false)
	return false


func middle() -> Vector2: return guide.view.holes[0][0].get_center()


## Gives the player a card of a type and the mana for it.
func give(kind: String) -> void:
	var name_: String = J.find(Cards.STARTER_DECK + Cards.CARDS.map(func(c): return c.name), func(n): return Cards.FX.has(n) and Cards.CARD[n].type == kind and not Cards.FX[n].get("choose") and not Cards.FX[n].get("fuse"))
	play.s.hand = play.s.hand.slice(0, 4) + [Siege.new_card(play.s, name_)]
	play.s.mana = play.s.manaMax


func _run() -> void:
	await frames(4)
	play = current_scene
	guide = play.guide
	Prefs.v.sound = 0.0
	Prefs.v.music = 0.0
	var s: Dictionary = play.s
	if await comes("place"):
		var was: float = s.t
		await frames(20)
		ok("the battle waits", s.t == was)
		await drag(guide.view.from, guide.view.to)
		ok("a turret stands", s.plays == 1.0)
	if await comes("call"):
		await tap(middle())
		ok("the wave is called", s.wave == 1.0)
	if await comes("draw"):
		await tap(Vector2(600, 900))
		ok("a tap goes on", guide.step != "draw" and Dynasty.learned(play.d, "draw"))
	s.mana = s.manaMax
	if await comes("more"):
		await drag(guide.view.from, guide.view.to)
		ok("two turrets, and spells are in the deck", Dynasty.learned(play.d, "spells") and s.deck.any(func(c): return Cards.CARD[c.name].type == "Spell"))
	give("Spell")
	play._call()
	if await comes("cast"):
		await drag(guide.view.from, guide.view.to)
		ok("the spell is cast", s.spellsCast > 0.0 and not play.d.tut.get("try-cast"))
	s.wave = 4.0
	s.enemies.clear(); s.queue.clear()
	for k in [["Trap", "trap"], ["", "next"], ["Monument", "monument"]]:
		if k[0]: play.refresh(); give(k[0])
		if await comes(k[1]):
			if k[0]: await drag(guide.view.from, guide.view.to)
			else: await tap(Vector2(600, 900))
			ok("  done", guide.step != k[1] and not play.d.tut.get("try-" + k[1]))
	s.padPicks = 1.0
	if await comes("sites"):
		await tap(middle())
		ok("a pad opened", s.padPicks == 0.0 and Dynasty.learned(play.d, "sites"))
	give("Turret")
	while s.hand.size() < s.handMax + 1.0: s.hand.append(Siege.new_card(s, "Archer Loft"))
	if await comes("salvage"):
		await tap(middle())
		await comes("salvage")
		while Siege.over_hand(s) > 0.0 and play.discarding: await tap(Vector2(600, play.size.y - 200))
		ok("the hand fits again", Dynasty.learned(play.d, "salvage"))
	while Siege.over_hand(s) == 0.0: s.hand.append(Siege.new_card(s, "Archer Loft"))
	play.discarding = false
	play._call()
	ok("the battle waits for a discard", play.held())
	s.hand = s.hand.slice(0, 3)
	await frames(4)
	ok("and goes on when the hand fits by other means", not play.discarding)
	s.hand = s.hand.slice(0, 3)
	s.wave = 5.0
	play.d.tut.erase("equips")
	give("Equip")
	if await comes("equip"):
		await drag(guide.view.from, guide.view.to)
		ok("the turret has it", s.slots.any(func(x): return x != null and J.arr(x.get("equips"))))
	Dynasty.learn(play.d, "affinity")
	play.d.level = 30.0
	s.enemies.clear(); s.queue.clear()
	play.d.tut.erase("ranged")
	if await comes("menu"):
		ok("the battle goes on under a hint", not play.held())
		await tap(middle())
		ok("the menu is open", play.castle.visible)
		if await comes("menu"):
			await tap(middle())
			ok("the tab is open, and the hint is gone", play.castle.tab == "lab" and not guide.visible)
	play.castle.close()
	# spoils explain themselves on their own page
	s.sp.cfg = Spoils.spoil_cfg(play.d) if Spoils.spoil_cfg(play.d) else { "owned": play.d.meta.owned, "heirs": [], "flasks": false }
	Spoils.offer_spoils(s, "boss", 10.0, "Skerrow")
	play._show_bonus()
	await frames(10)
	var tags: Array = play.sheet.find_children("*", "Tag", true, false)
	ok("every spoil has a pill", tags.size() == s.sp.picks[0].offers.size())
	await shot("20-spoils")
	var many: int = s.sp.picks.size()
	await tap(tags[-1].get_global_rect().get_center())
	ok("a pill explains itself and picks nothing", play.tip.visible and s.sp.picks.size() == many)
	await shot("21-pill")
	for w in Words.SPOIL: ok("%s has a meaning" % w, Words.meaning(w) != "")
	play.tip.close()
	play.sheet.close()
	s.sp.picks.clear()
	# skipping, on a new save
	play.erase()
	await comes("place")
	await tap(guide._skip.get_global_rect().get_center())
	ok("skipping ends it all", not guide.visible and Dynasty.LESSONS.all(func(l): return Dynasty.learned(play.d, l)))
	await frames(200)
	ok("and nothing comes back", not guide.visible)
	# and shown again from the settings, in a castle where all of it was done before
	s = play.s
	s.wave = 3.0; s.spellsCast = 4.0
	play.replay_lessons()
	give("Turret")
	if await comes("place"):
		await drag(guide.view.from, guide.view.to)
		if await comes("call"):
			await tap(middle())
			ok("the next wave is called", s.wave > 3.0)
			give("Spell")
			ok("spells are shown again", await comes("cast"))
	print("guide: %d WRONG" % bad)
	quit(1 if bad else 0)
