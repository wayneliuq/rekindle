extends "res://tests/kit_app.gd"
## Tries to break the save. It takes a played save and loads it with each of its parts missing (as saves from before that part
## existed), cut short, or with the phone's clock moved, and plays on for a moment each time. Any engine error counts.

const KEY := "rekindle-v1"
const SIEGE := "rekindle-siege-v1"


## Starts the game on this save and plays for some seconds. No error of the engine may come of it.
func loads(what: String, dynasty: String, siege: String, secs := 6.0) -> void:
	for k in [KEY, SIEGE]: J.erase_text(k)
	_put(KEY, dynasty)
	_put(SIEGE, siege)
	play._load()
	play.start_siege(true)
	play.sheet.close()
	play._income()
	play.sheet.close()
	play._call()
	for i in int(secs * 10):
		if play.s.over: break
		Siege.step(play.s, 0.1)
	SiegeSave.write(play.s)
	for page in ["home", "deck", "packs:", "lab:skills", "lab:research", "book:missions", "book:deeds"]: play.castle.open(page)
	play.castle.close()
	play.refresh()
	await process_frame  # what the pages put off until later happens now, and does not pile up
	ok("%s loads and plays on" % what, ears.heard.is_empty())
	for e in ears.heard: print("     ", e)
	ears.heard.clear()


func sorted(name: String) -> Array:
	var fused = Fused.parts_of(name)
	var parts: Array = [fused.a, fused.b] if fused != null else [name]
	parts.sort()
	return parts


func _put(key: String, text: String) -> void:
	var f := FileAccess.open(J.SAVE_DIR + key + ".json", FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _without(text: String, part: String, inside := "") -> String:
	var o: Dictionary = J.parse(text)
	(o[inside] if inside else o).erase(part)
	return J.json(o)


func go() -> void:
	await start_calm()
	play.set_process(false)
	var was: Dictionary = play.d  # each load puts another in its place
	was.level = 26.0; was.sieges = 7.0; was.embers = 3000.0; was.meta.realms = 3.0; was.meta.shards = 80.0; was.bestCleared = 40.0; was.lastSeen = J.now()
	Dynasty.apply_levels(was)
	play.start_siege()
	var s: Dictionary = play.s
	s.padPicks = 20.0
	for k in RealmMap.map_of(s.realm).sites.size(): Lane.open_pad(s, k)
	for card in ["Archer Loft", "Spike Pit", "Thistle Seed", Fused.joined("Spray Tower", "Undertow", "Water Fusion")]: ok("%s stands" % card, put(s, card) >= 0)
	for w in 3:
		Waves.call_wave(s)
		for i in 100:
			s.fort.hp = s.fort.max
			Siege.step(s)
	Waves.call_wave(s)
	while s.enemies.is_empty(): Siege.step(s)
	ok("the save has buildings and enemies", s.slots.any(func(t): return t != null) and s.back.any(func(f): return f != null))
	play.save()
	var dynasty: String = J.json(was)
	var siege: String = SiegeSave.write(s)
	print("wave %d, %d turrets, %d enemies; dynasty %d KB, siege %d KB" % [s.wave, s.slots.filter(func(x): return x != null).size(), s.enemies.size(),
		dynasty.length() / 1024.0, siege.length() / 1024.0])

	await loads("the untouched save", dynasty, siege)
	ok("the siege comes back", play.s.wave >= s.wave)
	ok("the dynasty comes back", d.level == was.level)

	for file in files("res://tests/data/build40", ".json"):  # written by TestFlight build 40
		var old: String = FileAccess.get_file_as_string(file)
		var of_siege: bool = "siege" in file.get_file()
		await loads(file.get_file(), dynasty if of_siege else old, old if of_siege else siege)
		var o: Dictionary = J.parse(old)
		if of_siege:
			# which of two fused cards is the Base was not told yet in those builds
			var names := func(row: Array) -> Array: return row.map(func(t): return sorted(t.card.name) if t != null else [])
			ok("the same castle stands", names.call(play.s.slots) == names.call(o.slots) and names.call(play.s.back) == names.call(o.back))
		else: ok("the same dynasty", d.sieges == o.sieges and d.level >= o.level and d.meta.owned == o.meta.owned and d.meta.ranks == o.meta.ranks)

	for k in J.parse(dynasty):
		await loads("dynasty without %s" % k, _without(dynasty, k), siege)
	for k in J.parse(dynasty).meta:
		await loads("dynasty without meta.%s" % k, _without(dynasty, k, "meta"), siege)
	for k in J.parse(siege):
		await loads("siege without %s" % k, dynasty, _without(siege, k))

	var before: Dictionary = J.parse(dynasty)  # a save from before Missions, with a Royal Decree still to be paid
	before.erase("missions")
	before.decrees = { "slots": ["waves#2", null, null], "refill": [0.0, 0.0, 0.0], "reroll": "", "bonus": { "line#1": 3.0 } }
	await loads("a save with Royal Decrees", J.json(before), siege)
	ok("Royal Decrees are paid and turn into missions", d.meta.shards == was.meta.shards + 3.0 and not d.has("decrees") and not d.missions.daily.has(null))
	for junk in [7.0, { "daily": 3.0, "weekly": [{ "id": "gone" }, "x"], "swap": "y" }]:
		before.missions = junk
		await loads("damaged missions", J.json(before), siege)

	for part in [0.0, 0.3, 0.8, 0.999]:
		await loads("a siege cut at %d %%" % (part * 100), dynasty, siege.left(int(siege.length() * part)))
		ok("a damaged siege leaves the dynasty alone", d.level == was.level)

	for hours in [-9000.0, -5.0, 5.0, 90000.0]:  # the phone's clock was wrong when it was saved
		var o: Dictionary = J.parse(dynasty)
		o.lastSeen = J.now() + hours * 3600000.0
		await loads("last seen %d hours from now" % hours, J.json(o), siege)
		ok("the clock takes no Sparks away", d.embers >= was.embers and is_finite(d.embers))
