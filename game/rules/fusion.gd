class_name Fusion
# Fusion: any two cards become one card, by one rule per pair of card types. A fused card is an
# ordinary card whose name says what it is made of ("Spray Tower + Undertow · Water Fusion"): its behaviour, cost, text and element are
# worked out from its two parts and registered under that name, so the rest of the sim reads it like any other card, and a save only
# has to keep the name.

static var JOIN: String
static var BY: String
## Which of the two leads: it gives the fused card its type (a turret, then a Trap, then an equip, then a spell; the dearer on a tie).
static var LEAD: Dictionary
static var HIT: Array

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	JOIN = " + "
	BY = " · "
	LEAD = { "turret": 0.0, "fort": 1.0, "equip": 2.0, "spell": 3.0 }
	HIT = ["single", "pierce", "multi", "splash", "bigsplash"]


# type TurretFx = Extract<Fx, { k: 'turret' }>;

# type Rp = { rp?: number };

static func is_fused(name: String) -> bool:
	return name.contains(BY) and name.contains(JOIN)


## The two parts and the Fuse spell of a fused card's name.
static func parts_of(name: String):
	if not is_fused(name):
		return null
	var t1_ = J.split(name, BY)
	var pair = J.at(t1_, 0)
	var by = J.at(t1_, 1)
	var t2_ = J.split(pair, JOIN)
	var a = J.at(t2_, 0)
	var b = J.at(t2_, 1)
	return { "a": a, "b": b, "by": by }


## Whether a Fuse spell's fused card is used once, then gone for the siege.
static func fused_is_spent(by: String) -> bool:
	var f = Cards.FX.get(by)
	return not (((J.g(f, "k") == "spell") and (f.get("fuse") != null)) and (f.get("fuse").spends != "card"))


static func add_on(a = null, b = null) -> Dictionary:
	if a == null: a = {}
	if b == null: b = {}
	var out: Dictionary = J.mix([a])
	for k in J.keys(b):
		out[k] = maxf((out.get(k) if out.get(k) != null else 0.0), b.get(k))
	return out


## Turret + turret: both damages (per second, so a slow and a fast one add up), both shot effects, the longer range, both healths.
static func merge_turrets(a: Dictionary, b: Dictionary, ca: float, cb: float) -> Dictionary:
	var ra: float = a.get("rp") if a.get("rp") != null else 1.0
	var rb: float = b.get("rp") if b.get("rp") != null else 1.0
	var sps: float = maxf(a.sps, b.sps)
	var sum: Callable = func(k: String): return ({ k: (((a.get(k) if a.get(k) != null else 0.0) * ra) + ((b.get(k) if b.get(k) != null else 0.0) * rb)) } if a.get(k) or b.get(k) else {})
	var hit: String = a.hit if (HIT.find(a.hit) >= HIT.find(b.hit)) else b.hit
	var on: Dictionary = add_on(a.get("on"), b.get("on"))
	return J.mix([b, a, {
		"rp": 1.0,
		"dmg": ((((a.dmg * ra) * a.sps) + ((b.dmg * rb) * b.sps)) / float(sps)),
		"sps": sps,
		"hit": hit,
		"range": maxf((a.get("range") if a.get("range") != null else 3.0), (b.get("range") if b.get("range") != null else 3.0)),
		"hpMult": ((((ca + 1.0) * (a.get("hpMult") if a.get("hpMult") != null else 1.0)) + ((cb + 1.0) * (b.get("hpMult") if b.get("hpMult") != null else 1.0))) / float((maxf(ca, cb) + 1.0))),
	}, ({ "pierce": maxf((a.get("pierce") if a.get("pierce") != null else 0.0), (b.get("pierce") if b.get("pierce") != null else 0.0)) } if a.get("pierce") or b.get("pierce") else {}), ({ "multi": maxf((a.get("multi") if a.get("multi") != null else 0.0), (b.get("multi") if b.get("multi") != null else 0.0)) } if a.get("multi") or b.get("multi") else {}), sum.call("perAff"), sum.call("perBurn"), ({ "on": on } if J.keys(on).size() else {}), ({ "strikeOn": add_on(a.get("strikeOn"), b.get("strikeOn")) } if (a.get("strikeOn") != null) or (b.get("strikeOn") != null) else {}), {
		"grow": null,
		"hitGrow": null,
	}, ({ "grows": true } if a.get("hitGrow") or b.get("hitGrow") else {})])


static func num(c) -> float:
	return c if J.is_type(c, "number") else 3.0


## Make sure a fused card exists: registers its behaviour and its card (at the parts' ranks) and returns its name.
static func define_fusion(name: String, ranks = null) -> String:
	if ranks == null: ranks = {}
	var p = parts_of(name)
	if not (p != null):
		return name
	var a = p.get("a")
	var b = p.get("b")
	var rk: Callable = func(n: String): return J.nn(ranks.get(Evo.base(n)), 1.0)
	var fa = Cards.ranked_fx(a, rk.call(a))
	var fb = Cards.ranked_fx(b, rk.call(b))
	if (not (fa != null)) or (not (fb != null)):
		return name
	var ca: float = num(Cards.ranked_cost(a, rk.call(a)))
	var cb: float = num(Cards.ranked_cost(b, rk.call(b)))
	if (LEAD.get(fb.k) < LEAD.get(fa.k)) or ((fa.k == fb.k) and (cb > ca)):
		var t3_ = [b, a]
		a = t3_[0]
		b = t3_[1]
		var t4_ = [fb, fa]
		fa = t4_[0]
		fb = t4_[1]
	var cost_a: float = num(Cards.ranked_cost(a, rk.call(a)))
	var cost_b: float = num(Cards.ranked_cost(b, rk.call(b)))
	var fx = null
	var text = null
	var once: bool = fused_is_spent(p.by)
	var sow_a = fa.get("sow") if (fa.k == "turret") else null
	var sow_b = fb.get("sow") if (fb.k == "turret") else null
	if (sow_a != null) or (sow_b != null):
		var s: Dictionary = (sow_a if (sow_a.n >= sow_b.n) else sow_b) if (sow_a != null) and (sow_b != null) else (sow_a if sow_a != null else sow_b)
		var into: String = define_fusion(((J.join([J.nn(J.g(sow_a, "into"), a), J.nn(J.g(sow_b, "into"), b)], JOIN) + BY) + p.by), ranks)
		fx = J.mix([(fa if sow_a != null else fb), { "sow": J.mix([s, { "into": into }]) }])
		text = "In " + J.s(s.n) + (" wave" if s.n == 1.0 else " waves") + ": becomes a fused turret. " + J.rx_replace(Cards.CARD.get(into).text, r" One use per siege\.$", "", false)
	elif (fa.k == "turret") and (fb.k == "turret"):
		fx = merge_turrets(fa, fb, cost_a, cost_b)
		text = "One turret with the damage and shot effects of both " + a + " and " + b + ", and the longer range of the two."
	elif (fa.k == "turret") and (fb.k == "fort"):
		fx = J.mix([fa, { "under": b }])
		text = a + " with " + b + " on the same pad. " + b + " activates at once and lasts as long as the turret stands."
	elif (fa.k == "turret") and (fb.k == "equip"):
		fx = J.mix([fa, { "built": b }])
		text = a + " with " + b + " built in. The effect of " + b + " is doubled."
	elif fa.k == "turret":
		fx = J.mix([fa, { "cast": { "name": b, "pow": 0.5 } }])
		text = a + " that also casts " + b + " once a wave, at half strength."
	elif (fa.k == "fort") and (fb.k == "fort"):
		fx = J.mix([fa, { "also": b, "last": maxf((fa.get("last") if fa.get("last") != null else 9.0), (fb.get("last") if fb.get("last") != null else 9.0)), "arm": minf((fa.get("arm") if fa.get("arm") != null else 1.0), (fb.get("arm") if fb.get("arm") != null else 1.0)) }])
		text = a + " and " + b + " on the same pad. Both last as long as the longer of the two."
	elif (fa.k == "fort") and (fb.k == "equip"):
		fx = J.mix([fa, { "gives": b }])
		text = a + " that also gives the effect of " + b + " to the turrets in range."
	elif fa.k == "fort":
		fx = J.mix([fa, { "armNow": true, "cast": { "name": b, "pow": 0.5 } }])
		text = a + " that activates at once and also casts " + b + " once a wave, at half strength."
	elif (fa.k == "equip") and (fb.k == "equip"):
		fx = J.mix([fa, { "also": b }])
		text = "One equip with the effects of both " + a + " and " + b + "."
	elif fa.k == "equip":
		fx = J.mix([fa, { "shotCast": { "name": b, "pow": 0.25, "every": 10.0 } }])
		text = a + ". Every 10th shot also casts " + b + " at quarter strength."
	else:
		var sa: Dictionary = fa
		var sb: Dictionary = fb
		var n: float = maxf(J.nn(J.nnf((sa.get("front") if sa.get("front") != null else sa.get("nearest")), func(): return J.g(sa.get("rain"), "front")), 0.0), J.nn(J.nnf((sb.get("front") if sb.get("front") != null else sb.get("nearest")), func(): return J.g(sb.get("rain"), "front")), 0.0))
		fx = J.mix([{ "k": "spell", "both": [a, b] }, ({ "spent": true } if once else {}), ({ "front": n } if n else ({ "toughest": true } if sa.get("toughest") or sb.get("toughest") else {})), ({ "dmg": ((sa.get("dmg") if sa.get("dmg") != null else 0.0) + (sb.get("dmg") if sb.get("dmg") != null else 0.0)) } if ((sa.get("dmg") if sa.get("dmg") != null else 0.0) + (sb.get("dmg") if sb.get("dmg") != null else 0.0)) else {}), ({ "on": add_on(sa.get("on"), sb.get("on")) } if (sa.get("on") != null) or (sb.get("on") != null) else {})])
		text = "Casts " + a + " and " + b + " together, and counts as 2 links of the Chain."
	var all: Array = [Cards.element_of(a), Cards.element_of(b)]
	var els: Array = J.filteri(all, func(e: String, i: float): return ((e != "Neutral") and (all.find(e) == i)))
	var card: Dictionary = J.mix([{ "name": name, "collection": Cards.CARD.get(a).collection, "element": (J.at(els, 0.0) if J.at(els, 0.0) != null else "Neutral"), "type": Cards.CARD.get(a).type, "cost": maxf(cost_a, cost_b), "rarity": "Fused", "text": ((text + " One use per siege.") if once else text), "token": true, "fused": [a, b] }, ({ "element2": J.at(els, 1.0) } if J.at(els, 1.0) else {})])
	Cards.CARD[name] = card
	Cards.FX[name] = fx
	Cards.RANKED[name] = [fx, fx, fx]
	return name


## The fused card two parts make with a Fuse spell.
static func fusion_name(a: String, b: String, by: String) -> String:
	return (((a + JOIN) + b) + BY) + by


