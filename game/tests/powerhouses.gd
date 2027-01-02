extends "res://tests/kit.gd"
## Checks the nine cards a deck can be built around: each does what its text says at every rank, none pays for itself without
## end, and they all work together.

const NINE: Array[String] = ["Abyssal Harpoon", "Moonwheel", "Grand Muster", "Caldera", "Linchpin", "The Warwolf", "The Old Barrow", "Mother Oak", "Crown Gear"]


func go() -> void:
	ok("nine cards",
		names(func(c): return c.get("since")) == names(func(c): return NINE.has(c.name))
		and NINE.all(func(n): return Epic.is_epic(n) and Cards.CARD[n].rarity == "Rare"))
	harpoon()
	moonwheel()
	muster()
	caldera()
	linchpin()
	pairs()
	warwolf()
	barrow()
	oak()
	crown()
	places()
	together()


func names(which: Callable) -> Array:
	return Cards.CARDS.filter(which).map(func(c): return c.name)


func harpoon() -> void:
	var s := bench()
	var pad := put_best(s, "Archer Loft")
	var before: float = Turrets.tower_calc(s, pad).shotDmg
	ok("Harpoon goes on a turret", give(s, "Abyssal Harpoon", pad))
	ok("Harpoon does nothing at first", near(Turrets.tower_calc(s, pad).shotDmg, before, 0.01))
	var e := standing(s, beside(s, pad))
	var q: Dictionary = s.slots[pad].equips[0]
	Hurt.apply_on(s, e[0], { "drag": 1.0 }, 1.0, 999.0)
	run(s, 5.0)
	ok("its hits Drag", Hurt.stacks(s, e[0], "drag") == 2.0)
	run(s, 20.0)
	ok("one enemy counts once, also with Drag from elsewhere: %s" % q.bite, near(q.bite, 0.01, 0.001))
	s.slots[pad].restUntil = s.t + 6.0
	run(s, 9.0)
	ok("and again once that Drag has worn off: %s" % q.bite, near(q.bite, 0.02, 0.001))
	e = standing(s, beside(s, pad), 3, { "hp": 1.0, "max": 1.0 })
	for x in e: x.st.drag = []
	run(s, 5.0)
	ok("so does each that dies of the hit: %s" % q.bite, q.bite >= 0.0499)
	ok("the bonus is the turret's damage", near(Turrets.tower_calc(s, pad).shotDmg, before * (1.0 + q.bite), 0.01))
	ok("a second Harpoon starts anew",
		(s.discard + s.hand + s.deck).filter(func(x): return x.name == "Abyssal Harpoon").map(func(x): return x.has("bite")) == [false])
	s = bench({ "ranks": { "Abyssal Harpoon": 3.0 } })
	pad = put_best(s, "Trebuchet")
	give(s, "Abyssal Harpoon", pad)
	standing(s, beside(s, pad), 4, { "hp": 1e9, "max": 1e9 })
	run(s, 6.0)
	ok("a shell counts each enemy it hits", near(s.slots[pad].equips[0].get("bite", 0.0), 0.08, 0.001))
	s = bench()
	pad = trap(s, "Spike Pit")
	ok("Harpoon goes on a Burst Trap", give(s, "Abyssal Harpoon", pad))
	e = standing(s, beside(s, pad))
	Hurt.apply_on(s, e[0], { "drag": 5.0 }, 1.0, 999.0)
	run(s, 20.0)
	ok("a Burst counts too", s.back[pad].gear[0].get("bite", 0.0) > 0.0)


func moonwheel() -> void:
	var s := bench()
	s.affEl = "Water"
	var e := standing(s, 60.0, 2)
	var pad := trap(s, "Moonwheel")
	for x in e: x.resist = 0.0
	var y: float = e[0].y
	Mana.swell(s)
	ok("a Water Surge pulls every enemy back 10%% of the path: %s" % (e[0].y - y), near(e[0].y - y, 10.0, 0.01) and near(e[1].y - y, 10.0, 0.01))
	s.back[pad].lvl = 2.0
	for x in e: x.resist = 0.0
	y = e[0].y
	Mana.swell(s)
	ok("and no further at level 2", near(e[0].y - y, 10.0, 0.01))
	ok("the bonus still comes every 10 Affinity", Mana.perk_every(s) == 10.0)
	var n: float = s.swells
	s.back[pad].lvl = 1.0
	s.enemies.clear()
	run(s, 20.0)
	ok("it waits while nobody is there", s.swells == n)
	standing(s, 60.0, 2)
	run(s, 25.0)
	ok("then a Water Surge comes every 12 seconds", s.swells == n + 2.0)
	s = bench()
	s.affEl = "Water"
	pad = trap(s, "Moonwheel")
	s.back[pad].lvl = 9.0
	ok("evolves", Evo.evolve(s, pad, 1))
	e = standing(s, 10.0, 3)
	Mana.swell(s)
	ok("The Drowned Moon Soaks and Drags everyone, and still pulls",
		e.all(func(x): return Hurt.stacks(s, x, "soak") > 0.0 and Hurt.stacks(s, x, "drag") > 0.0 and x.y > 10.0))


func muster() -> void:
	for rank in [1.0, 3.0]:
		var s := bench({ "ranks": { "Grand Muster": rank } })
		var pad := put_best(s, "Archer Loft")
		put_best(s, "Archer Loft")
		put_best(s, "Trebuchet")
		var e := standing(s, beside(s, pad), 2)
		var hp: float = e[0].hp
		ok("Grand Muster is cast", give(s, "Grand Muster"))
		ok("and stuns", Hurt.stacks(s, e[1], "stun") > 0.0)
		run(s, 0.05)
		var one: float = 100.0 if rank == 1.0 else 135.0
		var hits: float = (hp - e[1].hp) / one
		ok("two kinds of card and itself: %.1f times %d" % [hits, one], hits >= 1.9 and hits < 6.5)
		ok("rank %d: comes back" % rank, s.discard.any(func(c): return c.name == "Grand Muster"))


func caldera() -> void:
	var s := bench()
	var pad := trap(s, "Caldera")
	var f: Dictionary = s.back[pad]
	var e := standing(s, beside(s, pad), 2)
	Hurt.apply_on(s, e[0], { "burn": 6.0 }, 1.0, 1.0)
	f.t = 0.0
	f.armed = false
	f.heap = 0.0
	run(s, 2.0)
	ok("Burn that ran out is collected: %s" % f.get("heap"), f.get("heap", 0.0) == 6.0)
	ok("enemies in range burn", Hurt.stacks(s, e[1], "burn") == 1.0)
	var hp: float = e[1].hp
	run(s, 4.6)
	ok("one Burst of 500 for each stack: %.0f" % (hp - e[1].hp), near(hp - e[1].hp, 3000.0, 0.6) and hp > e[1].hp)
	ok("then empty", f.heap == 0.0)
	Hurt.apply_on(s, e[0], { "burn": 4.0 }, 1.0, 99.0)
	Hurt.kill(s, e[0])
	ok("an enemy that dies leaves its Burn: %s" % f.heap, f.heap >= 4.0)
	# played: all Burn on the map at once, on everyone
	s = bench()
	e = standing(s, 60.0, 2)
	Hurt.apply_on(s, e[0], { "burn": 5.0 }, 1.0, 99.0)
	hp = e[1].hp
	ok("Caldera is played", give(s, "Caldera", free_site(s, "Caldera")))
	ok("it Bursts with 5 stacks and 2 more, at level 2: %.0f" % (hp - e[1].hp), near(hp - e[1].hp, 1750.0 * 1.3, 0.1))
	ok("and took the Burn", Hurt.stacks(s, e[0], "burn") <= 1.0)


func linchpin() -> void:
	var worth := []
	for with in [false, true]:
		var s := bench()
		var pin := trap(s, "Linchpin") if with else 0
		var far := -1
		for i in s.slots.size():
			if s.slots[i] == null and s.back[i] == null and Lane.on_path(s, i) and (far < 0 or Lane.pad_at(s, i).y < Lane.pad_at(s, far).y): far = i
		if with:
			give(s, "Spike Pit", far)
		var e := standing(s, beside(s, pin))
		run(s, 12.0)
		worth.append(e[0].max - e[0].hp)
		if with:
			ok("copies one Trap", s.back[pin].mimics.size() == 1)
			ok("at half strength, and 30% more at level 2", near(Fx.f_mult(s, s.back[pin].mimics[0]), Fx.f_mult(s, s.back[far]) * 0.5 * 1.3, 0.01))
			give(s, "Spike Pit", free_site(s, "Spike Pit"))
			Traps.at_work(s)
			ok("two of the same count once", s.back[pin].mimics.size() == 1)
			Board.clear_fort(s, far)
			Traps.at_work(s)
			ok("and still when that Trap is gone", s.back[pin].mimics.size() == 1)
			trap(s, "Cistern")
			trap(s, "Linchpin")
			Traps.at_work(s)
			ok("copies no Monument and no other Linchpin", s.back[pin].mimics.size() == 1)
	ok("alone nothing, with a Spike Pit far away it hits: %s" % [worth], worth[0] == 0.0 and worth[1] > 0.0)
	# every Trap in the game can be copied
	for name in Cards.CARD:
		var fx = Cards.FX.get(name)
		if J.g(fx, "k") != "fort" or fx.get("monument") or fx.get("mimic"): continue
		var s := bench()
		var pin := trap(s, "Linchpin")
		var pad := put_best(s, name)
		if not ok("%s can be built" % name, pad >= 0): continue
		if not Fx.trap_on(s.back[pad]): Board.activate(s, s.back[pad], pad, "armed")
		standing(s, beside(s, pin), 2)
		run(s, 6.0)
		ok("copies %s" % name, not Fx.trap_on(s.back[pad]) or s.back[pin].mimics.size() == 1)


## Beside every other Trap, in a siege with an imbued card, where more of what lies on a building is looked at.
func pairs() -> void:
	for c in Cards.CARDS:
		if c.type != "Trap" or c.name == "Linchpin": continue
		var s := bench()
		s.sp.imbued = true
		trap(s, "Linchpin")
		standing(s, beside(s, trap(s, c.name)), 3)
		var heard := ears.heard.size()
		run(s, 1.0)
		ok("a Linchpin works beside %s" % c.name, ears.heard.size() == heard)


func warwolf() -> void:
	for rank in [1.0, 3.0]:
		var s := bench({ "ranks": { "The Warwolf": rank } })
		var a := put_best(s, "Archer Loft")
		put_best(s, "Trebuchet")
		give(s, "Archer Loft", a)
		give(s, "Powder Pouch", a)
		var worn: int = s.slots[a].equips.size()
		var lv: float = s.slots[a].lvl
		ok("the Archer Loft has a second level", lv == 2.0)
		var to := free_site(s, "The Warwolf")
		var told = Show.card_numbers(s, "The Warwolf")
		s.hand = [Fx.inst(s, "The Warwolf")]
		ok("costs 1 less for each turret", Piles.cost_of(s, s.hand[0]) == 5.0)
		s.hand = []
		standing(s, 50.0)
		give(s, "The Warwolf", to)
		var w: Dictionary = s.slots[to]
		ok("the others are gone", s.slots.filter(func(t): return t != null).size() == 1)
		ok("it has their levels: %s" % w.lvl, w.lvl == 1.0 + lv + 1.0)
		ok("their cards are in the hand", ["Trebuchet", "Archer Loft"].all(func(n): return s.hand.any(func(c): return c.name == n)))
		ok("and cost 1 this wave", s.hand.filter(func(c): return c.name == "Trebuchet").all(func(c): return Piles.cost_of(s, c) == 1.0))
		ok("their equips move", w.equips.size() == worn)
		ok("the preview showed the levels", near(told.dps, Turrets.tower_dps(s, to), 0.5))
		ok("rank %d: %d boulders" % [rank, s.lobs.size()], s.lobs.size() == (2 if rank == 1.0 else 4))
		s.wave += 2.0
		ok("later they cost what they did", s.hand.filter(func(c): return c.name == "Trebuchet").all(func(c): return Piles.cost_of(s, c) > 1.0))
		put_best(s, "Archer Loft")
		give(s, "The Warwolf", to)
		ok("played again on itself: one more and theirs (%s)" % w.lvl, s.slots[to].lvl == 1.0 + lv + 1.0 + 2.0)
		run(s, 5.0)
	var s := bench()
	var to := put_best(s, "The Warwolf")
	give(s, "The Warwolf", free_site(s, "The Warwolf"))
	ok("a Warwolf that is taken down does not come back to the hand", s.slots[to] == null and not s.hand.any(func(c): return c.name == "The Warwolf"))


func barrow() -> void:
	var s := bench()
	var pad := trap(s, "The Old Barrow")
	var f: Dictionary = s.back[pad]
	var e := standing(s, beside(s, pad), 6)
	run(s, 1.0)
	var first: float = (e[0].max - e[0].hp) / (1.0 + 0.05 * f.get("grow", 0.0))
	ok("hurts enemies in range: %.0f in a second" % first, near(first, 250.0, 0.3))
	var grew: float = f.get("grow", 0.0)
	Hurt.kill(s, e[5])
	ok("a death in range is a wave of growth", f.grow == grew + 1.0)
	for k in 4: Hurt.kill(s, e[4 - k])
	f.grow = 20.0
	var hp: float = e[0].hp
	run(s, 1.0)
	ok("20 waves of growth: twice the damage (%.0f, %.0f)" % [first, hp - e[0].hp], near(hp - e[0].hp, first * 2.0, 0.05))
	s = bench()
	s.kills = 57.0
	give(s, "The Old Barrow", free_site(s, "The Old Barrow"))
	ok("starts with a wave of growth for every 10 dead", s.back.any(func(x): return x != null and x.get("grow", 0.0) == 5.0))


func oak() -> void:
	var s := bench()
	var a := put_best(s, "Archer Loft")
	var b := put_best(s, "Rootwork Mortar")
	s.slots[a].grow = 0.0
	s.slots[b].grow = 0.0
	give(s, "Mother Oak", free_site(s, "Mother Oak"))
	ok("4 waves of growth for each turret", s.slots[a].grow == 4.0 and s.slots[b].grow == 4.0)
	Waves.earth_wave(s)
	ok("all Grow, twice as fast: %s, %s" % [s.slots[a].grow, s.slots[b].grow], s.slots[a].grow == 6.0 and s.slots[b].grow == 6.0)
	s.slots[a].grow = 10.0
	var rich: float = Turrets.tower_dps(s, a)
	s.back[J.find_ix(s.back, func(f): return f != null)] = null
	ok("+3% damage for each wave of growth", near(rich, Turrets.tower_dps(s, a) * 1.3, 0.01))
	Waves.earth_wave(s)
	ok("without it only what Grows does", s.slots[a].grow == 10.0 and s.slots[b].grow == 7.0)


func crown() -> void:
	var s := bench()
	var a := put_best(s, "Archer Loft")
	var b := put_best(s, "Trebuchet")
	var plain: float = Turrets.tower_dps(s, b)
	give(s, "Powder Pouch", a)
	give(s, "Crown Gear", b)
	ok("a whole Powder Pouch comes along", Reach.equips_of(s, b).any(func(q): return q.name == "Powder Pouch" and q.get("part") == 1.0))
	ok("and makes the turret stronger", Turrets.tower_dps(s, b) > plain)
	give(s, "Crown Gear", a)
	ok("a Crown Gear takes nothing from another", not Reach.equips_of(s, b).any(func(q): return q.name == "Crown Gear" and q.has("part")))
	var t := trap(s, "Spike Pit")
	ok("not on a Trap", not give(s, "Crown Gear", t))
	# every equip comes along whole, on a turret that fights
	for name in Cards.CARD:
		if J.g(Cards.FX.get(name), "k") != "equip" or name == "Crown Gear": continue
		s = bench()
		a = put_best(s, "Archer Loft")
		b = put_best(s, "Trebuchet")
		give(s, "Crown Gear", b)
		var bare: float = Turrets.tower_dps(s, b)
		s.slots[a].equips.append(Fx.inst(s, name))
		var now: float = Turrets.tower_dps(s, b)
		s.slots[a].equips = []
		s.slots[b].equips.append(Fx.inst(s, name))
		var all: float = Turrets.tower_dps(s, b)
		ok("%s does as much through the Crown Gear" % name, near(now, all, maxf(0.01, absf(all - bare) * 0.02)))


## Each one can be drawn from the pack of its realm, and from no other place.
func places() -> void:
	for n in NINE:
		var c: Dictionary = Cards.CARD[n]
		var r := float(Cards.REALMS.find(c.collection))
		ok("%s is in the %s pack" % [n, c.collection],
			Cards.cards_in(r + 1.0).any(func(x): return x.name == n) and not Cards.cards_in(r).any(func(x): return x.name == n))


## A siege with all of them, played twice from the middle, goes on the same.
func together() -> void:
	var s := bench()
	s.affEl = "Water"
	var a := put_best(s, "The Warwolf")
	var b := put_best(s, "Trebuchet")
	for n in ["Caldera", "Spike Pit", "The Old Barrow", "Linchpin", "Moonwheel", "Mother Oak"]: trap(s, n)
	give(s, "Abyssal Harpoon", a)
	give(s, "Crown Gear", b)
	standing(s, beside(s, a), 5, { "hp": 5000.0, "max": 5000.0 })
	Hurt.apply_on(s, s.enemies[0], { "burn": 5.0, "drag": 3.0 }, 1.0, 3.0)
	run(s, 6.0)
	var t: Dictionary = s.duplicate(true)
	run(s, 30.0)
	run(t, 30.0)
	ok("the same siege goes on the same", s.wave == t.wave and s.kills == t.kills and s.enemies.size() == t.enemies.size() and near(s.aff, t.aff, 0.01))
