extends SceneTree
## Checks the evolutions: every card's two forms do something, a building takes one at level 3 and keeps levelling, its cards go
## back as they were, the fortress keeps its health, and a saved castle comes back the same.
##   godot --headless --path game -s tests/evolve.gd

var bad := 0
var stood := 0


func ok(what: String, yes: bool) -> void:
	if not yes:
		bad += 1
		print("WRONG ", what)


func _init() -> void:
	J.boot()
	names()
	for base in Evo.FORMS:
		for which in 2:
			form(base, which)
	seeds()
	walls()
	recordings()
	ok("most stand to the end (%d)" % stood, stood > 100)
	print("evolve: %d forms, %d WRONG" % [Evo._base.size(), bad])
	quit(1 if bad else 0)


func siege(ranks := {}) -> Dictionary:
	var s := Siege.new_siege({ "seed": 5.0, "level": 20.0, "startWave": 1.0, "deck": Cards.STARTER_DECK, "hero": false, "autoplay": false, "ranks": ranks, "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) })
	s.hand = []
	s.deck = []
	return s


## Plays a card of this name from the hand on a pad (-1: the first it fits on). Returns the pad.
func put(s: Dictionary, name: String, pad := -1) -> int:
	for i in ([pad] if pad >= 0 else range(s.slots.size())):
		if pad < 0 and (s.slots[i] != null or s.back[i] != null): continue
		s.hand = [Siege.inst(s, name)]
		s.mana = 20.0
		if Siege.play(s, 0, float(i)): return i
	return -1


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
		if c.get("form") or Cards.FX[name].get("sow") or c.type in ["Spell", "Equip"]: continue
		ok("%s has two forms" % name, Evo.forms(name).size() == 2)
	ok("two names for each, all different", Evo._base.size() == Evo.FORMS.size() * 2)
	for name in Evo._base: ok("%s is no other thing's name" % name, not data.contains('"%s"' % name))


func form(base: String, which: int) -> void:
	var name: String = Evo.forms(base)[which].name
	for rank in 3: ok("%s differs from %s at rank %d" % [name, base, rank + 1], str(Cards.RANKED[name][rank]) != str(Cards.RANKED[base][rank]))
	var s := siege({ base: 2.0 })
	var pad := put(s, base)
	ok("%s can be built" % base, pad >= 0)
	if pad < 0: return
	for i in 2: put(s, base, pad)
	var on := at(s, pad)
	ok("%s waits at level 3" % base, on.lvl == 3.0 and Evo.ready(on) and Evo.waiting(s) == [pad])
	var saved = Siege.load_siege(Siege.save_siege(s))
	ok("%s still waits after a save" % base, Evo.waiting(saved) == [pad])
	var shown = Evo.as_form(s, pad, which, func(): return Words.chips(s, name, pad))
	ok("looking at %s changes nothing" % name, at(s, pad) == on and on.card.name == base)
	ok("%s evolves once" % name, Evo.evolve(s, pad, which) and not Evo.evolve(s, pad, which) and on.card.name == name)
	ok("%s was shown with the numbers it has" % name, str(shown) == str(Words.chips(s, name, pad)))
	ok("%s keeps its rank" % name, Siege.fx_of(s, name) == Cards.RANKED[name][1])
	ok("%s keeps its picture" % name, Art.card(name) == Art.card(base))
	put(s, base, pad)
	ok("%s goes on levelling" % name, on.lvl == 4.0 and on.card.name == name and Siege.levels_up(s, base, pad))
	ok("%s shows its text" % name, Words.now_text(s, name, pad).ends_with("Evolved: " + Evo.forms(base)[which].say))
	for i in 6:
		Siege.call_wave(s)
		for t in 60: Siege.step(s)
	if J.nn(s.slots[pad], s.back[pad]) != on: return  # it fell or crumbled by itself
	stood += 1
	saved = Siege.load_siege(Siege.save_siege(s))
	ok("%s is itself after a save" % name, at(saved, pad).card.name == name and str(Words.chips(saved, name, pad)) == str(Words.chips(s, name, pad)))
	s.discard = []
	s.hand = []
	if s.slots[pad] != null: Siege.clear_tower(s, pad)
	else: Siege.clear_fort(s, pad)
	var back := piles(s).filter(func(n): return n == base).size()
	ok("%s goes back as 4 %s (%d)" % [name, base, back], back == 4 and not piles(s).has(name))


## A Seed evolves as the turret it grew into, and another Seed levels that turret.
func seeds() -> void:
	for seed_name in ["Bramble Seed", "Thistle Seed", "Oak Seed"]:
		var s := siege()
		var pad := put(s, seed_name)
		s.wave += 9.0
		Siege.sprout(s, pad)
		var grown: String = at(s, pad).card.name
		for i in 2: put(s, seed_name, pad)
		ok("%s levels its %s" % [seed_name, grown], at(s, pad).lvl == 3.0 and at(s, pad).card.name == grown)
		ok("%s evolves" % grown, Evo.evolve(s, pad, 0) and at(s, pad).card.name == Evo.forms(grown)[0].name)
		put(s, seed_name, pad)
		ok("%s levels the form too" % seed_name, at(s, pad).lvl == 4.0)
		s.hand = []
		Siege.clear_tower(s, pad)
		ok("%s goes back as Seeds" % grown, piles(s).count(seed_name) == 4)


## What a wall gives the fortress is taken back whole, whatever form it has.
func walls() -> void:
	for base in ["Stone Wall", "Thorn Hedge"]:
		for which in 2:
			var s := siege()
			var whole: float = s.fort["max"]
			var pad := put(s, base)
			Siege.activate_pad(s, pad)
			for i in 2: put(s, base, pad)
			Evo.evolve(s, pad, which)
			ok("%s: the fortress is not hurt" % at(s, pad).card.name, s.fort.hp == s.fort["max"] and s.fort["max"] >= whole)
			put(s, base, pad)
			Siege.clear_fort(s, pad)
			ok("%s leaves the fortress as it was" % base, is_equal_approx(s.fort["max"], whole))


## The recordings of the web game have neither forms nor levels past 4.
func recordings() -> void:
	var s := siege()
	var pad := put(s, "Spray Tower")
	Siege.one_pace = true
	for i in 5: put(s, "Spray Tower", pad)
	ok("a recording stops at level 4", at(s, pad).lvl == 4.0 and Evo.waiting(s).is_empty())
	Siege.one_pace = false
	for i in 5: put(s, "Spray Tower", pad)
	ok("the game does not", at(s, pad).lvl == 9.0)
