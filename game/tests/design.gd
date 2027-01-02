extends "res://tests/kit.gd"
## The rules of docs/DESIGN.md that a machine can check: no card is dead or a copy of another, epic cards and bosses earn their place, and
## a new realm forgets nothing. What broke a rule before the rule was there stands in the lists below. They only get shorter: a new card
## or boss is changed until it passes, and never added.


func go() -> void:
	quiet = true
	alone()
	twins()
	epics()
	growth()
	levels()
	discounts()
	rewards()
	bosses()
	realms()
	shops()


## What is wrong and not known, and what is known and no longer wrong.
func only(what: String, wrong: Array, known: Array) -> void:
	for x in wrong: ok("%s: %s" % [what, x], known.has(x))
	for x in known: ok("%s: %s is fine now, so take it off the list in tests/design.gd" % [what, x], wrong.has(x))


## The cards a player can own or fuse, without tokens.
func cards() -> Array:
	return Cards.CARDS.filter(func(c): return not c.get("token") and not Evo.is_form(c.name))


# ---------- never a dead card ----------
## Played alone, at a bad moment, these do nothing within 20 seconds.
const DEAD: Array[String] = ["Water Fusion", "Rekindle", "Smelt", "Seed Drill", "Graftwork", "Linchpin", "Company Store"]


func alone() -> void:
	var dead := []
	var without := _after("")
	for c in cards(): if _after(c.name) == without: dead.append(c.name)
	only("does nothing by itself", dead, DEAD)


## A plain turret, five enemies on the road, no Affinity and an unhurt fortress. What there is to see 20 seconds after this card.
func _after(card: String) -> Array:
	var s := bench()
	var beside_road: Array = empty_pads(s).filter(func(i): return not Lane.on_path(s, i))  # so nobody stops to fight the turret
	var pad: int = beside_road[0]
	give(s, "Archer Loft", pad)
	var e := walking(s, 95.0, 5, { "atk": 1.0, "hp": 400.0, "max": 400.0 })
	e[4].hp = STAND
	e[4].max = STAND
	s.deck = ["Powder Pouch", "Archer Loft", "Tidal Volley", "Spike Pit", "Powder Pouch"].map(func(n): return Fx.inst(s, n))
	s.discard = ["Archer Loft", "Tidal Volley"].map(func(n): return Fx.inst(s, n))
	s.hand = ["Trebuchet", "Undertow", "Powder Pouch"].map(func(n): return Fx.inst(s, n))
	s.mana = 99.0
	if card:
		var kind: String = Fx.of(s, card).k
		s.hand.append(Fx.inst(s, card))
		var at := pad if kind == "equip" else free_site(s, card) if kind == "fort" or kind == "turret" else -1
		if Fx.is_monument(s, card): at = int(Lane.nearest_pad(s, pad, func(i): return s.slots[i] == null and Lane.fits(s, card, i)))
		var aim: Variant = null
		if Fx.of(s, card).get("aim"): aim = Lane.ep(s, e[0])
		if not CardPlay.play(s, 3, float(at), aim): return _after("")
		if kind == "fort" and s.back[at] and not Fx.trap_on(s.back[at]): Board.activate(s, s.back[at], at, "armed")
	s.mana = 3.0
	run(s, 20.0)
	return [s.enemies.map(func(x): return [snappedf(x.hp, 0.1), snappedf(x.y, 0.1), x.st.keys()]), s.hand.map(func(x): return x.name), s.deck.size(),
		s.dmgBy, s.mana, s.manaMax, s.nextDisc, s.well, s.aff, s.stoke, s.fort.hp, s.fort.max,
		s.slots.map(func(t): return [t.lvl, t.hp, Shields.of(t), t.get("grow")] if t != null else [])]


# ---------- no card twice ----------
## Cards of one type whose rules differ only in their numbers.
const TWINS: Array[String] = []


func twins() -> void:
	var by := {}
	for c in cards():
		var key: String = c.type + JSON.stringify(_bones(Cards.FX[c.name]), "", true)
		if not by.has(key): by[key] = []
		by[key].append(c.name)
	only("the same card with other numbers", by.values().filter(func(l): return l.size() > 1).map(func(l): return ", ".join(l)), TWINS)


## A card's rules without how much, how long and which enemy sign.
func _bones(x: Variant) -> Variant:
	if x is Dictionary:
		var out := {}
		for k in x: if k != "sign": out[k] = _bones(x[k])
		return out
	if x is Array: return x.map(_bones)
	return 0 if x is float else x


# ---------- epic cards ----------
const ONE_IN := 12.0  ## at least one card in so many of a pack is epic; the aim is one in ten

func epics() -> void:
	for c in cards():
		var theme = Cards.FX[c.name].get("theme")
		if c.get("epic") and not c.cost is String and c.cost >= 6.0: ok("%s costs 6 or more, so a theme makes it cheaper" % c.name, theme != null)
		if theme: ok("%s: its theme never makes it cost less than 3" % c.name, theme.least >= 3.0)
	for t in Meta.THEMES:
		var its := Cards.cards_in(t.realm).filter(func(c): return c.collection == Cards.REALMS[t.realm - 1.0] and c.rarity != "Fused")
		var n := its.filter(func(c): return c.get("epic")).size()
		ok("%s has %d epic cards of %d, at least one in %d" % [t.name, n, its.size(), ONE_IN], n * ONE_IN >= its.size())


# ---------- growth and rewards ----------
## What the player builds grows by the same amount or less with every step. Enemies grow by a part, so they outgrow it.
func growth() -> void:
	for card in cards():
		var name: String = card.name
		if not card.type in ["Turret", "Trap"] or not Cards.ranked_fx(name, 1.0).get("grows"): continue
		var s := bench()
		var pad: int = free_site(s, name)
		if not ok("%s stands" % name, give(s, name, pad)): continue
		var trap: bool = s.slots[pad] == null
		var on: Dictionary = s.back[pad] if trap else s.slots[pad]
		var at := func(key: String, n: float) -> float:
			on[key] = n
			var h := Reach.fort_hits(s, on) if trap else {}
			return h.dmg + h.dps if trap else Turrets.tower_dps(s, pad)
		for step in [["grow", 10.0], ["grow", 100.0], ["lvl", 3.0]]:
			var a: float = at.call(step[0], step[1])
			var b: float = at.call(step[0], step[1] * 2.0)
			var c: float = at.call(step[0], step[1] * 3.0)
			ok("%s: the third %s %d adds no more than the second (%.1f, %.1f, %.1f)" % [name, step[0], step[1], a, b, c],
				c - b <= (b - a) * 1.001 + 0.001)
			on[step[0]] = 1.0
	for realm in Cards.REALMS.size():
		var early: float = Num.mob_hp(20.0, realm) / Num.mob_hp(10.0, realm)
		ok("enemies of realm %d grow by a part, not by an amount" % realm, early > 2.0 and near(Num.mob_hp(100.0, realm) / Num.mob_hp(90.0, realm), early))
	var s := bench()
	s.lately = [s.t, s.t + 2.0]
	s.t += Num.N.latelyS + 1.0
	Flow.due(s)
	ok("a card counts as played lately for a few seconds only", s.lately == [s.t - Num.N.latelyS + 1.0])


## Every level of every building, and of both its forms, does something the player is told about.
func levels() -> void:
	for card in cards():
		if not card.type in ["Turret", "Trap", "Monument"]: continue
		for form in [-1, 0, 1]:
			if form >= 0 and Evo.forms(card.name).is_empty(): continue
			var s := bench()
			var pad: int = free_site(s, card.name)
			if not ok("%s stands" % card.name, give(s, card.name, pad)): continue
			var on: Dictionary = J.nn(s.slots[pad], s.back[pad])
			on.lvl = Evo.at if form >= 0 else 1.0
			if form >= 0: Evo.evolve(s, pad, form)
			on = J.nn(s.slots[pad], s.back[pad])
			var none := []
			for n in range(int(on.lvl), 16):
				on.lvl = float(n)
				var gains := LevelUps.next(s, pad)
				if gains.is_empty() or gains.any(func(g): return g[1].length() > 8 or g[2].length() > 8): none.append(n)
			ok("%s gains something short to read with every level up to 15, not with %s" % [on.card.name, none], none.is_empty())


## A discount is for one card: nothing that comes again and again makes a whole hand cheaper.
func discounts() -> void:
	for what in ["a Surge", "Lock Keeper"]:
		var s := bench()
		s.affEl = "Water"
		if what == "Lock Keeper": give(s, what, free_site(s, what))
		s.hand = ["Trebuchet", "Leviathan Ballista", "Rain of Arrows"].map(func(n): return Fx.inst(s, n))
		if what == "a Surge": Mana.swell(s)
		else: Waves.on_each_wave(s)
		ok("%s makes one card cheaper" % what, s.hand.map(func(c): return c.disc) == [1.0, 0.0, 0.0])


## A siege of 30 minutes pays at least twice what three of 10 minutes pay, also when all of them skip the first 10.
func rewards() -> void:
	var s := bench()
	var steps: float = 600.0 / Num.of_realm("riseS", 0.0)  # the Danger of 10 minutes
	for what in [["XP", Hurt.kill_xp], ["Sparks", Hurt.kill_embers]]:
		var pay := func(tens: float) -> float:
			var sum := 0.0
			for w in int(steps * tens): sum += what[1].call(s, w + 1.0, false)
			return sum
		for skip in [0.0, 1.0]:
			var x: float = pay.call(3.0 + skip) / pay.call(1.0 + skip)
			ok("%s: 30 minutes pay %.1f times 10 minutes (%d skipped)" % [what[0], x, skip * 10.0], x >= 6.0)


# ---------- bosses ----------
## Bosses that can do nothing which another boss can't.
const PLAIN: Array[String] = []
const TRAITS := ["Swift", "Armoured", "Huge health", "No tricks"]  ## signs that are no power


func bosses() -> void:
	var on := {}
	var all := []
	for realm in Lane.BOSSES: for b in realm.values(): all.append(b.name)
	for name in all: for its in Words.boss(name).signs: on[its] = on.get(its, 0) + 1
	only("has no power of its own", all.filter(func(n): return Words.boss(n).signs.all(func(x): return on[x] > 1 or x in TRAITS)), PLAIN)


# ---------- a new realm ----------
## Everything that has one entry for each realm has one for each.
func shops() -> void:
	var m := Meta.new_meta()
	m.realms = float(Cards.REALMS.size())
	var heroes: Array = J.data("heroes.json")
	var sold := {}
	for h in heroes:
		ok("%s says something in the shop" % h.name, h.lines.get("shop", "") != "")
		var all := (Meta.stock(m, h.id) + Cards.of_hero(h.id)).map(func(c): return c.name)
		for n in h.get("sells", []): ok("%s can sell %s" % [h.name, n], all.count(n) == 1)
		for n in all: sold[n] = sold.get(n, []) + [h.name]
	for c in Cards.cards_in(m.realms) + Cards.CARDS.filter(func(x): return x.get("hero")):
		ok("one hero sells %s, not %s: a neutral card goes into \"sells\" in heroes.json" % [c.name, sold.get(c.name, [])], sold.get(c.name, []).size() == 1)


func realms() -> void:
	var n := Cards.REALMS.size()
	for list in [["Lane.BOSSES", Lane.BOSSES], ["Lane.REALM_BOSS", Lane.REALM_BOSS], ["RealmMap.MAPS", RealmMap.MAPS],
		["Ledger.REALM_IDS", Ledger.REALM_IDS], ["Meta.THEMES, the packs,", Meta.THEMES]]:
		ok("%s has an entry for each of the %d realms" % [list[0], n], list[1].size() == n)
	for k in Num.N: if Num.N[k] is Array: ok("Num.N.%s has a number for each realm" % k, Num.N[k].size() == n)
	for r in n:
		var id: String = Cards.REALMS[r]
		ok("%s is in collections.json" % id, J.data("collections.json").any(func(c): return c.id == id))
		ok("%s has 7 names for castles" % id, J.data("castles.json").filter(func(c): return c.collection == id).size() >= 7)
		ok("%s has a hero who joins there" % id, J.data("heroes.json").any(func(h): return h.get("collection") == id))
		ok("%s has 4 mini-bosses and a realm boss" % id, Lane.BOSSES[r].size() == 5 and Lane.BOSSES[r]["0"].name == Lane.REALM_BOSS[r])
		var foes_: Array = J.data("foes.json").filter(func(f): return int(f.realm) == r and not f.boss)
		ok("%s has the 4 basic enemies%s" % [id, " and one that is met only there" if r else ""], foes_.size() >= (5 if r else 4))
