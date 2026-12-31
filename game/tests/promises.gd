extends "res://tests/kit.gd"
## What the texts of deeds, relics, heroes and cards promise is what the rules do, and what the data names, the rules know.

const RELIC_FOR := { "chain": ["Moat", "Spring Tide", "Tide Bell"], "locket": ["Fire Trench", "Steam Vent", "Ember Coil", "Burn Line"] }


func go() -> void:
	surges()
	offers()
	winding()
	cure()
	clock()
	later()
	useful()
	tempers()
	alone()
	words()
	named()
	relics()
	flasks()
	numbers()
	changes()
	bosses()
	payday()
	told()
	bot_burns()


func surges() -> void:
	for el in ["Water", "Fire"]:
		var s := bench()
		Mana.set_element(s, el)
		Mana.gain_affinity(s, 20.0)
		ok("2 %s Surges count for the deed" % el, s.led.get("perk", 0.0) == 2.0)
	var s := bench()
	Mana.set_element(s, "Earth")
	Mana.gain_affinity(s, 10.0)
	ok("an Earth Surge has a count of its own", not s.led.has("perk") and s.led.harvest == 1.0)


## Picks can wait together: what one of them offers, the next can't offer again, or the second would do nothing.
func offers() -> void:
	var relic := 0
	var temper := 0
	for seed_ in 40:
		var s := siege({ "seed": float(seed_ + 1), "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "cards": true, "noDraft": true,
			"heirs": Spoils.HEIR.keys().slice(0, 8), "pool": Cards.cards_in(1.0).map(func(c): return c.name), "owned": {} }]) })
		for k in 2: Spoils.offer_spoils(s, "hoard")
		var ids: Array = s.sp.picks.map(func(p): return p.offers.map(func(o): return o.id)).reduce(func(a, b): return a + b)
		if J.once(ids).size() != ids.size(): relic += 1
		s.sp.picks = []
		for k in 3: Spoils.offer_spoils(s, "boss", 10.0)
		var names := []
		for p in s.sp.picks: for o in p.offers: if o.t == "temper": names.append(o.name)
		if J.once(names).size() != names.size(): temper += 1
	ok("two waiting picks never offer the same relic (%d of 40 did)" % relic, relic == 0)
	ok("nor to Temper the same card (%d of 40 did)" % temper, temper == 0)


## Cold Snap freezes the last enemy near a Powder Store: the blast kills it, and nobody is left for the engine to pull.
func winding() -> void:
	var s := bench()
	Mana.set_element(s, "Water")
	var i := put_best(s, "Winding Engine")
	var p := trap(s, "Powder Store")
	s.aff = 6.0
	var e := standing(s, beside(s, p), 1, { "hp": 1.0, "max": 1.0 })
	s.slots[i].clock = 60.0
	s.snaps = 1.0
	Frost.tick(s, 0.05)
	ok("the blast killed the last enemy", e[0].dead)
	ok("and a Winding Engine with nothing to pull spends nothing", not s.led.has("delve"))


func cure() -> void:
	var s := led("linnet")
	var e := standing(s, 20.0, 1, { "boss": "Drownmother" })
	Heroes.tick(s, 0.05)
	ok("Kill or Cure gives Soak, Burn and Thorns 5", ["soak", "burn", "thorns"].all(func(k): return Hurt.stacks(s, e[0], k) >= 5.0))
	ok("and no Chill, which would freeze the boss and put out the Burn", Hurt.stacks(s, e[0], "chill") == 0.0 and not Frost.frozen(s, e[0]))


## A phone's clock can be wrong for a while. Time that was paid isn't paid again.
func clock() -> void:
	var hour := 3600000.0
	var now := 1.8e12
	var d := Dynasty.new_dynasty()
	d.bestCleared = 20.0
	d.lastSeen = now
	Dynasty.accrue(d, now + hour)
	var had: float = d.away.xp
	Dynasty.accrue(d, now - hour)
	Dynasty.accrue(d, now + hour)
	ok("a clock that goes back and forth earns nothing twice", d.away.xp == had)
	var cap := Meta.away_cap_h(d.meta)
	d.lastSeen = now + 9000.0 * hour
	Dynasty.accrue(d, now)
	ok("a clock that was a year ahead stops the income for a day at most", d.lastSeen <= now + cap * hour)
	Dynasty.accrue(d, now + (cap + 1.0) * hour)
	ok("and then it goes on", d.away.xp > had)


## Deeds for what this version doesn't have.
func later() -> void:
	var d := Dynasty.new_dynasty()
	Dynasty.skip_lessons(d)
	d.meta.realms = 4.0
	for id in ["birdwatch", "skip"]:
		ok("%s isn't shown while nothing counts for the deed" % Deeds.DEED[id].name, not Deeds.deed_visible(d, Deeds.DEED[id]))
		d.claim = [id + "#1"]
		ok("but a tier that was won is paid", Deeds.claim_deed(d, id + "#1").shards == 3.0)


## Relics and Tempers are offered only where they do something.
func useful() -> void:
	var s := bench({ "deck": ["Drowning Pull", "Rising Tide", "Pyre Engine", "Archer Loft"] })
	ok("no Undertow Chain for cards that need Drag and don't give any", not Spoils.works(s, "chain"))
	ok("no Ember Locket for cards that need Burn", not Spoils.works(s, "locket"))
	for relic in RELIC_FOR:
		for card in RELIC_FOR[relic]: ok("%s for %s" % [Spoils.HEIR[relic].name, card], Spoils.works(bench({ "deck": [card] }), relic))


## The rules decide which cards a Temper is offered for, and the screens show which numbers it changes. Both must mean the same cards.
func tempers() -> void:
	Words.boot()
	var wrong := []
	for name in Cards.CARDS.map(func(c): return c.name):
		for rank in [1.0, 2.0, 3.0]:
			var s := bench({ "ranks": { name: rank } })
			if Spoils.gains(s, name) == Words.tempers(s, name).is_empty(): wrong.append("%s %d" % [name, rank])
	ok("a Temper is offered for the cards whose numbers it changes %s" % [wrong.slice(0, 9)], wrong.is_empty())


func bot_burns() -> void:
	var s := bench({ "deck": ["Monsoon", "Tidal Volley", "Archer Loft", "Monsoon"] })
	s.hand = []
	s.deck = ["Tidal Volley", "Monsoon", "Scout's Report"].map(func(n): return Fx.inst(s, n))
	ok("autoplay burns the cheapest spell also beside one that costs X", Spoils.burn_choice(s) == "Scout's Report")


## The rules can be read and run without the screens.
func alone() -> void:
	var screens := RegEx.create_from_string("\\b(Look|Words|Art|Sound|Sheet|Play|Cloud|Store|Prefs)\\.")
	var by := files("res://rules", ".gd").filter(func(file): return screens.search(FileAccess.get_file_as_string(file)) != null)
	ok("no file of the rules names a screen %s" % [by], by.is_empty())


# ---------- what the data names, the rules know ----------

## The rules as text, without the tables of the cards: where a word is read.
func _rules() -> String:
	return "".join(files("res://rules", ".gd").filter(func(f): return not f.get_file() in ["cards.gd", "evo.gd"]).map(FileAccess.get_file_as_string))


func _collect(fx: Variant, into: Dictionary) -> void:
	if fx is Dictionary: for word in fx: into[word] = true
	if fx is Dictionary or fx is Array: for part in (fx.values() if fx is Dictionary else fx): _collect(part, into)


func words() -> void:
	var known := {}
	for group in J.data("effect_words.json").values(): known.merge(group)
	var used := {}
	for ranks in Cards.RANKED.values() + Fire.cards.values(): _collect(ranks, used)
	var strange := used.keys().filter(func(w): return not known.has(w))
	ok("every word of a card's effect is in data/effect_words.json %s" % [strange], strange.is_empty())
	var text := _rules()
	var idle := known.keys().filter(func(w): return RegEx.create_from_string("[.\"]%s\\b" % w).search(text) == null)
	ok("and the rules read every one of them %s" % [idle], idle.is_empty())
	var extra := known.keys().filter(func(w): return not used.has(w))
	ok("and cards use every one %s" % [extra], extra.is_empty())


## Skills, mutations and Omens are looked up by name, so a name the rules don't have does nothing, without a word.
func named() -> void:
	var text := _rules()
	var unknown := func(names: Array) -> Array: return names.filter(func(n): return not text.contains('"%s"' % n))
	for part in [["skills", Meta.SKILL.keys()], ["mutations", Dynasty.BLOODLINES.map(func(b): return b.name)], ["Omens", Omens.ORDER],
			["research projects", Meta.PROJECTS.filter(func(p): return not p.get("lever")).map(func(p): return p.name)]]:
		var no: Array = unknown.call(part[1])
		ok("the rules know all %d %s %s" % [part[1].size(), part[0], no], no.is_empty())
	var levers := Meta.PROJECTS.filter(func(p): return p.get("lever") and not Effects.no_eff().has(p.lever))
	ok("every research project with a lever moves one there is", levers.is_empty())
	ok("every Omen has a name and says what it does", Omens.NAME.keys() == Omens.ORDER and Omens.SAY.keys() == Omens.ORDER)
	for id in Effects.PERKS: ok("the perk %s changes something" % id, Effects.effects_of([id]) != Effects.no_eff())
	var perks := []
	for x in Deeds.ALL_DEEDS: for r in x.reward: if r.get("perk"): perks.append(r.perk)
	ok("deeds give every perk there is, and no other", perks.size() == Effects.PERKS.size() and perks.all(func(p): return Effects.PERKS.has(p)))


func relics() -> void:
	for h in Spoils.HEIRLOOMS:
		var e := Effects.no_eff()
		Spoils.put_on(e, h.id)
		ok("%s has a text and changes something" % h.name, h.text != "" and e != Effects.no_eff())
	ok("and a word for the relics it is fused with", Spoils.HEIRLOOMS.all(func(h): return Imbue.NAMES.has(h.id)))


func flasks() -> void:
	for f in Spoils.FLASKS:
		var s := bench({ "hero": true, "deck": Cards.STARTER_DECK.duplicate() })
		crowd(s, [{ "y": 50.0 }])
		s.mana = 0.0
		s.hand = []
		s.fort.hp = 1.0
		s.hero.hp = 1.0
		s.sp.flasks = [f.id]
		var state := func() -> String:
			return J.json([s.mana, s.hand.size(), s.fort.hp, s.hero.hp, s.enemies[0].st, s.sp.freeNext, s.sp.rallyUntil, s.stoke])
		var before: String = state.call()
		ok("%s does something" % f.name, Spoils.use_flask(s, 0.0) and state.call() != before)


## Numbers in texts against the numbers the rules use.
func numbers() -> void:
	var pct := func(x: float) -> String: return "%d%%" % roundi(x * 100.0)
	var pages := {}
	for h in J.data("heroes.json"): pages[h.id] = " ".join(h.kit.values() + h.skills.map(func(k): return "%s: %s" % [k.name, k.text]))
	for id in pages: ok("%s's page has the right pace of mana" % id, pages[id].contains("1 every %ds" % Heroes.MANA[id]))
	_says(pages, {
		"garrow": ["charge on the road every %ss, up to %d" % [J.s(Heroes.SWING.garrow), HeroFights.CHARGES]],
		"vesper": ["Tolls every %ss" % J.s(Heroes.SWING.vesper), "for %s damage" % pct.call(HeroFights.ECHO)],
		"pell": ["Gets up %ss after" % J.s(HeroFights.UP_AGAIN), "costs you %s life" % J.s(Hurt.lives(HeroFights.FALL_COST))],
		"tallow": ["fires %s faster" % pct.call(HeroFights.MOORED - 1.0), "Holds up to %d enemies" % Heroes.HOLDS.tallow],
		"brask": ["deal +%s damage to" % pct.call(HeroFights.SPOT - 1.0), "up to %d enemies around" % HeroFights.SHARDS],
		"odile": ["at %s strength" % pct.call(Landless.COPY), "at %s strength" % pct.call(Landless.TIGHT),
			"twice as fast for %ss" % J.s(Landless.KEYED), "full strength for %ss" % J.s(Landless.MIDNIGHT)],
		"marl": ["Heals %s each second" % pct.call(Landless.MEND)],
		"linnet": ["a flask every %ss" % J.s(Heroes.SWING.linnet), "Chill for ice"],
		"wren": ["every %ss" % J.s(Heroes.SWING.wren), "takes %s more damage" % pct.call(Landless.PREY - 1.0)],
		"edda": ["%s faster, up to %s" % [pct.call(Landless.BEAT), pct.call(Landless.LOUD)],
			"%s faster instead of 5%%, up to %s" % [pct.call(Landless.QUICK), pct.call(Landless.LOUDER)], "fast for %ss" % J.s(Landless.ROLL)],
		"halla": ["Every %ss, Halla freezes" % J.s(Coldharrow.CUT), "frozen %ss longer" % J.s(Coldharrow.THICK),
			"loses %s health. At most once every %ss" % [pct.call(Coldharrow.CHIP), J.s(Coldharrow.BREATH)], "loses %s health." % pct.call(Coldharrow.DEEP)] })
	_says(Omens.SAY, {
		"helping": ["Every 2nd enemy", "with %s of" % pct.call(Omens.REST_HP)],
		"chairs": ["Every %ss" % J.s(Omens.CHAIRS_EVERY * Num.N.roundS), "stunned for %ss" % J.s(Omens.BREATH)],
		"feet": ["%s faster" % pct.call(Omens.HURRY - 1.0), "backwards for %ss every %ss" % [J.s(Omens.FEET_FOR), J.s(Omens.FEET_EVERY)]],
		"toy": ["%s more damage" % pct.call(Omens.TOY - 1.0), "%s less damage" % pct.call(1.0 - Omens.SULK)],
		"sneak": ["%s× health" % J.s(Omens.GRAND)],
		"variety": ["and %s more" % J.s(Omens.SAME), "%s more but weaker" % pct.call(Num.N.crowdMobs - 1.0)],
		"twins": ["deal %s less" % pct.call(1.0 - Omens.SHARED)],
		"smith": ["deal %s less" % pct.call(1.0 - Omens.BARE)],
		"star": ["deal %s less" % pct.call(1.0 - Omens.EXTRAS)] })
	ok("what all Omens do", Omens.ALWAYS == "Enemies have %s more health, deal %s more damage and give %s more XP." % [pct.call(Omens.TOUGH - 1.0),
		pct.call(Omens.TOUGH - 1.0), pct.call(Omens.LEARNED - 1.0)])



## What the page of a boss says is what the boss does.
func bosses() -> void:
	var pct := func(x: float) -> String: return "%s%%" % J.s(J.rnd(x * 100.0))
	var says := {}
	for f in Deeds.FOES: if f.boss: says[f.name] = f.trait
	var walk := func(boss: String) -> String: return "walks %s slower" % pct.call(1.0 - 3.0 / Lane.turns(boss))
	_says(says, {
		"Skerrow": ["stays for %ss" % J.s(Vaelbrine.FOG_S)],
		"Barnacus": [walk.call("Barnacus")],
		"Hullgrim": ["turret %ss later" % J.s(Vaelbrine.HAUL), "Hullgrim for %ss" % J.s(Vaelbrine.FALL_S)],
		"Drownmother": ["stunned for %ss" % J.s(Vaelbrine.FLOOD_S), "last %d enemies" % Vaelbrine.CALLS, "with %s of" % pct.call(Vaelbrine.RISEN)],
		"Sirocco": ["stunned for %ss" % J.s(Vulkrave.SAND_S), "Sirocco for %ss" % J.s(Bosses.LIES)],
		"Shardmaw": ["%d chunks" % Vulkrave.CHUNKS],
		"Vitrex": ["mirror for %ss" % J.s(Vulkrave.MIRROR_S), "fired %s" % pct.call(Vulkrave.STING), "every %ss" % J.s(Vulkrave.STING_S),
			"After %s broken" % J.s(Vulkrave.CRACKS)],
		"Sirocco's Pack": ["who loses %s" % pct.call(Vulkrave.BITE), "turret loses %s" % pct.call(Vulkrave.GNAW)],
		"Solmara": ["within %ss" % J.s(Vulkrave.HOT_S), "stunned for %ss" % J.s(Vulkrave.LIT_S)],
		"The Yoke": ["loses %s of its" % pct.call(Thornmarch.TOSSED), "stunned for %ss" % J.s(Thornmarch.DAZED), "ox for %ss" % J.s(Bosses.LIES)],
		"The Hayward": ["up to %d hedges" % Thornmarch.HEDGES, "heals %s" % pct.call(Thornmarch.MENDS), "for %ss" % J.s(Thornmarch.SHELL_S),
			"loses %s" % pct.call(Thornmarch.PRICK), "every %ss" % J.s(Thornmarch.PRICK_S)],
		"The Cage": ["with %s of" % pct.call(Pit.PASSENGER), "hero in for %ss" % J.s(Pit.LOCKED_S)],
		"The Drift": [walk.call("The Drift"), "stunned for %ss" % J.s(Pit.SNOW_S), "loses %s" % pct.call(Pit.FALLS)],
		"Auger": ["up to %d shafts" % Pit.SHAFTS, "take %s of" % pct.call(Pit.DOES.Auger.drill.heavy), "Auger for %ss" % J.s(Pit.JAM)],
		"The Day Shift": ["after %ss" % J.s(Coldharrow.PULLED), "with %s of" % pct.call(Coldharrow.UP_WITH)],
		"The Pitreeve": ["within %ss" % J.s(Pit.DOES["The Pitreeve"].two.wind), "turrets for %ss" % J.s(Pit.STOPS_S)] })


## Payday says what mana comes in this siege, and that is what comes.
func payday() -> void:
	var s := bench()
	ok("Payday: %s" % Omens.says(s, "payday"), Omens.says(s, "payday")
		== "9 mana is added every 40s, instead of 1 mana every 5s. Your maximum mana is doubled from 5 to 10.")
	var quick := bench({ "skills": { "Wellspring": 1.0 }, "omen": "payday" })
	ok("Payday with a skill, under way: %s" % Omens.says(quick, "payday"), Omens.says(quick, "payday")
		== "11 mana is added every 40s, instead of 1 mana every 4s. Your maximum mana is doubled from 5 to 10.")


## <banner> in the text of a form or a bargain is a word of its effect, and the evolution changes that word.
func told() -> void:
	var tag := RegEx.create_from_string("<([^>]*?)( was)?>")
	var n := 0
	for name in Evo.FORMS:
		for form in Evo.FORMS[name]: n += _tags(tag, form.name, form.say)
		for deal in DealList.OF[name]: n += _tags(tag, Evo.deal_name(name, deal), "%s %s" % [deal.say, deal.but])
	ok("there were some (%d)" % n, n > 20)


func _tags(tag: RegEx, name: String, text: String) -> int:
	var all := tag.search_all(text)
	for m in all:
		for rank in [1.0, 2.0, 3.0]:
			var now := Evo.told("<%s>" % m.get_string(1), name, rank)
			var was := Evo.told("<%s was>" % m.get_string(1), name, rank)
			ok("%s, rank %s: %s goes from %s to %s" % [name, rank, m.get_string(1), was, now], now != was and was.to_float() > 0.0 and now.to_float() > 0.0)
	return all.size()


func _says(texts: Dictionary, parts: Dictionary) -> void:
	for id in parts: for part in parts[id]: ok("%s: \"%s\"" % [id, part], texts[id].contains(part))


## Every number a relic or an evolved card names is one it changes: as it is, as a share, as a change by a share, in half seconds of Stun, or
## times the power of Traps. "1" is left out: words like "+1 more" say no number of the rules.
func changes() -> void:
	var number := RegEx.create_from_string("\\d+(\\.\\d+)?")
	var live := RegEx.create_from_string("\\{[^}]*\\}|<[^>]*>")  # the game puts these in
	var wrong := func(text: String, now: Array) -> Array:
		return number.search_all(live.sub(text, "", true)).map(func(m): return m.get_string().to_float()).filter(func(n):
			return n != 0.0 and n != 1.0 and n != Num.N.roundS and not now.any(func(v): return [v, v * Num.N.roundS, v * Num.N.roundS / 60.0, v / 2.0, v * 100.0, absf(v - 1.0) * 100.0, v * Num.N.fortPow * 100.0].any(near.bind(n, 0.005))))
	var no := Effects.no_eff()
	for h in Spoils.HEIRLOOMS:
		var e := Effects.no_eff()
		Spoils.put_on(e, h.id)
		var now := [Num.N.swellEvery, Trophies.ASTRAY, Trophies.CHAINED, Trophies.SNOWED, float(Trophies.PACK)]
		for k in e: if e[k] is float and e[k] != no[k]: now.append_array([e[k], e[k] * Num.N.undertowPer])
		var off: Array = wrong.call(h.text + " " + J.nn(h.get("down"), ""), now)
		ok("%s names its own numbers %s" % [h.name, off], off.is_empty())
	var forms := []
	for name in Evo.FORMS:
		for form in Evo.FORMS[name]:
			var now := [Num.N.undertowPer, Cards.FX[name].get("evoEvery", 1.0)]
			if form.get("set", {}).has("quarry"): now.append(Hurt.lives(form.set.quarry * Num.N.fortPow))
			if form.get("set", {}).has("wall"): now.append(Hurt.lives(form.set.wall * Num.N.wallLives * Num.N.fortPow))
			if form.get("set", {}).has("regen"): now.append(1.0 / (form.set.regen * Traps.REGEN_LIVES))
			if form.get("set", {}).get("hit") == "bigsplash": now.append(snappedf(Num.N.bigSplash / Num.N.splash, 0.1))
			_floats([form.get("set"), form.get("mul"), form.get("add"), form.get("plus")], now)
			if form.get("set", {}).has("evoOn") and form.set.evoOn.has("stun"): now.append(form.set.evoOn.stun / 2.0)
			if form.get("set", {}).has("signalPyre"): now.append(1.5)  # half a Stoke, in Mana
			if form.get("set", {}).has("fallOn"): now.append(60.0)  # seconds, in Hurt
			var off: Array = wrong.call(form.say, now)
			if off: forms.append("%s %s" % [form.name, off])
	for name in DealList.OF:
		for deal in DealList.OF[name]:
			var now := [Num.N.lives / 2.0, Num.N.trapEvery, Num.N.swellEvery, 1.0,
				Num.N.roundS * Cards.FX[name].get("evoEvery", 1.0), Cards.FX[name].get("titheS", 1.0)]
			_floats([deal.get("set"), deal.get("mul"), deal.get("add"), deal.get("plus")], now)
			for v in now.duplicate(): now.append(1.0 / v if v else 0.0)
			var off: Array = wrong.call("%s %s" % [deal.say, deal.but], now)
			if off: forms.append("%s %s" % [deal.name, off])
	ok("evolved cards name their own numbers %s" % [forms], forms.is_empty())


func _floats(x: Variant, into: Array) -> void:
	if x is float: into.append(x)
	elif x is Dictionary: for v in x.values(): _floats(v, into)
	elif x is Array: for v in x: _floats(v, into)
