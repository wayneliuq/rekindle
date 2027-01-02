extends "res://tests/kit.gd"
## What a skip gives: relics and a card with powers of its own. Every power, the refresh, saves, and sieges by the bot.


func ahead(to := 45.0, more := {}) -> Dictionary:
	var deck: Array = more.get("deck", Cards.STARTER_DECK)
	var s := Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "ahead": to, "deck": deck, "hero": false,
		"spoils": { "cards": true, "heirs": Spoils.HEIR.keys(), "dare": false,
		"pool": Cards.cards_in(1.0).map(func(c): return c.name), "owned": {}, "noDraft": false } }, more]))
	return s


## A siege that skipped, with this very card imbued. `powers` need not be among those it was offered.
func with(name: String, powers: Array, to := 45.0) -> Dictionary:
	var s := ahead(to)
	HeadStart.skip_ahead(s, to)
	Imbue.take_relics(s, s.sp.skip.relics.slice(0, s.sp.skip.take))
	s.eff = Effects.fill_eff({})  # no relic changes what is measured
	s.sp.heirs = []
	s.sp.skip.cards = [{ "name": name, "powers": powers }]
	s.sp.skip.pick = powers.size()
	s.sp.skip.x = 2.0
	s.hand = []
	open_pads(s)
	ok("%s can be imbued with %s" % [name, powers], Imbue.imbue(s, 0, powers))
	s.mana = 99.0
	return s


func pads(s: Dictionary, name: String) -> Array:
	return range(s.slots.size()).filter(func(i): return s.slots[i] == null and s.back[i] == null and Lane.fits(s, name, i))


func add(s: Dictionary, name: String) -> int:
	s.hand.append(Fx.inst(s, name))
	return s.hand.size() - 1


func few(s: Dictionary, n := 3) -> Array:
	begin(s)
	return foes(s, range(n).map(func(i): return { "y": 40.0 + i }))


## The siege is called, and its clocks stand still: this test calls the rounds.
func begin(s: Dictionary) -> void:
	if Flow.begin(s): s.still = true


func next_wave(s: Dictionary) -> void:
	begin(s)
	s.queue.clear()
	s.enemies.clear()
	s.hand = s.hand.slice(-3)
	call_wave(s)


func go() -> void:
	choices()
	turrets()
	spells()
	traps()
	saved()
	bots()
	var s := ahead()
	for n in Cards.CARDS: if Imbue.good(s, n.name) and Imbue.kind(s, n.name) == "fort":
		ok("no imbued %s says two times how long" % n.name,
			not "This spell lasts" in Words.now_text(s, n.name, -1.0, { "name": n.name, "fpow": 1.0, "imb": { "p": [], "n": 1.0 } }))


# ---------------- what is offered ----------------
func choices() -> void:
	ok("a longer skip is never weaker (%s at 5, %s at 45, %s at 399)" % [Imbue.strength(5.0), Imbue.strength(45.0), Imbue.strength(399.0)],
		range(5, 400).all(func(to): return Imbue.strength(to) >= maxf(1.3, Imbue.strength(to - 1.0) if to > 5 else 0.0)))
	for row in [[7.0, 1, 1, 2], [28.0, 2, 1, 4], [45.0, 2, 2, 4], [88.0, 3, 3, 4]]:
		var s := ahead(row[0])
		ok("wave %d: the siege opens with a relic to choose" % row[0], s.sp.picks.size() == 1)
		var said := Imbue.relics(s, row[0])
		HeadStart.skip_ahead(s, row[0])
		var w := Imbue.waiting(s)
		ok("wave %d: %d relics, %d powers, three different cards" % [row[0], row[1], row[2]],
			w.take == row[1] and said == row[1] and w.pick == row[2] and w.cards.size() == 3
			and J.once(w.cards.map(func(c): return c.name)).size() == 3)
		ok("the relic of the opening is one of them, so no other page waits", s.sp.picks.is_empty() and not s.sp.owed)
		ok("a turret, a spell and a Trap", w.cards.map(func(c): return Imbue.kind(s, c.name)) == ["turret", "spell", "fort"])
		ok("at most one relic with a price", w.relics.filter(func(id): return J.g(Spoils.HEIR[id], "down")).size() <= 1)
		ok("enough powers for each (%s)" % str(w.cards.map(func(c): return c.powers.size())),
			w.cards.all(func(c): return c.powers.size() >= mini(row[3], 3) and c.powers.size() >= w.pick))
		ok("no card before the relics", not Imbue.imbue(s, 0, w.cards[0].powers.slice(0, w.pick)))
		ok("not too many or few relics", not Imbue.take_relics(s, w.relics.slice(0, w.take + 1)) and not Imbue.take_relics(s, []))
		ok("the relics work", Imbue.take_relics(s, w.relics.slice(0, w.take)) and s.sp.heirs.size() == row[1])
		var had: Array = w.cards.map(func(c): return c.name)
		ok("one refresh, with other cards",
			Imbue.refresh(s) and not w.cards.any(func(c): return c.name in had) and not Imbue.refresh(s) and not Imbue.can_refresh(s))
		ok("only what was offered", not Imbue.imbue(s, 0, ["nothing", "copy", "drag"].slice(0, w.pick)))
		var all: int = s.hand.size() + s.deck.size() + s.discard.size()
		var name: String = w.cards[0].name
		var got: Array = w.cards[0].powers.slice(0, w.pick)
		ok("the card is in the hand", Imbue.imbue(s, 0, got) and s.hand.any(func(c): return c.name == name and c.get("imb")))
		ok("it comes from the deck, and a second copy is one more", s.hand.size() + s.deck.size() + s.discard.size() == all + int("copy" in got))
		ok("nothing else waits", not Imbue.waiting(s))
	var plain := ahead(45.0, { "spoils": null })
	ok("a castle that knows no spoils skips without them", HeadStart.skip_ahead(plain, 45.0) and not Imbue.waiting(plain) and Flow.begin(plain))
	# every card that may come up can use what it is offered
	for realm in Cards.REALMS.size():
		var names: Array = Cards.cards_in(realm + 1.0).map(func(c): return c.name)
		var s := ahead(45.0, { "deck": names, "realm": float(realm) })
		var some := 0
		for n in names:
			if not Imbue.good(s, n): continue
			some += 1
			var can: Array = Imbue.POWER.keys().filter(func(id): return Imbue.fits(s, n, id))
			var c := { "uid": -1.0, "name": n, "fpow": 3.0, "imb": { "p": can, "n": 2.0 } }
			var without := str(Words.chips(s, n)) + Words.now_text(s, n)
			var with_all := str(Words.chips(s, n, -1.0, c)) + Words.now_text(s, n, -1.0, c)
			if can.size() < 3 or without == with_all: ok("%s shows its strength and has powers %s" % [n, can], false)
			if not Imbue.shown.is_empty(): ok("%s leaves nothing behind" % n, false)
		ok("realm %d: %d of %d cards can be imbued" % [realm + 1, some, names.size()], some >= 5)


# ---------------- turrets ----------------
func turrets() -> void:
	var s := with("Archer Loft", ["level"])
	var at: int = pads(s, "Archer Loft")[0]
	var says: Array = Words.chips(s, "Archer Loft", -1.0, s.hand[0])
	CardPlay.play(s, 0, at)
	ok("2 levels higher, on top of the skip's own", s.slots[at].lvl == 3.0 + Num.N.aheadLevel)
	ok("the numbers on the card are those on the map (%s)" % says[0].t, says[0].t == Words.chips(s, "Archer Loft", at)[0].t)
	s = with("Archer Loft", ["far"])
	var before: float = Reach.reach_of(s, "Archer Loft")
	says = Words.chips(s, "Archer Loft", -1.0, s.hand[0])
	CardPlay.play(s, 0, at)
	ok("3 more range, also on the card", Reach.reach_at(s, at) == before + 3.0 * Num.N.rangeUnit and says[1].t == Words.chips(s, "Archer Loft", at)[1].t)
	s = with("Archer Loft", ["rally"])
	CardPlay.play(s, 0, at)
	var by: Array = pads(s, "Archer Loft")
	var far := func(pad): return RealmMap.gap(Lane.pad_at(s, pad), Lane.pad_at(s, at), Num.N.laneWidth)
	by.sort_custom(func(a, b): return far.call(a) < far.call(b))
	CardPlay.play(s, add(s, "Archer Loft"), by[0])
	var fast: float = Turrets.tower_calc(s, by[0]).rate
	var own: float = Turrets.tower_calc(s, at).rate
	s.slots[at].card.imb.p = ["copy"]
	ok("a turret in range attacks 20%% faster (%s, %s)" % [fast, Turrets.tower_calc(s, by[0]).rate], absf(fast / Turrets.tower_calc(s, by[0]).rate - 1.2) < 0.001)
	ok("not the turret itself", own == Turrets.tower_calc(s, at).rate)
	s = with("Archer Loft", ["back"])
	CardPlay.play(s, 0, at)
	CardPlay.play(s, add(s, "Archer Loft"), at)
	CardPlay.play(s, add(s, "Archer Loft"), at)
	var lvl: float = s.slots[at].lvl
	var uid: float = s.slots[at].card.uid
	few(s)
	Board.fall_pad(s, at)
	ok("a fallen turret is gone until the next wave", s.slots[at] == null and not s.hand.any(func(c): return c.uid == uid))
	next_wave(s)
	var i := int(J.find_ix(s.hand, func(c): return c.uid == uid))
	ok("then it is back in the hand", i >= 0)
	s.mana = 99.0
	CardPlay.play(s, i, at)
	ok("at the same level (%s)" % lvl, s.slots[at].lvl == lvl)
	Board.clear_tower(s, at)
	next_wave(s)
	ok("replaced, it does not come back", not s.hand.any(func(c): return c.uid == uid))
	s = with("Archer Loft", ["copy"])
	ok("two copies, both as strong", s.hand.size() == 2 and s.hand[0].uid != s.hand[1].uid and s.hand.all(func(c): return c.fpow == 2.0 and c.imb))
	CardPlay.play(s, 0, at)
	var one: float = Turrets.tower_dps(s, at)
	s.slots[at].card.pow = 1.0
	ok("twice as strong", absf(one / Turrets.tower_dps(s, at) - 2.0) < 0.001)
	# onto a turret that stands
	s = with("Archer Loft", ["level"])
	CardPlay.play(s, add(s, "Archer Loft"), at)
	var was: float = s.slots[at].lvl
	CardPlay.play(s, 0, at)
	ok("on a turret that stands: 3 levels, its strength and its powers",
		s.slots[at].lvl == was + 3.0 and s.slots[at].card.pow == 2.0 and Imbue.on(s.slots[at]) != null)
	Evo.evolve(s, at, 0)
	ok("also once it evolved", Imbue.on(s.slots[at]) != null)


# ---------------- spells ----------------
func spells() -> void:
	var s := with("Riptide", ["echo", "draw"])
	var c: Dictionary = s.hand[0]
	ok("two casts a wave after this skip", c.imb.n == 2.0)
	var e: Dictionary = few(s, 1)[0]
	var p := Lane.ep(s, e)
	var hit := func(card: Dictionary) -> float:
		s.hand = [card]
		s.mana = 9.0
		s.lately = []
		s.firstSpellW = s.wave
		var hp: float = e.hp
		CardPlay.play(s, 0, -1.0, p)
		return hp - e.hp
	var plain: float = hit.call(Fx.inst(s, "Riptide"))
	e.hp = 1e12
	var mine: float = hit.call(c)
	ok("twice as strong (%.2f)" % (mine / plain), absf(mine / plain - 2.0) < 0.2)
	ok("back in the hand at once, its Echo too, and a card drawn", s.hand.size() == 3 and s.hand.has(c))
	var twin: Dictionary = s.hand.filter(func(x): return x.get("fade"))[0]
	s.hand.erase(twin)
	e.hp = 1e12
	var half: float = hit.call(twin)
	ok("the Echo is half as strong (%.2f)" % (half / plain), absf(half / plain - 1.0) < 0.2)
	s.hand = [c]
	hit.call(c)
	ok("not a third time", not s.hand.has(c) and s.discard.has(c))
	next_wave(s)
	ok("the next wave brings it back", s.hand.any(func(x): return x.uid == c.uid))
	c = J.find(s.hand, func(x): return x.uid == c.uid)
	few(s, 1)
	s.hand = [c]
	s.mana = 9.0
	CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0]))
	ok("with two casts again", s.hand.has(c))
	s = with("Tidal Volley", ["cheap", "wide"])
	c = s.hand[0]
	var can: Array = Cards.CARDS.map(func(x): return x.name).filter(func(n): return Imbue.good(s, n) and Imbue.fits(s, n, "cheap"))
	var costs := func(n: String) -> float: return Cards.ranked_cost(n, Fx.rank_in(s, n))
	ok("only spells that cost 3 or more are offered 2 less (%d)" % can.size(), can and can.all(func(n): return costs.call(n) >= 3.0))
	var dear := with(can[0], ["cheap"])
	ok("%s costs 2 less" % can[0], Piles.cost_of(dear, dear.hand[0]) == costs.call(can[0]) - 2.0)
	c = J.mix([c, { "imb": { "p": ["cheap"], "n": 1.0 } }])
	var r: float = Aim.aim_radius(s, "Tidal Volley")
	ok("half as much range again, on the map and on the card", Imbue.read(s.hand[0], func(): return Aim.aim_radius(s, "Tidal Volley")) == r * 1.5)
	few(s, 1)
	s.fx = []
	s.hand = [J.mix([c, { "imb": { "p": ["wide"], "n": 1.0 } }])]
	s.mana = 9.0
	CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0]))
	var circle = J.find(s.fx, func(f): return f.e == "aim")
	ok("and where it lands", circle != null and absf(circle.r - r * 1.5) < 0.01)
	# no endless loop: as many spells as can be, all mana in the world
	s = with("Riptide", ["copy", "cheap", "draw"], 88.0)
	few(s, 3)
	var casts := 0
	for k in 500:
		s.mana = 99.0
		var i := int(J.find_ix(s.hand, func(x): return x.get("imb")))
		if i < 0 or not CardPlay.play(s, i, -1.0, Lane.ep(s, s.enemies[0])): break
		casts += 1
	ok("no endless loop: %d casts with all the mana in the world" % casts, casts == 6)


# ---------------- Traps ----------------
func traps() -> void:
	var s := with("Spike Pit", ["broad", "drag"])
	var at: int = pads(s, "Spike Pit")[0]
	CardPlay.play(s, 0, at)
	var f: Dictionary = s.back[at]
	ok("half as much range again", Reach.trap_reach_of(s, f) == Num.N.trapReach * 1.5)
	for k in 40: next_wave(s)
	ok("still there after 40 rounds", s.back[at] != null and Imbue.lasts(s.back[at]))
	var e: Dictionary = few(s, 1)[0]
	var road := Lane.pad_at(s, at)
	e.y = 90.0
	for k in 900:
		e.y -= 0.1
		if RealmMap.gap(Lane.ep(s, e), road, Num.N.laneWidth) < 5.0: break
	Siege.step(s)
	ok("an enemy in range has Drag (%s)" % Hurt.stacks(s, e, "drag"), Hurt.stacks(s, e, "drag") >= 1.0)
	CardPlay.play(s, add(s, "Spike Pit"), at)
	ok("a level more does not end it", Imbue.lasts(s.back[at]))
	var bursts := []
	for power in ["broad", "soon"]:
		s = with("Spike Pit", [power])
		at = pads(s, "Spike Pit")[0]
		few(s, 1)
		s.mana = 99.0
		var to: int = pads(s, "Twin Pump")[1]
		CardPlay.play(s, add(s, "Twin Pump"), to)
		CardPlay.play(s, J.find_ix(s.hand, func(c): return c.get("imb")), at)
		s.back[to].armed = false
		s.back[to].t = 0.0
		Traps.run(s, 1.0)
		bursts.append(s.back[to].t)
	ok("another Trap bursts 30%% more often %s" % [bursts], is_equal_approx(bursts[1], bursts[0] * 1.3))


# ---------------- saves and bots ----------------
func saved() -> void:
	var s := ahead(88.0)
	HeadStart.skip_ahead(s, 88.0)
	var again = SiegeSave.read(SiegeSave.write(s))
	ok("a save keeps what waits",
		Imbue.waiting(again).keys().all(func(k): return str(Imbue.waiting(again)[k]).replace(".0", "") == str(Imbue.waiting(s)[k]).replace(".0", "")))
	Imbue.take_relics(again, Imbue.waiting(again).relics.slice(0, 3))
	again = SiegeSave.read(SiegeSave.write(again))
	var w := Imbue.waiting(again)
	ok("also between the relics and the card",
		w.relics.is_empty() and again.sp.heirs.size() == 3 and Imbue.imbue(again, 0, w.cards[0].powers.slice(0, w.pick)))
	again = SiegeSave.read(SiegeSave.write(again))
	var c: Dictionary = J.find(again.hand, func(x): return x.get("imb"))
	ok("and the imbued card", c != null and c.imb.p.size() == 3 and c.fpow == Imbue.strength(88.0) and again.sp.imbued)
	s = ahead(45.0)
	HeadStart.skip_ahead(s, 45.0)
	ok("a siege begun without choosing chooses", Flow.begin(s))
	ok("so nothing is lost", s.sp.imbued and s.sp.heirs.size() == 2)


func bots() -> void:
	for k in 8:
		var to: float = [12.0, 28.0, 45.0, 88.0][k % 4]
		var s := ahead(to, { "seed": 40.0 + k, "level": to * 0.6, "hero": true, "autoplay": true, "deck": Cards.STARTER_DECK })
		HeadStart.skip_ahead(s, to)
		if k % 2: Imbue.refresh(s)
		if k % 3 == 0: s = SiegeSave.read(SiegeSave.write(s))
		var t := 0.0
		while not s.over and s.t < 150.0:
			Siege.step(s)
			if s.t < t: continue
			t = s.t + 1.5
			Bot.think(s)
			while J.at(s.sp.picks, 0) != null: if not Spoils.auto_pick(s): Spoils.take_pick(s, 0.0, -1.0)
			Flow.begin(s)
			s.fx.clear()
		var uids: Array = J.cat([s.hand, s.deck, s.discard]).map(func(c): return c.uid)
		ok("a siege from wave %d plays on (wave %d), no card twice" % [to, s.danger],
			s.danger > to - 1.0 and J.once(uids).size() == uids.size() and not Imbue.waiting(s))
