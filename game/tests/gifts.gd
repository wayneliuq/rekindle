extends "res://tests/kit.gd"
## One-time cards: a spoil offers one, it comes to the hand, does what it says and is gone for the siege. And what became of flasks.

var went := false  ## was the card of played() played?


func go() -> void:
	offers()
	hand()
	effects()
	gone()
	autoplay()
	saves()


func offers() -> void:
	ok("there are eight", Gifts.names().size() == 8)
	ok("no pack has one", Cards.cards_in(4.0).all(func(c): return not Gifts.is_gift(c.name)))
	for n in Gifts.names(): ok("%s costs nothing and is spent" % n, Cards.CARD[n].cost == 0.0 and Cards.FX[n].spent)
	var seen := {}
	for from in ["boss", "dare"]:
		var s := siege()
		for i in 60:
			s.sp.picks.clear()
			var p: Dictionary = Spoils.offer_spoils(s, from, 10.0)
			var its: Array = p.offers.filter(func(o): return o.t == "gift")
			if its.size() != 1: ok("a spoil of a %s has one of them" % from, false)
			for o in its: seen[o.name] = true
	ok("every one comes up (%d)" % seen.size(), seen.size() == 8)
	var s := siege()
	s.hand = Gifts.names().map(func(n): return Fx.inst(s, n))
	ok("never one that you have", Gifts.roll(s) == null)


func hand() -> void:
	var s := siege()
	s.hand = []
	for full in [false, true]:
		while full and s.hand.size() < s.handMax: Piles.to_hand(s, Fx.inst(s, "Archer Loft"))
		s.sp.picks = [{ "from": "boss", "label": "", "offers": [{ "t": "gift", "name": "New Dawn" }], "at": s.t }]
		ok("it is taken", Spoils.take_pick(s, 0.0, 0.0))
		ok("with a full hand it is the next card you draw" if full else "it comes to the hand", (s.deck if full else s.hand)[-1].name == "New Dawn")


## A siege with a turret and five enemies, and this card played in it, or not played if it would do nothing.
func played(name: String, more := {}) -> Dictionary:
	var s := bench({ "hero": true })
	if not more.get("bare"):
		put(s, "Archer Loft")
		put(s, "Trebuchet")
	s.hand = [Fx.inst(s, name)]
	s.mana = 0.0
	if not more.get("empty"): walking(s, 50.0, 5, { "hp": 1000.0, "max": 1000.0 })
	if more.has("first"): more.first.call(s)
	went = CardPlay.play(s, 0)
	return s


func effects() -> void:
	var s := played("Hold the Line")
	var t: Dictionary = Lane.turrets(s)[0][0]
	var hp: float = t.hp
	Hurt.hurt_turret(s, t, 1e9)
	ok("Hold the Line: no damage, and no boss takes a turret", t.hp == hp and Bosses.prey(s).is_empty())
	s.t += 30.1
	Hurt.hurt_turret(s, t, 1.0)
	ok("  for 30s", t.hp < hp and Bosses.prey(s).size() == 2)

	s = played("Dead Stop")
	ok("Dead Stop: everyone is stunned for 8s", Lane.live(s).all(func(e): return Hurt.stacks(s, e, "stun") > 0.0 and near(e.st.stun[0].until - s.t, 8.0)))

	s = played("Turn the Tide")
	ok("Turn the Tide: everyone is 45 of 100 further away", Lane.live(s).all(func(e): return near(e.y, 95.0, 0.1)))

	s = played("The Deep Spring", { "first": func(x):
		for n in 4: Piles.to_hand(x, Fx.inst(x, "Trebuchet")) })
	ok("The Deep Spring: full mana, and the next cards cost 0", s.mana == s.manaMax and Piles.cost_of(s, s.hand[0]) == 0.0 and s.free == 3.0)

	var power := func(x: Dictionary) -> float: return Turrets.tower_dps(x, int(Lane.turrets(x)[0][1]))
	s = played("Finest Hour")
	var high: float = power.call(s)
	s.t += 20.1
	ok("Finest Hour: 3x damage for 20s", near(high, power.call(s) * 3.0))

	s = played("Master's Touch")
	ok("Master's Touch: the strongest turret has 5 more levels", Lane.turrets(s).map(func(p): return p[0].lvl).max() == 6.0
		and Lane.turrets(s).map(func(p): return p[0].lvl).min() == 1.0)

	s = played("New Dawn", { "first": func(x):
		x.fort.hp = 3.0
		x.hero.hp = 1.0
		for p in Lane.turrets(x): p[0].hp = 1.0 })
	ok("New Dawn: 8 lives, and all are well", s.fort.hp == 11.0 and s.hero.hp == s.hero.max and Lane.turrets(s).all(func(p): return p[0].hp == p[0].max))

	s = played("Day of Reckoning", { "first": func(x):
		var e: Dictionary = Lane.live(x)[0]
		e.boss = "Skerrow" })
	ok("Day of Reckoning: half their health, and less of a boss's", near(Lane.live(s)[0].hp, 850.0) and near(Lane.live(s)[1].hp, 500.0))


## Spent is spent: nothing brings it back, copies it or fuses it. And it isn't wasted on an empty road.
func gone() -> void:
	for n in Gifts.names():
		var s := played(n)
		var name := func(c): return c.name == n
		ok("%s is played, and gone for this siege" % n, went and s.ash.any(name) and not (s.hand + s.deck + s.discard).any(name))
		if n in ["New Dawn", "The Deep Spring"]: continue
		s = played(n, { "bare": true, "empty": true })
		ok("  and stays in the hand when it would do nothing", not went and s.hand.size() == 1 and Gifts.wasted(s, Fx.of(s, n)) != "")
	var s := bench()
	s.hand = [Fx.inst(s, "New Dawn")]
	Spells._cast_copies(s, { "copy": "any" })
	ok("no card copies it", not s.deck.any(func(c): return c.name == "New Dawn"))
	ok("no card fuses it", Fusion.part_list(s, {}).is_empty())


func autoplay() -> void:
	var s := bench()
	put(s, "Archer Loft")
	s.hand = [Fx.inst(s, "New Dawn")]
	Bot.think(s)
	ok("autoplay keeps it while all is well", s.hand.size() == 1)
	s.fort.hp = 2.0
	Bot.think(s)
	ok("and plays it when it helps", s.hand.is_empty() and s.fort.hp == 10.0)


## A siege and a castle saved when there were flasks.
func saves() -> void:
	var s := siege()
	s.hand = []
	s.sp.flasks = ["storm", "oil"]
	s.sp.heirs = ["coin", "cup"]
	s.sp.fused = ["coin", "cup"]
	s.sp.cfg.heirs = ["cup", "coin"]
	s.sp.picks = [{ "from": "dare", "label": "", "at": 0.0, "offers": [{ "t": "flask", "id": "wine" }, { "t": "heir", "id": "cup" }] },
		{ "from": "hoard", "label": "", "at": 0.0, "offers": [{ "t": "heir", "id": "cup" }] }]
	var now: Dictionary = SiegeSave.read(SiegeSave.write(s))
	ok("flasks are one-time cards in the hand", now.hand.map(func(c): return c.name) == ["Dead Stop", "New Dawn"] and not now.sp.has("flasks"))
	ok("the one on offer too", now.sp.picks.size() == 1 and now.sp.picks[0].offers == [{ "t": "gift", "name": "Finest Hour" }])
	ok("the relic for flasks is gone", now.sp.heirs == ["coin"] and now.sp.fused == ["coin"] and now.sp.cfg.heirs == ["coin"])
	var d := Dynasty.new_dynasty()
	d.omens.relics = ["cup", "coin"]
	d.omens.carry = ["cup"]
	d = Dynasty.load_dynasty(J.json(d))
	ok("whoever won it chooses another", d.omens.relics == ["coin"] and d.omens.carry == [] and Prizes.relic_offer(d).size() == 3)
