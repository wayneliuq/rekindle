extends "res://tests/kit.gd"
## What a siege keeps right while it is played: what a wall gives is taken back whole, a number shown is the number played, a card
## keeps in a pile what is its own, and only a castle that fought is paid.


func go() -> void:
	quiet = true
	walls()
	previews()
	built_fresh()
	crown()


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
