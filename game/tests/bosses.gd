extends "res://tests/kit.gd"
## Checks what bosses do: their pace in turns, the wind-up and how it is broken, each boss's power, what they give back, and trophies.


func go() -> void:
	paces()
	winds_up()
	fog()
	belly()
	chain()
	thieves()
	mother()
	desert()
	harvest()
	mine()
	last_turret()
	saved()
	trophies()


## A bench with these turrets, and a boss who walks, `y` from the gate.
func fight(boss: String, y: float, turrets := 4, more := {}) -> Dictionary:
	var realm: int = range(4).filter(func(r): return Lane.BOSSES[r].values().any(func(b): return b.name == boss))[0]
	var s := bench({ "realm": float(realm), "hero": more.has("hero") })
	for i in turrets: put(s, "Archer Loft")
	s.hand = []
	s.enemies = []
	s.queue = []
	var b: Dictionary = J.find(Lane.BOSSES[int(s.realm)].values(), func(x): return x.name == boss)
	var e := Lane.mob(s, 10.0, s.t)
	e.merge(J.mix([{ "id": J.post(s, "eid", 1.0), "boss": boss, "nth": 10.0, "y": y, "x": 0.5, "hp": 1e9, "max": 1e9, "atk": 0.0,
		"skillT": s.t, "swift": b.get("swift", false),
		"armoured": b.get("armoured", false) }, more]), true)
	s.enemies = [e]
	s.still = true
	return s


func foe_(s: Dictionary) -> Dictionary: return s.enemies[0]


func pass_(s: Dictionary, secs: float) -> void:
	for i in roundi(secs / Num.N.tick):
		Siege.step(s)
		s.fort.hp = s.fort.max


func kills(s: Dictionary, e: Dictionary) -> void:
	e.hp = 0.0
	Hurt.kill(s, e)


func said(s: Dictionary, what: String) -> bool:
	return s.fx.any(func(x): return x.e == what)


func paces() -> void:
	for realm in Lane.BOSSES:
		for b in realm.values():
			ok("%s takes %s turns" % [b.name, J.s(b.turns)], b.turns >= 1.5 and b.turns <= 6.0)
	var s := fight("Skerrow", 100.0, 0, { "skillT": 1e9 })
	var e := foe_(s)
	var from: float = s.t
	while not e.dead and s.t < from + 60.0: pass_(s, 0.05)
	ok("the standard boss walks the road in 3 turns (%.1fs)" % (s.t - from), near(s.t - from, 30.0, 0.05))
	for realm in Lane.BOSSES: for b in realm.values(): if b.name != "The Day Shift": ok("%s takes turns" % b.name, Bosses.turns(b.name))
	for name in Lane.REALM_BOSS: ok("%s has three acts" % name, Bosses.bars({ "boss": name }) == 3)


func winds_up() -> void:
	for how in ["stun", "ice"]:
		var s := fight("Skerrow", 60.0)
		var e := foe_(s)
		pass_(s, 0.5)
		ok("it winds up first", e.has("wind") and said(s, "windup") and not s.fogs)
		if how == "stun": Hurt.apply(s, e, "stun", 1.0, -1.0)
		else: Frost.freeze(s, e, 1.0, true)
		pass_(s, 0.2)
		ok("%s breaks it" % how, not e.has("wind") and said(s, "balk"))
		pass_(s, 6.0)
		ok("and it waits for its next turn", not s.fogs)
		pass_(s, 6.5)
		ok("which comes", not s.fogs.is_empty())


func fog() -> void:
	var s := fight("Skerrow", 60.0)
	pass_(s, 3.0)
	var e := foe_(s)
	if not ok("it breathes fog", s.fogs.size() == 1): return
	var at := Lane.ep(s, e)
	ok("a turret that has it further away can't see it", Vaelbrine.hides(s, e, { "x": at.x, "y": at.y - 16.0 }, 30.0))
	ok("one that has it in half its range can", not Vaelbrine.hides(s, e, { "x": at.x, "y": at.y - 14.0 }, 30.0))
	pass_(s, Vaelbrine.FOG_S)
	ok("the fog lifts", s.fogs.is_empty())


func belly() -> void:
	var s := fight("Barnacus", 60.0, 6)
	var e := foe_(s)
	pass_(s, 3.0)
	if not ok("Barnacus swallows a turret", e.get("belly", []).size() == 1 and Lane.turrets(s).size() == 5): return
	var pad: float = e.belly[0].pad
	var uid: float = e.belly[0].t.uid
	var was: float = e.hp
	var shots: Array = s.slots.duplicate()
	s.slots.fill(null)
	pass_(s, 2.5)
	ok("it shoots from inside", e.hp < was)
	s.slots = shots
	pass_(s, 30.0)
	ok("a third of them at most", e.belly.size() <= 2)
	kills(s, e)
	ok("when he bursts, it stands on its pad again, whole", s.slots[pad].uid == uid and s.slots[pad].hp == s.slots[pad].max and Lane.turrets(s).size() == 6)
	s = fight("Barnacus", 60.0, 6)
	e = foe_(s)
	pass_(s, 3.0)
	give(s, "Water Cannon", int(e.belly[0].pad))
	kills(s, e)
	ok("where something new stands, it takes another pad or goes to the discard pile",
		Lane.turrets(s).size() == 7 or s.discard.any(func(c): return c.name == "Archer Loft"))
	s = fight("Barnacus", 60.0, 6)
	e = foe_(s)
	pass_(s, 3.0)
	var had: int = s.discard.size()
	e.y = 0.01
	s.slots.fill(null)
	pass_(s, 0.2)
	ok("through the gate he digests it; its card was in the discard pile all along", e.dead and s.discard.size() == had)


func chain() -> void:
	var s := fight("Hullgrim", 0.0, 6)
	var e := foe_(s)
	e.y = 20.0 + J.reduce(Lane.turrets(s), 0.0, func(a, p): return maxf(a, Lane.stop_of(s, p[1])))
	pass_(s, 2.3)
	if not ok("Hullgrim chains a turret", e.get("hook") != null): return
	var pad := int(e.hook.pad)
	ok("the chained turret can't shoot", TurretStatus.stops(s, s.slots[pad], pad))
	var t: Dictionary = J.parse(SiegeSave.write(s))
	ok("a save keeps the chain", SiegeSave.read(J.json(t)).enemies[0].hook.pad == float(pad))
	var again := SiegeSave.read(J.json(t)) as Dictionary
	pass_(s, Vaelbrine.HAUL + 0.5)
	ok("he smashes it when he is there", s.slots[pad] == null and said(s, "smash") and Lane.turrets(s).size() == 5)
	e = foe_(again)
	give(again, "Iron Sights", pad)
	ok("a card on that turret snaps the chain", e.get("hook") == null and Hurt.stacks(again, e, "stun") > 0.0 and not e.armoured)
	pass_(again, Vaelbrine.FALL_S - 0.5)
	ok("he lies there without armour", not e.armoured and Hurt.stacks(again, e, "stun") > 0.0)
	pass_(again, 1.0)
	ok("and gets up with it", e.armoured and again.slots[pad] != null)


func thieves() -> void:
	for beaten in [true, false]:
		var s := fight("Skerrow's Brood", 60.0)
		var e := foe_(s)
		s.hand = [Fx.inst(s, "Trebuchet"), Fx.inst(s, "Trebuchet"), Fx.inst(s, "Trebuchet")]
		pass_(s, 2.3)
		if not ok("a thief takes a card", e.has("loot") and s.hand.size() == 2): return
		pass_(s, 12.0)
		ok("and no second one", s.hand.filter(func(c): return c.name == "Trebuchet").size() == 2)
		if beaten:
			kills(s, e)
			ok("beaten, it drops the card, free to play", s.hand.any(func(c): return c.name == "Trebuchet" and Piles.cost_of(s, c) == 0.0))
		else:
			e.y = 0.01
			s.slots.fill(null)
			pass_(s, 0.2)
			ok("through the gate, the card is spent", e.dead and s.ash.any(func(c): return c.name == "Trebuchet"))
	var bare := fight("Skerrow's Brood", 60.0)
	bare.hand = [Fx.inst(bare, "Trebuchet")]
	pass_(bare, 3.0)
	ok("the last card stays", bare.hand.size() == 1)


func mother() -> void:
	var s := fight("Drownmother", 80.0, 6)
	var e := foe_(s)
	pass_(s, 2.8)
	ok("first the tide", s.flood != null and s.flood.line == Vaelbrine.SHORE[0])
	var wet: Array = Lane.turrets(s).filter(func(p): return TurretStatus.stops(s, p[0], p[1]))
	ok("it stops the turrets at the shore and no other", wet.all(func(p): return Lane.pad_at(s, p[1]).x > s.flood.line) and wet.size() < 6)
	pass_(s, 6.5)
	ok("it goes back", s.flood == null)
	pass_(s, 4.0)
	ok("the next one comes further", s.flood != null and s.flood.line == Vaelbrine.SHORE[1])
	pass_(s, 6.0)
	var fallen := foes(s, range(8).map(func(i): return { "y": 50.0 + i, "stay": 0.0 }), { "hp": 100.0, "max": 100.0 })
	for x in fallen: kills(s, x)
	ok("she remembers the last 6", s.graves.size() == 6)
	s.enemies = [e]
	s.queue = []
	e.hp = e.max * 0.5
	e.skillT = s.t
	e.erase("wind")
	pass_(s, 2.8)
	var up: Array = s.enemies.filter(func(x): return x.get("shard") and not x.get("boss"))
	ok("below two thirds she calls them back with 40%% of their health (%d)" % up.size(),
		s.fx.filter(func(x): return x.e == "called").size() == 6 and up.size() >= 3 and up.all(func(x): return x.max == 40.0) and s.graves.is_empty())
	s.enemies = [e]
	e.hp = e.max * 0.2
	e.skillT = s.t
	e.erase("wind")
	pass_(s, 0.5)
	ok("below one third she reaches for the strongest turret", e.get("wind") == "drown" and s.slots[e.mark] != null)
	e.hp -= e.max * 0.16
	pass_(s, 0.1)
	ok("a heavy blow makes her let go", not e.has("wind") and Lane.turrets(s).size() == 6)
	e.turn = 2.0
	e.skillT = s.t
	pass_(s, 3.3)
	ok("else it is lost", Lane.turrets(s).size() == 5 and said(s, "drown"))
	e.hp = e.max * 0.2
	e.skillT = s.t
	e.erase("wind")
	s.fx.clear()
	s.graves = range(6).map(func(_i): return { "x": 0.5, "y": 90.0, "path": 0.0, "max": 1.0, "swift": false, "armoured": false, "ranged": false })
	var did := {}
	for i in 220:
		pass_(s, 0.05)
		e.hp = e.max * 0.2
	for ev in s.fx: if ev.e == "windup": did[ev.what] = did.get(ev.what, 0) + 1
	var hits: Dictionary = foes(s, [{ "y": 80.0 }], { "boss": "Drownmother", "act": 1.0, "hp": 900.0, "max": 900.0 })[0]
	var left := []
	for i in 3:
		Hurt.damage(s, hits, 1e6)
		left.append(roundf(hits.hp))
	ok("three health bars: the hardest hit empties one (%s)" % [left],
		left[0] == 600.0 and left[1] == 300.0 and hits.dead and s.fx.filter(func(x): return x.e == "act" and x.id == hits.id).size() == 2)
	ok("the acts add up: in the last one all three powers come within a turn (%s)" % [did], did.size() == 3)


## Sets a boss to its n-th act and lets it begin that act's own power now.
func act_(s: Dictionary, n: int) -> Dictionary:
	var e := foe_(s)
	e.act = float(n)
	e.hp = e.max * (1.0 - (n - 0.9) / 3.0)
	e.fresh = true
	e.erase("wind")
	e.skillT = s.t
	return e


func desert() -> void:
	var s := fight("Sirocco", 95.0, 8)
	var e := foe_(s)
	pass_(s, 3.2)
	ok("Sirocco dashes down the road", e.y < 95.0 - Vulkrave.RUSH + 1.0)
	var jammed: Array = Lane.turrets(s).filter(func(p): return p[0].get("sandTo", -1.0) > s.t)
	ok("and jams the turrets beside it (%d)" % jammed.size(), not jammed.is_empty() and jammed.all(func(p): return TurretStatus.stops(s, p[0], p[1])))
	s = fight("Sirocco", 95.0, 2)
	e = foe_(s)
	pass_(s, 0.5)
	Hurt.apply(s, e, "stun", 1.0, -1.0)
	pass_(s, 0.2)
	ok("stunned while it crouches, it lies there", said(s, "trip") and Hurt.stacks(s, e, "stun") >= 6.0 and not e.has("dash"))
	s = fight("Sirocco", 95.0, 0)
	e = foe_(s)
	put(s, "Spike Pit")
	var pit: Dictionary = Lane.forts(s)[0][0]
	pit.on = true
	pit.armed = false
	e.y = minf(Num.N.lane, Lane.stop_of(s, Lane.forts(s)[0][1]) + 18.0)
	e.path = Lane._site(s, Lane.forts(s)[0][1]).get("path", 0.0)
	pass_(s, 3.0)
	ok("a Trap on its way trips it", said(s, "trip"))

	s = fight("Shardmaw", 60.0, 0)
	e = foe_(s)
	pass_(s, 3.0)
	ok("Shardmaw keeps together while it is whole", not said(s, "shed"))
	e.hp = e.max * 0.7
	pass_(s, 3.3)
	var chunks: Array = s.enemies.filter(func(x): return x.has("mends"))
	ok("three chunks break off", chunks.size() == 3 and e.hp == e.max * 0.7)
	kills(s, chunks[0])
	pass_(s, 9.0)
	ok("two that crawl back mend a third of the 30%% it lost (%.2f)" % (e.hp / e.max), near(e.hp / e.max, 0.8, 0.01))

	s = fight("Vitrex", 60.0, 1)
	e = foe_(s)
	pass_(s, 1.8)
	ok("Vitrex raises the mirror", e.has("mirrorTo"))
	var t: Dictionary = Lane.turrets(s)[0][0]
	t.erase("stungAt")
	var was: float = t.hp
	var had: float = e.hp
	Hurt.source(s, "turret", t.card.name, t.uid)
	for i in 4: Hurt.damage(s, e, 50.0)
	ok("shots do nothing to it and hurt the turret, at most twice a second", e.hp == had and near(was - t.hp, t.max * Vulkrave.STING))
	for i in 3:
		e.mirrorTo = s.t + 4.0
		Hurt.source(s, "spell:Inferno", "Inferno")
		Hurt.damage(s, e, 50.0)
	ok("three spells break the mirror and the armour", e.cracks == 3.0 and not e.armoured and not e.has("mirrorTo"))
	pass_(s, 12.0)
	ok("for good", not e.has("mirrorTo") and not e.has("wind"))

	s = fight("Sirocco's Pack", 20.0, 2, { "hero": true })
	e = foe_(s)
	s.hero.on = true
	s.hero.hp = 1e6
	s.hero.max = 1e6
	Heroes.send(s, 0.0, 40.0)
	s.hero.at = 40.0
	e.skillT = 1e9
	pass_(s, 2.0)
	ok("the Pack turns back for your hero", e.y > 22.0)
	e.skillT = s.t
	pass_(s, 2.8)
	ok("leaps and bites", s.hero.hp <= 1e6 * (1.0 - Vulkrave.BITE) and absf(e.y - Heroes.at(s)) < 8.0)
	s = fight("Sirocco's Pack", 60.0, 2)
	pass_(s, 3.2)
	ok("without a hero it bites the nearest turret", said(s, "bite") and s.fx.any(func(x): return x.e == "bite" and x.has("pad")))
	solmara()


func solmara() -> void:
	var s := fight("Solmara", 80.0, 5)
	pass_(s, 2.8)
	ok("Heat Wave: a turret is back in the hand, red hot", s.hand.size() == 1 and s.hand[0].has("hotTo") and Lane.turrets(s).size() == 4)
	var had: int = s.discard.size()
	foe_(s).skillT = 1e9
	pass_(s, Vulkrave.HOT_S)
	ok("and lost when it isn't played", s.hand.is_empty() and s.discard.size() == had + 1)
	s = fight("Solmara", 80.0, 5)
	while s.hand.size() < s.handMax: s.hand.append(Fx.inst(s, "Trebuchet"))
	had = s.discard.size()
	pass_(s, 2.8)
	ok("also into a full hand", s.hand.size() == s.handMax + 1 and s.discard.size() == had - 1)
	s = fight("Solmara", 80.0, 6)
	put(s, "Mana Well")
	act_(s, 2)
	pass_(s, 2.0 + Vulkrave.BEAM_S + 0.3)
	var hot: Array = Lane.turrets(s).filter(func(p): return p[0].has("litTo"))
	ok("the beam overheats all but those in the shade (%d of 6)" % hot.size(),
		said(s, "noon") and hot.size() == Lane.turrets(s).filter(func(p): return not Vulkrave.shaded(s, p[1])).size() and s.beam == null)
	s = fight("Solmara", 80.0, 6)
	var e := act_(s, 3)
	pass_(s, 3.3)
	ok("her last act takes two at once", Lane.turrets(s).size() == 4 and s.hand.size() == 2)
	ok("and hits on her count double", Vulkrave.bare(e) == 2.0 and Vulkrave.bare({ "boss": "Solmara" }) == 1.0)


func harvest() -> void:
	var s := fight("The Yoke", 0.0, 3)
	var e := foe_(s)
	e.y = 22.0 + J.reduce(Lane.turrets(s), 0.0, func(a, p): return maxf(a, Lane.stop_of(s, p[1])))
	var stood: Array = Lane.turrets(s).map(func(p): return p[1])
	pass_(s, 3.2)
	var now: Array = Lane.turrets(s).map(func(p): return p[1])
	ok("an ox tosses a turret onto another pad", said(s, "toss") and now.size() == 3 and now != stood)
	var twin: Dictionary = e.duplicate(true)
	twin.id = 999.0
	s.enemies.append(twin)
	kills(s, e)
	ok("the last ox runs twice as fast", twin.hurry == Thornmarch.FURY)
	s = fight("The Tattered Man", 60.0)
	s.hand = [Fx.inst(s, "Trebuchet"), Fx.inst(s, "Trebuchet"), Fx.inst(s, "Trebuchet")]
	s.mana = 99.0
	pass_(s, 1.8)
	var on: Array = range(s.hand.size()).filter(func(i): return s.hand[i].get("crow"))
	if ok("a crow lands on a card", on.size() == 1):
		ok("that card can't be played", not CardPlay.play(s, on[0], Lane.free_pad(s)))
		ok("play the one beside it", CardPlay.play(s, 1 if on[0] != 1 else 0, Lane.free_pad(s)))
		ok("and the crow is gone", not s.hand.any(func(c): return c.get("crow")))
	s = fight("Coulter the Ploughman", 0.0, 1)
	e = foe_(s)
	put(s, "Spike Pit")
	var pit: Array = Lane.forts(s)[0]
	pit[0].on = true
	pit[0].armed = false
	e.y = Lane.stop_of(s, pit[1]) + 14.0
	e.path = Lane._site(s, pit[1]).get("path", 0.0)
	var had: float = e.hp
	pass_(s, 2.2)
	ok("Coulter dives", Lane.under(s, e))
	pass_(s, 4.0)
	ok("and tears out a Trap, which goes off in his face", Lane.forts(s).is_empty() and e.hp < had and not Lane.under(s, e))
	s = fight("The Gleaners", 60.0, 0)
	e = foe_(s)
	s.mana = 3.0
	pass_(s, 2.3)
	ok("a gleaner takes a crystal", s.mana == 2.0 and e.sack == 1.0)
	kills(s, e)
	ok("and drops two", s.mana == 4.0)
	hayward()


func hayward() -> void:
	var s := fight("The Hayward", 80.0, 0)
	var e := foe_(s)
	pass_(s, 2.3)
	ok("a hedge grows", s.hedges.size() == 1)
	var h: Dictionary = s.hedges[0]
	ok("shots at those behind the hedge hit the hedge", Thornmarch.in_way(s, { "y": h.y + 5.0 }) == h and Thornmarch.in_way(s, { "y": h.y - 1.0 }) == null)
	act_(s, 2)
	pass_(s, 2.3)
	ok("he steps out of it", said(s, "step") and e.y < h.y + 2.0)
	Thornmarch.cuts(s, h, 1e12)
	ok("and it can be cut down", s.hedges.is_empty())
	act_(s, 3)
	pass_(s, 2.3)
	ok("without one he raises one", s.hedges.size() == 1 and not e.has("shellTo"))
	act_(s, 3)
	pass_(s, 2.7)
	ok("with one he wears it", s.hedges.is_empty() and e.shell == 1.0)
	var i := put(s, "Archer Loft")
	var t: Dictionary = s.slots[i] if i is int else Lane.turrets(s)[0][0]
	Hurt.source(s, "turret", t.card.name, t.uid)
	Hurt.damage(s, e, 10.0)
	ok("which pricks a turret that hits him", t.hp < t.max)


func mine() -> void:
	var s := fight("The Cage", 40.0, 1, { "hero": true })
	var e := foe_(s)
	s.hero.on = true
	Heroes.send(s, 0.0, 40.0)
	s.hero.at = 40.0
	s.hero.merge(Heroes.point(s, 0.0, 40.0), true)
	var y: float = e.y
	pass_(s, 1.5)
	ok("The Cage stands while the doors open", e.y == y)
	pass_(s, 0.8)
	ok("lets two miners off", s.enemies.size() == 3)
	ok("and locks the hero in", Pit.locked(s) and not Heroes.here(s))
	var had: float = e.hp
	pass_(s, 0.5)
	ok("who hits it from inside", e.hp < had)
	pass_(s, Pit.LOCKED_S)
	ok("and gets out", Heroes.here(s) or Heroes.resting(s))
	s = fight("The Drift", 60.0, 8)
	e = foe_(s)
	pass_(s, 0.5)
	var side: float = e.side
	pass_(s, 2.8)
	var under: Array = Lane.turrets(s).filter(func(p): return p[0].get("snowed", -1.0) > s.t)
	ok("The Drift buries one side (%d)" % under.size(), not under.is_empty() and under.size() == Lane.turrets(s).filter(func(p): return Pit.on_side(s,
		p[1], side)).size())
	ok("where turrets can't shoot", under.all(func(p): return TurretStatus.stops(s, p[0], p[1])))
	s = fight("Auger", 80.0, 2)
	e = foe_(s)
	pass_(s, 4.3)
	ok("Auger drills a shaft", s.shafts.size() == 1 and e.y > 78.0)
	var came := foes(s, range(4).map(func(_i): return { "y": RealmMap.top(RealmMap.map_of(s.realm), 0.0) }), { "hp": 100.0, "max": 100.0 })
	pass_(s, 0.1)
	ok("half of those who come climb out there", came.filter(func(x): return x.y < 60.0).size() == 2)
	s = fight("Auger", 80.0, 2)
	e = foe_(s)
	pass_(s, 1.0)
	e.hp -= e.max * 0.13
	pass_(s, 0.2)
	ok("a heavy blow jams the drill", s.shafts.is_empty() and e.jammed > s.t)
	pitreeve()


func pitreeve() -> void:
	var s := fight("The Pitreeve", 80.0, 4)
	pass_(s, 2.3)
	ok("one ring: three miners", s.enemies.size() == 4)
	var e := act_(s, 2)
	pass_(s, 0.3)
	var pad := int(e.mark)
	ok("two rings: one turret is marked", e.wind == "two" and TurretStatus.of(s, pad).any(func(x): return x.id == "aimed"))
	give(s, "Iron Sights", pad)
	ok("a card on it saves it", not e.has("wind") and s.slots[pad] != null)
	act_(s, 2)
	var ash: int = s.ash.size()
	pass_(s, 4.3)
	ok("else it goes down the shaft for good", Lane.turrets(s).size() == 3 and s.ash.size() > ash)
	act_(s, 3)
	pass_(s, 2.8)
	ok("the whistle stops them all", Lane.turrets(s).all(func(p): return TurretStatus.stops(s, p[0], p[1])))


func last_turret() -> void:
	for b in ["Barnacus", "Hullgrim", "Drownmother", "Solmara", "The Pitreeve"]:
		var s := fight(b, 60.0, 1)
		foe_(s).hp *= 0.2 if Lane.REALM_BOSS.has(b) else 1.0
		pass_(s, 14.0)
		ok("%s never takes the last turret" % b, Lane.turrets(s).size() == 1)


func saved() -> void:
	var s := fight("Barnacus", 60.0, 6)
	pass_(s, 3.0)
	var same := SiegeSave.read(SiegeSave.write(s)) as Dictionary
	ok("a save keeps the belly", same.enemies[0].belly[0].t.uid == s.enemies[0].belly[0].t.uid)
	kills(same, foe_(same))
	ok("and it bursts after loading", Lane.turrets(same).size() == 6)


func trophies() -> void:
	for realm in Lane.BOSSES: for b in realm.values(): ok("%s has a trophy" % b.name, Spoils.HEIRLOOMS.any(func(h): return h.get("boss") == b.name))
	var s := fight("Skerrow", 60.0)
	Spoils.offer_spoils(s, "boss", 10.0, "Skerrow")
	ok("a mini-boss offers its trophy among 3", s.sp.picks[-1].offers.size() == 3 and s.sp.picks[-1].offers[0] == { "t": "heir", "id": "fogfin" })
	Spoils.offer_spoils(s, "boss", 50.0, "Drownmother")
	ok("a realm boss gives it", s.sp.heirs == ["wreckcrown"] and s.sp.picks.size() == 2)
	var d := Dynasty.new_dynasty()
	for realm in Lane.BOSSES: for b in realm.values(): d.led.life["b:" + b.name] = 1.0
	d.led.life["b"] = 99.0
	ok("no trophy is found any other way", Spoils.heir_pool(d).all(func(id): return not Spoils.HEIR[id].has("boss")))
	s = bench()
	s.still = true
	Spoils.add_heir(s, "fogfin")
	var e: Dictionary = standing(s, 40.0)[0]
	s.still = true
	s.trophyAt.fogfin = s.t
	pass_(s, 0.1)
	var was: float = e.y
	pass_(s, 1.0)
	ok("Skerrow's Fin: the first in line walks back", e.y > was + 2.0)
	s = bench()
	Spoils.add_heir(s, "maw")
	pass_(s, 0.1)
	s.trophyAt.maw = s.t
	for i in 2:
		e = standing(s, 0.01)[0]
		s.enemies = [e]
		var lives: float = s.fort.hp
		while not e.dead: Siege.step(s)
		ok("Maw of Barnacus: %s" % ["the gate swallows one", "but not the next"][i], (s.fort.hp == lives) == (i == 0))
	s = bench()
	Spoils.add_heir(s, "fluke")
	e = standing(s, 40.0)[0]
	s.trophyAt.fluke = s.t
	pass_(s, 0.1)
	ok("Hullgrim's Anchor: the strongest is chained", s.fx.any(func(x): return x.e == "chained"))
	s = bench({ "deck": Cards.STARTER_DECK.duplicate() })
	Spoils.add_heir(s, "jaws")
	s.hand = []
	s.still = true
	for x in standing(s, 40.0, 20): kills(s, x)
	ok("Thieves' Jaws: 20 enemies are a card", s.hand.size() == 1)
	s = bench()
	Spoils.add_heir(s, "wreckcrown")
	e = standing(s, 40.0)[0]
	was = e.y
	Trophies.surges(s)
	ok("Crown of Shipwrecks: a surge pulls them back", e.y > was + 3.0)
	others()


## The trophies of the other three realms.
func others() -> void:
	var s := bench()
	var i := put_best(s, "Archer Loft")
	s.t += 60.0
	var calm := func() -> Dictionary: return Turrets.tower_calc(s, i)
	var rate: float = calm.call().rate
	var dps := Turrets.tower_dps(s, i)
	Spoils.add_heir(s, "sandpaws")
	ok("Sirocco's Paws: not an old turret", calm.call().rate == rate)
	s.slots[i].builtAt = s.t
	ok("but a new one is twice as fast", near(calm.call().rate, rate * 2.0))
	Spoils.add_heir(s, "sunmask")
	ok("Mask of Solmara: the strongest deals 50% more", near(Turrets.tower_dps(s, i), dps * 3.0))
	Spoils.add_heir(s, "shardtooth")
	var l := foes(s, [{ "y": 50.0 }, { "y": 51.0 }, { "y": 90.0 }], { "hp": 1000.0, "max": 1000.0 })
	kills(s, l[0])
	ok("Shardmaw's Tooth cuts those beside it", near(l[1].hp, 900.0) and l[2].hp == 1000.0)
	Spoils.add_heir(s, "driftheart")
	s.trophyAt.driftheart = s.t
	Trophies.tick(s)
	ok("Heart of The Drift holds them", Hurt.stacks(s, l[1], "stun") > 0.0)
	Spoils.add_heir(s, "shiftrope")
	s.trophyAt.shiftrope = s.t
	Board.fall_pad(s, i)
	ok("The Long Rope pulls a turret back up", s.slots[i] != null)
	Board.fall_pad(s, i)
	ok("but not the next one", s.slots[i] == null)
	var most: float = s.manaMax
	Spoils.add_heir(s, "gleansack")
	ok("The Gleaners' Sack: 2 more crystals", s.manaMax == most + 2.0)
	Spoils.add_heir(s, "billhook")
	s.trophyAt.billhook = s.t
	Trophies.tick(s)
	ok("The Hayward's Billhook: a hedge of your own", s.ownHedge != null)
	Spoils.add_heir(s, "reevebell")
	s.hand = []
	s.deck = [Fx.inst(s, "Trebuchet")]
	s.trophyAt.reevebell = s.t
	Trophies.tick(s)
	ok("The Pitreeve's Bell: a card", s.hand.size() == 1)
	Spoils.add_heir(s, "crowcoat")
	s.discard = [Fx.inst(s, "Trebuchet")]
	s.plays = 4.0
	Trophies.played(s)
	ok("The Tattered Coat: one comes back", s.hand.size() == 2 and s.discard.is_empty())
	s = bench({ "hero": true })
	s.hero.on = true
	Spoils.add_heir(s, "cagekey")
	s.trophyAt.cagekey = s.t
	s.hero.hp = 0.0
	Heroes.tick(s, 0.05)
	ok("Key to The Cage: the hero is back", s.hero.hp == s.hero.max and Heroes.here(s))
