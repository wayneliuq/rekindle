extends "res://tests/kit.gd"
## What a siege keeps right while it is played: what a wall gives is taken back whole, a number shown is the number played, a card
## keeps in a pile what is its own, and only a castle that fought is paid.


func go() -> void:
	quiet = true
	walls()
	previews()
	built_fresh()
	crown()
	blows()
	stacking()
	pulses()
	stoked_rain()
	resisted()
	skipped()
	gifts()
	discounts()


# ---------- walls ----------

## Every Trap that adds fortress health, and two fused ones.
func _walls() -> Array:
	return Cards.CARD.keys().filter(func(n): return Fx.of(siege(), n).get("wall")) + [Fusion.fusion_name("Spike Pit", "Stone Wall", "Welding Rig"), Fusion.fusion_name("Stone Wall", "Quarry Wall", "Welding Rig")]


## However strong a wall got while it stood, the fortress is as strong without it as it was before.
func walls() -> void:
	var ways := {
		"left alone": func(_s: Dictionary, _i: int): pass,
		"grown": func(s: Dictionary, i: int): s.back[i].grow = s.back[i].get("grow", 0.0) + 9.0,
		"tempered": func(s: Dictionary, i: int): s.back[i].card.pow *= Spoils.TEMPER,
		"merged": func(s: Dictionary, i: int): give(s, s.back[i].card.name, i),
		"grown and merged": func(s: Dictionary, i: int):
			s.back[i].grow = 5.0
			give(s, s.back[i].card.name, i),
		"better studied": func(s: Dictionary, _i: int): Siege.study(s, {}, {}, _ranks(3.0), {}) }
	for card in _walls():
		if Fusion.is_fused(card): Fusion.learn_fusion(siege(), card)
		for way in ways:
			var s := bench()
			var bare: float = s.fort.max
			var i := put(s, card)
			if not ok("%s can be built" % card, i >= 0): continue
			if not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], i, "armed")
			var gave: float = s.fort.max - bare
			ways[way].call(s, i)
			ok("%s, %s: the fortress has what its walls give" % [card, way], near(s.fort.max, bare + Board.walls(s), 0.0) and gave > 0.0)
			if "merged" in way:
				ok("%s, %s: it gives more than before, and both halves are level 2" % [card, way], s.fort.max > bare + gave
					and s.back[i].lvl == 2.0 and (s.back[i].get("also") == null or s.back[i].also.lvl == 2.0))
			Board.clear_fort(s, i)
			ok("%s, %s: gone, it leaves the fortress as it was (%d, now %d)" % [card, way, bare, s.fort.max], near(s.fort.max, bare, 0.0) and s.fort.hp <= s.fort.max)
	var s := bench()
	var at := put(s, "Spike Pit")
	s.hand = [J.mix([Fx.inst(s, "Spike Pit"), { "lv0": 3.0 }])]
	CardPlay.play(s, 0, at)
	ok("a card with levels of its own brings them to a Trap as to a turret", s.back[at].lvl == 4.0)


# ---------- numbers ----------

## A siege in which each kind of thing that changes a number is at work.
func _states() -> Dictionary:
	var rich := func(more := {}) -> Dictionary:
		var s := bench(more)
		for card in ["Archer Loft", "Spray Tower", "Stone Wall"]: put(s, card)
		s.aff = 20.0
		s.affEl = "Water"
		return s
	var states := {}
	states["at rest"] = rich.bind({ "realm": 3.0 })
	states["rank 3"] = func() -> Dictionary: return rich.call({ "ranks": _ranks(3.0) })
	states["a head start"] = func() -> Dictionary:
		var s: Dictionary = rich.call({ "ranks": _ranks(3.0) })
		s.ahead = { "to": 20.0, "paid": 0.0, "draws": 0.0 }
		return s
	states["a Crown of Thorns"] = func() -> Dictionary:
		var s: Dictionary = rich.call()
		Spoils.put_on(s.eff, "thorns")
		return s
	for id in ["twins", "toy", "star"]: states[id] = rich.bind({ "omen": id })
	return states


func _ranks(rank: float) -> Dictionary:
	var out := {}
	for n in Cards.CARD: out[n] = rank
	return out


## What the drag and the card show is what the pad has once the card is played, and looking changes nothing.
func previews() -> void:
	var states := _states()
	for at in states:
		for card in Cards.CARD:
			if Fx.target_kind(card) == "none": continue
			for onto in ["a turret", "a Trap", "itself"]:
				var s: Dictionary = states[at].call()
				var pad := 0 if onto == "a turret" else 2 if onto == "a Trap" else put(s, card)
				if pad < 0 or onto == "itself" and Fx.target_kind(card) == "turret": continue
				s.hand = [Fx.inst(s, card)]
				s.mana = 99.0
				s.aff = 20.0
				var was := SiegeSave.write(s)
				var shown = Show.drop_preview(s, pad, card)
				ok("%s, %s on %s: looking changes nothing" % [at, card, onto], SiegeSave.write(s) == was)
				if shown == null or not CardPlay.play(s, 0, pad): continue
				s.aff = minf(20.0, s.aff)  # what the play itself gives comes after
				var is_now := Show._head(Show.pad_numbers(s, pad))
				ok("%s, %s on %s: shown %s, is %s" % [at, card, onto, shown.after, is_now], near(shown.after, is_now, 0.0001))


## The numbers on a card in the hand are those of the building it makes, with nobody near it.
func built_fresh() -> void:
	for ahead in [null, { "to": 20.0, "paid": 0.0, "draws": 0.0 }]:
		for card in Cards.CARD:
			if not Fx.target_kind(card) in ["slot", "back"]: continue
			var s := bench({ "ranks": _ranks(3.0) })
			s.ahead = ahead
			var shown = Show.card_numbers(s, card)
			var pad := put(s, card)
			if pad < 0: continue
			s.aff = 0.0  # what the play itself gives comes after
			s.affMax = 0.0
			var n = Show.pad_numbers(s, pad)
			ok("%s: the card says %s, the pad %s%s" % [card, Show._head(shown), Show._head(n), " in a head start" if ahead else ""],
				near(Show._head(shown), Show._head(n), 0.0001) and shown.hp == n.hp)


## A relic that makes all damage stronger is in every number, once.
func crown() -> void:
	var s := bench()
	Spoils.put_on(s.eff, "thorns")
	var e: Dictionary = standing(s, 40.0)[0]
	var says := Show.spell_hit(s, "Firebolt", Fx.of(s, "Firebolt").dmg)
	give(s, "Firebolt")
	ok("Crown of Thorns: a spell shows the damage it does (%d, %d)" % [says, STAND - e.hp], near(STAND - e.hp, says))
	var both := standing(s, 40.0, 2)
	Frost.freeze(s, both[0], 5.0)
	Hurt.damage(s, both[0], 1000.0)
	var had: float = both[0].iceHeld
	both[1].hp = STAND
	Frost._break(s, both[0])
	ok("  and ice that breaks gives back half of what it held (%d of %d)" % [STAND - both[1].hp, had], near(STAND - both[1].hp, had * Frost.BREAK))


# ---------- blows and statuses ----------

## Whoever breaks the Shield, Drowned Bastion pulls the nearest back.
func blows() -> void:
	for ranged in [false, true]:
		var s := bench()
		trap(s, "Drowned Bastion")
		var e: Dictionary = crowd(s, [{ "y": 0.0, "ranged": ranged }])[0]
		s.fort.shield = 1.0
		e.atk = 5000.0
		Siege.step(s)
		ok("the Shield broken by %s enemies: they are pulled back (%.1f)" % ["ranged" if ranged else "other", e.y], s.fort.shield == 0.0 and e.y > 10.0)


## No hit takes stacks away, and only Deep Wounds goes past a card's number.
func stacking() -> void:
	for past in 3:
		for st in ["chill", "soak", "burn", "drag", "thorns", "scorch", "seeded"]:
			var s := siege({ "skills": { "Deep Wounds": float(past) } })
			var e: Dictionary = crowd(s, [{ "y": 50.0 }])[0]
			var last := 0.0
			for n in [3.0, 1.0, 2.0, 3.0, 3.0, 3.0, 1.0]:
				Hurt.apply(s, e, st, n, 7.0)
				var now := Hurt.stacks(s, e, st) if st != "chill" or not Frost.frozen(s, e) else last
				ok("%s %d with Deep Wounds %d: %d stacks after %d" % [st, n, past, now, last], now >= last and now <= maxf(last, n + past))
				last = now


## The extra shot of a rank 3 turret carries its own statuses and those of its equips, the higher of each.
func pulses() -> void:
	var s := bench({ "ranks": { "Spray Tower": 3.0 } })
	var i := put_best(s, "Spray Tower")
	give(s, "Tide Lens", i)
	standing(s, beside(s, i), 3)
	s.slots[i].builtAt = s.t
	var soak: float = Turrets.tower_calc(s, i).on.soak
	var least := INF
	for n in 200:
		run(s, Num.N.tick)
		for l in s.lobs: least = minf(least, l.on.soak)
	ok("a turret's extra shot has the Soak its equip gives (%s of %s)" % [least, soak], least == soak and soak > 1.0)


## Stoke halves what an All-in card counts, also for how long it rains.
func stoked_rain() -> void:
	var secs := func(stoke: float) -> float:
		var s := siege()
		standing(s, 40.0, 3)
		s.stoke = stoke
		s.hand = [Fx.inst(s, "Monsoon")]
		s.mana = 6.0
		CardPlay.play(s, 0)
		return s.rains[0].until - s.t
	ok("a Stoked Monsoon rains half as long for its mana (%s, %s)" % [secs.call(1.0), secs.call(0.0)], near(secs.call(1.0) * 2.0, secs.call(0.0)))


## A boss resists the element of its realm however a spell gets to it: at once, as rain, or by what stays on the ground.
func resisted() -> void:
	for card in ["Tidal Volley", "Monsoon", "Riptide"]:
		var took := func(realm: float) -> float:
			var s := bench({ "realm": realm })
			var e: Dictionary = standing(s, 40.0, 1, { "boss": "Barnacus" })[0]
			give(s, card)
			s.chain = 0.0
			run(s, 2.0)
			return STAND - e.hp
		ok("%s: a boss of Vulkrave resists all of it" % card, near(took.call(1.0), took.call(0.0) * Num.N.realmResist))


# ---------- the start ----------

func skipped() -> void:
	var with_signs := 0
	for n in 12:
		var s := siege({ "seed": 40.0 + n })
		HeadStart.skip_ahead(s, 26.0)
		ok("a head start knows the signs of its first waves", s.plans[0].w == s.wave + 1.0 and s.plan == s.plans[0])
		if s.plan.signs: with_signs += 1
		ok("  and they are the same after a reload", J.json(SiegeSave.read(SiegeSave.write(s)).plans) == J.json(s.plans))
	ok("  and some have one (%d of 12)" % with_signs, with_signs > 2)
	# mana over the limit
	var s := siege()
	HeadStart.skip_ahead(s, 26.0)
	Waves.call_wave(s)
	ok("what a head start leaves over the limit becomes Affinity", s.mana <= s.manaMax and s.aff > 0.0)
	s.enemies.clear()
	s.queue.clear()
	CardPlay.trim_hand(s)
	s.mana = s.manaMax + 3.0
	var plain := siege()
	plain.mana = plain.manaMax + 3.0
	Waves.call_wave(plain)
	Waves.call_wave(s)
	ok("  but only then: later calls leave Kindling's mana alone (%s, %s)" % [s.mana - s.manaMax, plain.mana - plain.manaMax],
		s.mana - s.manaMax == plain.mana - plain.manaMax and s.mana > s.manaMax)
	# giving up at once
	for deed in Deeds.CHECKS:
		s = siege()
		HeadStart.skip_ahead(s, 95.0)
		s.led["mx:curse"] = 2.0
		s.led["p"] = 1.0
		s.led["p:water"] = 1.0
		s.led["p:fire"] = 1.0
		s.wave = 100.0 if deed == "cursed" else s.wave
		if deed == "cursed": s.ahead.to = 101.0
		ok("%s is not done by skipping" % deed, not Deeds.CHECKS[deed].call(s))
	var d := Dynasty.new_dynasty()
	s = siege()
	HeadStart.skip_ahead(s, 45.0)
	var end := Dynasty.end_siege(d, s, 5.0)
	ok("a castle that never fought pays no Sparks and is not where the next one starts from", end.embers == 0.0 and d.lastFall.is_empty())


## A turret that is on the map from the start is as good as one you play.
func gifts() -> void:
	for skill in [{ "Firm Foundations": 2.0 }, {}]:
		var s := siege({ "deck": ["Oak Seed", "Bramble Seed", "Monsoon", "Monsoon"], "skills": skill, "bloodlines": [] if skill else ["Old Habits"] })
		var seeds: Array = s.slots.filter(func(t): return t != null)
		ok("a Seed that starts built sprouts in its time", seeds and seeds.all(func(t): return t.get("sowAt", 0.0) > 0.0))
	var s := siege({ "deck": ["Oak Seed"], "bloodlines": ["Old Habits"], "realm": 1.0 })
	ok("Old Habits loses no card", s.hand.size() + s.deck.size() + s.slots.filter(func(t): return t != null).size() == 1)
	# what is the card's own stays its own
	s = bench()
	s.hand = [J.mix([Fx.inst(s, "Bramble Seed"), { "pdisc": 1.0 }])]
	CardPlay.play(s, 0, 0)
	Board.sprout(s, 0)
	ok("a Seed grew", s.slots[0].card.name != "Bramble Seed")
	Board.clear_tower(s, 0)
	ok("a Seed that was cheaper for the siege still is when it comes back", s.discard[-1].name == "Bramble Seed" and s.discard[-1].get("pdisc") == 1.0)


## Lock Keeper's Discount is for so many cards, the dearest first.
func discounts() -> void:
	var s := bench()
	s.hand = ["Trebuchet", "Trebuchet", "Archer Loft"].map(func(n): return Fx.inst(s, n))
	Piles.discount_max(s, 2.0)
	ok("two dearest cards cost 1 less each %s" % [s.hand.map(func(c): return c.disc)], s.hand.map(func(c): return c.disc) == [1.0, 1.0, 0.0])
