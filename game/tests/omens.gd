extends "res://tests/kit.gd"
## Holds every Omen to what rules/omens.gd says it does in the odd cases, and plays whole castles under each: cards are neither lost nor
## doubled, a castle saved half-way goes on the same, and a castle without an Omen has nothing of them.
##   -s tests/omens.gd            all
##   -s tests/omens.gd -- cases   only the odd cases
##   -s tests/omens.gd -- castles 0 3   the first third of the castles


func go() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or args[0] == "cases": for case in [plain, said, payday, helping, chairs, slate, giants, toy, sneak, feet, variety, twins, twins_more,
		smith, star, prizes]: case.call()
	for i in Omens.ORDER.size(): if args.is_empty() or (args[0] == "castles" and i % int(args[2]) == int(args[1])): whole(Omens.ORDER[i])


# ---------------- tools ----------------
func under(omen := "", more := {}) -> Dictionary:
	var s := Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "deck": J.copy(Cards.STARTER_DECK), "hero": false, "realm": 0.0, "omen": omen }, more]))
	s.begun = true
	s.still = true
	open_pads(s, 6)
	return s


## Plays a card that wasn't in the deck. Gives whether it could be played.
func cast(s: Dictionary, card: String, pad := -1.0, mana := 99.0) -> bool:
	s.hand.append(Fx.inst(s, card))
	s.mana = mana
	return CardPlay.play(s, s.hand.size() - 1.0, pad)


func room(s: Dictionary, road := false) -> float:
	return J.find_ixi(s.slots, func(t, i): return t == null and s.back[i] == null and (not road or Lane.on_path(s, i)))


## One enemy that does nothing special, alone on the road.
func foe(s: Dictionary, more := {}) -> Dictionary:
	var e := Lane.mob(s, maxf(1.0, s.danger), s.t)
	e.merge({ "id": J.post(s, "eid", 1.0), "foe": "vae:mob", "x": 0.5, "path": 0.0 }, true)
	e.merge(more, true)
	s.enemies.append(e)
	return e


func call_(s: Dictionary, n := 1) -> void:
	for i in n:
		s.hand = s.hand.slice(0, 4)
		s.enemies = []
		s.queue = []
		call_wave(s)
		s.sp.picks = []


func names(a: Array) -> Array:
	return a.map(func(c): return c.name)


# ---------------- the odd cases ----------------
func plain() -> void:
	var s := under()
	ok("no Omen: the siege knows nothing of them", not s.omen and not s.om)
	ok("an unknown Omen is none", not under("nothing").omen)
	for id in Omens.ORDER: ok("%s has a name and a rule" % id, Omens.NAME.has(id) and Omens.SAY.has(id))
	ok("no hero, no Main Character", Omens.why_not("star", Cards.STARTER_DECK, false) != "" and Omens.why_not("star", Cards.STARTER_DECK, true) == "")
	ok("no Equips, no Clumsy Smith", Omens.why_not("smith", ["Archer Loft"], true) != "")


## The mana said to come next is what comes, and when.
func said() -> void:
	for id in ["", "payday", "forge"]:
		var s := under(id if id != "forge" else "")
		if not s.begun: Flow.begin(s)
		s.still = false
		if id == "forge":
			open_pads(s)
			put(s, "The Undying Forge")
			for f in s.back: if f != null: f.on = true
			s.wave = 3.0
			s.crystal = -9.0  # no crystal comes before it
		steps(s, 7)
		s.mana = 0.0
		var next: Dictionary = Flow.mana_ahead(s, 40.0)[0]
		var had: float = s.mana
		var t0: float = s.t
		while s.mana == had and s.t < t0 + 60.0: steps(s, 1)
		ok("+%s mana in %.1fs %s" % [J.s(next.n), next.left, id], s.mana - had == minf(next.n, s.manaMax - had) and absf(s.t - t0 - next.left) < 0.15)


func payday() -> void:
	var s := under("payday")
	ok("Payday: you can hold twice as much", s.manaMax == Num.N.manaMax * 2.0)
	s.mana = 0.0
	var got := []
	for i in 6:
		ok("Payday: the counter says when", Omens.count(s) == ("40s" if i % 2 == 0 else "20s"))
		for crystal in 4: ok("Payday: a crystal waits", Omens.crystal(s) == 0.0)
		call_(s)
		got.append(s.mana)
		s.mana = 0.0
	ok("Payday: nothing, then all that waited and 1 more", got == [0.0, 9.0, 0.0, 9.0, 0.0, 9.0])
	CardPlay.salvage(s, 0)
	ok("Payday: a discard pays at once", s.mana == CardPlay.salvage_mana(s))
	Mana.gain_mana(s, 50.0)
	ok("Payday: past the limit it is Affinity", s.mana == s.manaMax and s.aff > 30.0)
	open_pads(s)
	var pad := J.find_ixi(s.slots, func(_t, i): return Lane.fits(s, "Ember Vault", i))
	if ok("Payday: a Vault has a place", pad >= 0.0):
		cast(s, "Ember Vault", pad)
		for f in s.back: if f != null: f.on = true
		Mana.forts_changed(s)
		ok("Payday: a Vault's room is doubled too (%s)" % s.manaMax, s.manaMax > Num.N.manaMax * 2.0 and fmod(s.manaMax, 2.0) == 0.0)
	ok("Payday: a flying start isn't doubled",
		under("payday", { "skills": { "Kindled Start": 1.0 } }).mana == under("", { "skills": { "Kindled Start": 1.0 } }).mana)


func helping() -> void:
	var s := under("helping")
	call_(s)
	s.queue = []
	var e := foe(s, { "y": 60.0, "wave": 1.0, "carry": true, "shatter": 2.0, "again": true })
	Hurt.apply(s, e, "soak", 3.0, -9.0)
	var xp: float = s.xp
	Hurt.damage(s, e, 1e9)
	ok("Second Helping: it lies down and pays nothing yet", not e.dead and s.kills == 0.0 and s.xp == xp and e.carry and s.queue.is_empty())
	ok("Second Helping: a tenth of its health", is_equal_approx(e.hp, e.max * Omens.REST_HP))
	ok("Second Helping: nothing hits it while it lies there", Hurt.damage(s, e, 1e9) == 0.0 and Lane.live(s).is_empty() and Lane.alive(s).size() == 1)
	Lane.surface(s, e)
	ok("Second Helping: it can't be dug out", Lane.under(s, e))
	var y: float = e.y
	run(s, 0.5)
	ok("Second Helping: it doesn't walk", e.y == y)
	run(s, 1.0)
	ok("Second Helping: then it walks on, still Soaked", e.y < y and Hurt.stacks(s, e, "soak") > 0.0)
	Hurt.damage(s, e, 1e9)
	ok("Second Helping: the second time it is dead and pays once", e.dead and s.kills == 1.0 and s.xp > xp and s.queue.size() == 2)
	ok("Second Helping: of the two that come out, one gets up", s.queue.filter(func(x): return x.get("again")).size() == 1)
	var plain_foe := foe(s, { "y": 50.0, "again": false })
	Hurt.damage(s, plain_foe, 1e9)
	ok("Second Helping: every other enemy stays down", plain_foe.dead)
	s.bossKills = []
	var all := range(10).map(func(_i): return Lane.mob(s, 5.0, s.t))
	ok("Second Helping: it is every other one", range(1, 10).all(func(i): return all[i].again != all[i - 1].again))
	var b := foe(s, { "boss": "Skerrow", "y": 50.0, "wave": 10.0, "nth": 10.0 })
	Hurt.damage(s, b, 1e9)
	ok("Second Helping: a boss gets up, and is still there for the call button", not b.dead and Lane.boss_alive(s) and s.bossKills.is_empty())
	run(s, 1.1)
	Hurt.damage(s, b, 1e9)
	ok("Second Helping: and is beaten once", s.bossKills == ["Skerrow"])
	# Thorns knock it down with the very blow that takes the turret
	s = under("helping")
	cast(s, "Archer Loft", 0.0)
	e = foe(s, { "hp": 0.001, "atk": 1e12, "again": true })
	for up in range(5, 95):
		e.y = float(up)
		if RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, 0), Num.N.laneWidth) < Num.N.contact * 0.5: break
	Hurt.apply(s, e, "thorns", 50.0, 9.0)
	s.slots[0].hp = 0.001
	s.slots[0].cd = 1e9
	run(s, 0.3)
	ok("Second Helping: its last blow still counts", s.slots[0] == null and e.get("risen") and not e.dead)
	s = under("helping")
	e = foe(s, { "y": 60.0, "again": true })
	Hurt.damage(s, e, 1e9)
	ok("Second Helping: it counts once it stays down", s.kills == 0.0)


func chairs() -> void:
	var s := under("chairs")
	cast(s, "Archer Loft", 0.0)
	cast(s, "Water Cannon", 1.0)
	cast(s, "Archer Loft", 0.0)
	cast(s, "Tide Lens", 0.0)
	s.slots[0].hp -= 5.0
	var a: Dictionary = s.slots[0]
	var b: Dictionary = s.slots[1]
	var e := foe(s)
	e.lock = 0.0
	e.lockUid = a.uid
	e.tgt = 1.0
	call_(s, int(Omens.CHAIRS_EVERY) - 2)
	ok("Musical Chairs: nobody is marked yet", Omens.marked(s).is_empty())
	call_(s)
	var two := Omens.marked(s)
	two.sort()
	ok("Musical Chairs: the wave before, the two are marked", two == [0, 1])
	s.enemies = [e]
	var hp: float = a.hp
	Omens.swap(s, 0, 1)
	ok("Musical Chairs: they take level, equips and health along",
		is_same(s.slots[1], a) and is_same(s.slots[0], b) and a.lvl == 2.0 and a.equips.size() == 1 and a.hp == hp)
	ok("Musical Chairs: no enemy goes on hitting the wrong one", e.tgt == null and e.lock == null)
	Omens.swap(s, 0, 1)
	call_(s)
	ok("Musical Chairs: the marked ones swap with the next wave", is_same(s.slots[1], a) and is_same(s.slots[0], b))
	ok("Musical Chairs: and rest a while", a.restUntil == s.t + Omens.BREATH and b.restUntil == a.restUntil)
	# with one left nothing moves, and a Seed stays where it is
	Board.clear_tower(s, 1)
	call_(s, int(Omens.CHAIRS_EVERY) - 1)
	ok("Musical Chairs: with one turret left nothing moves", Omens.marked(s).is_empty())
	cast(s, "Thistle Seed", 2.0)
	ok("Musical Chairs: a Seed isn't asked to move", s.slots[2].get("sowAt") != null and Omens.marked(s).is_empty())
	cast(s, "Archer Loft", 3.0)
	two = Omens.marked(s)
	two.sort()
	ok("Musical Chairs: a new turret can be next", two == [0, 3])
	s = under("chairs")
	var trap := room(s, true)
	cast(s, "Spike Pit", trap)
	for i in 2: cast(s, "Archer Loft", room(s))
	call_(s, 5)
	ok("Musical Chairs: a Trap stays where it is", J.g(J.at(s.back, trap), "card").name == "Spike Pit")
	s = under("chairs")
	cast(s, "Archer Loft", 0.0)
	cast(s, "Water Cannon", 1.0)
	s.hero.job = 0
	s.hero.lvlOf = 1
	Omens.swap(s, 0, 1)
	ok("Musical Chairs: Marl and Odile keep their turret", s.hero.job == 1 and s.hero.lvlOf == 0)


func slate() -> void:
	var s := under("slate")
	s.hand[0].disc = 1.0
	s.hand[0].rip = 3.0
	var old: Array = s.hand.duplicate()
	var n: float = s.deck.size()
	call_wave(s)
	ok("Clean Slate: as many new cards as you held",
		s.hand.size() == 5 and not s.hand.any(func(c): return old.any(func(o): return o.uid == c.uid)))
	ok("Clean Slate: the old ones lie in the discard pile, plain again",
		s.discard.size() == 5 and s.discard.all(func(c): return c.disc == 0.0 and J.nn(c.get("rip"), 0.0) == 0.0) and s.deck.size() == n - 5)
	# the deck runs out: nobody loses a card
	s = under("slate")
	s.deck = s.deck.slice(0, 2)
	s.discard = []
	old = s.hand.duplicate()
	call_wave(s)
	ok("Clean Slate: with 2 cards left, 2 are swapped and the rest stay",
		s.hand.size() == 5 and s.hand.filter(func(c): return old.any(func(o): return o.uid == c.uid)).size() >= 3)
	var one := under("slate")
	one.hand[0].vanish = true
	var id: float = one.hand[0].uid
	call_wave(one)
	ok("Clean Slate: a card that isn't part of your deck stays", one.hand.any(func(c): return c.uid == id) and one.hand.size() == 5)
	s = under("slate")
	s.hand = []
	call_wave(s)
	ok("Clean Slate: an empty hand stays empty", s.hand.is_empty())
	s = under("slate")
	while s.hand.size() < s.handMax: Piles.draw_one(s)
	call_wave(s)
	ok("Clean Slate: a full hand stays full", s.hand.size() == s.handMax)


func giants() -> void:
	var s := under("giants")
	var plain_ := under()
	for w in 12:
		s.danger = s.wave + 1.0
		var p := Show.preview_wave(s)
		ok("Giants and Mice: wave %d's preview is right" % (w + 1), p.get("giants", false) == (w % 2 == 0) and p.crowd == (w % 2 == 1))
		s.enemies = []
		s.queue = []
		plain_.enemies = []
		plain_.queue = []
		for x in [s, plain_]:
			x.hand = []
			call_wave(x)
			x.sp.picks = []
		var small: Array = s.queue.filter(func(e): return not e.get("boss") and not e.get("elite"))
		var norm: float = Lane.mob(plain_, s.danger, s.t).max
		ok("Giants and Mice: %d enemies, as shown" % small.size(), s.queue.filter(func(e): return not e.get("boss")).size() == p.mobs)
		var hp: float = small.reduce(func(a, e): return a + e.max / (Num.N.rangedHp if e.get("ranged") else 1.0), 0.0)
		var part: float = small.size() / p.mobs
		ok("Giants and Mice: together a tenth weaker", is_equal_approx(hp, norm * Waves.mobs_for(s.danger, false, Waves.surge(s.band)) * part * Omens.TOUGH * Omens.SLIM))
		ok("Giants and Mice: and worth as much", is_equal_approx(small.reduce(func(a, e): return a + e.pay, 0.0), Waves.mobs_for(s.danger, false, Waves.surge(s.band)) * part))
		if s.danger == 10.0:
			for x in [s, plain_]: Waves._spawn_boss(x)
			ok("Giants and Mice: a boss is as under any Omen",
				is_equal_approx(s.queue.filter(func(e): return e.get("boss"))[0].max, plain_.queue.filter(func(e): return e.get("boss"))[0].max * Omens.TOUGH))
	ok("Giants and Mice: a head start pays the same", HeadStart.ahead_mana(20.0) == 40.0)


func toy() -> void:
	var s := under("toy")
	cast(s, "Archer Loft", 0.0)
	cast(s, "Water Cannon", 1.0)
	ok("New Toy: the last one built", Omens.toy(s) == 1)
	var now := Turrets.tower_dps(s, 1)
	cast(s, "Water Cannon", 2.0)
	ok("New Toy: more damage for one, less for the others", is_equal_approx(now * Omens.SULK, Turrets.tower_dps(s, 1) * Omens.TOY) and Omens.toy(s) == 2)
	var shown = Show.drop_preview(s, 0.0, "Archer Loft")
	cast(s, "Archer Loft", 0.0)
	ok("New Toy: leveling up counts as building", Omens.toy(s) == 0)
	ok("New Toy: the drag shows the number it will have", is_equal_approx(shown.after, Turrets.tower_dps(s, 0)))
	var fresh = Show.card_numbers(s, "Water Cannon")
	ok("New Toy: a card in hand shows the damage it will have, and showing changes nothing", fresh.dps > 0.0 and Omens.toy(s) == 0)
	Board.fall_pad(s, 0.0)
	ok("New Toy: if it falls, the one before it is the toy", Omens.toy(s) == 2)
	cast(s, "Oak Seed", 3.0)
	ok("New Toy: a Seed is none until it is a turret", s.slots[3].get("sowAt") != null and Omens.toy(s) == 2)
	Board.sprout(s, 3)
	ok("New Toy: then it is", Omens.toy(s) == 3)
	cast(s, "Tide Lens", 1.0)
	ok("New Toy: an Equip builds nothing", Omens.toy(s) == 3)
	cast(s, "Spike Pit", room(s, true))
	ok("New Toy: nor does a Trap", Omens.toy(s) == 3)


func sneak() -> void:
	var s := under("sneak")
	call_(s, 4)
	s.comesAt = s.t + Omens.EARLY + 5.0
	ok("Sneak Preview: its page says when", Omens.next(s) == "Skerrow walks down the path without attacking in 5s" and Omens.count(s) == "5s")
	s.comesAt = s.t + Omens.EARLY
	Waves.run(s)
	var e: Dictionary = s.queue.filter(func(x): return x.get("stroll"))[0]
	s.queue = []
	e.merge({ "id": 900.0, "foe": "vae:mob", "spawnAt": s.t, "y": 60.0 }, true)
	s.enemies = [e]
	ok("Sneak Preview: it is no boss yet", not Lane.boss_alive(s))
	cast(s, "Archer Loft", 0.0)
	var hp: float = s.slots[0].hp
	var fort: float = s.fort.hp
	Hurt.damage(s, e, e.max * 0.2 / s.mult)
	var left: float = e.hp / e.max
	for t in s.slots: if t != null: t.cd = 1e9
	run(s, 90.0)
	ok("Sneak Preview: it is past, and attacked nothing", s.enemies.is_empty() and s.slots[0].hp == hp and s.fort.hp == fort)
	ok("Sneak Preview: it was no kill", s.kills == 0.0 and s.bossKills.is_empty())
	s.hand = []
	s.enemies = []
	s.queue = []
	s.came = 1.0
	s.comesAt = s.t
	Waves.run(s)
	var b: Dictionary = s.queue.filter(func(x): return x.get("boss"))[0]
	ok("Sneak Preview: the damage stays (%.2f, %.2f)" % [left, b.hp / b.max], left < 0.85 and is_equal_approx(b.hp / b.max, left))
	# more than enough
	s = under("sneak")
	call_(s, 4)
	s.comesAt = s.t
	Waves.run(s)
	e = s.queue.filter(func(x): return x.get("stroll"))[0]
	s.queue = []
	e.merge({ "id": 900.0, "foe": "vae:mob", "spawnAt": s.t, "y": 60.0 }, true)
	s.enemies = [e]
	Hurt.damage(s, e, 1e9)
	ok("Sneak Preview: it can't be beaten early, it runs", not e.dead and e.gone and e.hp == e.max * Omens.HAD_ENOUGH and Hurt.damage(s, e, 1e9) == 0.0)
	var again = SiegeSave.read(SiegeSave.write(s))
	ok("Sneak Preview: a save keeps it", again.enemies[0].gone and again.omen == "sneak")
	run(s, 30.0)
	ok("Sneak Preview: and is gone", s.enemies.is_empty() and is_equal_approx(Omens.hurt_before(s, 10.0, 0), 1.0 - Omens.HAD_ENOUGH))
	# the one who harms nobody waits
	s = under("sneak")
	cast(s, "Archer Loft", 0.0)
	var at := 0.0
	for y in range(10, 95):
		at = float(y)
		if RealmMap.gap(Lane.ep(s, foe(s, { "y": at, "dead": true })), Lane.pad_at(s, 0), Num.N.laneWidth) < 5.0: break
	s.enemies = []
	var big := foe(s, { "y": at - 2.0, "stroll": "Skerrow", "ox": 0.0, "hp": 1e9, "max": 1e9 })
	var small := foe(s, { "y": at + 2.0, "hp": 1e9, "max": 1e9 })
	run(s, 1.5)
	ok("Sneak Preview: turrets shoot at the others first", small.hp < small.max and big.hp == big.max)
	small.dead = true
	run(s, 1.5)
	ok("Sneak Preview: and at the boss when nobody else is there", big.hp < big.max)


func feet() -> void:
	var s := under("feet", { "realm": 2.0 })
	run(s, 30.0)
	ok("Cold Feet: the clock waits for enemies", J.nn(s.om.get("clock"), 0.0) == 0.0)
	var e := foe(s, { "y": 70.0 })
	var at_gate := foe(s, { "y": 99.0, "atk": 0.0 })
	run(s, 7.0)
	at_gate.y = 99.0
	e.y = 95.0
	run(s, 9.9)
	var y: float = e.y
	at_gate.y = 99.0
	ok("Cold Feet: for 17 seconds they walk on", y < 95.0 and Omens.turns_in(s) < 0.2)
	run(s, 0.3)
	ok("Cold Feet: then all walk backwards", e.y > y - 0.5 and Omens.cold(s) and Omens.turns_in(s) == 0.0)
	y = e.y
	var fort: float = s.fort.hp
	var at_walls := foe(s, { "y": 0.0, "atk": 1e6 })
	run(s, 1.0)
	ok("Cold Feet: they attack nothing meanwhile", s.fort.hp == fort and at_walls.y > 0.0 and e.y > y)
	run(s, 1.4)
	ok("Cold Feet: no further than where they came in", at_gate.y <= Lane.top(s, at_gate))
	at_walls.dead = true
	s.om.clock = 18.0
	var dug := foe(s, { "y": 40.0, "burrowAt": 60.0, "burrowTo": 41.0 })
	run(s, 1.0)
	ok("Cold Feet: who came up out of the ground stays up", dug.y > 41.0 and not Lane.under(s, dug))
	var still := foe(s, { "y": 50.0 })
	Hurt.apply(s, still, "stun", 20.0, -9.0)
	s.om.clock = 17.5
	run(s, 1.0)
	ok("Cold Feet: a Stunned one stands", still.y == 50.0)


func variety() -> void:
	var s := under("variety")
	var of := func(name: String) -> float: return Piles.cost_of(s, Fx.inst(s, name))
	var loft: float = of.call("Archer Loft")
	var pit: float = of.call("Spike Pit")
	ok("Variety Show: the first card costs what it says", loft == Cards.CARD["Archer Loft"].cost)
	s.mana = 5.0
	s.hand = [Fx.inst(s, "Archer Loft")]
	CardPlay.play(s, 0.0, 0.0)
	ok("Variety Show: the same type costs more", of.call("Water Cannon") == Cards.CARD["Water Cannon"].cost + Omens.SAME)
	ok("Variety Show: another costs 1 less, never under 1", of.call("Spike Pit") == maxf(1.0, pit - 1.0))
	cast(s, "Tide Lens", 0.0)
	ok("Variety Show: it goes by the last card", of.call("Archer Loft") == maxf(1.0, loft - 1.0))
	CardPlay.salvage(s, 0.0)
	ok("Variety Show: a discard is no card played", s.om.kind == "Equip")
	call_(s)
	ok("Variety Show: a new wave forgets nothing", s.om.kind == "Equip")
	s.sp.freeNext = true
	ok("Variety Show: a free card stays free", of.call("Tide Lens") == 0.0)
	s.sp.freeNext = false
	s.hand = [Fx.inst(s, "Glass Obelisk")]
	s.mana = 4.0
	CardPlay.play(s, 0.0, 1.0)
	s = under("variety", { "seed": 9.0 })
	var plain_ := under("", { "seed": 9.0 })
	var alone := range(1, 5).map(func(w): return Waves.roll_plan(plain_, float(w)).signs)
	ok("Variety Show: the first waves have a sign each %s" % [s.plans.map(func(p): return p.signs)],
		alone.all(func(x): return x.is_empty()) and s.plans[0].signs.size() == 1)
	for w in range(1, 41):
		var p := Omens.signs(s, { "w": float(w), "signs": ["swift", "elite"] })
		if p.signs.size() != 3 or J.set_of(p.signs).size() != 3: ok("Variety Show: always one more, never the same twice", false)
	s.plan = null
	s = under("variety")
	s.hand = [Fx.inst(s, "Glass Obelisk")]
	s.mana = 4.0
	CardPlay.play(s, 0.0, 1.0)
	ok("Variety Show: a card for all your mana takes all your mana", s.mana == 0.0 and s.om.kind == "Turret")


func twins() -> void:
	var s := under("twins")
	var plain_ := under()
	var spot := Omens.twin_spot(s, "Trebuchet", 0)
	cast(s, "Trebuchet", 0.0)
	cast(plain_, "Trebuchet", 0.0)
	var t: Dictionary = s.slots[0]
	var u: Dictionary = s.slots[spot]
	ok("Two for One: the twin stands where the drag showed it",
		spot > 0 and u.card.name == "Trebuchet" and s.slots.filter(func(x): return x != null).size() == 2)
	ok("Two for One: both have half the health", absf(t.max - plain_.slots[0].max * 0.5) <= 1.0 and u.max == t.max and u.hp == u.max)
	ok("Two for One: and their share of the damage", is_equal_approx(Turrets.tower_dps(s, 0), Turrets.tower_dps(plain_, 0) * Omens.SHARED))
	cast(s, "Trebuchet", spot)
	ok("Two for One: a card on either levels up both",
		t.lvl == 2.0 and u.lvl == 2.0 and u.hp == u.max and s.slots.filter(func(x): return x != null).size() == 2)
	cast(s, "Tide Lens", 0.0)
	ok("Two for One: an Equip goes on one", t.equips.size() == 1 and u.equips.is_empty())
	var n: float = s.discard.size()
	Board.fall_pad(s, spot)
	ok("Two for One: the twin is no card (%d)" % (s.discard.size() - n), s.discard.size() == n)
	cast(s, "Trebuchet", 0.0)
	ok("Two for One: alone it still levels up, and brings no new twin", t.lvl == 3.0 and s.slots.filter(func(x): return x != null).size() == 1)
	n = s.discard.size()
	Board.fall_pad(s, 0.0)
	ok("Two for One: the turret's cards are in the discard pile already", s.discard.size() == n and n > 0.0)
	# no room
	s = under("twins")
	for i in s.slots.size(): if i > 0: s.back[i] = Board.new_fort(Fx.inst(s, "Spike Pit"), true)
	ok("Two for One: with no free place the drag shows no twin", Omens.twin_spot(s, "Archer Loft", 0) == -1)
	cast(s, "Archer Loft", 0.0)
	ok("Two for One: then it is built alone, and no Trap is pushed out",
		s.slots.filter(func(x): return x != null).size() == 1 and s.back.filter(func(x): return x != null).size() == s.back.size() - 1)
	Board.clear_fort(s, 3.0)
	cast(s, "Archer Loft", 0.0)
	ok("Two for One: a level up brings none later either", s.slots[3] == null)
	cast(s, "Water Cannon", 0.0)
	ok("Two for One: another turret on its pad does", s.slots[0].card.name == "Water Cannon" and s.slots[3].card.name == "Water Cannon")


func twins_more() -> void:
	# replacing one of two
	var s := under("twins")
	cast(s, "Archer Loft", 0.0)
	var j := Omens.other(s, s.slots[0])
	cast(s, "Water Cannon", 0.0)
	ok("Two for One: replacing one leaves its twin", s.slots[j].card.name == "Archer Loft" and Omens.other(s, s.slots[j]) == -1)
	ok("Two for One: and the new one has its own", s.slots.filter(func(x): return x != null and x.card.name == "Water Cannon").size() == 2)
	# a Seed
	s = under("twins")
	cast(s, "Oak Seed", 0.0)
	j = Omens.other(s, s.slots[0])
	ok("Two for One: a Seed brings a Seed", j > 0 and s.slots[j].card.name == "Oak Seed" and s.slots[j].sowAt == s.slots[0].sowAt)
	for i in [0, j]: Board.sprout(s, i)
	ok("Two for One: both grow, and are still twins", s.slots[j].card.name == s.slots[0].card.name and Omens.other(s, s.slots[j]) == 0)
	var pile: int = s.discard.size()
	Board.fall_pad(s, j)
	ok("Two for One: a grown twin leaves no card", s.discard.size() == pile)
	# different forms still level together
	s = under("twins")
	cast(s, "Archer Loft", 0.0)
	j = Omens.other(s, s.slots[0])
	for i in int(Evo.at) - 1: cast(s, "Archer Loft", 0.0)
	Evo.evolve(s, 0, 0)
	Evo.evolve(s, j, 1)
	cast(s, "Archer Loft", 0.0)
	ok("Two for One: twins may take different forms and still level together",
		s.slots[0].card.name != s.slots[j].card.name and s.slots[0].lvl == Evo.at + 1.0 and s.slots[j].lvl == Evo.at + 1.0)
	# built while a head start is spent, and what a skill puts there
	s = under("twins", { "ahead": 20.0 })
	s.begun = false
	HeadStart.skip_ahead(s, 20.0)
	cast(s, "Archer Loft", 0.0)
	j = Omens.other(s, s.slots[0])
	ok("Two for One: a head start's level is for both", s.slots[0].lvl == 2.0 and s.slots[j].lvl == 2.0)
	# Heat Wave: back to the hand comes only the card
	s = under("twins")
	cast(s, "Archer Loft", 0.0)
	j = Omens.other(s, s.slots[0])
	s.hand = []
	s.slots[0].paid = 0.0
	s.slots[0].seed = true
	var sun := { "id": 1.0, "boss": "Solmara", "mark": float(j), "markUid": s.slots[j].uid }
	Vulkrave.acts(s, sun, "heat")
	ok("Two for One: Heat Wave can't put a twin in your hand", s.slots[j] == null and s.hand.is_empty())
	# the spot on a place that is still shut
	s = under("twins", { "skills": { "Wide Walls": 1.0 } })
	var shut := Pads.open(s)
	ok("Two for One: a new pad shows its twin too", not shut.is_empty() and Omens.twin_spot(s, "Archer Loft", -1, shut[0]) >= 0)
	# The Warwolf stands alone, as its card says
	s = under("twins")
	cast(s, "Archer Loft", 0.0)
	ok("Two for One: The Warwolf brings no twin, and the drag shows none", Omens.twin_spot(s, "The Warwolf", 3) < 0)
	cast(s, "The Warwolf", 3.0)
	ok("Two for One: it takes down both of a pair, and counts both", s.slots.filter(func(x): return x != null).size() == 1 and s.slots[3].lvl == 3.0)


func smith() -> void:
	var s := under("smith")
	ok("Clumsy Smith: Equips cost 0",
		Piles.cost_of(s, Fx.inst(s, "Tide Lens")) == 0.0
		and Piles.cost_of(s, Fx.inst(s, "Archer Loft")) == Cards.CARD["Archer Loft"].cost)
	s.stoke = 1.0
	ok("Clumsy Smith: a Stoked one too", Piles.cost_of(s, Fx.inst(s, "Tide Lens")) == 0.0)
	s.stoke = 0.0
	ok("Clumsy Smith: not without something to put it on", not cast(s, "Tide Lens", 0.0, 0.0) and s.hand[-1].name == "Tide Lens")
	for i in 3: cast(s, ["Archer Loft", "Lock Keeper", "Water Cannon"][i], float(i))
	var trap := room(s, true)
	cast(s, "Spike Pit", trap)
	ok("Clumsy Smith: the drag promises no number", Show.drop_preview(s, 0.0, "Tide Lens") == null)
	for i in 60: cast(s, "Tide Lens", 0.0, 0.0)
	var many: Array = range(3).map(func(i): return s.slots[i].equips.size())
	ok("Clumsy Smith: any turret, as likely as another %s" % [many], many.min() >= 10 and many[0] + many[1] + many[2] == 60)
	ok("Clumsy Smith: a Trap only when no turret stands", J.arr(s.back[trap].get("gear")).size() == 0)
	for i in 3: Board.clear_tower(s, i)
	cast(s, "Tide Lens", 0.0, 0.0)
	ok("Clumsy Smith: then it is the Trap", J.arr(s.back[trap].get("gear")).size() == 1)
	ok("Clumsy Smith: the screen hears where it landed", s.fx.filter(func(f): return f.e == "smith")[-1].pad == trap)
	s.hand = []
	cast(s, "Archer Loft", 0.0)
	ok("Clumsy Smith: an epic Equip costs 0", cast(s, "Crown Gear", 0.0, 0.0))
	var back := J.find_ixi(s.hand, func(c, _i): return c.name == "Crown Gear")
	ok("Clumsy Smith: back in the hand it costs its mana, so it can't be played without end",
		Piles.cost_of(s, s.hand[back]) == Cards.CARD["Crown Gear"].cost and not CardPlay.play(s, back, 0.0))
	ok("Clumsy Smith: drawn from the deck again it costs 0", Piles.cost_of(s, Piles.clean(s.hand[back])) == 0.0)


func star() -> void:
	for id in Heroes.POST:
		var s := under("star", { "hero": true, "heroId": id })
		var p := under("", { "hero": true, "heroId": id })
		ok("Main Character: %s has its strength" % id,
			is_equal_approx(s.hero.max, p.hero.max * Omens.STAR) and is_equal_approx(s.eff.heroDmg, p.eff.heroDmg * Omens.STAR))
		cast(s, "Archer Loft", 0.0)
		s.slots[0].cd = 1e9
		var e := foe(s, { "y": Heroes.at(s) + 3.0, "hp": 1e12, "max": 1e12, "swift": true })
		s.hero.cutAt = INF  # Halla would freeze it first
		var hp: float = s.hero.hp
		run(s, 0.5)
		ok("Main Character: a Swift one stops at %s" % id, e.blocked and s.hero.hp < hp)
		e.dead = true
		var r := foe(s, { "ranged": true, "hp": 1e12, "max": 1e12 })
		var at: Dictionary = Lane.pad_at(s, 0)
		for y in range(5, 95):
			r.y = float(y)
			if RealmMap.gap(Lane.ep(s, r), at, Num.N.laneWidth) < 20.0: break
		hp = s.slots[0].hp
		for t in 20: Siege.step(s)
		ok("Main Character: ranged ones leave the turrets alone (%s)" % id, s.slots[0].hp == hp)
	# out: everything is as always
	var s := under("star", { "hero": true })
	s.hero.hp = 0.0
	run(s, 0.2)
	ok("Main Character: a hero who is out draws nobody", not Omens.star(s))
	# nobody holds a wave forever
	s = under("star", { "hero": true, "heroId": "marl" })
	var e := foe(s, { "y": 30.0, "atk": 0.0, "hp": 1e12, "max": 1e12 })
	run(s, 240.0)
	ok("Main Character: a wave can't stand still forever", e.y <= 0.0)
	# research learned in the middle of a siege keeps it
	s = under("star", { "hero": true })
	var top: float = s.hero.max
	Siege.study(s, { "Wellspring": 1.0 }, {}, {}, {})
	ok("Main Character: a skill learned meanwhile keeps the strength", is_equal_approx(s.hero.max, top) and is_equal_approx(s.eff.heroDmg, Omens.STAR))


# ---------------- between sieges ----------------
func prizes() -> void:
	var d := Dynasty.new_dynasty()
	var deck: Array = Cards.STARTER_DECK
	ok("Prizes: nothing before the third siege", not Prizes.due(d))
	d.sieges = 2.0
	ok("Prizes: then Omens", Prizes.due(d))
	var first := Prizes.offer(d, deck, true)
	ok("Prizes: three different new ones", first.size() == 3 and J.set_of(first).size() == 3)
	ok("Prizes: closing the game changes nothing", Prizes.offer(Dynasty.load_dynasty(J.json(d)), deck, true) == first)
	ok("Prizes: a deck without Equips is never offered the smith",
		not Prizes.offer(d, ["Archer Loft"], false).any(func(id): return id in ["smith", "star"]) and d.omens.offer.size() == 3)
	d.omens.for = -1.0
	# one siege after another: what isn't finished comes back, the rest is new
	var met := []
	for n in 4:
		var on := Prizes.offer(d, deck, true)
		ok("Prizes: siege %d offers the unfinished one and three new ones" % n,
			on.size() == (3 if n == 0 else 4) and (n == 0 or on[0] == met[-1])
			and not on.slice(on.size() - 3).any(func(id): return met.has(id)))
		Prizes.choose(d, on[-1])
		met.append(on[-1])
		d.sieges += 1.0
	Prizes.choose(d, "")
	ok("Prizes: a siege without an Omen forgets nothing", Prizes.offer(d, deck, true)[0] == met[-1])
	for id in Omens.ORDER.slice(0, 11): d.omens.marks[id] = d.omens.marks.get(id, 0.0)
	d.sieges += 1.0
	ok("Prizes: with too few new ones, unfinished ones come back", Prizes.offer(d, deck, true).size() == 4)
	# XP of a kill, but not of waves that are skipped
	var xp := []
	for id in ["", "toy"]:
		var one := under(id)
		var e := foe(one, { "y": 50.0, "wave": 5.0 })
		Hurt.damage(one, e, 1e9)
		xp.append(one.xp)
		xp.append(Hurt.kill_xp(one, 5.0, false))
	ok("Prizes: a kill under an Omen gives more XP", is_equal_approx(xp[2], xp[0] * Omens.LEARNED) and xp[0] > 0.0 and xp[1] == xp[3])
	# marks
	d = Dynasty.new_dynasty()
	d.sieges = 2.0
	Prizes.choose(d, "toy")
	var s := under("toy")
	s.begun = true
	s.t = 3000.0
	s.lived0 = 3000.0
	ok("Prizes: neither time nor a head start pays", Prizes.reach(d, s).is_empty() and Prizes.part(d, s) == 0.0)
	s.dealt = Prizes.needs(d, 0) - 1.0
	ok("Prizes: a little less damage than needed pays nothing", Prizes.reach(d, s).is_empty() and is_equal_approx(Prizes.to_next(d, s), 1.0))
	s.dealt += 1.0
	ok("Prizes: the damage of the first mark pays Shards", Prizes.reach(d, s).size() == 1 and d.meta.shards == 10.0)
	ok("Prizes: once", Prizes.reach(d, s).is_empty())
	s = SiegeSave.read(SiegeSave.write(s))
	s.dealt = Prizes.needs(d, 1) / 2.0
	ok("Prizes: the bar shows the part of the damage that is dealt", is_equal_approx(Prizes.part(d, s), 0.5))
	s.dealt = Prizes.needs(d, 4)
	var need := Prizes.needs(d, 0)
	ok("Prizes: the others all at once, if need be",
		Prizes.reach(d, s).size() == 4 and Prizes.finished(d, "toy") and d.meta.wonPacks == 2.0 and d.meta.rarePacks == 1.0
		and d.omens.picks.size() == 2)
	ok("Prizes: a finished Omen makes the others need more", is_equal_approx(Prizes.needs(d, 0), need * Prizes.HARDER))
	ok("Prizes: and the prizes of the others larger", Prizes.prize(d, 0).shards == 12.0 and Prizes.prize(d, 1).pack == 1.0)
	d.meta.rebirths = 2.0
	ok("Prizes: each reincarnation raises the first prize", Prizes.prize(d, 0).shards == 24.0 and Prizes.prize(d, 3).pack == 2.0
		and Prizes.prize(d, 3).rare == 1.0 and Prizes.prize(d, 4).relic == 1.0)
	ok("Prizes: and a reincarnation as much as it adds to the damage",
		is_equal_approx(Prizes.needs(d, 0), need * Prizes.HARDER * Dynasty.rebirth_boost(d).dmg / Num.heritage_dmg()))
	d.meta.rebirths = 0.0
	# a mark is as far from the one before as that is from its own: the same time of fighting
	var steps := range(4).map(func(i): return log(Prizes.needs(d, i + 1) / Prizes.needs(d, i)) / log(Num.of_realm("hpGrowth", 0.0)))
	ok("Prizes: every mark is about 10 Danger (2 minutes) after the last %s" % [steps], steps.all(func(x): return x > 9.5 and x < 12.5))
	# what counts as damage
	s = under("helping")
	var e := foe(s, { "y": 50.0, "hp": 100.0, "max": 100.0, "again": true })
	Hurt.damage(s, e, 1e9)
	ok("Prizes: a hit counts for no more than the enemy has health", s.dealt == 100.0)
	s.t += 2.0
	Hurt.damage(s, e, 1e9)
	ok("Prizes: and no enemy for more than its full health, even if it gets up again", e.dead and s.dealt == 100.0)
	d.omens.for = -1.0
	ok("Prizes: a finished one isn't offered again", not Prizes.offer(d, deck, true).has("toy"))
	# relics
	for n in 2:
		var three := Prizes.relic_offer(d)
		ok("Prizes: three relics to choose from",
			three.size() == 3 and three == Prizes.relic_offer(d) and not three.any(func(id): return d.omens.relics.has(id)))
		Prizes.take_relic(d, three[0])
	ok("Prizes: both come along", d.omens.carry.size() == 2 and Prizes.relic_offer(d).is_empty())
	ok("Prizes: none that spoils a siege from the start",
		not Prizes.pool(d).any(func(id): return Prizes.NEVER.has(id)) and Prizes.NEVER.all(func(id): return Spoils.HEIR.has(id)))
	d.omens.relics = ["coin", "spyglass", "feather", "lantern"]
	d.omens.carry = ["coin", "spyglass", "feather"]
	Prizes.swap(d, "lantern")
	ok("Prizes: a fourth takes the place of the first", d.omens.carry == ["spyglass", "feather", "lantern"])
	# a siege with every relic, one by one: as if it had been found there, also after learning a skill
	for h in Spoils.HEIRLOOMS:
		var a := under("", { "hero": true, "relics": [h.id] })
		var b := under("", { "hero": true })
		Spoils.add_heir(b, h.id)
		ok("Prizes: %s works from the start" % h.name,
			a.sp.heirs == [h.id] and a.eff == b.eff and a.manaMax == b.manaMax and a.pads.free == b.pads.free)
		for x in [a, b]: Siege.study(x, { "Wellspring": 1.0 }, {}, {}, {})
		ok("Prizes: %s stays when a skill is learned" % h.name, a.eff == b.eff and a.manaMax == b.manaMax and a.pads.free == b.pads.free)
	# a reincarnation
	d.level = Meta.level_cap(d.meta)
	d.meta.realms = 3.0
	if ok("Prizes: a new life can begin", Dynasty.can_reincarnate(d)):
		Dynasty.reincarnate(d, null, 1.0)
		ok("Prizes: a new life starts without relics and marks, with Omens from the first siege", d.omens == Prizes.fresh() and Prizes.due(d))
	var old := J.parse(J.json(Dynasty.new_dynasty())) as Dictionary
	old.erase("omens")
	ok("Prizes: a save from before Omens loads", Dynasty.load_dynasty(J.json(old)).omens == Prizes.fresh())


# ---------------- whole castles ----------------
## All your cards, wherever they are. What a card or turret made for this siege only doesn't count.
func cards(s: Dictionary) -> Array:
	var all := J.cat([s.hand, s.deck, s.discard])
	for t in s.slots: if t != null: all += J.cat([[t.card], t.copies, t.equips])
	for f in s.back: if f != null: all += J.cat([[f.card], f.copies, J.arr(f.get("gear"))])
	if s.hero.get("coat"): all.append(s.hero.coat)
	all += Bosses.carried(s) + s.ash  # a boss has them, or got through the gate with them
	var out := all.filter(func(c): return not c.get("vanish") and not c.get("grown")).map(func(c): return J.orr(c.get("sprout"), Evo.base(c.name)))
	out.sort()
	return out


func whole(id: String) -> void:
	var plain_: Array = Cards.CARDS.filter(func(c):
		return not c.get("hero") and ["spent", "fuse", "built", "copy"].all(func(k): return not J.g(Cards.FX.get(c.name), k))).map(func(c): return c.name)
	var sure: Array = Cards.CARDS.filter(func(c):
		return c.type == "Turret" and str(c.cost).to_float() == 3.0 and not c.get("hero") and not c.text.contains("Grow")).map(func(c): return c.name)
	for realm in Cards.REALMS.size():
		var r := Rng.new(realm * 7.0 + 3.0)
		# chance, but with turrets to begin with
		var deck := range(40).map(func(i): return sure[r.pick(sure.size())] if i < 10 else plain_[r.pick(plain_.size())])
		var s := under(id, { "realm": float(realm), "deck": deck, "hero": true, "level": [20.0, 45.0, 45.0, 45.0][realm],
			"heroId": ["tallow", "marl", "dace", "halla"][realm], "seed": 11.0 + realm })
		s.begun = false
		s.still = false
		var start := cards(s)
		start.sort()
		var again = null
		var next := 0.0
		var wrong := ""
		while not s.over and s.t < 420.0 and not wrong:
			for x in ([s, again] if again else [s]):
				Siege.step(x)
				if s.t >= next:
					Bot.think(x)
					Flow.begin(x)
				x.fx = []
			if s.t >= next:
				next = s.t + 1.5
				if not again and s.t > 150.0:
					_as_saved(s)
					again = SiegeSave.read(SiegeSave.write(s))
				if s.hand.size() > 40: wrong = "a hand without end"
				elif s.slots.size() != s.padIds.size() or s.back.size() != s.padIds.size(): wrong = "a pad is lost"
				elif not is_finite(s.mana) or s.mana < 0.0: wrong = "mana %s" % s.mana
				elif range(s.slots.size()).any(func(i): return s.slots[i] != null and s.back[i] != null and not s.back[i].get("under")):
					wrong = "two buildings on one pad"
				elif cards(s) != start: wrong = "cards lost or doubled: %s" % [_differs(start, cards(s))]
		ok("%s, realm %d: a whole castle to Danger %d %s" % [Omens.NAME[id], realm + 1, s.danger, wrong], not wrong and s.danger >= 5.0)
		if again and not wrong: ok("%s, realm %d: saved half-way it goes on the same" % [Omens.NAME[id], realm + 1],
			again.wave == s.wave and is_equal_approx(again.fort.hp, s.fort.hp) and is_equal_approx(again.xp, s.xp))


## Godot reads a number back with another last digit now and then, and in a long fight that grows. So the siege that goes on without a
## save gets the same last digits. What a save forgets it still has.
func _as_saved(x: Variant) -> void:
	for k in x if x is Dictionary else range(x.size()):
		if x[k] is Dictionary or x[k] is Array: _as_saved(x[k])
		elif x[k] is float:
			for i in 4: x[k] = J.parse(J.json([x[k]]))[0]


func _differs(a: Array, b: Array) -> Array:
	var gone := a.duplicate()
	var more := []
	for x in b:
		if gone.has(x): gone.erase(x)
		else: more.append(x)
	return ["gone", gone, "more", more]
