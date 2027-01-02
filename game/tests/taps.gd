extends "res://tests/kit_app.gd"
## Taps through the menus as a finger would and checks what each tap changed.


## Skips the opening of a pack; tests/packs.gd goes through it.
func skip_opening() -> void:
	var o: Node = play.castle.get_node_or_null("PackOpening")
	if not o: return
	await press("Skip", o)
	while is_instance_valid(o): await process_frame


## A keyword inside something that can be chosen explains itself and chooses nothing. Everything else on it chooses.
func keywords() -> void:
	var got := { "word": 0, "press": 0, "both": 0 }
	play.sheet.page()
	var b: Button = play.sheet.offer(null, "A choice", "", Words.rules("Soak 1. Then more words that are no keyword.", 35), [], func(): got.press += 1,
		func(_w): got.word += 1)
	await wait()
	var r: RichTextLabel = b.find_children("*", "RichTextLabel", true, false)[0]
	for x in range(10, 400, 20):
		var was := got.duplicate()
		var p := r.get_global_transform() * Vector2(x, 24)
		var move := InputEventMouseMotion.new()
		move.position = p
		root.push_input(move, true)
		await process_frame
		finger(p, true)
		await process_frame
		finger(p, false)
		await wait()
		if got.word > was.word and got.press > was.press: got.both += 1
	ok("a keyword in a choice explains itself and does not choose %s" % [got], got.word > 0 and got.press > 0 and got.both == 0)
	play.sheet.close()


func hero_card(c: Castle, id: String) -> Control:
	return c.get_node("HeroPage").find_children("*", "Control", true,
		false).filter(func(n): return n is HeroCard and n.id == id and not n.is_queued_for_deletion())[0].get_parent()


## The hero's cards: one spell and one equip for each rank, never more copies than owned, and heroes bought with Sparks.
func kits(c: Castle) -> void:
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
	ok("a card has a second counter for the hero", button("+", c.pop) != null)
	c.pop.close()
	deck.kits["tallow"] = ["Riptide", "Riptide", "Iron Sights", "Archer Loft"]
	ok("only as many as the rank allows, and only cards a hero can use",
		c.pages.deck.kit(c) == (["Riptide", "Iron Sights"] if in_deck < 3 else ["Iron Sights"]))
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
	ok("a hero is bought with Sparks and brings one of each card",
		Meta.has_hero(m, "garrow") and d.embers < 1.0 and Cards.of_hero("garrow").all(func(x): return m.owned.get(x.name) == 1.0))
	ok("and can be chosen", Dynasty.heroes_open(d).has("garrow"))
	await shop(c)


## Every hero who is with you sells cards for Shards: one tap buys a copy, and the page says when there is nothing more to buy.
func shop(c: Castle) -> void:
	var m: Dictionary = d.meta
	var had: float = m.shards
	m.shards = 1200.0
	HeroPage.open(c, "garrow")
	await wait()
	await press("Shop", c.get_node("HeroPage"))
	ok("a hero's page leads to the shop", c.tab == "packs" and c.pages.packs.part == "garrow" and c.get_node_or_null("HeroPage") == null)
	var offers := func(words: String) -> Array: return c._page.find_children("*", "Button", true, false).filter(func(b):
		return not b.is_queued_for_deletion() and b.find_children("*", "Label", true, false).any(func(l): return l.text == words))
	ok("every single card in stock has a price", ["200", "300", "500", "800", "1,200", "2,000", "4,000"].reduce(func(n, p):
		return n + offers.call(p).size(), 0) + offers.call("Complete").size() == Meta.stock(m, "garrow").size())
	await tap(offers.call("600")[0])
	var own := Cards.of_hero("garrow")
	ok("one tap buys one of each of the hero's own cards", m.shards == 600.0 and own.all(func(x): return m.owned[x.name] == 2.0))
	await tap(offers.call("600")[0])
	ok("with three of each there is nothing more to buy", m.shards == 0.0 and own.all(func(x): return m.owned[x.name] == 3.0)
		and offers.call("600").is_empty())
	m.owned.erase("Spike Pit")
	m.owned.erase("Harpoon Pit")
	m.shards = 1200.0
	c.refresh()
	await wait()
	var firsts: int = offers.call("1,200").size()
	var more: int = offers.call("300").size()
	await tap(offers.call("1,200")[0])
	ok("the first copy costs 4 times as much, the next one the usual price", m.shards == 0.0 and firsts >= 2
		and offers.call("1,200").size() == firsts - 1 and offers.call("300").size() == more + 1)
	m.shards = had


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
	ok("the Dare covers no other button",
		["next", "mana", "health", "deck", "aff"].all(func(z): return not r.grow(-1).intersects(play.hud.zone(z))))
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
	await seconds(0.4)
	var from := "From %s" % Flow.clock(HeadStart.secs(play.s, to))
	ok("a castle may skip (%s)" % from, to >= 35.0 and button(from, play.sheet) != null)
	await press(from, play.sheet)
	await seconds(0.4)
	var s: Dictionary = play.s
	ok("the siege starts at the time that was offered (%s)" % Flow.clock(s.lived0), from == "From %s" % Flow.clock(s.lived0))
	ok("and at the boss of then (%s)" % s.bossAt, s.bossAt <= ceilf((to + 1.0) / 10.0) * 10.0)
	var w := Imbue.waiting(s)
	ok("then the relics", button("Take", play.sheet) != null and w.take == 2)
	var relics: Array = w.relics.duplicate()
	await tap(play.sheet._box.get_child(2).get_child(3))
	ok("a tap chooses a relic in place of the oldest", play.sheet.visible and s.sp.heirs.is_empty())
	await press("Take", play.sheet)
	ok("taken are the last two chosen", s.sp.heirs == [relics[1], relics[3]])
	await seconds(0.4)
	ok("then the card, with nothing between", button("Imbue", play.sheet) != null and button("Refresh", play.sheet) != null)
	var had: Array = w.cards.map(func(c): return c.name)
	await press("Refresh", play.sheet)
	ok("one refresh: other cards, and the button is gone", button("Refresh", play.sheet) == null and not w.cards.any(func(c): return c.name in had))
	await tap(play.sheet._box.get_child(2).get_child(1))
	var tiles: Array = play.sheet._box.find_children("*", "GridContainer", true, false)[0].get_children()
	ok("each power is as large as a finger", tiles.all(func(b): return b.size.y >= 130.0 and b.size.x >= 400.0))
	await tap(tiles[tiles.size() - 1])
	var want: Array = [w.cards[1].powers[1], w.cards[1].powers[-1]]
	await press("Imbue", play.sheet)
	var c = J.find(s.hand, func(x): return x.get("imb"))
	ok("the card in the hand has the powers that were tapped %s" % [want], c != null and c.name == w.cards[1].name and c.imb.p == want)
	await seconds(0.4)
	ok("and that was all: the battle is open", not play.sheet.visible and s.sp.picks.is_empty())
	play._show_card(c.name, c.uid, s.hand.map(func(x): return x.uid))
	await wait()
	ok("its page names its powers",
		play.sheet._box.find_children("*", "RichTextLabel", true,
			false).any(func(r): return want.any(func(p): return r.get_parsed_text().replace("\u00a0", " ") == Imbue.POWER[p][2])))
	play.sheet.close()
	d.level = before[0]; d.realmBest = before[1]; d.sieges = before[3]
	if before[2] == null: d.erase("lastFall")
	else: d.lastFall = before[2]
	play.start_siege()
	play.crier.forget_news()
	await wait()


## Two slots, a card for each, and the card they make, which Fuse puts in the hand. The two are then under the sign of the spent cards.
## The bin on a building's page: one tap, but not the second half of a double tap.
func bin() -> void:
	var s: Dictionary = play.s
	open_pads(s, 6)
	s.hand.append(Fx.inst(s, "Archer Loft"))
	s.mana = 9.0
	ok("a turret to throw away", CardPlay.play(s, s.hand.size() - 1.0, 0.0))
	var uid: float = s.slots[0].card.of
	play._show_pad(0)
	await wait()
	var b: Button = play.sheet._other
	ok("the bin is on the panel, across from the X", play.sheet._scroll.get_global_rect().encloses(b.get_global_rect())
		and not b.get_global_rect().intersects(play.sheet._x.get_global_rect()))
	await tap(b, 0)
	ok("a double tap doesn't press it", play.sheet.visible and s.slots[0] != null)
	await seconds(0.6)
	await tap(b)
	ok("one tap takes the turret down", s.slots[0] == null and not play.sheet.visible)
	ok("and its card is in the discard pile", s.discard.any(func(c): return c.uid == uid))
	play.sheet.page()
	ok("other pages have no bin", play.sheet._other == null)
	play.sheet.close()


func fuses() -> void:
	play.start_siege(false, "", false)
	play.sheet.close()
	var s: Dictionary = play.s
	s.sp.picks.clear()
	open_pads(s, 6)
	Flow.begin(s)
	s.sp.picks.clear()
	var on_map := put(s, "Water Cannon")
	s.mana = 5.0
	s.hand = ["Water Fusion", "Undertow", "Lock Keeper", "Kindling"].map(func(n): return Fx.inst(s, n))
	play.paused = true
	play.refresh()
	await wait(20)  # the cards come out of the deck
	ok("no sign of spent cards before one is spent", not play.hud.zone("spent").has_area())
	var hand: Control = play.hand.face(s.hand[0].uid)
	await drag(middle(hand), Vector2(play.size.x * 0.5, 1200))
	var card := func(name: String) -> Control:
		var all := all_seen("Control", play.sheet).filter(func(n): return n is CardFace and n.data.name == name)
		return all[0] if all else null
	var parts := func() -> Array:
		var all := Fusion.part_list(s, s.hand[play._index(play._ask.uid)])
		return play._ask.parts.map(func(at): return Fusion.part_at(all, at).name if at != null else "")
	if not ok("the Fuse card shows what Water can make", card.call("Confluence") != null and card.call("The Drowned King") != null): return
	ok("with empty slots nothing can be fused", button("Fuse", play.sheet).disabled)
	await reach(card.call("Kindling"))
	ok("a card that can't be fused stays where it is", parts.call() == ["", ""])
	await reach(card.call("The Drowned King"))
	ok("a tap on a result reads it", says("all are pulled back", play.sheet) and button("Fuse", play.sheet).disabled)
	await reach(card.call("Undertow"))
	ok("the first card", parts.call() == ["Undertow", ""])
	await reach(card.call("Lock Keeper"))
	var total: float = Cards.CARD["Undertow"].cost + Cards.CARD["Lock Keeper"].cost
	var made := Fusion.result("Water", total)
	ok("the second, and the card they make is shown", parts.call() == ["Undertow", "Lock Keeper"] and says(made, play.sheet) and not button("Fuse",
		play.sheet).disabled)
	await reach(card.call("Still Water"))
	ok("no total of theirs makes this one", button("Fuse", play.sheet).disabled)
	await reach(card.call(made))
	ok("and back", not button("Fuse", play.sheet).disabled)
	await reach(card.call("Water Cannon"))
	ok("another card takes the second place, also from the map", parts.call() == ["Undertow", "Water Cannon"])
	await reach(card.call("Undertow"))
	await reach(card.call("Lock Keeper"))
	ok("a tap on a slot empties it", parts.call() == ["Lock Keeper", "Water Cannon"])
	await reach(card.call("Water Cannon"))
	await reach(card.call("Undertow"))
	await press("Fuse", play.sheet)
	var names: Array = s.hand.map(func(c): return c.name)
	ok("the new card is in the hand %s" % [names], not play.sheet.visible and names.slice(0, 2) == ["Kindling", made])
	ok("the turret on the map is still there", s.slots[on_map] != null)
	await wait()
	play.hud.tapped.emit("spent")
	await wait()
	ok("the two cards are listed as spent", says("Spent (2)", play.sheet) and says("Lock Keeper", play.sheet) and says("Undertow", play.sheet))
	play.sheet.close()
	play.paused = false


## The words on the map for as long as the game is paused. They need a siege of their own.
func pauses() -> void:
	var words: Label = play.crier.pause
	play.start_siege(false, "", false)
	play.paused = true
	await seconds(0.3)
	ok("before the siege begins the map says how to begin", not words.is_visible_in_tree())
	play.paused = false
	Flow.begin(play.s)
	play.s.sp.picks.clear()
	await seconds(0.3)
	ok("no word of a pause while the game runs", not words.is_visible_in_tree())
	await tap(play.hud.zone("speed:0").get_center())
	await seconds(0.3)
	ok("Pause says so on the map", says("Game is paused", play.crier) and words.is_visible_in_tree())
	ok("below a boss's health, in the middle", words.position.y >= 352.0 and absf(middle(words).x - play.size.x * 0.5) < 2.0)
	play.hud.tapped.emit("deck")
	await seconds(0.3)
	ok("not behind a page", play.covered() and not words.is_visible_in_tree())
	play.sheet.close()
	await tap(play.hud.zone("speed:3").get_center())
	await seconds(0.3)
	ok("the words go when it goes on", not play.paused and not words.is_visible_in_tree())


func go() -> void:
	await start_calm()
	var c := castle
	await dare()
	await bin()
	await skip()
	await keywords()
	await pauses()
	d.level = 24.0; d.sieges = 6.0; d.embers = 5000.0; d.meta.emberEarned = 5000.0; d.meta.realms = 3.0; d.meta.shards = 90.0
	d.titles = ["Keeper of the Coast"]
	c.open("home")
	await wait()
	await tap(c._top.get_child(0))
	ok("gear opens settings", c.pop.visible)
	var was: bool = Prefs.v.numbers
	await press("Damage numbers", c.pop)
	ok("switch flips", Prefs.v.numbers != was)
	var sl: Slide = c.pop._box.find_children("*", "Slide", true, false)[0]
	var o := sl.get_global_transform().origin
	finger(o + Vector2(sl.size.x - 30, 48), true); await process_frame; finger(o + Vector2(sl.size.x - 30, 48), false)
	await wait()
	ok("music to highest", Prefs.v.music == 3.0)
	await press("Flashing lights", c.pop)
	ok("the notice about flashing lights opens", button("Credits", c.pop) == null)
	await press("Back", c.pop)
	await press("Credits", c.pop)
	await press("Godot Engine", c.pop)
	await press("Back", c.pop)
	ok("credits come back", button("Godot Engine", c.pop) != null)
	await tap(c.pop._x)
	ok("the X closes", not c.pop.visible)
	await press("Choose a title")
	await press("Keeper of the Coast", c.pop)
	ok("title chosen", d.title == "Keeper of the Coast")
	c.go("lab:skills")
	await reach(entry(c, "Salvager").find_children("*", "Button", true, false)[0])
	ok("one tap learns a skill, and nothing opens", d.meta.skills.get("Salvager") == 1.0 and not c.pop.visible)
	await press("Reset", c.bar)
	ok("Reset asks on its own button", d.meta.skills.get("Salvager") == 1.0 and not c.pop.visible)
	await seconds(0.6)
	await press("Sure?", c.bar)
	ok("and the second tap does it", not d.meta.skills.get("Salvager"))
	c.go("lab:research")
	await wait()
	await tap(entry(c, "Masonry").get_global_rect().position + Vector2(60, 50))
	ok("a tap on a project says how long it takes, in a bubble by the finger", play.tip.visible and says("Takes", play.tip) and play.tip._dim.color.a == 0.0
		and play.tip._scroll.get_global_rect().grow(120.0).has_point(Sheet.touched))
	await tap(Vector2(600, 2300))
	ok("any tap closes the bubble", not play.tip.visible and d.meta.job == null)
	await reach(entry(c, "Masonry").find_children("*", "Button", true, false)[0])
	ok("research runs", d.meta.job != null and d.meta.job.name == "Masonry")
	await wait()
	await reach(entry(c, "Masonry").find_children("*", "Button", true, false)[0])
	ok("research finished", d.meta.research.get("Masonry") == 1.0)
	c.go("deck")
	await wait()
	ok("the deck page opens with 40 cards", c.pages.deck.total.text == "40/40")  # more in tests/decks.gd
	c.go("packs:rising-tide")
	await wait()
	d.meta.freePack = true; c.refresh()
	await press("Free pack", c.foot)
	await skip_opening()
	await press("Done", c.foot)
	ok("back to the pack", button("Done", c.foot) == null)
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
	await press("Free pack", c.foot)
	ok("one won pack opens free", d.meta.wonPacks == 9.0 and d.meta.packs == packs + 1.0 and d.embers - sparks < 1.0)
	await skip_opening()
	await press("Done", c.foot)
	await press("9×  Free", c.foot)
	ok("the rest open at one tap", d.meta.wonPacks == 0.0 and d.meta.packs == packs + 10.0 and d.embers - sparks < 1.0)
	await skip_opening()
	await press("Done", c.foot)
	ok("then packs cost Sparks again", button("Free pack", c.foot) == null)
	for where in ["home", "deck", "packs:", "packs:rising-tide", "lab:skills", "lab:research", "book:missions", "book:deeds", "book:omens", "book:foes",
			"book:story"]:
		c.go(where)
		await wait()
		ok("no joined words on " + where, not says(" · ", c))
	await claims(c)
	await missions(c)
	await toll()
	await omens(c)
	c.close()
	play.s.sp.picks.clear()
	play._begin()
	c.open("home")
	await press("Next castle", c.foot)
	await press("Move on", c.pop)
	await seconds(1.6)
	await ends_at_castle(c)
	ok("the castle page has no hero to pick", c._page.find_children("*", "Control", true, false).all(func(n): return not n is HeroCard))
	c.go("deck:hero")
	await tap(hero_card(c, "brask"))
	ok("a tap on a hero opens their page and chooses nothing", c.get_node("HeroPage").id == "brask" and d.hero == "tallow")
	await press("Take Brask", c.get_node("HeroPage"))
	ok("hero chosen", d.hero == "brask" and c.get_node_or_null("HeroPage") == null)
	d.meta.realms = 1.0
	Decks.open(d).hero = "tallow"
	Decks.touch(d)
	c.go("deck:hero")
	await tap(hero_card(c, "brask"))
	ok("a hero who has not come lies face down and says how to win them",
		hero_card(c, "brask").get_child(0).down and button("Take Brask") == null and d.hero == "tallow")
	d.meta.realms = 3.0
	Prefs.v.calm = false
	d.tut.erase("hero:brask")
	c.go("deck:hero")
	await wait()
	var turned: HeroCard = hero_card(c, "brask").get_child(0)
	ok("a new hero starts face down", turned.down)
	await seconds(1.2)
	ok("and turns over once", not turned.down and is_equal_approx(turned.scale.x, 1.0) and not Dynasty.learn(d, "hero:brask"))
	HeroPage.shut(c)
	Prefs.v.calm = true
	await kits(c)
	Decks.open(d).hero = "brask"
	Decks.touch(d)
	c.go("home")
	await press("Vulkrave", c._page)
	ok("realm chosen", d.realm == 1.0)
	await press("Rekindle", c.foot)
	ok("next castle", not c.visible and play.s.heroId == "brask" and play.s.realm == 1.0)
	c.close()
	await fuses()


## Every siege ends on the castle page, with what it brought on its way to where it is kept, and the next castle is ready behind it.
func ends_at_castle(c: Castle) -> void:
	ok("a siege ends at the castle", play.last and c.visible and c.tab == "home" and not play.sheet.visible and says("You moved on", c._page))
	ok("and the next one waits", play.ended.is_empty() and not play.s.begun)
	c.go("deck")
	await tap(c._cross_button)
	ok("the cross leads back to the castle page", c.visible and c.tab == "home")
	Prefs.v.calm = false
	var was: Dictionary = play.last
	play.last = was.merged({ "xp": 500.0, "embers": 120.0, "shards": 6.0, "packs": 10.0 }, true)
	c.pages.home.brought.send(c, play.last)
	c.open("home", true)
	ok("the purse counts what comes only as it arrives", c.in_purse("embers") == Look.short(floorf(d.embers - 120.0)))
	await seconds(0.6)
	var flying: Array = c.gains._air.filter(func(x): return not x.from is Callable)
	var plate: Rect2 = c.pages.home.brought._sums.get_global_rect().grow(80.0)
	ok("it starts at the numbers of the siege (%d)" % flying.size(), flying and flying.all(func(x): return plate.has_point(x.from)))
	ok("XP flies to the level and packs to their tab", c.gains._air.filter(func(x): return x.has("to")).map(func(x): return x.to.call())
		== [c.pages.home._level_row, c.tab_button("packs")])
	await seconds(1.2)
	ok("and all of it arrives", not c.gains.busy() and c.in_purse("embers") == Look.short(floorf(d.embers))
		and c.in_purse("shards") == Look.short(floorf(d.meta.shards)))
	play.last = was
	Prefs.v.calm = true
	await at_the_cap(c)
	await chooses(c)


## At the highest level Reincarnate stands in the middle, and another castle is asked about first.
func at_the_cap(c: Castle) -> void:
	var level: float = d.level
	d.level = Meta.level_cap(d.meta)
	c.go("home")
	await wait()
	var again := button("Reincarnate", c._page)
	ok("Reincarnate stands in the middle %s" % [middle(again)], absf(middle(again).x - play.size.x * 0.5) < 4.0
		and absf(middle(again).y - play.size.y * 0.5) < 400.0 and again.size.y >= 160.0)
	await press("Rekindle", c.foot)
	ok("another castle is asked about first", c.visible and c.pop.visible and says("You can't gain levels until you reincarnate", c.pop))
	await press("Reincarnate", c.pop)
	ok("and the question leads to Reincarnate", c.pop.visible and says("Choose a mutation", c.pop))
	c.pop.close()
	await press("Rekindle", c.foot)
	await press("Rekindle anyway", c.pop)
	ok("or to the next castle", not c.visible and not play.s.begun)
	d.level = level
	c.open()
	await wait()
	ok("below that level nothing is in the way", button("Reincarnate", c._page) == null)


## All there is to choose for a siege can be chosen on the castle page, and changed again until the siege is called.
func chooses(c: Castle) -> void:
	var was := [d.level, d.realmBest, d.lastFall, d.sieges, d.omens, d.hero, d.realm]
	d.level = 24.0; d.sieges = 6.0; d.realm = 0.0
	d.realmBest = [90.0]
	d.lastFall = { "0": { "wave": 80.0, "level": 24.0 } }
	d.omens = Prizes.fresh()
	c.close()
	play.next_castle()
	play.s.sp.picks.clear()
	c.open("home")
	await press("Omen", c._page)
	ok("the Omen is asked over the castle page", c.visible and play.front() == play.sheet and says("Choose an Omen", play.sheet))
	await tap(play.sheet._x)
	ok("and can wait", c.visible and play.front() == c and play.s.askOmen)
	await press("Omen", c._page)
	var id: String = Prizes.offer(d, play._deck(), true)[0]
	await press(Omens.NAME[id], play.sheet)
	await press("Choose", play.sheet)
	await wait()
	ok("the next question follows", play.s.omen == id and play.front() == play.sheet and says("Where do you start?", play.sheet))
	ok("an Omen counts as met only once the siege begins", not d.omens.marks.has(id))
	await press("From the start", play.sheet)
	while play.sheet.visible and play.s.sp.picks: await press("Later", play.sheet)
	await wait()
	ok("then the castle page says what was chosen", play.front() == c and not play.preparing and says(Omens.NAME[id], c._page)
		and says("Start at 0:00", c._page))
	var hand: Array = play.s.hand.map(func(x): return x.name)
	await press("Start at 0:00", c._page)
	ok("an answer can be changed", says("Where do you start?", play.sheet) and play.s.omen == id)
	ok("without other cards", play.s.hand.map(func(x): return x.name) == hand)
	await press("From the start", play.sheet)
	while play.sheet.visible and play.s.sp.picks: await press("Later", play.sheet)
	await wait()
	await press("Vulkrave", c._page)
	ok("another realm makes the castle again, under the same Omen", play.s.realm == 1.0 and play.s.omen == id and not play.s.begun)
	await press("Rekindle", c.foot)
	await seconds(0.5)
	ok("no question is left on the map", not play.covered())
	play._begin()
	ok("now the Omen is met, and the last siege is no longer news", d.omens.marks.has(id) and d.omens.last == id and play.last.is_empty())
	d.level = was[0]; d.realmBest = was[1]; d.lastFall = was[2]; d.sieges = was[3]; d.omens = was[4]; d.hero = was[5]; d.realm = was[6]
	play.next_castle()
	play.home = true
	c.open("home")


## The entry of a skill or project with this name.
func entry(c: Castle, name: String) -> Button:
	var b: Node = all_seen("Label", c._page).filter(func(l): return l.text == name)[0]
	while not b is Button: b = b.get_parent()
	return b


## The Shards written in a row or on a page: the number beside their icon.
func promised(n: Node) -> float:
	for l in n.find_children("*", "Label", true, false):
		if l.text.begins_with("+") and l.text.substr(1).is_valid_float(): return l.text.to_float()
	return 0.0


## What the Chronicle promises beside Claim is what flies to the purse and what the wallet gets: every tier of every deed, alone
## and all tiers at once.
func claims(c: Castle) -> void:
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
			var flew: float = c.gains._came.shards[0] if c.gains._came.has("shards") else 0.0
			c.gains.done()
			if before != row or row != flew or row != d.meta.shards - had or c.pop.visible: wrong.append(keys)
	ok("every deed pays what the Chronicle says %s" % [wrong], wrong.is_empty())
	# the row itself: two tiers wait while a bigger third one is next
	c.go("book:deeds")
	d.deeds = { "line": 2.0 }
	d.claim = ["line#1", "line#2"]  # only these, whatever opening the book found
	c.refresh()
	await wait()
	var had: float = d.meta.shards
	Prefs.v.calm = false
	await press("Claim", c._page)
	ok("Claim on a deed pays its finished tiers, and nothing opens",
		not c.pop.visible and d.meta.shards - had == 8.0 and BookPage._waiting(d, "line").is_empty())
	ok("the purse doesn't count what is still flying", c.gains.busy() and c.gains.purse.shards[1].text == Look.short(floorf(had)))
	c.go("book:missions")
	await seconds(1.5)
	ok("and counts it once it has arrived, also on another page",
		not c.gains.busy() and c.gains.purse.shards[1].text == Look.short(floorf(d.meta.shards)))
	Prefs.v.calm = true
	d.claim = was[0]; d.deeds = was[1]
	c.go("home")


## A pad that costs cards or a building is paid for in the hand or on the map, and no page opens.
func toll() -> void:
	castle.close()
	var was := [d.realm, d.meta.realms]
	d.meta.realms = 3.0
	for realm in [1.0, 2.0]:
		d.realm = realm
		play.start_siege(false, "", false)
		var s: Dictionary = play.s
		s.sp.picks.clear()
		s.aheadTo = 1.0
		play.sheet.close()
		Flow.begin(s)
		s.still = true
		for i in 3: Pads.place(s, Pads.open(s)[0])
		s.pads.bought = 6.0 if realm == 1.0 else 1.0
		if realm == 2.0: for i in 2: give(s, "Archer Loft", i)
		play.refresh()
		await wait(10)
		var many: int = s.padIds.size()
		var hand: int = s.hand.size()
		var pad: PadCard = play.pad
		var card := pad.global_position + PadCard.AT + PadCard.CARD * 0.5
		var site: float = Pads.open(s)[0]
		var to: Vector2 = play.field.px(play.field.site_art(int(site)))
		await drag(card, to)
		ok("the pad waits for its price, and nothing opens", play.toll.on() and play.held() and not play.covered() and s.padIds.size() == many)
		await tap(Vector2(60, 700))
		ok("a tap elsewhere takes the pad back", not play.toll.on() and s.padIds.size() == many and s.hand.size() == hand)
		await drag(card, to)
		if realm == 1.0:
			var n := int(Pads.price(s).n)
			var uids: Array = play.hand.cards.map(func(c): return c.uid).slice(0, n)
			for uid in uids: await tap(play.hand.slot(uid) - Vector2(90, 0))
			ok("%d taps in the hand pay" % n, n > 1
				and s.padIds.size() == many + 1 and s.hand.size() == hand - n and not s.hand.any(func(c): return c.uid in uids))
		else:
			await tap(play.field.pad_px(1) - Vector2(0, 10))
			ok("a tap on the building pays", s.padIds.size() == many + 1 and s.slots[1] == null and s.slots[0] != null)
		ok("and the siege goes on", not play.toll.on() and play.field.pad_aim.is_empty())
	d.realm = was[0]
	d.meta.realms = was[1]
	play.start_siege(false, "", false)
	castle.open("home")


## Missions: Swap once a day, Claim pays what stands beside the button, the castle page claims all that wait.
func missions(c: Castle) -> void:
	c.go("book:missions")
	await press("Swap", c._page)
	ok("one swap a day", d.missions.swap > 0.0 and button("Swap", c._page) == null)
	for m in d.missions.daily + d.missions.weekly: m.have = Missions.MISSION[m.id].n
	d.missions.daily[1].have = 0.0
	c.changed()
	await wait()
	var had := [d.embers, d.meta.shards]
	await press("Claim", c._page)
	ok("Claim pays one mission",
		[100.0, 500.0].has(roundf(d.embers - had[0]))
		and d.missions.weekly.filter(func(m): return m.paid).size() + d.missions.daily.filter(func(m): return m.paid).size() == 1)
	ok("without a pop-up", not c.pop.visible)
	had = [d.embers, d.meta.shards, Missions.waiting(d)]
	var due := [0.0, 0.0]
	for w in had[2]: due = [due[0] + Missions.PAY[w[0]].sparks, due[1] + Missions.PAY[w[0]].shards]
	c.go("home")
	await wait()
	HomePage.waiting(c).filter(func(w): return w[1].contains("mission") or w[1].contains("Mission"))[0][3].call()
	await wait()
	ok("the castle page claims all that wait (%d)" % had[2].size(),
		had[2].size() == 4 and is_equal_approx(d.embers - had[0], due[0]) and d.meta.shards - had[1] == due[1]
		and Missions.waiting(d).is_empty() and not c.pop.visible)


## Before a siege: the relic won, then an Omen or none. Closing the game while the question stands asks again.
func omens(c: Castle) -> void:
	var was := [d.sieges, d.omens.duplicate(true)]
	c.close()
	d.sieges = 4.0
	d.omens = Prizes.fresh()
	Prizes.choose(d, "feet")
	d.omens.picks = [5.0]
	play.start_siege()
	play.save()
	ok("the question about Omens survives a restart",
		J.load_text(Dynasty.SIEGE_KEY) != null and SiegeSave.read(J.load_text(Dynasty.SIEGE_KEY)).get("askOmen") == true)
	OmenPage.show(play)
	var won: String = Prizes.relic_offer(d)[1]
	await press(Spoils.HEIR[won].name, play.sheet)
	ok("a tap chooses the relic", d.omens.relics == [won] and d.omens.carry == [won] and Prizes.relic_offer(d).is_empty())
	ok("then come the Omens, the unfinished one first", button("Cold Feet", play.sheet) != null and button("0/5 marks", play.sheet) != null)
	ok("Begin waits for a choice", button("Begin", play.sheet).disabled)
	await press("Cold Feet", play.sheet)
	await press("Begin", play.sheet)
	ok("Begin starts the siege with the Omen and the relic",
		play.s.get("omen") == "feet" and play.s.sp.heirs == [won] and not play.s.get("askOmen")
		and button("Choose an Omen", play.sheet) == null)
	play.start_siege()
	OmenPage.show(play)
	await press("No Omen", play.sheet)
	ok("No Omen starts without one, with the relic", play.s.get("omen", "") == "" and play.s.sp.heirs == [won] and not play.s.get("askOmen"))
	await _omen_row(c)
	d.sieges = was[0]; d.omens = was[1]
	play.start_siege()
	c.open("home")


## Outside a siege: the castle shows the last Omen, and a tap shows how far all of them are.
func _omen_row(c: Castle) -> void:
	d.omens.marks = { "feet": 2.0, "toy": 5.0, "twins": 1.0 }
	ok("the last Omen comes first, finished ones last", Prizes.met(d) == ["feet", "twins", "toy"])
	play.start_siege(false, "feet", false)
	play.s.begun = true
	play.s.still = true
	play.s.sp.picks.clear()
	play.sheet.close()
	play.s.dealt = Prizes.needs(d, 2) * 0.5
	var left := OmenPage.left(d, play.s)
	await wait()
	play.hud.queue_redraw()
	await wait()
	await tap(play.hud.zone("omen").get_center())
	ok("a tap on the Omen says how much damage is left", says(left, play.tip))
	play.tip.close()
	c.open("home")
	await wait()
	ok("the castle names the last Omen", says("Cold Feet", c))
	await tap(c._page.get_node("OmenRow"))
	ok("its row leads to all Omens", c.tab == "book" and c.pages.book.part == "omens" and says("2/5 marks", c) and says("5/5 marks", c)
		and says(left, c) and says("Not chosen yet", c))
	c.close()


func _row(book: BookPage, keys: Array) -> Control:
	var r := book._reward(keys)
	r.queue_free()
	return r
