extends "res://tests/kit.gd"
## Checks the epic cards: the three promises that all of them make, and what each does as it lands. The nine that a deck can be built
## around have more checks of their own in powerhouses.gd.


func go() -> void:
	ok("25 epic cards", epics().size() == 25)
	ok("none of them is common", epics().all(func(n): return Cards.CARD[n].rarity in ["Rare", "Fused"]))
	lands()
	firm()
	behind()
	always()
	past_the_limit()
	forever()
	home()
	copies()
	themes()
	volleys()
	on_everyone()
	water()
	altar()
	colossus()
	shaft()
	silence()
	mortar()
	storm()
	gifts()
	saved()


func epics() -> Array:
	return Cards.CARD.keys().filter(func(n): return Epic.is_epic(n) and not Evo.is_form(n))


## Every one of them, onto a road with enemies: the screen is told, something happens at once, and the siege goes on.
func lands() -> void:
	for name in epics():
		var s := bench()
		s.affEl = "Water"
		s.aff = 5.0
		s.kills = 30.0
		var a := put_best(s, "Archer Loft")
		give(s, "Powder Pouch", a)
		put_best(s, "Spike Pit")
		standing(s, 50.0, 4)
		s.deck = [Fx.inst(s, "Powder Pouch"), Fx.inst(s, "Archer Loft"), Fx.inst(s, "Powder Pouch")]
		var to: int = a if Fx.of(s, name).k == "equip" else free_site(s, name)
		s.fx = []
		var was := _seen(s)
		if not ok("%s is played" % name, give(s, name, to)): continue
		var told: Array = s.fx.filter(func(ev): return ev.e == "epic")
		ok("%s lands once, for the first time" % name, told.size() == 1 and told[0].name == name and not told[0].again)
		ok("%s does something at once" % name, _seen(s) != was or not s.rains.is_empty() or not s.lobs.is_empty())
		run(s, 3.0)
		ok("%s has a blow, or is a spell" % name, Fx.of(s, name).get("blow", {}) or Fx.of(s, name).k == "spell")
		give(s, name, to)
		ok("%s: the second time is told apart" % name, s.fx.filter(func(ev): return ev.e == "epic")[-1].again)


func _seen(s: Dictionary) -> Array:
	return [s.enemies.map(func(e): return [e.hp, e.y, e.st.get("burn", []).size(), Frost.frozen(s, e)]),
		s.slots.map(func(t): return Shields.of(t) if t != null else 0.0), s.swells, s.patches.size(), s.stoke, s.aff > 6.0,
		s.hand.size() > 1, s.slots.map(func(t): return t.get("grow", 0.0) if t != null else 0.0),
		s.back.map(func(f): return f != null and f.get("grow", 0.0) > 0.0)]


func firm() -> void:
	for name in ["Leviathan Ballista", "Archer Loft"]:
		var s := bench()
		var pad := put_best(s, name)
		var epic := Epic.is_epic(name)
		var stood := 0
		for w in 5:
			s.wave += 1.0
			if s.slots[pad] == null: break
			Hurt.hurt_turret(s, s.slots[pad], 1e9)
			Board.fall_pad(s, pad)
			if s.slots[pad] != null: stood += 1
		ok("%s stands for %d of 5 waves" % [name, stood], stood == (5 if epic else 0))
		if not epic: continue
		ok("it has health left", s.slots[pad].hp >= 1.0)
		s.wave += 1.0
		Hurt.hurt_turret(s, s.slots[pad], 1e9)
		Board.fall_pad(s, pad)
		ok("then it can be destroyed", s.slots[pad] == null)



## What stands behind the type says what the word Epic means for this card.
func behind() -> void:
	for name in epics():
		var line := Words.epic_line(name)
		var kind: String = Cards.CARD[name].type
		ok("%s: %s" % [name, line], line != "")
		if kind == "Turret": ok("with the right time", line == "indestructible for %ss" % J.s(Epic.FIRM * Num.N.roundS))
	ok("no other card has one", Cards.CARD.keys().all(func(n): return Epic.is_epic(n) or Words.epic_line(n) == ""))


## Each play of an epic Trap or Monument gives something, a level-up too, and the previews know it.
func always() -> void:
	for name in epics():
		var fx: Dictionary = Cards.FX[name]
		if fx.k in ["spell", "turret"]: continue
		var s := bench()
		var loft := put_best(s, "Archer Loft")
		var pit := put_best(s, "Spike Pit")
		var fire := put_best(s, "Watch Fire")
		var pad: int = loft if fx.k == "equip" else free_site(s, name)
		var trap: bool = fx.k == "fort" and not fx.get("monument")
		for round_ in [1.0, 2.0]:
			s.stoke = 0.0  # a Sun Altar gives its own next copy more levels
			var then := Show.after(s, name, pad)
			s.hand = []
			s.deck = [Fx.inst(s, "Trebuchet")]
			if not ok("%s is played, time %d" % [name, round_], give(s, name, pad)): break
			var all := [Board.stands(s, pad).lvl, s.slots[loft].lvl, s.back[pit].lvl, s.back[fire].lvl]
			var due := [1.0 if fx.k == "equip" else round_ * 2.0 if trap else round_, 1.0, round_ + 1.0 if trap else 1.0, 1.0]
			ok("  its levels, and those of a turret, a Trap and a Monument: %s" % [all], all == due)
			ok("  as the preview said", [Board.stands(then, pad).lvl, then.back[pit].lvl] == [all[0], all[2]])
			ok("  a card is drawn by a Monument only", s.hand.any(func(c): return c.name == "Trebuchet") == bool(fx.get("monument", false)))


## Only the card that comes with the clock waits while the hand is full.
func past_the_limit() -> void:
	var full := func() -> Dictionary:
		var s := bench()
		while s.hand.size() < s.handMax: Piles.to_hand(s, Fx.inst(s, "Archer Loft"))
		s.deck = ["Trebuchet", "Trebuchet", "Trebuchet"].map(func(n): return Fx.inst(s, n))
		s.discard = [Fx.inst(s, "Inferno")]
		s.mana = 9.0
		s.firstSpellW = s.wave
		return s
	for it in [["Tide Pool", 10], ["Requisition", 9], ["Rekindle", 9]]:
		var s: Dictionary = full.call()
		s.hand.append(Fx.inst(s, it[0]))
		ok("%s fills a full hand to %d" % it, CardPlay.play(s, 8) and s.hand.size() == it[1])
	var s: Dictionary = full.call()
	ok("the clock doesn't", Piles.draw_one(s) == null and s.hand.size() == 8)
	Piles.draw(s)
	s.mana = 2.0
	ok("a new hand is as big as the old one", Piles.reshuffle(s) and s.hand.size() == 9)
	s.swap = true
	ok("and a swap keeps its size", Piles.swap(s, 0) and s.hand.size() == 9)


func forever() -> void:
	for name in epics():
		if J.g(Cards.FX.get(name), "k") != "fort": continue
		var s := bench()
		var pad := put_best(s, name)
		ok("%s works at once" % name, Fx.trap_on(s.back[pad]))
		for w in 40: call_wave(s)
		ok("%s stays" % name, s.back[pad] != null and Imbue.lasts(s.back[pad]))


## An epic equip is back in the hand as soon as it is played, at its full cost. What it does stays with what wears it, and goes with it.
func home() -> void:
	for name in ["Abyssal Harpoon", "Crown Gear"]:
		var named := func(c): return c.name == name
		for how in ["plain", "imbued", "into a full hand"]:
			var s := bench()
			var pad := put_best(s, "Archer Loft")
			s.hand = [Fx.inst(s, name)]
			if how == "imbued":
				s.hand[0].merge({ "imb": { "p": [], "n": 1.0 }, "fpow": 1.5 })
				s.sp.imbued = true
			while how == "into a full hand" and s.hand.size() <= s.handMax: Piles.to_hand(s, Fx.inst(s, "Archer Loft"))
			s.hand[0].disc = 1.0
			var many: int = s.hand.size()
			s.mana = 9.0
			ok("%s, %s: played for 3" % [name, how], CardPlay.play(s, 0, pad) and s.mana == 6.0)
			ok("  back in the hand at its full cost", s.hand.size() == many and named.call(s.hand[-1]) and Piles.cost_of(s, s.hand[-1]) == 4.0)
			ok("  and as strong as before", s.hand[-1].get("fpow", 1.0) == s.slots[pad].equips[0].get("fpow", 1.0))
			s.slots[pad].equips[0].bite = 0.4
			s = SiegeSave.read(SiegeSave.write(s))
			ok("  it can be played again", CardPlay.play(s, s.hand.size() - 1, pad) and s.slots[pad].equips.filter(named).size() == 2)
			ok("  which starts without the damage the first one gained", s.slots[pad].equips.map(func(q): return q.get("bite", 0.0)) == [0.4, 0.0])
			Board.fall_pad(s, pad)
			ok("  nothing more comes back when the turret falls", (s.hand + s.deck + s.discard + s.ash).filter(named).size() == 1 and named.call(s.hand[-1]))


## An epic spell leaves a free copy that Fades: as strong, once, and never in a pile.
func copies() -> void:
	for name in epics().filter(func(n): return Cards.FX[n].k == "spell"):
		var s := bench()
		s.affEl = "Water"
		for i in 6: s.led["pc:%d" % i] = 1.0
		var e := standing(s, 50.0, 2, { "hp": 1e6, "max": 1e6 })
		s.hand = [Fx.inst(s, name)]
		while s.hand.size() < s.handMax: Piles.to_hand(s, Fx.inst(s, "Archer Loft"))
		s.deck = [Fx.inst(s, "Archer Loft")]
		s.mana = 6.0
		ok("%s is cast with a full hand" % name, CardPlay.play(s, 0))
		run(s, 40.0)
		var hurt: float = e[0].max - e[0].hp
		var at: float = J.find_ix(s.hand, func(c): return c.name == name)
		if not ok("  a copy is in the hand, and the card of the first spell too", at >= 0 and s.hand.size() == s.handMax + 1): continue
		var says := Words.now_text(s, name, -1.0, s.hand[at])
		ok("  which says so: %s" % says, says.begins_with("Fade.") and not says.contains("all your ◆") and says.contains("6 ◆ spent") == Fx.costs_x(name))
		if name == "Inferno": ok("  and how much damage it deals", float(Words.chips(s, name, -1.0, s.hand[at])[0].t) >= 480.0)
		ok("  for nothing", Piles.cost_of(s, s.hand[at]) == 0.0)
		s = SiegeSave.read(SiegeSave.write(s))
		for k in s.enemies.size(): s.enemies[k].merge({ "stay": 50.0, "y": 50.0, "hp": 1e6 }, true)
		s.mana = 0.0
		s.affEl = "Water"
		s.aff = 0.0
		var was: float = s.mana
		ok("  which can be cast without mana, also after a save", CardPlay.play(s, at) and s.mana == was)
		if hurt: run(s, 40.0)
		ok("  and is as strong: %.0f, %.0f" % [hurt, 1e6 - s.enemies[0].hp], near(1e6 - s.enemies[0].hp, hurt, 0.2))
		ok("  then only the card itself is left", (s.hand + s.deck + s.discard + s.ash).filter(func(c): return c.name == name).size() == 1)
	var s := bench()
	s.hand = [Fx.inst(s, "White Silence"), Fx.inst(s, "New Dawn"), Fx.inst(s, "Archer Loft"), Fx.inst(s, "Archer Loft")]
	s.deck = ["Spike Pit", "Spike Pit", "Spike Pit", "Spike Pit"].map(func(n): return Fx.inst(s, n))
	s.mana = 5.0
	standing(s, 50.0)
	CardPlay.play(s, 0)
	s.mana = 2.0
	ok("a new hand leaves what Fades", Piles.reshuffle(s) and s.hand.filter(Piles.fades).size() == 2)
	s.mana = 0.0
	for name in ["White Silence", "New Dawn"]: CardPlay.salvage(s, J.find_ix(s.hand, func(c): return c.name == name and Piles.fades(c)))
	ok("discarded, it gives no mana and is gone", s.mana == 0.0 and not (s.hand + s.deck + s.discard).any(Piles.fades))
	ok("only a one-time card is among the spent", s.ash.map(func(c): return c.name) == ["New Dawn"])


func themes() -> void:
	var s := bench()
	var cost := func(name: String) -> float: return Piles.cost_of(s, Fx.inst(s, name))
	ok("nothing played: the printed cost", ["Grand Muster", "The Warwolf", "Sun Colossus", "Motherlode"].map(cost) == [6.0, 7.0, 6.0, 6.0])
	for i in 11: s.led["pc:%d" % i] = 1.0
	s.blazes = 2.0
	s.spentAll = 29.0
	for i in 3: put_best(s, "Archer Loft")
	ok("cheaper with its theme", ["Grand Muster", "The Warwolf", "Sun Colossus", "Motherlode"].map(cost) == [4.0, 4.0, 4.0, 4.0])
	s.blazes = 50.0
	ok("never under 3 by itself", cost.call("Sun Colossus") == 3.0)
	s.nextDisc = 1.0
	ok("other discounts come on top", cost.call("Sun Colossus") == 2.0)


func volleys() -> void:
	for c in [["Leviathan Ballista", 1.0], ["Glass Obelisk", 1.0], ["Motherlode", 3.0]]:
		var s := bench()
		var e := standing(s, 95.0, 5)
		ok("%s is built" % c[0], put_best(s, c[0]) >= 0)
		var i := int(J.find_ix(s.slots, func(t): return t != null))
		var k: Dictionary = Turrets.tower_calc(s, i)
		ok("%s hits every enemy, wherever it is: %.0f" % [c[0], e[4].max - e[4].hp], e.all(func(x): return near(x.max - x.hp, k.shotDmg * k.mul * c[1], 0.12)))


func on_everyone() -> void:
	var s := bench()
	var e := standing(s, 40.0, 3)
	put_best(s, "The Drowned King")
	ok("The Drowned King pulls everyone back at once", e.all(func(x): return near(x.y, 55.0, 0.01)))
	put_best(s, "The Second Sun")
	ok("The Second Sun sets everyone on fire", e.all(func(x): return Hurt.stacks(s, x, "burn") == 3.0))
	e[1].hp *= 2.0
	for x in e: x.resist = 0.0
	give(s, "Abyssal Harpoon", int(J.find_ix(s.slots, func(t): return t != null)))
	ok("the Harpoon hauls the enemy with the most health", near(e[1].y, 85.0, 0.01) and near(e[0].y, 55.0, 0.01))


func water() -> void:
	var s := bench()
	s.affEl = "Water"
	var pad := put_best(s, "The Great Fountain")
	ok("a Water Surge when it lands", s.swells == 1.0)
	s.aff = 0.0
	var least := Turrets.tower_dps(s, pad)
	for rank in [1.0, 2.0, 3.0]:
		s.ranks = { "The Great Fountain": rank }
		for lvl in [1.0, 4.0]:
			s.slots[pad].lvl = lvl
			var said := Words.now_text(s, "The Great Fountain", pad)
			for most in [LevelUps.big(Show.pad_numbers(s, pad).dps), LevelUps.big(Num.N.fountainDmg * 10.0 * Hurt.all_x(s))]:
				ok("its text says the least it does, %s, at rank %d and level %d: %s" % [most, rank, lvl, said], "minimum %s" % most in said)
	s.ranks = {}
	s.slots[pad].lvl = 1.0
	least = Turrets.tower_dps(s, pad)
	s.aff = 10.0
	ok("counts as at least 10 Affinity", least > 0.0 and near(Turrets.tower_dps(s, pad), least))
	s.aff = 20.0
	ok("and more with more", near(Turrets.tower_dps(s, pad), least * 2.0))
	s = bench()
	s.affEl = "Water"
	for i in 2: put_best(s, "Archer Loft")
	give(s, "Drowned Bastion", free_site(s, "Drowned Bastion"))
	var guards: Array = Lane.turrets(s).map(func(p): return Shields.of(p[0]) / p[0].max)
	ok("Drowned Bastion: every turret has a Shield at once, as for 5 Affinity at level 2: %s" % [guards], guards and guards.all(func(x): return near(x, 1.3)))
	var at: int = Lane.turrets(s)[0][1]
	var more := Turrets.tower_dps(s, at)
	s.slots[at].shield = 0.0
	ok("and deals 30% more damage while it has one", near(more / Turrets.tower_dps(s, at), 1.3))


func altar() -> void:
	var s := bench()
	var c := Fx.inst(s, "Trebuchet")
	var cost := Piles.cost_of(s, c)
	put_best(s, "Sun Altar")
	ok("the next card is Stoked at once", s.stoke == 1.0)
	ok("and costs what it did", Piles.cost_of(s, c) == cost)
	s.hand = [Fx.inst(s, "Inferno")]
	s.mana = 6.0
	var e := standing(s, 50.0)
	s.mana = 6.0
	CardPlay.play(s, 0)
	ok("an All-in card counts all its mana: %.0f" % (e[0].max - e[0].hp), near(e[0].max - e[0].hp, 80.0 * 6.0 * 3.0, 0.1))
	ok("then the Stoke is gone", s.stoke == 0.0)
	Waves.on_each_wave(s)
	ok("each wave brings the next one", s.stoke == 1.0)
	s = bench()
	var pad := put_best(s, "Sun Altar")
	s.back[pad].lvl = 9.0
	Evo.evolve(s, pad, 1)
	Waves.on_each_wave(s)
	ok("Bloodfire Shrine: two cards", s.stoke == 2.0)
	give(s, "Archer Loft", free_site(s, "Archer Loft"))
	ok("one is left after the first", s.stoke == 1.0)


func colossus() -> void:
	var s := bench()
	var pad := free_site(s, "Sun Colossus")
	var e := standing(s, beside(s, pad), 3)
	var hp: float = e[1].hp
	give(s, "Sun Colossus", pad)
	ok("Sun Colossus lands with its blast: %.0f" % (hp - e[1].hp), near(hp - e[1].hp, 600.0 * 0.9, 0.05))
	s.fx = []
	var hot := 0.0
	var blasts := 0
	for k in 40:
		run(s, 0.5)
		hot = maxf(hot, s.slots[pad].get("hot", 0.0))
		blasts += s.fx.filter(func(ev): return ev.e == "quake").size()
		s.fx = []
	ok("it blasts again and again, and never Overheats (%d)" % blasts, blasts >= 2 and hot == 0.0)


func shaft() -> void:
	var s := bench()
	var e := standing(s, 5.0, 2)
	e[1].hp *= 1.5
	var most: float = e[1].hp
	var pad := put_best(s, "Open Shaft")
	ok("the enemy with the most health falls at once", e[1].y > 90.0 and near(e[1].hp, most * 0.5))
	ok("only that one", e[0].y == 5.0)
	e[0].stay = beside(s, pad)
	e[1].stay = 99.0
	var fell := 0
	s.fx = []
	run(s, 21.0)
	for ev in s.fx: if ev.e == "fell": fell += 1
	ok("one falls every 10s: %d" % fell, fell == 2)
	s = bench()
	e = standing(s, 50.0, 1, { "boss": "Brinemaw" })
	put_best(s, "Open Shaft")
	ok("a boss takes 3,250 instead: %.0f" % (e[0].max - e[0].hp), near(e[0].max - e[0].hp, 3250.0, 0.3) and e[0].y == 50.0)


func silence() -> void:
	for held in [0.0, 12.0]:
		var s := bench()
		s.affEl = "Water"
		s.aff = held
		var e := standing(s, 50.0, 3)
		give(s, "White Silence")
		var secs: float = e[0].get("iceUntil", 0.0) - s.t
		ok("%s Affinity: everyone freezes for %.0fs" % [J.s(held), secs], near(secs, 14.0 if held else 8.0) and e.all(func(x): return Frost.frozen(s, x)))


func mortar() -> void:
	for realm in 4:
		var s := bench({ "realm": float(realm) })
		put_best(s, "Rootwork Mortar")
		var ways: int = RealmMap.map_of(s.realm).paths.size()
		var thorny := range(ways).all(func(p): return range(12, 90, 6).all(func(y): return s.patches.any(func(q):
			return RealmMap.gap(q, Lane.ep(s, { "path": float(p), "x": 0.5, "y": float(y) }), Num.N.laneWidth) <= Num.N.patchR * 1.6)))
		ok("realm %d: thorns along the whole road (%d patches)" % [realm + 1, s.patches.size()], thorny)


func storm() -> void:
	var s := bench()
	var e := standing(s, 20.0, 2)
	e[1].stay = 90.0
	e[1].y = 90.0
	s.hand = [Fx.inst(s, "Monsoon")]
	s.mana = 4.0
	CardPlay.play(s, 0)
	run(s, 10.0)
	ok("Monsoon rains on both ends of the road: %.0f, %.0f" % [e[0].max - e[0].hp, e[1].max - e[1].hp], e.all(func(x): return x.max - x.hp > 200.0))


func gifts() -> void:
	var s := bench()
	var a := put_best(s, "Archer Loft")
	s.deck = ["Archer Loft", "Powder Pouch", "Trebuchet", "Tide Lens", "Powder Pouch"].map(func(n): return Fx.inst(s, n))
	give(s, "Crown Gear", a)
	ok("Crown Gear takes two equips from the deck", s.hand.size() == 3 and s.hand.all(func(c): return Fx.of(s, c.name).k == "equip") and s.deck.size() == 3)
	s = bench()
	s.affEl = "Water"
	a = put_best(s, "Archer Loft")
	var bare := Turrets.tower_dps(s, a)
	put_best(s, "Strongroom")
	ok("Strongroom: 10 Affinity at once: %s" % J.s(s.aff), s.aff >= 10.0)
	var held: float = s.aff
	ok("+3% for each", near(Turrets.tower_dps(s, a), bare * (1.0 + 0.03 * held)))
	Frost.spend(s, 6.0)
	ok("what is spent still counts", near(Turrets.tower_dps(s, a), bare * (1.0 + 0.03 * held)))
	s = bench()
	a = put_best(s, "Archer Loft")
	bare = Turrets.tower_dps(s, a)
	var root := put_best(s, "The World Root")
	ok("The World Root starts with growth", s.slots[root].grow == 4.0)
	ok("and gives all of its bonus on", near(Turrets.tower_dps(s, a), bare * Fx.gm(4.0)))


## A siege with all that stands, saved and read again, goes on the same.
func saved() -> void:
	var s := bench()
	s.affEl = "Water"
	for n in epics(): if Fx.of(s, n).k in ["turret", "fort"]: put_best(s, n)
	standing(s, 60.0, 5, { "hp": 1e6, "max": 1e6 })
	run(s, 2.0)
	var t = SiegeSave.read(SiegeSave.write(s))
	for k in s.enemies.size(): t.enemies[k].stay = s.enemies[k].stay
	run(s, 15.0)
	run(t, 15.0)
	ok("a saved siege goes on the same", near(s.aff, t.aff, 0.001) and
		range(s.enemies.size()).all(func(k): return near(s.enemies[k].hp, t.enemies[k].hp, 0.0001)))
