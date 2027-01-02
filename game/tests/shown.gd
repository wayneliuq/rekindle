extends "res://tests/kit.gd"
## A card in the hand shows what playing it now does. Whatever raises it (Stoke, growth in the hand, a Recall, a rank, Temper), each number
## on the card is the one the battle then uses: every card is shown, played for real and compared.
##   -- list   prints what a Stoke makes of every text

const WAYS := { "nothing": {}, "Stoke 3×": { "stoke": 1.0 }, "Stoke 1.5×": { "blaze": 1.0 }, "both": { "stoke": 1.0, "blaze": 1.0 },
	"growth": { "rip": 4.0, "ripen": true }, "a Recall": { "boost": 1.5 }, "growth and Stoke": { "rip": 2.0, "ripen": true, "stoke": 1.0 } }


func go() -> void:
	Words.boot()
	if "list" in OS.get_cmdline_user_args(): return listed()
	quiet = true
	var all: Array = Cards.CARDS.filter(func(c): return not Fx.of(siege(), c.name).is_empty()).map(func(c): return c.name)
	ok("there are cards to look at (%d)" % all.size(), all.size() > 150)
	for name in all: for way in WAYS: power(name, way)
	for name in all: for way in WAYS: played(name, way)
	texts()
	marks()
	lately()
	dragged()
	levels()
	stones()
	ghosts()


func held(name: String, way: String) -> Dictionary:
	var s := bench({ "deck": ["Archer Loft", name] })
	s.mana = 10.0
	s.aff = 0.0
	var c := Fx.inst(s, name)
	for k in WAYS[way]:
		if k in ["stoke", "blaze"]: s[k] = WAYS[way][k]
		else: c[k] = WAYS[way][k]
	s.hand = [c]
	return s


## The power the numbers are made with is the one the card is charged with.
func power(name: String, way: String) -> void:
	var s := held(name, way)
	var c := Show.ready(s, s.hand[0])
	var shown: Dictionary = Imbue.read(c, func(): return Show.probe(s, name))
	var real: Dictionary = s.hand[0]
	CardPlay._charge(s, real, Piles.x_paid(s) if Fx.is_x(real) else Piles.cost_of(s, real))
	ok("%s with %s: power %s, shown %s" % [name, way, real.pow, shown.pow], near(shown.pow, real.pow, 0.001))
	ok("%s with %s: the same Stoke" % [name, way], shown.get("stoke") == real.get("stoke"))
	ok("%s with %s: a card nothing raises shows nothing" % [name, way], c.has("ready") == (Raised.why(s, c) != []) or not WAYS[way])


func chip(list: Array, icon: String) -> String:
	var one = J.find(list, func(c): return c.icon == icon)
	return one.t if one else ""


## Plays the card and compares what it did with its number chips.
func played(name: String, way: String) -> void:
	var s := held(name, way)
	var fx := Fx.of(s, name)
	var said := "%s with %s" % [name, way]
	s.mana = 99.0 if not Fx.is_x(s.hand[0]) else 10.0
	match fx.k:
		"turret", "fort":
			var chips := Words.chips(s, name, -1.0, Show.ready(s, s.hand[0]))
			var pads := empty_pads(s).filter(func(i): return Lane.fits(s, name, i))
			if not CardPlay.play(s, 0, float(pads[0])): return ok(said + " can be built", false)
			var on = s.slots[pads[0]] if fx.k == "turret" else s.back[pads[0]]
			if on.card.name != name: return
			var there := Words.chips(s, name, float(pads[0]))
			for icon in ["spell", "burn", "soak", "thorns", "chill", "drag"]:
				ok("%s: %s %s, shown %s" % [said, icon, chip(there, icon), chip(chips, icon)], chip(there, icon) == chip(chips, icon))
			if fx.k == "turret" and not (fx.get("perAff") or fx.get("affRate")):  # playing it gains Affinity
				ok("%s: %s DPS, shown %s" % [said, chip(there, "damage"), chip(chips, "damage")], chip(there, "damage") == chip(chips, "damage"))
		"equip":
			put(s, "Archer Loft")
			var again := held(name, way)
			s.hand = again.hand
			s.stoke = again.stoke
			s.blaze = again.blaze
			var pad: int = range(s.slots.size()).filter(func(i): return s.slots[i] != null)[0]
			var chips := Words.chips(s, name, -1.0, Show.ready(s, s.hand[0]))
			s.mana = 99.0
			if not CardPlay.play(s, 0, float(pad)): return ok(said + " can be put on", false)
			var q: Dictionary = s.slots[pad].equips[-1]
			var adds := Reach.equip_adds(fx, q.pow, q.get("stoke"))
			if adds.dmg: ok("%s: damage" % said, chip(chips, "damage") == "×%s" % snappedf(1.0 + adds.dmg, 0.01))
			for k in adds.on: if Raised.STACKS.has(k): ok("%s: %s" % [said, k], chip(chips, k) == J.s(adds.on[k]))
		"spell": _cast(s, fx, said)


func _cast(s: Dictionary, fx: Dictionary, said: String) -> void:
	if fx.get("reflex") or fx.get("fuse") or not (fx.get("all") or fx.get("front") or fx.get("toughest")): return
	var c: Dictionary = s.hand[0]
	var waits := { "stoke": s.stoke, "blaze": s.blaze }
	foes(s, range(12).map(func(i): return { "y": 40.0, "x": 0.5, "stay": 40.0, "id": 200.0 + i }))
	s.hand = [c]
	s.merge(waits, true)
	s.aff = 0.0
	s.fx.clear()
	var card := Show.ready(s, c)
	var chips := Words.chips(s, c.name, -1.0, card)
	var text := Raised.colored(Words.now_text(s, c.name, -1.0, card))
	if not CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0])): return
	var e: Dictionary = s.enemies[1] if not fx.get("toughest") else J.sort(s.enemies.duplicate(), func(a, b): return a.hp - b.hp)[0]
	if fx.get("dmg") and not (fx.get("perOther") or fx.get("perCast") or fx.get("burstOn") or fx.get("reaction")):
		var hit: float = s.fx.filter(func(x): return x.e == "hit" and x.get("id") == e.id).reduce(func(a, x): return a + x.dmg, 0.0)
		if hit: ok("%s: %s damage, shown %s" % [said, Look.short(hit), chip(chips, "spell")], Look.short(hit) == chip(chips, "spell"))
	for k in fx.get("on", {}):
		if not Raised.STACKS.has(k) or fx.on.size() > 1 and not fx.get("dmg") or fx.get("fever"): continue  # a Reaction uses stacks up
		var got := Hurt.stacks(s, e, k)
		if k == "chill" and not got: continue  # so much that the enemy froze at once
		ok("%s: %s %s, shown %s" % [said, k, J.s(got), chip(chips, k)], J.s(got) == chip(chips, k))
		if Fx.of(s, c.name).on.get(k) and "%s " % Raised.STACKS[k] in text:
			var find := RegEx.create_from_string("%s (\\[[^\\]]*\\])?%s\\b" % [Raised.STACKS[k], J.s(got)])
			ok("%s: the text says %s %s: %s" % [said, k, J.s(got), text], find.search(text) != null)


func text_of(name: String, way: String) -> String:
	var s := held(name, way)
	return Words.now_text(s, name, -1.0, Show.ready(s, s.hand[0])).replace(Raised.UP, "<").replace(Raised.END, ">")


## Every kind of number a text writes out.
func texts() -> void:
	for t in [["Firebolt", "Enemies: <450> damage, Burn <6>."],
			["Mana Well", "Every <18.2>s:"],
			["Phoenix Rite", "+<18> lives. All your turrets: heal <90>% of their health."],
			["Undertow", "Enemies: <240> damage, pulled back <45>% of the path."],
			["Last Supper", "All your turrets: a Shield of <300>% of their health.\nEnemies: on the last quarter of the path: <840> damage, Drag <6>."],
			["Stopped Clock", "Stun <6>s to all."],
			["Tuning Fork", "Attacks <45>% faster for each card you played in the last 10s."],
			["Sun Crystal", "+<150>% damage instead of +50%, thanks to Stoke 3×."],
			["Loose Screw", "+<225>% damage. Every 30s:"],
			["Bellows", "When played: +2 ◆."],
			["Inferno", "<120> damage to all for each ◆ spent, Burn <9>."],
			["Burn Line", "Crossing the line: Burn <12>."],
			["Spring Tide", "For 60s, as they walk in: Soak <6>, Drag <6>."],
			["Scout's Report", "Draw 2."],
			["Watch Fire", "Turrets and Traps in range: +<320>% damage."],
			["Fire Trench", "Enemies: Burn <"]]:
		var text := text_of(t[0], "Stoke 3×")
		ok("%s says \"%s\": %s" % [t[0], t[1], text], t[1] in text)
	for c in Cards.CARDS: ok("%s keeps its text without a Stoke" % c.name, not "<" in text_of(c.name, "nothing"))


## Raised numbers are marked, and burn only when a Stoke raised them; the pills say why.
func marks() -> void:
	var up := func(name: String, way: String) -> Array:
		var s := held(name, way)
		return Hand.shown(s.hand[0], s).chips.map(func(c): return c.get("up", ""))
	ok("a Stoke makes damage and Burn burn, not the range", up.call("Ember Count", "Stoke 3×") == ["hot", "", "hot"])
	ok("growth marks them", up.call("Cut and Lay", "growth") == ["", "up"])
	ok("nothing marks nothing", up.call("Ember Count", "nothing") == ["", "", ""])
	var s := held("Cut and Lay", "growth and Stoke")
	ok("the cost burns", Hand.shown(s.hand[0], s).look == "hot")
	var why := Raised.why(s, Show.ready(s, s.hand[0]))
	ok("the pills say why: %s" % [why], why == ["Stoke 3×", "Grown for 40s"])
	for w in why + ["1.5× stronger"]: ok("%s explains itself" % w, Words.meaning(w) != "")


## Cards played just before raise the spells that say so, and no other. The number on the card is the one that hits.
func lately() -> void:
	var says := "{40} damage to all, once more for each other card you played in the last %ss." % J.s(Num.N.latelyS)
	for c in Cards.CARDS:
		var fx := Fx.of(siege(), c.name)
		ok("%s says that it counts the cards before it" % c.name, fx.has("perLately") == (says in c.text))
	for t in [["Passing Bell", 3.0], ["Riptide", 1.0]]:
		var hits := []
		for before in [0, 2]:
			var s := bench({ "deck": ["Archer Loft", t[0]] })
			foes(s, range(3).map(func(i): return { "y": 40.0, "x": 0.5, "stay": 40.0, "id": 200.0 + i }))
			s.mana = 10.0
			s.aff = 0.0
			for i in before: s.lately.append(s.t)
			s.hand = [Fx.inst(s, t[0])]
			var card := Show.ready(s, s.hand[0])
			ok("%s after %d cards: a pill says so" % [t[0], before], Raised.why(s, card) == (["+200% for 2 cards"] if before and t[1] > 1.0 else []))
			var shown := chip(Words.chips(s, t[0], -1.0, card), "spell")
			s.fx.clear()
			ok("%s can be cast" % t[0], CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0])))
			var hit: float = s.fx.filter(func(x): return x.e == "hit" and x.get("id") == s.enemies[1].id)[0].dmg
			ok("%s after %d cards: %s damage, shown %s" % [t[0], before, Look.short(hit), shown], Look.short(hit) == shown)
			ok("  and counts for the next card", s.lately.size() == before + 1)
			hits.append(hit)
		ok("%s: %s times the damage after two cards" % [t[0], hits[1] / hits[0]], near(hits[1] / hits[0], t[1], 0.01))
	ok("the pill explains itself", Words.meaning("+200% for 2 cards") != "")
	thirds()
	for n in [[0, 1.0], [1, 2.0], [5, 3.0]]:
		var s := bench({ "deck": ["Archer Loft", "Pressure Gauge"] })
		s.mana = 1.0
		s.lately = range(n[0]).map(func(_i): return s.t)
		s.hand = [Fx.inst(s, "Pressure Gauge")]
		ok("Pressure Gauge after %d cards gives %s mana (%s)" % [n[0], n[1], s.mana], CardPlay.play(s, 0) and s.mana == n[1])


## Some spells pay out as the third card in a few seconds: not as the second, and not as the fourth.
func thirds() -> void:
	var gives := { "mana": "+1 ◆", "draw": "Draw 1" }
	var paying := Cards.CARDS.filter(func(c): return Fx.of(siege(), c.name).has("third"))
	ok("some spells pay out as the third card", not paying.is_empty())
	for c in paying:
		var what: String = Fx.of(siege(), c.name).third.keys()[0]
		ok("%s says so" % c.name, "If this is your third card in %ss: %s." % [J.s(Num.N.latelyS), gives[what]] in c.text)
		for before in 5:
			var s := bench({ "deck": ["Archer Loft", c.name] })
			foes(s, [{ "y": 40.0, "x": 0.5, "stay": 40.0 }])
			s.mana = 5.0
			s.firstSpellW = s.wave
			for i in before: s.lately.append(s.t)
			s.deck = [Fx.inst(s, "Archer Loft")]
			s.hand = [Fx.inst(s, c.name)]
			var card := Show.ready(s, s.hand[0])
			var marked := Words.chips(s, c.name, -1.0, card).filter(func(x): return x.get("up")).map(func(x): return x.icon)
			var left: float = s.mana - Piles.cost_of(s, s.hand[0])
			ok("%s after %d cards can be cast" % [c.name, before], CardPlay.play(s, 0, -1.0, Lane.ep(s, s.enemies[0])))
			ok("  pays out only as the third", (s.mana - left if what == "mana" else float(s.hand.size())) == (1.0 if before == 2 else 0.0))
			ok("  and the card in the hand shows that", Raised.why(s, card) == ([Raised.THIRD] if before == 2 else [])
				and marked == ([{ "mana": "mana", "draw": "cards" }[what]] if before == 2 else []))
	# a deck of nothing else, with the best cards for mana beside them, still comes to an end
	var names := paying.map(func(c): return c.name) + ["Pressure Gauge", "Tide Pool", "Rising Tide", "Hazard Pay", "Kindling"]
	var deck := (names + names + names).slice(0, 24)
	var s := bench({ "deck": deck, "ranks": { "Tide Pool": 3.0, "Pressure Gauge": 3.0, "Hazard Pay": 3.0, "Kindling": 3.0 }, "heroId": "vesper",
		"heroDeeds": 9999.0 })
	foes(s, [{ "y": 40.0, "x": 0.5, "stay": 40.0 }])
	s.deck = deck.map(func(n): return Fx.inst(s, n))
	s.hand = range(8).map(func(_i): return s.deck.pop_back())
	s.mana = 10.0
	var n := 0
	while n < 100 and range(s.hand.size()).any(func(i): return CardPlay.play(s, i, -1.0, Lane.ep(s, s.enemies[0]))): n += 1
	ok("cards that pay in cards and mana don't feed each other without end (%d at once)" % n, n > 4 and n < 30)
	ok("the pill of a third card explains itself", Words.meaning(Raised.THIRD) != "")


## What a drag says a drop would do is what the drop does.
func dragged() -> void:
	for name in ["Archer Loft", "Sun Crystal", "Loose Screw", "Tuning Fork"]: for way in WAYS:
		var s := held(name, way)
		var c: Dictionary = s.hand[0]
		var waits := { "stoke": s.stoke, "blaze": s.blaze }
		s.merge({ "stoke": 0.0, "blaze": 0.0 }, true)
		var pad := put(s, "Archer Loft")
		s.merge(waits, true)
		s.hand = [c]
		s.mana = 99.0
		var says = Imbue.read(Show.ready(s, c), func(): return Show.drop_preview(s, pad, name))
		ok("%s with %s can be dropped" % [name, way], CardPlay.play(s, 0, float(pad)))
		var dps: float = Show.pad_numbers(s, pad).dps
		ok("%s with %s: %s DPS, the drag says %s" % [name, way, dps, says.after], near(says.after, dps, 0.001))


func listed() -> void:
	for c in Cards.CARDS: if not Fx.of(siege(), c.name).is_empty(): print(c.name, " | ", text_of(c.name, "Stoke 3×"))


## A building's text says what it does at its level, the same as its page and what a card dragged onto it says; a new one's is as printed, but
## for an epic Trap, which starts at level 2.
func levels() -> void:
	for c in Cards.CARDS:
		var name: String = c.name
		if Fx.of(siege(), name).get("k") != "fort" or Evo.is_form(name): continue
		for rank in [1.0, 2.0, 3.0]:
			var s := bench({ "deck": ["Archer Loft"], "ranks": { name: rank } })
			var pad := put_best(s, name)
			if not ok("%s stands" % name, pad >= 0): continue
			var on: Dictionary = s.back[pad]
			var printed := RankText.ranked_text(name, c.text, rank)
			var says := func() -> String: return Words.now_text(s, name, pad)
			if not "{" in printed and on.lvl == 1.0:
				ok("%s at rank %s: a new one says what is printed:\n  %s\n  %s" % [name, rank, printed, says.call()], says.call() == printed)
			var new: String = says.call()
			var gave := LevelUps.gives(s, pad)
			on.lvl = 4.0
			var gives := LevelUps.gives(s, pad)
			for what in gives:
				if gives[what] == gave.get(what): continue
				var n: String = gives[what].trim_prefix("+")
				ok("%s at level 4 says %s %s: %s" % [name, what, n, says.call()], n in says.call() and new != says.call())
			ok("%s at level 4 no longer says what a level adds: %s" % [name, says.call()], not "each extra level" in says.call())
			for way in ["nothing", "Stoke 3×", "Stoke 1.5×"]:
				s.merge({ "stoke": 0.0, "blaze": 0.0 }, true)
				s.merge(WAYS[way], true)
				s.hand = [Fx.inst(s, name)]
				s.mana = 99.0
				var drag: Dictionary = Imbue.read(Show.ready(s, s.hand[0]), func(): return LevelUps.change(s, pad, name))
				if not ok("%s with %s is played" % [name, way], CardPlay.play(s, 0, float(pad))): continue
				var is_now := LevelUps.gives(s, pad)
				ok("%s with %s: the level the drag said" % [name, way], drag.level == on.lvl)
				for l in drag.lines: ok("%s with %s: %s is %s, the drag said %s" % [name, way, l[0], is_now[l[0]], l[2]], is_now[l[0]] == l[2])


## A card wears a stone for each rank it has, in the hand and everywhere else, and none when it has no higher rank to reach.
func stones() -> void:
	var s := siege()
	s.ranks = { "Water Cannon": 2.0, "Archer Loft": 3.0 }
	for it in [["Water Cannon", 2], ["Archer Loft", 3], ["Tide Bell", 1], ["Still Water", 0], ["Dead Stop", 0], ["Tripwire", 1]]:
		ok("%s has %d stones" % it, Words.stones(s, it[0]) == it[1] and Hand.shown(Fx.inst(s, it[0]), s).rank == it[1])
	for of in Evo.FORMS: for form in Evo.FORMS[of]:
		ok("%s has the stones of %s" % [form.name, of], Words.stones(s, form.name) == Words.stones(s, of))
	var can: Array = Cards.CARDS.filter(func(c): return not Evo.is_form(c.name) and (not c.get("token") or c.get("hero")))
	ok("every card that can be owned has a stone", can.all(func(c): return Words.stones(s, c.name) >= 1))
	var looks := range(1, CardFace.RANKS + 1).map(func(r): return RankEdge.of(r))
	ok("every rank has a border of its own", RankEdge.STEPS.size() >= CardFace.RANKS and looks.all(func(l): return looks.count(l) == 1))


## A card that Fades looks as if it were only half here, and no other card does, also when a face shows one card after the other.
func ghosts() -> void:
	var s := siege()
	var plain := Hand.shown(Fx.inst(s, "Monsoon"), s)
	var copy := Hand.shown(Fx.inst(s, "Monsoon").merged({ "fade": true }), s)
	var f := CardFace.new()
	var pale := func() -> bool: return f.material != null and f.material.shader.resource_path.ends_with("/ghost.gdshader") and f._foil is Ghost
	for it in [[plain, false], [copy, true], [plain, false]]:
		f.show_card(it[0])
		ok("Monsoon%s looks it" % (", which Fades," if it[1] else ""), it[0].ghost == it[1] and pale.call() == it[1])
	for n in Gifts.names():
		f.show_card(Hand.shown(Fx.inst(s, n), s))
		ok("%s Fades and looks it" % n, pale.call())
	f.burn(0.5)
	ok("it goes in mist, not in fire", pale.call())
	f.free()
