class_name Cloud
## The castle in the player's own iCloud. ios/plugins/cloud carries two files: what we leave in OUT goes up, what iCloud holds
## arrives in IN. Every copy says which copy it was made from, so a device knows if the other one simply played on (then it takes
## that castle) or if both played apart (then the player picks one).

const OUT := "rekindle-cloud-out"
const IN := "rekindle-cloud-in"
const KEY := "rekindle-cloud-v1"
const LINE := 200  ## how many copies back a castle knows where it comes from
const ASIDE := "rekindle-before-cloud"  ## the castle that was last replaced here, in case somebody needs it back

static var HERE := OS.has_feature("ios")  ## this device has iCloud
static var on := HERE  ## off while a test castle is played (tester.gd)
static var waiting := {}  ## a copy the player has to decide about
static var _me := {}  ## see _nobody
static var _text := ""  ## what IN held at the last look, and the copy in it
static var _copy := {}
static var _newer := false  ## that copy comes from a newer version of the game: it can't be read here, and stays

## Played here since the last copy: iCloud's castle no longer simply follows from this one. Kept in the file, so that a crash
## can't make this device give up what was played before it.
static var touched: bool:
	get: return _me.get("touched", false)
	set(yes):
		if yes == touched: return
		_me.touched = yes
		_keep_me()


static func boot() -> void:
	waiting = {}
	_text = ""
	_copy = {}
	_me = _nobody()
	var text = J.load_text(KEY)
	if text: _me.merge(J.parse(text), true)
	if not _me.device:
		var chance := RandomNumberGenerator.new()
		chance.randomize()
		_me.device = "%08x%08x" % [chance.randi(), chance.randi()]


## `seen` is the copy this castle comes from, `line` the ones that one comes from, `done` the last one from another device that was
## decided about.
static func _nobody() -> Dictionary:
	return { "device": "", "seen": "", "done": "", "line": [], "touched": false }


## The player did something that another device doesn't know of.
static func played() -> void:
	if on: touched = true


## Leaves a copy for iCloud. A castle that has not fallen once has little to lose, and could hide a real one that is still on its way.
static func give(d: Dictionary, siege: Variant, always := false) -> void:
	if not on or waiting or _news() or _newer or (d.sieges < 1.0 and not always and not _me.seen): return
	if _me.seen and not touched and not always: return
	var id := "%s-%d" % [_me.device, int(J.now())]
	J.save_text(OUT, J.json({ "v": 1.0, "id": id, "from": _me.seen, "line": _me.line, "time": J.now(), "level": d.level, "sieges": d.sieges,
		"castle": J.json(d), "siege": siege }))
	_see(id)


## Looks for a copy from another device. "" when there is nothing to do, "take" when it follows from the castle here or this one is
## new, "ask" when both were played, until the player has decided.
static func look(d: Dictionary, wave: float) -> String:
	if not on: return ""
	if waiting: return "ask"
	waiting = _news()
	if not waiting: return ""
	if not _me.seen and d.sieges < 1.0 and wave <= 5.0: return "take"
	return "take" if _follows() and not touched and waiting.sieges >= d.sieges else "ask"


## Is nothing here that the waiting copy lacks? So it is when it was made from the last copy of this castle, however many copies
## ago, and when this castle came from another device itself.
static func _follows() -> bool:
	if not _me.seen: return false
	var line: Array = waiting.get("line", []) + [waiting.get("from")]
	return _me.seen in line or not _me.seen.begins_with(_me.device + "-")


## The copy from another device that nothing was decided about yet; empty when there is none.
static func _news() -> Dictionary:
	var raw := FileAccess.get_file_as_string(J._path(IN)) if FileAccess.file_exists(J._path(IN)) else ""
	if raw != _text:  # asked every second, and a copy holds a whole castle
		_text = raw
		_copy = _read()
	return {} if _copy.is_empty() or _copy.id in [_me.seen, _me.done] or _copy.id.begins_with(_me.device + "-") else _copy


static func _read() -> Dictionary:
	_newer = false
	var c = J.parse(J.nn(J.load_text(IN), ""))
	if not c is Dictionary or not c.get("id") is String or not c.get("castle") is String: return {}
	var castle = J.parse(c.castle)
	if not castle is Dictionary: return {}
	var versions := [c.get("v"), castle.get("v")]
	_newer = versions.any(func(v): return v is float and v > 1.0)
	return c if versions == [1.0, 1.0] else {}


## Puts the waiting copy in the save. The game then loads it as it does at the start.
static func take(siege_key: String) -> void:
	var old = J.load_text(Dynasty.KEY)
	if old: J.save_text(ASIDE, old)
	J.save_text(Dynasty.KEY, waiting.castle)
	J.erase_text(siege_key)
	if waiting.get("siege") is String: J.save_text(siege_key, waiting.siege)
	_decided()


## Keeps the castle here; the next copy replaces the one in iCloud.
static func keep() -> void:
	_decided()
	touched = true


## The player erases everything: no older castle stays behind on this device. The new castle then replaces the one in iCloud.
static func forget() -> void:
	if not on: return
	waiting = {}
	for key in [ASIDE, IN, OUT]: J.erase_text(key)


static func _decided() -> void:
	_me.done = waiting.id
	_me.line = (_me.line + waiting.get("line", [])).slice(-LINE)
	_see(waiting.id)
	waiting = {}


static func _see(id: String) -> void:
	if _me.seen: _me.line = (_me.line + [_me.seen]).slice(-LINE)
	_me.seen = id
	_me.touched = false
	_keep_me()


static func _keep_me() -> void:
	J.save_text(KEY, J.json(_me))
