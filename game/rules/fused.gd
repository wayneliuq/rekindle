class_name Fused
## Any two cards become one card, by one rule per pair of card types. A fused card is an ordinary card whose name says what it is made
## of ("Spray Tower + Undertow · Water Fusion"): what it does, its cost, text and element are worked out from that name and the ranks of
## the two, so a save only has to keep the name. Cards.CARD knows its face from the moment it is asked for; what it does is in Fx.of.

const JOIN := " + "
const BY := " · "
## Which of the two leads: it gives the fused card its type (the dearer one leads when they are alike).
const LEAD := { "turret": 0.0, "fort": 1.0, "equip": 2.0, "spell": 3.0 }
const HIT := ["single", "pierce", "multi", "splash", "bigsplash"]  ## the wider shot stays


static func is_fused(name: String) -> bool:
	return name.contains(BY) and name.contains(JOIN)


## The two parts and the Fuse spell of a fused card's name, null for any other card.
static func parts_of(name: String):
	if not is_fused(name):
		return null
	var at := name.find(BY)
	var pair := name.left(at).split(JOIN)
	return { "a": pair[0], "b": pair[1], "by": name.substr(at + BY.length()) }


## Whether a Fuse spell's fused card is used once, then gone for the siege.
static func _is_spent(by: String) -> bool:
	var f = Cards.FX.get(by)
	return f.get("k") != "spell" or f.get("fuse") == null or f.fuse.spends == "card"


## Turret + turret: both damages (per second, so a slow and a fast one add up), both shot effects, the longer range, both healths.
static func merge_turrets(a: Dictionary, b: Dictionary, ca: float, cb: float) -> Dictionary:
	var ra: float = a.get("rp", 1.0)
	var rb: float = b.get("rp", 1.0)
	var sps: float = maxf(a.sps, b.sps)
	var out: Dictionary = b.merged(a, true)
	out.rp = 1.0
	out.dmg = (a.dmg * ra * a.sps + b.dmg * rb * b.sps) / sps
	out.sps = sps
	out.hit = a.hit if HIT.find(a.hit) >= HIT.find(b.hit) else b.hit
	out.range = maxf(a.get("range", 3.0), b.get("range", 3.0))
	out.hpMult = ((ca + 1.0) * a.get("hpMult", 1.0) + (cb + 1.0) * b.get("hpMult", 1.0)) / (maxf(ca, cb) + 1.0)
	for k in ["pierce", "multi"]:
		if a.get(k) or b.get(k): out[k] = maxf(a.get(k, 0.0), b.get(k, 0.0))
	for k in ["perAff", "perBurn"]:
		if a.get(k) or b.get(k): out[k] = a.get(k, 0.0) * ra + b.get(k, 0.0) * rb
	var on := J.higher(a.get("on"), b.get("on"))
	if on: out.on = on
	if a.get("strikeOn") != null or b.get("strikeOn") != null: out.strikeOn = J.higher(a.get("strikeOn"), b.get("strikeOn"))
	out.erase("grow")
	out.erase("hitGrow")
	if a.get("hitGrow") or b.get("hitGrow"): out.grows = true
	return out


## A cost as a number: an X counts as 3.
static func num(cost) -> float:
	return cost if cost is float else 3.0


## What a fused card does at the ranks of its parts, empty for any other. Its card is known from now on, also the one a Seed grows into.
static func define(name: String, ranks: Dictionary) -> Dictionary:
	var p = parts_of(name)
	if p == null: return {}
	var parts := []
	for n in [p.a, p.b]:
		var rank: float = ranks.get(Evo.base(n), 1.0)
		parts.append({ "name": n, "fx": Cards.ranked_fx(n, rank), "cost": num(Cards.ranked_cost(n, rank)) })
	if parts[0].fx == null or parts[1].fx == null: return {}
	var lead: float = LEAD[parts[0].fx.k] - LEAD[parts[1].fx.k]
	if lead > 0.0 or (lead == 0.0 and parts[1].cost > parts[0].cost): parts.reverse()
	var a: Dictionary = parts[0]
	var b: Dictionary = parts[1]
	var once := _is_spent(p.by)
	var made: Array = _seed(a, b, p.by, ranks) if a.fx.get("sow") != null or b.fx.k == "turret" and b.fx.get("sow") != null else _fused(a, b, once)
	var els := []
	for el in [Cards.element_of(a.name), Cards.element_of(b.name)]:
		if el != "Neutral" and not els.has(el): els.append(el)
	var card := { "name": name, "collection": Cards.CARD[a.name].collection, "element": els[0] if els else "Neutral", "type": Cards.CARD[a.name].type,
		"cost": maxf(a.cost, b.cost), "rarity": "Fused", "text": made[1] + (" One use per siege." if once else ""), "token": true, "fused": [a.name, b.name] }
	if els.size() > 1: card.element2 = els[1]
	Cards.CARD[name] = card
	return made[0]


## The fused cards that anything in here names.
static func names_in(v: Variant) -> Array:
	if v is String: return [v] if is_fused(v) else []
	var out := []
	if v is Dictionary: v = v.values()
	if v is Array: for x in v: if x is String or x is Dictionary or x is Array: out.append_array(names_in(x))
	return out


## Is this card one of these, or is a fused one's leading part?
static func led_by(name: String, those: Dictionary) -> bool:
	if those.has(name): return true
	var parts = Cards.CARD.get(name, {}).get("fused")
	return parts != null and those.has(parts[0])


## The behaviour and text of two parts together; `a` leads.
static func _fused(a: Dictionary, b: Dictionary, once: bool) -> Array:
	var na: String = a.name
	var nb: String = b.name
	match a.fx.k + "+" + b.fx.k:
		"turret+turret":
			return [merge_turrets(a.fx, b.fx, a.cost, b.cost),
				"One turret with the damage and shot effects of both " + na + " and " + nb + ", and the longer range of the two."]
		"turret+fort":
			return [_with(a, { "under": nb }), na + " with " + nb + " on the same pad. " + nb + " activates at once and lasts as long as the turret stands."]
		"turret+equip":
			return [_with(a, { "built": nb }), na + " with " + nb + " built in. The effect of " + nb + " is doubled."]
		"turret+spell":
			return [_with(a, { "cast": { "name": nb, "pow": 0.5 } }), na + " that also casts " + nb + " once a wave, at half strength."]
		"fort+fort":
			var last := maxf(a.fx.get("last", 9.0), b.fx.get("last", 9.0))
			return [_with(a, { "also": nb, "last": last, "arm": minf(a.fx.get("arm", 1.0), b.fx.get("arm", 1.0)) }),
				na + " and " + nb + " on the same pad. Both last as long as the longer of the two."]
		"fort+equip":
			return [_with(a, { "gives": nb }), na + " that also gives the effect of " + nb + " to the turrets in range."]
		"fort+spell":
			return [_with(a, { "armNow": true, "cast": { "name": nb, "pow": 0.5 } }), na + " that activates at once and also casts " + nb + " once a wave, at half strength."]
		"equip+equip":
			return [_with(a, { "also": nb }), "One equip with the effects of both " + na + " and " + nb + "."]
		"equip+spell":
			return [_with(a, { "shotCast": { "name": nb, "pow": 0.25, "every": 10.0 } }), na + ". Every 10th shot also casts " + nb + " at quarter strength."]
	return [_both_spells(a, b, once), "Casts " + na + " and " + nb + " together, and counts as 2 links of the Chain."]


static func _with(part: Dictionary, more: Dictionary) -> Dictionary:
	return part.fx.merged(more, true)


## Two spells in one: what it aims at and shows is the more of the two.
static func _both_spells(a: Dictionary, b: Dictionary, once: bool) -> Dictionary:
	var fx := { "k": "spell", "both": [a.name, b.name] }
	if once: fx.spent = true
	var front := 0.0
	for part in [a.fx, b.fx]:
		front = maxf(front, part.get("front", part.get("nearest", part.get("rain", {}).get("front", 0.0))))
	if front: fx.front = front
	elif a.fx.get("toughest") or b.fx.get("toughest"): fx.toughest = true
	var dmg: float = a.fx.get("dmg", 0.0) + b.fx.get("dmg", 0.0)
	if dmg: fx.dmg = dmg
	if a.fx.get("on") != null or b.fx.get("on") != null: fx.on = J.higher(a.fx.get("on"), b.fx.get("on"))
	return fx


## A Seed fused with a turret or another Seed: it grows, in the longer time of the two, into the fused turret.
static func _seed(a: Dictionary, b: Dictionary, by: String, ranks: Dictionary) -> Array:
	var sow_a = a.fx.get("sow")
	var sow_b = b.fx.get("sow") if b.fx.k == "turret" else null
	var into := joined(sow_a.into if sow_a != null else a.name, sow_b.into if sow_b != null else b.name, by)
	define(into, ranks)
	var sow: Dictionary = sow_a if sow_b == null or sow_a != null and sow_a.n >= sow_b.n else sow_b
	var text: String = Cards.CARD[into].text.trim_suffix(" One use per siege.")
	return [_with(a if sow_a != null else b, { "sow": sow.merged({ "into": into }, true) }),
		"In " + J.s(sow.n) + (" wave" if sow.n == 1.0 else " waves") + ": becomes a fused turret. " + text]


## The fused card two parts make with a Fuse spell.
static func joined(a: String, b: String, by: String) -> String:
	return a + JOIN + b + BY + by
