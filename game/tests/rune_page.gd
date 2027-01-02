extends "res://tests/kit_app.gd"
## Runes under a finger: making them in the Laboratory, putting them on a card and off again, and what a card with one looks like and asks.

const CASES := [["Rockfall", "Gemini"], ["Archer Loft", "Flamma"], ["Inferno", "Debitum"]]

var c: Castle
var t: RuneTable


func stone(id: String, inside: Node) -> Button:
	var all := all_seen("Button", inside).filter(func(b): return b.get_meta("rune", "") == id)
	return all[-1] if all else null  # the lowest: on the pages those are the ones to choose


func total() -> float:
	return d.meta.runes.values().reduce(func(a, b): return a + b, 0.0)


func none(what: String, bad: Array, of := 1) -> void: ok("%s: %s" % [what, str(bad.slice(0, 12))], of > 0 and bad.is_empty())


func go() -> void:
	await start_calm()
	c = castle
	t = c.pages.lab.runes
	d.level = 24.0; d.sieges = 6.0; d.meta.realms = 4.0
	for x in Meta.pool(d.meta): d.meta.owned[x.name] = 3.0
	for k in ["deck", "ranks", "shop", "skills", "research"]: Dynasty.learn(d, k)
	pictures()
	await opens()
	await makes()
	await wears()
	await off()
	fits()
	battle()


func pictures() -> void:
	none("every rune has its stone", Runes.all().filter(func(r): return Art.rune(r.name) == null).map(func(r): return r.name))
	none("every rune says what it goes on", Runes.all().filter(func(r): return not RuneTable.GOES.has(r.on) and not r.on in ["Water", "Fire", "Earth"]).map(
		func(r): return r.name))


func opens() -> void:
	c.open("lab")
	await wait()
	ok("without a card of rank 3 there are no runes yet", not Runebook.is_open(d.meta))
	for one in CASES: d.meta.ranks[one[0]] = 3.0
	ok("the first card of rank 3 opens them", Runebook.is_open(d.meta))


func makes() -> void:
	d.meta.shards = Runebook.PRICE
	c.go("lab:runes")
	await press("Random rune")
	var got: float = total()
	ok("Shards buy one rune of level 1", got == 1.0 and d.meta.shards == 0.0 and Runes.of(t.on).level == 1.0)
	await press("Random rune")
	ok("without Shards there is none", total() == 1.0)
	d.meta.runes = { "Aqua": 3.0, "Terra": 3.0 }
	c.changed()
	await reach(stone("Unda", c))
	ok("a tap lays a rune on the table", t.on == "Unda" and says(Runes.of("Unda").gives.left(15), c))
	await press("Combine")
	ok("its parts become the rune", Runebook.loose(d.meta, "Unda") == 1.0 and Runebook.loose(d.meta, "Aqua") == 0.0)
	await press("Combine")
	ok("without the parts nothing happens", Runebook.loose(d.meta, "Unda") == 1.0)
	await reach(stone("Ignis", c))
	await press("Trade 3 for 1")
	ok("three others become the rune the player needs", Runebook.loose(d.meta, "Ignis") == 1.0 and Runebook.loose(d.meta, "Terra") == 0.0)


func wears() -> void:
	d.meta.runes = { "Gemini": 1.0, "Terra": 1.0 }
	c.changed()
	Decks.open(d).cards[0] = "Rockfall"
	await wait()
	await reach(stone("Gemini", c))
	await press("Put on a card")
	var faces := all_seen("CardFace", c.pop).filter(func(f): return f.data.name == "Rockfall")
	ok("the cards that take it are there", faces.size() == 1)
	await reach(faces[0])
	ok("a tap on a card puts the rune on one copy", Runebook.copies(d.meta, "Rockfall@Gemini") == 1.0 and Runebook.copies(d.meta, "Rockfall") == 2.0)
	ok("the card opens and tells it", says("Gemini", c.pop))
	c.pop.close()


func off() -> void:
	c.show_card("Rockfall")
	await wait()
	await tap(stone("Terra", c.pop))
	ok("a loose rune goes on with one tap", Runebook.copies(d.meta, "Rockfall@Terra") == 1.0 and Runebook.loose(d.meta, "Terra") == 0.0)
	var cards: int = Decks.open(d).cards.size()
	await press("Take off", c.pop)
	ok("and comes off for free", Runebook.copies(d.meta, "Rockfall") == 2.0 and Runebook.loose(d.meta, "Terra") == 1.0)
	ok("the deck keeps its size", Decks.open(d).cards.size() == cards)
	c.pop.close()
	c.open("deck")
	await wait()
	ok("the deck page opens with a runed card", not Decks.open(d).cards.is_empty())


## The text of a card and its rune has room on the whole card, for every rune a card can have.
func fits() -> void:
	var s: Dictionary = play.s
	for x in Cards.CARDS: s.ranks[x.name] = 3.0
	s.ranks = s.ranks.duplicate()
	var over := []
	var n := 0
	for x in Cards.CARDS:
		var longest := Runes.all().filter(func(r): return Runes.fits(x.name, r.name))
		if not longest: continue
		longest.sort_custom(func(a, b): return (a.gives + a.pays).length() > (b.gives + b.pays).length())
		for r in longest.slice(0, 5):
			n += 1
			var own := Fx.inst(s, Runes.key(x.name, r.name))
			if CardFace.words_fit(Words.now_text(s, x.name, -1.0, own) + "\n" + RuneStone.line(r.name), 1.0).has("over"): over.append([x.name, r.name])
	none("a whole card has room for its rune", over, n)


# ---------------- in a siege ----------------
func battle() -> void:
	c.hide()
	var s: Dictionary = play.s
	s.padIds = [0.0, 1.0]; s.slots = [null, null]; s.back = [null, null]
	s.hand = ["Archer Loft@Specula", "Rockfall@Debitum", "Rockfall@Debitum"].map(func(k): return Fx.inst(s, k))
	s.deck = ["Moat", "Inferno", "Riptide"].map(func(k): return Fx.inst(s, k))
	s.mana = 5.0
	Flow.begin(s)
	play.drag._build(0, s.hand[0], { "pad": 0.0 })
	ok("Specula asks which card, and the building waits", play.covered() and s.slots[0] == null)
	play._play_ask({ "dig": s.deck[1].uid })
	ok("then the building stands and the card is in the hand", s.slots[0] != null and s.hand.any(func(x): return x.name == "Inferno"))
	ok("mana is foretold", not Flow.mana_ahead(s, 10.0).is_empty())
	CardPlay.play(s, J.find_ix(s.hand, func(x): return x.get("rune") == "Debitum"), -1.0, { "x": 30.0, "y": 50.0 })
	ok("a debt shows: no mana in the crystals, and when it comes again", Flow.mana_ahead(s, 10.0).is_empty()
		and Coming.list(s).any(func(e): return e.id == "rune:debt"))
	var other = J.find(s.hand, func(x): return x.get("rune") == "Debitum")
	ok("the second card says why it waits", "No mana" in Runes.held_up(s, other)[0])
	s.t = s.debtTo
	ok("then it can be played", Runes.held_up(s, other).is_empty())
	own_hands()


## What only the player does: tapping a Trap with Signum, and building where there is no pad yet.
func own_hands() -> void:
	var s: Dictionary = play.s
	var sites: Array = RealmMap.map_of(s.realm).sites
	s.padIds = [float(range(sites.size()).filter(func(i): return sites[i].on)[3])]
	s.ground = ["plain"]
	s.slots = [null]
	s.back = [null]
	s.hand = [Fx.inst(s, "Spike Pit@Signum")]
	s.mana = 20.0
	CardPlay.play(s, 0, 0.0)
	s.back[0].armed = true
	standing(s, Lane.stop_of(s, 0))
	play.refresh()
	var at: Vector2 = play.field.get_global_transform() * play.field.pad_px(0)
	play._on_map(at)
	ok("a tap bursts the Trap, and no page opens", s.back[0].get("shots", 0.0) == 1.0 and not play.covered())
	play._on_map(at)
	ok("while the Trap gets ready a tap opens its page", play.covered())
	play.sheet.close()
	s.hand = [Fx.inst(s, "Archer Loft@Praedium")]
	s.mana = 20.0
	play.refresh()
	var site: float = Pads.brought(s, s.hand[0])[0]
	at = play.field.px(play.field.site_art(int(site)))
	play.drag.pull(s.hand[0].uid, at)
	play.drag.move(at)
	ok("Praedium finds the place under the finger", play.field.pad_aim.get("site", -1.0) == site)
	play.drag.drop(at)
	ok("  and builds there", s.slots.size() == 2 and s.slots[1] != null and not play.field.pad_aim)
	s.hand = [Fx.inst(s, "Rockfall@Telum")]
	s.mana = 20.0
	play.refresh()
	play.drag.pull(s.hand[0].uid, play.field.pad_px(1))
	play.drag.move(play.field.pad_px(1))
	play.drag.drop(play.field.pad_px(1))
	ok("Telum is dropped on a turret like an equip", s.slots[1].equips.size() == 1)
	PadPage.show(play, 1)
	ok("  and lies on its page", play.covered())
	play.sheet.close()
