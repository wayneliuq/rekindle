extends "res://tests/kit_app.gd"
## The full game and the App Store, with this script in the App Store's place (ios/plugins/store does its part on an iPhone).


func boot() -> void:
	Store.HERE = true
	Tester.allowed = false
	apple({ "full": false })


## What the App Store says now. `end` answers the wish that waits.
func apple(more: Dictionary, end: Variant = null) -> void:
	var now := { "v": 1.0, "full": false, "can": true, "price": "$2.99", "amount": 2.99, "currency": "USD", "answer": 0.0, "end": "" }
	now.merge(Store.says, true)
	now.merge(more, true)
	if end != null:
		now.answer = J.parse(J.load_text(Store.ASK)).n
		now.end = end
		J.erase_text(Store.ASK)
	J.save_text(Store.IN, J.json(now))


## Until the game has looked again.
func heard() -> void:
	play._store_t = 1.0
	await wait()


func wish() -> String:
	var text = J.load_text(Store.ASK)
	return J.parse(text).do if text else ""


func fell(boss := "", wave := 30.0) -> Dictionary:
	var s: Dictionary = play.s
	s.danger = wave
	s.lived0 = wave * 12.0
	s.begun = true
	s.wave = 2.0
	if boss: s.bossKills = [boss]
	await play.finish_siege()
	return play.ended


## Both sides of the plugins leave files for each other: the same names, and the same words in them.
func plugins() -> void:
	var swift := FileAccess.get_file_as_string("res://ios/plugins/store/store.swift")
	var says := RegEx.create_from_string("says: \\[String: Any\\] = (.*)")
	var ours := FileAccess.get_file_as_string("res://play/store.gd")
	var asked := named(ours, "says\\.get\\(\"(\\w+)\"") + named(ours, "says\\.(end)\\b")
	var given := named(says.search(swift).get_string(1), "\"(\\w+)\":")
	ok("the App Store's side says all the game asks for %s" % [asked], asked.size() > 5 and asked.all(func(k): return given.has(k)))
	var wishes := named(ours + FileAccess.get_file_as_string("res://menus/unlock_page.gd"), "\\bask\\(\"(\\w+)\"\\)") + ["buy", "restore"]
	ok("and knows every wish %s" % [wishes], wishes.size() > 3 and wishes.all(func(w): return "case \"%s\":" % w in swift))
	ok("a wish has a number", "ask[\"do\"]" in swift and "ask[\"n\"]" in swift)
	var ends := named(swift, "(?:return|\\?|:) \"(\\w+)\"").filter(func(x): return x != "bought" and x != "restored")
	ok("the page has words for every way a wish can end %s" % [ends], ends.size() > 2 and ends.all(func(x): return UnlockPage.SAY.has(x)))
	ok("in the same files",
		"rekindle-store-\\(name).json" in swift and [Store.ASK, Store.IN].all(func(k): return "\"%s\"" % k.trim_prefix("rekindle-store-") in swift))
	var mm := FileAccess.get_file_as_string("res://ios/plugins/cloud/cloud.mm")
	ok("iCloud's side too", [Cloud.OUT, Cloud.IN].all(func(k): return "@\"%s.json\"" % k in mm))


func named(text: String, pattern: String) -> Array:
	return RegEx.create_from_string(pattern).search_all(text).map(func(m): return m.get_string(1))


func go() -> void:
	plugins()
	await start_calm()
	castle.close()
	play.sheet.close()
	var c := castle
	ok("a new player has the free game", not Dynasty.full and d.meta.realms == 1.0)

	# ---- what is free ----
	ok("no lock shows in the first realm", not UnlockPage.shows(d))
	var end: Dictionary = await fell("Drownmother")
	ok("the first realm boss opens Vulkrave", end.realmOpened == "vulkrave" and d.meta.realms == 2.0 and not end.has("behind"))
	ok("81 cards are free", Meta.pool(d.meta).size() == 81)
	ok("two packs are on sale", Meta.themes_for(d.meta).map(func(t): return t.id) == ["rising-tide", "firebreak"])
	var met := {}
	for i in 60:
		d.sieges = 3.0 + i
		for id in Prizes.offer(d, play._deck(), true): met[id] = true
		Prizes.choose(d, Prizes.offer(d, play._deck(), true)[0])
	ok("four Omens are free, and always enough to choose from", met.size() == 4 and Prizes.offer(d, play._deck(), true).size() >= 3)

	# ---- one hero ----
	d.sieges = 4.0
	d.embers = 20000.0
	c.open("packs")
	await wait()
	ok("the locked packs are on the shelf", button("The Long Furrow", c) != null and button("Deep Seam", c) != null)
	c.go("packs:garrow")
	await wait()
	await press("Buy  ", c.foot)
	ok("choosing the one hero is asked about on the button, and nothing opens",
		says("One of these heroes can join you", c.foot) and button("Sure?", c.foot) != null and not c.pop.visible)
	button("Sure?", c.foot).pressed.emit()
	ok("a double tap is no answer", d.embers == 20000.0 and not Meta.has_hero(d.meta, "garrow"))
	await seconds(5.0)
	ok("without an answer the price comes back", button("Sure?", c.foot) == null and d.embers == 20000.0)
	await press("Buy  ", c.foot)
	await seconds(0.6)
	await press("Sure?", c.foot)
	ok("the hero joins for Sparks", Meta.has_hero(d.meta, "garrow") and d.embers == 17000.0)
	d.meta.shards = 600.0
	c.refresh()
	await wait()
	await press("200", c._page)
	ok("their cards stay on sale for Shards", d.meta.shards == 400.0 and d.embers == 17000.0)
	c.go("packs:pell")
	await wait()
	await press("Full game", c.foot)
	ok("a second hero leads to the full game and costs nothing", UnlockPage.shown(play) and d.embers == 17000.0 and not Meta.has_hero(d.meta, "pell"))

	# ---- the page ----
	ok("the page has the App Store's price", button("Unlock for $2.99", play.tip) != null)
	ok("the early bird price names no later one", says("Early bird price", play.tip) and not says("4.99", play.tip))
	var words: Array = UnlockPage.adds().map(func(x): return x[1])
	ok("the page counts what is there: %s" % [words],
		words.has("2 more realms: Thornmarch and Coldharrow") and words.has("59 more cards, in 2 new packs")
		and words.has("10 more heroes, with cards of their own") and words.any(func(w): return w.begins_with("8 more Omens")))
	for other in [{ "price": "$4.99", "amount": 4.99, "early": false }, { "price": "2,99 €", "amount": 2.99, "currency": "EUR", "early": true }]:
		apple(other)
		await heard()
		UnlockPage.open(play)
		await wait()
		ok("%s is shown, early bird or not" % other.price,
			button("Unlock for " + other.price, play.tip) != null and says("Early bird price", play.tip) == other.early)
	apple({ "price": "$2.99", "amount": 2.99, "currency": "USD", "can": false })
	await heard()
	UnlockPage.open(play)
	await wait()
	ok("a device without purchases says so",
		says("turned off", play.tip) and button("Unlock for $2.99", play.tip) == null and button("Restore purchase", play.tip) != null)
	apple({ "can": true, "price": "" })
	await heard()
	UnlockPage.open(play)
	await wait()
	ok("without the App Store there is no price to press", says("can't be reached", play.tip))
	Store._asked = 0.0
	await heard()
	ok("the open page asks for the price again", wish() == "look" and Store.busy == "")
	apple({ "price": "$2.99" }, "")
	await heard()
	ok("and the button comes with the price", button("Unlock for $2.99", play.tip) != null)

	# ---- buying ----
	for how in [["", ""], ["waiting", "Waiting for approval"], ["failed", "did not go through"], ["offline", "can't be reached"]]:
		UnlockPage.open(play)
		await wait()
		await press("Unlock for $2.99", play.tip)
		ok("one wish, and no second press", wish() == "buy" and button("Unlock for $2.99", play.tip) == null)
		apple({}, how[0])
		await heard()
		ok("a purchase that ended '%s' opens nothing, and can be tried again unless a parent is asked" % how[0],
			not Dynasty.full and (button("Unlock for $2.99", play.tip) != null) == (how[0] != "waiting")
			and (how[1] == "" or says(how[1], play.tip)))
	await press("Restore purchase", play.tip)
	ok("restore asks the App Store", wish() == "restore")
	apple({}, "none")
	await heard()
	ok("nothing to restore", says("has not bought", play.tip))
	await press("Unlock for $2.99", play.tip)
	Store._since -= 200000.0
	await heard()
	ok("a wish nobody picks up ends", Store.busy == "" and says("did not go through", play.tip))
	Store.ask("review")
	await press("Unlock for $2.99", play.tip)
	J.erase_text(Store.ASK)
	Store._since -= 200000.0
	await heard()
	ok("Apple's page may stay open for long", Store.busy == "buy")
	Store._since -= 500000.0
	await heard()
	ok("but a wish that never gets an answer ends too", Store.busy == "" and button("Unlock for $2.99", play.tip) != null)
	play.tip.close()
	c.close()

	# ---- the way on after the last free realm ----
	play.next_castle()
	d.realm = 1.0
	play.start_siege()
	var shards: float = d.meta.wonPacks
	end = await fell("Solmara", 104.0)
	ok("Solmara leads to the full game", end.get("behind") == true and end.realmOpened == "" and d.meta.realms == 2.0 and d.meta.reached == 3.0)
	ok("the free packs for Solmara are paid", d.meta.wonPacks == shards + 10.0)
	ok("the page of the fall says what comes next", says("Thornmarch comes next", play.sheet) and not says("Every realm is cleared", play.sheet))
	ok("the offer does not cover the page at once", not UnlockPage.shown(play))
	await seconds(2.6)
	ok("the offer opens by itself", UnlockPage.shown(play))
	play.tip.close()
	c.open("home")
	await wait()
	await press("Thornmarch", c)
	ok("the locked realm leads to the offer", UnlockPage.shown(play) and d.realm == 1.0)
	play.tip.close()
	play.next_castle()
	end = await fell("Solmara", 105.0)
	await seconds(2.6)
	ok("the second time the offer stays away", not end.has("behind") and not play.tip.visible)
	var again := Dynasty.load_dynasty()
	ok("a restart keeps both what is open and what was reached", again.meta.realms == 2.0 and again.meta.reached == 3.0)

	# ---- bought ----
	OmenPage.show(play)
	await wait()
	ok("the other Omens wait behind a lock", button("8 more Omens", play.sheet) != null)
	var before := J.json([d.level, d.xp, d.embers, d.meta.shards, d.meta.wonPacks, d.meta.owned, d.meta.ranks, d.meta.skills, d.meta.research])
	UnlockPage.open(play)
	await wait()
	await press("Unlock for $2.99", play.tip)
	apple({ "full": true }, "bought")
	await heard()
	ok("bought: thanks, and Thornmarch is ready", Dynasty.full and not play.tip.visible and says("Thornmarch is ready", play.crier)
		and d.meta.realms == 3.0 and d.realm == 2.0)
	ok("a purchase gives no level, card, Spark or Shard",
		before == J.json([d.level, d.xp, d.embers, d.meta.shards, d.meta.wonPacks, d.meta.owned, d.meta.ranks, d.meta.skills, d.meta.research]))
	play.tip.close()
	ok("and the lock on the Omens is gone", play.sheet.visible and button("8 more Omens", play.sheet) == null)
	play.sheet.close()
	ok("Nye can join, and the pack is on sale",
		Dynasty.heroes_open(d).has("nye") and Meta.themes_for(d.meta).size() == 3 and not Meta.hero_waits(d.meta, "pell"))
	c.open("packs")
	await wait()
	ok("no lock is left",
		c.find_children("*", "Button", true, false).all(func(b): return b.is_queued_for_deletion() or b.text != "Full game")
		and button("Deep Seam", c) == null)
	c.close()
	play.next_castle()
	ok("the next castle stands in Thornmarch", play.s.realm == 2.0)

	# ---- refunded, and offline ----
	d.meta.owned["Elder Hedge"] = 1.0
	d.hero = "nye"
	apple({ "full": false })
	await heard()
	ok("a refund closes the realms and keeps the cards",
		not Dynasty.full and d.meta.realms == 2.0 and d.realm == 1.0 and d.hero == "tallow"
		and Meta.pool(d.meta).any(func(x): return x.name == "Elder Hedge"))
	apple({ "full": true })
	await heard()
	ok("and opens again where the player was", Dynasty.full and d.meta.realms == 3.0)
	J.save_text(Dynasty.KEY, J.json(d))
	apple({ "full": true, "price": "" })
	Store.boot()
	ok("a start without a connection stays open", Dynasty.full and Dynasty.load_dynasty().meta.realms == 3.0)
	Store.says = {}
	J.erase_text(Store.IN)
	Store.boot()
	ok("until Apple has answered nothing is locked, so a new phone keeps the castle as it was",
		Dynasty.full and Dynasty.load_dynasty().meta.realms == 3.0)
	apple({ "price": "" })
	Store.boot()
	ok("the save alone opens nothing", not Dynasty.full and Dynasty.load_dynasty().meta.realms == 2.0)
	Tester.allowed = true
	Store.boot()
	ok("a test build is open while the App Store has no purchase to sell", Dynasty.full)
	Tester.allowed = false
	Store.HERE = false
	Store.boot()
	ok("without an App Store the whole game is open", Dynasty.full and not UnlockPage.sold())

	# ---- a review ----
	Store.HERE = true
	apple({ "full": false })
	Store.boot()
	J.erase_text(Store.KEY)
	J.erase_text(Store.ASK)
	var good := { "newBest": true }
	var young := { "sieges": 2.0, "bosses": ["Skerrow"] }
	ok("no review after 2 castles, without a boss, or after a bad siege",
		not Store.review_due(young, good) and not Store.review_due({ "sieges": 5.0, "bosses": [] }, good)
		and not Store.review_due({ "sieges": 5.0, "bosses": ["Skerrow"] }, { "newBest": false }))
	ok("never beside the offer", not Store.review_due({ "sieges": 5.0, "bosses": ["Skerrow"] }, { "newBest": true, "behind": true }))
	play.gate()
	play.tip.close()
	play.sheet.close()
	play.next_castle()
	d.sieges = 2.0
	d.longest = [120.0]
	d.bosses = ["Skerrow"]
	end = await fell("", 20.0)
	ok("a third castle that went further", end.newBest and d.sieges == 3.0 and wish() == "")
	await seconds(2.6)
	ok("asks for a review, on the page of the fall", wish() == "review" and Store.busy == "" and play.sheet.visible)
	J.erase_text(Store.ASK)
	play.next_castle()
	end = await fell("", 40.0)
	await seconds(2.6)
	ok("and then not again for months", wish() == "" and end.newBest)
	J.save_text(Store.KEY, J.json({ "at": J.now() - 121.0 * 86400000.0 }))
	ok("but once more later", Store.review_due(d, end))
