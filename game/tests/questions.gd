extends "res://tests/kit_app.gd"
## What opens by itself: one question at a time, none lost, and what happens to time and touches meanwhile.

const ASKED := "Which castle do you keep?"


func boot() -> void: Cloud.HERE = true


## These words stand on the page in front of the battle.
func shows(words: String) -> bool:
	return all_seen("Label", play.sheet).any(func(l): return l.text == words)


## Leaves the game and comes back to it after some time.
func again(minutes := 0.0) -> void:
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	if minutes:
		var saved: Dictionary = J.parse(J.load_text(Dynasty.KEY))
		saved.lastSeen -= minutes * 60000.0
		J.save_text(Dynasty.KEY, J.json(saved))
	play.d = {}
	await start()


## A copy from another device, made from this device's own last one or from another.
func copy(id: String, from: String, level: float) -> void:
	var other := d.duplicate(true)
	other.level = level
	J.save_text(Cloud.IN, J.json({ "v": 1.0, "id": id, "from": from, "time": J.now(), "level": level, "sieges": other.sieges,
		"castle": J.json(other), "siege": null }))


## Nothing waits to be asked, and nothing is open.
func settle() -> void:
	play.s.erase("askOmen")
	play.s.aheadTo = 1.0
	play.s.sp.picks.clear()
	for m in [play.sheet, play.tip]: m.close()
	play.crier._until = 0.0


func go() -> void:
	await start_calm()
	d.sieges = 4.0
	d.level = 20.0
	d.bestCleared = 30.0
	Dynasty.learn(d, "deck")
	Cloud.touched = true
	await cloud()
	await away()
	await paid_once()
	await first_win()
	await fingers()
	await order()
	await decisions()
	lessons()
	pictures()
	await reading()
	ok("a million is a million", [999950.0, 999.6, 999.4, 12345.0].map(Look.short) == ["1.0M", "1.0k", "999", "12k"])


func cloud() -> void:
	settle()
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	copy("x-1", Cloud._me.seen, 25.0)
	await again(60.0)
	if d.level != 25.0:  # the page of the absence came first
		await seconds(5.0)
	ok("a castle that was only looked at follows the one played on elsewhere", d.level == 25.0 and not shows(ASKED))
	settle()
	await tap(Vector2(600, 900))
	ok("a tap changes no castle", not Cloud.touched)
	play.save()
	ok("what the player does changes it", Cloud.touched)
	Cloud.boot()
	ok("also after a crash", Cloud.touched)
	copy("x-2", "something else", 26.0)
	await seconds(1.5)
	ok("played on both: a question", shows(ASKED))
	play._show_card(play.s.hand[0].name, play.s.hand[0].uid)
	play.sheet.close()
	await seconds(1.5)
	ok("the question comes back until it is answered", shows(ASKED))
	await press("Keep this")
	await seconds(1.5)
	ok("answered, and never again", not play.sheet.visible and Cloud.look(d, 1.0) == "")


func away() -> void:
	settle()
	play.castle.open()
	var had: float = d.embers
	d.lastSeen -= 4.0 * 60000.0
	await seconds(1.5)
	var paid: float = d.embers - had
	ok("time in the menus pays at once (%.1f)" % paid, paid > 3.0)
	d.lastSeen -= 4.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	ok("and nothing is lost when the game is left there", d.embers - had > paid * 1.9)
	play.castle.close()
	d.lastSeen -= 60.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait()
	ok("a long absence is paid at once and opens nothing", d.away == null and not play.covered() and d.embers - had > paid * 10.0)
	ok("a line says what came", says("Welcome back", play.crier) and says("Sparks", play.crier))
	settle()
	Flow.begin(play.s)
	d.lastSeen -= 600.0 * 60000.0
	play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	await wait()
	ok("a siege that was being fought waits for the player", d.away == null and play.paused and says("Game is paused", play.crier))
	play.paused = false
	d.meta.grew = 10.0
	settle()
	await seconds(0.5)
	ok("bigger decks are a line too", d.meta.grew == 0.0 and not play.covered() and says("Your decks grew", play.crier))


## The game can be ended between the two files of a fallen castle: the dynasty is paid already, the siege is still there.
func paid_once() -> void:
	settle()
	play.start_siege()
	settle()
	Flow.begin(play.s)
	play.s.danger = 12.0
	play.s.embers = 500.0
	play.save()
	await again()
	ok("a siege goes on where it was left", play.s.danger == 12.0)
	settle()
	var file: String = J.load_text(Dynasty.SIEGE_KEY)
	play.finish_siege()
	await seconds(1.5)
	var had: Array = [d.sieges, d.embers]
	J.save_text(Dynasty.SIEGE_KEY, file)
	await again()
	ok("a siege that was paid is not played again", play.s.danger == 0.0 and d.sieges == had[0])
	ok("and pays nothing more", d.embers < had[1] + 400.0)


## Once a realm's boss is beaten the player hears at once which realm is open, one time, and may stay.
func realm_opens() -> void:
	d.meta.realms = 1.0
	d.realm = 0.0
	d.gemsPaid = d.gemsPaid.filter(func(x): return x != "boss:Drownmother")
	play.next_castle()
	settle()
	Flow.begin(play.s)
	play.s.still = true
	ok("the goal is named until the realm is open", RealmPage.goal(play).contains("Drownmother") and RealmPage.goal(play).contains("Vulkrave"))
	play.s.bossKills = ["Drownmother"]
	await seconds(2.5)
	ok("the next realm is announced in the siege", shows("Vulkrave is open"))
	await press("Keep playing in Vaelbrine")
	await seconds(1.0)
	ok("the siege goes on, and it is said only once", not play.sheet.visible and not play.s.over and play.ended.is_empty() and not RealmPage.due(play))
	play.s.told = false
	await seconds(1.5)
	await press("Go to Vulkrave")
	await seconds(1.5)
	ok("or the player leaves for the new realm", d.realm == 1.0 and d.meta.realms == 2.0 and shows("Drownmother is beaten"))
	await press("Rekindle")
	ok("and the next castle stands there", play.s.realm == 1.0)


## Beating a realm's boss for the first time is what the page of the fall is about, also in the last realm, which opens no other.
func first_win() -> void:
	await realm_opens()
	d.meta.realms = 4.0
	for beaten in [true, false]:
		d.realm = 3.0
		play.next_castle()
		settle()
		play.s.bossKills = [Lane.REALM_BOSS[3]]
		play.finish_siege()
		await seconds(1.5)
		ok("%s is beaten, said %s" % [Lane.REALM_BOSS[3], "the first time" if beaten else "only once"],
			shows(Lane.REALM_BOSS[3] + " is beaten") == beaten and says("Every realm is cleared") == beaten)
	d.meta.realms = 1.0
	d.realm = 0.0
	play.next_castle()


## Every page that opens by itself asks something: there are at least two answers to press. A page with one button is only in the way.
func decisions() -> void:
	settle()
	var s: Dictionary = play.s
	Spoils.offer_spoils(s, "boss", 10.0)
	s.slots[0] = null
	var pages := { "a spoil": func(): SpoilPage.show(play), "the realm": func(): RealmPage.show(play), "the Omen": func(): OmenPage.show(play),
		"the start": func():
			s.aheadTo = 30.0
			SkipPage.start(play),
		"another device": func():
			Cloud.waiting = { "level": 3.0, "sieges": 2.0 }
			BackPage.cloud(play) }
	for name in pages:
		pages[name].call()
		await wait()
		var answers := all_seen("Button", play.sheet).filter(func(b): return not b.disabled and not b is Tag and b != play.sheet._x)
		ok("%s is a decision (%d answers)" % [name, answers.size()], play.sheet.visible and answers.size() >= 2)
		play.sheet.close()
	Cloud.waiting = {}
	settle()


func fingers() -> void:
	settle()
	await seconds(1.5)
	var uid: float = play.hand.cards[0].uid
	var at: Vector2 = play.hand.rect(uid).get_center()
	finger(at, true)
	await seconds(0.3)
	play.s.askOmen = true
	play.crier._until = 0.0
	await seconds(0.5)
	finger(at, false)
	await seconds(0.3)
	ok("a finger lifted from a card under a page opens nothing", shows("Choose an Omen"))
	play.s.erase("askOmen")
	play.sheet.close()
	var uids: Array = play.hand.cards.map(func(c): return c.uid)
	play._show_card(play.s.hand[play._index(uids[0])].name, uids[0], uids)
	play.keyword("Soak")
	await seconds(0.3)
	var front: int = play.sheet._fan.front()
	await drag(Vector2(900, 1200), Vector2(200, 1200))
	await seconds(1.0)
	ok("a swipe on a page in front moves no card behind it", play.sheet.visible and play.sheet._fan.front() == front)
	play.tip.close()
	await drag(Vector2(900, 1200), Vector2(200, 1200))
	await seconds(1.0)
	ok("and without that page it does", play.sheet._fan.front() != front)
	play.sheet.close()
	var gone := InputEventMouseButton.new()
	gone.button_index = MOUSE_BUTTON_LEFT
	gone.position = at
	gone.canceled = true
	finger(at, true)
	await seconds(0.3)
	root.push_input(gone, true)
	await seconds(0.3)
	ok("a touch that iOS takes back is no tap", not play.sheet.visible)


func order() -> void:
	settle()
	var s: Dictionary = play.s
	Tester._open_spoils(d)
	s.sp.cfg = Spoils.spoil_cfg(d)
	open_pads(s, 6)
	var pad: int = empty_pads(s)[0]
	var many := int(Evo.at)
	s.hand = range(many).map(func(_i): return Fx.inst(s, "Archer Loft"))
	for i in many:
		if i == many - 1: Spoils.offer_spoils(s, "boss", 10.0)
		s.mana = 20.0
		play.drag.uid = s.hand[0].uid
		play.drag.drop(play.field.pad_px(pad))
	await seconds(0.3)
	ok("two questions at once: how to evolve comes first", shows("Archer Loft evolves"))
	play.sheet.close()
	await seconds(0.3)
	ok("then the spoil", play.sheet.visible and shows(s.sp.picks[0].label))
	play.sheet.close()
	await seconds(1.0)
	ok("Later leaves both alone", not play.sheet.visible)


func lessons() -> void:
	var deck: Array = Cards.STARTER_DECK.filter(func(n): return Cards.CARD[n].type != "Spell") + ["Riptide", "Riptide", "Riptide"]
	while deck.size() < Meta.DECK_SIZE: deck.append("Archer Loft")
	for n in deck: d.meta.owned[n] = 30.0
	d.meta.deck = deck
	d.tut.erase("spells")
	d.tut["hero:tallow"] = true
	play.next_castle()
	settle()
	var spells := func() -> Array: return play.s.deck.filter(func(c): return Cards.CARD[c.name].type == "Spell").map(func(c): return c.name)
	ok("a kind of card waits for its lesson", spells.call().is_empty() and play.s.hand.all(func(c): return Cards.CARD[c.name].type != "Spell"))
	play.skip_lessons()
	ok("and then the player's own cards join %s" % [spells.call()], spells.call() == ["Riptide", "Riptide", "Riptide"])
	ok("a hero that was seen stays seen", d.tut.get("hero:tallow") == true)


## Every card of the siege has its picture asked for when the siege starts, wherever it is.
func pictures() -> void:
	d.meta.deck = Cards.STARTER_DECK.duplicate()
	var cold := []
	var asked_for := func(file: String) -> bool:
		return Art._kept.has(file) or ResourceLoader.load_threaded_get_status(Art.ROOT + file) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE
	for i in 12:
		d.sieges += 1.0
		play.next_castle()
		for c in play.s.hand + play.s.deck:
			var piece := Art.turret(c.name)
			if piece and not Art._files(piece).all(asked_for): cold.append(c.name)
	ok("every turret's picture is loading or loaded %s" % [J.once(cold)], cold.is_empty())


## Reading changes nothing: drawing a battle, and every page about it, leaves the siege as it was. Every counter opens a page.
func reading() -> void:
	play.next_castle()
	shut()
	var s: Dictionary = play.s
	s.mana = 50.0
	for i in 40:
		if i % 10 == 0: call_wave(s)
		for k in s.hand.size():
			if Fx.target_kind(s.hand[k].name) == "slot" and empty_pads(s).any(func(pad): return CardPlay.play(s, k, float(pad))): break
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
		if what in ["", "auto", "pause", "menu", "missions", "bonus", "dare"] or what == "aff" and Frost.can_hold(s): continue
		if what.begins_with("speed:"): continue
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
