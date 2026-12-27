class_name Ledger
## Counts what happens: per siege (s.led), per life (d.led.dyn) and over all lives (d.led.life). Keys that begin with "mx:" keep the
## highest value, "f:" are flags of one siege, all others are sums. Some are read by nothing yet: a count can't be made up later.

const REALM_IDS := ["vae", "vul", "thm", "cld"]  ## used in the ids of enemies


static func boot() -> void: pass


static func new_led_book() -> Dictionary:
	return { "dyn": {}, "life": {} }


static func note(led: Dictionary, key: String, n := 1.0) -> void:
	led[key] = led.get(key, 0.0) + n


static func top(led: Dictionary, key: String, v: float) -> void:
	if v > led.get(key, 0.0): led[key] = v


## Adds a finished siege's counters to a longer count.
static func merge_led(into: Dictionary, from: Dictionary) -> void:
	for k in from:
		if k.begins_with("f:"): continue
		if k.begins_with("mx:"): top(into, k, from[k])
		else: note(into, k, from[k])


## One counter of a longer count, with a running siege (or null) on top.
static func read(base: Dictionary, key: String, live: Variant = null) -> float:
	var a: float = base.get(key, 0.0)
	var b: float = live.get(key, 0.0) if live != null else 0.0
	return maxf(a, b) if key.begins_with("mx:") else a + b


## The id of an enemy in the Chronicle: a boss by name, else realm and kind.
static func foe_id(realm: float, e: Dictionary) -> String:
	if e.get("boss"): return e.boss
	var kind := "mob"
	if e.get("shard"): kind = "shard"
	elif e.get("rope"): kind = "roped"
	elif e.get("shatter"): kind = "shatter"
	elif e.get("burrowAt") != null: kind = "burrow"
	elif e.get("ranged"): kind = "ranged"
	elif e.swift: kind = "swift"
	elif e.armoured: kind = "arm"
	return "%s:%s" % [REALM_IDS[int(realm)], kind]
