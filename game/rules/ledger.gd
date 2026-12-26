class_name Ledger

## Realm ids used in foe ids.
static var REALM_IDS: Array

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	REALM_IDS = ["vae", "vul", "thm", "cld"]


# The Ledger (Chronicle spec §3): counts what happens, per siege (s.led), per dynasty and for life (d.led).
# It only watches: it never uses the RNG and never changes a siege. Keys are short strings; `mx:` keys keep
# the highest value, `f:` keys are siege-only flags, every other key is a sum.
# export type Led = Record<string, number>;

# export type LedBook = { dyn: Led; life: Led };

static func new_led_book() -> Dictionary:
	return { "dyn": {}, "life": {} }


## Add to a counter.
static func note(led: Dictionary, key: String, n = null) -> void:
	if n == null: n = 1.0
	led[key] = (led.get(key) if led.get(key) != null else 0.0) + n


## Keep the highest value of a `mx:` key.
static func top(led: Dictionary, key: String, v: float) -> void:
	if v > (led.get(key) if led.get(key) != null else 0.0):
		led[key] = v


## Merge a finished siege's counters into a longer scope (flags stay with the siege).
static func merge_led(into: Dictionary, from: Dictionary) -> void:
	for k in J.keys(from):
		if k.begins_with("f:"):
			continue
		if k.begins_with("mx:"):
			top(into, k, from.get(k))
		else:
			note(into, k, from.get(k))


## One counter read across a longer scope plus a running siege (not merged yet).
static func read(base: Dictionary, key: String, live = null) -> float:
	var a: float = base.get(key) if base.get(key) != null else 0.0
	var b: float = J.nn(J.g(live, key), 0.0)
	return maxf(a, b) if key.begins_with("mx:") else (a + b)


## The bestiary id of an enemy: a boss by name, else realm + kind.
static func foe_id(realm: float, e: Dictionary) -> String:
	if e.get("boss"):
		return e.get("boss")
	var r: String = J.at(REALM_IDS, realm) if J.at(REALM_IDS, realm) != null else ("r" + J.s(realm))
	var kind: String = "shard" if e.get("shard") else ("roped" if e.get("rope") else ("shatter" if e.get("shatter") else ("burrow" if (e.get("burrowAt") != null) else ("ranged" if e.get("ranged") else ("swift" if e.swift else ("arm" if e.armoured else "mob"))))))
	return r + ":" + kind


