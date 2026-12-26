class_name Cloud
## The castle in the player's own iCloud. ios/plugins/cloud carries two files: what we leave in OUT goes up, what iCloud holds
## arrives in IN. Every copy says which copy it was made from, so a device knows if the other one simply played on (then it takes
## that castle) or if both played apart (then the player picks one).

const OUT := "rekindle-cloud-out"
const IN := "rekindle-cloud-in"
const KEY := "rekindle-cloud-v1"
const ASIDE := "rekindle-before-cloud"  ## the castle that was last replaced here, in case somebody needs it back

static var HERE := OS.has_feature("ios")  ## this device has iCloud
static var on := HERE  ## off while a test castle is played (tester.gd)
static var touched := false  ## played here since the last copy
static var waiting := {}  ## a copy the player has to decide about; nothing goes up until then
static var _me := { "device": "", "seen": "", "done": "" }  ## `seen` is the copy this castle comes from, `done` the last one from another device that was decided about


static func boot() -> void:
	touched = false
	waiting = {}
	_me = { "device": "", "seen": "", "done": "" }
	var text = J.load_text(KEY)
	if text: _me.merge(J.parse(text), true)
	if not _me.device:
		var chance := RandomNumberGenerator.new()
		chance.randomize()
		_me.device = "%08x%08x" % [chance.randi(), chance.randi()]


## Leaves a copy for iCloud. A castle that has not fallen once has little to lose, and could hide a real one that is still on its way.
static func give(d: Dictionary, siege: Variant, always := false) -> void:
	if not on or waiting or _news() or (d.sieges < 1.0 and not always and not _me.seen): return
	if _me.seen and not touched and not always: return
	var id := "%s-%d" % [_me.device, int(J.now())]
	J.save_text(OUT, J.json({ "v": 1.0, "id": id, "from": _me.seen, "time": J.now(), "level": d.level, "sieges": d.sieges, "castle": J.json(d), "siege": siege }))
	_see(id)


## Looks for a copy from another device. "" when there is nothing to do, "take" when it follows from the castle here or this one is
## new, "ask" when both were played.
static func look(d: Dictionary, wave: float) -> String:
	if not on or waiting: return ""
	waiting = _news()
	if not waiting: return ""
	if not _me.seen and d.sieges < 1.0 and wave <= 5.0: return "take"
	return "take" if waiting.get("from") == _me.seen and _me.seen and not touched and waiting.sieges >= d.sieges else "ask"


## The copy from another device that nothing was decided about yet; empty when there is none.
static func _news() -> Dictionary:
	var text = J.load_text(IN)
	if not text: return {}
	var c: Dictionary = J.parse(text)
	if c.get("v") != 1.0 or not c.get("id") is String or c.id in [_me.seen, _me.done] or c.id.begins_with(_me.device + "-"): return {}
	var castle = J.parse(c.castle) if c.get("castle") is String else null
	return c if castle is Dictionary and castle.get("v") == 1.0 else {}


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
	waiting = {}
	for key in [ASIDE, IN, OUT]: J.erase_text(key)


static func _decided() -> void:
	_me.done = waiting.id
	_see(waiting.id)
	waiting = {}


static func _see(id: String) -> void:
	_me.seen = id
	touched = false
	J.save_text(KEY, J.json(_me))
