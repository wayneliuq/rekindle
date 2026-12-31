extends "res://tests/kit.gd"
## Checks the evolutions: every card's two forms do something, a building takes one at level 5 and keeps levelling, its cards
## are in a pile as they were, the fortress keeps its health, and a saved castle comes back the same.

var stood := 0


func go() -> void:
	quiet = true
	names()
	for base in Evo.FORMS:
		for which in 2:
			form(base, which)
	seeds()
	walls()
	stays()
	past_four()
	ok("most stand to the end (%d)" % stood, stood > 100)


## Plays a card of this name from the hand on a pad (-1: the first it fits on). Returns the pad.
## A siege without cards.
func bare(ranks := {}) -> Dictionary:
	var s := siege({ "ranks": ranks })
	open_pads(s)
	s.hand = []
	s.deck = []
	s.hold = true  # Affinity would give the Assay Tower more levels
	return s


func at(s: Dictionary, pad: int) -> Dictionary:
	return J.nn(s.slots[pad], s.back[pad])


## Every name in a pile or on the map, as they would go back to the deck.
func piles(s: Dictionary) -> Array:
	return J.cat([s.hand, s.deck, s.discard]).map(func(c): return c.name)


func names() -> void:
	var data := ""
	for file in DirAccess.get_files_at("res://data"): if file.ends_with(".json"): data += FileAccess.get_file_as_string("res://data/" + file)
	for name in Cards.CARD:
		var c: Dictionary = Cards.CARD[name]
		if Evo.base(name) != name or Cards.FX[name].get("sow") or c.type in ["Spell", "Equip"]: continue
		ok("%s has two forms" % name, Evo.forms(name).size() == 2)
	var of_forms := Evo._base.keys().filter(func(n): return not Evo.is_deal(n))
	ok("two names for each, all different", of_forms.size() == Evo.FORMS.size() * 2)
	for name in of_forms: ok("%s is no other thing's name" % name, not data.contains('"%s"' % name))


func form(base: String, which: int) -> void:
	var name: String = Evo.forms(base)[which].name
	for rank in 3: ok("%s differs from %s at rank %d" % [name, base, rank + 1], str(Cards.RANKED[name][rank]) != str(Cards.RANKED[base][rank]))
	var s := bare({ base: 2.0 })
	var pad := put(s, base)
	ok("%s can be built" % base, pad >= 0)
	if pad < 0: return
	for i in int(Evo.at) - 1: give(s, base, pad)
	var on := at(s, pad)
	ok("%s waits at level 5" % base, on.lvl == Evo.at and Evo.ready(on) and Evo.waiting(s) == [pad])
	var saved = SiegeSave.read(SiegeSave.write(s))
	ok("%s still waits after a save" % base, Evo.waiting(saved) == [pad])
	var shown = Evo.as_form(s, pad, which, func(): return Words.chips(s, name, pad))
	ok("looking at %s changes nothing" % name, at(s, pad) == on and on.card.name == base)
	ok("%s evolves once" % name, Evo.evolve(s, pad, which) and not Evo.evolve(s, pad, which) and on.card.name == name)
	ok("%s was shown with the numbers it has" % name, str(shown) == str(Words.chips(s, name, pad)))
	ok("%s keeps its rank" % name, Fx.of(s, name) == Cards.RANKED[name][1])
	give(s, base, pad)
	ok("%s goes on levelling" % name, on.lvl == Evo.at + 1.0 and on.card.name == name and CardPlay.levels_up(s, base, pad))
	ok("%s shows its text" % name, Words.now_text(s, name, pad).ends_with("Evolved: " + Words.told(s, name, Evo.forms(base)[which].say)))
	for i in 6:
		call_wave(s)
		for t in 60: Siege.step(s)
	if J.nn(s.slots[pad], s.back[pad]) != on: return  # it fell or crumbled by itself
	stood += 1
	saved = SiegeSave.read(SiegeSave.write(s))
	ok("%s is itself after a save" % name, at(saved, pad).card.name == name and str(Words.chips(saved, name, pad)) == str(Words.chips(s, name, pad)))
	var before := piles(s).count(base)  # every card that built it went on being played
	if s.slots[pad] != null: Board.clear_tower(s, pad)
	else: Board.clear_fort(s, pad)
	ok("%s leaves no card behind, all of %s are in the piles" % [name, base],
		piles(s).count(base) == before and before > int(Evo.at) and not piles(s).has(name))


## A Seed evolves as the turret it grew into, and another Seed levels that turret.
func seeds() -> void:
	for seed_name in ["Thistle Seed", "Oak Seed"]:
		var s := bare()
		var pad := put(s, seed_name)
		s.wave += 9.0
		Board.sprout(s, pad)
		var grown: String = at(s, pad).card.name
		for i in int(Evo.at) - 1: give(s, seed_name, pad)
		ok("%s levels its %s" % [seed_name, grown], at(s, pad).lvl == Evo.at and at(s, pad).card.name == grown)
		ok("%s evolves" % grown, Evo.evolve(s, pad, 0) and at(s, pad).card.name == Evo.forms(grown)[0].name)
		give(s, seed_name, pad)
		ok("%s levels the form too" % seed_name, at(s, pad).lvl == Evo.at + 1.0)
		s.hand = []
		Board.clear_tower(s, pad)
		ok("%s goes back as Seeds" % grown, piles(s).count(seed_name) == int(Evo.at) + 1)


## What a wall gives the fortress is taken back whole, whatever form it has.
func walls() -> void:
	for base in ["Stone Wall", "Thorn Hedge"]:
		for which in 2:
			var s := bare()
			var whole: float = s.fort["max"]
			var pad := put(s, base)
			Board.activate(s, s.back[pad], pad, "armed")
			for i in int(Evo.at) - 1: give(s, base, pad)
			Evo.evolve(s, pad, which)
			ok("%s: the fortress is not hurt" % at(s, pad).card.name, s.fort.hp == s.fort["max"] and s.fort["max"] >= whole)
			give(s, base, pad)
			Board.clear_fort(s, pad)
			ok("%s leaves the fortress as it was" % base, is_equal_approx(s.fort["max"], whole))


## "Don't evolve": no more asking, the levels go on, and its page can still change that.
func stays() -> void:
	for base in ["Water Cannon", "Spike Pit", "Mana Well"]:
		var s := bare()
		var pad := put(s, base)
		for i in int(Evo.at) - 1: give(s, base, pad)
		Evo.stay(s, pad)
		give(s, base, pad)
		var saved = SiegeSave.read(SiegeSave.write(s))
		ok("%s stays as it is and gains levels" % base, at(s, pad).card.name == base and at(s, pad).lvl == Evo.at + 1.0)
		ok("%s asks no more, also after a save" % base, Evo.waiting(s) == [] and Evo.waiting(saved) == [])
		ok("%s can still evolve" % base, Evo.evolve(saved, pad, 1) and at(saved, pad).card.name == Evo.forms(base)[1].name)


func past_four() -> void:
	var s := bare()
	var pad := put(s, "Water Cannon")
	for i in 8: give(s, "Water Cannon", pad)
	ok("levels go on past 4", at(s, pad).lvl == 9.0)
