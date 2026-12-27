extends "res://tests/kit.gd"
## Checks the nine cards a deck can be built around: each does what its text says at every rank, none pays for itself without
## end, and they all work together.

const NINE: Array[String] = ["Abyssal Harpoon", "Moonwheel", "Grand Muster", "Caldera", "Linchpin", "The Warwolf", "The Old Barrow", "Mother Oak", "Crown Gear"]


func go() -> void:
	ok("nine cards",
		names(func(c): return c.get("since")) == names(func(c): return NINE.has(c.name))
		and NINE.all(func(n): return Cards.CARD.has(n) and Cards.CARD[n].rarity == "Rare"))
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
	var before: float = Siege.tower_calc(s, pad).shotDmg
	ok("Harpoon goes on a turret", give(s, "Abyssal Harpoon", pad))
	ok("Harpoon does nothing at first", near(Siege.tower_calc(s, pad).shotDmg, before, 0.01))
	var e := standing(s, beside(s, pad))
	run(s, 5.0)
	var q: Dictionary = s.slots[pad].equips[0]
	ok("no bonus from an enemy without Drag", not q.get("bite"))
	Siege.apply_on(s, e[0], { "drag": 5.0 }, 1.0, 999.0)
	run(s, 20.0)
	ok("bonus from a Dragged enemy: +%.0f%%" % (q.get("bite", 0.0) * 100.0), q.get("bite", 0.0) >= 0.05)
	ok("the bonus is the turret's damage", near(Siege.tower_calc(s, pad).shotDmg, before * (1.0 + q.bite), 0.01))
	var kept: float = q.bite
	Siege.clear_tower(s, pad)
	var c = J.find(s.discard + s.hand + s.deck, func(x): return x.name == "Abyssal Harpoon")
	ok("the card keeps the bonus when the turret goes", c != null and near(c.get("bite", 0.0), kept, 0.01))
	s = bench({ "ranks": { "Abyssal Harpoon": 3.0 } })
	pad = put_best(s, "Catapult")
	give(s, "Abyssal Harpoon", pad)
	standing(s, beside(s, pad))
	run(s, 20.0)
	ok("rank 3 sets up its own Drag, and shells count", s.slots[pad].equips[0].get("bite", 0.0) > 0.0)
	s = bench()
	pad = trap(s, "Spike Pit")
	ok("Harpoon goes on a Burst Trap", give(s, "Abyssal Harpoon", pad))
	e = standing(s, beside(s, pad))
	Siege.apply_on(s, e[0], { "drag": 5.0 }, 1.0, 999.0)
	run(s, 20.0)
	ok("a Burst counts too", s.back[pad].gear[0].get("bite", 0.0) > 0.0)


func moonwheel() -> void:
	var s := bench()
	s.affEl = "Water"
	ok("Swell every 10 without it", Siege.perk_every(s) == 10.0)
	var pad := trap(s, "Moonwheel")
	ok("Swell every 8 with it", Siege.perk_every(s) == 8.0)
	s.back[pad].lvl = 2.0
	ok("every 7 at level 2", Siege.perk_every(s) == 7.0)
	s.back[pad].lvl = 9.0
	ok("never under 5", Siege.perk_every(s) == 5.0)
	s.affEl = "Fire"
	ok("only for Swell", Siege.perk_every(s) == 10.0)
	# a Cistern pays as often as without the wheel
	var paid := []
	for wheel in [false, true]:
		s = bench()
		s.affEl = "Water"
		var c := trap(s, "Cistern")
		if wheel: s.back[trap(s, "Moonwheel")].lvl = 9.0
		s.aff = 0.0
		s.mana = 0.0
		var got := 0.0
		for k in 200:
			Siege.gain_affinity(s, 1.0)
			got += s.mana
			s.mana = 0.0
		paid.append(got)
		ok("the Cistern is there", c >= 0)
	ok("a Cistern pays the same under a Moonwheel (%s)" % [paid], paid[0] > 0.0 and absf(paid[1] - paid[0]) <= paid[0] / 20.0)
	s = bench()
	s.affEl = "Water"
	pad = trap(s, "Moonwheel")
	s.back[pad].lvl = 9.0
	ok("evolves", Evo.evolve(s, pad, 1))
	s.aff = 0.0
	var e := standing(s, beside(s, pad), 3)
	for k in 5: Siege.gain_affinity(s, 1.0)
	ok("The Drowned Moon Soaks and Drags everyone", e.all(func(x): return Siege.stacks(s, x, "soak") > 0.0 and Siege.stacks(s, x, "drag") > 0.0))


func muster() -> void:
	for rank in [1.0, 3.0]:
		var s := bench({ "ranks": { "Grand Muster": rank } })
		var pad := put_best(s, "Archer Loft")
		put_best(s, "Archer Loft")
		put_best(s, "Catapult")
		var e := standing(s, beside(s, pad), 2)
		var hp: float = e[0].hp
		ok("Grand Muster is cast", give(s, "Grand Muster"))
		run(s, 0.05)
		var one: float = 60.0 if rank == 1.0 else 80.0
		var hits: float = (hp - e[1].hp) / one
		ok("two kinds of card and itself: %.1f times %d" % [hits, one], hits >= 1.9 and hits < 6.5)
		ok("rank %d: %s" % [rank, "Spent" if rank == 1.0 else "comes back"], s.discard.any(func(c): return c.name == "Grand Muster") == (rank == 3.0))


func caldera() -> void:
	var s := bench()
	var pad := trap(s, "Caldera")
	var f: Dictionary = s.back[pad]
	var e := standing(s, beside(s, pad), 2)
	run(s, 12.0)
	ok("no Burst with nothing collected", e[0].hp == e[0].max)
	Siege.apply_on(s, e[0], { "burn": 6.0 }, 1.0, 1.0)
	f.t = 0.0
	f.armed = false
	run(s, 2.0)
	ok("Burn that ran out is collected: %s" % f.get("heap"), f.get("heap", 0.0) == 6.0)
	var hp: float = e[1].hp
	run(s, 4.6)
	ok("one Burst of 500 for each stack: %.0f" % (hp - e[1].hp), near(hp - e[1].hp, 3000.0, 0.6) and hp > e[1].hp)
	ok("then empty", f.heap == 0.0)
	Siege.apply_on(s, e[0], { "burn": 4.0 }, 1.0, 99.0)
	Siege.kill(s, e[0])
	ok("an enemy that dies leaves its Burn", f.heap == 4.0)
	Siege.apply_on(s, e[1], { "burn": 5.0 }, 1.0, 99.0)
	Siege.apply_on(s, e[1], { "soak": 1.0 }, 1.0, 99.0)
	run(s, 0.2)
	ok("Burn that turns to Steam counts: %s" % f.heap, f.heap == 9.0 or Siege.stacks(s, e[1], "burn") > 0.0)


func linchpin() -> void:
	var worth := []
	for with in [false, true]:
		var s := bench()
		var pin := trap(s, "Linchpin") if with else 0
		var far := -1
		for i in s.slots.size():
			if s.slots[i] == null and s.back[i] == null and (far < 0 or Siege.pad_at(s, i).y < Siege.pad_at(s, far).y): far = i
		if with:
			give(s, "Spike Pit", far)
			if not Siege.trap_on(s.back[far]): Siege.activate_pad(s, far)
		var e := standing(s, beside(s, pin))
		run(s, 12.0)
		worth.append(e[0].max - e[0].hp)
		if with:
			ok("copies one Trap", s.back[pin].mimics.size() == 1)
			ok("at half strength", near(Siege.f_mult(s, s.back[pin].mimics[0]), Siege.f_mult(s, s.back[far]) * 0.5, 0.01))
			trap(s, "Cistern")
			trap(s, "Linchpin")
			Siege.at_work(s)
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
		if not Siege.trap_on(s.back[pad]): Siege.activate_pad(s, pad)
		standing(s, beside(s, pin), 2)
		run(s, 6.0)
		ok("copies %s" % name, not Siege.trap_on(s.back[pad]) or s.back[pin].mimics.size() == 1)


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
		put_best(s, "Catapult")
		give(s, "Archer Loft", a)
		give(s, "Powder Pouch", a)
		var worn: int = s.slots[a].equips.size()
		var lv: float = s.slots[a].lvl
		ok("the Archer Loft has a second level", lv == 2.0)
		var to := -1
		for i in s.slots.size(): if s.slots[i] == null and s.back[i] == null: to = i
		var told = Siege.card_numbers(s, "The Warwolf")
		give(s, "The Warwolf", to)
		var w: Dictionary = s.slots[to]
		ok("the others are gone", s.slots.filter(func(t): return t != null).size() == 1)
		ok("it has their levels: %s" % w.lvl, w.lvl == 1.0 + lv + 1.0)
		ok("their cards are in the discard pile", s.discard.any(func(c): return c.name == "Catapult"))
		ok("rank %d: equips %s" % [rank, "move" if rank == 3.0 else "go too"], w.equips.size() == (worn if rank == 3.0 else 0))
		ok("the preview showed the levels", near(told.dps, Siege.tower_dps(s, to), 0.1 if rank == 1.0 else 0.5))
		put_best(s, "Archer Loft")
		give(s, "The Warwolf", to)
		ok("played again on itself: one more and theirs (%s)" % w.lvl, s.slots[to].lvl == 1.0 + lv + 1.0 + 2.0)
		standing(s, beside(s, to))
		run(s, 5.0)


func barrow() -> void:
	var s := bench()
	var pad := trap(s, "The Old Barrow")
	var f: Dictionary = s.back[pad]
	var e := standing(s, beside(s, pad), 6)
	run(s, 1.0)
	var first: float = (e[0].max - e[0].hp) / (1.0 + 0.05 * f.get("grow", 0.0))
	ok("hurts enemies in range: %.0f in a second" % first, near(first, 500.0, 0.3))
	var grew: float = f.get("grow", 0.0)
	Siege.kill(s, e[5])
	ok("a death in range is a wave of growth", f.grow == grew + 1.0)
	for k in 4: Siege.kill(s, e[4 - k])
	f.grow = 20.0
	var hp: float = e[0].hp
	run(s, 1.0)
	ok("20 waves of growth: twice the damage (%.0f, %.0f)" % [first, hp - e[0].hp], near(hp - e[0].hp, first * 2.0, 0.05))
	var left: float = f.left
	Siege.traps_age(s)
	ok("spends growth, not its waves", f.left == left and f.grow == 16.0)
	f.grow = 3.0
	Siege.traps_age(s)
	ok("too little growth: a wave goes", f.left == left - 1.0 and f.grow == 3.0)


func oak() -> void:
	var s := bench()
	var a := put_best(s, "Archer Loft")
	var b := put_best(s, "Catapult")
	trap(s, "Mother Oak")
	s.slots[a].grow = 10.0
	var rich: float = Siege.tower_dps(s, a)
	s.back[J.find_ix(s.back, func(f): return f != null)] = null
	ok("+3% damage for each wave of growth", near(rich, Siege.tower_dps(s, a) * 1.3, 0.01))
	s.slots[a].erase("grow")
	trap(s, "Mother Oak")
	Siege._oaks(s)
	ok("at least 2 waves of growth for each turret", s.slots[a].grow == 2.0 and s.slots[b].grow == 2.0)
	Siege.grow_tower(s, s.slots[a], 6.0)
	Siege._oaks(s)
	ok("as much as the best one: %s" % s.slots[b].grow, s.slots[b].grow == 8.0 and s.slots[a].grow == 14.0)
	Siege._oaks(s)
	ok("its own gift does not count again", s.slots[b].grow == 10.0)


func crown() -> void:
	var s := bench()
	var a := put_best(s, "Archer Loft")
	var b := put_best(s, "Catapult")
	var plain: float = Siege.tower_dps(s, b)
	give(s, "Powder Pouch", a)
	give(s, "Crown Gear", b)
	ok("half of a Powder Pouch comes along", Siege.equips_of(s, b).any(func(q): return q.name == "Powder Pouch" and q.get("part") == 0.5))
	ok("and makes the turret stronger", Siege.tower_dps(s, b) > plain)
	give(s, "Crown Gear", a)
	ok("a Crown Gear takes nothing from another", not Siege.equips_of(s, b).any(func(q): return q.name == "Crown Gear" and q.has("part")))
	var t := trap(s, "Spike Pit")
	ok("not on a Trap", not give(s, "Crown Gear", t))
	# every equip can be taken in part, on a turret that fights
	for name in Cards.CARD:
		if J.g(Cards.FX.get(name), "k") != "equip" or name == "Crown Gear": continue
		s = bench()
		a = put_best(s, "Archer Loft")
		b = put_best(s, "Catapult")
		give(s, "Crown Gear", b)
		var bare: float = Siege.tower_dps(s, b)
		s.slots[a].equips.append(Siege.inst(s, name))
		var now: float = Siege.tower_dps(s, b)
		s.slots[a].equips = []
		s.slots[b].equips.append(Siege.inst(s, name))
		var all: float = Siege.tower_dps(s, b)
		ok("half of %s is no more than all of it" % name, now <= maxf(all, bare) * 1.001)


## Each one can be drawn from the pack of its realm, and from no other place.
func places() -> void:
	for n in NINE:
		var c: Dictionary = Cards.CARD[n]
		var r := float(Cards.REALMS.find(c.collection))
		ok("%s is in the %s pack" % [n, c.collection],
			Cards.cards_in(r + 1.0).any(func(x): return x.name == n) and not Cards.cards_in(r).any(func(x): return x.name == n))
		Siege.one_pace = true
		ok("%s is not in the recordings" % n, not Cards.cards_in(r + 1.0).any(func(x): return x.name == n))
		Siege.one_pace = false


## A siege with all of them, played twice from the middle, goes on the same.
func together() -> void:
	var s := bench()
	s.affEl = "Water"
	var a := put_best(s, "The Warwolf")
	var b := put_best(s, "Catapult")
	for n in ["Caldera", "Spike Pit", "The Old Barrow", "Linchpin", "Moonwheel", "Mother Oak"]: trap(s, n)
	give(s, "Abyssal Harpoon", a)
	give(s, "Crown Gear", b)
	standing(s, beside(s, a), 5, { "hp": 5000.0, "max": 5000.0 })
	Siege.apply_on(s, s.enemies[0], { "burn": 5.0, "drag": 3.0 }, 1.0, 3.0)
	run(s, 6.0)
	var t: Dictionary = s.duplicate(true)
	run(s, 30.0)
	run(t, 30.0)
	ok("the same siege goes on the same", s.wave == t.wave and s.kills == t.kills and s.enemies.size() == t.enemies.size() and near(s.aff, t.aff, 0.01))
