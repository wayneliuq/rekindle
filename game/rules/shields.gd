class_name Shields
## A turret's Shield: health that is lost before its own. New Shield adds to what is left of the old, up to a part of the turret's full
## health. The castle never has one: a Shield that kept coming back made it free to let a boss through.


## The most Shield a turret holds.
static func most(s: Dictionary, t: Dictionary) -> float:
	var part: float = Num.N.shieldMost
	if Deals.any(s): for d in Deals.made(s): part += d[2].get("dealRoom", 0.0) * d[0].get("ate", 0.0)
	return t.max * part


static func of(t: Dictionary) -> float:
	return t.get("shield", 0.0)


## This turret gets a Shield of this part of its health.
static func give(s: Dictionary, pad: int, part: float) -> void:
	var t: Dictionary = s.slots[pad]
	var was := of(t)
	t.shield = maxf(was, minf(most(s, t), was + t.max * part))
	if t.shield > was: s.fx.append({ "e": "shield", "pad": pad })


static func give_all(s: Dictionary, part: float) -> void:
	for p in Lane.turrets(s): give(s, p[1], part)


## Stone Wall: the closest turrets to its pad.
static func give_closest(s: Dictionary, pad: int, n: int, part: float) -> void:
	var at := Lane.pad_at(s, pad)
	var by: Array = Lane.turrets(s).map(func(p): return [RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth), p[1]])
	for p in J.sort(by, func(a, b): return a[0] - b[0]).slice(0, n): give(s, p[1], part)


## Drowned Bastion: a part for each Affinity, for all turrets.
static func bastion(s: Dictionary, f: Dictionary, fx: Dictionary, held: float) -> void:
	give_all(s, fx.bastionPct * Epic.aff(fx, held) * Fx.f_mult(s, f))


## Keystone: the Shields there are now strike when they break.
static func charge(s: Dictionary, dmg: float) -> void:
	for p in Lane.turrets(s): if of(p[0]): p[0].blast = maxf(p[0].get("blast", 0.0), dmg)


## The Shield takes what it can of a blow. Gives what is left for the turret.
static func takes(s: Dictionary, t: Dictionary, dmg: float) -> float:
	var had := of(t)
	if had <= 0.0 or dmg <= 0.0: return dmg
	t.shield = maxf(0.0, had - dmg)
	if t.shield <= 0.0: _breaks(s, t)
	return maxf(0.0, dmg - had)


static func _breaks(s: Dictionary, t: Dictionary) -> void:
	var pad: float = J.find_ix(s.slots, func(x): return is_same(x, t))
	if pad < 0: return
	s.fx.append({ "e": "shieldbreak", "pad": pad })
	if t.get("blast"):
		_blast(s, pad, "spell:Keystone", "Keystone", 0.0, t.blast)
		t.erase("blast")
	if Deals.any(s): for d in Deals.made(s): if d[2].get("dealWrath"):
		_blast(s, pad, "fort", d[0].card.name, d[0].uid, d[2].dealWrath * Reach.fort_hits(s, d[0]).dps)


## A broken Shield hits every enemy in range of its turret.
static func _blast(s: Dictionary, pad: float, src: String, card: String, uid: float, dmg: float) -> void:
	var from: int = s.fx.size()
	var r := Reach.reach_at(s, pad)
	var was := Hurt.source(s, src, card, uid)
	s.fx.append({ "e": "quake", "pad": pad, "r": r })
	for e in Lane.in_area(s, Lane.pad_at(s, pad), r): Hurt.damage(s, e, dmg)
	s.cast = was
	Hurt.lands(s, from)
