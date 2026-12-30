extends "res://tests/kit_app.gd"
## Plays the first castle the way the tutorial shows it, with a finger, and checks that each step comes, shows a move that works
## and leaves. With a window and a folder after --, it also takes a photo of each step.

var guide: Guide
var to := ""
var taught := []


## Lets time pass until this step shows.
func comes(step: String, most := 4000) -> bool:
	for i in most:
		play.crier._until = 0.0  # a banner is read in real time, and frames pass faster here
		d.tut.erase("clock")  # how long it may take is for pace.gd
		for x in play.s.slots: if x: x.hp = x["max"]  # a lost turret would only put its lessons off
		play.s.fort.hp = play.s.fort.max  # and a player who only waits for the next step would fall
		await process_frame
		if play.s.sp.picks and not guide.visible:  # a spoil won on the way
			play.s.sp.picks.clear()
			play.sheet.close()
		if play.sheet.visible and not guide.visible and not play.s.sp.picks:  # a turret may choose its form
			var forms: Array = play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.size.y > 150.0)
			if forms: await reach(forms[0])
		if step != "danger" and guide.visible and guide.step == "danger" and guide._age > 0.9: await tap(Vector2(600, 900))
		if guide.visible and (play.sheet.visible or play.tip.visible): ok("nothing is taught under a panel (%s)" % guide.step, false); return false
		if guide.visible and guide.step == step and guide._age > 0.9:
			ok("%s: %s" % [step, guide.view.words], guide.view.words.split(" ").size() <= 14)
			var bubble := Rect2(guide._bubble.position, guide._bubble.size)
			ok("  its words are on the screen", Rect2(Vector2.ZERO, play.size).encloses(bubble))
			ok("  its words hide nothing it shows", not guide.view.holes.any(func(h): return h[0].intersects(bubble)))
			taught.append(step)
			await shot("%02d-%s" % [taught.size(), step])
			return true
	print("     now: %s %s, sheet %s, tip %s, castle %s, banner %s, hand %s, mana %s, pads %s, danger %s, over %s" % [guide.step, guide.visible, play.sheet.visible, play.tip.visible, play.castle.visible, play.crier.busy(),
		play.s.hand.map(func(c): return c.name), play.s.mana, range(play.s.slots.size()).map(func(i): return J.g(Board.stands(play.s, i), "lvl")), play.s.danger, play.s.over])
	print("     on the sheet: ", play.sheet.find_children("*", "Label", true, false).map(func(x): return x.text), play.s.sp.picks.size())
	ok(step + " comes", false)
	return false


func shown() -> Vector2: return guide.view.holes[0][0].get_center()


## Does what the finger of the guide shows.
func follow() -> void: await drag(guide.view.from, guide.view.to, 12)


func shot(what: String) -> void: if to: await photo("%s/%s.png" % [to, what])


## Gives the player a card of a type and the mana for it.
func deal(kind: String) -> void:
	var name_: String = J.find(Cards.STARTER_DECK + Cards.CARDS.map(func(c): return c.name),
		func(n): return Cards.FX.has(n) and Cards.CARD[n].type == kind and not Cards.FX[n].get("choose") and not Cards.FX[n].get("fuse"))
	play.s.hand = play.s.hand.slice(0, 4) + [Fx.inst(play.s, name_)]
	play.s.mana = play.s.manaMax


## The player drags the free pads that are left onto the road.
func place_pads(s: Dictionary) -> void:
	while s.pads.free > 0.0:
		var sites: Array = RealmMap.map_of(s.realm).sites
		var to_: float = Pads.open(s).filter(func(i): return sites[i].on)[2]
		await drag(play.pad.global_position + PadCard.AT + PadCard.CARD * 0.5, play.field.px(play.field.site_art(int(to_))))
		await wait(20)


## The first castle with the same cards and enemies every time, so that luck can't change the result.
func deal_again(seed_: float) -> void:
	var s: Dictionary = play.new_siege("", play.d.hero, seed_)
	play.s = s
	play.field.start(s)
	play.hud.s = s
	guide.clear()
	play.refresh()


func go() -> void:
	if OS.get_cmdline_user_args(): to = OS.get_cmdline_user_args()[0]
	await start()
	guide = play.guide
	Prefs.v.sound = 0.0
	Prefs.v.music = 0.0
	deal_again(float(OS.get_environment("DEAL")) if OS.get_environment("DEAL") else 1.0)
	var s: Dictionary = play.s
	if await comes("pad"):
		var was: float = s.t
		await wait(20)
		ok("the battle waits", s.t == was)
		await follow()
		ok("a pad is on the map", s.padIds.size() == 1)
	await place_pads(s)
	ok("three pads are free", s.padIds.size() == 3 and s.pads.free == 0.0)
	if await comes("place"):
		await follow()
		ok("a turret stands", s.plays == 1.0)
	if await comes("begin"):
		await tap(shown())
		ok("the siege has begun", s.begun)
	if await comes("draw"):
		await tap(Vector2(600, 900))
		ok("a tap goes on", guide.step != "draw" and Dynasty.learned(d, "draw"))
	deal("Turret")
	if await comes("more"):
		await follow()
		ok("two turrets, and spells are in the deck", Dynasty.learned(d, "spells") and s.deck.any(func(c): return Cards.CARD[c.name].type == "Spell"))
	s.danger = 2.0
	if await comes("danger"):
		await tap(Vector2(600, 900))
		ok("  done", guide.step != "danger" and Dynasty.learned(d, "danger"))
	# leveling up is shown further on: until then no card in the siege is one that stands
	var stands := func(c: Dictionary) -> bool: return s.slots.any(func(x): return x != null and x.card.name == c.name)
	for at in ["hand", "deck", "discard"]: s[at] = s[at].filter(func(c): return not stands.call(c))
	deal("Spell")
	if await comes("cast"):
		await follow()
		ok("the spell is cast", s.spellsCast > 0.0 and not d.tut.get("try-cast"))
	Pads.add(s, Pads.open(s)[0], "plain")
	Pads.add(s, Pads.open(s)[-1], "plain")
	s.wave = 4.0
	s.enemies.clear(); s.queue.clear()
	for k in [["Trap", "trap"], ["", "next"], ["Monument", "monument"]]:
		if k[0]: play.refresh(); deal(k[0])
		if await comes(k[1]):
			if k[0]: await follow()
			else: await tap(Vector2(600, 900))
			ok("  done", guide.step != k[1] and not d.tut.get("try-" + k[1]))
	for k in s.slots.size():  # every pad has a building
		if Board.stands(s, k) == null: give(s, "Archer Loft", k)
		if Board.stands(s, k) == null: give(s, "Watch Fire", k)
	s.hand = s.hand.slice(0, 4) + [Fx.inst(s, J.find(s.slots, func(x): return x != null).card.name)]
	s.mana = s.manaMax
	if await comes("merge"):
		await follow()
		if play.sheet.visible: await reach(play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.size.y > 150.0)[0])
		ok("one building is a level higher", (s.slots + s.back).any(func(x): return x != null and x.lvl > 1.0) and Dynasty.learned(d, "merge"))
	s.hand = s.hand.slice(0, 3)
	s.wave = 5.0
	d.tut.erase("equips")
	deal("Equip")
	if await comes("equip"):
		await follow()
		ok("the turret has it", s.slots.any(func(x): return x != null and J.arr(x.get("equips"))))
	# what the second castle shows
	Dynasty.learn(d, "affinity")
	d.sieges = 1.0
	s.mana = s.manaMax
	if await comes("price"):
		var pads: int = s.padIds.size()
		await follow()
		ok("a pad was paid for", s.padIds.size() == pads + 1 and s.pads.bought == 1.0 and Dynasty.learned(d, "price0"))
	while s.hand.size() < 4: s.hand.append(Fx.inst(s, "Archer Loft"))
	s.swap = true
	if await comes("swap"):
		var held: Array = s.hand.map(func(c): return c.uid)
		await follow()
		ok("a card was swapped", s.hand.map(func(c): return c.uid) != held and s.led.get("swap", 0.0) == 1.0)
	s.mana = s.manaMax
	if await comes("shuffle"):
		await tap(Vector2(600, 900))
		ok("  done", guide.step != "shuffle")
	s.enemies.clear(); s.queue.clear()
	var old := Lane.mob(s, 5.0, s.t)
	old.merge({ "id": 5000.0, "y": 50.0, "hp": 1e9, "max": 1e9, "ranged": false, "spawnAt": s.t - 10.0 }, true)
	s.enemies.append(old)
	await wait(20)
	ok("an enemy that can still be held is no news", guide.step != "red")
	old.spawnAt = s.t - Num.N.calmS - 1.0
	if await comes("red"):
		ok("  the circle is on it", guide.view.holes[0][0].has_point(play.field.px(play.field.foes.seen[old.id].at) - Vector2(0, 40)))
		await tap(Vector2(600, 900))
		ok("  told once", guide.step != "red" and Dynasty.learned(d, "red"))
	d.level = 30.0
	s.enemies.clear(); s.queue.clear()
	d.tut.erase("ranged")
	if await comes("menu"):
		ok("the battle goes on under a hint", not play.held())
		await tap(shown())
		ok("the menu is open", play.castle.visible)
		if await comes("menu"):
			var due: String = d.tut.menu[0]
			await tap(shown())
			ok("the tab is open, and its hint is gone", play.castle.tab == Guide.MENU[due][0] and not d.tut.get("menu", []).has(due))
	play.castle.close()
	# spoils explain themselves on their own page
	s.sp.cfg = Spoils.spoil_cfg(d) if Spoils.spoil_cfg(d) else { "owned": d.meta.owned, "heirs": [], "flasks": false }
	Spoils.offer_spoils(s, "boss", 10.0)
	play._show_bonus()
	await wait(10)
	var tags: Array = play.sheet.find_children("*", "Tag", true, false)
	ok("every spoil has a pill", tags.size() == s.sp.picks[0].offers.size())
	await shot("20-spoils")
	var many: int = s.sp.picks.size()
	await tap(tags[-1])
	ok("a pill explains itself and picks nothing", play.tip.visible and s.sp.picks.size() == many)
	await shot("21-pill")
	for w in Words.SPOIL: ok("%s has a meaning" % w, Words.meaning(w) != "")
	play.tip.close()
	play.sheet.close()
	s.sp.picks.clear()
	# skipping, on a new save
	play.erase()
	await comes("pad")
	await tap(guide._skip)
	ok("skipping ends it all", not guide.visible and Dynasty.LESSONS.all(func(l): return Dynasty.learned(d, l)))
	await wait(200)
	ok("and nothing comes back", not guide.visible)
	# and shown again from the settings, in a castle where all of it was done before
	s = play.s
	s.spellsCast = 4.0
	play.replay_lessons()
	ok("the moves are shown again", await comes("pad"))
