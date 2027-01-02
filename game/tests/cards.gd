extends "res://tests/kit.gd"
## One small try for every card whose effect no other card has: does it do what its text says?


func go() -> void:
	turrets()
	equips()
	counting_equips()
	clock_equips()
	water_spells()
	fire_spells()
	earth_spells()
	pack_spells()
	siege_spells()
	hand_spells()
	once_cards()
	traps()
	monuments()


## A bench of this one turret with n enemies that stand beside it. The turret's equips come along.
func post(card: String, worn := [], n := 1, more := {}) -> Array:
	var s := bench({ "level": 1.0 })
	var pad := put_best(s, card)
	for q in worn: Board.attach(s, s.slots[pad], Fx.inst(s, q), 0.0)
	return [s, pad, standing(s, beside(s, pad), n, more)]


func cast(s: Dictionary, card: String, target := -1.0, aim: Variant = null, pick := {}) -> bool:
	s.hand.push_front(Fx.inst(s, card))
	s.mana = 50.0
	return CardPlay.play(s, 0, target, aim, pick)


func dps(card: String, worn := [], secs := 20.0, n := 1) -> float:
	var x := post(card, worn, n)
	run(x[0], secs)
	return J.reduce(x[2], 0.0, func(a, e): return a + STAND - e.hp)


func turrets() -> void:
	var x := post("Archer Loft")
	var alone: float = Turrets.tower_calc(x[0], x[1]).rate
	for i in 2: put_best(x[0], "Archer Loft")
	var twins: float = x[0].slots.filter(func(t): return t != null).size() - 1.0
	ok("Archer Loft: 25%% faster for each other (%s)" % twins, near(Turrets.tower_calc(x[0], x[1]).rate, alone * (1.0 + 0.25 * twins)) and twins > 0.0)

	x = post("Reef Turret")
	x[0].aff = 10.0
	run(x[0], 0.2)
	var much: float = Turrets.tower_calc(x[0], x[1]).shotDmg
	x[0].aff = 0.0
	run(x[0], 0.2)
	ok("Reef Turret keeps its highest bonus", near(Turrets.tower_calc(x[0], x[1]).shotDmg, much))

	x = post("Pick Thrower")
	x[0].aff = 0.0
	var slow: float = Turrets.tower_calc(x[0], x[1]).rate
	x[0].aff = 25.0
	ok("Pick Thrower: 25 Affinity make it twice as fast", near(Turrets.tower_calc(x[0], x[1]).rate, slow * 2.0))

	var s := siege()
	s.aff = 17.0
	var pad := put(s, "Assay Tower")
	ok("Assay Tower: 17 Affinity are 3 levels", s.slots[pad].lvl == 4.0 and s.aff < 5.0)

	x = post("Windmill Battery")
	x[0].hand = []
	x[0].deck = range(9).map(func(_i): return Fx.inst(x[0], "Riptide"))
	run(x[0], 31.0)
	ok("Windmill Battery draws a card", x[0].hand.size() >= 1)

	s = siege()
	var a := put(s, "Lock Keeper")
	s.hand = [Fx.inst(s, "Trebuchet"), Fx.inst(s, "Tide Lens")]
	Waves.on_each_wave(s)
	ok("Lock Keeper: the dearest card costs 1 less", a >= 0 and Piles.cost_of(s, s.hand[0]) == 3.0 and Piles.cost_of(s, s.hand[1]) == 1.0)

	x = post("Brazier Tower", [], 4, { "hp": 60.0, "max": 60.0 })
	for e in x[2].slice(1): e.hp = STAND
	run(x[0], 8.0)
	ok("Brazier Tower: the Burn of a dead enemy spreads", x[2].slice(1).filter(func(e): return Hurt.stacks(x[0], e, "burn") > 0.0).size() >= 2)

	x = post("Furnace Mortar", [], 2, { "hp": 1.0, "max": 100.0 })
	x[2][1].hp = STAND
	run(x[0], 4.0)
	ok("Furnace Mortar: who dies blows up", x[2][0].dead and x[0].fx.any(func(f): return f.e == "blast"))

	x = post("Donkey Engine", [], 3)
	x[0].aff = 0.0
	for e in x[2]: Hurt.damage(x[0], e, STAND * 10.0)
	ok("Donkey Engine: 3 dead are 1 Affinity (%s)" % x[0].aff, near(x[0].aff, 1.0))

	x = post("Elder Hedge", [], 8, { "y": 30.0, "atk": 1.0 })
	for e in x[2]:
		e.erase("stay")
		e.y = minf(99.0, beside(x[0], x[1]) + 12.0)
		e.spd = 6.0
	var most := 0
	for i in 200:
		Siege.step(x[0])
		most = maxi(most, x[2].filter(func(e): return e.get("tgt") != null and int(e.tgt) == x[1]).size())
	ok("Elder Hedge holds 5 enemies at a time (%d)" % most, most == 5)
	ok("and they get Thorns", x[2].any(func(e): return Hurt.stacks(x[0], e, "thorns") >= 3.0))

	x = post("Bramble Post", [], 3)
	run(x[0], 0.1)
	x[0].slots[x[1]].merge({ "grow": 10.0 }, true)
	run(x[0], 3.0)
	ok("Bramble Post with 10 Growth hits 3 enemies", x[2].all(func(e): return e.hp < STAND))

	x = post("Trebuchet")
	var stunned := false
	for i in 250:
		run(x[0], 0.1)
		stunned = stunned or Hurt.stacks(x[0], x[2][0], "stun") > 0.0
	ok("Trebuchet: the big shot stuns", stunned)

	x = post("Frost Lance", [], 3)
	Frost.freeze(x[0], x[2][2])
	run(x[0], 2.0)
	ok("Frost Lance aims at the frozen one", x[2][2].hp < x[2][0].hp)


func equips() -> void:
	var bare := dps("Archer Loft")
	ok("Iron Sights: 1.8 times the damage", near(dps("Archer Loft", ["Iron Sights"]) / bare, 1.8, 0.06))
	ok("Tripwire: a quarter more shots", near(dps("Archer Loft", ["Tripwire"]) / bare, 1.25, 0.06))
	var luck := dps("Archer Loft", ["Loaded Dice"], 100.0) / dps("Archer Loft", [], 100.0)
	ok("Loaded Dice: twice the damage in the long run (%.2f)" % luck, near(luck, 2.0, 0.15))
	ok("Mortar and Pestle needs statuses", near(dps("Archer Loft", ["Mortar and Pestle"]), bare, 0.03))
	ok("and gets a quarter for one", near(dps("Water Cannon", ["Mortar and Pestle"], 30.0) / dps("Water Cannon", [], 30.0), 1.35, 0.15))

	var x := post("Archer Loft", ["Tide Lens"], 3)
	run(x[0], 6.0)
	ok("Tide Lens: the hit goes on to another Soaked enemy", x[2].filter(func(e): return e.hp < STAND).size() >= 1)
	for e in x[2]: Hurt.apply(x[0], e, "soak", 1.0, -9.0, 99.0)
	run(x[0], 6.0)
	ok("once there is one", x[2].filter(func(e): return e.hp < STAND).size() >= 2)

	x = post("Archer Loft", ["Leaky Flask"])
	run(x[0], 10.0)
	ok("Leaky Flask: more than one status", ["soak", "burn", "thorns", "chill"].filter(func(k): return Hurt.stacks(x[0], x[2][0], k) > 0.0).size() >= 2)

	x = post("Archer Loft", ["Talon"])
	run(x[0], 0.6)
	var first: float = STAND - x[2][0].hp
	run(x[0], 3.0)
	ok("Talon: only the first hit pulls", x[2][0].get("holds", 0.0) == 1.0 and first > 0.0)

	x = post("Archer Loft", ["Powder Pouch"], 2, { "hp": 1.0, "max": 1.0 })
	x[2][1].hp = STAND
	run(x[0], 2.0)
	ok("Powder Pouch: who dies blows up", x[0].fx.any(func(f): return f.e == "blast"))

	x = post("Archer Loft", ["Cutpurse"], 5, { "hp": 1.0, "max": 1.0 })
	x[0].mana = 0.0
	x[0].fx.clear()
	run(x[0], 5.0)
	ok("Cutpurse: +1 mana for the first (%.2f)" % x[0].mana, x[2].filter(func(e): return e.dead).size() >= 4 and x[0].mana >= 1.0 and x[0].mana < 3.0)

	x = post("Trebuchet", ["Steel Feathers"], 6, { "hp": 1.0, "max": 1.0 })
	for i in x[2].size(): x[2][i].stay = minf(95.0, 25.0 + 12.0 * i)
	run(x[0], 6.0)
	ok("Steel Feathers: it fires again after a kill (%d)" % int(x[0].slots[x[1]].shots), x[0].slots[x[1]].shots >= 5.0)


## Equips that count something else.
func counting_equips() -> void:
	var x := post("Archer Loft", ["Tuning Fork"])
	var s: Dictionary = x[0]
	s.lately = []
	var rate: float = Turrets.tower_calc(s, x[1]).rate
	for i in 2: cast(s, "Scout's Report")
	ok("Tuning Fork: 15%% faster for each card (%d)" % s.lately.size(), near(Turrets.tower_calc(s, x[1]).rate / rate, 1.0 + 0.15 * s.lately.size())
		and s.lately.size() >= 2)

	x = post("Archer Loft", ["Dress Sword"])
	var dmg: float = Turrets.tower_calc(x[0], x[1]).shotDmg
	x[0].fort.hp -= 5.0
	ok("Dress Sword: 5 lives lost are 50% more", near(Turrets.tower_calc(x[0], x[1]).shotDmg / dmg, 1.6 / 1.1))

	x = post("Archer Loft", ["Dressed Stone"])
	dmg = Turrets.tower_calc(x[0], x[1]).shotDmg
	Board.attach(x[0], x[0].slots[x[1]], Fx.inst(x[0], "Harpoon Rig"), 0.0)
	ok("Dressed Stone: 15% more for another equip", Turrets.tower_calc(x[0], x[1]).shotDmg > dmg * 1.05)

	x = post("Archer Loft", ["Drumstick"])
	rate = Turrets.tower_calc(x[0], x[1]).rate
	for i in 3: put_best(x[0], "Trebuchet")
	var close: float = Reach.near(x[0], x[1], Reach.reach_at(x[0], x[1])).size()
	ok("Drumstick: 10%% faster for each turret in range (%s)" % close, near(Turrets.tower_calc(x[0], x[1]).rate / rate, 1.0 + 0.1 * close, 0.03))

	x = post("Archer Loft", ["Ember Coil"])
	run(x[0], 1.0)
	Hurt.apply(x[0], x[2][0], "burn", 19.0, -9.0, 99.0)
	var one: float = x[2][0].hp
	run(x[0], 1.0)
	ok("Ember Coil: more damage to who burns", one - x[2][0].hp > 11.0 * 4.0 * 2.0)

	x = post("Archer Loft", ["Gearwork Loader"])
	rate = Turrets.tower_calc(x[0], x[1]).rate
	run(x[0], 61.0)
	ok("Gearwork Loader: 9% more after a minute", near(Turrets.tower_calc(x[0], x[1]).rate / rate, 1.19 / 1.1, 0.02))


func clock_equips() -> void:
	var x := post("Archer Loft", ["Mainspring"])
	Flow.round_(x[0])
	var fast: float = Turrets.tower_calc(x[0], x[1]).rate
	run(x[0], 6.0)
	ok("Mainspring: 3 times as fast at the start of a round", near(fast / Turrets.tower_calc(x[0], x[1]).rate, 3.0))

	x = post("Archer Loft", ["Loose Screw"])
	var to := put_best(x[0], "Trebuchet")
	run(x[0], 31.0)
	ok("Loose Screw jumps", x[0].slots[x[1]].equips.is_empty() and x[0].slots[to].equips.size() == 1)

	x = post("Archer Loft", ["Livery Coat"])
	var t: Dictionary = x[0].slots[x[1]]
	t.max = 100.0
	t.hp = 0.0
	run(x[0], 0.2)
	ok("Livery Coat: the turret stands again", x[0].slots[x[1]] != null and t.hp > 90.0)
	t.hp = 0.0
	run(x[0], 0.2)
	ok("but not twice in 30s", x[0].slots[x[1]] == null)

	x = post("Trebuchet", ["Snare Strings"])
	run(x[0], 24.0)
	ok("Snare Strings: more shots (%d)" % int(x[0].slots[x[1]].shots), x[0].slots[x[1]].shots > 13.0)

	x = post("Archer Loft", ["Pressure Valve"])
	x[0].aff = 20.0
	var rate: float = Turrets.tower_calc(x[0], x[1]).rate
	Frost.delve(x[0], 5.0)
	ok("Pressure Valve: twice as fast after Affinity is spent", near(Turrets.tower_calc(x[0], x[1]).rate / rate, 2.0))

	x = post("Archer Loft", ["Graft", "Iron Sights"])
	to = put_best(x[0], "Trebuchet")
	x[0].slots[x[1]].merge({ "grow": 6.0 }, true)
	x[0].slots[x[1]].hp = 0.0
	run(x[0], 0.2)
	ok("Graft: growth and equips move on", x[0].slots[to].equips.size() == 2 and x[0].slots[to].get("grow", 0.0) >= 6.0)

	x = post("Archer Loft", ["Buttressed Base"], 6, { "atk": 1.0 })
	t = x[0].slots[x[1]]
	var was: float = t.hp
	Hurt.hurt_turret(x[0], t, 100.0)
	ok("Buttressed Base: 60%% less damage (%s)" % (was - t.hp), near((was - t.hp), 40.0, 0.2) or was - t.hp < 60.0)


func water_spells() -> void:
	var s := siege()
	var e := standing(s, 40.0, 17)
	cast(s, "Rising Tide")
	ok("Rising Tide: 17 enemies are 2 mana", s.nextDisc == 2.0 and Hurt.stacks(s, e[0], "soak") == 1.0)

	s = siege()
	standing(s, 40.0)
	for n in ["Riptide", "Undertow", "Drowning Pull"]: cast(s, n)
	s.hand = []
	cast(s, "Backwash")
	ok("Backwash: the last two come back", s.hand.map(func(c): return c.name) == ["Drowning Pull", "Undertow"])
	ok("for their own price at rank 1", s.hand.all(func(c): return c.disc == 0.0))

	s = siege()
	s.deck = ["Riptide", "Trebuchet", "Tide Pool", "Undertow", "Moat"].map(func(n): return Fx.inst(s, n))
	s.hand = []
	cast(s, "Pearl Diver", -1.0, null, { "dig": s.deck[3].uid })
	ok("Pearl Diver takes the card you chose", s.hand[0].name == "Undertow" and s.deck[0].name in ["Moat", "Tide Pool"]
		and not s.deck.any(func(c): return c.name == "Undertow"))

	s = siege()
	cast(s, "Spring Tide")
	e = walking(s, 90.0)
	Lasting.walk_in(s, e[0])
	ok("Spring Tide: enemies walk in with Soak 2 and Drag 2", Hurt.stacks(s, e[0], "soak") == 2.0 and Hurt.stacks(s, e[0], "drag") == 2.0)

	s = siege()
	var pad := trap(s, "Spike Pit")
	e = standing(s, beside(s, pad))
	s.back[pad].armed = false
	cast(s, "Sluice Order")
	run(s, 0.3)
	ok("Sluice Order: twice at once", s.back[pad].shots == 2.0)


func fire_spells() -> void:
	var s := siege()
	var e := standing(s, 40.0, 4, { "hp": 1.0, "max": 1.0 })
	e[3].hp = STAND
	cast(s, "Firebolt", -1.0, Lane.ep(s, e[0]))
	ok("Firebolt goes on until one lives", e.slice(0, 3).all(func(x): return x.dead) and e[3].hp < STAND)

	s = siege()
	e = standing(s, 40.0, 2)
	Hurt.apply(s, e[0], "burn", 5.0, -9.0, 99.0)
	cast(s, "Scorching Sun")
	ok("Scorching Sun: damage for Burn, then Burn", e[0].hp < STAND and e[1].hp == STAND and Hurt.stacks(s, e[1], "burn") == 2.0)

	var x := post("Archer Loft")
	cast(x[0], "Glasshouse")
	run(x[0], 0.2)
	ok("Glasshouse: full Heat", x[0].slots[x[1]].get("heat", 0.0) >= 1.0)
	run(x[0], 10.0)
	ok("and no Overheat", x[0].slots[x[1]].get("hot", 0.0) <= 0.0)

	s = siege()
	var a := put(s, "Archer Loft")
	var b := put(s, "Trebuchet")
	Board.attach(s, s.slots[a], Fx.inst(s, "Iron Sights"), 0.0)
	cast(s, "Tinker's Bench", -1.0, Lane.pad_at(s, b))
	ok("Tinker's Bench: the equip moves to the turret you chose", s.slots[a].equips.is_empty() and s.slots[b].equips.size() == 1)

	s = siege()
	s.fort.hp = 0.5
	s.hand = [Fx.inst(s, "Phoenix Rite")]
	s.fort.hp = 0.0
	run(s, 0.1)
	ok("Phoenix Rite saves you from the hand", not s.over and s.fort.hp > 0.5)


func earth_spells() -> void:
	var s := siege()
	var e := standing(s, 40.0)
	cast(s, "Cut and Lay", -1.0, Lane.ep(s, e[0]))
	ok("Cut and Lay: Thorns first, then the damage for them", Hurt.stacks(s, e[0], "thorns") == 2.0 and e[0].hp < STAND)

	s = siege()
	cast(s, "Scatter Seed", -1.0, Lane.ep(s, { "path": 0.0, "y": 40.0, "x": 0.5, "lat": 0.0 }))
	ok("Scatter Seed: patches on an empty road (%d)" % s.patches.size(), s.patches.size() >= 2)

	s = siege()
	s.hand = ["Riptide", "Moat"].map(func(n): return Fx.inst(s, n))
	cast(s, "Fallow Field")
	ok("Fallow Field: as many new cards, each ripe", s.hand.slice(0, 2).all(func(c): return c.get("rip") == 2.0 and c.get("ripen")))

	s = siege()
	s.deck = ["Oak Seed", "Riptide", "Thistle Seed"].map(func(n): return Fx.inst(s, n))
	s.hand = []
	cast(s, "Seed Drill")
	ok("Seed Drill: 2 Seeds for nothing", s.hand.slice(0, 2).all(func(c): return c.name.ends_with("Seed") and Piles.cost_of(s, c) == 0.0))

	s = siege()
	cast(s, "Hedge Laying")
	e = walking(s, 60.0, 1, { "atk": 1.0 })
	run(s, 30.0)
	ok("Hedge Laying holds enemies until it breaks", s.ownHedge != null and e[0].y >= s.ownHedge.y - 4.0 and Hurt.stacks(s, e[0], "thorns") >= 2.0)

	s = siege()
	var pad := put(s, "Trebuchet")
	var other := put(s, "Archer Loft")
	s.hand = [Fx.inst(s, "Rot Down")]
	s.mana = s.manaMax
	CardPlay.play(s, 0, -1.0, Lane.pad_at(s, pad))
	ok("Rot Down: its cost in mana, also past the most", s.slots[pad] == null and s.slots[other] != null and near(s.mana, s.manaMax - 1.0 + 4.0))

	s = siege()
	s.discard = ["Riptide", "Trebuchet", "Moat"].map(func(n): return Fx.inst(s, n))
	s.hand = []
	cast(s, "Compost")
	ok("Compost: the dearest building", s.hand[0].name == "Trebuchet" and s.hand[0].grow0 == 2.0)

	s = siege()
	pad = put(s, "Archer Loft")
	cast(s, "Overgrowth")
	ok("Overgrowth: 3 Growth for all", s.slots[pad].grow == 3.0 and Fx.grows_t(s, s.slots[pad]))


func pack_spells() -> void:
	var s := siege()
	var e := standing(s, 40.0, 3)
	e[2].stay = 80.0
	e[2].y = 80.0
	Hurt.apply(s, e[0], "soak", 2.0, -9.0, 99.0)
	cast(s, "Fever Dose", -1.0, Lane.ep(s, e[0]))
	ok("Fever Dose doubles what is there", Hurt.stacks(s, e[0], "soak") == 4.0 and Hurt.stacks(s, e[0], "burn") == 2.0)
	ok("and spreads it", Hurt.stacks(s, e[1], "soak") >= 2.0 and Hurt.stacks(s, e[2], "soak") == 0.0)

	s = siege()
	e = standing(s, 40.0, 2, { "hp": 1.0, "max": 1.0 })
	s.hand = []
	cast(s, "Knife in the Dark", -1.0, Lane.ep(s, e[0]))
	ok("Knife in the Dark comes back after a kill", s.hand.any(func(c): return c.name == "Knife in the Dark"))
	e[1].hp = STAND
	CardPlay.play(s, J.find_ixi(s.hand, func(c, _j): return c.name == "Knife in the Dark"), -1.0, Lane.ep(s, e[1]))
	ok("and only then", not s.hand.any(func(c): return c.name == "Knife in the Dark"))

	s = siege()
	e = standing(s, 40.0)
	var loft := put_best(s, "Archer Loft")
	e = standing(s, beside(s, loft), 2)
	for y in range(1, 100):  # the second one stands where the turret doesn't reach
		e[1].y = float(y)
		e[1].stay = e[1].y
		if Lane.in_area(s, Lane.pad_at(s, loft), Reach.reach_at(s, loft)).size() == 1: break
	cast(s, "Keystone")
	var t: Dictionary = s.slots[loft]
	ok("Keystone: a Shield of 150%", near(Shields.of(t), t.max * 1.5))
	Hurt.hurt_turret(s, t, t.max * 1.6)
	ok("the turret loses what the Shield doesn't take", near(t.hp, t.max * 0.9) and not Shields.of(t))
	ok("everyone in range is hit as it breaks, and nobody else", e[0].hp < STAND and e[1].hp == STAND)
	var hp: float = e[0].hp
	t.shield = 1.0
	Hurt.hurt_turret(s, t, 2.0)
	ok("once", e[0].hp == hp)

	s = siege()
	e = walking(s, 50.0, 1, { "atk": 1.0 })
	cast(s, "Falling Masonry", -1.0, Lane.ep(s, { "path": 0.0, "y": 35.0, "x": 0.5, "lat": 0.0 }))
	run(s, 15.0)
	ok("Falling Masonry: the block holds enemies", s.blocks.size() == 1 and e[0].y > 30.0 and s.blocks[0].hp < s.blocks[0].max)
	s.blocks[0].hp = 0.01
	run(s, 8.0)
	ok("until it breaks", s.blocks.is_empty() and e[0].y < 34.0)

	s = siege()
	var pad := trap(s, "Spike Pit")
	e = standing(s, beside(s, pad))
	s.back[pad].armed = false
	cast(s, "Blasting Charge", -1.0, Lane.ep(s, e[0]))
	ok("Blasting Charge sets off the Trap", s.back[pad].get("shots", 0.0) == 1.0 and Hurt.stacks(s, e[0], "stun") > 0.0)

	s = siege()
	e = standing(s, 40.0, 3)
	cast(s, "Murmuration", -1.0, Lane.ep(s, { "path": 0.0, "y": 90.0, "x": 0.5, "lat": 0.0 }))
	run(s, 8.0)
	ok("Murmuration flies to the crowd", e[0].hp < STAND)


## Spells for the rest of the siege.
func siege_spells() -> void:
	var x := post("Archer Loft")
	var s: Dictionary = x[0]
	var rate: float = Turrets.tower_calc(s, x[1]).rate
	cast(s, "Marching Song")
	ok("Marching Song: 10% faster", near(Turrets.tower_calc(s, x[1]).rate / rate, 1.1))
	s.bigDown = 4.0
	ok("and 5% for each big one", near(Turrets.tower_calc(s, x[1]).rate / rate, 1.3))
	cast(s, "Marching Song")
	ok("a second one adds up", Turrets.tower_calc(s, x[1]).rate / rate > 1.5)
	for i in 12: Flow.round_(s)
	run(s, 0.2)
	ok("it stays", s.lasting.any(func(l): return l.name == "Marching Song"))
	ok("and leaves the deck", not (s.deck + s.discard + s.hand).any(func(c): return c.name == "Marching Song"))


func hand_spells() -> void:
	var s := siege()
	s.hand = ["Trebuchet", "Moat"].map(func(n): return Fx.inst(s, n))
	var had: int = s.deck.size()
	cast(s, "Quartermaster")
	var copies: Array = (s.deck.slice(-2) + s.hand).filter(func(c): return c.name == "Trebuchet" and Piles.cost_of(s, c) == 3.0)
	ok("Quartermaster: two copies on top", s.deck.size() > had and copies.size() == 2)

	s = siege()
	s.hand = []
	s.mana = 0.0
	var kindling := Fx.inst(s, "Kindling")
	s.hand = [kindling]
	CardPlay.play(s, 0)
	ok("Kindling: +2 mana", s.mana == 2.0)

	s = bench()
	put_best(s, "Ice House")
	s.affEl = "Water"
	s.aff = 5.0
	cast(s, "Firebolt")
	ok("Ice House: another element adds Affinity (%s %s)" % [s.affEl, s.aff], s.aff >= 6.0)


## A card that says so is playable once every 20s: it waits after it was played, and its place in the hand says for how long.
func once_cards() -> void:
	for x in Cards.CARD.values():
		if not "Playable once every 20s" in x.text: continue
		var s := siege()
		Flow.begin(s)
		s.still = true
		put_best(s, "Archer Loft")
		standing(s, 40.0, 9)
		s.hand = ["Riptide", "Undertow", "Firebolt", "Firebolt", "Archer Loft", "Archer Loft", "Oak Seed", "Oak Seed"].map(func(n): return Fx.inst(s, n))
		s.discard = [Fx.inst(s, "Firebolt")]
		s.deck = s.hand.map(func(c): return Fx.inst(s, c.name))
		if not Fx.of(s, x.name).get("fuse"): s.hand.clear()
		if not ok("%s can be played" % x.name, Fx.rests(s, x.name) == 0.0 and cast(s, x.name, -1.0, null, { "mode": 0 })): continue
		var again := Fx.inst(s, x.name)
		s.t = s.roundAt + 5.0
		ok("and then waits 15s", Hand.shown(again, s).rest == 15.0 and not Spells.castable(s, again, {}, { "mode": 0 }))
		Flow.round_(s)
		ok("until the 20s are over", Hand.shown(again, s).rest == 0.0)


func traps() -> void:
	var s := siege()
	var pad := put_best(s, "Spike Pit")
	ok("a Trap works at once", Fx.trap_on(s.back[pad]))
	var e := standing(s, beside(s, pad), 3, { "hp": 1.0, "max": 1.0 })
	var was: float = Reach.fort_hits(s, s.back[pad]).dmg
	run(s, 0.5)
	ok("Spike Pit: 1% for each kill", e.all(func(x): return x.dead) and near(Reach.fort_hits(s, s.back[pad]).dmg / was, 1.03, 0.003))

	s = siege()
	pad = put_best(s, "Cinder Trap")
	e = standing(s, beside(s, pad))
	Hurt.apply(s, e[0], "burn", 4.0, -9.0, 99.0)
	run(s, 0.5)
	ok("Cinder Trap doubles all Burn (%s)" % Hurt.stacks(s, e[0], "burn"), Hurt.stacks(s, e[0], "burn") == 14.0)

	s = siege()
	pad = put_best(s, "Spike Pit")
	Board.attach_trap(s, s.back[pad], Fx.inst(s, "Tripwire"))
	e = standing(s, beside(s, pad))
	run(s, 1.0)
	ok("Tripwire: a Burst goes off twice", s.back[pad].shots == 2.0)

	s = siege()
	pad = put_best(s, "Stone Wall")
	for i in 3: put(s, "Archer Loft")
	var lives: float = s.fort.hp
	Waves.on_each_wave(s)
	var guards := func() -> Array: return J.sort(Lane.turrets(s).map(func(p): return snappedf(Shields.of(p[0]) / p[0].max, 0.001)), func(a, b): return a - b)
	ok("Stone Wall: a Shield of 50%% for 2 turrets: %s" % [guards.call()], guards.call() == [0.0, 0.5, 0.5])
	for i in 14: Waves.on_each_wave(s)
	ok("its Shields add up to 3 times a turret's health: %s" % [guards.call()], guards.call() == [0.0, 3.0, 3.0])
	s.fort.hp -= 3.0
	run(s, 30.0)
	ok("and the castle gets nothing", s.fort.hp == lives - 3.0)


func monuments() -> void:
	var s := bench()
	put_best(s, "Tithe Barn")
	put_best(s, "Bramble Post")
	put(s, "Stone Sling")
	s.aff = 0.0
	run(s, 30.5)
	ok("Tithe Barn: Affinity for each that Grows (%s)" % s.aff, s.aff >= 2.0)

	s = bench()
	s.hand = [Fx.inst(s, "Trebuchet")]
	put_best(s, "High Tide Shrine")
	s.free = 0.0
	s.wave = 4.0
	for f in s.back: if f != null: Waves.evo_wave(s, f)
	var even: float = s.free
	s.free = 0.0
	s.wave = 5.0
	for f in s.back: if f != null: Waves.evo_wave(s, f)
	ok("High Tide Shrine: every other round a card for nothing", even == 1.0 and s.free == 0.0)

	var x := post("Archer Loft")
	var bare: float = Turrets.tower_calc(x[0], x[1]).mul
	var best := -1
	for i in empty_pads(x[0]).filter(func(i): return Lane.fits(x[0], "Watch Fire", i)): if best < 0 or RealmMap.gap(Lane.pad_at(x[0], i),
		Lane.pad_at(x[0], x[1]), 1.0) < RealmMap.gap(Lane.pad_at(x[0], best), Lane.pad_at(x[0], x[1]), 1.0): best = i
	give(x[0], "Watch Fire", best)
	ok("Watch Fire: three times the damage", near(Turrets.tower_calc(x[0], x[1]).mul / bare, 3.0))
