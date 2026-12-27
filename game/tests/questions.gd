extends SceneTree
## What opens by itself: one question at a time, none lost, and what happens to time and touches meanwhile. It replaces the save,
## so give it an empty data folder, like taps.gd.

var play: Control
var bad := 0


func _initialize() -> void:
	Cloud.HERE = true
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait(n := 8) -> void:
	for i in n: await process_frame


func press(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func swipe(from: Vector2, to: Vector2) -> void:
	press(from, true)
	for i in 8:
		var e := InputEventMouseMotion.new()
		e.position = from.lerp(to, (i + 1) / 8.0)
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
		await process_frame
	press(to, false)
	await wait()


func shows(words: String, on: Sheet = play.sheet) -> bool:
	return on.visible and on.find_children("*", "Label", true, false).any(func(l): return l.text == words and not l.is_queued_for_deletion())


func button(words: String, on: Sheet = play.sheet) -> Button:
	for b in on.find_children("*", "Button", true, false): if b.text == words and not b.is_queued_for_deletion(): return b
	return null


## Leaves the game and comes back to it after some time.
func again(minutes := 0.0) -> void:
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if minutes:
		var d: Dictionary = J.parse(J.load_text(Dynasty.KEY))
		d.lastSeen -= minutes * 60000.0
		J.save_text(Dynasty.KEY, J.json(d))
	play.d = {}
	change_scene_to_file("res://play/play.tscn")
	await wait()
	play = current_scene


## A copy from another device, made from this device's own last one or from another.
func copy(id: String, from: String, level: float) -> void:
	var d: Dictionary = play.d.duplicate(true)
	d.level = level
	J.save_text(Cloud.IN, J.json({ "v": 1.0, "id": id, "from": from, "time": J.now(), "level": level, "sieges": d.sieges, "castle": J.json(d), "siege": null }))


func quiet() -> void:
	play.s.erase("askOmen")
	play.s.aheadTo = 1.0
	play.s.sp.picks.clear()
	for m in [play.sheet, play.tip]: m.close()
	play.crier._until = 0.0


func _run() -> void:
	await wait()
	play = current_scene
	Prefs.v.calm = true
	play.skip_lessons()
	play.d.sieges = 4.0
	play.d.level = 20.0
	play.d.bestCleared = 30.0
	Dynasty.learn(play.d, "deck")
	Cloud.touched = true
	await cloud()
	await away()
	await fingers()
	await order()
	await lessons()
	pictures()
	await reading()
	hanging()
	ok("a million is a million", Look.short(999950.0) == "1.0M" and Look.short(999.6) == "1.0k" and Look.short(999.4) == "999" and Look.short(12345.0) == "12k")
	print("questions: %d WRONG" % bad)
	quit(1 if bad else 0)


func cloud() -> void:
	quiet()
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	copy("x-1", Cloud._me.seen, 25.0)
	await again(60.0)
	if play.d.level != 25.0:  # the page of the absence came first
		var b := button("Collect")
		if b:
			press(b.get_global_rect().get_center(), true)
			press(b.get_global_rect().get_center(), false)
		await wait(40)
	ok("a castle that was only looked at follows the one played on elsewhere", play.d.level == 25.0 and not shows("Which castle do you keep?"))
	quiet()
	press(Vector2(600, 900), true)
	press(Vector2(600, 900), false)
	await wait()
	ok("a tap changes no castle", not Cloud.touched)
	play.save()
	ok("what the player does changes it", Cloud.touched)
	Cloud.boot()
	ok("also after a crash", Cloud.touched)
	copy("x-2", "something else", 26.0)
	await wait(40)
	ok("played on both: a question", shows("Which castle do you keep?"))
	play._show_card(play.s.hand[0].name, play.s.hand[0].uid)
	play.sheet.close()
	await wait(40)
	ok("the question comes back until it is answered", shows("Which castle do you keep?"))
	button("Keep this").pressed.emit()
	await wait(40)
	ok("answered, and never again", not play.sheet.visible and Cloud.look(play.d, 1.0) == "")


func away() -> void:
	quiet()
	play.castle.open()
	var had: float = play.d.embers
	play.d.lastSeen -= 4.0 * 60000.0
	await wait(30)
	var paid: float = play.d.embers - had
	ok("time in the menus pays at once (%.1f)" % paid, paid > 3.0)
	play.d.lastSeen -= 4.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok("and nothing is lost when the game is left there", play.d.embers - had > paid * 1.9)
	play.castle.close()
	play.d.lastSeen -= 60.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait()
	ok("a long absence has its page", shows("While you were away"))
	play.d.lastSeen -= 600.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait()
	ok("a second absence is on it too", shows("+" + Look.short(play.d.away.embers)))
	button("Collect").pressed.emit()
	await wait()
	ok("collected", play.d.away == null and not play.sheet.visible)


func fingers() -> void:
	quiet()
	await wait(30)
	var uid: float = play.hand.cards[0].uid
	var at: Vector2 = play.hand.rect(uid).get_center()
	press(at, true)
	await wait()
	play.d.away = { "xp": 10.0, "embers": 20.0, "mins": 60.0, "research": [] }
	await wait()
	press(at, false)
	await wait()
	ok("a finger lifted from a card under a page opens nothing", shows("While you were away"))
	play.d.away = null
	play.sheet.close()
	var uids: Array = play.hand.cards.map(func(c): return c.uid)
	play._show_card(play.s.hand[play._index(uids[0])].name, uids[0], uids)
	play.keyword("Soak")
	await wait()
	var front: int = play.sheet._fan.front()
	await swipe(Vector2(900, 1200), Vector2(200, 1200))
	await wait(20)
	ok("a swipe on a page in front moves no card behind it", play.tip.visible and play.sheet._fan.front() == front)
	play.tip.close()
	await swipe(Vector2(900, 1200), Vector2(200, 1200))
	await wait(20)
	ok("and without that page it does", play.sheet._fan.front() != front)
	play.sheet.close()
	var gone := InputEventMouseButton.new()
	gone.button_index = MOUSE_BUTTON_LEFT
	gone.position = at
	gone.canceled = true
	press(at, true)
	await wait()
	root.push_input(gone, true)
	await wait()
	ok("a touch that iOS takes back is no tap", not play.sheet.visible)


func order() -> void:
	quiet()
	var s: Dictionary = play.s
	Tester._open_spoils(play.d)
	s.sp.cfg = Spoils.spoil_cfg(play.d)
	var pad := range(s.slots.size()).filter(func(i): return s.slots[i] == null and s.back[i] == null)[0] as int
	s.hand = [1, 2, 3].map(func(_i): return Siege.inst(s, "Archer Loft"))
	for i in 3:
		if i == 2: Spoils.offer_spoils(s, "boss", 10.0, "Skerrow")
		s.mana = 20.0
		play.drag.uid = s.hand[0].uid
		play.drag.drop(play.field.pad_px(pad))
	await wait()
	ok("two questions at once: how to evolve comes first", shows("Archer Loft evolves"))
	play.sheet.close()
	await wait()
	ok("then the spoil", play.sheet.visible and shows(s.sp.picks[0].label))
	play.sheet.close()
	await wait(20)
	ok("Later leaves both alone", not play.sheet.visible)


func lessons() -> void:
	var deck: Array = Cards.STARTER_DECK.filter(func(n): return Cards.CARD[n].type != "Spell") + ["Tidewash", "Tidewash", "Tidewash"]
	while deck.size() < Meta.DECK_SIZE: deck.append("Archer Loft")
	for n in deck: play.d.meta.owned[n] = 30.0
	play.d.meta.deck = deck
	play.d.tut.erase("spells")
	play.d.tut["hero:tallow"] = true
	play.next_castle()
	quiet()
	var spells := func() -> Array: return play.s.deck.filter(func(c): return Cards.CARD[c.name].type == "Spell").map(func(c): return c.name)
	ok("a kind of card waits for its lesson", spells.call().is_empty() and play.s.hand.all(func(c): return Cards.CARD[c.name].type != "Spell"))
	play.skip_lessons()
	ok("and then the player's own cards join %s" % [spells.call()], spells.call() == ["Tidewash", "Tidewash", "Tidewash"])
	ok("a hero that was seen stays seen", play.d.tut.get("hero:tallow") == true)


## Every card of the siege has its picture asked for when the siege starts, wherever it is.
func pictures() -> void:
	var d: Dictionary = play.d
	d.meta.deck = Cards.STARTER_DECK.duplicate()
	var cold := []
	for i in 12:
		d.sieges += 1.0
		play.next_castle()
		for c in play.s.hand + play.s.deck:
			var piece := Art.turret(c.name)
			if piece: for file in Art._files(piece): if not Art._kept.has(file) and ResourceLoader.load_threaded_get_status(Art.ROOT + file) == ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: cold.append(c.name)
	ok("every turret's picture is loading or loaded %s" % [J.once(cold)], cold.is_empty())


## Reading changes nothing: drawing a battle, and every page about it, leaves the siege as it was. Every counter opens a page.
func reading() -> void:
	play.next_castle()
	shut()
	var s: Dictionary = play.s
	s.mana = 50.0
	for i in 40:
		if i % 10 == 0: Siege.call_wave(s)
		for k in s.hand.size():
			if Siege.target_kind(s.hand[k].name) == "slot" and range(s.slots.size()).any(func(pad): return s.slots[pad] == null and s.back[pad] == null and Siege.play(s, k, float(pad))): break
		await process_frame
	s.aff = 3.0
	s.affEl = "Fire"
	s.sp.picks.clear()
	s.sp.flasks = [Spoils.FLASK.keys()[0]]
	play.paused = true
	shut()
	await wait()
	var was := J.json(J.mix([s, { "r": s.r.state(), "fx": [] }]))
	for i in 5:
		play.field.tick(0.0, 0.05)
		await process_frame
	var none := []
	for z in play.hud._zones.duplicate():
		var what: String = z[1]
		if what in ["", "call", "speed", "auto", "pause", "menu", "missions", "bonus", "dare"] or what == "aff" and Frost.can_hold(s): continue
		play._on_hud(what)
		if not play.covered(): none.append(what)
		shut()
	for pad in s.slots.size():
		if J.nn(s.slots[pad], s.back[pad]) == null: continue
		play._show_pad(pad)
		shut()
	for c in s.hand + s.deck:
		play._show_card(c.name)
		play.sheet.close()
	ok("every counter opens a page %s" % [none], none.is_empty())
	ok("reading changes nothing in the siege", J.json(J.mix([s, { "r": s.r.state(), "fx": [] }])) == was)
	play.paused = false


## Closes whatever is open.
func shut() -> void:
	play.s.erase("askOmen")
	for m in [play.sheet, play.tip]: m.close()


## GDScript gives an `else` to the last `if` of the line above, however far to the left it stands: `if a: if b: x`, then `else`, is never
## what was meant.
func hanging() -> void:
	var two := RegEx.create_from_string("^(\\t*)(?:if|elif|else)\\b[^#]*: if [^#]*: ")
	var other := RegEx.create_from_string("^(\\t*)(?:elif|else)\\b")
	var found := []
	for folder in ["rules", "play", "menus", "menus/opening"]:
		for file in DirAccess.get_files_at("res://" + folder):
			if not file.ends_with(".gd"): continue
			var lines := FileAccess.get_file_as_string("res://%s/%s" % [folder, file]).split("\n")
			for i in lines.size() - 1:
				var a := two.search(lines[i])
				var b := other.search(lines[i + 1])
				if a and b and a.get_string(1) == b.get_string(1): found.append("%s:%d" % [file, i + 1])
	ok("no else hangs on the wrong if %s" % [found], found.is_empty())
