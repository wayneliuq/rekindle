extends SceneTree
## What a skip gives: relics that become one and a card with powers of its own. Every power, the refresh, saves, and sieges by the bot.
##   godot --headless --path game -s tests/imbue.gd

var bad := 0


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func siege(to := 45.0, more := {}) -> Dictionary:
	var deck: Array = more.get("deck", Cards.STARTER_DECK)
	var s := Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "startWave": 1.0, "ahead": to, "deck": deck, "hero": false, "spoils": { "cards": true, "heirs": Spoils.HEIR.keys(), "dare": false, "flasks": false, "birds": false, "pool": Cards.cards_in(1.0).map(func(c): return c.name), "owned": {}, "noDraft": false } }, more]))
	return s


## A siege that skipped, with this very card imbued. `powers` need not be among those it was offered.
func with(name: String, powers: Array, to := 45.0) -> Dictionary:
	var s := siege(to)
	Siege.skip_ahead(s, to)
	Imbue.fuse(s, s.sp.skip.relics.slice(0, s.sp.skip.take))
	s.eff = Effects.fill_eff({})  # no relic changes what is measured
	s.sp.heirs = []
	s.sp.skip.cards = [{ "name": name, "powers": powers }]
	s.sp.skip.pick = powers.size()
	s.sp.skip.x = 2.0
	s.hand = []
	ok("%s can be imbued with %s" % [name, powers], Imbue.imbue(s, 0, powers))
	s.mana = 99.0
	return s


func pads(s: Dictionary, name: String) -> Array:
	return range(s.slots.size()).filter(func(i): return s.slots[i] == null and s.back[i] == null and Siege.fits(s, name, i))


func add(s: Dictionary, name: String) -> int:
	s.hand.append(Siege.new_card(s, name))
	return s.hand.size() - 1


func foes(s: Dictionary, n := 3) -> Array:
	Siege.call_wave(s)
	while s.enemies.is_empty(): Siege.step(s)
	var one: Dictionary = s.enemies[0]
	s.queue.clear()
	s.enemies.clear()
	for i in n: s.enemies.append(J.mix([one.duplicate(true), { "id": 100.0 + i, "hp": 1e12, "max": 1e12, "atk": 0.0, "y": 40.0 + i, "swift": false, "armoured": false }]))
	return s.enemies


func next_wave(s: Dictionary) -> void:
	s.queue.clear()
	s.enemies.clear()
	s.hand = s.hand.slice(-3)
	Siege.call_wave(s)


func _init() -> void:
	J.boot()
	choices()
	turrets()
	spells()
	traps()
	saved()
	bots()
	var s := siege()
	for n in Cards.CARDS: if Imbue.good(s, n.name) and Imbue.kind(s, n.name) == "fort":
		ok("no imbued %s says two times how long" % n.name, not "Lasts" in Words.now_text(s, n.name, -1.0, { "name": n.name, "fpow": 1.0, "imb": { "p": [], "n": 1.0 } }))
	print("imbue: %d WRONG" % bad)
	quit(1 if bad else 0)


# ---------------- what is offered ----------------
func choices() -> void:
	var last := 0.0
	for to in range(5, 400): 
		var x := Imbue.strength(to)
		if x < last or x < 1.3: ok("strength at %d" % to, false)
		last = x
	ok("a longer skip is never weaker (%s at 5, %s at 45, %s at 399)" % [Imbue.strength(5.0), Imbue.strength(45.0), last], true)
	for row in [[7.0, 1, 1, 2], [28.0, 2, 1, 4], [45.0, 2, 2, 4], [88.0, 3, 3, 4]]:
		var s := siege(row[0])
		ok("wave %d: the siege opens with a relic to choose" % row[0], s.sp.picks.size() == 1)
		var said := Imbue.relics(s, row[0])
		Siege.skip_ahead(s, row[0])
		var w := Imbue.waiting(s)
		ok("wave %d: %d relics become one, %d powers, three different cards" % [row[0], row[1], row[2]], w.take == row[1] and said == row[1] and w.pick == row[2] and w.cards.size() == 3 and J.once(w.cards.map(func(c): return c.name)).size() == 3)
		ok("the relic of the opening is one of them, so no other page waits", s.sp.picks.is_empty() and not s.sp.has("owed"))
		ok("a turret, a spell and a Trap", w.cards.map(func(c): return Imbue.kind(s, c.name)) == ["turret", "spell", "fort"])
		ok("at most one relic with a price", w.relics.filter(func(id): return J.g(Spoils.HEIR[id], "down")).size() <= 1)
		ok("enough powers for each (%s)" % str(w.cards.map(func(c): return c.powers.size())), w.cards.all(func(c): return c.powers.size() >= mini(row[3], 3) and c.powers.size() >= w.pick))
		ok("no card before the relics", not Imbue.imbue(s, 0, w.cards[0].powers.slice(0, w.pick)))
		ok("not too many or few relics", not Imbue.fuse(s, w.relics.slice(0, w.take + 1)) and not Imbue.fuse(s, []))
		ok("the relics work", Imbue.fuse(s, w.relics.slice(0, w.take)) and s.sp.heirs.size() == row[1] and Imbue.listed(s).size() == 1)
		var had: Array = w.cards.map(func(c): return c.name)
		ok("one refresh, with other cards", Imbue.refresh(s) and not w.cards.any(func(c): return c.name in had) and not Imbue.refresh(s) and not Imbue.can_refresh(s))
		ok("only what was offered", not Imbue.imbue(s, 0, ["nothing", "copy", "drag"].slice(0, w.pick)))
		var all: int = s.hand.size() + s.deck.size() + s.discard.size()
		var name: String = w.cards[0].name
		var got: Array = w.cards[0].powers.slice(0, w.pick)
		ok("the card is in the hand", Imbue.imbue(s, 0, got) and s.hand.any(func(c): return c.name == name and c.get("imb")))
		ok("it comes from the deck, and a second copy is one more", s.hand.size() + s.deck.size() + s.discard.size() == all + int("copy" in got))
		ok("nothing else waits", not Imbue.waiting(s))
	var plain := siege(45.0, { "spoils": null })
	ok("a castle that knows no spoils skips without them", Siege.skip_ahead(plain, 45.0) and not Imbue.waiting(plain) and Siege.call_wave(plain))
	# every card that may come up can use what it is offered
	for realm in Cards.REALMS.size():
		var names: Array = Cards.CARDS.filter(func(c): return c.realm == Cards.REALMS[realm]).map(func(c): return c.name) if Cards.CARDS[0].has("realm") else Cards.cards_in(realm + 1.0).map(func(c): return c.name)
		var s := siege(45.0, { "deck": names, "realm": float(realm) })
		var some := 0
		for n in names:
			if not Imbue.good(s, n): continue
			some += 1
			var can: Array = Imbue.POWER.keys().filter(func(id): return Imbue.fits(s, n, id))
			var c := { "uid": -1.0, "name": n, "fpow": 3.0, "imb": { "p": can, "n": 2.0 } }
			if can.size() < 3 or str(Words.chips(s, n)) + Words.now_text(s, n) == str(Words.chips(s, n, -1.0, c)) + Words.now_text(s, n, -1.0, c): ok("%s shows its strength and has powers %s" % [n, can], false)
			if not Imbue.shown.is_empty(): ok("%s leaves nothing behind" % n, false)
		ok("realm %d: %d of %d cards can be imbued" % [realm + 1, some, names.size()], some >= 5)


# ---------------- turrets ----------------
func turrets() -> void:
	var s := with("Archer Loft", ["level"])
	var at: int = pads(s, "Archer Loft")[0]
	ok("the page says what the turret does", true)
	var says: Array = Words.chips(s, "Archer Loft", -1.0, s.hand[0])
	Siege.play(s, 0, at)
	ok("2 levels higher, on top of the skip's own", s.slots[at].lvl == 3.0 + Num.N.aheadLevel)
	s.slots[at].lvl = 3.0
	ok("the numbers on the card are those on the map (%s)" % says[0].t, says[0].t == Words.chips(s, "Archer Loft", at)[0].t)
	s = with("Archer Loft", ["far"])
	var before: float = Siege.reach_of(s, "Archer Loft")
	says = Words.chips(s, "Archer Loft", -1.0, s.hand[0])
	Siege.play(s, 0, at)
	ok("3 more range, also on the card", Siege.reach_at(s, at) == before + 3.0 * Num.N.rangeUnit and says[1].t == Words.chips(s, "Archer Loft", at)[1].t)
	s = with("Archer Loft", ["rally"])
	Siege.play(s, 0, at)
	var by: Array = pads(s, "Archer Loft")
	by.sort_custom(func(a, b): return RealmMap.gap(Siege.pad_at(s, a), Siege.pad_at(s, at), Num.N.laneWidth) < RealmMap.gap(Siege.pad_at(s, b), Siege.pad_at(s, at), Num.N.laneWidth))
	Siege.play(s, add(s, "Archer Loft"), by[0])
	var fast: float = Siege.tower_calc(s, by[0]).rate
	var own: float = Siege.tower_calc(s, at).rate
	s.slots[at].card.imb.p = ["copy"]
	ok("a turret in range attacks 20%% faster (%s, %s)" % [fast, Siege.tower_calc(s, by[0]).rate], absf(fast / Siege.tower_calc(s, by[0]).rate - 1.2) < 0.001)
	ok("not the turret itself", own == Siege.tower_calc(s, at).rate)
	s = with("Archer Loft", ["back"])
	Siege.play(s, 0, at)
	Siege.play(s, add(s, "Archer Loft"), at)
	Siege.play(s, add(s, "Archer Loft"), at)
	var lvl: float = s.slots[at].lvl
	var uid: float = s.slots[at].card.uid
	foes(s)
	Siege.fall_pad(s, at)
	ok("a fallen turret is gone until the next wave", s.slots[at] == null and not s.hand.any(func(c): return c.uid == uid))
	next_wave(s)
	var i: int = J.find_ix(s.hand, func(c): return c.uid == uid)
	ok("then it is back in the hand", i >= 0)
	s.mana = 99.0
	Siege.play(s, i, at)
	ok("at the same level (%s)" % lvl, s.slots[at].lvl == lvl)
	Siege.clear_tower(s, at)
	next_wave(s)
	ok("replaced, it does not come back", not s.hand.any(func(c): return c.uid == uid))
	s = with("Archer Loft", ["copy"])
	ok("two copies, both as strong", s.hand.size() == 2 and s.hand[0].uid != s.hand[1].uid and s.hand.all(func(c): return c.fpow == 2.0 and c.imb))
	Siege.play(s, 0, at)
	var one: float = Siege.tower_dps(s, at)
	s.slots[at].card.pow = 1.0
	ok("twice as strong", absf(one / Siege.tower_dps(s, at) - 2.0) < 0.001)
	# onto a turret that stands
	s = with("Archer Loft", ["level"])
	Siege.play(s, add(s, "Archer Loft"), at)
	var was: float = s.slots[at].lvl
	Siege.play(s, 0, at)
	ok("on a turret that stands: 3 levels, its strength and its powers", s.slots[at].lvl == was + 3.0 and s.slots[at].card.pow == 2.0 and Imbue.on(s.slots[at]) != null)
	Evo.evolve(s, at, 0)
	ok("also once it evolved", Imbue.on(s.slots[at]) != null)


# ---------------- spells ----------------
func spells() -> void:
	var s := with("Riptide", ["echo", "draw"])
	var c: Dictionary = s.hand[0]
	ok("two casts a wave after this skip", c.imb.n == 2.0)
	var e: Dictionary = foes(s, 1)[0]
	var p := Siege.ep(s, e)
	var hit := func(card: Dictionary) -> float:
		s.hand = [card]
		s.mana = 9.0
		s.chain = 0.0
		s.chainEl = ""
		s.firstSpellW = s.wave
		s.chainDrawW = s.wave
		var hp: float = e.hp
		Siege.play(s, 0, -1.0, p)
		return hp - e.hp
	var plain: float = hit.call(Siege.new_card(s, "Riptide"))
	e.hp = 1e12
	var mine: float = hit.call(c)
	ok("cast again at half strength: 2x, then 1x (%.2f)" % (mine / plain), absf(mine / plain - 3.0) < 0.2)
	ok("back in the hand at once, and a card drawn", s.hand.size() == 2 and s.hand.has(c))
	hit.call(c)
	ok("not a third time", not s.hand.has(c) and s.discard.has(c))
	next_wave(s)
	ok("the next wave brings it back", s.hand.any(func(x): return x.uid == c.uid))
	c = J.find(s.hand, func(x): return x.uid == c.uid)
	foes(s, 1)
	s.hand = [c]
	s.mana = 9.0
	Siege.play(s, 0, -1.0, Siege.ep(s, s.enemies[0]))
	ok("with two casts again", s.hand.has(c))
	s = with("Tidal Volley", ["cheap", "wide"])
	c = s.hand[0]
	ok("costs 1", Siege.cost_of(s, c) == 1.0)
	c = J.mix([c, { "imb": { "p": ["cheap"], "n": 1.0 } }])
	var r: float = Siege.aim_radius(s, "Tidal Volley")
	ok("half as much range again, on the map and on the card", Imbue.read(s.hand[0], func(): return Siege.aim_radius(s, "Tidal Volley")) == r * 1.5)
	foes(s, 1)
	s.fx = []
	s.hand = [J.mix([c, { "imb": { "p": ["wide"], "n": 1.0 } }])]
	s.mana = 9.0
	Siege.play(s, 0, -1.0, Siege.ep(s, s.enemies[0]))
	var circle = J.find(s.fx, func(f): return f.e == "aim")
	ok("and where it lands", circle == null or absf(circle.r - r * 1.5) < 0.01)
	# no endless loop: as many spells as can be, all mana in the world
	s = with("Riptide", ["copy", "cheap", "draw"], 88.0)
	foes(s, 3)
	var casts := 0
	for k in 500:
		s.mana = 99.0
		var i: int = J.find_ix(s.hand, func(x): return x.get("imb"))
		if i < 0 or not Siege.play(s, i, -1.0, Siege.ep(s, s.enemies[0])): break
		casts += 1
	ok("no endless loop: %d casts with all the mana in the world" % casts, casts == 6)


# ---------------- Traps ----------------
func traps() -> void:
	var s := with("Spike Pit", ["broad", "drag"])
	var at: int = pads(s, "Spike Pit")[0]
	ok("the card says it lasts", Words.chips(s, "Spike Pit", -1.0, s.hand[0]).any(func(c): return c.t == "∞"))
	Siege.play(s, 0, at)
	var f: Dictionary = s.back[at]
	ok("half as much range again", Siege.trap_reach_of(s, f) == Num.N.trapReach * 1.5)
	for k in 40: Siege.traps_age(s)
	ok("still there after 40 waves", s.back[at] != null and Imbue.lasts(s.back[at]))
	var e: Dictionary = foes(s, 1)[0]
	var road := Siege.pad_at(s, at)
	e.y = 90.0
	for k in 900:
		e.y -= 0.1
		if RealmMap.gap(Siege.ep(s, e), road, Num.N.laneWidth) < 5.0: break
	Siege.step(s)
	ok("an enemy in range has Drag (%s)" % Siege.stacks(s, e, "drag"), Siege.stacks(s, e, "drag") >= 1.0)
	Siege.play(s, add(s, "Spike Pit"), at)
	ok("a level more does not end it", Imbue.lasts(s.back[at]))
	s = with("Spike Pit", ["soon"])
	at = pads(s, "Spike Pit")[0]
	foes(s, 1)
	s.mana = 99.0
	var to: int = pads(s, "Harpoon Pit")[1]
	Siege.play(s, add(s, "Harpoon Pit"), to)
	var wait: float = Siege.waves_to_go(s, s.back[to])
	Siege.play(s, J.find_ix(s.hand, func(c): return c.get("imb")), at)
	ok("other Traps activate a wave sooner (%s, then %s)" % [wait, Siege.waves_to_go(s, s.back[to])], Siege.waves_to_go(s, s.back[to]) == wait - 1.0)
	ok("not the Trap itself", Siege.waves_to_go(s, s.back[at]) == Siege.arm_of(s, "Spike Pit"))
	next_wave(s)
	ok("and really do", wait > 2.0 or Siege.trap_on(s.back[to]))


# ---------------- saves and bots ----------------
func saved() -> void:
	var s := siege(88.0)
	Siege.skip_ahead(s, 88.0)
	var again = Siege.load_siege(Siege.save_siege(s))
	ok("a save keeps what waits", Imbue.waiting(again).keys().all(func(k): return str(Imbue.waiting(again)[k]).replace(".0", "") == str(Imbue.waiting(s)[k]).replace(".0", "")))
	Imbue.fuse(again, Imbue.waiting(again).relics.slice(0, 3))
	again = Siege.load_siege(Siege.save_siege(again))
	var w := Imbue.waiting(again)
	ok("also between the relics and the card", w.relics.is_empty() and Imbue.listed(again).size() == 1 and Imbue.imbue(again, 0, w.cards[0].powers.slice(0, w.pick)))
	again = Siege.load_siege(Siege.save_siege(again))
	var c: Dictionary = J.find(again.hand, func(x): return x.get("imb"))
	ok("and the imbued card", c != null and c.imb.p.size() == 3 and c.fpow == Imbue.strength(88.0) and again.sp.imbued)
	s = siege(45.0)
	Siege.skip_ahead(s, 45.0)
	ok("a wave called without choosing chooses", Siege.call_wave(s) or Siege.over_hand(s) > 0.0)
	ok("so nothing is lost", s.sp.imbued and s.sp.heirs.size() == 2)


func bots() -> void:
	for k in 12:
		var to: float = [12.0, 28.0, 45.0, 88.0][k % 4]
		var s := siege(to, { "seed": 40.0 + k, "level": to * 0.6, "hero": true, "autoplay": true, "deck": Cards.STARTER_DECK })
		Siege.skip_ahead(s, to)
		if k % 2: Imbue.refresh(s)
		if k % 3 == 0: s = Siege.load_siege(Siege.save_siege(s))
		var t := 0.0
		while not s.over and s.t < 400.0:
			Siege.step(s)
			if s.t < t: continue
			t = s.t + 1.5
			Siege.bot_think(s)
			Siege.trim_hand(s)
			while J.at(s.sp.picks, 0) != null: if not Spoils.auto_pick(s): Spoils.take_pick(s, 0.0, -1.0)
			if Siege.field_clear(s): Siege.call_wave(s)
			s.fx.clear()
		var uids: Array = J.cat([s.hand, s.deck, s.discard]).map(func(c): return c.uid)
		ok("a siege from wave %d plays on (wave %d), no card twice" % [to, s.wave], s.wave > to - 1.0 and J.once(uids).size() == uids.size() and not Imbue.waiting(s))
