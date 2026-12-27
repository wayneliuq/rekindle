extends SceneTree
## Taps through the menus as a finger would and checks what each tap changed. It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/taps.gd
## Also checks the house rule that no words are joined with a dot on any page.

var play: Control
var bad := 0


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func at(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func tap(n: Control) -> void:
	await wait()
	var p := n.get_global_transform() * (n.size * 0.5)
	at(p, true)
	await process_frame
	at(p, false)
	await wait()


func wait() -> void:
	for i in 4: await process_frame


func find(words: String, n: Node = play) -> Control:
	if n is CanvasItem and not n.is_visible_in_tree(): return null
	if (n is Button or n is Label) and n.text == words:
		while not n is Button and n.get_parent() is Control and not n is Sheet: n = n.get_parent()
		return n if n is Button else null
	var kids := n.get_children(); kids.reverse()
	for k in kids:
		var f := find(words, k)
		if f: return f
	return null


## Skips the opening of a pack; tests/packs.gd goes through it.
func skip_opening() -> void:
	var o: Node = play.castle.get_node_or_null("PackOpening")
	if not o: return
	await tap(find("Skip", o))
	while is_instance_valid(o): await process_frame


## A keyword inside something that can be chosen explains itself and chooses nothing. Everything else on it chooses.
func keywords() -> void:
	var got := { "word": 0, "press": 0, "both": 0 }
	play.sheet.page()
	var b: Button = play.sheet.offer(null, "A choice", "", Words.rules("Soak 1. Then more words that are no keyword.", 35), [], func(): got.press += 1, func(_w): got.word += 1)
	await wait()
	var r: RichTextLabel = b.find_children("*", "RichTextLabel", true, false)[0]
	for x in range(10, 400, 20):
		var was := got.duplicate()
		var p := r.get_global_transform() * Vector2(x, 24)
		var move := InputEventMouseMotion.new()
		move.position = p
		root.push_input(move, true)
		await process_frame
		at(p, true)
		await process_frame
		at(p, false)
		await wait()
		if got.word > was.word and got.press > was.press: got.both += 1
	ok("a keyword in a choice explains itself and does not choose %s" % [got], got.word > 0 and got.press > 0 and got.both == 0)
	play.sheet.close()


func hero_card(c: Castle, id: String) -> Control:
	return c.get_node("HeroPage").find_children("*", "Control", true, false).filter(func(n): return n is HeroCard and n.id == id and not n.is_queued_for_deletion())[0].get_parent()


## The hero's cards: one spell and one equip for each rank, never more copies than owned, and heroes bought with Sparks.
func kits(c: Castle, d: Dictionary) -> void:
	var m: Dictionary = d.meta
	var deck := Decks.open(d)
	deck.hero = "tallow"
	deck.kits = {}
	m.heroes = {}
	m.owned["Riptide"] = 3.0
	m.owned["Iron Sights"] = 3.0
	var in_deck: int = m.deck.count("Riptide")
	var dull: Array = J.data("heroes.json").map(func(h): return h.id).filter(func(id):
		var card := HeroCard.small(id, 1)
		var shines := card._foil != null
		card.free()
		return not shines or Art.tex("cards/hero-%s.webp" % id) == null)
	ok("every hero has a card of their own, and all of them shine %s" % [dull], dull.is_empty())
	ok("a hero of rank 1 has one place for each kind", Heroes.slots(c.pages.deck.rank(c, "tallow")) == 1)
	c.show_card("Riptide", ["Riptide"])
	await wait()
	ok("a card has a second counter for the hero", find("+", c.pop) != null)
	c.pop.close()
	deck.kits["tallow"] = ["Riptide", "Riptide", "Iron Sights", "Archer Loft"]
	ok("only as many as the rank allows, and only cards a hero can use", c.pages.deck.kit(c) == (["Riptide", "Iron Sights"] if in_deck < 3 else ["Iron Sights"]))
	m.heroes["tallow"] = 60000.0
	deck.kits["tallow"] = ["Riptide", "Riptide", "Riptide", "Riptide", "Riptide"]
	ok("deck and hero share the copies you own", c.pages.deck.kit(c).size() == 3 - in_deck)
	m.heroes["tallow"] = 0.0
	deck.kits = {}
	m.joined = []
	d.embers = Meta.HERO_PRICE - 1.0
	c.go("packs:garrow")
	await wait()
	var buy := c.foot.find_children("*", "Button", true, false).back() as Button
	await tap(buy)
	ok("a hero can't be bought with too few Sparks", not Meta.has_hero(m, "garrow"))
	d.embers = Meta.HERO_PRICE
	c.refresh()
	await wait()
	await tap(c.foot.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion()).back())
	ok("a hero is bought with Sparks and brings one of each card", Meta.has_hero(m, "garrow") and d.embers == 0.0 and Cards.of_hero("garrow").all(func(x): return m.owned.get(x.name) == 1.0))
	ok("and can be chosen", Dynasty.heroes_open(d).has("garrow"))
	d.embers = 1e6
	for i in 4: if Meta.hero_price(m, "garrow"): Meta.buy_hero(m, "garrow")
	ok("three of each card at most", Cards.of_hero("garrow").all(func(x): return m.owned.get(x.name) == 3.0) and not Meta.hero_price(m, "garrow"))


## The Dare: a button of a finger's size beside the next waves; one tap turns it on, another off, and one too early explains.
func dare() -> void:
	var s: Dictionary = play.s
	var before := [s.sp.cfg, s.sp.dareNext, s.wave]
	s.sp.cfg = J.mix([s.sp.cfg, { "dare": true }])
	s.wave = 1.0
	s.sp.dareNext = 0.0
	play.refresh()
	await wait()
	var r: Rect2 = play.hud.zone("dare")
	ok("the Dare is large enough for a finger", r.size.x >= 132.0 and r.size.y >= 96.0)
	ok("the Dare sits in the row of the next waves and covers no other button", absf(r.get_center().y - play.hud.zone("next").get_center().y) < 12.0 and ["next", "call", "mana", "health"].all(func(z): return not r.grow(-1).intersects(play.hud.zone(z))))
	for on in [true, false]:
		play.hud.tapped.emit("dare")
		ok("a tap turns the Dare %s" % ("on" if on else "off"), s.sp.dareOn == on)
	s.sp.dareNext = 6.0
	play.hud.tapped.emit("dare")
	ok("a Dare too early explains", not s.sp.dareOn and play.tip.visible)
	play.tip.close()
	s.sp.cfg = before[0]
	s.sp.dareNext = before[1]
	s.wave = before[2]
	play.refresh()
	await wait()


## After a skip: one page for the relics, one for the card, and then the battle. Everything on them can be tapped.
func skip() -> void:
	var d: Dictionary = play.d
	var before := [d.level, d.realmBest, d.get("lastFall"), d.sieges]
	d.level = 24.0; d.sieges = 6.0
	d.realmBest = [90.0]
	d.lastFall = { "0": { "wave": 80.0, "level": 24.0 } }
	play.sheet.close()
	play.start_siege()
	play.crier.forget_news()
	if play.s.get("askOmen"): play.begin("")
	play.crier._until = 0
	play.s.sp.cfg.heirs = Spoils.HEIR.keys()  # every relic is open
	play.s.sp.picks.clear()
	var to: float = play.s.aheadTo
	await create_timer(0.4).timeout
	ok("a castle may skip (wave %d)" % to, to >= 35.0 and find("Skip to wave %d" % to, play.sheet) != null)
	await tap(find("Skip to wave %d" % to, play.sheet))
	await create_timer(0.4).timeout
	var s: Dictionary = play.s
	var w := Imbue.waiting(s)
	ok("then the relics", find("Fuse", play.sheet) != null and w.take == 2)
	var relics: Array = w.relics.duplicate()
	await tap(play.sheet._box.get_child(2).get_child(3))
	ok("a tap chooses a relic in place of the oldest", play.sheet.visible and s.sp.heirs.is_empty())
	await tap(find("Fuse", play.sheet))
	ok("fused are the last two chosen", s.sp.heirs == [relics[1], relics[3]])
	await create_timer(0.4).timeout
	ok("then the card, with nothing between", find("Imbue", play.sheet) != null and find("Refresh", play.sheet) != null)
	var had: Array = w.cards.map(func(c): return c.name)
	await tap(find("Refresh", play.sheet))
	ok("one refresh: other cards, and the button is gone", find("Refresh", play.sheet) == null and not w.cards.any(func(c): return c.name in had))
	await tap(play.sheet._box.get_child(2).get_child(1))
	var tiles: Array = play.sheet._box.find_children("*", "GridContainer", true, false)[0].get_children()
	ok("each power is as large as a finger", tiles.all(func(b): return b.size.y >= 130.0 and b.size.x >= 400.0))
	await tap(tiles[tiles.size() - 1])
	var want: Array = [w.cards[1].powers[1], w.cards[1].powers[-1]]
	await tap(find("Imbue", play.sheet))
	var c = J.find(s.hand, func(x): return x.get("imb"))
	ok("the card in the hand has the powers that were tapped %s" % [want], c != null and c.name == w.cards[1].name and c.imb.p == want)
	await create_timer(0.4).timeout
	ok("and that was all: the battle is open", not play.sheet.visible and s.sp.picks.is_empty())
	play._show_card(c.name, c.uid, s.hand.map(func(x): return x.uid))
	await wait()
	ok("its page names its powers", play.sheet._box.find_children("*", "RichTextLabel", true, false).any(func(r): return want.any(func(p): return r.get_parsed_text() == Imbue.POWER[p][2])))
	play.sheet.close()
	d.level = before[0]; d.realmBest = before[1]; d.sieges = before[3]
	if before[2] == null: d.erase("lastFall")
	else: d.lastFall = before[2]
	play.start_siege()
	play.crier.forget_news()
	await wait()


func _run() -> void:
	await wait()
	play = current_scene
	Prefs.v.calm = true
	var c: Castle = play.castle
	play.skip_lessons()
	await dare()
	await skip()
	await keywords()
	var d: Dictionary = play.d
	d.level = 24.0; d.sieges = 6.0; d.embers = 5000.0; d.meta.emberEarned = 5000.0; d.meta.realms = 3.0; d.meta.shards = 90.0
	d.titles = ["Keeper of the Coast"]
	c.open("home")
	await wait()
	await tap(c._top.get_child(0))
	ok("gear opens settings", c.pop.visible)
	var was: bool = Prefs.v.numbers
	await tap(find("Damage numbers", c.pop))
	ok("switch flips", Prefs.v.numbers != was)
	var sl: Slide = c.pop._box.find_children("*", "Slide", true, false)[0]
	var o := sl.get_global_transform().origin
	at(o + Vector2(sl.size.x - 30, 48), true); await process_frame; at(o + Vector2(sl.size.x - 30, 48), false)
	await wait()
	ok("music to highest", Prefs.v.music == 3.0)
	await tap(find("Flashing lights", c.pop))
	ok("the notice about flashing lights opens", find("Credits", c.pop) == null)
	await tap(find("Back", c.pop))
	await tap(find("Credits", c.pop))
	await tap(find("Godot Engine", c.pop))
	await tap(find("Back", c.pop))
	ok("credits come back", find("Godot Engine", c.pop) != null)
	await tap(c.pop._x)
	ok("the X closes", not c.pop.visible)
	await tap(find("Choose a title"))
	await tap(find("Keeper of the Coast", c.pop))
	ok("title chosen", d.title == "Keeper of the Coast")
	c.go("lab:skills")
	await wait()
	await tap(find("Salvager", c._page))
	ok("skill opens", c.pop.visible)
	await tap(find("Learn for", c.pop))
	ok("skill learned", d.meta.skills.get("Salvager") == 1.0 and not c.pop.visible)
	c.go("lab:research")
	await wait()
	await tap(find("Masonry", c._page))
	await tap(find("Start free", c.pop))
	ok("research runs", d.meta.job != null and d.meta.job.name == "Masonry")
	await tap(find("Masonry", c._page))
	await tap(find("Finish now", c.pop))
	ok("research finished", d.meta.research.get("Masonry") == 1.0)
	c.go("deck")
	await wait()
	ok("the deck page opens with 30 cards", c.pages.deck.total.text == "30/30")  # more in tests/decks.gd
	c.go("packs:rising-tide")
	await wait()
	d.meta.freePack = true; c.refresh()
	await wait()
	await tap(find("Free pack", c.foot))
	await skip_opening()
	await tap(find("Done", c.foot))
	ok("back to the pack", find("Done", c.foot) == null)
	# a realm boss gives its packs once, and never again after that
	d.meta.freePack = false; d.bosses = ["Skerrow", "Drownmother"]; d.packsPaid = []
	ok("10 packs for a realm boss, none for a mini-boss", Dynasty.boss_packs(d) == Meta.BOSS_PACKS and d.meta.wonPacks == Meta.BOSS_PACKS)
	ok("only once", Dynasty.boss_packs(d) == 0.0 and d.meta.wonPacks == Meta.BOSS_PACKS)
	d.bosses.append("Solmara")
	ok("the next realm boss pays too", Dynasty.boss_packs(d) == Meta.BOSS_PACKS and d.meta.wonPacks == 2.0 * Meta.BOSS_PACKS)
	d.meta.wonPacks = 10.0
	var kept: Dictionary = J.parse(J.json(d))
	ok("a save keeps them", Dynasty.load_dynasty(J.json(kept)).meta.wonPacks == 10.0)
	for part in ["wonPacks", "freePack"]: kept.meta.erase(part)
	kept.erase("packsPaid")
	ok("an old save gets its packs", Dynasty.load_dynasty(J.json(kept)).meta.wonPacks == 2.0 * Meta.BOSS_PACKS)
	var sparks: float = d.embers
	var packs: float = d.meta.packs
	c.go("packs:rising-tide")
	await tap(find("Free pack", c.foot))
	ok("one won pack opens free", d.meta.wonPacks == 9.0 and d.meta.packs == packs + 1.0 and d.embers - sparks < 1.0)
	await skip_opening()
	await tap(find("Done", c.foot))
	await tap(find("9×  Free", c.foot))
	ok("the rest open at one tap", d.meta.wonPacks == 0.0 and d.meta.packs == packs + 10.0 and d.embers - sparks < 1.0)
	await skip_opening()
	await tap(find("Done", c.foot))
	ok("then packs cost Sparks again", find("Free pack", c.foot) == null)
	for where in ["home", "deck", "packs:", "packs:rising-tide", "lab:skills", "lab:research", "book:missions", "book:deeds", "book:foes", "book:story"]:
		c.go(where)
		await wait()
		ok("no joined words on " + where, not c.find_children("*", "Label", true, false).any(func(l): return l.text.contains(" · ")) and not c.find_children("*", "RichTextLabel", true, false).any(func(l): return l.text.contains(" · ")))
	await claims(c)
	await missions(c)
	await omens(c)
	c.go("home")
	await wait()
	await tap(find("Next castle", c.foot))
	await tap(find("Move on", c.pop))
	await create_timer(1.6).timeout
	ok("the castle fell", play.sheet.visible)
	await tap(find("Prepare your next castle", play.sheet))
	ok("prepare opens", c.visible)
	ok("the castle page has no hero to pick", c._page.find_children("*", "Control", true, false).all(func(n): return not n is HeroCard))
	c.go("deck:hero")
	await tap(hero_card(c, "brask"))
	ok("a tap on a hero opens their page and chooses nothing", c.get_node("HeroPage").id == "brask" and d.hero == "tallow")
	await tap(find("Take Brask", c.get_node("HeroPage")))
	ok("hero chosen", d.hero == "brask" and c.get_node_or_null("HeroPage") == null)
	d.meta.realms = 1.0
	Decks.open(d).hero = "tallow"
	Decks.touch(d)
	c.go("deck:hero")
	await tap(hero_card(c, "brask"))
	ok("a hero who has not come lies face down and says how to win them", hero_card(c, "brask").get_child(0).down and find("Take Brask") == null and d.hero == "tallow")
	d.meta.realms = 3.0
	Prefs.v.calm = false
	d.tut.erase("hero:brask")
	c.go("deck:hero")
	await wait()
	var turned: HeroCard = hero_card(c, "brask").get_child(0)
	ok("a new hero starts face down", turned.down)
	await create_timer(1.2).timeout
	ok("and turns over once", not turned.down and is_equal_approx(turned.scale.x, 1.0) and not Dynasty.learn(d, "hero:brask"))
	HeroPage.shut(c)
	Prefs.v.calm = true
	await kits(c, d)
	Decks.open(d).hero = "brask"
	Decks.touch(d)
	c.go("home")
	await wait()
	await tap(find("Vulkrave", c._page))
	ok("realm chosen", d.realm == 1.0)
	await tap(find("Rekindle", c.foot))
	ok("next castle", play.ended.is_empty() and play.s.heroId == "brask" and play.s.realm == 1.0)
	print("taps: %d WRONG" % bad)
	quit(1 if bad else 0)


## The Shards written in a row or on a page: the number beside their icon.
func promised(n: Node) -> float:
	for l in n.find_children("*", "Label", true, false):
		if l.text.begins_with("+") and l.text.substr(1).is_valid_float(): return l.text.to_float()
	return 0.0


## What the Chronicle promises beside Claim is what the pop-up says and what the wallet gets: every tier of every deed, alone
## and all tiers at once.
func claims(c: Castle) -> void:
	var d: Dictionary = play.d
	var book: BookPage = c.pages.book
	var was := [d.claim, d.deeds]
	var wrong := []
	for x in Deeds.ALL_DEEDS:
		var all: Array = range(1, x.tiers.size() + 1).map(func(n): return Deeds.key_of(x.id, float(n)))
		for keys in all.map(func(k): return [k]) + [all]:
			var before := promised(_row(book, keys))
			d.claim = keys.duplicate()
			var row := promised(_row(book, keys))
			var had: float = d.meta.shards
			book._claim(c, keys)
			if before != row or row != promised(c.pop._box) or row != d.meta.shards - had: wrong.append(keys)
	ok("every deed pays what the Chronicle says %s" % [wrong], wrong.is_empty())
	# the row itself: two tiers wait while a bigger third one is next
	c.pop.close()
	c.go("book:deeds")
	d.deeds = { "line": 2.0 }
	d.claim = ["line#1", "line#2"]  # only these, whatever opening the book found
	c.refresh()
	await wait()
	var had: float = d.meta.shards
	await tap(find("Claim", c._page))
	ok("Claim on a deed pays its finished tiers", c.pop.visible and promised(c.pop._box) == 8.0 and d.meta.shards - had == 8.0 and book._waiting(d, "line").is_empty())
	c.pop.close()
	d.claim = was[0]; d.deeds = was[1]
	c.go("home")


## Missions: Swap once a day, Claim pays what stands beside the button, the castle page claims all that wait.
func missions(c: Castle) -> void:
	var d: Dictionary = play.d
	c.go("book:missions")
	await wait()
	await tap(find("Swap", c._page))
	ok("one swap a day", d.missions.swap > 0.0 and find("Swap", c._page) == null)
	for m in d.missions.daily + d.missions.weekly: m.have = Missions.MISSION[m.id].n
	d.missions.daily[1].have = 0.0
	c.changed()
	await wait()
	var had := [d.embers, d.meta.shards]
	await tap(find("Claim", c._page))
	ok("Claim pays one mission", [100.0, 500.0].has(roundf(d.embers - had[0])) and d.missions.weekly.filter(func(m): return m.paid).size() + d.missions.daily.filter(func(m): return m.paid).size() == 1)
	c.pop.close()
	had = [d.embers, d.meta.shards, Missions.waiting(d)]
	var due := [0.0, 0.0]
	for w in had[2]: due = [due[0] + Missions.PAY[w[0]].sparks, due[1] + Missions.PAY[w[0]].shards]
	c.go("home")
	await wait()
	HomePage.waiting(c).filter(func(w): return w[1].contains("mission") or w[1].contains("Mission"))[0][3].call()
	await wait()
	ok("the castle page claims all that wait (%d)" % had[2].size(), had[2].size() == 4 and is_equal_approx(d.embers - had[0], due[0]) and d.meta.shards - had[1] == due[1] and Missions.waiting(d).is_empty())
	c.pop.close()


## Before a siege: the relic won, then an Omen or none. Closing the game while the question stands asks again.
func omens(c: Castle) -> void:
	var d: Dictionary = play.d
	var was := [d.sieges, d.omens.duplicate(true)]
	c.close()
	d.sieges = 4.0
	d.omens = Prizes.fresh()
	Prizes.choose(d, "feet")
	d.omens.picks = [5.0]
	play.start_siege()
	play.save()
	ok("the question about Omens survives a restart", J.load_text(play.SIEGE_KEY) != null and Siege.load_siege(J.load_text(play.SIEGE_KEY)).get("askOmen") == true)
	OmenPage.show(play)
	var won: String = Prizes.relic_offer(d)[1]
	await tap(find(Spoils.HEIR[won].name, play.sheet))
	ok("a tap chooses the relic", d.omens.relics == [won] and d.omens.carry == [won] and Prizes.relic_offer(d).is_empty())
	ok("then come the Omens, the unfinished one first", find("Cold Feet", play.sheet) != null and find("Not finished yet", play.sheet) != null)
	ok("Begin waits for a choice", find("Begin", play.sheet).disabled)
	await tap(find("Cold Feet", play.sheet))
	await tap(find("Begin", play.sheet))
	ok("Begin starts the siege with the Omen and the relic", play.s.get("omen") == "feet" and play.s.sp.heirs == [won] and not play.s.get("askOmen") and find("Choose an Omen", play.sheet) == null)
	play.start_siege()
	OmenPage.show(play)
	await tap(find("No Omen", play.sheet))
	ok("No Omen starts without one, with the relic", play.s.get("omen", "") == "" and play.s.sp.heirs == [won] and not play.s.get("askOmen"))
	d.sieges = was[0]; d.omens = was[1]
	play.start_siege()
	c.open("home")


func _row(book: BookPage, keys: Array) -> Control:
	var r := book._reward(keys)
	r.queue_free()
	return r
