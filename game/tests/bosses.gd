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
	last_turret()
	saved()
	trophies()


## A bench with these turrets, and a boss who walks, `y` from the gate.
func fight(boss: String, y: float, turrets := 4, more := {}) -> Dictionary:
	var s := bench()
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
	for b in Lane.BOSSES[0].values(): ok("%s takes turns" % b.name, Bosses.turns(b.name))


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
	ok("a turret far off can't see it", Vaelbrine.hides(s, e, { "x": at.x, "y": at.y - Vaelbrine.BESIDE - 1.0 }))
	ok("one beside it can", not Vaelbrine.hides(s, e, { "x": at.x, "y": at.y - Vaelbrine.BESIDE + 1.0 }))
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
	ok("through the gate he digests it: its card is in the discard pile", e.dead and s.discard.size() == had + 1)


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
		s.hand = [Fx.inst(s, "Ballista"), Fx.inst(s, "Ballista"), Fx.inst(s, "Ballista")]
		pass_(s, 2.3)
		if not ok("a thief takes a card", e.has("loot") and s.hand.size() == 2): return
		pass_(s, 12.0)
		ok("and no second one", s.hand.filter(func(c): return c.name == "Ballista").size() == 2)
		if beaten:
			kills(s, e)
			ok("beaten, it drops the card, free to play", s.hand.any(func(c): return c.name == "Ballista" and Piles.cost_of(s, c) == 0.0))
		else:
			e.y = 0.01
			s.slots.fill(null)
			pass_(s, 0.2)
			ok("through the gate, the card is spent", e.dead and s.ash.any(func(c): return c.name == "Ballista"))
	var bare := fight("Skerrow's Brood", 60.0)
	bare.hand = [Fx.inst(bare, "Ballista")]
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


func last_turret() -> void:
	for b in ["Barnacus", "Hullgrim", "Drownmother"]:
		var s := fight(b, 60.0, 1)
		foe_(s).hp *= 0.2 if b == "Drownmother" else 1.0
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
	for b in Lane.BOSSES[0].values(): ok("%s has a trophy" % b.name, Spoils.HEIRLOOMS.any(func(h): return h.get("boss") == b.name))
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
