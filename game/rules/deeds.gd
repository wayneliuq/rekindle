class_name Deeds
# Deeds, Foes and Decrees (Chronicle spec §4-§5): conditions over the Ledger and the save, checked often,
# each tier done once, paid when the player presses Claim. Pure: no DOM.

static var FOES: Array
static var REALM_BOSSES: Dictionary
## Kill tiers I-V: mobs 100 / 1k / 10k / 100k / 1M, bosses 1 / 5 / 25 / 100 / 500.
static var FOE_TIERS: Dictionary
static var DEEDS: Array
static var FOE_DEEDS: Array
static var ALL_DEEDS: Array
static var DEED: Dictionary
static var GROUPS: Array
## Live checks for deeds about one siege (read while it runs and when it ends).
static var CHECKS: Dictionary
static var ROMAN: Array
static var DECREE_REFILL_MS: float

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	FOES = J.data("foes.json")
	REALM_BOSSES = J.set_of(["Drownmother", "Solmara"])
	FOE_TIERS = { "mob": [100.0, 1000.0, 10000.0, 100000.0, 1000000.0], "boss": [1.0, 5.0, 25.0, 100.0, 500.0] }
	DEEDS = J.data("deeds.json")
	FOE_DEEDS = FOES.map(foe_deed)
	ALL_DEEDS = J.cat([DEEDS, FOE_DEEDS])
	DEED = J.from_entries(ALL_DEEDS.map(func(x): return [x.id, x]))
	GROUPS = ["Siege", "Board", "Cards", "Elements", "Foes", "Kindling", "Secret"]
	CHECKS = {
		"untouched": func(s): return ((s.wave >= 30.0) and (not (s.led.get("f:dmg") and (s.led.get("f:dmg") <= 30.0)))),
		"pureWater": func(s): return (((s.wave >= 50.0) and ((s.led.get("p") if s.led.get("p") != null else 0.0) > 0.0)) and (s.led.get("p:water") == s.led.get("p"))),
		"pureFire": func(s): return (((s.wave >= 50.0) and ((s.led.get("p") if s.led.get("p") != null else 0.0) > 0.0)) and (s.led.get("p:fire") == s.led.get("p"))),
		"noSpell": func(s): return ((s.wave >= 60.0) and (not s.led.get("p:s"))),
		"noTower": func(s): return ((s.wave >= 40.0) and (not s.led.get("tb"))),
		"cursed": func(s): return ((s.wave >= 100.0) and ((s.led.get("mx:curse") if s.led.get("mx:curse") != null else 0.0) >= 2.0)),
	}
	ROMAN = ["", "I", "II", "III", "IV", "V", "VI"]
	DECREE_REFILL_MS = (4.0 * 3600.0) * 1000.0


# type Reward = { shards?: number; perk?: string; title?: string; look?: string; foeSense?: string };

# type Cond = { key?: string; derived?: string; check?: string };

# export type Deed = { id: string; group: string; name: string; text: string; cond: Cond; tiers: number[]; reward: Reward[]; flavour: string; secret?: boolean; hint?: string; needs?: string };

# type Foe = { id: string; realm: number; name: string; tag: string; trait: string; boss: boolean; lore: string[] };

static func foe_deed(f: Dictionary) -> Dictionary:
	return {
		"id": ("foe:" + f.id),
		"group": "Foes",
		"name": f.name,
		"text": ("Defeat " + f.name + " {n} times."),
		"cond": { "key": ("k:" + f.id) },
		"tiers": (FOE_TIERS.boss if f.boss else FOE_TIERS.mob),
		"flavour": f.tag,
		"needs": (("realm:" + J.s(f.realm + 1.0)) if f.realm else null),
		"reward": [{ "shards": ((20.0 if REALM_BOSSES.has(f.id) else 5.0) if f.boss else 3.0) }, { "shards": 5.0 }, { "shards": 10.0 }, { "shards": 20.0 }, { "shards": 30.0, "foeSense": f.id }],
	}


static func sum(o: Dictionary) -> float:
	return J.reduce(J.vals(o), 0.0, func(a: float, b: float): return (a + b))


## The running siege's counters, still to be added on top of the lifetime's. Once a siege is over, endSiege has merged
##  them into the dynasty (it is the only way a siege ends), so nothing reads them on top again: the one owner of
##  "count this siege once". The end-of-siege checks (CHECKS) still read the siege itself.
static func running_led(s = null):
	return s.led if (s != null) and (not s.over) else null


## The number a deed's tiers are measured against.
static func deed_value(d: Dictionary, x: Dictionary, s = null) -> float:
	var c: Dictionary = x.cond
	var m: Dictionary = d.meta
	if c.get("key"):
		return Ledger.read(d.led.life, c.get("key"), running_led(s))
	if c.get("check"):
		return 1.0 if (s != null) and CHECKS.get(c.get("check")).call(s) else 0.0
	var sw1_ = c.get("derived")
	if sw1_ == "owned":
		return J.vals(m.owned).filter(func(n: float): return (n > 0.0)).size()
	elif sw1_ == "rank3":
		return J.vals(m.ranks).filter(func(r: float): return (r >= 3.0)).size()
	elif sw1_ == "packs":
		return m.packs
	elif sw1_ == "heirs":
		return d.sieges
	elif sw1_ == "rebirths":
		return m.rebirths
	elif sw1_ == "year":
		return d.year
	elif sw1_ == "research":
		return sum(m.research)
	elif sw1_ == "realms":
		return m.realms
	elif sw1_ == "heirlooms":
		return J.set_of(J.cat([J.keys(d.led.life), J.keys(J.nn(running_led(s), {}))]).filter(func(k: String): return k.begins_with("hl:"))).size()
	return 0.0


## A deed shows once its realm (or system) exists.
static func deed_visible(d: Dictionary, x: Dictionary) -> bool:
	return (not x.get("needs")) or ((d.meta.realms >= (J.num(J.sslice(x.get("needs"), 6.0)))) if x.get("needs").begins_with("realm:") else (Unlocks.is_open(d, J.sslice(x.get("needs"), 5.0)) if x.get("needs").begins_with("open:") else true))


static func tier_done(d: Dictionary, id: String) -> float:
	return d.deeds.get(id) if d.deeds.get(id) != null else 0.0


## "Master Mason II" (single-tier deeds have no numeral).
static func tier_name(x: Dictionary, tier: float) -> String:
	return (x.name + " " + J.s(J.at(ROMAN, tier))) if (x.tiers.size() > 1.0) else x.name


static func deed_text(x: Dictionary, tier: float) -> String:
	var n: float = J.nnf(J.at(x.tiers, (minf(tier, x.tiers.size()) - 1.0)), func(): return x.tiers[0.0])
	return J.rx_replace(J.replace1(x.text, "{n}", (J.s(n) if (x.cond.get("derived") == "year") else J.loc(n))), r"\b1 (card|turret|castle|realm)s\b", "1 $1", false)


static func key_of(id: String, tier: float) -> String:
	return id + "#" + J.s(tier)


static func parse_key(k: String) -> Dictionary:
	var i: float = k.rfind("#")
	return { "id": J.sslice(k, 0.0, i), "tier": J.num(J.sslice(k, (i + 1.0))) }


## Mark every newly reached tier done and waiting for Claim; returns their keys (id#tier). Idempotent.
static func check_deeds(d: Dictionary, s = null, now = null) -> Array:
	if now == null: now = J.now()
	var out: Array = []
	for x in ALL_DEEDS:
		if not deed_visible(d, x):
			continue
		var cur: float = tier_done(d, x.id)
		if cur >= x.tiers.size():
			continue
		var v: float = deed_value(d, x, s)
		while (cur < x.tiers.size()) and (v >= x.tiers[cur]):
			cur += 1.0
			var k: String = key_of(x.id, cur)
			out.append(k)
			d.claim.append(k)
			decree_done(d, k, now)
		d.deeds[x.id] = cur
	return out


# export type Paid = { key: string; name: string; shards: number; perk?: string; title?: string; look?: string; foeSense?: string };

## What a Decree adds to a tier: set once the tier is reached, worked out while the Decree still runs.
static func decree_bonus(d: Dictionary, key: String) -> float:
	if d.decrees.bonus.get(key) != null: return d.decrees.bonus[key]
	return _bonus_for(key) if d.decrees.slots.has(key) else 0.0


## +50% of the tier's Shards, at least 3.
static func _bonus_for(key: String) -> float:
	var k: Dictionary = parse_key(key)
	return maxf(3.0, J.rnd(((J.nn(J.g(J.at(J.g(DEED.get(k.id), "reward"), (k.tier - 1.0)), "shards"), 0.0)) * 0.5)))


## All that claiming a tier pays, a Decree's bonus included. Screens show this and claim_deed pays this, so the two agree.
static func pays(d: Dictionary, key: String) -> Dictionary:
	var k: Dictionary = parse_key(key)
	var r: Dictionary = J.nn(J.at(J.g(DEED.get(k.id), "reward"), (k.tier - 1.0)), {}).duplicate()
	r.shards = J.nn(r.get("shards"), 0.0) + decree_bonus(d, key)
	return r


## Pay one claimable tier (and its Decree bonus).
static func claim_deed(d: Dictionary, key: String):
	var i: float = d.claim.find(key)
	if i < 0.0:
		return null
	J.splice(d.claim, i, 1.0, [])
	var t2_ = parse_key(key)
	var id = t2_.get("id")
	var tier = t2_.get("tier")
	var x = DEED.get(id)
	if not (x != null):
		return null
	var r: Dictionary = pays(d, key)
	d.decrees.bonus.erase(key)
	var shards: float = r.shards
	d.meta.shards += shards
	d.claims += 1.0
	if r.get("perk") and (not d.perks.has(r.get("perk"))):
		d.perks.append(r.get("perk"))
	if r.get("title") and (not d.titles.has(r.get("title"))):
		d.titles.append(r.get("title"))
	if r.get("look") and (not d.looks.has(r.get("look"))):
		d.looks.append(r.get("look"))
	if r.get("foeSense") and (not d.foeSense.has(r.get("foeSense"))):
		d.foeSense.append(r.get("foeSense"))
	d.deedLog.push_front(("Year " + J.s(d.year) + ": " + tier_name(x, tier)))
	J.resize(d.deedLog, minf(d.deedLog.size(), 40.0))
	return { "key": key, "name": tier_name(x, tier), "shards": shards, "perk": r.get("perk"), "title": r.get("title"), "look": r.get("look"), "foeSense": r.get("foeSense") }


static func claim_all(d: Dictionary) -> Array:
	return J.slice(d.claim).map(func(k: String): return claim_deed(d, k)).filter(func(p): return (p != null))


## Everything the Chronicle gives the next siege (deed perks + Foe-sense).
static func chronicle_effects(d: Dictionary) -> Dictionary:
	return Effects.effects_of(d.perks, d.foeSense)


static func perk_name(id: String) -> String:
	return J.nn(J.g(Effects.PERKS.get(id), "name"), id)


# ---------------- Decrees (spec §5) ----------------
# export type Decrees = { slots: (string | null)[]; refill: number[]; reroll: string; bonus: Record<string, number> };

static func new_decrees() -> Dictionary:
	return { "slots": [null, null, null], "refill": [0.0, 0.0, 0.0], "reroll": "", "bonus": {} }


## Candidates: the next tier of visible, non-secret deeds (not foes), best progress first, one per group.
static func decree_candidates(d: Dictionary, s = null) -> Array:
	var busy: Dictionary = J.set_of(J.truthy(d.decrees.slots).map(func(k): return parse_key(k).id))
	var list: Array = []
	for x in DEEDS:
		if ((x.get("secret") or busy.has(x.id)) or (not deed_visible(d, x))) or x.cond.get("check"):
			continue
		var cur: float = tier_done(d, x.id)
		if cur >= x.tiers.size():
			continue
		var r: float = deed_value(d, x, s) / float(x.tiers[cur])
		list.append({ "k": key_of(x.id, (cur + 1.0)), "r": (0.0 if (r >= 1.0) else r), "g": x.group })
	J.sort(list, func(a, b): return J.orf(J.orf(((1.0 if (b.r >= 0.2) else 0.0) - (1.0 if (a.r >= 0.2) else 0.0)), func(): return (b.r - a.r)), func(): return J.cmp(a.k, b.k)))
	return list.map(func(c): return c.k)


## Fill empty Decree slots whose refill time has passed. Returns true if anything changed.
static func refresh_decrees(d: Dictionary, now = null, s = null) -> bool:
	if now == null: now = J.now()
	if not Unlocks.is_open(d, "decrees"):
		return false
	var changed: bool = false
	for i in d.decrees.slots.size():
		if J.at(d.decrees.slots, i) or (now < d.decrees.refill[i]):
			continue
		var groups: Dictionary = J.set_of(J.truthy(d.decrees.slots).map(func(k): return J.g(DEED.get(parse_key(k).id), "group")))
		var pick = J.find(decree_candidates(d, s), func(k: String): return (not groups.has(J.g(DEED.get(parse_key(k).id), "group"))))
		if pick:
			d.decrees.slots[i] = pick
			changed = true
	return changed


## A Decree's deed tier was reached: it pays +50% of that tier's Shards (at least 3) and the slot refills 4 h later.
static func decree_done(d: Dictionary, key: String, now: float) -> void:
	var i: float = d.decrees.slots.find(key)
	if i < 0.0:
		return
	d.decrees.bonus[key] = _bonus_for(key)
	d.decrees.slots[i] = null
	d.decrees.refill[i] = now + DECREE_REFILL_MS


## One free reroll per day: swap a Decree for another.
static func reroll_decree(d: Dictionary, i: float, today: String, s = null) -> bool:
	if (d.decrees.reroll == today) or (not J.at(d.decrees.slots, i)):
		return false
	var old: String = d.decrees.slots[i]
	d.decrees.slots[i] = null
	var groups: Dictionary = J.set_of(J.truthy(d.decrees.slots).map(func(k): return J.g(DEED.get(parse_key(k).id), "group")))
	var pick = J.nnf(J.find(decree_candidates(d, s), func(k: String): return (((k != old) and (not groups.has(J.g(DEED.get(parse_key(k).id), "group")))) and (J.g(DEED.get(parse_key(k).id), "group") != J.g(DEED.get(parse_key(old).id), "group")))), func(): return J.find(decree_candidates(d, s), func(k: String): return (k != old)))
	d.decrees.slots[i] = pick if pick != null else old
	d.decrees.reroll = today
	return true


## Progress toward a deed's next tier, for the book and the Decree strip.
static func progress(d: Dictionary, x: Dictionary, s = null) -> Dictionary:
	var tier: float = tier_done(d, x.id)
	var next: float = x.tiers[minf(tier, (x.tiers.size() - 1.0))]
	var v: float = deed_value(d, x, s)
	return { "tier": tier, "of": x.tiers.size(), "v": minf(v, next), "next": next, "done": (tier >= x.tiers.size()) }


