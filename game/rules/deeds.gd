class_name Deeds
## Deeds and foes of the Chronicle: goals over the counters and the save. Each tier is done once and paid when the player claims it.

const GROUPS := ["Siege", "Board", "Cards", "Fusion", "Elements", "Foes", "Kindling", "Secret"]
const FOE_TIERS := { "mob": [100.0, 1000.0, 10000.0, 100000.0, 1000000.0], "boss": [1.0, 5.0, 25.0, 100.0, 500.0] }
const FUSE_TIERS := [1.0, 5.0, 25.0, 100.0]
## Shards for making each of an element's seven fused cards. A hand of five cards can nearly always make a total of 4-6, often 2-3 and
## 7-8, now and then 1 and 9, and seldom 0 and 10.
const FUSE_PAY := { "easy": [2.0, 4.0, 8.0, 15.0], "fair": [3.0, 6.0, 12.0, 20.0], "hard": [5.0, 10.0, 20.0, 35.0], "rare": [8.0, 15.0, 30.0, 60.0] }
const FUSE_ODDS := ["rare", "hard", "fair", "easy", "fair", "hard", "rare"]  ## by place in Fusion.results
const FUSE_REALM := { "Fire": 2.0, "Earth": 3.0 }  ## the realm that brings the element
const ROMAN := ["", "I", "II", "III", "IV", "V", "VI"]

static var FOES: Array
static var DEEDS: Array
static var ALL_DEEDS: Array  ## DEEDS and one for each foe
static var DEED: Dictionary
## Deeds of one siege, looked at while it runs and when it ends.
static var CHECKS := {
	"untouched": func(s): return _mins(s) >= 5.0 and (not s.led.get("f:dmg") or s.led["f:dmg"] >= s.beganAt + 300.0),
	"pureWater": func(s): return _only(s, "water"),
	"pureFire": func(s): return _only(s, "fire"),
	"noSpell": func(s): return _mins(s) >= 10.0 and not s.led.get("p:s"),
	"noTower": func(s): return _mins(s) >= 5.0 and not s.led.get("tb"),
	"cursed": func(s): return Flow.lived(s) >= 900.0 and _mins(s) > 1.0 and s.led.get("mx:curse", 0.0) >= 2.0,
}

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	FOES = J.data("foes.json")
	DEEDS = J.data("deeds.json")
	for el in ["Water", "Fire", "Earth"]: for i in FUSE_ODDS.size(): DEEDS.append(fuse_deed(el, i))
	var last := {}  # the boss at the end of each realm
	for f in FOES: if f.boss: last[f.realm] = f.id
	ALL_DEEDS = DEEDS + FOES.map(foe_deed.bind(last))
	for x in ALL_DEEDS: DEED[x.id] = x


## The minutes this castle has fought. What a head start skipped is not in it.
static func _mins(s: Dictionary) -> float:
	return (Flow.lived(s) - s.lived0) / 60.0


static func _only(s: Dictionary, element: String) -> bool:
	return _mins(s) >= 10.0 and s.led.get("p", 0.0) > 0.0 and s.led.get("p:" + element) == s.led.p


static func foe_deed(f: Dictionary, last: Dictionary) -> Dictionary:
	var first := 3.0
	if f.boss: first = 20.0 if last.get(f.realm) == f.id else 5.0
	return {
		"id": "foe:" + f.id,
		"group": "Foes",
		"name": f.name,
		"text": "Defeat " + f.name + " {n} times.",
		"cond": { "key": "k:" + f.id },
		"tiers": FOE_TIERS.boss if f.boss else FOE_TIERS.mob,
		"flavour": f.tag,
		"needs": "realm:" + J.s(f.realm + 1.0) if f.realm else "",
		"reward": [{ "shards": first }, { "shards": 5.0 }, { "shards": 10.0 }, { "shards": 20.0 }, { "shards": 30.0, "foeSense": f.id }],
	}


## The deed for making one fused card, the `i`-th of its element.
static func fuse_deed(el: String, i: int) -> Dictionary:
	var name: String = Fusion.results(el)[i]
	return {
		"id": "fuse:" + Fusion.count_key(name),
		"group": "Fusion",
		"name": name,
		"text": "Fuse {n} pairs of %s cards that total %s ◆." % [el, Fusion.span(el, i)],
		"cond": { "key": "fu:" + Fusion.count_key(name) },
		"tiers": FUSE_TIERS,
		"flavour": Cards.CARD[name].lore,
		"needs": "realm:" + J.s(FUSE_REALM[el]) if FUSE_REALM.has(el) else "",
		"reward": FUSE_PAY[FUSE_ODDS[i]].map(func(n): return { "shards": n }),
	}


## The running siege's counters. They join the save's once the siege is over, so after that they no longer count on top.
static func running_led(s: Variant = null) -> Variant:
	return s.led if s != null and not s.over else null


## What a deed's tiers are measured against.
static func deed_value(d: Dictionary, x: Dictionary, s: Variant = null) -> float:
	var c: Dictionary = x.cond
	var m: Dictionary = d.meta
	if c.get("key"): return Ledger.read(d.led.life, c.key, running_led(s))
	if c.get("check"): return 1.0 if s != null and CHECKS[c.check].call(s) else 0.0
	match c.get("derived"):
		"owned": return m.owned.values().filter(func(n): return n > 0.0).size()
		"rank3": return m.ranks.values().filter(func(r): return r >= 3.0).size()
		"packs": return m.packs
		"heirs": return d.sieges
		"rebirths": return m.rebirths
		"year": return d.year
		"research": return m.research.values().reduce(func(sum, n): return sum + n, 0.0)
		"realms": return m.realms
		"heirlooms": return J.once(d.led.life.keys() + J.nn(running_led(s), {}).keys()).filter(func(k): return k.begins_with("hl:")).size()
	return 0.0


## A deed shows once its realm is open, or what it is about. One marked `later` stays hidden: nothing in the game counts for it yet.
static func deed_visible(d: Dictionary, x: Dictionary) -> bool:
	if x.get("later"): return false
	var needs: String = J.nn(x.get("needs"), "")
	if needs.begins_with("realm:"): return d.meta.realms >= needs.substr(6).to_float()
	if needs.begins_with("open:"): return Unlocks.is_open(d, needs.substr(5))
	return true


static func tier_done(d: Dictionary, id: String) -> float:
	return d.deeds.get(id, 0.0)


## "Master Mason II". A deed with one tier has no numeral.
static func tier_name(x: Dictionary, tier: float) -> String:
	return "%s %s" % [x.name, ROMAN[int(tier)]] if x.tiers.size() > 1 else x.name


static func deed_text(x: Dictionary, tier: float) -> String:
	var n: float = x.tiers[int(clampf(tier, 1.0, x.tiers.size())) - 1]
	var text: String = x.text.replace("{n}", J.s(n) if x.cond.get("derived") == "year" else J.loc(n))
	text = J.rx_replace(text, r"\b1 times\b", "once", false)
	return J.rx_replace(text, r"\b1 (card|turret|castle|realm|pair)s\b", "1 $1", false)


static func key_of(id: String, tier: float) -> String:
	return id + "#" + J.s(tier)


static func parse_key(k: String) -> Dictionary:
	var i := k.rfind("#")
	return { "id": k.left(i), "tier": k.substr(i + 1).to_float() }


## Marks every tier reached since the last look as done and waiting for Claim. Returns their keys (id#tier).
static func check_deeds(d: Dictionary, s: Variant = null) -> Array:
	var out := []
	for x in ALL_DEEDS:
		var done := tier_done(d, x.id)
		if done >= x.tiers.size() or not deed_visible(d, x): continue
		var v := deed_value(d, x, s)
		while done < x.tiers.size() and v >= x.tiers[int(done)]:
			done += 1.0
			out.append(key_of(x.id, done))
		d.deeds[x.id] = done
	d.claim.append_array(out)
	return out


## The keys that can be claimed. A deed that only a newer version of the game knows keeps waiting in the save.
static func waiting(d: Dictionary) -> Array:
	return d.claim.filter(func(k): return DEED.has(parse_key(k).id))


## All that claiming a tier pays. Screens show this and claim_deed pays this, so the two agree.
static func pays(key: String) -> Dictionary:
	var k := parse_key(key)
	var r: Dictionary = J.nn(J.at(J.g(DEED.get(k.id), "reward"), k.tier - 1.0), {}).duplicate()
	r.shards = J.nn(r.get("shards"), 0.0)
	return r


## Pays one tier that waits. Returns what it paid with its name, or null.
static func claim_deed(d: Dictionary, key: String) -> Variant:
	if not waiting(d).has(key): return null
	d.claim.erase(key)
	var k := parse_key(key)
	var r := pays(key)
	d.meta.shards += r.shards
	d.claims += 1.0
	for gift in [["perk", d.perks], ["title", d.titles], ["foeSense", d.foeSense]]:
		var it = r.get(gift[0])
		if it and not gift[1].has(it): gift[1].append(it)
	return { "key": key, "name": tier_name(DEED[k.id], k.tier), "shards": r.shards, "perk": r.get("perk"), "title": r.get("title"),
		"foeSense": r.get("foeSense") }


## What the Chronicle gives the next siege: perks of deeds and Foe-sense.
static func chronicle_effects(d: Dictionary) -> Dictionary:
	return Effects.effects_of(d.perks, d.foeSense)


static func perk_name(id: String) -> String:
	return J.nn(J.g(Effects.PERKS.get(id), "name"), id)


## How far a deed's next tier is, for the book.
static func progress(d: Dictionary, x: Dictionary, s: Variant = null) -> Dictionary:
	var tier := tier_done(d, x.id)
	var next: float = x.tiers[int(minf(tier, x.tiers.size() - 1.0))]
	return { "tier": tier, "of": x.tiers.size(), "v": minf(deed_value(d, x, s), next), "next": next, "done": tier >= x.tiers.size() }
