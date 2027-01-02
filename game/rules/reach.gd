class_name Reach
## How far things reach, and what the gear on a turret or a Trap adds up to.

## What equips change about each hit of a turret or a Trap, without any. `boom`, `leap` and the like are shares of the hit's damage.
const HITS := { "critEvery": 0.0, "critMult": 2.0, "vsDrag": 0.0, "vsSoak": 0.0, "vsThorn": 0.0, "vsBurn": 0.0, "perStatus": 0.0, "dice": [], "firstX": 1.0,
	"leap": 0.0, "boom": 0.0, "anyOn": 0.0, "killMana": 0.0, "refire": false, "twice": 0.0 }
## What a Trap without equips has of them.
static var NO_GEAR := J.mix([HITS, { "dmg": 1.0, "on": {}, "rate": 1.0, "reach": 0.0, "under": 0.0, "heat": false, "noOverheat": false, "heatTop": 1.0 }])


## A tower's own range in map units (whole units × 10), else the default for its hit type: read only through reach_of.
static func tower_range(fx: Dictionary) -> float:
	return fx.range * Num.N.rangeUnit if fx.get("range") else Num.N["range"].get(fx.hit, 30.0)


## The equips that work on the turret on pad i: its own, and what a Crown Gear among them brings.
static func equips_of(s: Dictionary, i: float) -> Array:
	var own: Array = J.nn(J.g(J.at(s.slots, i), "equips"), [])
	if own and Evo.is_deal(s.slots[i].card.name): own = Deals.worn(s, s.slots[i], own)
	if not Lane.placed(s, i): return own
	if s.sp.shared: own = own + _shared(s, int(i))
	return own + _crowned(s, int(i), own) if own else own


## Communis: the equips of other turrets and Traps that work on this turret too, as one of the 2 closest.
static func _shared(s: Dictionary, pad: int) -> Array:
	var got := []
	for j in s.slots.size():
		if j == pad: continue
		var on = s.slots[j] if s.slots[j] != null else s.back[j]
		if on == null: continue
		for q in on.get("equips", on.get("gear", [])): if Runes.has(q, "Communis") and closest(s, j, 2).has(pad): got.append(q)
	return got


## The pads of the turrets closest to this one.
static func closest(s: Dictionary, pad: int, n: int) -> Array:
	var all := range(s.slots.size()).filter(func(j): return j != pad and s.slots[j] != null)
	var far := func(j): return RealmMap.gap(Lane.pad_at(s, pad), Lane.pad_at(s, j), Num.N.laneWidth)
	return J.sort(all, func(a, b): return far.call(a) - far.call(b)).slice(0, n)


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


## Adds what an equip does with each hit to `k`. `x` is the part of it that counts (a Crown Gear brings only a share).
static func worn_hits(k: Dictionary, q: Dictionary, x: float) -> void:
	k.vsBurn += q.get("vsBurn", 0.0) * x
	k.vsSoak += q.get("vsSoaked", 0.0) * x
	k.vsThorn += q.get("vsThorned", 0.0) * x
	k.perStatus += q.get("perStatus", 0.0) * x
	k.leap += q.get("leap", 0.0) * x
	k.boom += q.get("boom", 0.0) * x
	k.killMana += q.get("killMana", 0.0) if x >= 1.0 else 0.0
	k.anyOn += ceilf(q.get("anyOn", 0.0) * x)
	k.firstX += (q.get("firstX", 1.0) - 1.0) * x
	if q.get("dice"): k.dice = k.dice + [[q.dice, x]]
	if q.get("refire") and x >= 1.0: k.refire = true
	var part: float = minf(1.0, x)
	if q.get("twice"): k.twice = minf(k.twice, ceilf(q.twice / part)) if k.twice else ceilf(q.twice / part)
	if q.get("critEvery"):
		var nth: float = ceilf(q.critEvery / part)
		k.critEvery = minf(k.critEvery, nth) if k.critEvery else nth
		k.critMult = maxf(k.critMult, q.critMult)


## What an equip adds by what goes on around it, as shares of damage (x) and of attack speed (y). It is one of `n` on its turret or Trap;
## `near` is how many other turrets are in range.
static func worn_now(s: Dictionary, c: Dictionary, q: Dictionary, n: int, around: float) -> Vector2:
	var pow_: float = c.get("pow", 1.0)
	var rate: float = q.get("latelyRate", 0.0) * s.lately.size() + q.get("perNear", 0.0) * around
	if q.get("rateGrow"): rate += q.rateGrow * floorf((s.t - c.get("wornAt", s.t)) / Num.N.roundS)
	if q.get("windS") and s.t - s.roundAt < q.windS: rate += q.windX - 1.0
	var dmg: float = q.get("perOtherEquip", 0.0) * (n - 1) + q.get("perLost", 0.0) * maxf(0.0, s.fort.max - s.fort.hp)
	return Vector2(dmg * pow_, rate * pow_ + Frost.valve(s, q) * c.get("part", 1.0))


## The other turrets a turret or Trap on this pad has in range.
static func near(s: Dictionary, pad: int, far: float) -> Array:
	var out := []
	for j in s.slots.size():
		if j != pad and s.slots[j] != null and s.slots[j].get("sowAt") == null and RealmMap.gap(Lane.pad_at(s, pad), Lane.pad_at(s, j),
			Num.N.laneWidth) <= far: out.append(j)
	return out


static func gear_of(s: Dictionary, f: Dictionary) -> Dictionary:
	if not f.get("gear"): return NO_GEAR
	var g: Dictionary = NO_GEAR.duplicate(true)
	for c in f.gear:
		var q: Dictionary = Fx.of(s, c.name)
		var a: Dictionary = equip_adds(q, c.get("pow", 1.0) * Runes.bond(c, f.get("lvl", 1.0)), c.get("stoke"))
		var pad: int = s.back.find(f) if q.get("perNear") else -1
		var now := worn_now(s, c, q, f.gear.size(), near(s, pad, Num.N.monReach).size() if pad >= 0 else 0)
		g.dmg += a.dmg + c.get("bite", 0.0) + now.x
		g.rate += a.rate + now.y
		for k in J.keys(a.on): g.on[k] = g.on.get(k, 0.0) + a.on[k]
		worn_hits(g, q, 1.0)
		if q.get("pierce"): g.reach = maxf(g.reach, 2.0 if q.pierce >= 4.0 else 1.0)
		if q.get("reach"): g.reach = maxf(g.reach, q.reach)
		if q.get("undertowFirst"): g.under = maxf(g.under, 1.0 if q.undertowFirst is bool else q.undertowFirst)
		if q.get("noOverheat"):
			g.noOverheat = true
			g.heat = true
		if q.get("heatTop"): g.heatTop = maxf(g.heatTop, q.heatTop)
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
	h.dps *= fx.get("evoDps", 1.0) * Num.N.trapDmg
	h.dmg *= Num.N.trapDmg
	h.on = h.on.duplicate()
	for k in fx.get("evoOn", {}): h.on[k] = h.on.get(k, 0.0) + fx.evoOn[k]
	if Evo.is_deal(f.card.name): Deals.on_trap(s, f, h)
	elif s.get("deals") and not Fx.is_monument(s, f.card.name):
		h.dps *= Deals.ruled(s, f)
		h.dmg *= Deals.ruled(s, f)
	return h


static func card_hits(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := { "on": {}, "dps": 0.0, "dmg": 0.0, "banner": 0.0 }
	var fx := Fx.of(s, f.card.name)
	if fx.get("k") != "fort":
		return h
	var pow_: float = f.card.get("pow", 1.0)
	var fp := Fx.f_pow(s, f)
	if fx.get("moat"):
		h.on = { "drag": J.rnd(Num.N.moatDrag * pow_), "soak": J.rnd((Num.N.moatSoak + f.lvl) * pow_) }
		h.dps = Num.N.moatDps * fp
	elif fx.get("shaft"):
		h.dmg = fx.shaft * fp
	elif fx.get("zone"):
		h.on = Fx.pow_on(fx.zone.on, pow_)
		h.dps = fx.zone.get("dps", 0.0) * fp
		h.dmg = fx.get("powder", 0.0) * fp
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
		h.on = J.mix([{ "burn": Fx.whole(s, f, fp) + fx.get("moreBurn", 0.0) }, fx.get("plusOn")])
	elif fx.get("floodgate"):
		h.on = { "undertow": 1.0 }
		h.dmg = Num.N.floodDmg * fp
	elif fx.get("cinderTrap"):
		h.on = J.mix([{ "burn": Fx.whole(s, f, fx.trapBurn * fp) }, fx.get("plusOn")])
	elif fx.get("spikes"):
		h.dmg = fx.spikes * fp * (1.0 + fx.get("killGrow", 0.0) * f.get("kills", 0.0))
	elif fx.get("caldera"):
		h.dmg = fx.caldera * fp
		h.on = Fx.pow_on(fx.get("on", {}), pow_)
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
		return tower_range(fx) + s.eff.rangeAdd * Num.N.rangeUnit
	if fx.get("k") != "fort": return 0.0
	if fx.get("moat"): return Num.N.moatReach * (1.3 if fx.get("moatAt") else 1.0) + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if fx.get("bank"): return Num.N.moatReach * (1.3 if fx.get("rp", 1.0) > 1.0 else 1.0)
	return Num.N.auraReach if fx.get("trench") else 0.0


## How far a turret on the map reaches by itself: its card's range, and what the card was imbued with.
static func reach_t(s: Dictionary, t: Dictionary) -> float:
	return Runes.FAR if Runes.has(t.card, "Oculus") else (reach_of(s, t.card.name) + Imbue.far(s, t)) * Pads.far(t)


## How far the turret on this pad reaches, its equips included (Miner's Lamp).
static func reach_at(s: Dictionary, i: float) -> float:
	var more := 0.0
	for q in equips_of(s, i): more = maxf(more, Fx.of(s, q.name).get("reach", 0.0))
	return reach_t(s, s.slots[i]) + more * Num.N.rangeUnit


## How far a Trap's hits reach, its Pierce equips included.
static func trap_reach_of(s: Dictionary, f: Dictionary) -> float:
	var fx := Fx.of(s, f.card.name)
	var own: float = Num.N.trapReach
	if fx.get("moat") or fx.get("bank") or fx.get("trench"): own = reach_of(s, f.card.name)
	elif Fx.is_wall(f.card.name): own = Num.N.rubbleReach
	if s.get("deals"): own = maxf(own, Deals.wide(s, f))
	return (own + f.get("wide", 0.0) + gear_of(s, f).reach * Num.N.rangeUnit) * (Imbue.WIDE if Imbue.on_has(s, f, "broad") else 1.0) * Pads.far(f)


## The circle drawn around what stands on a pad, in map units, with its equips and what it was imbued with.
static func circle_at(s: Dictionary, pad: int) -> float:
	if s.slots[pad] != null: return reach_at(s, pad)
	var f: Dictionary = s.back[pad]
	if Runes.has(f.card, "Oculus"): return Runes.FAR
	if Fx.is_monument(s, f.card.name): return circle_of(s, f.card.name)
	var fx := Fx.of(s, f.card.name)
	return trap_reach_of(s, f) + (fx.get("evoReach", 0.0) * Num.N.rangeUnit if fx.get("mimic") else 0.0)


## The circle a card would have: a turret's range, or how far a Trap finds enemies or Neighbours; 0 for a Trap that works
## everywhere (Mana Well).
static func circle_of(s: Dictionary, name: String) -> float:
	var own: float = reach_of(s, name)
	if own and Runes.has(Imbue.now(name), "Oculus"): return Runes.FAR
	if own and Imbue.has(Imbue.now(name), "far"): own += Imbue.FAR * Num.N.rangeUnit
	if Imbue.has(Imbue.now(name), "broad"): own *= Imbue.WIDE
	var fx = Fx.of(s, name)
	if own or fx.get("k") != "fort":
		return own
	if ["barrow", "mimic", "zone", "shaft"].any(func(k): return fx.get(k)): return Num.N.trapReach + fx.get("evoReach", 0.0) * Num.N.rangeUnit
	if Fx.is_wall(name): return Num.N.rubbleReach
	if Cards.bursts(fx): return Num.N.trapReach
	return fx.get("watchReach", Num.N.monReach) if fx.get("watchFire") or fx.get("mantlet") else 0.0
