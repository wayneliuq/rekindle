extends "res://tests/kit.gd"
## What a siege keeps right while it is played: what a wall gives is taken back whole, a number shown is the number played, a card
## keeps in a pile what is its own, and only a castle that fought is paid.


func go() -> void:
	quiet = true
	walls()
	raised()
	all_in()
	crowned()
	mirrored()
	out_of_reach()
	fastest()
	previews()
	built_fresh()
	crown()
	blows()
	stacking()
	pulses()
	stoked_rain()
	echoes()
	circles()
	free_casts()
	left_behind()
	moved_on()
	taken_down()
	drawn()
	older()
	skipped()
	gifts()
	discounts()
	hurried()


# ---------- walls ----------

## Every Trap that adds fortress health.
func _walls() -> Array:
	return Cards.CARD.keys().filter(func(n): return Fx.of(siege(), n).get("wall"))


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
				var most: bool = Board.wall_add(s, s.back[i]) == Num.N.wallMost
				ok("%s, %s: it gives more than before, and is level 2" % [card, way], (most or s.fort.max > bare + gave) and s.back[i].lvl == 2.0)
			Board.clear_fort(s, i)
			ok("%s, %s: gone, it leaves the fortress as it was (%d, now %d)" % [card, way, bare, s.fort.max],
				near(s.fort.max, bare, 0.0) and s.fort.hp <= s.fort.max)
	var s := bench()
	var at := put(s, "Spike Pit")
	s.hand = [J.mix([Fx.inst(s, "Spike Pit"), { "lv0": 3.0 }])]
	CardPlay.play(s, 0, at)
	ok("a card with levels of its own brings them to a Trap as to a turret", s.back[at].lvl == 4.0)


## A wall that grows or is Tempered while it stands gives what one built that strong gives, whatever the fortress lost before.
func raised() -> void:
	for how in ["grown", "Tempered"]:
		var s := bench()
		var i := put(s, "Ironwood Rampart")
		if not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], i, "armed")
		var gave := Board.walls(s)
		s.fort.hp -= 2.0
		var hurt: float = s.fort.max - s.fort.hp
		var bare: float = s.fort.max - gave
		if how == "grown": s.back[i].grow = 9.0
		else: Spoils.temper(s, "Ironwood Rampart")
		Siege.step(s)
		ok("a standing wall that is %s gives more (%d, was %d)" % [how, Board.walls(s), gave],
			Board.walls(s) > gave and near(Board.walls(s), Board.wall_add(s, s.back[i]), 0.0) and near(s.fort.max, bare + Board.walls(s), 0.0))
		ok("and heals nothing else", near(s.fort.max - s.fort.hp, hurt, 0.0))
		Board.clear_fort(s, i)
		ok("gone, it takes all of that back", near(s.fort.max, bare, 0.0))


## What makes the next card free is not wasted on a card that spends all mana anyway.
func all_in() -> void:
	var s := bench()
	s.eff.firstSpellFree = true
	s.sp.freeNext = true
	s.hand = [Fx.inst(s, "Inferno"), Fx.inst(s, "Undertow"), Fx.inst(s, "Undertow")]
	s.mana = 5.0
	standing(s, 40.0)
	CardPlay.play(s, 0.0)
	CardPlay.play(s, 2.0)
	ok("its free copy was cast too", s.spellsCast == 2.0)
	ok("All-in leaves Quicklime and First Words to the next card", s.hand.size() == 2 and s.sp.freeNext and not s.spell0 and Piles.cost_of(s, s.hand[0]) == 0.0)
	CardPlay.play(s, 0.0)
	ok("which uses them up", s.hand.size() == 1 and not s.sp.freeNext and s.spell0 and Piles.cost_of(s, s.hand[0]) > 0.0)


## Sunken Crown: a round's first card costs 1 more, and every ninth round the hand costs nothing.
func crowned() -> void:
	var s := bench()
	s.hand = [Fx.inst(s, "Archer Loft"), Fx.inst(s, "Archer Loft"), Fx.inst(s, "Archer Loft")]
	var plain := Piles.cost_of(s, s.hand[0])
	Spoils.add_heir(s, "sunken")
	ok("Sunken Crown: the first card costs 1 more", Piles.cost_of(s, s.hand[0]) == plain + 1.0)
	s.mana = 9.0
	ok("which is paid", CardPlay.play(s, 0.0, empty_pads(s)[0]) and s.mana == 9.0 - plain - 1.0)
	ok("the second one doesn't", Piles.cost_of(s, s.hand[0]) == plain)
	s.wave = 8.0
	call_wave(s)
	ok("in every ninth round every card is free, the first too", s.wave == 9.0 and s.hand.all(func(c): return Piles.cost_of(s, c) == 0.0))


## Vitrex's mirror swallows a spell that hits, not a drop of rain.
func mirrored() -> void:
	var s := bench()
	var e: Dictionary = foes(s, [{ "y": 40.0, "boss": "Vitrex" }], { "hp": 1e9, "max": 1e9, "mirrorTo": 1e9 })[0]
	s.rains = [{ "name": "Monsoon", "until": s.t + 9.0, "dps": 10.0, "pow": 1.0, "front": 1.0, "at": null }]
	Lasting.rain(s, 0.05)
	ok("rain hurts Vitrex and leaves the mirror whole", e.hp < 1e9 and e.has("mirrorTo"))
	var was: float = e.hp
	Hurt.source(s, "spell:Inferno", "Inferno")
	Hurt.damage(s, e, 100.0)
	ok("a spell's hit is swallowed", e.hp == was and not e.has("mirrorTo") and e.cracks == 1.0)


## A ranged enemy that is pushed away from its turret walks back before it shoots again.
func out_of_reach() -> void:
	var s := bench()
	var at := put(s, "Archer Loft")
	var e: Dictionary = crowd(s, [{ "y": 70.0, "x": 0.5, "ranged": true }])[0]
	for i in 1200:
		s.slots[at].hp = 1e9
		e.hp -= 1.0
		Siege.step(s)
		if e.get("lock") != null: break
	ok("it shoots", e.get("lock") == float(at))
	e.y = 99.0
	s.fx.clear()
	s.slots[at].hp = 1e9
	Siege.step(s)
	ok("out of reach it walks and shoots nothing", s.slots[at].hp == 1e9 and e.y < 99.0)


## The damage a second on a pad counts no shots that are never fired.
func fastest() -> void:
	var s := bench()
	var at := put(s, "Archer Loft")
	s.eff.towerRate = 100.0
	var n: Dictionary = Show.pad_numbers(s, at)
	s.eff.towerRate = 200.0
	ok("a turret at its fastest says so, and faster is no more", n.fastest and n.dps > 0.0 and Show.pad_numbers(s, at).dps == n.dps)


# ---------- numbers ----------

## A siege in which each kind of thing that changes a number is at work.
func _states() -> Dictionary:
	var rich := func(more := {}) -> Dictionary:
		var s := bench(more)
		for card in ["Archer Loft", "Water Cannon", "Stone Wall"]: put(s, card)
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
				s.affMax = 20.0
				var was := SiegeSave.write(s)
				var shown = Show.drop_preview(s, pad, card)
				ok("%s, %s on %s: looking changes nothing" % [at, card, onto], SiegeSave.write(s) == was)
				if shown == null or not CardPlay.play(s, 0, pad): continue
				for k in ["aff", "affMax"]: s[k] = minf(20.0, s[k])  # what the play itself gives comes after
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
	for x in both: x.hp = STAND
	Frost._break(s, both[0])
	ok("  and ice that cracks gives back what it held, once more (%d of %d)" % [STAND - both[0].hp, had], had > 0.0 and near(STAND - both[0].hp, had))
	ok("  to nobody else", both[1].hp == STAND)


# ---------- blows and statuses ----------

## A turret's Shield takes the first of every blow, whoever strikes. Nothing stands before the lives of the castle.
func blows() -> void:
	for ranged in [false, true]:
		var s := bench()
		var pad: int = J.sort(empty_pads(s), func(x, y): return _gap(s, x) - _gap(s, y))[0]  # close enough to be hit by all
		give(s, "Archer Loft", pad)
		var t: Dictionary = s.slots[pad]
		var e: Dictionary = crowd(s, [{ "y": beside(s, pad), "ranged": ranged, "elite": true }])[0]
		t.shield = t.max * 0.5
		e.atk = 1.0
		run(s, 0.5)
		ok("a Shield before the turret, against %s enemies" % ("ranged" if ranged else "other"), t.hp == t.max and Shields.of(t) < t.max * 0.5)
		e.atk = t.max * 100.0
		run(s, 0.5)
		ok("  and not for ever", s.slots[pad] == null or t.hp < t.max)
	# no card gives the castle anything that stands before its lives
	for c in Cards.CARDS:
		var s := bench()
		if Fx.of(s, c.name).get("k") not in ["spell", "fort", "turret"]: continue
		s.slots = s.slots.map(func(_t): return null)
		give(s, c.name, free_site(s, c.name) if Fx.of(s, c.name).k != "spell" else -1)
		Waves.on_each_wave(s)
		var had: float = s.fort.hp
		Hurt.hit_fort(s, 1.0)
		ok("%s: a life lost is a life lost" % c.name, s.fort.hp == had - 1.0)


func _gap(s: Dictionary, pad: int) -> float:
	return RealmMap.gap(Lane.ep(s, { "path": 0.0, "y": beside(s, pad), "x": 0.0, "lat": 0.0 }), Lane.pad_at(s, pad), Num.N.laneWidth)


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
	var s := bench({ "ranks": { "Water Cannon": 3.0 } })
	var i := put_best(s, "Water Cannon")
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


## The Echo of a spell costs nothing and does all the damage the spell did, whatever makes that damage, also after a save.
func echoes() -> void:
	for rank in [1.0, 3.0]:
		for card in Cards.CARD:
			var s := bench({ "ranks": _ranks(rank) })
			if Fx.of(s, card).get("k") != "spell" or Aim.spell_aim(s, card) != "area" or Fx.of(s, card).get("fuse") or Epic.is_epic(card): continue
			if Gifts.is_gift(card): continue
			var foes := standing(s, 40.0, 4)
			s.affEl = "Water"
			s.hand = [Fx.inst(s, card), J.mix([Fx.inst(s, "Oak Seed"), { "rip": 3.0, "ripen": true }])]
			s.echoNext = 1.0
			s.t = 1000.0
			var hits := []
			for k in 2:
				s.aff = 20.0
				s.mana = 8.0 if k == 0 else 0.0
				for c in s.hand: if c.get("ripen"): c.rip = 3.0  # Ripe Reckoning takes what grew
				s.fx = []
				var i := J.find_ix(s.hand, func(c): return c.name == card)
				if k == 1 and not ok("%s, rank %d: an Echo that costs nothing" % [card, rank],
						i >= 0.0 and s.hand[i].get("fade") and Piles.cost_of(s, s.hand[i]) == 0.0 and s.echoNext == 0.0): break
				CardPlay.play(s, i, -1.0, Lane.ep(s, foes[0]))
				hits.append(s.fx.reduce(func(sum, ev): return sum + (ev.all if ev.e == "hit" else 0.0), 0.0))
				s = _reloaded(s)
				foes = s.enemies
				for e in foes:
					e.y = e.stay
					for st in e.st: e.st[st] = []
			if hits.size() < 2: continue
			ok("  %s is as strong: %d damage, first %d" % [card, hits[1], hits[0]],
				near(hits[1], hits[0], 0.02) or hits[1] > hits[0] and Fx.of(s, card).get("perCast"))
			ok("  and it makes no other", not s.hand.any(func(c): return c.name == card and c.get("fade")))


func _reloaded(s: Dictionary) -> Dictionary: return SiegeSave.read(SiegeSave.write(s))


## The circle a spell is aimed with holds everyone it hits, also at the rank that has a smaller one.
func circles() -> void:
	for rank in [1.0, 3.0]:
		for card in Cards.CARD:
			var s := bench({ "ranks": _ranks(rank) })
			var fx := Fx.of(s, card)
			if fx.get("k") != "spell" or not fx.get("dmg") or fx.get("fuse") or fx.get("once"): continue
			var foes := standing(s, 40.0, 40)
			for i in foes.size():
				foes[i].y = 10.0 + i * 2.0
				foes[i].stay = foes[i].y
			var at := Lane.ep(s, foes[15])
			s.hand = [Fx.inst(s, card)]
			s.mana = 9.0
			var inside := Lane.in_area(s, at, Aim.aim_radius(s, card)).size()
			CardPlay.play(s, 0, -1.0, at)
			var hit := foes.filter(func(e): return e.hp < STAND).size()
			if Aim.spell_aim(s, card) == "area" and not fx.get("everyone"):
				ok("%s, rank %d: the circle shows %d, %d are hit" % [card, rank, inside, hit], hit == inside)
			else: ok("%s, rank %d: no circle to aim (%d hit)" % [card, rank, hit], Aim.aim_radius(s, card) == Aim.radius(0.0, false) or fx.get("everyone") != null)


## A card that is cast for free has all the strength it would have had when played.
func free_casts() -> void:
	var pulled := func(free: bool) -> float:
		var s := bench()
		var e: Dictionary = crowd(s, [{ "y": 5.0 }])[0]
		s.hand = [J.mix([Fx.inst(s, "Breakwater"), { "fpow": 3.0, "boost": 1.5 }])]
		if free: Spells.reflex(s, "walls")
		else: CardPlay.play(s, 0)
		return Hurt.stacks(s, e, "drag")
	ok("a Reflex has the strength of the card (%d, %d)" % [pulled.call(true), pulled.call(false)],
		pulled.call(true) == pulled.call(false) and pulled.call(true) > 3.0)


# ---------- cards that leave ----------

## However a card leaves the hand or the map, it keeps what is its own for the siege and nothing of how it was held or played.
func left_behind() -> void:
	var own := { "pdisc": 1.0, "fpow": 1.5 }
	var passing := { "disc": 2.0, "rip": 3.0, "blaze": true, "boost": 1.5, "held": 4.0, "pow": 9.0, "stoke": 3.0, "x": 5.0 }
	var from_map := func(how: Callable) -> Callable:
		return func(s: Dictionary):
			s.slots[0] = Board.mk_tower(s, s.hand.pop_front(), 3.0)
			how.call(s)
	var ways := {
		"discarded": func(s): CardPlay.salvage(s, 0),
		"shuffled in by Fresh Orders": func(s):
			s.sk["Fresh Orders"] = 1.0
			CardPlay.fresh_orders(s),
		"replaced by Clean Slate": func(s): Omens.slate(s),
		"put aside by Fallow Field": func(s): Frost.cast(s, {}, { "shift": true }, []),
		"fused": func(s):
			s.hand.append(Fx.inst(s, "Trebuchet"))
			Hurt.source(s, "other", "", 0.0, { "pick": { "parts": [{ "hand": 0.0 }, { "hand": 1.0 }] } })
			Fusion.fuse(s, Fx.inst(s, "Fusion"), { "fuse": { "el": "any" } }),
		"replaced on the map": from_map.call(func(s): give(s, "Trebuchet", 0)),
		"taken down": from_map.call(func(s): Board.take_down(s, 0)),
		"fallen": from_map.call(func(s): Board.fall_pad(s, 0)),
		"blown back by the Heat Wave": from_map.call(func(s):
			s.slots[1] = Board.mk_tower(s, Fx.inst(s, "Trebuchet"), 3.0)
			Vulkrave._heats(s, { "id": 1.0, "boss": "Solmara", "mark": 0.0, "markUid": s.slots[0].uid })
			for c in s.hand: c.erase("hotTo")) }
	for way in ways:
		var s := bench({ "deck": ["Firebolt"] })
		var c: Dictionary = J.mix([Fx.inst(s, "Lock Keeper"), own, passing])
		s.hand = [c]
		s.deck = [Fx.inst(s, "Trebuchet")]
		s.discard = []
		ways[way].call(s)
		var now = J.find(s.hand + s.deck + s.discard + s.ash, func(x): return x.uid == c.uid)
		if not ok("%s: the card is still in the siege" % way, now != null): continue
		ok("%s: it keeps what is its own" % way, now.get("pdisc") == 1.0 and now.get("fpow") == 1.5)
		ok("%s: and nothing else %s" % [way, now], now.disc == 0.0 and Piles.PASSING.all(func(k): return not now.has(k)))


## Equips and Traps that make room, and what they gave.
func moved_on() -> void:
	# a wall that another Trap replaces
	var s := bench()
	var bare: float = s.fort.max
	var i := trap(s, "Ironwood Rampart")
	give(s, "Spike Pit", i)
	ok("a wall that another Trap replaces takes its health with it", s.fort.max == bare and s.back[i].card.name == "Spike Pit")
	# equips that move: the health they give moves with them
	for equip in ["Tide Lens", "Buttressed Base"]:
		s = bench()
		give(s, "Archer Loft", 0)
		give(s, "Oak Seed", 1)
		give(s, "Archer Loft", 2)
		s.slots[0].lvl = 2.0
		Board.rehp(s, s.slots[0])
		var plain := [s.slots[0].max, s.slots[2].max]
		give(s, equip, 2)
		var worn: int = s.slots[2].equips.size()
		Spells._tinker(s, "Tinker's Bench")
		ok("Tinker's Bench moves %s whole" % equip, s.slots[0].equips.size() == worn and s.slots[2].equips.is_empty())
		ok("  with the health it gives", s.slots[2].max == plain[1] and s.slots[0].max > plain[0] and s.slots[2].hp <= s.slots[2].max)
	for rank in [1.0, 3.0]:
		s = bench({ "ranks": _ranks(rank) })
		give(s, "Trebuchet", 0)
		give(s, "Archer Loft", 1)
		for q in ["Graft", "Iron Sights", "Tide Lens"]:
			give(s, q, 1)
		s.slots[1].grow = 4.0
		var all: float = s.slots[1].equips.size()
		Board.fall_pad(s, 1)
		ok("a Graft moves on, rank %d" % rank, s.slots[0].equips.size() == all and s.slots[0].get("grow", 0.0) == (4.0 if rank == 1.0 else 7.0))


## What the player takes down: its cards are in the discard pile already, and nothing comes of it.
func taken_down() -> void:
	var s := bench()
	give(s, "Archer Loft", 0)
	give(s, "Archer Loft", 0)
	for q in ["Graft", "Tide Lens"]: give(s, q, 0)
	give(s, "Trebuchet", 1)
	var cards: Array = [s.slots[0].card] + s.slots[0].equips
	var uids := cards.map(func(c): return c.of)
	var was := [s.mana, s.aff, s.hand.size(), s.discard.size(), s.slots[1].equips.size()]
	s.fx.clear()
	ok("a turret can be taken down", Board.take_down(s, 0) and s.slots[0] == null)
	ok("its card and equips are in the discard pile since they were played",
		uids.size() == 3 and uids.all(func(u): return s.discard.any(func(c): return c.uid == u)))
	ok("nothing is paid back, and no equip moves on", [s.mana, s.aff, s.hand.size(), s.discard.size(), s.slots[1].equips.size()] == was)
	ok("it did not fall", not s.discard.any(func(c): return c.get("lost")) and s.fx.map(func(e): return e.e) == ["down_pad"])
	ok("an empty pad has nothing to take down", not Board.take_down(s, 0))
	s = bench()
	var bare: float = s.fort.max
	var i := trap(s, "Ironwood Rampart")
	ok("a wall that is taken down takes its health with it", s.fort.max > bare and Board.take_down(s, i) and s.back[i] == null and s.fort.max == bare)
	i = trap(s, "Royal Banner")
	ok("a Monument can be taken down", Board.take_down(s, i) and s.back[i] == null and s.discard[-1].name == "Royal Banner")


# ---------- the start ----------

func skipped() -> void:
	var with_signs := 0
	for n in 12:
		var s := ready({ "seed": 40.0 + n })
		HeadStart.skip_ahead(s, 26.0)
		ok("a head start knows the signs of its first enemies", s.plans[0].w == s.band + 1.0 and s.plan == s.plans[0])
		if s.plan.signs: with_signs += 1
		ok("  and they are the same after a reload", J.json(SiegeSave.read(SiegeSave.write(s)).plans) == J.json(s.plans))
	ok("  and some have one (%d of 12)" % with_signs, with_signs > 2)
	# mana over the limit
	var s := ready()
	HeadStart.skip_ahead(s, 26.0)
	Flow.begin(s)
	s.still = true
	ok("what a head start leaves over the limit becomes Affinity", s.mana <= s.manaMax and s.aff > 0.0)
	s.enemies.clear()
	s.queue.clear()
	s.mana = s.manaMax + 3.0
	var plain := siege()
	plain.mana = plain.manaMax + 3.0
	call_wave(plain)
	call_wave(s)
	ok("  but only then: later calls leave Kindling's mana alone (%s, %s)" % [s.mana - s.manaMax, plain.mana - plain.manaMax],
		s.mana - s.manaMax == plain.mana - plain.manaMax and s.mana > s.manaMax)
	# giving up at once
	for deed in Deeds.CHECKS:
		s = ready()
		HeadStart.skip_ahead(s, 95.0)
		s.led["mx:curse"] = 2.0
		s.led["p"] = 1.0
		s.led["p:water"] = 1.0
		s.led["p:fire"] = 1.0
		s.wave = 100.0 if deed == "cursed" else s.wave
		if deed == "cursed": s.ahead.to = 101.0
		ok("%s is not done by skipping" % deed, not Deeds.CHECKS[deed].call(s))
	var d := Dynasty.new_dynasty()
	s = ready()
	HeadStart.skip_ahead(s, 45.0)
	var end := Dynasty.end_siege(d, s, 5.0)
	ok("a castle that never fought pays no Sparks and is not where the next one starts from", end.embers == 0.0 and d.lastFall.is_empty())


## Nothing puts a turret on the map by itself, also not before the first wave: what gives one gives a copy in the hand.
func gifts() -> void:
	for skill in [{ "Firm Foundations": 2.0 }, {}]:
		var s := siege({ "deck": ["Oak Seed", "Thistle Seed", "Monsoon", "Monsoon"], "skills": skill, "bloodlines": [] if skill else ["Old Habits"] })
		var free: Array = s.hand.filter(func(c): return c.get("fade"))
		ok("%s: %d free copies in the hand" % [skill, free.size()], free.size() == (2 if skill else 1)
			and free.all(func(c): return Piles.cost_of(s, c) == 0.0) and not s.slots.any(func(t): return t != null)
			and s.hand.size() + s.deck.size() == 4 + free.size())
	var s := siege({ "deck": ["Oak Seed"], "bloodlines": ["Old Habits"], "realm": 1.0 })
	ok("Old Habits loses no card", s.hand.size() + s.deck.size() == 2)
	# the Seed Vault
	s = bench()
	s.hand = []
	Board.clear_fort(s, 1.0)
	s.back[1] = Board.mk_fort(s, Fx.inst(s, "Seed Vault"), true)
	s.back[1].lvl = 4.0
	s.slots[0] = Board.mk_tower(s, Fx.inst(s, "Archer Loft"), 0.0)
	Board.fall_pad(s, 0.0)
	ok("Seed Vault: nothing stands by itself, and the row tells the wait", s.slots[0] == null and s.hand.is_empty()
		and Coming.list(s).any(func(e): return e.gives == "Echo" and e.left > 0.0))
	Waves.sprouts(s, s.sown[0].at)
	ok("  then a free copy comes", s.hand.size() == 1 and s.hand[0].get("fade") and s.sown.is_empty())
	CardPlay.play(s, 0.0, 0.0)
	ok("  as strong as the Vault", s.slots[0].card.name == "Archer Loft" and s.slots[0].lvl == 4.0)
	# what is the card's own stays its own
	s = bench()
	s.hand = [J.mix([Fx.inst(s, "Thistle Seed"), { "pdisc": 1.0 }])]
	CardPlay.play(s, 0, 0)
	Board.sprout(s, 0)
	ok("a Seed grew", s.slots[0].card.name != "Thistle Seed")
	Board.clear_tower(s, 0)
	ok("a Seed that was cheaper for the siege still is when it comes back", s.discard[-1].name == "Thistle Seed" and s.discard[-1].get("pdisc") == 1.0)


## Nobody is hit by a turret without a shot to see, and the circle around a pad is what the thing on it reaches.
func drawn() -> void:
	for gun in ["Trebuchet", "Archer Loft"]:
		var s := bench()
		var at := put_best(s, gun)
		give(s, "Harpoon Rig", at)
		var foe: Dictionary = standing(s, Lane.pad_at(s, at).y)[0]
		var seen := false
		for tick in 300:
			var from: int = s.fx.size()
			var hp: float = foe.hp
			Turrets.run(s, Num.N.tick)
			s.t += Num.N.tick
			if foe.hp == hp: continue
			seen = true
			ok("%s with Harpoon Rig: the shot is drawn" % gun, s.fx.slice(from).any(func(ev): return ev.e in ["shot", "lob"]))
			break
		ok("%s with Harpoon Rig hits" % gun, seen)
	var s := bench()
	var at := put(s, "Archer Loft")
	var bare := Reach.circle_at(s, at)
	give(s, "Miner's Lamp", at)
	ok("the circle grows with Miner's Lamp", Reach.circle_at(s, at) == bare + 2.0 * Num.N.rangeUnit and Reach.circle_at(s, at) == Reach.reach_at(s, at))
	for fort in Cards.CARD.keys().filter(func(n): return Fx.of(s, n).get("k") == "fort"):
		var pad := put(s, fort)
		if pad < 0: continue
		ok("%s has the circle standing that was shown while dragging" % fort, Reach.circle_at(s, pad) == Reach.circle_of(s, fort))
		Board.clear_fort(s, pad)
	var trap := put(s, "Linchpin")
	s.back[trap].lvl = Evo.at
	Evo.as_form(s, trap, 1, func():
		ok("the Hand of the Architect reaches 2 further", Reach.circle_at(s, trap) == Num.N.trapReach + 2.0 * Num.N.rangeUnit))


## TestFlight build 40 knows waves only: it sees no siege in one of today's, and starts a new one instead of a broken one.
func older() -> void:
	var saved: Dictionary = J.parse(SiegeSave.write(bench()))
	ok("an older version finds no siege", saved.keys() == ["siege"] and saved.siege.has_all(["over", "wave", "slots"]))


## Lock Keeper's Discount is for so many cards, the dearest first.
func discounts() -> void:
	var s := bench()
	s.hand = ["Trebuchet", "Trebuchet", "Archer Loft"].map(func(n): return Fx.inst(s, n))
	Piles.discount_max(s, 2.0)
	ok("two dearest cards cost 1 less each %s" % [s.hand.map(func(c): return c.disc)], s.hand.map(func(c): return c.disc) == [1.0, 1.0, 0.0])


## A turret fires at most once a step. What its rate promised beyond that is not fired later.
func hurried() -> void:
	var s := bench()
	var at := put_best(s, "Archer Loft")
	standing(s, Lane.pad_at(s, at).y)
	var shots := func(steps: int) -> int:
		s.fx = []
		for tick in steps:
			s.t += Num.N.tick
			Turrets.run(s, Num.N.tick)
		return s.fx.filter(func(ev): return ev.e == "shot").size()
	var slow: int = shots.call(200)
	s.sp.rallyUntil = 0.0
	s.eff.towerRate = s.eff.get("towerRate", 1.0) * 100.0
	var fast: int = shots.call(200)
	s.eff.towerRate /= 100.0
	var after: int = shots.call(200)
	ok("%d shots, hurried %d, and then %d again" % [slow, fast, after], fast == 200 and absi(after - slow) <= 1)
