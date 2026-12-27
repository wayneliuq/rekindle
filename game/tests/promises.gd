extends "res://tests/kit.gd"
## What the texts of deeds, relics, heroes and cards promise is what the rules do, and what the data names, the rules know.


func go() -> void:
	surges()
	offers()
	winding()
	cure()
	clock()
	later()
	useful()
	tempers()
	alone()
	bot_burns()


func surges() -> void:
	for el in ["Water", "Fire"]:
		var s := bench()
		Mana.set_element(s, el)
		Mana.gain_affinity(s, 20.0)
		ok("2 %s Surges count for the deed" % el, s.led.get("perk", 0.0) == 2.0)
	var s := bench()
	Mana.set_element(s, "Earth")
	Mana.gain_affinity(s, 10.0)
	ok("an Earth Surge has a count of its own", not s.led.has("perk") and s.led.harvest == 1.0)


## Picks can wait together: what one of them offers, the next can't offer again, or the second would do nothing.
func offers() -> void:
	var relic := 0
	var temper := 0
	for seed_ in 40:
		var s := siege({ "seed": float(seed_ + 1), "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "cards": true, "noDraft": true,
			"heirs": Spoils.HEIR.keys().slice(0, 8), "pool": Cards.cards_in(1.0).map(func(c): return c.name), "owned": {} }]) })
		for k in 2: Spoils.offer_spoils(s, "hoard")
		var ids: Array = s.sp.picks.map(func(p): return p.offers.map(func(o): return o.id)).reduce(func(a, b): return a + b)
		if J.once(ids).size() != ids.size(): relic += 1
		s.sp.picks = []
		for k in 3: Spoils.offer_spoils(s, "boss", 10.0)
		var names := []
		for p in s.sp.picks: for o in p.offers: if o.t == "temper": names.append(o.name)
		if J.once(names).size() != names.size(): temper += 1
	ok("two waiting picks never offer the same relic (%d of 40 did)" % relic, relic == 0)
	ok("nor to Temper the same card (%d of 40 did)" % temper, temper == 0)


## Cold Snap freezes the last enemy near a Powder Store: the blast kills it, and nobody is left for the engine to pull.
func winding() -> void:
	var s := bench()
	Mana.set_element(s, "Water")
	var i := put_best(s, "Winding Engine")
	var p := trap(s, "Powder Store")
	s.aff = 6.0
	var e := standing(s, beside(s, p), 1, { "hp": 1.0, "max": 1.0 })
	s.slots[i].clock = 60.0
	s.snaps = 1.0
	Frost.tick(s, 0.05)
	ok("the blast killed the last enemy", e[0].dead)
	ok("and a Winding Engine with nothing to pull spends nothing", not s.led.has("delve"))


func cure() -> void:
	var s := led("linnet")
	var e := standing(s, 20.0, 1, { "boss": "Drownmother" })
	Heroes.tick(s, 0.05)
	ok("Kill or Cure gives Soak, Burn and Thorns 5", ["soak", "burn", "thorns"].all(func(k): return Hurt.stacks(s, e[0], k) >= 5.0))
	ok("and no Chill, which would freeze the boss and put out the Burn", Hurt.stacks(s, e[0], "chill") == 0.0 and not Frost.frozen(s, e[0]))


## A phone's clock can be wrong for a while. Time that was paid isn't paid again.
func clock() -> void:
	var hour := 3600000.0
	var now := 1.8e12
	var d := Dynasty.new_dynasty()
	d.bestCleared = 20.0
	d.lastSeen = now
	Dynasty.accrue(d, now + hour)
	var had: float = d.away.xp
	Dynasty.accrue(d, now - hour)
	Dynasty.accrue(d, now + hour)
	ok("a clock that goes back and forth earns nothing twice", d.away.xp == had)
	var cap := Meta.away_cap_h(d.meta)
	d.lastSeen = now + 9000.0 * hour
	Dynasty.accrue(d, now)
	ok("a clock that was a year ahead stops the income for a day at most", d.lastSeen <= now + cap * hour)
	Dynasty.accrue(d, now + (cap + 1.0) * hour)
	ok("and then it goes on", d.away.xp > had)


## Deeds for what this version doesn't have.
func later() -> void:
	var d := Dynasty.new_dynasty()
	Dynasty.skip_lessons(d)
	d.meta.realms = 4.0
	for id in ["birdwatch", "skip"]:
		ok("%s isn't shown while nothing counts for the deed" % Deeds.DEED[id].name, not Deeds.deed_visible(d, Deeds.DEED[id]))
		d.claim = [id + "#1"]
		ok("but a tier that was won is paid", Deeds.claim_deed(d, id + "#1").shards == 3.0)


## Relics and Tempers are offered only where they do something.
func useful() -> void:
	var s := bench({ "deck": ["Drowning Pull", "Tidewash", "Undercurrent", "Pyre Engine", "Archer Loft"] })
	ok("no Undertow Chain for cards that need Drag and don't give any", not Spoils.works(s, "chain"))
	ok("no Ember Locket for cards that need Burn", not Spoils.works(s, "locket"))
	for pair in [["Moat", "chain"], ["Ebb", "chain"], ["Fire Trench", "locket"], ["Steam Vent", "locket"], ["Tide Bell", "chain"], ["Ember Coil", "locket"], ["Burn Line", "locket"]]:
		ok("%s for %s" % [Spoils.HEIR[pair[1]].name, pair[0]], Spoils.works(bench({ "deck": [pair[0]] }), pair[1]))


## The rules decide which cards a Temper is offered for, and the screens show which numbers it changes. Both must mean the same cards.
func tempers() -> void:
	Words.boot()
	var wrong := []
	for name in Cards.CARDS.map(func(c): return c.name):
		for rank in [1.0, 2.0, 3.0]:
			var s := bench({ "ranks": { name: rank } })
			if Spoils.gains(s, name) == Words.tempers(s, name).is_empty(): wrong.append("%s %d" % [name, rank])
	ok("a Temper is offered for the cards whose numbers it changes %s" % [wrong.slice(0, 9)], wrong.is_empty())


func bot_burns() -> void:
	var s := bench({ "deck": ["Monsoon", "Tidal Volley", "Archer Loft", "Monsoon"] })
	s.hand = []
	s.deck = ["Tidal Volley", "Monsoon", "Scout's Report"].map(func(n): return Fx.inst(s, n))
	ok("autoplay burns the cheapest spell also beside one that costs X", Spoils.burn_choice(s) == "Scout's Report")


## The rules can be read and run without the screens.
func alone() -> void:
	var screens := RegEx.create_from_string("\\b(Look|Words|Art|Sound|Sheet|Play|Cloud|Store|Prefs)\\.")
	var by := files("res://rules", ".gd").filter(func(file): return screens.search(FileAccess.get_file_as_string(file)) != null)
	ok("no file of the rules names a screen %s" % [by], by.is_empty())
