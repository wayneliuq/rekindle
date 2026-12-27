extends "res://tests/kit.gd"
## Fused cards: the Base gives the type, the place and how long the card lasts, the Essence adds its whole effect, and both cards
## are spent. Every Essence is tried in a Base of every kind.

const BASES := ["Archer Loft", "Spike Pit", "Watch Fire", "Loose Screw", "Smoke Bomb", "Silver Tray"]


func go() -> void:
	quiet = true
	if OS.get_cmdline_user_args():
		duds()
		return
	faces()
	spending()
	repeats()
	for_a_wave()
	older()
	vault()
	duds()


## Cards that can be fused.
func _fusable(s: Dictionary) -> Array:
	return Cards.CARD.keys().filter(func(n): return not Evo.is_form(n) and Fusion._can(s, n))


## A battle in which any effect has something to work on.
func _scene() -> Dictionary:
	var s := bench({ "deck": ["Spray Tower", "Firebolt", "Oak Seed", "Spike Pit", "Undertow", "Oak Seed", "Spray Tower", "Archer Loft"], "realm": 2.0 })
	give(s, "Catapult", 2)
	give(s, "Loose Screw", 2)
	give(s, "Bramble Post", 3)
	trap(s, "Reef Spikes")
	s.slots[2].grow = 3.0
	s.slots[2].grows = true
	s.discard = [J.mix([Fx.inst(s, "Undertow"), { "lost": true }]), J.mix([Fx.inst(s, "Catapult"), { "lost": true }]), Fx.inst(s, "Firebolt")]
	s.recent = ["Undertow"]
	put(s, "Harpoon Pit")
	s.lastLost = "Archer Loft"
	return s


## The battle after this card was played: what a player could see of it. `lift`: the card's own level.
func _after(card: String, longer := false) -> String:
	var s := _scene()
	s.affEl = "Water"
	s.aff = 12.0
	s.sp.freeNext = true
	var pad := -1
	match Fx.of(s, card).k:
		"turret": pad = _road_pad(s)
		"fort": pad = empty_pads(s).filter(func(i): return Lane.fits(s, card, i))[0]
		"equip": pad = int(J.find_ixi(s.slots, func(t, i): return t != null and Board.equip_fits(s, card, i)))
	s.hand = [Fx.inst(s, card), Fx.inst(s, "Catapult"), Fx.inst(s, "Kindling"), Fx.inst(s, "Trebuchet")]
	s.mana = 3.0
	if Cards.CARD[card].type == "Spell": _walkers(s)
	if not CardPlay.play(s, 0, pad): return "refused"
	s.mana = 3.0
	if Cards.CARD[card].type != "Spell":
		if pad >= 0 and s.back[pad] != null: Board.activate(s, s.back[pad], pad, "armed")
		_walkers(s)
	for t in s.slots: if t != null: t.hp = t.max * 0.5
	s.fort.hp = s.fort.max * 0.5
	for part in 3 if longer else 1:
		run(s, 6.0)
		if not longer: break
		var hand: Array = s.hand
		give(s, "Tidal Volley")
		s.hand = hand
		s.mana = 1.0
	var seen := [_seen(s)]
	for i in 4 if longer else 2:
		s.enemies.clear()
		s.queue.clear()
		Waves.call_wave(s)
		run(s, 0.5)
		seen.append(_seen(s))
	return JSON.stringify(seen)


func _road_pad(s: Dictionary) -> int:
	return empty_pads(s).filter(func(i): return Lane.on_path(s, i))[0]


func _walkers(s: Dictionary) -> void:
	foes(s, range(8).map(func(i): return { "y": 18.0 + i * 9.0, "swift": i == 2, "armoured": i == 3, "ranged": i == 4 }), { "atk": 3.0, "hp": 1e5, "max": 1e5 })


func _seen(s: Dictionary) -> Array:
	return [s.enemies.map(func(e): return [roundi(e.hp), snappedf(e.y, 0.1), e.st.keys().map(func(k): return Hurt.stacks(s, e, k))]),
		s.hand.map(func(c): return [c.name, Piles.cost_of(s, c), c.get("rip")]),
		s.deck.size(), s.discard.size(), snappedf(s.mana, 0.1), s.manaMax, s.aff, roundi(s.fort.hp), roundi(s.fort.shield), roundi(s.fort.max),
		s.stoke, s.blaze, s.nextDisc, s.fuel,
		s.slots.filter(func(t): return t != null).map(func(t): return [roundi(t.hp), roundi(t.max), t.get("grow"), t.lvl]),
		s.back.filter(func(f): return f != null).map(func(f): return [f.left, f.get("grow")]), s.patches.size(), s.echoNext, Frost.store(s),
		range(s.slots.size()).filter(func(i): return s.slots[i] != null).map(func(i): return Reach.reach_at(s, float(i)))]


## The card two cards make, by these ones' names.
func _joined(p: Array) -> String: return Fused.joined(p[0], p[1], "Welding Rig")


## Name, type, cost and words follow from the two cards, for a good part of all pairs.
func faces() -> void:
	var s := siege()
	var all := _fusable(s)
	for i in all.size():
		for k in range(i % 7, all.size(), 7):
			var a: String = all[i]
			var b: String = all[k]
			if not Fused.fits(Fx.of(s, a), Fx.of(s, b)): continue
			var name := _joined([a, b])
			var fx := Fx.of(s, name)
			var card: Dictionary = Cards.CARD[name]
			ok("%s has the type of its Base" % name, card.type == Cards.CARD[a].type and fx.k == Fx.of(s, a).k)
			ok("%s is called by its Essence, then its Base: %s" % [name, card.title], card.title == Fused.title(a, b) and not card.title.contains("+"))
			ok("%s costs as much as the dearer one" % name, card.cost == maxf(Cards.CARD[a].cost, Cards.CARD[b].cost))
			var halves: Array = card.text.split(Fused.MARK)
			ok("%s says what each does: %s" % [name, card.text], halves.size() == 2 and halves[0].strip_edges() and halves[1].strip_edges())
			ok("%s: nothing is said twice or left open: %s" % [name, card.text], not card.text.contains(Fused.BY) and not card.text.contains("  ") and not card.text.contains("..")
				and halves[1].strip_edges().left(1) == halves[1].strip_edges().left(1).to_upper())
	ok("Undertow Spray Tower", Cards.CARD[_known(s, "Spray Tower", "Undertow")].title == "Undertow Spray Tower")
	ok("Twin Spray Tower", Cards.CARD[_known(s, "Spray Tower", "Spray Tower")].title == "Twin Spray Tower")


func _known(s: Dictionary, a: String, b: String) -> String:
	Fx.of(s, _joined([a, b]))
	return _joined([a, b])


## Each Fuse card spends both cards, wherever they were, goes to the discard pile and works once a wave.
func spending() -> void:
	var pairs := { "Water Fusion": ["Spray Tower", "Undertow"], "Cold Weld": ["Spray Tower", "Undertow"], "Smelt": ["Brazier Tower", "Firebolt"],
		"Graftwork": ["Bramble Post", "Thornburst"], "Welding Rig": ["Spray Tower", "Thornburst"] }
	for by in Cards.CARD.keys().filter(func(n): return Fx.of(siege(), n).get("fuse") and not Evo.is_form(n)):
		if not ok("%s is tried" % by, pairs.has(by)): continue
		for from_map in [false, true]:
			var s := bench({ "deck": ["Oak Seed"] })
			var a: Dictionary = Fx.inst(s, pairs[by][0])
			var b: Dictionary = Fx.inst(s, pairs[by][1])
			var base := { "hand": 1 }
			s.hand = [Fx.inst(s, by), b, Fx.inst(s, by)] if from_map else [Fx.inst(s, by), a, b, Fx.inst(s, by)]
			if from_map:
				var pad: int = empty_pads(s).filter(func(i): return Lane.fits(s, a.name, i))[0]
				s.hand.append(a)
				CardPlay.play(s, 3, pad)
				base = { "pad": pad }
				s.mana = 9.0
			var fuse: Dictionary = s.hand[0]
			var ok_ := CardPlay.play(s, 0, -1.0, null, { "parts": [base, { "hand": 1 if from_map else 2 }] })
			var what := "%s, %s" % [by, "Base on the map" if from_map else "both in hand"]
			if not ok(what + ": the two are fused", ok_ and s.hand.size() == 2 and Fused.is_fused(s.hand[-1].name)): continue
			ok(what + ": both are spent", s.ash.map(func(c): return c.uid) == [a.uid, b.uid])
			ok(what + ": neither is left anywhere", not (s.hand + s.deck + s.discard).any(func(c): return c.uid in [a.uid, b.uid]) and (not from_map or s.slots[base.pad] == null))
			ok(what + ": the Fuse card is in the discard pile", s.discard.any(func(c): return c.uid == fuse.uid))
			s.hand = [Fx.inst(s, by), Fx.inst(s, a.name), Fx.inst(s, b.name)]
			ok(what + ": not twice in a wave", not Spells.castable(s, s.hand[0], Fx.of(s, by), {}))
			s.mana = 9.0
			s.wave += 1.0
			ok(what + ": again in the next wave", Spells.castable(s, s.hand[0], Fx.of(s, by), {}))
	var s := bench()
	s.hand = [Fx.inst(s, "Kindling")]
	CardPlay.play(s, 0)
	ok("a card for one use is spent", s.ash.size() == 1 and s.ash[0].name == "Kindling" and not s.discard.any(func(c): return c.name == "Kindling"))


## A spell in what stands is cast once a wave, at full strength.
func repeats() -> void:
	for base in ["Archer Loft", "Spike Pit", "Loose Screw"]:
		var s := bench()
		give(s, "Catapult", 0)
		s.deck = range(9).map(func(_i): return Fx.inst(s, "Oak Seed"))
		var card := _joined([base, "Silver Tray"])
		if base == "Loose Screw": give(s, card, 0)
		else: put(s, card)
		for f in s.back: if f != null: f.arm = 0.0
		var i := J.find_ixi(s.back, func(f, _i): return f != null)
		if i >= 0 and not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], int(i), "armed")
		for wave in 2:
			s.hand = []
			s.wave += 1.0
			foes(s, range(5).map(func(k): return { "y": 60.0 + k }), { "atk": 0.0, "hp": 1e9, "max": 1e9 })
			run(s, 3.0)
			ok("%s: a card in hand in wave %d" % [card, wave + 1], s.hand.size() == 1)


## What a spell brings stays for the wave.
func for_a_wave() -> void:
	for essence in ["Archer Loft", "Spike Pit", "Watch Fire", "Loose Screw"]:
		var s := bench()
		give(s, "Catapult", 0)
		var wall: float = s.fort.max
		walking(s, 60.0, 3)
		s.discard = []
		s.hand = [Fx.inst(s, _joined(["Smoke Bomb", essence]))]
		ok("%s in a spell can be cast" % essence, CardPlay.play(s, 0))
		var here := func() -> bool: return s.guests.any(func(g): return g.name == essence) or s.slots[0].equips.any(func(q): return q.name == essence)
		run(s, 1.0)
		ok("%s in a spell works in this wave" % essence, here.call())
		ok("%s: the spell is in the discard pile, and nothing else: %s" % [essence, s.discard.map(func(c): return c.name)], s.discard.size() == 1)
		s.enemies.clear()
		Waves.call_wave(s)
		run(s, 0.5)
		ok("%s in a spell is gone in the next" % essence, not here.call() and near(s.fort.max, wall))


## A Seed Vault plants a fused turret with a Trap in it on the road only.
func vault() -> void:
	var s := bench()
	s.lastLost = _known(s, "Spray Tower", "Spike Pit")
	Board.vault_sow(s, 2.0, 1.0)
	var at: float = J.find_ix(s.slots, func(t): return t != null)
	ok("the Seed Vault plants a turret with a Trap on the road (place %d)" % at, at >= 0.0 and Lane.on_path(s, at))


## Fused cards of TestFlight build 40, and today's for a device that still has that build.
func older() -> void:
	var cases := [["Undertow", "Spray Tower"], ["Loose Screw", "Archer Loft"], ["Spray Tower", "Undertow"], ["Firebolt", "Spike Pit"]]
	for p in cases:
		var s := bench()
		var name := _known(s, p[0], p[1])
		s.hand = [J.mix([Fx.inst(s, name), { "vanish": true }])]
		var text := SiegeSave.write(s)
		var there: String = J.parse(text).hand[0].name
		ok("%s: build 40 plays a card of its type (%s)" % [name, there], Cards.CARD[there].type == Cards.CARD[name].type and not SiegeSave._turned(there))
		var back: Dictionary = SiegeSave.read(text)
		ok("%s is the same after a save" % name, back.hand[0].name == name and back.hand[0].get("vanish") and back.ash == s.ash)
		var o: Dictionary = J.parse(text)
		o.hand[0].name = name
		for k in ["ash", "guests"]: o.erase(k)
		o.hand[0].erase("whole")
		var old: Dictionary = SiegeSave.read(J.json(o))
		var led: String = p[1] if SiegeSave._turned(name) else p[0]
		ok("%s of build 40 is a fused %s that stays" % [name, led], Fused.parts_of(old.hand[0].name).a == led and not old.hand[0].get("vanish"))


## With the name of a Base on the command line: every Essence in that one. Else each Essence in one of them, by turns.
func duds() -> void:
	var s := _scene()
	var all := _fusable(s)
	var mine := OS.get_cmdline_user_args()
	var bare := {}
	var after := func(name: String, longer: bool) -> String:
		if not bare.has([name, longer]): bare[[name, longer]] = _after(name, longer)
		return bare[[name, longer]]
	for i in all.size():
		var fit := func(base): return Fused.fits(Fx.of(s, base), Fx.of(s, all[i]))
		for base in (Array(mine) if mine else [BASES[i % BASES.size()]]):
			if not fit.call(base): continue
			var name := _joined([base, all[i]])
			var got := _after(name)
			ok("%s adds something to %s" % [all[i], base], got != "refused" and (got != after.call(base, false) or _after(name, true) != after.call(base, true)))
