class_name Reach
## How far things reach, and what the gear on a turret or a Trap adds up to.

## What a Trap without equips has of them.
const NO_GEAR := { "dmg": 1.0, "on": {}, "rate": 1.0, "reach": 0.0, "critEvery": 0.0, "critMult": 2.0, "under": 0.0, "vsDrag": 0.0,
	"vsSoak": 0.0, "vsThorn": 0.0, "vsBurn": 0.0, "heat": false, "noOverheat": false, "heatFast": 1.0, "heatTop": 1.0 }


## A tower's own range in map units (whole units × 10), else the default for its hit type: read only through reach_of.
static func tower_range(fx: Dictionary) -> float:
	return fx.range * Num.N.rangeUnit if fx.get("range") else Num.N["range"].get(fx.hit, 30.0)


## Lookout Post's range (rank 3: +2).
static func look_reach(fx) -> float:
	return Num.N.monReach + fx.get("lookR", 0.0) * Num.N.rangeUnit


## The equips that work on the turret on pad i: its own, and those a fused Trap beside it gives.
static func equips_of(s: Dictionary, i: float) -> Array:
	var own: Array = J.nn(J.g(J.at(s.slots, i), "equips"), [])
	if not Lane.placed(s, i):
		return own
	var got := []
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		var gives = Fx.of(s, f.card.name).get("gives") if Fx.trap_on(f) else null
		if gives and RealmMap.gap(Lane.pad_at(s, i), Lane.pad_at(s, pair[1]), Num.N.laneWidth) <= Num.N.nbReach:
			got.append({ "uid": f.uid, "name": gives, "disc": 0.0, "pow": Fx.card_pow(s, gives) * Fx.extra(s, f.card) })
	if not own.is_empty(): got.append_array(_crowned(s, int(i), own))
	return own + got if got else own


## What a Crown Gear among a turret's equips brings: a part of every equip on the other turrets (rank 2: and on Traps).
static func _crowned(s: Dictionary, pad: int, own: Array) -> Array:
	var got := []
	for c in own:
		var fx = Fx.of(s, c.name)
		if not fx.get("crown"): continue
		var share: float = fx.crown
		var from := []
		for j in s.slots.size(): if j != pad and s.slots[j] != null: from.append_array(s.slots[j].equips)
		if fx.get("crownTraps"): for p in Lane.forts(s): from.append_array(p[0].get("gear", []))
		for q in from:
			if not Fx.of(s, q.name).get("crown"): got.append(J.mix([q, { "part": share, "pow": q.get("pow", 1.0) * share }]))
	return got


## What one equip adds to its tower at the power it was played with: damage share, fire-rate share and statuses (the one
## owner: the tower's numbers sum these, the equip card's chips show them).
static func equip_adds(q: Dictionary, qp: float, stoke = null) -> Dictionary:
	var on := {}
	for k in q.get("on", {}):
		on[k] = J.rnd(q.on[k] * qp)
	var dmg := 0.0
	if q.get("mult"):
		# Sun Crystal Stoked: its Stoked bonus in place of the Stoke's ×3, times the rest of its power (rank, Temper, Blaze)
		dmg = (q.stokedMult - 1.0) * qp / stoke if stoke != null and stoke > 1.0 and q.get("stokedMult") else (q.mult - 1.0) * qp
	return { "dmg": dmg, "rate": (q.rate - 1.0) * qp if q.get("rate") else 0.0, "on": on }


static func gear_of(s: Dictionary, f: Dictionary) -> Dictionary:
	if not f.get("gear"): return NO_GEAR
	var g: Dictionary = J.mix([NO_GEAR, { "on": {} }])
	for c in f.gear:
		var q: Dictionary = Fx.of(s, c.name)
		var a: Dictionary = equip_adds(q, c.get("pow", 1.0), c.get("stoke"))
		g.dmg += a.dmg + c.get("bite", 0.0)
		g.rate += a.rate + Frost.valve(s, q)
		for k in J.keys(a.on):
			g.on[k] = g.on.get(k, 0.0) + a.on[k]
		if q.get("pierce"):
			g.reach = maxf(g.reach, 2.0 if q.pierce >= 4.0 else 1.0)
		if q.get("reach"): g.reach = maxf(g.reach, q.reach)
		if q.get("crit4"):
			g.critEvery = minf(g.critEvery, q.get("critEvery", 4.0)) if g.critEvery else q.get("critEvery", 4.0)
			g.critMult = maxf(g.critMult, q.get("critMult", 2.0))
		if q.get("undertowFirst"):
			g.under = maxf(g.under, 1.0 if q.undertowFirst is bool else q.undertowFirst)
		g.vsDrag += q.get("vsDragged", 0.0)
		g.vsSoak += q.get("vsSoaked", 0.0)
		g.vsThorn += q.get("vsThorned", 0.0)
		g.vsBurn += q.get("vsBurn", 0.0)
		if q.get("noOverheat"):
			g.noOverheat = true
			g.heat = true
		if q.get("heatFast"):
			g.heat = true
			g.heatFast *= q.heatFast
		if q.get("heatTop"):
			g.heatTop = maxf(g.heatTop, q.heatTop)
	return g


## What a fort does at its level and power, the one owner of these numbers (the sim applies them, badges show them):
## the statuses it puts on an enemy in reach (zone and rubble per tick, traps per trigger), zone or rubble damage per
## second, trap damage per trigger and a Banner's damage share per kind of turret.
static func fort_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h: Dictionary = bare_hits(s, f)
	var g: Dictionary = gear_of(s, f)
	if is_same(g, NO_GEAR):
		return h
	var on: Dictionary = J.mix([h.on])
	if not h.dps and not h.dmg and on.get("burn"):
		on.burn = J.rnd(on.burn * g.dmg)  # a Trap that only Burns: +damage is +Burn
	if not Fx.of(s, f.card.name).get("spikes"):
		for k in J.keys(g.on):
			on[k] = on.get(k, 0.0) + g.on[k]  # spikes put them on with their own
	return J.mix([h, { "on": on, "dps": h.dps * g.dmg, "dmg": h.dmg * g.dmg }])


## A Trap or Monument without its equips, in the form it took.
static func bare_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := card_hits(s, f)
	var fx = Fx.of(s, f.card.name)
	h.dps *= fx.get("evoDps", 1.0)
	for more in [fx.get("rubbleOn"), fx.get("evoOn")]:
		if not more: continue
		h.on = h.on.duplicate()
		for k in more: h.on[k] = h.on.get(k, 0.0) + more[k]
	return h


static func card_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := { "on": {}, "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	var fx := Fx.of(s, f.card.name)
	if fx.get("k") != "fort":
		return h
	var pow_: float = f.card.get("pow", 1.0)
	var fp := Fx.f_pow(s, f)
	if fx.get("moat"):
		h.on = { "drag": J.rnd((Num.N.moatDrag + f.lvl) * pow_), "soak": J.rnd((Num.N.moatSoak + f.lvl) * pow_) }
		h.dps = Num.N.moatDps * fp
	elif fx.get("zone"):
		h.on = Fx.pow_on(fx.zone.on, pow_)
		h.dps = fx.zone.get("dps", 0.0) * fp
		h.dmg = fx.get("powder", fx.get("shaft", 0.0)) * fp
	elif fx.get("bank"):
		h.on = { "drag": J.rnd(2.0 * pow_), "thorns": maxf(1.0, J.rnd(Fx.gm(f.get("grow", 0.0)) * pow_)), "seeded": 1.0 }
		h.dps = 28.0 * fp
	elif Fx.is_wall(f.card.name):
		h.dps = Num.N.wallThorns * fx.get("thornX", 1.0) * fp
		if fx.get("wallOn"):
			h.on = J.mix([{ "drag": J.rnd(2.0 * pow_) }, Fx.pow_on(fx.wallOn, Fx.gm(f.get("grow", 0.0)) * pow_), { "seeded": 1.0 } if fx.get("seedCross") else {}])
			h.dps *= 1.2
		else:
			h.on = { "drag": J.rnd((Num.N.rubbleDrag + f.lvl - 1.0) * pow_) }
	elif fx.get("trench"):
		h.on = J.mix([{ "burn": J.rnd(fp) + fx.get("moreBurn", 0.0) }, fx.get("plusOn")])
	elif fx.get("floodgate"):
		h.on = { "undertow": 1.0 }
		h.dmg = Num.N.floodDmg * fp
	elif fx.get("cinderTrap"):
		h.on = J.mix([Fx.pow_on({ "burn": fx.trapBurn } if fx.get("trapBurn") else { "burn": 2.0, "scorch": 1.0 }, fp), fx.get("plusOn")])
	elif fx.get("spikes"):
		h.dmg = fx.spikes * fp
	elif fx.get("caldera"):
		h.dmg = fx.caldera * fp
	elif fx.get("barrow"):
		h.dps = fx.barrow * fp
	else:
		h.banner = fx.get("banner", 0.0) * Fx.f_mult(s, f)
	return h


## How far a card reaches from its pad, in map units: the one owner of reach. A turret's range at its rank plus Spyglass
## (s.eff.rangeAdd); a Moat's or Fire Trench's zone (Moat rank 2: ×1.3); 0 for the rest. Turrets fire, pulse, find
## Neighbours and are placed with it; the ◎ badge, card detail and drag ring show it.
static func reach_of(s: Dictionary, name: String) -> float:
	var fx := Fx.of(s, name)
	if fx.get("k") == "turret":
		return tower_range(fx) + (s.eff.rangeAdd + (Fx.last_sum(s, "waterReach") if Cards.has_el(name, "Water") else 0.0)) * Num.N.rangeUnit
	if fx.get("k") != "fort": return 0.0
	if fx.get("moat"): return Num.N.moatReach * (1.3 if fx.get("moatAt") else 1.0) + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if fx.get("bank"): return Num.N.moatReach * (1.3 if fx.get("rp", 1.0) > 1.0 else 1.0)
	return Num.N.auraReach if fx.get("trench") else 0.0


## How far a turret on the map reaches by itself: its card's range, and what the card was imbued with.
static func reach_t(s: Dictionary, t: Dictionary) -> float:
	return reach_of(s, t.card.name) + Imbue.far(s, t)


## How far the turret on this pad reaches, its equips included (Miner's Lamp).
static func reach_at(s: Dictionary, i: float) -> float:
	var t: Dictionary = s.slots[i]
	return reach_t(s, t) + J.reduce(t.equips, 0.0, func(a: float, q): return maxf(a, Fx.of(s, q.name).get("reach", 0.0))) * Num.N.rangeUnit


## How far a Trap's hits reach, its Pierce equips included.
static func trap_reach_of(s: Dictionary, f: Dictionary) -> float:
	var fx := Fx.of(s, f.card.name)
	var own: float = Num.N.trapReach
	if fx.get("moat") or fx.get("bank") or fx.get("trench"): own = reach_of(s, f.card.name)
	elif Fx.is_wall(f.card.name): own = Num.N.rubbleReach
	elif fx.get("cairnR"): own = fx.cairnR * Num.N.rangeUnit
	return (own + f.get("wide", 0.0) + gear_of(s, f).reach * Num.N.rangeUnit) * (Imbue.WIDE if Imbue.on_has(s, f, "broad") else 1.0)


## The circle drawn around what stands on a pad, in map units, with its equips and what it was imbued with.
static func circle_at(s: Dictionary, pad: int) -> float:
	if s.slots[pad] != null: return reach_at(s, pad)
	var f: Dictionary = s.back[pad]
	if Fx.is_monument(s, f.card.name): return circle_of(s, f.card.name)
	var fx := Fx.of(s, f.card.name)
	return trap_reach_of(s, f) + (fx.get("evoReach", 0.0) * Num.N.rangeUnit if fx.get("mimic") else 0.0)


## The circle a card would have: a turret's range, or how far a Trap finds enemies or Neighbours; 0 for a Trap that works
## everywhere (Mana Well).
static func circle_of(s: Dictionary, name: String) -> float:
	var own: float = reach_of(s, name)
	if own and Imbue.has(Imbue.now(name), "far"): own += Imbue.FAR * Num.N.rangeUnit
	if Imbue.has(Imbue.now(name), "broad"): own *= Imbue.WIDE
	var fx = Fx.of(s, name)
	if own or fx.get("k") != "fort":
		return own
	if fx.get("cairnR"): return fx.cairnR * Num.N.rangeUnit
	if fx.get("barrow") or fx.get("mimic") or fx.get("zone"): return Num.N.trapReach + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if Fx.is_wall(name): return Num.N.rubbleReach
	if Fx.bursts(fx): return Num.N.trapReach
	if fx.get("lookout"): return look_reach(fx)
	return fx.get("watchReach", Num.N.monReach) if fx.get("watchFire") or fx.get("mantlet") else 0.0
