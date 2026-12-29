extends "res://tests/kit.gd"
## Checks the siege without waves: it waits for the player's call, crystals and cards come with the clock, Danger rises with defeated
## enemies, pads go on the grid and are paid for, and the hand can be swapped and shuffled.


func go() -> void:
	waits()
	clock()
	full_hand()
	danger()
	deck_of_pads()
	for realm in 4: spots(realm)
	for realm in 4: prices(realm)
	ground()
	which_stays()
	hands()


func pass_(s: Dictionary, secs: float) -> void:
	for i in roundi(secs / Num.N.tick):
		Siege.step(s)
		s.fort.hp = s.fort.max


func uids(s: Dictionary) -> Array: return s.hand.map(func(c): return c.uid)


func waits() -> void:
	var s := ready()
	ok("a siege starts with no pads, 3 crystals and 5 cards", s.padIds.is_empty() and s.mana == 3.0 and s.hand.size() == 5 and not s.begun)
	s.mana = 99.0
	s.hand = [Fx.inst(s, "Tidal Volley"), Fx.inst(s, "Archer Loft")]
	ok("no spell before the call", not CardPlay.play(s, 0, -1.0, { "x": 0.5, "y": 50.0 }) and s.hand.size() == 2)
	ok("a pad can go down before the call", Pads.place(s, Pads.open(s)[0]) == 0.0)
	ok("and a building", CardPlay.play(s, 1, 0.0) and not s.begun)
	ok("the call begins it", Flow.begin(s) and s.begun and s.danger == 1.0)
	ok("only once", not Flow.begin(s))


func clock() -> void:
	var s := ready()
	Flow.begin(s)
	s.mana = 0.0
	s.hand = []
	pass_(s, 4.8)
	ok("no crystal before 5 seconds", s.mana == 0.0)
	pass_(s, 0.4)
	ok("one crystal after 5 seconds", s.mana == 1.0 and s.hand.is_empty())
	pass_(s, 5.0)
	ok("two crystals and a card after 10", s.mana == 2.0 and s.hand.size() == 1)
	pass_(s, 50.0)
	ok("crystals stop at their room", s.mana == s.manaMax and s.manaMax == 5.0)
	var rooms := {}
	for i in 60:
		pass_(s, 30.0)
		rooms[s.manaMax] = true
	ok("the room grows one by one up to 10 (%s)" % [rooms.keys()], rooms.keys() == [5.0, 6.0, 7.0, 8.0, 9.0, 10.0])


func full_hand() -> void:
	var s := ready()
	Flow.begin(s)
	while s.hand.size() < s.handMax: s.hand.append(Fx.inst(s, "Archer Loft"))
	pass_(s, 25.0)
	ok("a full hand gets no more", s.hand.size() == s.handMax and s.card == 1.0)
	s.hand.pop_back()
	pass_(s, 0.1)
	ok("the card that waited comes as soon as there is room", s.hand.size() == s.handMax and s.card < 0.1)


func danger() -> void:
	var s := siege()
	s.danger = 4.0
	var need: float = Num.mobs_in(4.0)
	for i in int(need) - 1: Flow.felled(s)
	ok("Danger waits for the last of %d enemies" % need, s.danger == 4.0 and Flow.part(s) > 0.5)
	Flow.felled(s)
	ok("then it rises", s.danger == 5.0 and Flow.part(s) == 0.0)
	s = ready()
	Flow.begin(s)
	pass_(s, 60.0)
	ok("time alone brings no Danger", s.beaten > 0.0 or s.danger == 1.0)


# ---------------- pads ----------------
func deck_of_pads() -> void:
	var s := ready()
	var seen := []
	for i in 8:
		seen.append(Pads.ready(s))
		s.pads.free = 1.0
		Pads.place(s, Pads.sites(s)[0])
	seen.sort()
	ok("the four pad cards come back", seen == ["found", "found", "high", "high", "plain", "plain", "spring", "spring"])
	while Pads.sites(s):
		s.pads.free = 1.0
		Pads.place(s, Pads.sites(s)[0])
	ok("12 pads at most", s.padIds.size() == int(Pads.MOST) and Pads.place(s, 0.0) == -1.0)
	s = ready()
	var was := Pads.ready(s)
	s.mana = 1.0
	ok("no shuffle without 2 crystals", not Pads.shuffle(s) and s.mana == 1.0)
	s.mana = 3.0
	ok("a shuffle costs 2 and brings another pad up", Pads.shuffle(s) and s.mana == 1.0 and Pads.ready(s) != was and s.pads.unused.size() == 4)


func spots(realm: int) -> void:
	var s := ready({ "realm": float(realm) })
	var all: Array = RealmMap.map_of(float(realm)).sites
	while Pads.open(s) and s.padIds.size() < 40: Pads.add(s, Pads.open(s)[0], "plain")
	var close := 1e9
	for i in s.padIds.size(): for j in i: close = minf(close, RealmMap.gap(all[s.padIds[i]].pt, all[s.padIds[j]].pt, Num.N.laneWidth))
	ok("realm %d: %d places, %d pads fit and none touches another (%.1f)" % [realm + 1, all.size(), s.padIds.size(), close],
		s.padIds.size() >= 14 and close >= Pads.APART)
	ok("  places on the road and beside it", all.any(func(x): return x.on) and all.any(func(x): return not x.on))


func prices(realm: int) -> void:
	var s := ready({ "realm": float(realm) })
	s.mana = 9.0
	var held: int = s.hand.size()
	for i in 3: Pads.place(s, Pads.open(s)[0])
	ok("realm %d: three pads are free" % [realm + 1], s.padIds.size() == 3 and s.mana == 9.0 and s.hand.size() == held)
	s.pads.bought = 4.0
	var p := Pads.price(s)
	ok("  then they cost %s" % p.what, p.what == ["mana", "cards", "building", "affinity"][realm] and p.n > 0.0)
	match realm:
		0:
			Pads.place(s, Pads.open(s)[0])
			ok("  crystals are paid", s.mana == 9.0 - p.n)
			s.mana = 0.0
		1:
			var chosen: float = s.hand[-1].uid
			Pads.place(s, Pads.open(s)[0], { "cards": [chosen] })
			ok("  the card you chose is paid", s.hand.size() == held - p.n and not uids(s).has(chosen))
			s.hand = []
		2:
			ok("  no pad without two buildings", Pads.sites(s).is_empty())
			for i in 2: give(s, "Archer Loft", i)
			s.slots[1].lvl = 9.0
			Pads.place(s, Pads.open(s)[0])
			ok("  only a building that is strong enough pays", s.slots[1] == null and s.slots[0] != null and s.padIds.size() == 4)
		3:
			s.affEl = "Water"
			s.aff = p.n + 1.0
			Pads.place(s, Pads.open(s)[0])
			ok("  Affinity is paid", near(s.aff, 1.0) and s.padIds.size() == 4)
	ok("  what you can't pay you can't place", Pads.sites(s).is_empty() and Pads.place(s, Pads.open(s)[0]) == -1.0)


func ground() -> void:
	var s := ready()
	var sites: Array = RealmMap.map_of(0.0).sites
	for kind in ["plain", "found", "high", "spring", "kiln", "root", "vein"]:
		Pads.add(s, Pads.open(s).filter(func(i): return sites[i].on)[0], kind)
	ok("a Spring makes room for a crystal", s.manaMax == 6.0)
	for i in 7: give(s, "Archer Loft", i)
	ok("a Foundation gives a level", s.slots[1].lvl == 2.0 and s.slots[0].lvl == 1.0)
	ok("High Ground reaches farther", near(Reach.reach_at(s, 2), Reach.reach_at(s, 0) * Pads.HIGH))
	ok("a Kiln starts with Growth", s.slots[4].grow == Pads.KILN)
	var was: float = s.slots[5].get("grow", 0.0)
	Pads.grows(s)
	ok("a Rootbed makes it grow, nothing else does", s.slots[5].grow == was + 1.0 and s.slots[0].get("grow", 0.0) == 0.0)
	s.affEl = "Water"
	var aff: float = s.aff
	Pads.beat(s)
	ok("a Vein gives Affinity with a card", s.aff == aff + Pads.VEIN)


func which_stays() -> void:
	for keep in [false, true]:
		var s := siege()
		give(s, "Archer Loft", 0)
		s.slots[0].lvl = 3.0
		give(s, "Iron Sights", 0)
		s.discard = []
		s.hand = [Fx.inst(s, "Spray Tower")]
		s.mana = 99.0
		CardPlay.play(s, 0, 0.0, null, { "keep": keep })
		var stays: String = "Archer Loft" if keep else "Spray Tower"
		ok("%s stays, one level higher and with its equips" % stays,
			s.slots[0].card.name == stays and s.slots[0].lvl == 4.0 and s.slots[0].equips.size() == 1)
		ok("  the other card is used, not lost", s.discard.map(func(c): return c.name) == ["Spray Tower" if keep else "Archer Loft"])


# ---------------- the hand ----------------
func hands() -> void:
	var s := ready()
	Flow.begin(s)
	s.swap = true
	var gone: float = s.hand[1].uid
	ok("a card is swapped for another", Piles.swap(s, 1) and s.hand.size() == 5 and not uids(s).has(gone) and s.discard[-1].uid == gone)
	ok("once", not Piles.swap(s, 0))
	s.mana = 0.0
	pass_(s, 10.2)
	ok("again with the next card", s.swap)
	var held := uids(s)
	s.mana = 1.0
	ok("no new hand without 2 crystals", not Piles.reshuffle(s) and uids(s) == held)
	s.mana = 2.0
	var all: int = s.hand.size() + s.deck.size() + s.discard.size()
	ok("a new hand costs 2", Piles.reshuffle(s) and s.mana == 0.0 and s.hand.size() == held.size() and uids(s) != held)
	ok("and no card is lost", s.hand.size() + s.deck.size() + s.discard.size() == all)
