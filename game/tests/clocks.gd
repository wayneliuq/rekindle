extends "res://tests/kit.gd"
## Checks the siege without waves: it waits for the player's call, crystals and cards come with the clock, elites and bosses
## take turns, enemies get stronger with time, lives are whole, pads go on the grid and are paid for, and the hand can be swapped and shuffled.


func go() -> void:
	waits()
	clock()
	full_hand()
	danger()
	hurries()
	deck_of_pads()
	for realm in 4: spots(realm)
	for realm in 4: prices(realm)
	ground()
	which_stays()
	big_ones()
	whole_lives()
	pulls()
	resists()
	archers()
	stuns()
	moat()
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
	var less: Dictionary = s.duplicate(true)
	less.handMax -= 3.0
	for it in [[s, 1], [less, 4]]:
		ok("the deck says that %d must go" % it[1], Piles.over(it[0]) == it[1])
		for i in it[1] - 1: it[0].hand.pop_back()
		ok("no card comes with one less gone", Piles.draw_one(it[0]) == null)
		it[0].hand.pop_back()
		ok("and one comes after that", Piles.over(it[0]) == 0 and Piles.draw_one(it[0]) != null and Piles.over(it[0]) == 1)
	s.hand.pop_back()
	pass_(s, 0.1)
	ok("the card that waited comes as soon as there is room", s.hand.size() == s.handMax and s.card < 0.1)


## Enemies get stronger with time alone, whatever the player beats.
func danger() -> void:
	var s := ready()
	Flow.begin(s)
	var step: float = Num.of_realm("riseS", s.realm)
	pass_(s, step - 0.5)
	ok("the enemies are as strong as at first", s.danger == 1.0)
	pass_(s, 1.0)
	ok("they get stronger every %s s" % step, s.danger == 2.0)
	ok("the time survived is what the clock says", absf(Flow.lived(s) - step - 0.5) < 0.2 and Flow.clock(605.4) == "10:05")


## With nobody near, the siege's clock runs faster and faster; the first enemy past the first quarter of the road puts it back.
func hurries() -> void:
	var s := ready()
	Flow.begin(s)
	var alone := func(secs: float):
		for i in roundi(secs / Num.N.tick):
			s.enemies.clear()
			s.queue.clear()
			Siege.step(s)
	alone.call(Num.N.calmFrom - 1.0)
	ok("the clock waits before it runs faster", s.haste == 1.0 and s.hurried == 0.0)
	alone.call(120.0)
	ok("then it runs as fast as it can (%s×)" % s.haste, s.haste == Num.N.hasteMost)
	ok("and that time counts as survived", absf(Flow.lived(s) - s.t - s.hurried) < 0.1 and s.hurried > 120.0)
	ok("enemies are as strong as the clock says", absf(s.danger - 1.0 - Flow.lived(s) / Num.of_realm("riseS", s.realm)) < 1.1)
	standing(s, Num.N.calmNear - 5.0)
	Siege.step(s)
	ok("a threat puts it back at once", s.haste == 1.0)


# ---------------- elites and bosses ----------------
func big_ones() -> void:
	var s := ready()
	s.fort.max = 1000.0
	s.fort.hp = 1000.0
	Flow.begin(s)
	ok("an elite is the first to come", not Waves.boss_next(s) and Waves.big_in(s) == Num.N.bigS)
	pass_(s, Num.N.bigS + 0.2)
	var e: Variant = Waves.big_one(s)
	ok("by the clock", e != null and e.elite and Waves.big_in(s) == 0.0)
	pass_(s, 5.0)
	ok("no countdown runs while it is here", Waves.big_in(s) == 0.0 and Waves.big_part(s) == 1.0)
	Hurt.kill(s, e)
	pass_(s, 0.1)
	ok("the next one begins when it is beaten", Waves.boss_next(s) and Waves.big_in(s) == Num.N.bigS)
	pass_(s, Num.N.bigS + 0.2)
	var b: Variant = Waves.big_one(s)
	ok("it was announced 30 s ahead, once", s.fx.filter(func(x): return x.e == "boss_soon").map(func(x): return [x.name, x.left]) == [[b.boss, 30.0]])
	ok("then a boss", b != null and b.boss == Lane.boss_at(s.realm, 10.0).name)
	s.fort.shield = 0.0
	var lives: float = s.fort.hp
	Enemies._through(s, b)
	ok("through the gate it takes %s lives" % Num.N.leakBoss, s.fort.hp == lives - Num.N.leakBoss and s.sp.won.is_empty())
	pass_(s, 0.1)
	ok("and the same boss comes again", s.bossAt == 10.0)
	s.comesAt = s.t
	pass_(s, 0.1)
	Hurt.kill(s, Waves.big_one(s))
	pass_(s, 0.1)
	ok("after another elite", s.bossAt == 10.0 and Waves.boss_next(s))
	s.comesAt = s.t
	pass_(s, 0.1)
	b = Waves.big_one(s)
	ok("whole again", b.boss == Lane.boss_at(s.realm, 10.0).name and b.hp == b.max)
	Hurt.kill(s, b)
	pass_(s, 0.1)
	ok("once it is beaten the next boss is another", s.bossAt == 20.0)
	ok("the fifth is the realm's", Lane.boss_at(s.realm, Fx.REALM_LEN).name == Lane.REALM_BOSS[int(s.realm)])


## Lives are whole: what is less than one adds up.
func whole_lives() -> void:
	for lvl in [1.0, 40.0]: ok("20 lives at level %d" % lvl, siege({ "level": lvl }).fort.max == 20.0)
	var s := siege()
	Enemies._through(s, foes(s, [{ "y": 1.0 }])[0])
	ok("an enemy takes 1", s.fort.hp == 19.0)
	for i in 3: Enemies._through(s, foes(s, [{ "shard": true }])[0])
	Enemies._through(s, foes(s, [{ "shard": true }])[0])
	ok("four Shardlings take 1", s.fort.hp == 18.0)
	Enemies._through(s, foes(s, [{ "elite": true }])[0])
	ok("an elite 2", s.fort.hp == 16.0)
	Hurt.gain_lives(s, 0.5)
	Hurt.gain_lives(s, 0.5)
	ok("two halves give 1 back", s.fort.hp == 17.0)
	s.fort.shield = 1.0
	Enemies._through(s, foes(s, [{ "elite": true }])[0])
	ok("a Shield goes first", s.fort.hp == 16.0 and s.fort.shield == 0.0)


## Nobody is held on the road for ever: each stun, freeze or pull is followed by a longer rest.
func pulls() -> void:
	var s := bench()
	var e: Dictionary = standing(s, 20.0)[0]
	Hurt.apply(s, e, "undertow", 1.0, 1.0)
	ok("a pull brings an enemy back by %s%%" % Num.N.undertowPer, is_equal_approx(e.y, 20.0 + Num.N.undertowPer))
	var at := [s.t]
	for i in roundi(60.0 / Num.N.tick):
		var was: float = e.holds
		Hurt.apply(s, e, "undertow", 1.0, 1.0)
		if e.holds > was: at.append(s.t)
		run(s, Num.N.tick)
	var rests := range(1, at.size()).map(func(k): return roundi(at[k] - at[k - 1]))
	var longer := range(1, rests.size() + 1).map(func(k): return int(Num.N.resistS) * k)
	ok("a Trap that pulls all the time gets hold of it after 3, 6, 9 s and so on (%s)" % [rests], rests == longer and rests.size() >= 4)


## After a freeze or pull an enemy resists them all, and slows, for N.resistS seconds.
func resists() -> void:
	var ways := { "pull": func(s, e): Hurt.apply(s, e, "undertow", 1.0, 5.0),
		"ice": func(s, e): Frost.freeze(s, e, 1.0, true) }
	for first in ways:
		var s := bench()
		var e: Dictionary = standing(s, 50.0)[0]
		ok("%s: an enemy can be held at first" % first, not Lane.resists(s, e))
		ways[first].call(s, e)
		run(s, 1.1)
		for then in ways:
			var y: float = e.y
			var was := Hurt.source(s, "spell:Stopped Clock")
			Hurt.apply(s, e, "drag", 9.0, 7.0, 99.0)
			ways[then].call(s, e)
			s.cast = was
			ok("%s: then it resists %s, even from a spell" % [first, then], not Hurt.held(s, e) and e.y == y and Hurt.slow(s, e) == 1.0)
		ok("%s: a spell that fails says so" % first, s.fx.any(func(ev): return ev.e == "resist" and ev.id == e.id))
		run(s, Num.N.resistS)
		ok("%s: after %s s it doesn't" % [first, J.s(Num.N.resistS)], not Lane.resists(s, e) and Hurt.slow(s, e) < 0.5)
	var s := bench()
	var e: Dictionary = standing(s, 50.0)[0]
	Hurt.apply_on(s, e, { "undertow": 1.0, "stun": 2.0, "drag": 2.0 }, 5.0)
	ok("what comes with one hit all works", e.y > 50.0 and Hurt.held(s, e) and Hurt.slow(s, e) < 1.0)
	s = bench()
	var two := walking(s, 60.0, 3)
	two[1].y = 58.0
	two[2].y = 90.0
	Frost.freeze(s, two[1], 2.0, true)
	run(s, 1.0)
	ok("ice holds up those behind it", Frost.stuck(s, two[0]) and two[0].y > two[1].y)
	run(s, 1.2)
	var third: Dictionary = two[2]
	third.y = two[0].y - 3.0
	Frost.freeze(s, third, 9.0, true)
	run(s, 1.5)
	ok("then they walk past the next ice", Frost.frozen(s, third) and two[0].y < third.y)
	var b: Dictionary = standing(s, 90.0, 1, { "boss": "Skerrow" })[0]
	Lane.hold(s, b, 0.0)
	Hurt.apply(s, b, "stun", 8.0, -45.0)
	ok("a boss still trips over its own dash", Hurt.held(s, b))


## Stuns always work, but don't stack: one that comes too early neither adds time nor starts the clock again.
func stuns() -> void:
	var s := bench()
	var e: Dictionary = standing(s, 90.0)[0]
	Hurt.apply(s, e, "undertow", 1.0, 1.0)
	Hurt.apply(s, e, "stun", 2.0, 5.0)
	ok("a stun works on an enemy that resists", Lane.resists(s, e) and Hurt.held(s, e))
	run(s, 0.5)
	for src in [5.0, 6.0]: Hurt.apply(s, e, "stun", 2.0, src)
	run(s, 0.6)
	ok("more stuns don't make it longer", not Hurt.held(s, e))
	Hurt.apply(s, e, "stun", 2.0, 5.0)
	ok("then it can be stunned again at once", Hurt.held(s, e))
	s = bench()
	e = standing(s, 90.0)[0]
	Hurt.apply(s, e, "stun", 2.0, 5.0)
	ok("a stun doesn't make an enemy resist", not Lane.resists(s, e))
	Frost.freeze(s, e, 5.0, true)
	Hurt.apply(s, e, "stun", 20.0, 5.0)
	ok("a stun does nothing to a frozen enemy", Hurt.stacks(s, e, "stun") == 2.0)


## An archer that was frozen has not walked on yet: ice doesn't use up its time to.
func archers() -> void:
	var s := bench()
	var e: Dictionary = walking(s, 60.0)[0]
	e.goOn = s.t + 1.0
	Frost.freeze(s, e, 5.0, true)
	run(s, 5.0)
	ok("ice doesn't use up the time an archer walks on (%.1f)" % (e.goOn - s.t), e.goOn - s.t > 0.8)


## A Moat's Drag stays as it is; its damage grows with its level.
func moat() -> void:
	var s := bench()
	var pad := free_site(s, "Moat")
	give(s, "Moat", pad)
	var one := Reach.fort_hits(s, s.back[pad])
	s.back[pad].lvl = 12.0
	var twelve := Reach.fort_hits(s, s.back[pad])
	ok("a Moat at level 12 has Drag %s as at level 1, and more damage" % one.on.drag, one.on.drag == 3.0 and twelve.on.drag == 3.0 and twelve.dps > one.dps)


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
	var s := siege()
	give(s, "Archer Loft", 0)
	s.slots[0].lvl = 3.0
	give(s, "Iron Sights", 0)
	s.mana = 99.0
	s.hand = [Fx.inst(s, "Archer Loft")]
	CardPlay.play(s, 0, 0.0)
	ok("  and the card itself goes to the discard pile at once", s.discard.map(func(c): return c.name).has("Archer Loft"))
	var pile: int = s.discard.size()
	ok("the same card makes it a level higher", s.slots[0].lvl == 4.0 and s.slots[0].equips.size() == 1)
	s.hand = [Fx.inst(s, "Water Cannon")]
	CardPlay.play(s, 0, 0.0)
	ok("another takes its place at level 1 and keeps its equips",
		s.slots[0].card.name == "Water Cannon" and s.slots[0].lvl == 1.0 and s.slots[0].equips.size() == 1)
	ok("  no card is lost and none is doubled: only the new one joins the pile", s.discard.size() == pile + 1)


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
