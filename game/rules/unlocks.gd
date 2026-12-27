class_name Unlocks
## What opens as the player goes on, and what opens next.

static var UNLOCKS: Array

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	UNLOCKS = J.data("unlocks.json").filter(func(u): return not u.get("later"))


## How far an unlock is: have / need.
static func unlock_progress(d: Dictionary, u: Dictionary) -> Dictionary:
	var when: Dictionary = u.when
	var have := 0.0
	match when.get("derived"):
		"heirs": have = d.sieges
		"realms": return { "have": d.meta.realms - 1.0, "need": when.n - 1.0 }  # realms opened past the first
		_: for k in when.keys: have += d.led.life.get(k, 0.0)
	return { "have": have, "need": when.n }


## What this version doesn't offer is never open.
static func is_open(d: Dictionary, id: String) -> bool:
	var u = J.find(UNLOCKS, func(x): return x.id == id)
	if u == null: return false
	var p := unlock_progress(d, u)
	return p.have >= p.need


## The locked entry closest to opening (by share done), or null when everything is open.
static func next_unlock(d: Dictionary) -> Variant:
	var best = null
	var most := -1.0
	for u in UNLOCKS:
		var p := unlock_progress(d, u)
		if p.have >= p.need or p.have / p.need <= most: continue
		most = p.have / p.need
		best = u.merged(p)
	return best
