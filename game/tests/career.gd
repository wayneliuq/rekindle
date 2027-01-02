extends "res://tests/kit.gd"
## What lasts from castle to castle: purchases, the end of a siege, a new life, and saves that are damaged or come from a newer version.

const HOUR := 3600000.0
const NOW := 1.8e12


func go() -> void:
	true_times()
	purchases()
	packs()
	research()
	fall()
	new_life()
	paid_once()
	decks()
	deeds()
	birds()
	saves()


func rich() -> Dictionary:
	var d := Dynasty.new_dynasty()
	Dynasty.skip_lessons(d)
	d.sieges = 5.0
	d.level = 30.0
	d.embers = 100000.0
	d.meta.shards = 1000.0
	d.meta.realms = 2.0
	d.meta.emberEarned = 5000.0
	Meta.refresh_offer(d.meta, NOW)
	return d


## A siege of this castle that has already earned something.
func fought(d: Dictionary, wave := 12.0) -> Dictionary:
	var s := siege({ "seed": 7.0, "level": d.level, "hero": true, "realm": d.realm, "spoils": Spoils.spoil_cfg(d) })
	s.wave = wave
	s.danger = wave
	s.xp = 5000.0
	s.embers = 400.0
	s.sp.calls = 5.0
	return s


## Every purchase takes its whole price and gives the whole thing, or changes nothing at all.
func purchases() -> void:
	var skill: String = Meta.TIERS[0].skills[0].name
	var card: String = Cards.STARTER_DECK[0]
	for it in [
		["a card of today's offer", func(d): return Meta.buy_offer(d, 0), func(m): return m.offer.cards[0].price],
		["a rank", func(d): return Meta.rank_up(d, card), func(_m): return Meta.rank_cost(card, 2.0).embers],
		["a hero", func(d): return Meta.hire(d, Meta.for_sale()[0].id), func(_m): return Meta.HERO_PRICE],
		["a pack", func(d): return Meta.open_packs(d, "rising-tide", 1.0, NOW) != [], func(_m): return Meta.pack_price(_m)],
		["ten packs", func(d): return Meta.open_packs(d, "firebreak", 10.0, NOW) != [], func(_m): return Meta.pack_price(_m, 10.0)],
		["a reset", func(d): return Meta.respec(d), func(m): return Meta.respec_price(m)],
		["finishing research", func(d): return Meta.rush(d, NOW), func(m): return Meta.rush_price(m)]]:
		var d := rich()
		d.meta.freeRespec = false
		Meta.learn(d.meta, d.level, skill)
		Meta.start_research(d.meta, "Quick Study", NOW, func(_p): return true)
		var price: float = it[2].call(d.meta)
		d.embers = price - 1.0
		var before := J.json(d)
		ok("%s costs something" % it[0], price > 0.0)
		ok("%s: 1 Spark short changes nothing" % it[0], not it[1].call(d) and J.json(d) == before)
		d.embers = price
		ok("%s for exactly the price" % it[0], it[1].call(d) and d.embers == 0.0 and J.json(d) != before)
	var d := rich()
	d.meta.shards = 3.0
	var before := J.json(d)
	ok("too few Shards for a rank changes nothing", not Meta.rank_up(d, card) and J.json(d) == before)
	Meta.buy_offer(d, 0)
	before = J.json(d)
	ok("a card of the offer sells once", not Meta.buy_offer(d, 0) and J.json(d) == before)
	ok("a rank needs the card", not Meta.rank_up(rich(), Cards.CARDS.filter(func(c): return c.collection == "vulkrave")[0].name))
	Meta.learn(d.meta, d.level, skill)
	var later := Meta.later_respec_price(d.meta)
	ok("the first reset is free", Meta.respec_price(d.meta) == 0.0 and Meta.respec(d) and d.meta.skills.is_empty())
	ok("the next costs what was said", Meta.respec_price(d.meta) == later and later == Meta.RESPEC_PRICE)
	Meta.learn(d.meta, d.level, skill)
	later = Meta.later_respec_price(d.meta)
	Meta.respec(d)
	ok("and the one after that too", Meta.respec_price(d.meta) == later and later == 2.0 * Meta.RESPEC_PRICE)
	shops()
	Dynasty.full = false
	Meta.hire(d, Meta.for_sale()[0].id)
	before = J.json(d)
	ok("a second hero waits for the full game", not Meta.hire(d, Meta.for_sale()[1].id) and J.json(d) == before)
	Dynasty.full = true


## What heroes sell for Shards.
func shops() -> void:
	var d := rich()
	var own: String = Cards.of_hero("garrow")[0].name
	d.meta.shards = 5000.0
	var before := J.json(d)
	ok("a hero who isn't with you sells nothing", not Meta.buy_from(d, "garrow", "Spike Pit") and not Meta.buy_set(d, "garrow")
		and J.json(d) == before)
	Meta.hire(d, "garrow")
	ok("a hero brings one of each card, and comes once", Meta.owned(d.meta, own) == 1.0 and not Meta.hire(d, "garrow"))
	d.meta.owned["Spike Pit"] = 1.0
	var sparks: float = d.embers
	for it in [["a card", Meta.buy_from.bind(d, "garrow", "Spike Pit"), Meta.shard_price(d.meta, "Spike Pit"), "Spike Pit"],
		["a set", Meta.buy_set.bind(d, "garrow"), Meta.set_price(d.meta, "garrow"), own]]:
		d.meta.shards = it[2] - 1.0
		before = J.json(d)
		ok("%s: 1 Shard short changes nothing" % it[0], not it[1].call() and J.json(d) == before)
		d.meta.shards += 1.0
		ok("%s for exactly the price, and no Sparks" % it[0], it[1].call() and d.meta.shards == 0.0 and d.embers == sparks
			and Meta.owned(d.meta, it[3]) == 2.0)
		d.meta.shards = 5000.0
		it[1].call()
		before = J.json(d)
		ok("%s: never a fourth copy" % it[0], Meta.owned(d.meta, it[3]) == 3.0 and not it[1].call() and J.json(d) == before)
	var fresh := Meta.new_meta()
	for h in Meta.for_sale():
		var price := Meta.set_price(fresh, h.id)
		ok("the set of %s costs %s, half of its cards, owned or not" % [h.name, J.s(price)], price >= 600.0 and price <= 750.0)
		Meta.buy_hero(fresh, h.id)
		ok("and the same for the next one", Meta.set_price(fresh, h.id) == price)
	fresh.owned[own] = 3.0
	ok("a card that is complete costs nothing in a set", Meta.set_price(fresh, "garrow") == 600.0 - Meta.copy_price(own) * 0.5)
	ok("a hero's own cards aren't sold one by one", not Meta.buy_from(d, "vesper", "Bell Rope")
		and not Meta.stock(d.meta, "garrow").any(func(c): return c.name == own))
	for it in [["Spike Pit", 1200.0, 300.0], ["Archer Loft", 800.0, 200.0], ["Royal Banner", 2000.0, 500.0], ["The Warwolf", 4000.0, 1000.0]]:
		d.meta.owned.erase(it[0])
		ok("the first copy of %s costs %s, the next %s" % it, Meta.shard_price(d.meta, it[0]) == it[1])
		d.meta.owned[it[0]] = 1.0
		ok("the next copy of %s" % it[0], Meta.shard_price(d.meta, it[0]) == it[2])
	ok("only what the hero sells", not Meta.buy_from(d, "garrow", "Royal Banner") and not Meta.buy_from(d, "garrow", "no such card"))
	ok("nothing from a realm that isn't open", not Meta.buy_from(d, "nye", "Bramble Post")
		and not Meta.stock(d.meta, "odile").any(func(c): return c.name == "Crown Gear"))


func packs() -> void:
	var d := rich()
	ok("no pack of a closed realm", Meta.open_packs(d, "deep-seam", 1.0, NOW) == [] and d.embers == 100000.0)
	d.meta.freePack = true
	d.meta.wonPacks = 3.0
	d.meta.rarePacks = 1.0
	ok("the gift comes alone", Meta.open_packs(d, "rising-tide", 10.0, NOW).size() == 4 and d.meta.wonPacks == 3.0 and not d.meta.freePack)
	var got := Meta.open_packs(d, "rising-tide", 10.0, NOW)
	ok("then only as many as were won", got.size() == 12 and d.meta.wonPacks == 0.0 and d.embers == 100000.0)
	ok("one of them with the sure Rare", got.slice(0, 4).any(func(x): return Cards.CARD[x.name].rarity == "Rare") and d.meta.rarePacks == 0.0)


func research() -> void:
	var d := rich()
	Meta.start_research(d.meta, "Quick Study", NOW + HOUR, func(_p): return true)
	var time := Meta.job_time(d.meta)
	Meta.tick_research(d.meta, NOW)
	ok("a clock that was an hour ahead costs no time", d.meta.job.ends == NOW + time)
	d.meta.bloodlines.append("Pleomane's Notes")
	ok("a mutation doesn't change how long the running project takes", Meta.job_time(d.meta) == time and Meta.research_time(d.meta, "Quick Study") < time)
	d.meta.job.erase("time")
	d.meta.bloodlines.clear()
	ok("a project from before the save knew", Meta.job_time(d.meta) == time and Meta.tick_research(d.meta, NOW + time) == "Quick Study")


## What a page says before a castle is left is what then happens.
func fall() -> void:
	for boss in [false, true]:
		var d := rich()
		d.meta.realms = 1.0
		d.realmBest = [50.0]
		var s := fought(d, 50.0)
		if boss: s.bossKills.append(Lane.REALM_BOSS[0])
		var before := [J.json(d), SiegeSave.write(s)]
		var said := Dynasty.after_siege(d, s)
		ok("looking ahead changes nothing", J.json(d) == before[0] and SiegeSave.write(s) == before[1])
		Dynasty.end_siege(d, s, s.r.start)
		ok("the page before leaving is right%s" % (", with the realm boss beaten" if boss else ""), J.json(said) == J.json(d))
		ok("the next castle's first wave", Dynasty.ahead_wave(d) == 1.0 if boss else Dynasty.ahead_wave(d) > 20.0)


func new_life() -> void:
	var d := rich()
	d.level = Meta.level_cap(d.meta)
	d.meta.realms = 1.0
	d.away = { "xp": 1e7, "embers": 70.0, "mins": 60.0, "research": [] }
	var s := fought(d, 50.0)
	s.bossKills.append(Lane.REALM_BOSS[0])
	s.sp.shards = 9.0
	var had: Array = [d.embers, d.meta.shards]
	var said := Dynasty.after_siege(d, s)
	Dynasty.settle(said)
	Dynasty.settle(d, s)
	var boost := Dynasty.rebirth_boost(d)
	ok("the page before a new life is right", Dynasty.rebirth_boost(said) == boost)
	Dynasty.reincarnate(d, null, NOW)
	ok("a new life in the middle of a siege keeps its Sparks and Shards", d.embers >= had[0] + 470.0 and d.meta.shards >= had[1] + 9.0)
	ok("and the realm and packs of its boss", d.meta.realms == 2.0 and d.meta.wonPacks == Meta.BOSS_PACKS)
	ok("income that waited belongs to the old life", d.away == null and d.level == 0.0 and d.xp == 0.0 and d.bloodXp == boost.xp)


func paid_once() -> void:
	var d := rich()
	var s := fought(d)
	Dynasty.number(d, s)
	var file := SiegeSave.write(s)
	Dynasty.end_siege(d, s, 1.0)
	var before := J.json(d)
	var again: Dictionary = SiegeSave.read(file)
	ok("a siege that was paid is known", Dynasty.was_paid(d, again))
	var end := Dynasty.end_siege(d, again, 1.0)
	ok("and pays nothing more", J.json(d) == before and end.xp == 0.0)
	ok("a siege from before they had numbers pays", Dynasty.end_siege(d, fought(d), 1.0).xp > 0.0)


func decks() -> void:
	var d := rich()
	Decks.double(d)
	Decks.pick(d, 0)
	Decks.take(d, Decks.open(d).cards[0])
	Decks.pick(d, 1)
	ok("the second deck is in play", d.meta.deckGo == 1.0)
	Decks.drop(d)
	ok("once it is deleted none is marked, and its cards still go to the next castle", d.meta.deckGo == -1.0 and d.meta.deck.size() == Meta.DECK_SIZE)
	ok("also after a save", Dynasty.load_dynasty(J.json(d)).meta.deckGo == -1.0)
	Decks.add(d, d.meta.deck.filter(func(n): return Decks.left(d, n, 1) > 0)[0])
	Decks.touch(d)
	ok("a finished deck is in play again", d.meta.deckGo == 0.0)


func deeds() -> void:
	for b in Lane.REALM_BOSS: ok("the first win over %s pays 20 Shards" % b, Deeds.pays("foe:%s#1" % b).shards == 20.0)
	ok("other bosses 5", Deeds.FOES.filter(func(f): return f.boss and not Lane.REALM_BOSS.has(f.id)).all(func(f): return Deeds.pays("foe:%s#1" % f.id).shards == 5.0))
	var d := rich()
	d.claim = ["line#1", "of-tomorrow#2"]
	ok("a deed of a newer version isn't offered", Deeds.waiting(d) == ["line#1"] and Deeds.claim_deed(d, "of-tomorrow#2") == null)
	ok("and still waits in the save", Dynasty.load_dynasty(J.json(d)).claim.has("of-tomorrow#2"))
	d.perks = ["of-tomorrow"]
	d.foeSense = ["of-tomorrow"]
	ok("its perk does nothing here", Deeds.chronicle_effects(d).startMana == 0.0)
	var counted := {}  # every word near a call that counts; one that ends with ":" is the beginning of many
	var word := RegEx.create_from_string('"([^"]+)"')
	for f in DirAccess.get_files_at("res://rules"):
		if not f.ends_with(".gd"): continue
		var lines := FileAccess.get_file_as_string("res://rules/" + f).split("\n")
		for i in lines.size():
			if lines[i].contains("Ledger.") or lines[i].contains(".led["): for m in word.search_all(lines[maxi(0, i - 1)] + lines[i]): counted[m.get_string(1)] = true
	for x in Deeds.DEEDS:
		var key: String = x.cond.get("key", "")
		if not key or x.get("later"): continue
		ok("%s counts something" % x.name, counted.has(key) or counted.has(key.get_slice(":", 0) + ":"))


## Omen birds are for later: they are not offered, and saves that know them go on.
func birds() -> void:
	var d := rich()
	d.meta.realms = 4.0
	var deed: Dictionary = Deeds.DEED.birdwatch
	ok("no Omen birds", not Unlocks.is_open(d, "birds") and not Spoils.spoil_cfg(d).get("birds")
		and not Unlocks.UNLOCKS.any(func(u): return u.id == "birds"))
	ok("no Birdwatcher", not Deeds.deed_visible(d, deed))
	d.led.life.bird = 40.0
	d.deeds.birdwatch = 1.0
	d.claim.append("birdwatch#1")
	d = Dynasty.load_dynasty(J.json(d))
	ok("an old save with progress on the deed goes on", Deeds.check_deeds(d).all(func(k): return not k.begins_with("birdwatch")) and d.deeds.birdwatch == 1.0)
	ok("and what it had won is paid", Deeds.claim_deed(d, "birdwatch#1").shards > 0.0)
	var s := fought(d)
	s.sp.cfg.birds = true
	s.sp.bird = { "at": s.t, "y": 40.0 }
	s = SiegeSave.read(SiegeSave.write(s))
	for i in 400: Siege.step(s, 0.1)
	ok("an old siege with a bird on its way goes on", s.t > 30.0 or s.over)


func saves() -> void:
	J.save_text(Dynasty.KEY, '{"v":2,"level":55}')
	var d := Dynasty.load_dynasty()
	Dynasty.save_dynasty(d)
	ok("a save of a newer version is put aside", d.level == 0.0 and J.load_text(Dynasty.NEWER) == '{"v":2,"level":55}')
	J.erase_text(Dynasty.NEWER)
	Dynasty.load_dynasty()
	ok("a save of this version isn't", J.load_text(Dynasty.NEWER) == null)
	var whole := rich()
	whole.led.life.w = 90.0
	whole.led["of-tomorrow"] = 3.0
	whole.meta.owned = { "Firebolt": 2.0 }
	var text := J.json(whole)
	var back := Dynasty.load_dynasty(text)
	ok("cards that were not owned don't come back", back.meta.owned == { "Firebolt": 2.0 })
	ok("what only a newer version knows stays", back.led.get("of-tomorrow") == 3.0)
	for path in [[], ["meta"], ["omens"], ["led"], ["missions"]]:
		var part: Dictionary = J.parse(text)
		for k in path: part = part[k]
		for key in part.keys():
			for junk in [null, "x", 7.0, [], {}]:
				if path.is_empty() and key == "v": continue
				var hurt: Dictionary = J.parse(text)
				var at: Dictionary = hurt
				for k in path: at = at[k]
				at[key] = junk
				var got := Dynasty.load_dynasty(J.json(hurt))
				var fits: bool = got.get("v") == 1.0
				if fits: Deeds.check_deeds(got)
				if not fits: ok("a save where %s is %s loads" % ["/".join(path + [key]), junk], false)
	ok("a save with any one part damaged loads", true)


## A head start once counted its time many times over. Such a record is put right, and a true one stays.
func true_times() -> void:
	var d := Dynasty.new_dynasty()
	d.realmBest = [80.0, 50.0]
	d.longest = [23232.0, 640.0]
	d.lastFall = { "0": { "wave": 80.0, "level": 24.0, "lived": 23232.0, "bosses": 350.0 },
		"1": { "wave": 50.0, "level": 24.0, "lived": 640.0, "bosses": 3.0 } }
	var now := Dynasty.load_dynasty(J.json(d))
	ok("a record of hours becomes the time its Danger takes", now.longest == [960.0, 640.0])
	ok("so does the last siege", now.lastFall["0"].lived == 960.0 and now.lastFall["0"].bosses == 8.0 and now.lastFall["1"].lived == 640.0)
