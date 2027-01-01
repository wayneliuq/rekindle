extends "res://tests/kit.gd"
## Players who own, play or have built cards that left the game: nothing they had is lost.


func go() -> void:
	names()
	castle()
	siege_goes_on()
	old_saves()
	still_falling()


func names() -> void:
	var olds: Array = J.vals(Moved.OLD).reduce(func(a, b): return a + b, [])
	ok("%d cards left" % olds.size(), olds.size() == 98 and J.once(olds).size() == 98)
	ok("none is still a card", not olds.any(func(n): return Cards.CARD.has(n)))
	ok("each has one that takes over", J.keys(Moved.OLD).all(func(n): return Cards.CARD.has(n) and not Cards.CARD[n].get("token")))
	ok("so has each form", J.vals(Moved.FORMS).all(func(two): return two.all(func(n): return Cards.CARD.has(Moved.now(n)))))


func castle() -> void:
	var d := Dynasty.new_dynasty()
	var m: Dictionary = d.meta
	m.owned = { "Spray Tower": 3.0, "Water Cannon": 2.0, "Squall": 1.0, "Riptide": 3.0, "Moat": 3.0, "Undertow": 3.0, "Archer Loft": 3.0,
		"Trebuchet": 3.0, "Stone Wall": 3.0, "Spike Pit": 3.0, "Tide Lens": 3.0, "Iron Sights": 3.0, "Tide Pool": 3.0, "Mason's Repair": 3.0,
		"Floodgate": 3.0, "Scout's Report": 3.0, "Tidal Volley": 3.0, "Rain of Arrows": 3.0 }
	m.ranks = { "Spray Tower": 3.0, "Water Cannon": 2.0, "Squall": 2.0 }
	m.shards = 0.0
	var deck: Array = []
	for n in m.owned: for i in mini(3, m.owned[n]): if deck.size() < 40: deck.append(n)
	ok("a deck of 40", deck.size() == 40)
	m.deck = deck
	m.decks = [{ "name": "Mine", "hero": "tallow", "cards": deck.duplicate(), "kits": { "tallow": ["Squall", "Riptide"] } }]
	d = Dynasty.load_dynasty(J.json(d))
	m = d.meta
	ok("the copies are the new card's", m.owned["Water Cannon"] == 3.0 and m.owned["Spring Tide"] == 1.0 and not m.owned.has("Spray Tower"))
	ok("with the higher rank", m.ranks["Water Cannon"] == 3.0 and m.ranks["Spring Tide"] == 2.0)
	var back: Dictionary = Meta.rank_cost("Water Cannon", 2.0)
	ok("two copies too many and the lower rank are paid out (%s)" % m.shards, m.shards == back.shards + 2.0 * Meta.shards_for(m, "Water Cannon"))
	for cards in [m.deck, m.decks[0].cards]:
		ok("the deck is whole again", cards.size() == 40 and not Meta.deck_problems(m, cards) and not cards.has("Spray Tower"))
	ok("the hero takes the new card along", m.decks[0].kits.tallow == ["Spring Tide", "Riptide"])
	var again := Dynasty.load_dynasty(J.json(d))
	ok("a second time changes nothing", again.meta.owned == m.owned and again.meta.shards == m.shards)
	var code := Decks.read(d, "RK1.tallow.spray_tower-2.riptide-1")
	ok("an old deck code still works", code.cards == ["Water Cannon", "Water Cannon", "Riptide"])


func siege_goes_on() -> void:
	var s := bench()
	var pad := put_best(s, "Water Cannon")
	var wall := put_best(s, "Stone Wall")
	var fire := put_best(s, "Watch Fire")
	Board.attach(s, s.slots[pad], Fx.inst(s, "Iron Sights"), 0.0)
	Board.attach(s, s.slots[pad], Fx.inst(s, "Tide Lens"), 0.0)
	var text := SiegeSave.write(s)
	for two in [["Water Cannon", "Kraken's Grasp"], ["Stone Wall", "Signal Pyre"], ["Watch Fire", "Mantlet"], ["Iron Sights", "Snow Chains"]]:
		text = text.replace('"%s"' % two[0], '"%s"' % two[1])
	s = SiegeSave.read(text)
	ok("an evolved turret is the new card", s.slots[pad].card.name == "Water Cannon")
	ok("a building whose card is a spell now is in the discard pile", s.back[wall] == null and s.discard.any(func(c): return c.name == "Fan the Flames"))
	ok("so is a Monument", s.back[fire] == null and s.discard.any(func(c): return c.name == "Mason's Repair"))
	ok("and an equip that is a turret now", s.slots[pad].equips.size() == 1 and s.discard.any(func(c): return c.name == "Pick Thrower"))
	run(s, 5.0)
	ok("the siege goes on", not s.over)


## The sieges and castles saved by build 40, with whatever cards they have.
func old_saves() -> void:
	for f in files("res://tests/data/build40", ".json"):
		var text := FileAccess.get_file_as_string(f)
		if f.contains("dynasty"):
			var d := Dynasty.load_dynasty(text)
			ok(f.get_file() + ": only cards of now", J.keys(d.meta.owned).all(func(n): return Moved.now(n) == n) and not Meta.deck_problems(d.meta,
				d.meta.deck))
			continue
		var s = SiegeSave.read(text)
		if not ok(f.get_file() + " loads", s != null): continue
		for on in s.slots + s.back: if on != null: ok("  %s stands" % on.card.name, Cards.FX.has(on.card.name))
		s.begun = true
		run(s, 20.0)


## An aimed damage spell still hits where it landed after the siege was saved and read back.
func still_falling() -> void:
	var s := Siege.new_siege({ "seed": 5.0, "level": 9.0, "deck": [], "hero": false })
	for n in ["Tidal Volley", "Monsoon", "Compost"]:
		s.rains.append({ "name": n, "pow": 1.0, "until": 6.0, "dps": 9.0, "front": 3.0, "at": { "x": 0.5, "y": 40.0 }, "r": 20.0 })
	ok("spells that rain or keep hitting are still there, others are not",
		SiegeSave.read(SiegeSave.write(s)).rains.map(func(r): return r.name) == ["Tidal Volley", "Monsoon"])
