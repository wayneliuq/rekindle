class_name Fused
## Any two cards become one card, by one rule: the first is the Base, which gives the type, the picture, the place and how long the card
## lasts; the second is the Essence, which adds its whole effect. A fused card is an ordinary card whose name says what it is made of
## ("Spray Tower + Undertow · Water Fusion"): what it does, its cost, text and element are worked out from that name and the ranks of the
## two, so a save only has to keep the name. Cards.CARD knows its face from the moment it is asked for, with the `title` that the player
## reads; what it does is in Fx.of.

const JOIN := " + "
const BY := " · "
const MARK := "¦"  ## in a fused card's text: from here on it is the Essence's part
const TWICE := { "donkeyN": "donkey", "drawN": "drawEvery", "fountainN": "fountain" }  ## how much a card with its like does each time
const HIT := ["single", "pierce", "multi", "splash", "bigsplash"]  ## the wider shot stays
const ON_PLAY := ["onPlay", "discountMaxN", "onPlayMana"]  ## what a turret gives when it is played: CardPlay does it for each part
## Effects that cost you more than Affinity, or that need a card of their own to work: a card that has one can only be the Base.
const ONLY_BASE := ["fallow", "shift", "rot", "spare", "discardAfter", "devour", "grow"]
const LONG := 175  ## signs in a text that still fit a card; a longer one only names its Essence


static func is_fused(name: String) -> bool:
	return name.contains(BY) and name.contains(JOIN)


## The two parts and the Fuse spell of a fused card's name, null for any other card.
static func parts_of(name: String):
	if not is_fused(name):
		return null
	var at := name.find(BY)
	var pair := name.left(at).split(JOIN)
	return { "a": pair[0], "b": pair[1], "by": name.substr(at + BY.length()) }


## The fused card two parts make with a Fuse spell.
static func joined(base: String, essence: String, by: String) -> String:
	return base + JOIN + essence + BY + by


## Can these two be fused, in this order? `a` and `b` are what they do.
static func fits(a: Dictionary, b: Dictionary) -> bool:
	if b.get("sow") != null and a.get("sow") == null: return false  # a Seed grows into something only as the card that stands
	return not ONLY_BASE.any(func(k): return b.get(k))


# ---------------- the name ----------------
## What the player reads: the Essence, then the Base.
static func title(base: String, essence: String) -> String:
	return ("Twin " if base == essence else essence.trim_prefix("The ") + " ") + base.trim_prefix("The ")


# ---------------- the text ----------------
## What is printed on a card, at its rank, with the form it took.
static func _printed(name: String, ranks: Dictionary) -> String:
	var form = Cards.CARD[name].get("say")
	return RankText.ranked_text(Evo.base(name), Cards.CARD[name].text, ranks.get(Evo.base(name), 1.0)) + (" Evolved: " + form if form else "")


## An Essence's words without those about how a card is played.
const PLAYED := [r"Activates in \d+ waves?\. ?", r"^Lasts \d+ waves\. ?", r"Fits [^.]*\. ?", r"Cast for free from your hand when [^.]*\. ?",
	r" ?Enemies ignore Seeds\.", r"Comes from an? [^.]*\. ?"]


static func _low(text: String) -> String:
	return text if text.left(2) == text.left(2).to_upper() else text.left(1).to_lower() + text.substr(1)


static func _an(name: String) -> String:
	return "the " + name.trim_prefix("The ") if name.begins_with("The ") else ("an " if name.left(1) in "AEIOU" else "a ") + name


static func _essence(a: Dictionary, b: Dictionary, fx: Dictionary, ranks: Dictionary, short: bool) -> String:
	var text := _printed(b.name, ranks)
	if b.fx.k != "spell" or a.fx.k != "spell":
		for words in PLAYED: text = J.rx_replace(text, words, func(_m: String): return "", true)
	text = text.strip_edges()
	if a.fx.k == "spell" and b.fx.k != "spell":
		if b.fx.k == "equip": return "For this wave, your strongest turret wears %s." % b.name
		return "For this wave, %s stands %s." % [_an(b.name), "there" if Cards.area_n(a.fx) or a.fx.get("toughest") else "on the path"]
	if b.fx.k == "spell":
		if a.fx.k == "spell":
			if a.name == b.name: return "Cast twice."
			if short: return "Also casts %s." % b.name
			if Cards.area_n(a.fx) or a.fx.get("toughest"): text = _unaimed(text)
			return text.replace(" Once a wave.", "") if _printed(a.name, ranks).contains("Once a wave.") else text
		if short: return "Once a wave: casts %s." % b.name
		return "Once a wave: " + _low(_unaimed(text).replace(" Once a wave.", "").replace(" (once a wave)", "").replace(", once a wave", ""))
	if b.fx.k == "equip" and not fx.get("gives"): return "Wears %s." % b.name if short else text
	var lead := "Turrets in range wear %s." % b.name if b.fx.k == "equip" else "Also %s." % _an(b.name)
	return lead if short or not text else lead + " " + text


## Where the Base is aimed the Essence lands too, and what is cast by itself is not aimed.
static func _unaimed(text: String) -> String:
	return text.replace("Aim. ", "").replace("Aim at an enemy: ", "One enemy takes ").replace("Aim a line across the path. ", "")


static func text_of(a: Dictionary, b: Dictionary, fx: Dictionary, ranks: Dictionary) -> String:
	var base := _printed(a.name, ranks)
	var out := base + " " + MARK + _essence(a, b, fx, ranks, false)
	return out if out.length() <= LONG else base + " " + MARK + _essence(a, b, fx, ranks, true)


# ---------------- what it does ----------------
## Turret + turret: both damages (per second, so a slow and a fast one add up), both shot effects, the longer range, both healths.
static func merge_turrets(a: Dictionary, b: Dictionary, ca: float, cb: float) -> Dictionary:
	var ra: float = a.get("rp", 1.0)
	var rb: float = b.get("rp", 1.0)
	var sps: float = maxf(a.sps, b.sps)
	var more := b.duplicate()
	for k in ON_PLAY: more.erase(k)
	var out: Dictionary = more.merged(a, true)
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
	for k in ["on", "strikeOn"]:
		if a.get(k) != null or b.get(k) != null: out[k] = sum(a.get(k), b.get(k))
	for n in TWICE: if a.get(TWICE[n]) and b.get(TWICE[n]): out[n] = a.get(n, 1.0) + b.get(n, 1.0)
	if a.get("winch") and b.get("winch"): out.winch = J.mix([a.winch, { "every": 1.0 / (1.0 / a.winch.every + 1.0 / b.winch.every) }])
	if (a.get("hitGrow") or b.get("hitGrow")) and (a.get("grows") or b.get("grows")): out.erase("hitGrow")  # one of them grows without being hit
	return out


## The statuses of both together, as two cards side by side would give them.
static func sum(a: Variant, b: Variant) -> Dictionary:
	var out: Dictionary = {} if a == null else a.duplicate()
	for k in (b if b != null else {}): out[k] = out.get(k, 0.0) + b[k]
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
	var a: Dictionary = parts[0]
	var b: Dictionary = parts[1]
	var fx := _seed(a, b, p.by, ranks) if a.fx.get("sow") != null else _fused(a, b)
	var els := []
	for el in [Cards.element_of(a.name), Cards.element_of(b.name)]:
		if el != "Neutral" and not els.has(el): els.append(el)
	var card := { "name": name, "title": title(a.name, b.name), "collection": Cards.CARD[a.name].collection, "element": els[0] if els else "Neutral",
		"type": Cards.CARD[a.name].type, "cost": maxf(a.cost, b.cost), "rarity": "Fused", "text": text_of(a, b, fx, ranks), "token": true,
		"fused": [a.name, b.name] }
	if els.size() > 1: card.element2 = els[1]
	Cards.CARD[name] = card
	return fx


## The fused cards that anything in here names.
static func names_in(v: Variant) -> Array:
	if v is String: return [v] if is_fused(v) else []
	var out := []
	if v is Dictionary: v = v.values()
	if v is Array: for x in v: if x is String or x is Dictionary or x is Array: out.append_array(names_in(x))
	return out


## Is this card one of these, or is a fused one's Base?
static func led_by(name: String, those: Dictionary) -> bool:
	if those.has(name): return true
	var parts = Cards.CARD.get(name, {}).get("fused")
	return parts != null and those.has(parts[0])


## The behaviour of two parts together:
##   cast    casts this spell once a wave
##   under   this Trap works under the turret, as long as it stands
##   built   wears this equip for good; `gives` lets the turrets in range wear it, where the Base can't
##   also    a second Trap or equip in the same card
##   guest   this card works beside what stands or is worn, and with a spell for one wave (Guests)
##   both    the two spells, cast together
static func _fused(a: Dictionary, b: Dictionary) -> Dictionary:
	var add := func(more: Dictionary) -> Dictionary: return a.fx.merged(more, true)
	match a.fx.k + "+" + b.fx.k:
		"turret+turret": return merge_turrets(a.fx, b.fx, a.cost, b.cost)
		"turret+fort": return add.call({ "under": b.name })
		"turret+equip": return add.call({ "built": b.name })
		"fort+equip": return add.call({ "built": b.name } if _wears(a.fx, b.fx) else { "gives": b.name })
		"fort+fort", "equip+equip": return add.call({ "also": b.name })
		"turret+spell", "fort+spell", "equip+spell": return add.call({ "cast": b.name })
		"spell+spell": return _both_spells(a, b)
	return add.call({ "guest": b.name })


## Can a Trap use this equip? What only makes attacks faster or Crits needs a Trap that Bursts. A Linchpin's equips work on every Trap
## it copies. A Monument wears none.
static func _wears(trap: Dictionary, q: Dictionary) -> bool:
	return not trap.get("monument") and wears(trap, q)


static func wears(trap: Dictionary, q: Dictionary) -> bool:
	if q.get("crown"): return false
	if q.get("bite"): return Cards.bursts(trap)
	if trap.get("mimic") or Cards.bursts(trap): return true
	var faster_only: bool = (q.get("rate") or q.get("crit4") or q.get("heatFast")) and q.get("on") == null and not q.get("pierce") and not q.get("mult")
	return not faster_only


## Two spells in one: what it aims at and shows is the more of the two. When and how it can be cast is the Base's.
static func _both_spells(a: Dictionary, b: Dictionary) -> Dictionary:
	var fx := { "k": "spell", "both": [a.name, b.name] }
	for k in ["reflex", "ripen", "choose"]: if a.fx.get(k): fx[k] = a.fx[k]
	for part in [a.fx, b.fx]: for k in ["once", "mark"]: if part.get(k): fx[k] = true
	var front := 0.0
	for part in [a.fx, b.fx]: front = maxf(front, Cards.area_n(part))
	if front: fx.front = front
	elif a.fx.get("toughest") or b.fx.get("toughest"): fx.toughest = true
	var dmg: float = a.fx.get("dmg", 0.0) + b.fx.get("dmg", 0.0)
	if dmg: fx.dmg = dmg
	if a.fx.get("on") != null or b.fx.get("on") != null: fx.on = sum(a.fx.get("on"), b.fx.get("on"))
	return fx


## A Seed as the Base grows into its turret with the Essence. Two Seeds grow into both their turrets.
static func _seed(a: Dictionary, b: Dictionary, by: String, ranks: Dictionary) -> Dictionary:
	var other = b.fx.get("sow")
	var into := joined(a.fx.sow.into, other.into if other != null else b.name, by)
	define(into, ranks)
	return a.fx.merged({ "sow": a.fx.sow.merged({ "into": into }, true) }, true)
