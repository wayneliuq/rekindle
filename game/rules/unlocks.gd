class_name Unlocks
# The Unlock registry (Chronicle spec §7): what's open, and what opens next. Later systems add entries.

static var UNLOCKS: Array

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	UNLOCKS = J.data("unlocks.json")


# type Unlock = { id: string; name: string; blurb: string; kind: string; hint: string; when: { derived?: 'heirs' | 'realms'; claims?: number; n?: number; /** lifetime Ledger keys, summed */ keys?: string[] } };

## Progress toward an unlock: have / need.
static func unlock_progress(d: Dictionary, u: Dictionary) -> Dictionary:
	if u["when"].get("claims") != null:
		return { "have": d.claims, "need": u["when"].get("claims") }
	if u["when"].get("derived") == "heirs":
		return { "have": d.sieges, "need": (u["when"].get("n") if u["when"].get("n") != null else 1.0) }
	if u["when"].get("derived") == "realms":
		return { "have": (d.meta.realms - 1.0), "need": ((u["when"].get("n") if u["when"].get("n") != null else 2.0) - 1.0) }  # realms opened past the first
	if u["when"].get("keys") != null:
		return { "have": J.reduce(u["when"].get("keys"), 0.0, func(a: float, k: String): return (a + (d.led.life.get(k) if d.led.life.get(k) != null else 0.0))), "need": (u["when"].get("n") if u["when"].get("n") != null else 1.0) }
	return { "have": 0.0, "need": 1.0 }


static func is_open(d: Dictionary, id: String) -> bool:
	var u = J.find(UNLOCKS, func(x): return (x.id == id))
	if not (u != null):
		return true
	var p: Dictionary = unlock_progress(d, u)
	return p.have >= p.need


## The locked entry closest to opening (by share done), or null when everything is open.
static func next_unlock(d: Dictionary):
	var best = null
	var best_r: float = -1.0
	for u in UNLOCKS:
		var p: Dictionary = unlock_progress(d, u)
		if p.have >= p.need:
			continue
		var r: float = p.have / float(p.need)
		if r > best_r:
			best_r = r
			best = J.mix([u, p])
	return best


