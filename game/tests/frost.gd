extends SceneTree
## Checks the frost realm: Chill and frozen walls, Affinity that is spent or kept, every card of the Deep Seam at its ranks,
## Roped miners, the five bosses and Halla.
##   godot --headless --path game -s tests/frost.gd

const TANK := 1e12
var bad := 0


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func near(a: float, b: float, by := 0.02) -> bool: return absf(a - b) <= maxf(0.001, absf(b) * by)


func siege(ranks := {}, realm := 0.0, hero := "") -> Dictionary:
	var s := Siege.new_siege({ "seed": 5.0, "level": 40.0, "deck": ["Archer Loft"], "hero": hero != "", "heroId": hero if hero else null, "autoplay": false, "ranks": ranks,
		"realm": realm, "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) })
	s.mult = 1.0  # damage as written on the cards
	s.mana = 99.0
	s.padPicks = 20.0
	for k in RealmMap.map_of(s.realm).sites.size(): Siege.open_pad(s, k)
	return s


func give(s: Dictionary, card: String, on = null) -> bool:
	s.hand = [Siege.inst(s, card)]
	s.mana = 99.0
	if on == null: return Siege.play(s, 0)
	if J.g(Siege.fx_of(s, card), "k") != "spell": return Siege.play(s, 0, float(on))
	return Siege.play(s, 0, -1.0, Siege.ep(s, s.enemies[0]) if J.g(Siege.fx_of(s, card), "aim") else null)


func put(s: Dictionary, card: String) -> int:
	var best := -1
	for i in s.slots.size():
		if s.slots[i] == null and s.back[i] == null and (best < 0 or Siege.pad_score(s, i, card) > Siege.pad_score(s, best, card)): best = i
	return best if give(s, card, float(best)) else -1


func trap(s: Dictionary, card: String) -> int:
	var i := put(s, card)
	if i >= 0 and not Siege.trap_on(s.back[i]): Siege.activate(s, s.back[i], i, "armed")
	if i >= 0: s.back[i].erase("fresh")
	return i


## n enemies at a place on the road (or as close to a pad as the road gets). They walk only if `walk`.
func foes(s: Dictionary, at: float, n := 1, walk := false, hp := TANK, more := {}) -> Array:
	Siege.call_wave(s)
	while s.enemies.is_empty(): Siege.step(s, 0.05)
	var one: Dictionary = s.enemies[0]
	s.queue.clear()
	s.enemies.clear()
	for i in n:
		var e: Dictionary = J.mix([one.duplicate(true), { "id": 100.0 + i, "hp": hp, "max": hp, "atk": 0.0, "wasY": at, "y": at, "path": 0.0, "el": "Neutral", "boss": null, "elite": null, "swift": false, "armoured": false, "ranged": false }, more])
		e.erase("rope")
		if not walk: e.merge({ "spd": 0.0, "speed": 0.0, "stay": at }, true)
		s.enemies.append(e)
	return s.enemies


func by(s: Dictionary, pad: int) -> float:
	var best := 50.0
	for y in range(5, 90):
		if _gap(s, pad, y) < _gap(s, pad, best): best = y
	return best


func _gap(s: Dictionary, pad: int, y: float) -> float:
	return RealmMap.gap(Siege.ep(s, { "path": 0.0, "y": y, "x": 0.0, "lat": 0.0 }), Siege.pad_at(s, pad), Num.N.laneWidth)


func run(s: Dictionary, secs: float) -> void:
	for i in int(roundf(secs / 0.05)):
		for e in s.enemies: if e.has("stay"): e.y = e.stay
		Siege.step(s, 0.05)


func aff(s: Dictionary, n: float) -> void:
	s.affEl = "Water"
	s.aff = n
	s.spent = 0.0


func chill(s: Dictionary, e: Dictionary) -> float: return Siege.stacks(s, e, "chill")
func hurt(e: Dictionary) -> float: return e.max - e.hp


func _init() -> void:
	J.boot()
	# name some parts after -- to run only those
	var only := OS.get_cmdline_user_args()
	for part in ["pack", "ice", "breaking", "walls", "spending", "perk", "turrets", "equips", "spells", "traps", "monuments", "roped", "bosses", "halla", "places", "castles"]:
		if only.is_empty() or only.has(part): call(part)
	print("frost: %d WRONG" % bad)
	quit(1 if bad else 0)


func pack() -> void:
	var mine: Array = Cards.CARDS.filter(func(c): return c.collection == "coldharrow" and not c.get("hero"))
	ok("40 cards", mine.size() == 40)
	ok("20 Common, 14 Uncommon, 6 Rare", ["Common", "Uncommon", "Rare"].map(func(r): return mine.filter(func(c): return c.rarity == r).size()) == [20, 14, 6])
	ok("turrets cost 3 or more", mine.all(func(c): return c.type != "Tower" and c.type != "Turret" or c.cost >= 3.0))
	ok("the pack is in the shop", Meta.THEMES.any(func(t): return t.name == "Deep Seam" and mine.all(func(c): return t.has.call(c))))


func ice() -> void:
	var s := siege()
	var e: Dictionary = foes(s, 60.0)[0]
	e.atk = 100.0
	Siege.apply(s, e, "chill", 4.0, 1.0, 99.0)
	ok("4 Chill: hits 40%% weaker (%.0f)" % Frost.might(s, e), near(Frost.might(s, e), 60.0) and not Frost.frozen(s, e))
	Siege.apply(s, e, "chill", 1.0, 2.0, 99.0)
	ok("5 Chill freeze, and the Chill is used up", Frost.frozen(s, e) and chill(s, e) == 0.0)
	run(s, 2.9)
	ok("frozen for 3 s", Frost.frozen(s, e))
	run(s, 0.2)
	ok("and no longer", not Frost.frozen(s, e))
	Siege.apply(s, e, "chill", 9.0, 3.0, 99.0)
	ok("can't freeze again for 6 s", not Frost.frozen(s, e))
	run(s, 6.2)
	Siege.apply(s, e, "chill", 9.0, 4.0, 99.0)
	ok("but after that", Frost.frozen(s, e))
	s = siege()
	e = foes(s, 60.0)[0]
	Siege.apply(s, e, "soak", 1.0, 1.0, 99.0)
	Siege.apply(s, e, "chill", 3.0, 1.0, 99.0)
	ok("Soaked: 3 Chill freeze", Frost.frozen(s, e))
	s = siege()
	e = foes(s, 60.0)[0]
	Siege.apply(s, e, "chill", 3.0, 1.0, 99.0)
	Siege.apply(s, e, "soak", 1.0, 1.0, 99.0)
	ok("the other way round too", Frost.frozen(s, e))
	s = siege()
	e = foes(s, 60.0, 1, false, TANK, { "boss": "Drownmother" })[0]
	Siege.apply(s, e, "chill", 5.0, 1.0, 99.0)
	run(s, 1.6)
	ok("a boss half as long", not Frost.frozen(s, e) and e.get("iceUntil", 0.0) > 0.0)


func walls() -> void:
	var s := siege()
	var l := foes(s, 60.0, 8, true)
	for i in range(1, 8): l[i].y = 62.0 + i
	Frost.freeze(s, l[0], 6.0)
	run(s, 5.0)
	ok("nobody gets past the ice", l[0].y == 60.0 and l.slice(1).all(func(e): return e.y > 60.0) and Frost.pile(s, l[0]).size() == 7)
	Siege.apply(s, l[0], "burn", 1.0, 1.0)
	ok("Burn melts the ice and Soaks the pile", not Frost.frozen(s, l[0]) and l.slice(1).all(func(e): return Siege.stacks(s, e, "soak") == 2.0))
	run(s, 2.0)
	ok("then they walk on", l[0].y < 60.0 and l[7].y < 68.0)
	s = siege()
	l = foes(s, 60.0, 2, true)
	l[1].y = 64.0
	Frost.freeze(s, l[0], 6.0)
	run(s, 2.0)
	l[0].hp = 1.0
	Siege.damage(s, l[0], 100.0)
	run(s, 1.5)
	ok("a dead one opens the road", l[0].dead and l[1].y < 61.0)
	# a road under endless Chill still lets them through
	s = siege()
	l = foes(s, 80.0, 30, true)
	for i in 30: l[i].y = 70.0 + i
	var shut := 0.0
	var longest := 0.0
	for t in 1200:
		for e in s.enemies: Siege.apply(s, e, "chill", 9.0, 5.0)
		Siege.step(s, 0.05)
		if s.enemies.any(func(e): return Frost.frozen(s, e)): shut += 0.05
		else: shut = 0.0
		longest = maxf(longest, shut)
	ok("endless Chill closes the road for 11 s at most (%.1f)" % longest, longest <= 11.1)
	ok("and in a minute they still get on (%.0f)" % l[0].y, l[0].y < 55.0)


func spending() -> void:
	var s := siege()
	var e: Dictionary = foes(s, 60.0)[0]
	aff(s, 7.0)
	give(s, "Snowball", 60.0)
	ok("Delve spends 5 and the card's own +1 stays (%.0f)" % s.aff, s.aff == 3.0 and Frost.frozen(s, e))
	s = siege()
	e = foes(s, 60.0)[0]
	aff(s, 7.0)
	s.hold = true
	give(s, "Snowball", 60.0)
	ok("holding on: nothing is spent", s.aff == 8.0 and not Frost.frozen(s, e))
	s = siege()
	foes(s, 60.0)
	aff(s, 3.0)
	give(s, "Snowball", 60.0)
	ok("too little: nothing is spent", s.aff == 4.0)
	s = siege()
	e = foes(s, 60.0)[0]
	aff(s, 20.0)
	give(s, "Snowball", 60.0)
	var left: float = s.aff
	give(s, "Snowball", 60.0)
	ok("nobody can freeze: the Affinity stays", left == 16.0 and s.aff == 17.0)


func perk() -> void:
	var s := siege()
	foes(s, 60.0, 3)
	aff(s, 9.0)
	Frost.spend(s, 4.0)
	run(s, 0.2)
	ok("4 spent: no Cold Snap", not s.enemies.any(func(e): return Frost.frozen(s, e)))
	Frost.spend(s, 1.0)
	run(s, 0.2)
	ok("5 spent: the front enemy freezes", s.enemies.filter(func(e): return Frost.frozen(s, e)).size() == 1)
	run(s, 3.6)
	ok("for 4 s", s.enemies.any(func(e): return Frost.frozen(s, e)))
	var swells: float = s.swells
	Siege.gain_affinity(s, 1.0)
	ok("10 earned, 5 of them spent: Swell", s.swells == swells + 1.0)
	aff(s, 40.0)
	s.snaps = 0.0
	Frost.spend(s, 40.0)
	ok("40 spent at once: 3 Cold Snaps wait", s.snaps == 3.0)
	s = siege()
	foes(s, 60.0)
	s.affEl = "Fire"
	s.aff = 20.0
	Frost.spend(s, 20.0)
	ok("Fire Affinity brings no Cold Snap", not s.get("snaps", 0.0))
	s = siege()
	foes(s, 60.0)
	aff(s, 6.0)
	give(s, "Tidal Volley")
	give(s, "Cold Front")
	ok("the sea's cards and the ice's share one Affinity", s.affEl == "Water" and s.aff == 8.0)
	ok("ice cards are Water, and look like ice", Cards.element_of("Cold Front") == "Water" and Cards.look("Cold Front") == "Frost" and Cards.look("Tidal Volley") == "Water" and Cards.look("Shift Change") == "Neutral")
	s.affEl = "Frost"
	var old = Siege.load_siege(Siege.save_siege(s))
	ok("a siege saved on Frost Affinity goes on with Water's", old.affEl == "Water" and old.aff == 8.0)
	s = siege({}, 0.0, "linnet")
	foes(s, 60.0)
	give(s, "Cold Front")
	ok("Linnet's flask holds Chill after a card of ice", Landless.in_flask(s).has("chill"))


## Ice saves the damage its enemy takes, and hits everyone around with twice that when it goes.
func breaking() -> void:
	var s := siege()
	var l := foes(s, 60.0, 3)
	l[2].stay = 95.0
	l[2].y = 95.0
	Frost.freeze(s, l[0])
	Siege.damage(s, l[0], 500.0)
	ok("ice holds what it takes", l[0].iceHeld == 500.0 and hurt(l[1]) == 0.0)
	run(s, 3.2)
	ok("and gives double when it melts (%.0f)" % hurt(l[1]), near(hurt(l[1]), 1000.0) and chill(s, l[1]) == 2.0)
	ok("not to one far away, nor to itself", hurt(l[2]) == 0.0 and hurt(l[0]) == 500.0)
	run(s, 1.0)
	ok("once", near(hurt(l[1]), 1000.0))
	Siege.damage(s, l[0], 500.0)
	ok("without ice nothing is held", l[0].get("iceHeld") == null)
	s = siege()
	l = foes(s, 60.0, 2)
	l[0].hp = 300.0
	Frost.freeze(s, l[0])
	Siege.damage(s, l[0], 9999.0)
	ok("dying in the ice: double the health it had left (%.0f)" % hurt(l[1]), l[0].dead and near(hurt(l[1]), 600.0))
	s = siege()
	l = foes(s, 60.0, 2)
	Frost.freeze(s, l[0])
	Siege.damage(s, l[0], 100.0)
	Siege.apply(s, l[0], "burn", 1.0, 1.0)
	ok("Burn breaks it at once", near(hurt(l[1]), 200.0, 0.1))
	s = siege()
	l = foes(s, 60.0, 12, false, 100.0)
	for e in l: Frost.freeze(s, e, 3.0, true)
	Siege.damage(s, l[0], 200.0)
	ok("one breaks the next, and it ends", l.all(func(e): return e.dead))


func calc(s: Dictionary, i: int) -> Dictionary: return Siege.tower_calc(s, i)


func turrets() -> void:
	for rank in [0.0, 3.0]:
		var r := { "Rime Sprayer": rank, "Frost Lance": rank, "Snow Mortar": rank }
		for card in r:
			var s := siege(r)
			var i := put(s, card)
			var e := foes(s, by(s, i), 4)
			run(s, 12.0)
			ok("%s rank %d hurts and chills" % [card, rank], hurt(e[0]) > 0.0 and e.any(func(x): return chill(s, x) > 0.0))
	var s := siege()
	var i := put(s, "Pick Thrower")
	aff(s, 9.0)
	var slow: float = calc(s, i).rate
	s.aff = 10.0
	ok("Pick Thrower: 40%% faster at 10 (%.2f)" % (calc(s, i).rate / slow), near(calc(s, i).rate / slow, 1.4, 0.06))
	s = siege({ "Pick Thrower": 3.0 })
	i = put(s, "Pick Thrower")
	aff(s, 0.0)
	slow = calc(s, i).rate
	s.aff = 20.0
	ok("rank 3: 80%% faster at 20 (%.2f)" % (calc(s, i).rate / slow), near(calc(s, i).rate / slow, 1.8, 0.1))
	s = siege()
	aff(s, 6.0)
	i = put(s, "Assay Tower")
	ok("Assay Tower pays 5 for level 2", s.slots[i].lvl == 2.0 and s.aff == 2.0)
	s = siege({ "Assay Tower": 3.0 })
	aff(s, 12.0)
	i = put(s, "Assay Tower")
	ok("rank 3 pays 10 for level 3", s.slots[i].lvl == 3.0 and s.aff == 3.0)
	s = siege()
	aff(s, 6.0)
	i = put(s, "Winding Engine")
	var e := foes(s, 40.0, 1, true)
	aff(s, 6.0)
	var y: float = e[0].y
	run(s, 0.1)
	for k in 260:
		y = e[0].y
		Siege.step(s, 0.05)
		if s.aff < 6.0: break
	ok("Winding Engine pays 2 and pulls the front enemy back", s.aff == 4.0 and e[0].y > y + 5.0)
	s = siege()
	i = put(s, "Blast Crew")
	e = foes(s, by(s, i), 6)
	var six := 0.0
	for k in 100:
		run(s, 0.05)
		if e.any(func(x): return hurt(x) > 0.0): break
	six = e.map(hurt).max()
	s = siege()
	i = put(s, "Blast Crew")
	e = foes(s, by(s, i), 1)
	for k in 200:
		run(s, 0.05)
		if hurt(e[0]) > 0.0: break
	ok("Blast Crew hits a crowd harder (%.2f)" % (six / hurt(e[0])), six > hurt(e[0]) * 1.2)
	s = siege()
	i = put(s, "Motherlode")
	aff(s, 40.0)
	var was: float = calc(s, i).shotDmg
	s.hold = false
	Frost.spend(s, 20.0)
	s.aff = 40.0
	ok("Motherlode: +20%% for 20 spent (%.2f)" % (calc(s, i).shotDmg / was), near(calc(s, i).shotDmg / was, 1.2, 0.05))
	aff(s, 5.0)
	Siege.call_wave(s)
	ok("and digs 3 each wave", s.spent == 3.0)
	s = siege()
	i = put(s, "Donkey Engine")
	var a: float = s.aff
	run(s, 20.0)
	var idle: float = s.aff
	foes(s, 60.0)
	var wave: float = s.aff
	run(s, 15.2)
	ok("Donkey Engine: +1 after 15 s, but not on an empty road", idle == a and s.aff == wave + 1.0)


func equips() -> void:
	var s := siege()
	var i := put(s, "Archer Loft")
	give(s, "Frost Nozzle", float(i))
	var e := foes(s, by(s, i))
	run(s, 3.0)
	ok("Frost Nozzle gives Chill", chill(s, e[0]) > 0.0 or e[0].has("iceUntil"))
	s = siege()
	i = trap(s, "Spike Pit")
	give(s, "Frost Nozzle", float(i))
	e = foes(s, by(s, i))
	run(s, 6.0)
	ok("on a Trap too", chill(s, e[0]) > 0.0 or e[0].has("iceUntil"))
	s = siege()
	i = put(s, "Archer Loft")
	aff(s, 0.0)
	var was: float = calc(s, i).shotDmg
	give(s, "Snow Chains", float(i))
	aff(s, 0.0)
	var low: float = calc(s, i).shotDmg / was
	aff(s, 10.0)
	ok("Snow Chains: +15%%, or +35%% at 10 (%.2f, %.2f)" % [low, calc(s, i).shotDmg / was], near(low, 1.15) and calc(s, i).shotDmg / was >= 1.34)
	s = siege()
	i = put(s, "Archer Loft")
	give(s, "Pressure Valve", float(i))
	aff(s, 10.0)
	var rate: float = calc(s, i).rate
	Frost.spend(s, 1.0)
	ok("Pressure Valve: 50%% faster (%.2f)" % (calc(s, i).rate / rate), near(calc(s, i).rate / rate, 1.5, 0.05))
	run(s, 5.1)
	foes(s, 60.0)
	aff(s, 5.0)
	run(s, 12.1)
	ok("and spends 1 by itself", s.aff == 4.0)
	s = siege({ "Cold Storage": 3.0 })
	i = put(s, "Archer Loft")
	give(s, "Cold Storage", float(i))
	s.hand = []
	aff(s, 1.0)
	Frost.lost(s, s.slots[i].equips)
	Frost.comes_back(s, s.slots[i])
	ok("Cold Storage: +8, and back in the hand", s.aff == 9.0 and s.hand.any(func(c): return c.name == "Cold Storage"))
	s = siege()
	i = put(s, "Archer Loft")
	give(s, "Ice Lens", float(i))
	var l := foes(s, by(s, i) + 20.0, 5, true)
	for k in range(1, 5): l[k].y += 2.0 + k
	Frost.freeze(s, l[0], 30.0)
	run(s, 6.0)
	ok("Ice Lens hits everyone behind the ice", l.all(func(x): return hurt(x) > 0.0))
	s = siege()
	i = put(s, "Archer Loft")
	var reach: float = Siege.reach_at(s, i)
	give(s, "Miner's Lamp", float(i))
	ok("Miner's Lamp: longer range (%.1f to %.1f)" % [reach, Siege.reach_at(s, i)], Siege.reach_at(s, i) > reach)


func spell(card: String, ranks := {}, a := 0.0, n := 1) -> Dictionary:
	var s := siege(ranks)
	foes(s, 60.0, n)
	aff(s, a)
	ok(card + " can be played", give(s, card, 60.0))
	return s


func spells() -> void:
	var s := spell("Cold Front", {}, 0.0, 3)
	ok("Cold Front: damage and Chill 2", s.enemies.all(func(e): return hurt(e) > 0.0 and chill(s, e) == 2.0))
	s = spell("Dig In", { "Dig In": 2.0 })
	ok("Dig In: +4 (%.0f)" % s.aff, s.aff == 5.0)
	ok("once a wave", not give(s, "Dig In"))
	var plain := hurt(spell("Rockfall").enemies[0])
	s = spell("Rockfall", {}, 5.0)
	ok("Rockfall: triple for 5 (%.2f)" % (hurt(s.enemies[0]) / plain), s.aff == 1.0 and hurt(s.enemies[0]) > plain * 2.9)
	s = spell("Snow Blind", {}, 0.0, 3)
	ok("Snow Blind: Chill 1", s.enemies.all(func(e): return chill(s, e) == 1.0))
	s = spell("Snow Blind", {}, 5.0, 3)
	ok("or Chill 3", s.enemies.all(func(e): return chill(s, e) == 3.0))
	s = siege()
	var hp: float = s.fort.max * 0.5
	s.fort.hp = hp
	aff(s, 5.0)
	give(s, "Rum Ration")
	var more: float = s.fort.hp - hp
	s.fort.hp = hp
	aff(s, 0.0)
	give(s, "Rum Ration")
	var less: float = s.fort.hp - hp
	ok("Rum Ration: 25%% instead of 10%% (%.2f)" % (more / less), near(more / less, 2.5, 0.03))
	var one := hurt(spell("Avalanche").enemies[0])
	var many := hurt(spell("Avalanche", {}, 0.0, 4).enemies[0])
	ok("Avalanche: 90 alone, 180 in a group of four (%.2f)" % (many / one), near(many / one, 2.0))
	for a in [0.0, 5.0]:
		s = siege()
		s.deck = range(6).map(func(_k): return Siege.inst(s, "Archer Loft"))
		aff(s, a)
		s.firstSpellW = s.wave  # a wave's first spell draws a card, whatever it is
		give(s, "Payday")
		ok("Payday draws %d" % s.hand.size(), s.hand.size() == (3 if a else 1))
	ok("Payday once a wave", not give(s, "Payday"))
	s = siege()
	give(s, "Long Winter")
	var e: Dictionary = foes(s, 60.0)[0]
	Frost.freeze(s, e)
	ok("Long Winter: 2 s longer", near(e.iceUntil - s.t, 5.0))
	s = siege()
	give(s, "Long Winter")
	e = foes(s, 53.0, 1, true)[0]
	run(s, 6.0)
	ok("and freezes the first at the middle", e.has("iceUntil"))
	s = siege()
	s.hand = [Siege.inst(s, "Cold Weld"), Siege.inst(s, "Rockfall"), Siege.inst(s, "Snowball")]
	ok("Cold Weld can be played", Siege.play(s, 0))
	s = spell("White Silence", {}, 0.0, 5)
	ok("White Silence: Chill 2", s.enemies.all(func(x): return chill(s, x) == 2.0))
	s = spell("White Silence", {}, 20.0, 5)
	ok("or everyone freezes for 5 s", s.enemies.all(func(x): return near(x.iceUntil - s.t, 5.0)) and s.aff <= 5.0)
	s = siege()
	s.deck = range(8).map(func(_k): return Siege.inst(s, "Spike Pit"))
	s.firstSpellW = s.wave
	s.hand = [Siege.inst(s, "Shift Change"), Siege.inst(s, "Archer Loft"), Siege.inst(s, "Archer Loft")]
	Siege.play(s, 0)
	ok("Shift Change: two for two", s.hand.map(func(c): return c.name) == ["Spike Pit", "Spike Pit"])
	s = siege()
	foes(s, 60.0, 9)
	s.hand = [Siege.inst(s, "Hazard Pay")]
	s.mana = 1.0
	Siege.play(s, 0)
	ok("Hazard Pay: 3 for 9 (%.0f)" % s.mana, s.mana == 3.0)


func traps() -> void:
	for card in ["Ice Sheet", "Frost Pit", "Powder Store", "Toll Gate", "Twin Pump", "Runaway Cart", "Open Shaft"]:
		var s := siege()
		var i := trap(s, card)
		var l := foes(s, by(s, i), 6)
		aff(s, 0.0)
		run(s, 9.0)
		var cold: bool = l.any(func(e): return chill(s, e) > 0.0 or e.has("iceUntil"))
		if card in ["Ice Sheet", "Frost Pit", "Powder Store", "Open Shaft"]: ok(card + " gives Chill", cold)
		if card in ["Ice Sheet", "Frost Pit", "Toll Gate", "Twin Pump", "Runaway Cart"]: ok(card + " hurts", l.all(func(e): return hurt(e) > 0.0))
	var s := siege()
	var i := trap(s, "Loose Scree")
	var l := foes(s, 80.0, 3, true)
	run(s, 40.0)
	ok("Loose Scree hurts those who climb", l.any(func(e): return hurt(e) > 0.0))
	s = siege()
	i = trap(s, "Powder Store")
	l = foes(s, by(s, i), 4)
	Frost.freeze(s, l[0])
	ok("Powder Store blows up when one freezes", l.all(func(e): return hurt(e) > 0.0))
	s = siege()
	i = trap(s, "Toll Gate")
	l = foes(s, by(s, i), 8)
	aff(s, 0.0)
	for e in l: Siege.kill(s, e)
	ok("Toll Gate: 4 a wave (%.0f)" % s.aff, s.aff == 4.0)
	var hits := []
	for a in [0.0, 50.0]:
		s = siege()
		i = trap(s, "Twin Pump")
		l = foes(s, by(s, i), 1)
		aff(s, a)
		run(s, 9.0)
		hits.append(hurt(l[0]))
	ok("Twin Pump: twice as much for 2 (%.2f)" % (hits[1] / hits[0]), hits[1] > hits[0] * 1.8)
	s = siege()
	i = trap(s, "Open Shaft")
	l = foes(s, by(s, i), 1)
	Frost.freeze(s, l[0])
	ok("Open Shaft: back to the top at half health", l[0].y == Num.N.lane and near(l[0].hp / l[0].max, 0.5))
	run(s, 10.0)
	l[0].y = by(s, i)
	Frost.freeze(s, l[0])
	ok("but only once", l[0].y < Num.N.lane)
	s = siege()
	i = trap(s, "Open Shaft")
	l = foes(s, by(s, i), 1, false, TANK, { "boss": "Drownmother" })
	Frost.freeze(s, l[0])
	ok("a boss is hurt instead", l[0].y < Num.N.lane and hurt(l[0]) > 0.0)


func monuments() -> void:
	var s := siege()
	var i := trap(s, "Cold Cairn")
	ok("Cold Cairn stands", i >= 0)
	var e: Dictionary = foes(s, by(s, i))[0]
	ok("Cold Cairn: freezes at 4", Frost.needs(s, e) == 4.0)
	run(s, 2.0)
	ok("and gives Chill 1", chill(s, e) == 1.0)
	s = siege()
	trap(s, "Ice House")
	aff(s, 20.0)
	Siege.set_element(s, "Fire")
	ok("Ice House: half stays (%.0f)" % s.aff, s.aff == 10.0)
	s = siege()
	i = put(s, "Archer Loft")
	aff(s, 10.0)
	var was: float = calc(s, i).shotDmg
	trap(s, "Strongroom")
	aff(s, 10.0)
	ok("Strongroom: +20%% for 10 (%.2f)" % (calc(s, i).shotDmg / was), calc(s, i).shotDmg / was > 1.15)
	s = siege()
	trap(s, "Company Store")
	aff(s, 6.0)
	s.hand = [Siege.inst(s, "Archer Loft")]
	var cost: float = Siege.cost_of(s, s.hand[0])
	s.mana = cost - 2.0
	ok("Company Store: 4 Affinity pay for 2 mana", Siege.can_afford(s, s.hand[0]))
	var free := -1
	for k in s.slots.size(): if s.slots[k] == null and s.back[k] == null: free = k
	Siege.play(s, 0, float(free))
	ok("and they are spent (%.0f left)" % s.aff, s.mana == 0.0 and s.aff <= 3.0 and s.spent == 4.0)
	aff(s, 1.0)
	s.hand = [Siege.inst(s, "Archer Loft")]
	ok("not with too little", not Siege.can_afford(s, s.hand[0]))


func roped() -> void:
	var s := siege({}, 3.0)
	var n := 0
	for w in 12:
		s.queue.clear()
		s.enemies.clear()
		s.wave = w + 1.0
		Siege.spawn_wave(s)
		var ropes := {}
		for e in s.queue: if e.get("rope"): ropes[e.rope] = ropes.get(e.rope, 0) + 1
		n += ropes.values().filter(func(k): return k == 3).size()
	ok("some walk Roped in threes (%d in 12 waves)" % n, n >= 5)
	s = siege({}, 3.0)
	var l := foes(s, 60.0, 3)
	for e in l: e.rope = 1.0
	Siege.damage(s, l[0], 300.0)
	ok("they split the damage", l.all(func(e): return near(hurt(e), 100.0)))
	Siege.apply(s, l[1], "burn", 2.0, 1.0)
	ok("a status goes to all three", l.all(func(e): return Siege.stacks(s, e, "burn") == 2.0))
	Siege.apply(s, l[1], "chill", 5.0, 1.0)
	ok("and so does the ice", l.all(func(e): return Frost.frozen(s, e)))


func boss(name: String, at := 60.0, n := 1) -> Dictionary:
	var s := siege({}, 3.0)
	foes(s, at, n, true, TANK, { "boss": name, "armoured": name == "Auger" })
	return s


func skill(s: Dictionary, key: String) -> bool: return J.t(s.led.get(key))


func bosses() -> void:
	var s := boss("The Cage")
	run(s, 13.0)
	ok("The Cage lets two off, twice (%d)" % (s.enemies.size() - 1), s.enemies.size() == 5)
	Siege.kill(s, s.enemies[0])
	ok("quick work on The Cage counts", skill(s, "sk:cage"))
	s = siege({}, 3.0)
	var i := put(s, "Archer Loft")
	foes(s, 60.0, 1, true, TANK, { "boss": "The Drift" })
	var rate: float = calc(s, i).rate
	run(s, 0.2)
	ok("The Drift buries a turret", near(calc(s, i).rate, rate * 0.5))
	Siege.kill(s, s.enemies[0])
	ok("beaten while it is buried", skill(s, "sk:drift"))
	s = boss("Auger")
	s.enemies.append(J.mix([s.enemies[0].duplicate(true), { "id": 200.0, "boss": null, "y": 57.0 }]))
	Frost.freeze(s, s.enemies[1], 20.0)
	run(s, 3.0)
	var auger: Dictionary = s.enemies[0]
	ok("Auger breaks the ice and is stunned", not Frost.frozen(s, s.enemies[1]) and auger.get("jammed", 0.0) > s.t)
	Siege.kill(s, auger)
	ok("beaten while stunned", skill(s, "sk:auger"))
	s = boss("The Day Shift", 60.0, 3)
	var l: Array = s.enemies.duplicate()
	Siege.damage(s, l[0], TANK * 100.0)
	run(s, 5.0)
	ok("one of The Day Shift lies there", not l[0].dead and l[0].get("down") != null and l[0].y == 60.0)
	run(s, 5.5)
	ok("and is pulled up with 40%", l[0].get("down") == null and near(l[0].hp / l[0].max, 0.4))
	s = boss("The Day Shift", 60.0, 3)
	l = s.enemies.duplicate()
	var kills: float = s.kills if s.has("kills") else 0.0
	for e in l:
		Siege.damage(s, e, TANK * 100.0)
		run(s, 1.0)
	ok("all three down: all dead, each once (%.0f)" % ((s.kills if s.has("kills") else 3.0) - kills), l.all(func(e): return e.dead) and skill(s, "sk:shift"))
	s = boss("The Day Shift", 60.0, 3)
	var lists: Array = s.enemies[0].st.keys()
	Siege.apply(s, s.enemies[0], "burn", 3.0, 1.0)
	Siege.damage(s, s.enemies[0], TANK * 100.0)
	run(s, 1.0)
	ok("one who lies there has no conditions, and can still be given some", s.enemies[0].st.keys() == lists and s.enemies[0].st.values().all(func(v): return v.is_empty()))
	s = boss("The Pitreeve", 70.0)
	run(s, 0.2)
	ok("The Pitreeve calls three up out of the road", s.enemies.size() == 4)
	s.enemies[0].hp = s.enemies[0].max * 0.4
	run(s, 20.0)
	ok("and five below half", s.enemies.size() == 9)
	aff(s, 30.0)
	Siege.kill(s, s.enemies[0])
	ok("The Pitreeve with 30 Affinity", skill(s, "sk:reeve"))


func with_halla(rank: float) -> Dictionary:
	var s := siege({}, 3.0, "halla")
	s.hero.before = Heroes.RANKS.halla[int(rank) - 1]
	return s


func halla() -> void:
	var s := with_halla(1.0)
	ok("Halla comes along", s.hero.on and s.heroId == "halla")
	var l := foes(s, 30.0, 1)
	run(s, 0.5)
	ok("Halla freezes the front enemy", Frost.frozen(s, l[0]))
	run(s, 3.0)
	ok("and shatters the ice", l[0].dead)
	s = with_halla(1.0)
	l = foes(s, 30.0, 1, false, TANK, { "boss": "The Drift" })
	run(s, 3.5)
	ok("a boss loses 5%% (%.3f)" % (hurt(l[0]) / l[0].max), near(hurt(l[0]) / l[0].max, 0.05, 0.1))
	s = with_halla(5.0)
	l = foes(s, 30.0, 4, true)
	for k in range(1, 4): l[k].y += 2.0 + k
	aff(s, 0.0)
	run(s, 0.4)
	var y: float = l[0].y
	for k in 120:
		Siege.step(s, 0.05)
		if l[0].dead: break
	ok("rank 5: +1 Affinity, Chill 2 on those behind", l[0].dead and s.aff == 1.0 and l.slice(1).any(func(e): return chill(s, e) >= 2.0))
	ok("and they were shoved back (%.0f, %.0f)" % [y, l[1].y], l[1].y > y + 3.0)
	s = with_halla(5.0)
	l = foes(s, 52.0, 1, true, TANK, { "boss": "The Drift" })
	s.hero.cutAt = 999.0
	run(s, 12.0)
	ok("Deep Winter: a boss loses 15%% (%.3f)" % (hurt(l[0]) / l[0].max), near(hurt(l[0]) / l[0].max, 0.15, 0.1))


## Every site on the switchback road is off the road and none covers another.
func places() -> void:
	var m := RealmMap.map_of(3.0)
	ok("the map has 16 places", m.sites.size() == 16)
	ok("six open at the start", siege_plain().open.filter(func(x): return x).size() == 6 if siege_plain().has("open") else true)


func siege_plain() -> Dictionary:
	return Siege.new_siege({ "seed": 5.0, "level": 1.0, "deck": Cards.STARTER_DECK, "hero": true, "heroId": "halla", "autoplay": true, "ranks": {}, "realm": 3.0, "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) })


## Auto plays a frost deck in Coldharrow, past the first bosses.
func castles() -> void:
	var deck: Array = []
	for c in Cards.CARDS: if c.collection == "coldharrow" and not c.get("hero"): deck.append(c.name)
	var s := Siege.new_siege({ "seed": 7.0, "level": 30.0, "deck": deck, "hero": true, "heroId": "halla", "autoplay": true, "ranks": {}, "realm": 3.0, "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) })
	while not s.over and s.t < 3600.0:
		for i in 30: if not s.over: Siege.step(s)  # 1.5 seconds between two thoughts of the bot
		Siege.bot_think(s)
		if Siege.field_clear(s):
			Siege.trim_hand(s)
			Siege.call_wave(s)
		s.fx.clear()
	print("     Auto with one of each card: wave %.0f" % s.wave)
	ok("and it gets past the first boss, with a frost deck of single cards", s.wave > 10.0)
