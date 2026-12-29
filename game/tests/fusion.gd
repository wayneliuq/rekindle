extends "res://tests/kit.gd"
## Fusion by mana: what two cards count, which card their total makes, what each Fuse card changes, and that every result works.

const LISTS := { "Water": ["Still Water", "Riverheart", "Cross Current", "Confluence", "The Undertide", "High Tide Shrine", "The Drowned King"],
	"Fire": ["First Spark", "Coalheart", "Flashover", "Twinfire Tower", "The Crucible", "The Undying Forge", "The Second Sun"],
	"Earth": ["First Green", "Heartwood", "Briar Burst", "Twin Oak", "The Deep Thicket", "The Elder Grove", "The World Root"] }
const BAND := [0, 1, 2, 2, 3, 3, 3, 4, 4, 5, 6]  ## which of them each total makes


func go() -> void:
	quiet = true
	lists()
	counts()
	elements()
	fuse_cards()
	spending()
	levels()
	saves()
	older()
	firsts()
	equips()
	monuments()
	showpieces()
	saving()
	deeds()


func lists() -> void:
	for el in LISTS:
		ok("the seven of %s: %s" % [el, Fusion.results(el)], Fusion.results(el) == LISTS[el])
		for n in 15: ok("%s, %d makes %s" % [el, n, Fusion.result(el, n)], Fusion.result(el, float(n)) == LISTS[el][BAND[mini(n, 10)]])
		for name in LISTS[el]:
			ok("%s can't be drawn, bought or put in a deck" % name, not Cards.cards_in(9.0).any(func(c): return c.name == name) and Cards.CARD[name].token)
			ok("%s: no fusion of what fusion made" % name, not Fusion._can(siege(), Fx.inst(siege(), name)))


## A battle with these cards in hand, the Fuse card first.
func _with(by: String, cards: Array, more := {}) -> Dictionary:
	var s := bench(more)
	s.deck = range(4).map(func(_k): return Fx.inst(s, "Oak Seed"))
	s.firstSpellW = s.wave  # the first spell of a wave draws a card
	s.hand = ([by] + cards).map(func(n): return Fx.inst(s, n))
	return s


func _can(s: Dictionary) -> Array:
	var all := Fusion.part_list(s, s.hand[0])
	return Fusion.options(s, s.hand[0], Fx.of(s, s.hand[0].name).fuse, all[0], all[1]).map(func(o): return [o.total, o.spend])


func _fuse(s: Dictionary, pick := {}) -> bool:
	return CardPlay.play(s, 0, -1.0, null, { "parts": [{ "hand": 1 }, { "hand": 2 }] }.merged(pick))


func counts() -> void:
	var s := _with("Fusion", ["Undertow", "Kindling"])
	var cost: float = Cards.CARD["Undertow"].cost
	var n := func() -> float: return Fusion.part_list(s, s.hand[0])[0].cost
	ok("a card counts its cost", n.call() == cost)
	s.hand[1].disc = 9.0
	ok("a discount counts, down to 1 (%s)" % n.call(), n.call() == 1.0)
	s.hand[1].disc = 0.0
	s.sp.freeNext = true
	s.stoke = 2.0
	ok("what waits for the next card doesn't", n.call() == cost)
	for name in Cards.CARD: if Fx.costs_x(name):
		s.hand[1] = Fx.inst(s, name)
		ok("%s counts 0" % name, n.call() == 0.0)
	s = bench()
	var i := put(s, "Leviathan Ballista")
	s.hand = [Fx.inst(s, "Fusion")]
	s.slots[i].card.disc = 2.0
	s.slots[i].card.pdisc = -3.0
	ok("on the map a card counts its own cost, as high as it has climbed",
		Fusion.part_list(s, s.hand[0])[0].cost == Cards.CARD["Leviathan Ballista"].cost + 3.0)


func elements() -> void:
	var made := func(by: String, two: Array, deck := []) -> String:
		var s := _with(by, two)
		s.deck = deck.map(func(x): return Fx.inst(s, x))
		s.aff = 0.0
		return s.hand[-1].name if _fuse(s) else ""
	ok("Fusion takes two of one element", made.call("Fusion", ["Spray Tower", "Undertow"]) in LISTS.Water
		and made.call("Fusion", ["Brazier Tower", "Firebolt"]) in LISTS.Fire)
	ok("  and not two elements", made.call("Fusion", ["Spray Tower", "Firebolt"]) == "" and made.call("Fusion", ["Spray Tower", "Archer Loft"]) == "")
	for el in LISTS:
		var own: String = J.find(Cards.cards_in(4.0), func(c): return c.element == el).name
		ok("two Neutral cards in a deck of %s" % el, made.call("Fusion", ["Archer Loft", "Archer Loft"], [own, own, own]) in LISTS[el])
	ok("Welding Rig: the first card sets the element", made.call("Welding Rig", ["Spray Tower", "Firebolt"]) in LISTS.Water
		and made.call("Welding Rig", ["Firebolt", "Spray Tower"]) in LISTS.Fire)
	ok("  a Neutral one leaves that to the other", made.call("Welding Rig", ["Archer Loft", "Firebolt"]) in LISTS.Fire
		and made.call("Welding Rig", ["Firebolt", "Archer Loft"]) in LISTS.Fire)
	ok("a Water Fuse card takes Water only", made.call("Water Fusion", ["Spray Tower", "Undertow"]) in LISTS.Water
		and made.call("Water Fusion", ["Firebolt", "Firebolt"]) == "")


func _ranks(rank: float) -> Dictionary:
	var out := {}
	for n in Cards.CARD: out[n] = rank
	return out


func fuse_cards() -> void:
	for rank in [1.0, 2.0, 3.0]:
		var ranks := { "ranks": _ranks(rank) }
		var draws: float = rank - 1.0
		var s := _with("Fusion", ["Undertow", "Spray Tower"], ranks)
		var base: float = Fusion.part_list(s, s.hand[0])[0].cost + Fusion.part_list(s, s.hand[0])[1].cost
		ok("Fusion counts as it is", _can(s) == [[base, 0.0]])
		_fuse(s)
		ok("  and draws %d" % draws, s.hand.size() == 1 + int(draws))
		s = _with("Water Fusion", ["Undertow", "Spray Tower"], ranks)
		var lowest: float = base - minf(rank, 2.0)
		var got := _can(s)
		var makes := func(n: float) -> String: return Fusion.result("Water", n)
		ok("Water Fusion can count lower, rank %d: %s" % [rank, got], got[0] == [base, 0.0] and got.all(func(o): return o[0] >= lowest)
			and got.any(func(o): return makes.call(o[0]) == makes.call(lowest)))
		s = _with("Smelt", ["Firebolt", "Firebolt"], ranks)
		s.hand[1].pdisc = -3.0
		s.hand[2].pdisc = -4.0
		base = Fusion.part_list(s, s.hand[0])[0].cost + Fusion.part_list(s, s.hand[0])[1].cost
		got = _can(s)
		ok("Smelt can count higher, rank %d: %s" % [rank, got], got[0][0] == base and got[-1][0] == base + minf(rank, 2.0))
		s = _with("Graftwork", ["Thornburst", "Thornburst"], ranks)
		s.hand[1].pdisc = -3.0
		s.hand[2].pdisc = -4.0
		base = Fusion.part_list(s, s.hand[0])[0].cost + Fusion.part_list(s, s.hand[0])[1].cost
		for grown in [0.0, 1.0, 2.0, 9.0]:
			s.hand[0].rip = grown
			var top: float = base + minf(3.0, rank - 1.0 + grown)
			ok("Graftwork after %d waves, rank %d: %s" % [grown, rank, _can(s)], _can(s)[-1][0] == top
				or Fusion.result("Earth", top) == Fusion.result("Earth", base) and top <= 10.0)
		s = _with("Cold Weld", ["Undertow", "Spray Tower"], ranks)
		s.affEl = "Water"
		var needs := 5.0 if rank == 1.0 else 3.0
		s.aff = needs - 1.0
		ok("Cold Weld without the Affinity", _can(s).size() == 1)
		s.aff = needs
		got = _can(s)
		ok("Cold Weld with it: %s" % [got], got.size() > 1 and got.slice(1).all(func(o): return o[1] == needs))
		var into: String = Fusion.result("Water", got[1][0])
		ok("  pays only when that is chosen", _fuse(s, { "into": into }) and s.aff <= 1.0 and s.hand.any(func(c): return c.name == into))
	var s := _with("Fusion", ["Undertow", "Spray Tower"])
	ok("a result that the total doesn't make can't be chosen", not _fuse(s, { "into": "The Drowned King" }) and s.hand.size() == 3 and s.ash.is_empty())


## Each Fuse card spends both cards, wherever they were, goes to the discard pile and works once a wave.
func spending() -> void:
	var pairs := { "Fusion": ["Spray Tower", "Undertow"], "Water Fusion": ["Spray Tower", "Undertow"], "Cold Weld": ["Spray Tower", "Undertow"],
		"Smelt": ["Brazier Tower", "Firebolt"], "Graftwork": ["Bramble Post", "Thornburst"], "Welding Rig": ["Spray Tower", "Thornburst"] }
	for by in Cards.CARD.keys().filter(func(n): return Fx.of(siege(), n).get("fuse") and not Evo.is_form(n)):
		if not ok("%s is tried" % by, pairs.has(by)): continue
		for from_map in [false, true]:
			var s := bench({ "deck": ["Oak Seed"] })
			var a: Dictionary = Fx.inst(s, pairs[by][0])
			var b: Dictionary = Fx.inst(s, pairs[by][1])
			var one := { "hand": 1 }
			s.hand = [Fx.inst(s, by), b, Fx.inst(s, by)] if from_map else [Fx.inst(s, by), a, b, Fx.inst(s, by)]
			if from_map:
				var pad: int = empty_pads(s)[0]
				s.hand.append(a)
				CardPlay.play(s, 3, pad)
				var held: Array = s.hand
				give(s, "Loose Screw", pad)
				s.hand = held
				s.firstSpellW = s.wave  # the first spell of a wave draws a card
				one = { "pad": pad }
				s.mana = 9.0
			var fuse: Dictionary = s.hand[0]
			var ok_ := CardPlay.play(s, 0, -1.0, null, { "parts": [one, { "hand": 1 if from_map else 2 }] })
			var what := "%s, %s" % [by, "one on the map" if from_map else "both in hand"]
			if not ok(what + ": the two are one", ok_ and s.hand.size() == 2 and Fusion.is_result(s.hand[-1].name)): continue
			ok(what + ": both are spent", s.ash.map(func(c): return c.uid) == [a.uid, b.uid])
			ok(what + ": neither is left anywhere", not (s.hand + s.deck + s.discard).any(func(c): return c.uid in [a.uid, b.uid]) and (not from_map or s.slots[one.pad] == null))
			ok(what + ": the Fuse card is in the discard pile", s.discard.any(func(c): return c.uid == fuse.uid))
			if from_map: ok(what + ": so is the equip", s.discard.any(func(c): return c.name == "Loose Screw"))
			s.hand = [Fx.inst(s, by), Fx.inst(s, a.name), Fx.inst(s, b.name)]
			ok(what + ": not twice in a wave", not Spells.castable(s, s.hand[0], Fx.of(s, by), {}))
			s.mana = 9.0
			s.wave += 1.0
			ok(what + ": again in the next wave", Spells.castable(s, s.hand[0], Fx.of(s, by), {}))
	var s := bench()
	s.hand = [Fx.inst(s, "Kindling")]
	CardPlay.play(s, 0)
	ok("a card for one use is spent", s.ash.size() == 1 and s.ash[0].name == "Kindling" and not s.discard.any(func(c): return c.name == "Kindling"))


## Mana above 10 is levels, and two of the same showpiece add theirs.
func levels() -> void:
	for el in LISTS:
		var name: String = LISTS[el][6]
		for total in [9.0, 10.0, 11.0, 14.0]:
			var c := Fusion.made({ "into": Fusion.result(el, total), "total": total })
			ok("%s, %d: level %s" % [c.name, total, c.get("start", 1.0)], c.get("start", 1.0) == maxf(1.0, 1.0 + (total - 10.0) / 2.0))
		var s := bench()
		s.hand = [J.mix([Fx.inst(s, name), { "start": 1.5 }]), J.mix([Fx.inst(s, name), { "start": 3.0 }])]
		var i: int = empty_pads(s)[0]
		CardPlay.play(s, 0, i)
		ok("%s starts at level %s" % [name, s.slots[i].lvl], s.slots[i].lvl == 1.5)
		s.slots[i].grow = 0.0
		var alone: float = Turrets.tower_calc(s, i).power
		s.mana = 9.0
		CardPlay.play(s, 0, i)
		ok("  and adds the other's: level %s" % s.slots[i].lvl, s.slots[i].lvl == 4.5)
		s.slots[i].grow = 0.0  # The World Root lands with growth of its own
		ok("  which is as much more damage", near(Turrets.tower_calc(s, i).power / alone, (1.0 + 3.5 * Num.N.mergeBonus) / (1.0 + 0.5 * Num.N.mergeBonus)))
		s.wave += Epic.FIRM + 1.0  # until then it can't be destroyed
		Board.fall_pad(s, i)
		ok("  and both come back as they were", s.discard.map(func(c): return c.get("start")) in [[1.5, 3.0], [3.0, 1.5]])


## A device that still has TestFlight build 40 reads a card it knows, and today's build the right one again.
func saves() -> void:
	var cards := func(s: Dictionary) -> Array: return (s.slots + s.back).map(func(on): return on.card if on != null else null)
	for name in LISTS.Water + LISTS.Fire + LISTS.Earth + ["Fusion"]:
		var s := bench()
		var type: String = Cards.CARD[name].type
		if type in ["Turret", "Trap", "Monument"]: put(s, name)
		s.hand = [J.mix([Fx.inst(s, name), { "start": 2.5 }])]
		s.lastLost = name
		var text := SiegeSave.write(s)
		var o: Dictionary = J.parse(text)
		var there: String = o.hand[0].name
		ok("%s is a %s that build 40 knows: %s" % [name, type, there], Cards.CARD[there].type == type and not Fusion.is_result(there) and o.lastLost == there)
		var back: Dictionary = SiegeSave.read(text)
		ok("%s is the same after a save" % name, back.hand[0].name == name and back.hand[0].start == 2.5 and not back.hand[0].has("whole"))
		ok("  also on the map", J.json(cards.call(back)) == J.json(cards.call(s)))


## Cards that build 40 fused become what their two make today, in a pile.
func older() -> void:
	var cases := { "Undertow + Spray Tower · Water Fusion": "Water", "Archer Loft + Firebolt · Welding Rig": "Fire", "Spike Pit + Thornburst · Welding Rig": "Earth" }
	for name in cases:
		var s := bench()
		s.hand = [J.mix([Fx.inst(s, "Undertow"), { "vanish": true }])]
		s.slots[0] = Board.mk_tower(s, Fx.inst(s, "Spray Tower"), 3.0)
		var o: Dictionary = J.parse(SiegeSave.write(s))
		o.hand[0].name = name
		o.slots[0].card.name = name
		o.lastLost = name
		var got: Dictionary = SiegeSave.read(J.json(o))
		ok("%s is %s now" % [name, got.hand[0].name], got.hand[0].name in LISTS[cases[name]] and got.hand[0].get("vanish") == null)
		ok("  and leaves the map for a pile", got.slots[0] == null and got.discard.any(func(c): return c.name == got.hand[0].name) and got.lastLost == "")


func firsts() -> void:
	var s := _with("Still Water", [])
	CardPlay.play(s, 0)
	ok("Still Water draws 3, and they are free", s.hand.size() == 3 and s.hand.all(func(c): return Piles.cost_of(s, c) == 0.0))
	s.hand = range(4).map(func(_k): return Fx.inst(s, "Trebuchet"))
	s.mana = 0.0
	for i in 3: ok("  card %d is played for nothing" % (i + 1), CardPlay.play(s, 0, empty_pads(s)[0]))
	ok("  the fourth isn't", Piles.cost_of(s, s.hand[0]) > 0.0 and s.mana == 0.0)
	s = _with("Still Water", ["Still Water"])
	CardPlay.play(s, 0)
	ok("  once a wave", not CardPlay.play(s, 0))
	s = _with("First Spark", ["Firebolt"])
	s.mana = 0.0
	CardPlay.play(s, 0)
	ok("First Spark: 6 mana and a stoked card", s.mana == 6.0 and s.stoke > 0.0)
	s = _with("First Green", [])
	CardPlay.play(s, 0, -1.0, null, { "mode": 0.0 })
	ok("First Green draws 4", s.hand.size() == 4)
	give(s, "Trebuchet", 0)
	var was: float = Turrets.tower_calc(s, 0).power
	for n in [1, 2]:
		s.hand = [Fx.inst(s, "First Green")]
		s.wave += 1.0
		CardPlay.play(s, 0, -1.0, null, { "mode": 1.0 })
		ok("  or +20%% damage each time, %d" % n, near(Turrets.tower_calc(s, 0).power, was * (1.0 + 0.2 * n)))


func equips() -> void:
	var with := func(card: String) -> Dictionary:
		var s := bench()
		give(s, "Trebuchet", 0)
		var bare: Dictionary = Turrets.tower_calc(s, 0).duplicate(true)
		give(s, card, 0)
		return { "s": s, "bare": bare, "now": Turrets.tower_calc(s, 0) }
	var r: Dictionary = with.call("Riverheart")
	ok("Riverheart: twice as fast", near(r.now.rate, r.bare.rate * 2.0) and r.now.on.get("soak") == 2.0)
	r = with.call("Coalheart")
	ok("Coalheart: twice the damage", near(r.now.power, r.bare.power * 2.0) and r.now.on.get("burn") == 3.0)
	r = with.call("Heartwood")
	ok("Heartwood: 8 waves of growth at once", r.s.slots[0].get("grow") == 8.0 and r.now.power > r.bare.power and r.now.on.get("thorns") == 2.0)


func monuments() -> void:
	var up := func(card: String) -> Dictionary:
		var s := bench()
		give(s, "Trebuchet", 0)
		var bare: Dictionary = Turrets.tower_calc(s, 0).duplicate(true)
		var i := put(s, card)
		if not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], i, "armed")
		s.deck = range(9).map(func(_k): return Fx.inst(s, "Oak Seed"))
		return { "s": s, "bare": bare, "now": Turrets.tower_calc(s, 0) }
	var r: Dictionary = up.call("High Tide Shrine")
	ok("High Tide Shrine: all turrets twice as fast", near(r.now.rate, r.bare.rate * 2.0))
	Waves.call_wave(r.s)
	r.s.hand = [Fx.inst(r.s, "Trebuchet"), Fx.inst(r.s, "Trebuchet")]
	r.s.mana = 0.0
	ok("  the first card of a wave is free, the next isn't", CardPlay.play(r.s, 0, empty_pads(r.s)[0]) and Piles.cost_of(r.s, r.s.hand[0]) > 0.0)
	r = up.call("The Undying Forge")
	ok("The Undying Forge: +120%", near(r.now.power, r.bare.power * 2.2))
	r = up.call("The Elder Grove")
	ok("The Elder Grove: +100%", near(r.now.power, r.bare.power * 2.0))
	var plain := bench()
	plain.deck = range(9).map(func(_k): return Fx.inst(plain, "Oak Seed"))
	plain.hand = []
	r.s.hand = []
	for s in [plain, r.s]: Waves.call_wave(s)
	ok("  and 2 cards a wave", r.s.hand.size() == plain.hand.size() + 2)


func showpieces() -> void:
	var s := bench()
	give(s, "The Drowned King", 0)
	var e: Dictionary = walking(s, 60.0)[0]
	e.spd = 0.0
	run(s, 9.0)
	var before: float = e.y
	run(s, 2.0)
	ok("The Drowned King pulls everyone back after 10 s (%.1f, %.1f)" % [before, e.y], e.y > before + 5.0 and s.fx.any(func(ev): return ev.e == "tide"))
	s = bench()
	give(s, "The Second Sun", 0)
	give(s, "Catapult", 1)
	standing(s, 50.0, 4)
	run(s, 60.0)
	ok("The Second Sun gets hotter and never stops (%s)" % s.slots[0].get("heat"), s.slots[0].get("heat", 0.0) == 1.0 and not s.fx.any(func(ev): return ev.e == "overheat"))
	s = bench()
	give(s, "Trebuchet", 1)
	var bare: float = Turrets.tower_calc(s, 1).power
	give(s, "The World Root", 0)
	s.slots[0].grow = 8.0
	ok("The World Root gives the others its bonus", near(Turrets.tower_calc(s, 1).power, bare * Fx.gm(8.0)))
	s.slots[0].grow = 0.0
	var own: float = Turrets.tower_calc(s, 0).power
	s.slots[0].grow = 8.0
	ok("  and has all of it", near(Turrets.tower_calc(s, 0).power, own * Fx.gm(8.0)))


## Auto play waits with its mana for a fused card that full mana would pay for, instead of spending each point as it comes.
func saving() -> void:
	var s := bench({})
	s.hand = [Fx.inst(s, "The World Root"), Fx.inst(s, "Thistle Spitter")]
	s.mana = s.manaMax - 1.0
	Bot.think(s)
	ok("Auto play saves its mana for a fused card (%s cards left)" % s.hand.size(), s.hand.size() == 2 and s.mana == s.manaMax - 1.0)
	s.mana = s.manaMax
	Bot.think(s)
	ok("and plays it when the mana is there", s.slots.any(func(t): return t != null and t.card.name == "The World Root"))
	s.hand = [Fx.inst(s, "The World Root"), Fx.inst(s, "Thistle Spitter")]
	s.hand[0].pdisc = -9.0
	s.mana = Piles.cost_of(s, s.hand[1])
	Bot.think(s)
	ok("it does not wait for one that full mana can't pay for (%s cards left)" % s.hand.size(), Piles.cost_of(s, s.hand[0]) > s.manaMax and s.hand.size() == 1)


## Each fused card has a deed that counts how often it was made. The rarer its total, the more it pays.
func deeds() -> void:
	var d := Dynasty.new_dynasty()
	var pay := []
	for el in LISTS:
		for i in 7:
			var x: Dictionary = Deeds.DEED["fuse:" + Fusion.count_key(LISTS[el][i])]
			ok("%s has a deed with rising tiers" % x.name, x.name == LISTS[el][i] and x.tiers == [1.0, 5.0, 25.0, 100.0] and x.reward.size() == 4)
			if el == "Water": pay.append(x.reward.map(func(r): return r.shards))
	for k in 4:
		var p := pay.map(func(r): return r[k])
		ok("tier %d: 0 and 10 pay most, then 1 and 9, 2-3 and 7-8, 4-6 %s" % [k + 1, p],
			p[0] == p[6] and p[0] > p[1] and p[1] == p[5] and p[1] > p[2] and p[2] == p[4] and p[2] > p[3])
	var s := _with("Fusion", ["Undertow", "Spray Tower"])
	_fuse(s)
	var x: Dictionary = Deeds.DEED["fuse:Water:4"]
	ok("a fusion counts for the deed of its card and for all fusions", Deeds.deed_value(d, x, s) == 1.0 and Deeds.deed_value(d, Deeds.DEED.fuse, s) == 1.0)
	ok("and for no other card", LISTS.Water.all(func(n): return n == x.name or Deeds.deed_value(d, Deeds.DEED["fuse:" + Fusion.count_key(n)], s) == 0.0))
	ok("its first tier is done", Deeds.check_deeds(d, s).has("fuse:Water:4#1") and Deeds.claim_deed(d, "fuse:Water:4#1").shards == 2.0)
	ok("the text: %s" % Deeds.deed_text(x, 1.0), Deeds.deed_text(x, 1.0) == "Fuse 1 pair of Water cards that total 4–6 ◆.")
	ok("later: %s" % Deeds.deed_text(x, 2.0), Deeds.deed_text(x, 2.0) == "Fuse 5 pairs of Water cards that total 4–6 ◆.")
	for el in Deeds.FUSE_REALM:
		var y: Dictionary = Deeds.DEED["fuse:%s:0" % el]
		d.meta.realms = Deeds.FUSE_REALM[el] - 1.0
		ok("%s deeds wait for the realm of %s cards" % [el, el], not Deeds.deed_visible(d, y))
		d.meta.realms += 1.0
		ok("and show with it", Deeds.deed_visible(d, y))
