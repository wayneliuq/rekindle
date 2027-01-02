extends "res://tests/kit.gd"
## Checks the runes: the recipes, which card takes which, what each rune does in a siege, and what a player buys, merges and puts on.

const LOTS := 14  ## plays in a row that no card may reach with 10 mana

var top := {}  ## every card at rank 3


func go() -> void:
	quiet = true
	for c in Cards.CARDS: top[c.name] = 3.0
	match J.at(OS.get_cmdline_user_args(), 0):
		"endless": endless()
		_:
			book()
			fitting()
			costs()
			strength()
			buildings()
			discards()
			when_played()
			true_runes()
			more_true_runes()
			self_casting()
			more_buildings()
			elements()
			crafting()
			wearing()
			saved()
			by_itself()


## A siege with nothing in hand and 10 mana.
func bare() -> Dictionary:
	var s := bench({ "ranks": top })
	s.hand = []
	s.deck = []
	s.manaMax = 10.0
	s.mana = 10.0
	return s


func rune(s: Dictionary, name: String, id := "") -> Dictionary:
	var c := Fx.inst(s, Runes.key(name, id))
	s.hand.append(c)
	RuneActs.tick(s)
	return c


func play(s: Dictionary, c: Dictionary, pad := -1, aim: Variant = null, pick := {}) -> bool:
	return CardPlay.play(s, J.find_ix(s.hand, func(x): return is_same(x, c)), float(pad), aim, pick)


func junk(s: Dictionary, n: int) -> void:
	for i in n: s.deck.append(Fx.inst(s, "Spike Pit"))


func cost(s: Dictionary, name: String, id := "") -> float:
	return Piles.cost_of(s, Fx.inst(s, Runes.key(name, id)))


# ---------------- the book ----------------
func book() -> void:
	var seen := {}
	for r in Runes.all():
		ok("%s is one word" % r.name, not " " in r.name and r.name.length() <= 10)
		ok("%s says what it gives" % r.name, r.gives != "")
		if r.level == 1.0:
			ok("%s comes only from Shards" % r.name, not r.has("of"))
			continue
		var of: Array = r.of.duplicate()
		of.sort()
		ok("%s has a recipe of its own" % r.name, not seen.has(of))
		seen[of] = true
		ok("%s is made of runes one level lower" % r.name, of.all(func(x): return Runes.of(x).get("level") == r.level - 1.0))
		ok("%s takes %d runes" % [r.name, of.size()], of.size() == (4 if Runes.TURNS.has(r.name) else 3) if r.level == 2.0 else of.size() in [2, 3, 4])
	ok("every three runes of level 1 merge into one", Runebook.level(2.0).filter(func(r): return r.of.size() == 3).size() == 20)


func fitting() -> void:
	var names: Array = Cards.CARDS.map(func(c): return c.name).filter(Runes.takes)
	for r in Runes.all():
		var on := names.filter(func(n): return Runes.fits(n, r.name))
		ok("%s goes on %d cards" % [r.name, on.size()], on.size() >= 7)
	for n in names:
		var can: int = Runes.all().filter(func(r): return Runes.fits(n, r.name)).size()
		ok("%s takes %d runes" % [n, can], can >= 12)
	for n in ["Bellows", "Kindling", "Phoenix Rite"]: if Cards.CARD.has(n): for id in ["Reditus", "Gemini", "Sanguis"]:
		ok("%s can't take %s" % [n, id], not Runes.fits(n, id))
	ok("no rune on a one-time card", not Gifts.names().any(func(n): return Runes.fits(n, "Aqua")))


# ---------------- what a card costs ----------------
func costs() -> void:
	var s := bare()
	var was := cost(s, "Rockfall")
	ok("Rockfall costs %s" % was, was >= 2.0)
	for id in ["Terra", "Fulgur", "Radix"]: ok("%s: 1 less" % id, cost(s, "Rockfall", id) == was - 1.0)
	for id in ["Ignis", "Specula", "Ardor", "Ostium", "Nuntius"]: ok("%s: 1 more" % id, cost(s, "Rockfall", id) == was + 1.0)
	for id in ["Reditus", "Gemini"]: ok("%s: 2 more" % id, cost(s, "Rockfall", id) == was + 2.0)
	ok("Sanguis and Debitum: 0", cost(s, "Rockfall", "Sanguis") == 0.0 and cost(s, "Rockfall", "Debitum") == 0.0)
	var c := rune(s, "Rockfall", "Terra")
	c.disc = 9.0
	ok("never below 1 by the rune, 0 by a discount: %s" % Piles.cost_of(s, c), Piles.cost_of(s, c) <= 1.0)
	c = rune(s, "Rockfall", "Reditus")
	c.disc = 9.0
	var bare_ := rune(s, "Rockfall")
	bare_.disc = 9.0
	ok("the 2 more are paid after every discount", Piles.cost_of(s, c) == Piles.cost_of(s, bare_) + 2.0)
	s.stoke = 1.0
	ok("Carbo: with Stoke 2 more", cost(s, "Rockfall", "Carbo") == was + 2.0 and cost(s, "Rockfall") == was * 2.0)
	s.stoke = 0.0
	ok("Rogus: double, or 2 more", cost(s, "Rockfall", "Rogus") == maxf(was * 2.0, was + 2.0))
	s.lastEl = "Fire"
	ok("Silex after Fire: 1 less", cost(s, "Rockfall", "Silex") == was - 1.0)
	s.lastEl = "Water"
	ok("Silex after Water: 1 more", cost(s, "Rockfall", "Silex") == was + 1.0)
	c = rune(s, "Rockfall", "Scintilla")
	var old := rune(s, "Rockfall", "Rubus")
	ok("Scintilla fresh, Rubus not yet", Piles.cost_of(s, c) == was and Piles.cost_of(s, old) == was + 1.0)
	s.t += 21.0
	ok("Scintilla late, Rubus ready", Piles.cost_of(s, c) == was + 1.0 and Piles.cost_of(s, old) == was)
	c = rune(s, "Inferno", "Ardor")
	s.mana = 1.0
	ok("Inferno with a rune that costs 1 needs 2", not Piles.can_afford(s, c))
	s.mana = 6.0
	ok("and can be paid with 6", Piles.can_afford(s, c))
	standing(s, 50.0)
	ok("  it is cast", play(s, c))
	ok("  and counts 5: %s" % [s.hand.filter(func(x): return x.get("fade"))], s.hand.any(func(x): return x.get("counts") == 5.0))


# ---------------- how strong ----------------
## The damage one aimed spell does to the first of `n` enemies.
func hits(id: String, more := {}, n := 1, before := Callable()) -> float:
	var s := bare()
	var e: Array = standing(s, 50.0, n, more)
	var c := rune(s, "Rockfall", id)
	if before: before.call(s)
	if not play(s, c, -1, Lane.ep(s, e[0])): return -1.0
	run(s, 1.0 if id != "Fornax" else 11.0)
	return e[0].max - e[0].hp


func strength() -> void:
	var was := hits("")
	ok("Rockfall hits for %d" % was, was > 0.0)
	for w in [["Fulgur", 0.7], ["Nimbus", 0.75], ["Fornax", 1.5], ["Scintilla", 1.5], ["Rogus", 3.0], ["Finis", 3.0], ["Gemini", 1.0]]:
		var now := hits(w[0])
		ok("%s: %.2f× (%.0f, %.0f)" % [w[0], w[1], now, was], near(now, was * w[1], 0.03))
	# these two leave nothing on the road. Seven hits on one enemy alone, as the card says
	ok("Sagitta: 4× (%.0f)" % hits("Sagitta"), hits("Sagitta") == 280.0 * 7.0 * 4.0)
	ok("Diluvium: half, once on each enemy (%.0f)" % hits("Diluvium"), hits("Diluvium") == 140.0)
	var two := func(s): for i in 2: s.hand.append(Fx.inst(s, "Spike Pit"))
	ok("Vorax with 2 other cards: 2×", near(hits("Vorax", {}, 1, two), was * 2.0, 0.03))
	ok("Finis with other cards: half", near(hits("Finis", {}, 1, two), was * 0.5, 0.03))
	ok("Rubus after 20s: 1.5×", near(hits("Rubus", {}, 1, func(s): s.t += 21.0), was * 1.5, 0.03))
	var s := bare()
	var e: Array = standing(s, 50.0, 2)
	e[1].y = 90.0; e[1].stay = 90.0
	play(s, rune(s, "Rockfall", "Diluvium"), -1, Lane.ep(s, e[0]))
	run(s, 1.0)
	ok("Diluvium hits also who is far away", e[1].hp < e[1].max and e[0].hp < e[0].max)
	s = bare()
	e = standing(s, 50.0, 3)
	e[1].y = 90.0; e[1].stay = 90.0; e[1].hp += 9.0; e[1].max = e[1].hp
	play(s, rune(s, "Rockfall", "Sagitta"), -1, Lane.ep(s, e[0]))
	run(s, 1.0)
	ok("Sagitta hits only the toughest", e[1].hp < e[1].max and e[0].hp == e[0].max and e[2].hp == e[2].max)
	s = bare()
	e = standing(s, 50.0)
	play(s, rune(s, "Rockfall", "Fornax"), -1, Lane.ep(s, e[0]))
	run(s, 9.0)
	ok("Fornax: nothing for 10s", e[0].hp == e[0].max)
	s = SiegeSave.read(SiegeSave.write(s))
	run(s, 2.0)
	ok("  then the hit, also after a save", s.enemies[0].hp < s.enemies[0].max)


func buildings() -> void:
	var dps := func(id: String) -> Dictionary:
		var s := bare()
		var c := rune(s, "Archer Loft", id)
		var pad := free_site(s, "Archer Loft")
		if not ok("%s is built" % id, play(s, c, pad)): return { "shotDmg": 0.0, "rate": 0.0 }
		return Turrets.tower_calc(s, pad)
	var was: Dictionary = dps.call("")
	for w in [["Celer", 0.6, 2.0], ["Incus", 4.0, 1.0 / 3.0], ["Fulgur", 0.7, 1.0], ["Oculus", 0.5, 1.0]]:
		var now: Dictionary = dps.call(w[0])
		ok("%s: %.2f× damage, %.2f× speed" % w, near(now.shotDmg, was.shotDmg * w[1]) and near(now.rate, was.rate * w[2]))
	var s := bare()
	var pad := free_site(s, "Archer Loft")
	play(s, rune(s, "Archer Loft", "Oculus"), pad)
	ok("Oculus reaches the whole map", s.slots[pad].card.rune == "Oculus" and Reach.reach_t(s, s.slots[pad]) >= 150.0)
	play(s, rune(s, "Archer Loft"), pad)
	ok("a plain copy adds a level and leaves the rune", s.slots[pad].lvl == 2.0 and s.slots[pad].card.rune == "Oculus")
	play(s, rune(s, "Archer Loft", "Celer"), pad)
	ok("another rune takes its place", s.slots[pad].card.rune == "Celer" and Reach.reach_t(s, s.slots[pad]) < 150.0)
	s.hand = []
	s.mana = 10.0
	var mine := rune(s, "Archer Loft", "Scintilla")
	var lvl: float = s.slots[pad].lvl
	play(s, mine, pad)
	ok("Scintilla on a turret: 2 levels", s.slots[pad].lvl == lvl + 2.0)
	# Viator
	s = bare()
	var pads := empty_pads(s).filter(func(i): return Lane.fits(s, "Archer Loft", i))
	play(s, rune(s, "Archer Loft", "Viator"), pads[0])
	give(s, "Powder Pouch", pads[0])
	s.hand = []
	s.mana = 10.0
	ok("a turret with Viator stands", play(s, rune(s, "Archer Loft", "Viator"), pads[1]))
	ok("the next one moves it, with its level and equips", s.slots[pads[0]] == null and s.slots[pads[1]].lvl == 2.0 and s.slots[pads[1]].equips.size() == 1)
	# Communis
	s = bare()
	for i in 3: give(s, "Archer Loft", pads[i])
	var plain: float = Turrets.tower_calc(s, pads[2]).shotDmg
	s.hand = []
	s.mana = 10.0
	play(s, rune(s, "Powder Pouch", "Communis"), pads[0])
	ok("Communis: the equip also works on the next turrets", Reach.equips_of(s, pads[1]).size() == 1 and Reach.equips_of(s, pads[2]).size() == 1
		and Turrets.tower_calc(s, pads[2]).shotDmg >= plain)


# ---------------- discarded and played ----------------
func drop(s: Dictionary, c: Dictionary) -> float:
	s.mana = 0.0
	CardPlay.salvage(s, J.find_ix(s.hand, func(x): return is_same(x, c)))
	return s.mana


func discards() -> void:
	var s := bare()
	var was := drop(s, rune(s, "Archer Loft"))
	ok("Aqua: 1 more", drop(s, rune(s, "Archer Loft", "Aqua")) == was + 1.0)
	ok("Unda: 2 more", drop(s, rune(s, "Archer Loft", "Unda")) == was + 2.0)
	ok("  once every 10s", drop(s, rune(s, "Archer Loft", "Unda")) == was)
	s.t += 10.0
	ok("  and then again", drop(s, rune(s, "Archer Loft", "Unda")) == was + 2.0)
	drop(s, rune(s, "Archer Loft", "Vapor"))
	ok("Vapor: Stoke", s.stoke > 0.0)
	junk(s, 3)
	s.hand = []
	drop(s, rune(s, "Archer Loft", "Procella"))
	drop(s, rune(s, "Archer Loft", "Procella"))
	ok("Procella: 1 card, once", s.hand.size() == 1)
	var pad := put(s, "Archer Loft")
	s.slots[pad].hp = s.slots[pad].max * 0.2
	drop(s, rune(s, "Archer Loft", "Palus"))
	ok("Palus: half of the health", near(s.slots[pad].hp, s.slots[pad].max * 0.7))
	var e: Array = standing(s, 50.0, 4)
	drop(s, rune(s, "Archer Loft", "Fumus"))
	ok("Fumus: Burn 2 on 3 enemies", e.filter(func(x): return Hurt.stacks(s, x, "burn") == 2.0).size() == 3)


func when_played() -> void:
	var s := bare()
	junk(s, 9)
	var e: Array = standing(s, 50.0)
	var at := Lane.ep(s, e[0])
	play(s, rune(s, "Rockfall", "Ignis"), -1, at)
	ok("Ignis: Stoke for the next card", s.stoke > 0.0)
	for id in ["Radix", "Nimbus"]:
		s.hand = []; s.mana = 10.0; s.stoke = 0.0
		play(s, rune(s, "Rockfall", id), -1, at)
		ok("%s: a card is drawn" % id, s.hand.size() == 1)
	s.hand = []; s.mana = 10.0
	s.deck[-3].name = "Inferno"
	var want: float = s.deck[-3].uid
	play(s, rune(s, "Rockfall", "Specula"), -1, at, { "dig": want })
	ok("Specula: the chosen card of the top 3", s.hand.any(func(c): return c.uid == want))
	s.hand = []; s.mana = 10.0
	var c := rune(s, "Rockfall", "Terra")
	play(s, c, -1, at)
	ok("Terra: gone for this siege", s.ash.any(func(x): return x.uid == c.uid) and not s.discard.any(func(x): return x.uid == c.uid))
	s.hand = []; s.mana = 10.0
	c = rune(s, "Archer Loft", "Terra")
	if Runes.fits("Archer Loft", "Terra"): ok("  a turret too, and it stands", play(s, c, free_site(s, "Archer Loft"))
		and s.ash.any(func(x): return x.uid == c.uid))
	var pad := put(s, "Archer Loft")
	var rate: float = Turrets.tower_calc(s, pad).rate
	s.hand = []; s.mana = 10.0
	play(s, rune(s, "Rockfall", "Ardor"), -1, at)
	ok("Ardor: 30% faster", near(Turrets.tower_calc(s, pad).rate, rate * 1.3))
	s.t += 5.1
	ok("  for 5s", near(Turrets.tower_calc(s, pad).rate, rate))
	s.lately = []
	s.stoke = 0.0
	for i in 3:
		s.hand = []; s.mana = 10.0
		ok("  no Stoke before the third card", s.stoke == 0.0)
		play(s, rune(s, "Rockfall", "Tympanum" if i == 2 else ""), -1, at)
	ok("Tympanum: Stoke as the third card", s.stoke > 0.0)
	c = rune(s, "Rockfall", "Humus")
	ok("Humus: Grows in the hand", Piles.ripens(s, c))


func true_runes() -> void:
	var s := bare()
	var e: Array = standing(s, 50.0)
	var at := Lane.ep(s, e[0])
	var c := rune(s, "Rockfall", "Reditus")
	play(s, c, -1, at)
	ok("Reditus: back in the hand", s.hand.size() == 1 and s.hand[0].uid == c.uid and s.hand[0].rune == "Reditus")
	s.hand = []; s.mana = 10.0
	c = rune(s, "Archer Loft", "Reditus")
	play(s, c, free_site(s, "Archer Loft"))
	ok("  a turret too", s.hand.size() == 1 and s.hand[0].uid == c.uid)
	for name in ["Rockfall", "Archer Loft"]:
		s.hand = []; s.mana = 10.0
		if name == "Rockfall": play(s, rune(s, name, "Gemini"), -1, at)
		else: play(s, rune(s, name, "Gemini"), free_site(s, name))
		ok("Gemini: an Echo of %s without the rune" % name, s.hand.size() == 1 and s.hand[0].get("fade") and not s.hand[0].has("rune")
			and Piles.cost_of(s, s.hand[0]) == 0.0)
	s.hand = []; s.mana = 0.0
	var hp: float = s.fort.hp
	ok("Sanguis: without ◆", play(s, rune(s, "Rockfall", "Sanguis"), -1, at))
	ok("  for 1 life", s.fort.hp == hp - 1.0)
	s.fort.hp = 1.0
	ok("  not for the last one", not play(s, rune(s, "Rockfall", "Sanguis"), -1, at))
	s.fort.hp = 9.0; s.hand = []
	ok("Debitum: without ◆", play(s, rune(s, "Rockfall", "Debitum"), -1, at))
	Mana.gain_mana(s, 3.0)
	ok("  then none come in", s.mana == 0.0 and not play(s, rune(s, "Rockfall", "Debitum"), -1, at))
	s.t += 6.0 * cost(s, "Rockfall") + 0.1
	Mana.gain_mana(s, 3.0)
	ok("  until the time is over", s.mana == 3.0)
	s.hand = []; s.mana = 10.0
	junk(s, 3)
	s.deck.append(Fx.inst(s, "Rockfall@Nuntius"))
	Piles.draw(s)
	ok("Nuntius: 1 more card when drawn", s.hand.size() == 2)
	s.hand = []
	c = rune(s, "Rockfall", "Vorax")
	junk(s, 1)
	for i in 3: s.hand.append(Fx.inst(s, "Spike Pit"))
	s.mana = 3.0
	var dear := cost(s, "Rockfall")
	play(s, c, -1, at)
	ok("Vorax: the hand is discarded for no ◆", s.hand.is_empty() and s.mana == 3.0 - dear)


## The second half of the level 3 runes: those that change a card in the hand or a spell.
func more_true_runes() -> void:
	var s := bare()
	var e: Array = standing(s, 50.0)
	var at := Lane.ep(s, e[0])
	var c := rune(s, "Rockfall", "Cumulus")
	s.mana = Piles.cost_of(s, c) + 5.0
	ok("Cumulus: +80%% for every 2 ◆ too many, %s" % [CardPlay.raises(s, c)], absf(CardPlay.raises(s, c).x - 2.6) < 0.01)
	play(s, c, -1, at)
	ok("  and all of it is spent", s.mana == 0.0)
	s.mana = 10.0
	c = rune(s, "Archer Loft", "Cumulus")
	var n := floorf((10.0 - Piles.cost_of(s, c)) / 2.0)
	var pad := free_site(s, "Archer Loft")
	play(s, c, pad)
	ok("  a building gets %d levels" % n, s.slots[pad].lvl == 1.0 + n)
	c = rune(s, "Rockfall", "Cicatrix")
	var was := Runes.always(c)
	for k in 3:
		s.mana = 10.0
		play(s, s.hand[-1], -1, at)
		s.hand = [s.discard.pop_back()]
	ok("Cicatrix: from 0.5 to 1.1 after three plays", was == 0.5 and absf(Runes.always(s.hand[0]) - 1.1) < 0.01)
	s.hand = []
	c = rune(s, "Rockfall", "Devotus")
	s.mana = 0.0
	s.affEl = "Water"
	s.aff = Runes.faith(s, c) - 1.0
	ok("Devotus: not without the Affinity", not play(s, c, -1, at) and "Affinity" in Runes.held_up(s, c)[0])
	s.aff += 11.0
	ok("  with it, for no ◆", play(s, c, -1, at) and s.aff <= 11.0)
	s.mana = 10.0
	s.deck = [Fx.inst(s, "Spike Pit@Gemini"), Fx.inst(s, "Spike Pit"), Fx.inst(s, "Spike Pit@Aqua")]
	play(s, rune(s, "Rockfall", "Familia"), -1, at)
	ok("Familia: the next card with a level 3 rune", s.hand.size() == 1 and s.hand[0].rune == "Gemini" and s.deck.size() == 2)
	s.hand = []
	s.mana = 9.0
	c = rune(s, "Archer Loft", "Plenus")
	ok("Plenus: not with 9 of 10 ◆", not play(s, c, free_site(s, "Archer Loft")))
	s.mana = 10.0
	pad = free_site(s, "Archer Loft")
	ok("  but with all of them, at level 3", play(s, c, pad) and s.slots[pad].lvl == 3.0)
	s.hand = []
	s.deck = [Fx.inst(s, "Rockfall@Profundus")]
	s.discard = [Fx.inst(s, "Rockfall@Profundus")]
	Waves.gives(s)
	Waves.gives(s)
	s.shuffleWave = -1.0
	var up = [Piles.draw(s), Piles.draw(s)]
	ok("Profundus: grows in the deck and the discard pile", up.all(func(x): return x != null and x.rip == 2.0))


## Those that cast by themselves.
func self_casting() -> void:
	var s := bare()
	var e: Array = standing(s, 50.0)
	var c := rune(s, "Rockfall", "Horologium")
	ok("Horologium: not by the player", not play(s, c, -1, Lane.ep(s, e[0])))
	var hp: float = e[0].hp
	s.t += 39.0
	RuneActs.tick(s)
	ok("  not before its time", e[0].hp == hp)
	s.t += 1.1
	RuneActs.tick(s)
	ok("  then it hits for free and stays", e[0].hp < hp and s.hand.size() == 1 and s.mana == 10.0 and s.hand[0].inAt == s.t)
	s.hand = []
	rune(s, "Rockfall", "Custos")
	hp = e[0].hp
	Lasting.triggers(s)
	ok("Custos: waits while the gate is safe", e[0].hp == hp)
	e[0].y = Num.N.gateNear - 1.0
	Lasting.triggers(s)
	ok("  and hits who is about to get through", e[0].hp < hp and s.hand.size() == 1)
	hp = e[0].hp
	Lasting.triggers(s)
	ok("  once every 20s", e[0].hp == hp)
	s.hand = []
	c = rune(s, "Rockfall", "Furor")
	CardPlay.salvage(s, 0.0)
	ok("Furor: hits when it is discarded", e[0].hp < hp and s.discard.size() == 1)
	s = bare()
	e = standing(s, 50.0)
	c = rune(s, "Rockfall", "Tremor")
	play(s, c, -1, Lane.ep(s, e[0]))
	ok("Tremor: three more times", s.later.size() == 3)
	s.rains = []
	for k in 3:
		hp = e[0].hp
		s.t += 10.01
		Lasting.echoes(s)
		ok("  after %d0s" % (k + 1), e[0].hp < hp and s.later.size() == 2 - k)
	s = bare()
	pad_of_one(s)


func pad_of_one(s: Dictionary) -> void:
	var e: Array = standing(s, 50.0)
	var pad: int = empty_pads(s)[0]
	var c := rune(s, "Rockfall", "Telum")
	ok("Telum: goes on a turret only", not play(s, c, pad))
	give(s, "Archer Loft", pad)
	s.discard = []
	c = rune(s, "Rockfall", "Telum")
	ok("  like an equip", play(s, c, pad) and s.slots[pad].equips.size() == 1 and s.discard.size() == 1)
	e[0].y = 50.0
	s.slots[pad].card.rune = "Oculus"
	var hp: float = e[0].hp
	RuneActs.tick(s)
	ok("  its turret casts it", e[0].hp < hp)
	hp = e[0].hp
	RuneActs.tick(s)
	s.t += 15.1
	ok("  not twice in 15s", e[0].hp == hp)
	RuneActs.tick(s)
	ok("  and then again", e[0].hp < hp)


## Those that change a building.
func more_buildings() -> void:
	var s := bare()
	while empty_pads(s).size() < 4: Pads.add(s, Pads.open(s)[0], "plain")
	var pad := free_site(s, "Archer Loft")
	var room := empty_pads(s).size()
	play(s, rune(s, "Archer Loft", "Triplex"), pad)
	ok("Triplex: one turret, and two Echoes in the hand", empty_pads(s).size() == room - 1 and s.hand.size() == 2
		and s.hand.all(func(c): return c.get("fade") and Piles.cost_of(s, c) == 0.0))
	for i in 2: play(s, s.hand[-1], free_site(s, "Archer Loft"))
	ok("  that make no more, three turrets at half strength", s.hand.is_empty() and empty_pads(s).size() == room - 3
		and s.slots.all(func(t): return t == null or Runes.stands(s, t.card) == 0.5))
	ok("  that leave one card behind", s.discard.size() == 1 and s.slots.filter(func(t): return t != null and t.card.get("vanish")).size() == 3)
	s = siege({ "ranks": top })
	s.hand = []
	s.mana = 10.0
	var n: int = s.slots.size()
	var site: float = Pads.brought(s, Fx.inst(s, "Archer Loft@Praedium"))[0]
	rune(s, "Archer Loft", "Praedium")
	ok("Praedium: on a place without a pad", CardPlay.play(s, 0.0, -1.0, null, { "site": site })
		and s.slots.size() == n + 1 and s.slots[n] != null)
	rune(s, "Archer Loft")
	ok("  no other card can", not CardPlay.play(s, 0.0, -1.0, null, { "site": Pads.open(s)[0] }))
	s = bare()
	var at := empty_pads(s)
	for k in 2:
		s.mana = 10.0
		play(s, rune(s, "Archer Loft", "Chorus"), at[k])
	ok("Chorus: 0.5 and 0.4 for the other", absf(Runes.stands(s, s.slots[at[0]].card) - 0.9) < 0.01)
	s.mana = 10.0
	pad = at[2]
	play(s, rune(s, "Archer Loft", "Pulsus"), pad)
	s.slots[pad].cd = 2.0
	s.hand = []
	s.mana = 10.0
	play(s, rune(s, "Archer Loft"), at[0])
	ok("Pulsus: attacks with every card", s.slots[pad].cd == 0.0 and Runes.rate(s.slots[pad].card) == 0.5)
	var w := Fx.inst(s, Cards.CARDS.filter(func(x): return Runes.fits(x.name, "Vinculum"))[0].name + "@Vinculum")
	s.hand = [w]
	s.mana = 10.0
	play(s, w, pad)
	Board.stronger(s, s.slots[pad], 3.0)
	ok("Vinculum: 20% for each level", absf(Runes.bond(s.slots[pad].equips[0], s.slots[pad].lvl) * 0.5 - 1.1) < 0.01)
	traps_and_monuments()


func traps_and_monuments() -> void:
	var s := bare()
	while free_site(s, "Spike Pit") < 0: Pads.add(s, Pads.open(s)[0], "plain")
	var pad := free_site(s, "Spike Pit")
	play(s, rune(s, "Spike Pit", "Signum"), pad)
	var e: Array = standing(s, Lane.stop_of(s, pad))
	var hp: float = e[0].hp
	s.back[pad].armed = true
	Traps.spring(s, s.back[pad], pad)
	ok("Signum: never by itself", e[0].hp == hp and RuneActs.waits(s, pad))
	ok("  a tap bursts it", RuneActs.pull(s, pad) and e[0].hp < hp and not RuneActs.waits(s, pad))
	for k in 157: Traps.run(s, 0.1)
	ok("  not again before 16s", not RuneActs.waits(s, pad))
	for k in 5: Traps.run(s, 0.1)
	ok("  then it is ready", RuneActs.waits(s, pad))
	s = bare()
	s.mana = 10.0
	while free_site(s, "Royal Banner") < 0: Pads.add(s, Pads.open(s)[0], "plain")
	pad = free_site(s, "Royal Banner")
	play(s, rune(s, "Royal Banner", "Solus"), pad)
	ok("Solus: twice the bonus", Runes.stands(s, s.back[pad].card) == 2.0)
	while free_site(s, "Cistern") < 0: Pads.add(s, Pads.open(s)[0], "plain")
	give(s, "Cistern", free_site(s, "Cistern"))
	ok("  until another Monument stands", Runes.stands(s, s.back[pad].card) == 1.0)

func elements() -> void:
	var s := bare()
	var c := rune(s, "Archer Loft", "Mare")
	play(s, c, free_site(s, "Archer Loft"))
	ok("Mare: gives Water Affinity", s.affEl == "Water" and Runes.element(s, c) == "Water")
	s.aff = 1.0
	c = rune(s, "Rockfall", "Ostium")
	ok("Ostium: counts as the element you hold", Runes.element(s, c) == "Water")
	var e: Array = standing(s, 50.0)
	s.mana = 10.0
	play(s, c, -1, Lane.ep(s, e[0]))
	ok("  and adds 2 Affinity", s.affEl == "Water" and s.aff >= 3.0)
	ok("a card can't be turned into what it is", not Runes.fits("Rockfall", "Mare") and Runes.fits("Rockfall", "Flamma"))


# ---------------- what a player owns ----------------
func crafting() -> void:
	var m := Meta.new_meta()
	ok("nothing without Shards", Runebook.buy(m) == "" and not Runebook.is_open(m))
	m.shards = Runebook.PRICE * 400.0
	for i in 400: Runebook.buy(m)
	ok("each costs its price", m.shards == 0.0)
	for r in Runebook.level(1.0): ok("%s came %d times in 400" % [r.name, Runebook.loose(m, r.name)], absf(Runebook.loose(m, r.name) - 100.0) < 40.0)
	m.runes = { "Aqua": 3.0 }
	ok("three merge into one", Runebook.merge(m, "Unda") and m.runes == { "Unda": 1.0 })
	ok("and not into another", not Runebook.merge(m, "Rogus") and Runebook.bill(m, "Rogus").lacks == { "Ignis": 3.0 })
	m.runes = { "Unda": 1.0, "Aqua": 4.0, "Fulgur": 4.0 }
	ok("a rune of level 3 merges what it lacks first", Runebook.merge(m, "Reditus"))
	ok("  from level 1: %s" % [m.runes], m.runes == { "Aqua": 1.0, "Fulgur": 1.0, "Reditus": 1.0 })
	m.runes = { "Aqua": 2.0, "Terra": 1.0 }
	ok("any three of level 1 give one of your choice", Runebook.trade(m, "Ignis") and m.runes == { "Ignis": 1.0 })
	ok("two don't", not Runebook.trade(m, "Aqua"))


func wearing() -> void:
	var d := Dynasty.new_dynasty()
	var m: Dictionary = d.meta
	var name: String = Cards.STARTER_DECK[0]
	m.owned[name] = 3.0
	m.runes = { "Ignis": 1.0, "Aqua": 2.0 }
	var had: int = m.deck.count(name)
	ok("not before rank 3", Runebook.put(d, name, "Ignis") == "")
	m.ranks[name] = 3.0
	ok("on one copy", Runebook.put(d, name, "Ignis") == name + "@Ignis" and Runebook.copies(m, name) == 2.0 and Runebook.copies(m, name + "@Ignis") == 1.0)
	ok("the open deck has it now", m.deck.count(name + "@Ignis") == 1 and m.deck.count(name) == had - 1 and m.deck.size() == 40)
	ok("it is a deck to play with", Meta.deck_problems(m, m.deck) == null)
	ok("another rune takes its place, and the first is loose again", Runebook.put(d, name + "@Ignis", "Aqua") == name + "@Aqua"
		and m.runes == { "Ignis": 1.0, "Aqua": 1.0 })
	ok("  in the deck too", m.deck.count(name + "@Aqua") == 1 and Meta.deck_problems(m, m.deck) == null)
	var s := siege({ "deck": m.deck })
	ok("the siege has that card", (s.deck + s.hand).filter(func(c): return Runes.has(c, "Aqua")).size() == 1)
	var code := Decks.code(Decks.open(d))
	ok("a deck code keeps the rune", Decks.read(d, code).cards.count(name + "@Aqua") == 1)
	var again := Dynasty.load_dynasty(J.json(d))
	ok("a save keeps all of it", again.meta.runed == m.runed and again.meta.runes == m.runes and again.meta.deck == m.deck)
	m.ranks.erase(name)
	again = Dynasty.load_dynasty(J.json(d))
	ok("a rune that its card can't carry is loose again", again.meta.runed.is_empty() and again.meta.runes.Aqua == 2.0)
	m.ranks[name] = 3.0
	ok("taken off", Runebook.put(d, name + "@Aqua", "") == name and m.runed.is_empty() and m.runes.Aqua == 2.0 and m.deck.count(name) == had)


## Auto play pays the price of a rune when it is small.
func by_itself() -> void:
	var s := bare()
	s.hand = []
	var debt := rune(s, "Archer Loft", "Debitum")
	ok("Auto play takes no debt at the start", Bot._rune_waits(s, debt))
	for p in empty_pads(s).slice(0, 2): give(s, "Archer Loft", p)
	s.mana = 1.0
	ok("  but does once two turrets stand and the mana is spent", not Bot._rune_waits(s, debt))
	var all := rune(s, "Archer Loft", "Vorax")
	rune(s, "Firebolt")
	s.mana = 10.0
	ok("it keeps a hand it can still play", Bot._rune_waits(s, all))
	var life := rune(s, "Archer Loft", "Sanguis")
	s.fort.hp = 20.0
	ok("it gives lives while there are plenty", not Bot._rune_waits(s, life))
	s.fort.hp = 5.0
	ok("  and keeps the last ones", Bot._rune_waits(s, life))


func saved() -> void:
	var s := bare()
	rune(s, "Rockfall", "Rubus")
	play(s, rune(s, "Archer Loft", "Celer"), free_site(s, "Archer Loft"))
	var two: Dictionary = SiegeSave.read(SiegeSave.write(s))
	ok("a saved siege keeps runes", two.hand[0].rune == "Rubus" and two.hand[0].inAt == s.hand[0].inAt
		and two.slots.any(func(t): return t != null and t.card.rune == "Celer"))


## Every card with every rune it can take: it can be played, and never again and again without end.
func endless() -> void:
	var at := int(J.nn(J.at(OS.get_cmdline_user_args(), 1), "0"))
	var names: Array = Cards.CARDS.map(func(c): return c.name).filter(Runes.takes)
	for i in range(at, names.size(), 4): for r in Runes.all(): if Runes.fits(names[i], r.name): _again(names[i], r.name)


func _again(name: String, id: String) -> void:
	var s := bare()
	var e: Array = standing(s, 50.0, 3)
	s.aff = 5.0
	s.affEl = "Water"
	for p in empty_pads(s).slice(0, 2): give(s, "Archer Loft", p)
	s.hand = []
	s.discard = []
	s.mana = 10.0
	junk(s, 6)
	rune(s, name, id)
	var n := 0
	while n < LOTS:
		var i := J.find_ix(s.hand, func(c): return c.name == name)
		if i < 0.0: break
		var kind := Fx.target_kind(name, { "rune": id })
		var done := false
		if kind == "none": done = CardPlay.play(s, i, -1.0, Lane.ep(s, e[0]))
		else: for p in s.slots.size(): if CardPlay.play(s, i, float(p)):
			done = true
			break
		if not done: break
		n += 1
	ok("%s with %s is played %d times in a row" % [name, id, n], n < LOTS)
	# the siege goes on: what casts, lands or attacks by itself does so once
	s.t += 41.0
	for h in s.hand.duplicate(): CardPlay.salvage(s, s.hand.find(h))
	rune(s, name, id)
	s.hand[0].inAt = s.t - 41.0
	for p in s.back.size(): if RuneActs.waits(s, p): RuneActs.pull(s, p)
	for k in 3: Siege.step(s)
	RuneActs.guards(s)
