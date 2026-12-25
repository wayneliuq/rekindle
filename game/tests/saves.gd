extends SceneTree
## Tries to break the save. It takes a played save and loads it with each of its parts missing (as saves from before that part
## existed), cut short, or with the phone's clock moved, and plays on for a moment each time. Any engine error counts.
## It replaces the save, so give it an empty data folder, like taps.gd.

class Listener extends Logger:
	var heard: Array = []
	func _log_error(_f: String, file: String, line: int, code: String, why: String, _n: bool, _t: int, trace: Array) -> void:
		var at := "%s:%d" % [file, line]
		for b in trace:
			if b.get_frame_count(): at = "%s:%d" % [b.get_frame_file(0), b.get_frame_line(0)]
		heard.append("%s %s (%s)" % [code, why, at])

const KEY := "rekindle-v1"
const SIEGE := "rekindle-siege-v1"
var play: Control
var ears := Listener.new()
var bad := 0


func _initialize() -> void:
	OS.add_logger(ears)
	change_scene_to_file("res://play/play.tscn")
	_run()


func wrong(what: String) -> void:
	bad += 1
	print("WRONG: ", what)


## Starts the game on this save and plays for some seconds. Returns what went wrong, "" for nothing.
func start(dynasty: String, siege: String, seconds := 6.0) -> String:
	ears.heard.clear()
	for k in [KEY, SIEGE]: J.erase_text(k)
	_put(KEY, dynasty)
	_put(SIEGE, siege)
	play._load()
	play.start_siege(true)
	play.sheet.close()
	play._income()
	play.sheet.close()
	play._call()
	for i in int(seconds * 10):
		if play.s.over: break
		Siege.step(play.s, 0.1)
	Siege.save_siege(play.s)
	for page in ["home", "deck", "packs:", "lab:skills", "lab:research", "book:missions", "book:deeds"]: play.castle.open(page)
	play.castle.close()
	play.refresh()
	await process_frame  # what the pages put off until later happens now, and does not pile up
	return "" if ears.heard.is_empty() else ears.heard[0]


func _put(key: String, text: String) -> void:
	var f := FileAccess.open(J.SAVE_DIR + key + ".json", FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _without(text: String, part: String, inside := "") -> String:
	var o: Dictionary = J.parse(text)
	(o[inside] if inside else o).erase(part)
	return J.json(o)


func _run() -> void:
	for i in 5: await process_frame
	play = current_scene
	Prefs.v.calm = true
	play.skip_lessons()
	play.set_process(false)
	var d: Dictionary = play.d
	d.level = 26.0; d.sieges = 7.0; d.embers = 3000.0; d.meta.realms = 3.0; d.meta.shards = 80.0; d.bestCleared = 40.0; d.lastSeen = J.now()
	Dynasty.apply_levels(d)
	play.start_siege()
	var s: Dictionary = play.s
	for w in 14:
		play._call()
		s.fort.hp = s.fort.max
		for i in s.hand.size():
			for pad in s.slots.size():
				if Siege.play(s, 0.0, float(pad)): break
		for i in 220: Siege.step(s, 0.1)
		s.fort.hp = s.fort.max
	play.save()
	var dynasty: String = J.json(d)
	var siege: String = Siege.save_siege(s)
	print("wave %d, %d turrets, %d enemies; dynasty %d KB, siege %d KB" % [s.wave, s.slots.filter(func(x): return x != null).size(), s.enemies.size(), dynasty.length() / 1024, siege.length() / 1024])

	var err := await start(dynasty, siege)
	if err: wrong("the untouched save: " + err)
	if play.s.wave < s.wave: wrong("the siege did not come back")
	if play.d.level != d.level: wrong("the dynasty did not come back")

	for k in J.parse(dynasty):
		err = await start(_without(dynasty, k), siege)
		if err: wrong("dynasty without %s: %s" % [k, err])
	for k in J.parse(dynasty).meta:
		err = await start(_without(dynasty, k, "meta"), siege)
		if err: wrong("dynasty without meta.%s: %s" % [k, err])
	for k in J.parse(siege):
		err = await start(dynasty, _without(siege, k))
		if err: wrong("siege without %s: %s" % [k, err])

	var before: Dictionary = J.parse(dynasty)  # a save from before Missions, with a Royal Decree still to be paid
	before.erase("missions")
	before.decrees = { "slots": ["waves#2", null, null], "refill": [0.0, 0.0, 0.0], "reroll": "", "bonus": { "line#1": 3.0 } }
	err = await start(J.json(before), siege)
	if err: wrong("a save with Royal Decrees: " + err)
	if play.d.meta.shards != d.meta.shards + 3.0 or play.d.has("decrees") or play.d.missions.daily.has(null): wrong("Royal Decrees did not turn into missions")
	for junk in [7.0, { "daily": 3.0, "weekly": [{ "id": "gone" }, "x"], "swap": "y" }]:
		before.missions = junk
		err = await start(J.json(before), siege)
		if err: wrong("damaged missions: " + err)

	for part in [0.0, 0.3, 0.8, 0.999]:
		err = await start(dynasty, siege.left(int(siege.length() * part)))
		if err: wrong("a siege cut at %d %%: %s" % [part * 100, err])
		if play.d.level != d.level: wrong("a damaged siege took the dynasty with it")

	for hours in [-9000.0, -5.0, 5.0, 90000.0]:  # the phone's clock was wrong when it was saved
		var o: Dictionary = J.parse(dynasty)
		o.lastSeen = J.now() + hours * 3600000.0
		err = await start(J.json(o), siege)
		if err: wrong("last seen %d hours from now: %s" % [hours, err])
		if play.d.embers < d.embers or not is_finite(play.d.embers): wrong("the clock took Sparks away")
	print("saves: %d WRONG" % bad)
	quit(1 if bad else 0)
