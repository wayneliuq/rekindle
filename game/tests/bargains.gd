extends "res://tests/kit.gd"
## Checks the bargains of level 15: every building has two, no two have one name, and each does what its two sentences say. A new
## bargain needs a line in ALL; `s` is a quiet siege, `on` the building with its bargain on `pad`.

var s := {}
var pad := 0
var on := {}
var ALL := {}


func go() -> void:
	quiet = true
	_all()
	_whole()
	for b in DealList.OF:
		for which in 2:
			var name: String = DealList.OF[b][which].name
			if not ok("%s has a check" % name, ALL.has(name)): continue
			if not make(b, which): continue
			seen = ""
			var yes: bool = ALL[name].call()
			ok("%s does what it says (%s)" % [name, seen], yes)


var seen := ""  ## what a check found, for the line it fails with

func is_(what: Variant, yes: bool) -> bool:
	seen = str(what)
	return yes


## Every building has two bargains, with a name of its own, and they are offered from level 15 on. "Don't evolve" works there too.
func _whole() -> void:
	ok("every building has bargains", Evo.FORMS.keys().all(func(b): return DealList.OF.has(b)) and DealList.OF.size() == Evo.FORMS.size())
	var names := {}
	for b in Evo.FORMS: for f in Evo.FORMS[b]: names[f.name] = true
	for b in DealList.OF:
		ok("%s has two" % b, DealList.OF[b].size() == 2)
		for d in DealList.OF[b]:
			ok("%s is a new name" % d.name, not names.has(d.name) and not Cards.CARD.has(d.name))
			names[d.name] = true
	s = bench()
	pad = put(s, "Archer Loft")
	on = s.slots[pad]
	Board.stronger(s, on, 13.0)
	Evo.evolve(s, pad, 0)
	ok("at level 14 there is none", on.lvl == 14.0 and Evo.stage(on) == 0)
	give(s, "Archer Loft", pad)
	ok("at level 15 there is", Evo.stage(on) == 2 and Evo.ready(on) and Evo.choices(on).size() == 2)
	Evo.stay(s, pad)
	ok("the player can say no, and still change their mind", not Evo.ready(on) and Evo.can(on))
	var was: String = on.card.name
	ok("a form keeps what it had", Evo.evolve(s, pad, 0) and on.card.name.begins_with(was) and Evo.base(on.card.name) == "Archer Loft" and Fx.of(s,
		on.card.name).kin == Fx.of(s, was).kin)
	var saved = SiegeSave.read(SiegeSave.write(s))
	ok("a saved siege has it", saved.slots[pad].card.name == on.card.name and Turrets.tower_dps(saved, pad) == Turrets.tower_dps(s, pad))


## A building at level 15 with this bargain (-1: without one).
func make(base: String, which: int, more := {}) -> bool:
	s = bench(J.mix([{ "seed": 7.0 }, more]))
	pad = trap(s, base) if Fx.target_kind(base) == "back" else put_best(s, base)
	on = J.nn(s.slots[pad], s.back[pad])
	if on.get("sowAt") != null: Board.sprout(s, pad)
	Board.stronger(s, on, 15.0 - on.lvl)
	on.erase("firmTo")
	on.stays = 1.0
	if which >= 0 and not ok("%s takes its bargain" % base, Evo.evolve(s, pad, which)): return false
	s.hand = []
	s.discard = []
	return true


## n enemies in range that stand still.
func near_it(n := 1, more := {}) -> Array: return standing(s, beside(s, pad), n, more)


func lost(all: Array) -> float:
	return all.reduce(func(a, e): return a + e.max - maxf(0.0, e.hp), 0.0)


## The damage these enemies take in so many seconds.
func takes(secs: float, n := 1, more := {}) -> float:
	var all := near_it(n, more).duplicate()
	run(s, secs)
	return lost(all)


## The same against what the building does without its bargain.
func against(base: String, which: int, secs: float, n := 1, more := {}) -> float:
	make(base, -1)
	var plain := takes(secs, n, more)
	make(base, which)
	return takes(secs, n, more) / maxf(1.0, plain)


func calc(p := pad) -> Dictionary: return Turrets.tower_calc(s, p)
func hits() -> Dictionary: return Reach.fort_hits(s, on)
func bleed(n: float) -> void: Hurt.hit_fort(s, n)
func burning(e: Dictionary) -> float: return Hurt.stacks(s, e, "burn")

func other(card := "Archer Loft") -> int:
	var i := put(s, card)
	s.discard = []
	return i

## A turret on the empty pad closest to this one.
func next_to(card := "Archer Loft") -> int:
	var i := int(Lane.nearest_pad(s, pad, func(j: int): return s.slots[j] == null and s.back[j] == null and Lane.fits(s, card, j)))
	give(s, card, i)
	s.discard = []
	return i

func hold(cards: Array) -> void:
	s.hand = cards.map(func(c): return Fx.inst(s, c))

func round_() -> void: DealActs.round_(s)


## A number before something happens against after it.
func grows(read: Callable, does: Callable) -> float:
	var was: float = read.call()
	does.call()
	return read.call() / maxf(0.0001, was)


func shot() -> float: return calc().shotDmg
func trap_dmg() -> float: return maxf(hits().dmg, hits().dps)


# ---------------- what many share ----------------
func _big() -> bool:
	var fx := Fx.of(s, on.card.name)
	return Deals.vs(fx, { "elite": true }) == 6.0 and Deals.vs(fx, { "boss": "Auger" }) == 6.0 and Deals.vs(fx, {}) == 0.5

func _hermit() -> bool:
	give(s, "Iron Sights", pad)
	return is_(on.equips.size(), on.equips.size() == 1 and Reach.equips_of(s, pad)[0].part == 3.0 and not Board.equip_fits(s, "Iron Sights", pad))

func _glass(x: float) -> bool:
	var much: float = shot()
	Hurt.hurt_turret(s, on, 0.01)
	var broke: bool = on.hp <= 0.0
	var b := Evo.base(on.card.name)
	make(b, -1)
	return is_([much / shot(), broke], broke and near(much / shot(), x, 0.05))

func _alone(x: float, all := false) -> bool:
	var solo := shot()
	if all: other()
	else: next_to()
	var two := shot()
	return is_([solo, two], near(solo / two, x / 0.5, 0.02))

func _walks() -> bool:
	near_it(3)
	var from: Dictionary = Lane.pad_at(s, pad).duplicate()
	for e in s.enemies: e.stay = 20.0 if e.y > 45.0 else 75.0
	run(s, 6.0)
	return is_(on.get("at"), RealmMap.gap(from, Lane.pad_at(s, pad), Num.N.laneWidth) > 5.0)

func _beats(good: float, bad: float) -> bool:
	on.dealT = s.t
	var beat: Dictionary = Fx.of(s, on.card.name).dealBeat
	var a := Deals.pulse(s, on, Fx.of(s, on.card.name))
	on.dealT = s.t - beat.on - 0.1
	return is_([a, Deals.pulse(s, on, Fx.of(s, on.card.name))], a == good and Deals.pulse(s, on, Fx.of(s, on.card.name)) == bad)


func _all() -> void:
	ALL = {
		# ---------------- Vaelbrine ----------------
		"Knell of the Deep": func():
			var e: Dictionary = near_it()[0]
			var far: Dictionary = e.merged({ "y": 95.0 }, true)
			return Hurt.damage(s, e, 10.0) == 20.0 and Deals.haste(s, e) == 1.0 and Deals.haste(s, far) == 1.2,
		"The Mad Ringer": func():
			var ring := func() -> float:
				var e: Dictionary = near_it()[0]
				var n := 0.0
				for i in 9:
					e.st.drag = []
					run(s, 1.0)
					if Hurt.stacks(s, e, "drag") > 0.0: n += 1.0
				return n
			on.dealT = s.t
			var loud: float = ring.call()
			on.dealT = s.t - 10.0
			return is_(loud, loud >= 8.0 and ring.call() <= 1.0),
		"Broadside": func(): return is_(calc().rate, near(calc().rate, 1.0 / 8.0) and calc().shotDmg > 0.0 and takes(20.0, 6) > 0.0),
		"Tide-Drunk": func():
			var slow: float = calc().rate
			s.enemies = []
			DealActs.played(s, { "name": "Tide Pool" }, true)
			return is_(calc().rate / slow, near(calc().rate / slow, 6.0)),
		"Keeper of the Black Gate": func():
			hold(["Spike Pit", "Wildfire", "Landslide", "Kindling"])
			Waves.on_each_wave(s)
			return is_(s.hand.size(), s.hand.size() == 3 and s.hand.any(func(c): return c.disc == 3.0) and s.discard.size() == 1),
		"The Gatekeeper's Grudge": func(): return near(grows(shot, bleed.bind(5.0)), 3.0),
		"Blood in the Water": func():
			var was := shot()
			bleed(4.0)
			var now := shot()
			s.bled = 0.0
			s.aff += 20.0
			return is_([was, now, shot()], now > was and near(now, shot())),
		"Barnacle God": _hermit,
		"Worldspine": func():
			var rate: float = calc().rate
			var was := shot()
			hold(["Kindling", "Kindling", "Kindling", "Kindling"])
			return near(shot() / was, 2.2) and near(calc().rate / rate, 2.0),
		"The Only God": func():
			var was := shot()
			var i := next_to()
			var theirs: float = Turrets.dps_of(s, Turrets.tower_calc(s, i)) / s.mult
			var more: float = (shot() - was) * calc().rate * calc().mul
			return is_([more, theirs], near(more, theirs * 2.0) and Deals.silenced(s) == { i: pad }),
		"The Red Tide": func(): 
			var was: float = s.swells
			bleed(3.0)
			return s.swells == was + 3.0,
		"The Tenth Wave": func():
			s.aff = 10.0
			var e: Dictionary = near_it()[0]
			var all := []
			for i in 3:
				var was: float = e.hp
				Mana.swell(s)
				all.append(was - e.hp)
			return is_(all, all[0] == 0.0 and all[1] == 0.0 and all[2] > 0.0),
		"The Hungry Strait": func():
			var few := near_it(4)
			DealActs.tick(s, 0.05)
			var was: float = hits().dps
			near_it(10)
			DealActs.tick(s, 0.05)
			return is_([few.size(), was, hits().dps], near(hits().dps / was, 5.0)),
		"The Closing Sea": func():
			var all := near_it(3).duplicate()
			on.sea = 19.99
			DealActs.tick(s, 0.05)
			return is_(all[0].hp / all[0].max, near(all[0].hp / all[0].max, 0.5) and Deals.rests(s, on)),
		"The Broken Dam": func(): return is_(against("Floodgate", 0, 8.5, 1), Fx.of(s, on.card.name).burstEvery == 8.0),
		"Flood of Skulls": func():
			var six := takes(1.0, 6)
			make("Floodgate", 1)
			return is_([six, takes(1.0, 5)], six > 0.0 and takes(1.0, 5) == 0.0),
		"The Black Reservoir": func():
			s.mana = s.manaMax
			Mana.cistern_pay(s)
			return s.mana == s.manaMax + 8.0 + Num.N.cisternLevel * (on.lvl - 1.0) and Mana.perk_every(s) == Num.N.swellEvery * 2.0,
		"Cup of Tears": func():
			s.mana = 0.0
			Mana.cistern_pay(s)
			var none: float = s.mana
			bleed(2.0)
			return none == 0.0 and s.mana == 4.0,
		"Bulwark of the Damned": func():
			var i := other()
			return near(grows(func(): return Turrets.tower_dps(s, i), func(): s.slots[i].shield = 2.0), 2.5 / 0.75),
		"Wrath of the Bastion": func():
			var t: Dictionary = s.slots[next_to()]
			var e: Dictionary = near_it()[0]
			t.shield = 5.0
			Hurt.hurt_turret(s, t, 4.0)
			var whole: bool = e.hp == e.max
			Hurt.hurt_turret(s, t, 4.0)
			return is_([whole, e.max - e.hp], whole and near((e.max - e.hp) / Hurt.all_x(s), 10.0 * hits().dps)),
		"Giantsbane": _big,
		"Carrion Court": func():
			hold(["Landslide", "Kindling"])
			return near(grows(shot, round_), 1.25) and s.hand.size() == 1 and s.ash.size() == 1,
		"Heaven's Hammer": func(): return near(calc().rate, 0.125) and calc().on.stun == 2.0,
		"The Blind Giant": func(): return Reach.reach_at(s, pad) > 900.0 and takes(5.0, 3) > 0.0,
		"The Final Rampart": func(): return near(grows(trap_dmg, func(): s.fort.hp = 9.0), 12.0),
		"Wall of Skulls": func():
			hold(["Kindling"])
			return near(grows(trap_dmg, round_), 1.2),
		"The Long Drop": func():
			var all := near_it(3).duplicate()
			on.armed = true
			run(s, 3.0)
			return all.filter(func(e): return e.dead).size() == 1,
		"Red Harvest": func():
			on.kills = 20.0
			DealActs.tick(s, 0.05)
			var full := trap_dmg()
			s.t += 20.0
			DealActs.tick(s, 0.05)
			return on.kills == 15.0 and near(full / trap_dmg(), 2.0 / 1.75),
		"The Jealous Flame": func():
			var a := next_to()
			var b := next_to()
			return is_([Turrets.watch_x(s, a), Turrets.watch_x(s, b)], (Turrets.watch_x(s, a) > 0.0) != (Turrets.watch_x(s, b) > 0.0)),
		"Beacon of Ruin": func(): return Traps.guard_at(s, next_to()) == 2.0,
		"The Kill Price": func():
			s.mana = 0.0
			for e in near_it(8).duplicate(): Hurt.kill(s, e)
			return s.mana == 1.0 and Deals.times(s, "dealFill") == 0.0,
		"The Narrow Cup": func():
			var c := Fx.inst(s, "Landslide")
			return s.handMax == 5.0 and Piles.cost_of(s, c) == Piles.printed_cost(s, c) - 1.0,
		"The Lone King": func():
			var i := other()
			return is_(Turrets.tower_ctx(s).king, Turrets.tower_ctx(s).king == [i, 4.0] and Turrets.tower_ctx(s).banner == 0.0),
		"Banner of the Betrayer": func():
			other()
			var one: float = Turrets.tower_ctx(s).banner
			other()
			return one > 0.0 and Turrets.tower_ctx(s).banner == 0.0,
		"The White Whale": _big,
		"Butcher's Hook": func():
			return near(grows(trap_dmg, func(): Hurt.kill(s, near_it(1, { "elite": true })[0])), 4.0),
		"The Broken Moon": func():
			on.dealT = s.t
			near_it()
			run(s, 20.0)
			var n: float = s.swells
			run(s, 19.0)
			return is_([n, s.swells], n >= 6.0 and s.swells == n),
		"The Hungry Moon": func(): return Deals.haste(s, near_it()[0]) == 1.2 and Fx.of(s, on.card.name).dealPull == 2.0,
		"Where All Rivers End": func():
			var i := next_to("Water Cannon")
			var j := next_to()
			return is_(Deals.silenced(s), Deals.silenced(s).has(i) and not Deals.silenced(s).has(j)),
		"The Raging Fork": func():
			var all := near_it(3).duplicate()
			run(s, 1.5)
			return is_(all.map(func(e): return e.max - e.hp), near((all[1].max - all[1].hp) / (all[0].max - all[0].hp), 1.5, 0.1)),
		"The Last Undertow": func():
			var all := near_it(2).duplicate()
			all[1].y = 90.0
			all[1].stay = 90.0
			run(s, 3.0)
			return all[1].hp < all[1].max,
		"Grave of Ships": func(): return near(grows(trap_dmg, bleed.bind(4.0)), 2.0),
		"Altar of the Storm": func(): return _beats(1.0, 0.0),
		"The Drowned Choir": func():
			s.free = 2.0
			give(s, "Kindling")
			return s.ash.size() == 1 and s.discard.is_empty(),
		"The King Walks": _walks,
		"Crown of a Drowned World": func():
			var i := other()
			var part: float = s.frail
			var was := shot()
			s.slots[i].erase("firmTo")
			Board.fall_pad(s, i)
			return is_([part, shot() / was], part == 0.5 and near(shot() / was, 2.0)),
		# ---------------- Vulkrave ----------------
		"Funeral Pyre": func():
			var b: float = calc().on.burn
			Hurt.hurt_turret(s, on, 0.01)
			return is_(b, b >= 6.0 and on.hp <= 0.0),
		"Plague of Fire": func():
			var all := near_it(6).duplicate()
			Hurt.apply(s, all[0], "burn", 7.0, 1.0)
			Hurt.kill(s, all[0])
			return all.slice(1).all(func(e): return burning(e) == 7.0),
		"Chain of Hells": func():
			var all := near_it(4, { "hp": 1.0, "max": 1.0 }).duplicate()
			DealActs.chain(s, all[0], 5.0, 1.0, 1.3)
			return all.slice(1).all(func(e): return e.dead),
		"Mother of Ash": func():
			var all := near_it(2).duplicate()
			run(s, 9.0)
			return is_([all[0].hp, all[1].hp], all[0].hp < all[0].max and near(all[0].max - all[0].hp, all[1].max - all[1].hp)),
		"Supernova": func():
			on.heat = 0.999
			var all := near_it(3).duplicate()
			run(s, 1.0)
			return is_(on.hot, on.hot > Num.N.overheatS * 1.5 and all[2].hp < all[2].max),
		"Glass Sun": _glass.bind(4.0),
		"Breath of the Old Dragon": func():
			var i := next_to()
			on.dealT = s.t
			var fast: float = calc(i).rate
			on.dealT = s.t - 11.0
			return is_([fast, calc(i).rate], fast > 0.0 and calc(i).rate == 0.0),
		"Furnace of Greed": func():
			hold(["Firebolt", "Landslide"])
			s.mana = 0.0
			round_()
			return is_(s.mana, s.mana == 4.0 and s.ash.size() == 1),
		"The Witchfinder": func():
			var fx := Fx.of(s, on.card.name)
			return Deals.burning(fx, { "boss": "x" }) == 5.0 and Deals.burning(fx, {}) == 0.5,
		"Ash Eater": func():
			var e: Dictionary = near_it()[0]
			Hurt.apply(s, e, "burn", 5.0, 1.0)
			Deals.burnt(s, Fx.of(s, on.card.name), e)
			return burning(e) == 0.0 and Deals.burning(Fx.of(s, on.card.name), e) == 4.0,
		"The Dying Star": func():
			var e: Dictionary = near_it()[0]
			e.y = 95.0
			Epic.flare(s, pad, calc())
			return e.hp < e.max and near(on.hp, on.max * 0.95),
		"Sun Without Mercy": _alone.bind(3.0),
		"The Shattered Eye": func():
			Hurt.hurt_turret(s, on, 0.01)
			return on.hp <= 0.0 and Fx.of(s, on.card.name).allIn == 225.0,
		"The Bottomless Prism": func():
			var was: float = on.card.get("x", 0.0)
			s.mana = 7.0
			on.dealC = 9.99
			DealActs.tick(s, 0.05)
			return on.card.x == was + 7.0 and s.mana == 0.0,
		"One Perfect Bolt": _hermit,
		"The Red Volley": func(): return _beats(6.0, 0.0),
		"The Breathing Hell": func():
			on.dealT = s.t
			var b: float = hits().on.burn
			on.dealT = s.t - 6.0
			return is_(b, b >= 4.0 and Deals.rests(s, on)),
		"The Devil's Road": func():
			var e: Dictionary = near_it()[0]
			var quick := Deals.haste(s, e)
			run(s, 0.5)
			e.stay = 95.0
			run(s, 30.0)
			return is_([quick, burning(e)], quick == 1.3 and burning(e) > 0.0),
		"The Last Ember": func(): return takes(1.0, 2) > 0.0,
		"Ashes to Ashes": func():
			var one: float = hits().on.burn
			on.ash = 50.0
			return one == 1.0 and hits().on.burn == 6.0,
		"The Dragon's Share": func():
			var c := Fx.inst(s, "Landslide")
			return Deals.times(s, "dealFill") == 2.0 and Piles.cost_of(s, c) == Piles.printed_cost(s, c) + 1.0,
		"Vault of the Dead King": func():
			var i := other()
			s.mana = 0.0
			return near(grows(func(): return Turrets.tower_dps(s, i), func(): s.mana = 10.0), 2.0),
		"Knife of the Sun": func():
			var x := Piles.altar_x(s, on)
			s.stoke = 1.0
			give(s, "Kindling")
			return is_(x, near(x, 9.0 + Num.N.altarLevel * 14.0) and s.ash.size() == 1),
		"The Endless Noon": func():
			on.dealT = s.t
			s.stoke = 0.0
			DealActs.tick(s, 0.05)
			var awake: float = s.stoke
			s.stoke = 0.0
			on.dealT = s.t - 12.0
			DealActs.tick(s, 0.05)
			return awake == 1.0 and s.stoke == 0.0,
		"The Waking Mountain": func():
			on.heap = 99.0
			on.armed = true
			var none := takes(1.0)
			on.heap = 100.0
			on.armed = true
			return is_([none, on.heap], takes(1.0) > 1000.0 * none),
		"Heartbeat of Ash": func():
			var e: Dictionary = near_it()[0]
			Hurt.apply(s, e, "burn", 1.0, 1.0)
			return near(grows(trap_dmg, func(): on.beats = 5.0), 1.5) and near(e.st.burn[0].until - s.t, Num.N.statusS / 2.0),
		"The Perfect Machine": func():
			trap(s, "Spike Pit")
			Traps.at_work(s)
			var n: int = on.mimics.size()
			trap(s, "Spike Pit")
			Traps.at_work(s)
			return is_(n, n >= 1 and on.mimics.is_empty()),
		"The Master Key": func():
			var i := trap(s, "Spike Pit")
			var full: float = Reach.card_hits(s, s.back[i]).dmg * Num.N.trapDmg
			return near(Reach.bare_hits(s, s.back[i]).dmg, full * 0.5) and Fx.of(s, on.card.name).mimic == 1.5,
		"Hunger Without End": func():
			var i := other()
			var food := Turrets.tower_dps(s, i)
			var was := Turrets.tower_dps(s, pad)
			on.dealC = 39.99
			DealActs.tick(s, 0.05)
			return is_([was, food, Turrets.tower_dps(s, pad)], s.slots[i] == null and near(Turrets.tower_dps(s, pad) - was, food * 2.0, 0.05)),
		"The Last Wolf": _alone.bind(4.0, true),
		"Burning at Both Ends": func():
			near_it()
			var hp: float = on.hp
			run(s, 1.0)
			var worn: float = on.hp
			run(s, 60.0)
			return is_([hp, worn, on.hp], worn < hp and on.hp >= 1.0 and s.slots[pad] == on),
		"Twin Suns of Judgement": _big,
		"Swordmelter": func():
			hold(["Kindling", "Iron Sights"])
			return near(grows(trap_dmg, round_), 1.5) and s.hand.size() == 1 and s.ash.size() == 1,
		"The Boiling Over": func():
			on.dealT = s.t
			var wide := Reach.trap_reach_of(s, on)
			var strong := trap_dmg()
			on.dealT = s.t - 6.0
			return wide > 100.0 and Reach.trap_reach_of(s, on) < 40.0 and near(strong / trap_dmg(), 2.0),
		"Forge of Broken Swords": func():
			var i := other()
			var bare := Turrets.tower_dps(s, i)
			give(s, "Iron Sights", i)
			return is_([bare, Turrets.tower_dps(s, i)], Turrets.tower_ctx(s).all == 0.0 and Turrets.tower_dps(s, i) > bare * 3.0),
		"The Bleeding Anvil": func():
			var i := other()
			return near(grows(func(): return Turrets.tower_dps(s, i), bleed.bind(4.0)), 1.6),
		"The Black Sun": func():
			var e: Dictionary = near_it()[0]
			run(s, 20.0)
			var hot: float = on.sun
			e.dead = true
			run(s, 6.0)
			return is_([hot, on.sun], near(hot, 0.5, 0.05) and on.sun == 0.0),
		"The Last Day": func():
			var e: Dictionary = near_it()[0]
			e.y = 95.0
			on.dealC = 9.99
			DealActs.tick(s, 0.05)
			on.hp = 5.0
			Hurt.repair(s, 0.5, 0.0)
			return is_(burning(e), burning(e) == 5.0 and on.hp == 5.0),
		# ---------------- Thornmarch ----------------
		"The Red Briar": func():
			bleed(2.0)
			var g: float = on.grow
			Waves.earth_wave(s)
			return g == 6.0 and on.grow == 6.5,
		"Thorn-Crowned": _hermit,
		"The Reckless Arm": func():
			hold(["Kindling", "Landslide"])
			var cost := Piles.cost_of(s, s.hand[1])
			round_()
			return on.grow == cost and s.discard.size() == 1 and s.hand.size() == 1,
		"Kingbreaker": _big,
		"The Choking Field": func():
			Lane.add_patch(s, { "x": 0.5, "y": 50.0 }, 2.0)
			return s.patches[0].until > 9000.0,
		"Death of a Thousand Needles": func():
			var ok_ := _glass(3.0)
			make("Thistle Spitter", 1)
			Board.fall_pad(s, pad)
			return ok_ and s.patches.size() >= 10,
		"The Walking Oak": _walks,
		"Rootbound": func():
			var i := next_to("Bramble Post")
			Board.grow_tower(s, s.slots[i], 2.0)
			return on.grow == 6.0 and s.slots[i].get("grow", 0.0) == 0.0,
		"The Grim Dance": func():
			on.crowd = 1.0
			var one := shot()
			on.crowd = 10.0
			return near(shot() / one, 6.0),
		"The Rolling Reaper": _walks,
		"Martyr of the Wood": func():
			var e: Dictionary = near_it()[0]
			on.back = 10.0
			on.dealC = 0.99
			DealActs.tick(s, 0.05)
			var hit: float = e.max - e.hp
			on.hp = 5.0
			Hurt.repair(s, 0.5, 0.0)
			return is_([hit, on.hp], near(hit / Hurt.all_x(s), 50.0, 0.05) and on.hp == 5.0),
		"The Swallowing Hedge": func():
			var was: float = on.hp
			Hurt.hurt_turret(s, on, 10.0)
			return near(was - on.hp, 20.0) and Enemies.stop_n(s, on) >= 999.0,
		"Seed of Ruin": func():
			var all := near_it(2).duplicate()
			run(s, 9.0)
			return all[1].hp < all[1].max and s.patches.size() >= 3,
		"The Strangling Spring": func():
			DealActs.played(s, { "name": "Tide Pool" }, true)
			Waves.earth_wave(s)
			return on.grow == 3.0,
		"Hedge of Bones": func():
			Hurt.kill(s, near_it()[0])
			var g: float = on.grow
			Waves.earth_wave(s)
			return g == 1.0 and on.grow == 1.0,
		"The Closing Thorns": func():
			var e: Dictionary = near_it()[0]
			on.dealT = s.t
			var shut := Deals.shut(s, e)
			var hard := trap_dmg()
			on.dealT = s.t - 6.0
			var none := trap_dmg()
			on.dealT = s.t - 12.0
			return is_([hard, none, trap_dmg()], shut and none == 0.0 and near(hard / trap_dmg(), 4.0) and not Deals.shut(s, e)),
		"The Patient Jaw": func():
			s.enemies = []
			on.armed = true
			var cold := trap_dmg()
			for i in 85: DealActs.tick(s, 0.05)
			var warm := trap_dmg()
			for i in 800: DealActs.tick(s, 0.05)
			return is_([cold, warm, trap_dmg()], near(warm / cold, 4.0) and near(trap_dmg() / cold, 20.0)),
		"Mark of the Hunt": _big,
		"The Wandering Mire": _walks,
		"Harvest of Thorns": func():
			var e: Dictionary = near_it()[0]
			Hurt.apply(s, e, "thorns", 10.0, 1.0)
			round_()
			return e.hp < e.max and Hurt.stacks(s, e, "thorns") == 0.0,
		"The Final Tithe": func():
			var i := other("Bramble Post")
			s.slots[i].grow = 4.0
			s.mana = 0.0
			Deals.tithes(s, 1.0)
			return s.mana == 1.0 and s.slots[i].grow == 3.0,
		"Law of the Harvest King": func():
			return Turrets.tower_ctx(s).law == { "x": 2.0, "else": 0.5 } and _law(),
		"The Immortal Orchard": func():
			var i := other()
			Board.stronger(s, s.slots[i], 6.0)
			var t: Dictionary = s.slots[i]
			var lives: float = s.fort.hp
			Board.fall_pad(s, i)
			var gone: bool = s.slots[i] == null
			run(s, 5.2)
			return is_([gone, s.fort.hp - lives], gone and s.slots[i] == t and t.lvl == 7.0 and s.fort.hp == lives - 1.0),
		"Dead Man's Harvest": func():
			pad = other()
			var e: Dictionary = near_it()[0]
			var dps := Turrets.tower_dps(s, pad)
			Board.fall_pad(s, pad)
			return is_([dps, e.max - e.hp], near(e.max - e.hp, dps * 20.0, 0.05) and s.frail == 0.5),
		"The Mad Mill": func():
			s.deck = [Fx.inst(s, "Kindling")]
			on.drawT = 7.99
			near_it()
			run(s, 0.2)
			if s.hand.size() != 1: return false
			var to: float = s.hand[0].hotTo
			on.on = false
			s.slots[pad] = null
			run(s, 10.5)
			return is_(to, s.hand.is_empty() and s.discard.size() == 1),
		"Mill on the Dead Hill": _alone.bind(3.0),
		"The Restless Dead": func():
			var all := near_it(3).duplicate()
			Hurt.kill(s, all[0])
			var n: int = s.undead.size()
			on.on = false
			var was: float = lost(all.slice(1))
			run(s, 5.0)
			var hit := lost(all.slice(1)) - was
			run(s, 6.0)
			return is_([n, hit, s.undead.size()], n == 1 and hit > 0.0 and s.undead.is_empty()),
		"Grave of Giants": func():
			var all := near_it(2).duplicate()
			all[0].elite = true
			Hurt.kill(s, all[1])
			var none: float = on.get("grow", 0.0)
			Hurt.kill(s, all[0])
			return is_([none, on.grow], on.grow - none == 25.0),
		"Blood of the Mother": func():
			var i := other()
			bleed(2.0)
			var g: float = s.slots[i].grow
			Waves.earth_wave(s)
			return g == 6.0 and s.slots[i].grow == 6.0,
		"The Evergreen Crown": func():
			var i := other()
			var j := other()
			s.slots[i].grow = 5.0
			Board.fall_pad(s, i)
			return s.slots[j].grow == 5.0 and not DealActs.heals(s, s.slots[j]),
		"The Sundered Oak": func():
			s.hand = []
			on.grow = 7.0
			DealActs.tick(s, 0.05)
			DealActs.tick(s, 0.05)
			if s.hand.size() != 1 or not s.hand[0].get("fade"): return false
			var half := Lane.nearest_pad(s, pad, func(j: int): return s.slots[j] == null and s.back[j] == null)
			s = SiegeSave.read(SiegeSave.write(s))
			on = s.slots[pad]
			CardPlay.play(s, 0.0, half)
			DealActs.tick(s, 0.05)
			var t: Dictionary = s.slots[half]
			var two: bool = s.hand.is_empty() and t.lvl == 15.0 and t.grow == 7.0 and t.card.name == on.card.name and on.half == t.uid
			s.slots[half].erase("firmTo")
			Board.fall_pad(s, half)
			DealActs.tick(s, 0.05)
			return is_([half, two], two and s.slots[pad] == null),
		"The Old Oath": _hermit,
		"The Endless Maze": func():
			var e: Dictionary = walking(s, beside(s, pad))[0]
			var from: float = e.y
			DealActs.tick(s, 0.05)
			e.y = from - 60.0 if from > 62.0 else 0.5
			var out: float = e.y
			DealActs.tick(s, 0.05)
			return is_([from, out, e.y], e.get("mazed") and e.y == from and e.hurry == 1.2),
		"Den of the Beast": func():
			var all := near_it(2).duplicate()
			all[1].hp = 9.0e11
			on.dealC = 11.99
			DealActs.tick(s, 0.05)
			return is_([all[0].max - all[0].hp, hits().dps], near((all[0].max - all[0].hp) / Hurt.all_x(s), hits().dps * 60.0) and all[1].hp == 9.0e11),
		"Grove of the Quiet Gods": func():
			var full: float = Turrets.tower_ctx(s).all
			DealActs.played(s, { "name": "Tide Pool" }, true)
			return full > 0.0 and Turrets.tower_ctx(s).all == 0.0,
		"The Endless Moot": func():
			s.deck = [Fx.inst(s, "Landslide"), Fx.inst(s, "Landslide"), Fx.inst(s, "Landslide")]
			on.dealC = 14.99
			DealActs.tick(s, 0.05)
			return s.hand.size() == 2 and Piles.cost_of(s, s.hand[0]) == Piles.printed_cost(s, s.hand[0]) + 1.0,
		"Root of All Kings": func(): return calc().rate == 0.0 and Fx.of(s, on.card.name).share == 3.0,
		"The Deepest Root": func():
			var all := near_it(2).duplicate()
			all[0].hp = 5.0e11
			run(s, 1.0)
			return all[1].hp < all[1].max and all[0].hp == 5.0e11 and near(calc().rate, 0.125),
		# ---------------- Coldharrow ----------------
		"The Long Avalanche": func():
			var all := near_it(3).duplicate()
			run(s, 3.0)
			return is_(all.map(func(e): return Frost.frozen(s, e)), all.all(func(e): return Frost.frozen(s, e))),
		"Winter's Grudge": func():
			var none := shot()
			var all := near_it(2)
			for e in all: e.iceUntil = s.t + 99.0
			return near(shot() / none, 3.2),
		"Gold Fever": func():
			s.hold = false
			s.aff = 20.0
			near_it()
			run(s, 1.0)
			return is_(s.aff, s.aff < 19.0),
		"The Miser King": func():
			s.hold = false
			s.aff = 20.0
			return not Frost.delve(s, 1.0) and Fx.of(s, on.card.name).affRate >= 0.12,
		"The Final Audit": func():
			s.hold = false
			s.aff = 23.0
			round_()
			return is_([on.lvl, s.aff], on.lvl == 19.0 and s.aff == 0.0),
		"Fool's Gold": _glass.bind(3.0),
		"The Great Reel": func():
			s.hold = false
			s.aff = 10.0
			var all := near_it(3).duplicate()
			on.clock = 24.0
			Frost.tick(s, 0.05)
			return is_(s.aff, s.aff == 0.0 and all.all(func(e): return e.y > e.stay)),
		"Noose of the Mountain": func():
			s.hold = false
			s.aff = 30.0
			var all := near_it(2).duplicate()
			on.clock = 24.0
			Frost.tick(s, 0.05)
			var none: bool = all.all(func(e): return e.y == e.stay)
			all[1].elite = true
			Frost.tick(s, 0.05)
			return is_([none, all[1].y - all[1].stay], none and all[1].y > all[1].stay and _big()),
		"Winter's Executioner": func():
			var all := near_it(2).duplicate()
			all[0].iceUntil = s.t + 99.0
			run(s, 1.5)
			return all[0].dead and near(calc().rate, 0.125),
		"The Pale Rider": _walks,
		"One Last Charge": func():
			var one := takes(3.0)
			make("Blast Crew", 0)
			return is_(one, near(takes(3.0, 1), one) and takes(16.0, 4) > one * 4.0),
		"Nobody Comes Home": func():
			var e: Dictionary = near_it()[0]
			var one := shot()
			Board.fall_pad(s, pad)
			return is_([one, e.max - e.hp], near((e.max - e.hp) / Hurt.all_x(s), one * 10.0, 0.05)),
		"The Deep Greed": func():
			Mana.gain_affinity(s, 50.0)
			return s.aff == 10.0 and Fx.of(s, on.card.name).lode >= 0.06,
		"When the Mountain Falls": func():
			var e: Dictionary = near_it()[0]
			e.y = 95.0
			e.hp = e.max
			var one := shot()
			round_()
			return is_([one, e.max - e.hp], near((e.max - e.hp) / Hurt.all_x(s), one * 10.0, 0.05)),
		"The Devil's Mule": func():
			var way := _walks()
			var was: float = s.aff
			var e: Dictionary = near_it()[0]
			on.at = Lane.ep(s, e)
			Hurt.kill(s, e)
			return is_([way, s.aff - was], way and s.aff > was),
		"The Stubborn King": _alone.bind(3.0),
		"Thin Ice": func():
			var seven := near_it(7).duplicate()
			DealActs.tick(s, 0.05)
			var none := lost(seven)
			var all := near_it(8).duplicate()
			DealActs.tick(s, 0.05)
			return is_([none, all[0].hp / all[0].max], none == 0.0 and near(all[0].hp / all[0].max, 0.5) and Deals.rests(s, on)),
		"The Cruel Mirror": func():
			var e: Dictionary = near_it()[0]
			var plain := Hurt.damage(s, e, 10.0)
			e.iceUntil = s.t + 9.0
			return near(Hurt.damage(s, e, 10.0) / plain, 3.0),
		"The Held Breath": func():
			var e: Dictionary = near_it()[0]
			Frost.freeze(s, e, 5.0, true)
			var none: bool = e.hp == e.max and on.saved == 1.0
			DealActs.played(s, { "name": "Tide Pool" }, true)
			return is_([none, e.hp], none and e.hp < e.max and on.saved == 0.0),
		"Widow's Powder": func(): return near(grows(trap_dmg, bleed.bind(5.0)), 3.0),
		"The Greedy Pump": func():
			s.hold = false
			s.aff = 9.0
			s.aff = 0.0
			var dry := takes(1.0)
			s.aff = 30.0
			on.armed = true
			var wet := takes(1.5)
			return is_([dry, wet, s.aff], near(wet / dry, 12.0) and s.aff == 20.0),
		"The Deep Sleeper": func():
			on.dealT = s.t
			var n: float = on.get("shots", 0.0)
			near_it()
			s.aff = 0.0
			run(s, 9.0)
			var went: float = on.shots - n
			on.dealT = s.t - 10.0
			return is_(went, went >= 8.0 and Deals.rests(s, on)),
		"The Price of Passage": func():
			var i := other()
			var e: Dictionary = near_it()[0]
			var was := Turrets.tower_dps(s, i)
			on.t = 99.0
			Epic.dig(s, on, Fx.of(s, on.card.name), pad, 0.05)
			return is_([on.get("fell"), e.hurry], near(Turrets.tower_dps(s, i) / was, 1.05) and e.hurry == 1.25),
		"Grave of Kings": func():
			var all := near_it(2).duplicate()
			on.t = 99.0
			Epic.dig(s, on, Fx.of(s, on.card.name), pad, 0.05)
			var none: bool = all.all(func(e): return e.y == e.stay and not e.dead)
			all[1].elite = true
			on.t = 99.0
			Epic.dig(s, on, Fx.of(s, on.card.name), pad, 0.05)
			return none and all[1].dead,
		"House of All Winters": func():
			var cost := func(n: String) -> float: return Piles.cost_of(s, Fx.inst(s, n)) - Piles.printed_cost(s, Fx.inst(s, n))
			return cost.call("Landslide") == -1.0 and cost.call("Tide Pool") == 1.0,
		"The Threefold Throne": func():
			var i := other()
			var three := func(): for c in ["Tide Pool", "Firebolt", "Landslide"]: DealActs.played(s, { "name": c }, true)
			return near(grows(func(): return Turrets.tower_dps(s, i), three), 2.5),
		"The Sealed Vault": func():
			s.aff = 10.0
			s.spentAll = 0.0
			var held := Frost.strong(s)
			s.spentAll = 50.0
			return near(held, Frost.strong(s)) and near(held, 0.03 * 40.0 * Fx.f_mult(s, on)),
		"Ransom of the Slain": func():
			s.aff = 0.0
			bleed(2.0)
			var got: float = s.aff
			s.aff = 0.0
			s.spentAll = 10.0
			return got == 20.0 and near(Frost.strong(s), 0.03 * 5.0 * Fx.f_mult(s, on)),
		"The Last Payday": func(): return Frost.store(bare_hold()) == 1.5 and Deals.times(s, "dealFill") == 0.5,
		"The Red Ledger": func():
			s.mana = 0.0
			s.aff = 0.0
			var lives: float = s.fort.hp
			var most: float = s.fort.max
			hold(["Landslide"])
			var cost := Piles.cost_of(s, s.hand[0])
			near_it()
			s.hand = [Fx.inst(s, "Landslide")]
			s.mana = 0.0
			s.aff = 0.0
			var paid := CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0]))
			return is_([cost, paid, lives - s.fort.hp], paid and lives - s.fort.hp == ceilf(cost / 3.0) and most - s.fort.max == ceilf(cost / 3.0)),
	}


func bare_hold() -> Dictionary:
	s.hold = false
	return s


func _law() -> bool:
	var i := other("Bramble Post")
	var j := other()
	var strong := func(p: int) -> float: return shot_of(p) / _without(p)
	return is_([strong.call(i), strong.call(j)], near(strong.call(i), 2.0) and near(strong.call(j), 0.5))

func shot_of(p: int) -> float: return calc(p).shotDmg

func _without(p: int) -> float:
	on.on = false
	var x := shot_of(p)
	on.on = true
	return x
