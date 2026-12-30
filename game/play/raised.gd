class_name Raised
## The numbers of a card in the hand that playing it now would raise: by a Stoke, by growing in the hand, by a Recall or by the cards
## played just before. They stand out as a raised cost does, and burn when a Stoke raised them. `c.ready` (Show.ready) says how much.

const COLOR := Color("ffa24a")
const COST := Color("9c1d0c")  ## a raised cost on the gem
const HOT := Color("fff0b8")  ## a number that burns
const EMBER := Color("8a2a10")  ## and what is behind the number
const GEM := Color(1.0, 0.6, 0.42)  ## tints the gem of a cost that burns
const THIRD := "Third card"  ## the pill of a spell that would pay out now
const UP := "\uE000"  ## stand around a raised number in a text until it is drawn
const END := "\uE001"
const DONE := "\uE002"
## Where effects keep the stacks that grow with a card's power. The others stay as printed.
const GROWS := ["on", "line", "walkOn", "hotOn", "burstOn", "crowdOn", "hedge", "delve", "next", "field", "arrive"]
const STACKS := { "soak": "Soak", "drag": "Drag", "burn": "Burn", "thorns": "Thorns", "chill": "Chill" }

static var _word := RegEx.create_from_string("\\b(Soak|Drag|Burn|Thorns|Chill) (\\d+)\\b")
static var _digit := RegEx.create_from_string("[\\d.,]*\\d(k|M)?")


## The card without what playing it now would add.
static func plain(c: Dictionary) -> Dictionary:
	var out := c.duplicate()
	out.erase("ready")
	return out


## Does a Stoke raise this card?
static func hot(c: Dictionary) -> bool:
	return c.get("ready", {}).get("stoke", 1.0) * c.get("ready", {}).get("blaze", 1.0) > 1.0


## What raises this card, as pills.
static func why(s: Dictionary, c: Dictionary) -> Array:
	var its: Dictionary = c.get("ready", {})
	if not its: return []
	var out := []
	for k in ["stoke", "blaze"]: if its[k] > 1.0: out.append("Stoke %s×" % J.s(its[k]))
	if Piles.ripens(s, c) and c.get("rip"): out.append("Grown for %ss" % J.s(c.rip * Num.N.roundS))
	if c.get("boost", 1.0) > 1.0: out.append("%s× stronger" % J.s(c.boost))
	if its.lately > 1.0: out.append("+%d%% for %d card%s" % [roundi((its.lately - 1.0) * 100.0), s.lately.size(), "" if s.lately.size() == 1 else "s"])
	if its.third: out.append(THIRD)
	return out


## The number chips, those that differ from the card's usual ones marked.
static func chips(now: Array, usual: Array, c: Dictionary) -> Array:
	for one in now:
		var was = J.find(usual, func(x): return x.icon == one.icon)
		if was == null or one.t != was.t: one.up = "hot" if hot(c) else "up"
	return now


## A card's text with every number that grows with its power, the changed ones between marks. `usual` is the text without `c.ready`.
static func text(s: Dictionary, c: Dictionary, usual: String, now: String) -> String:
	now = Imbue.read(c, func(): return _grown(s, c, now))
	var was := usual.split(" ")
	var words := now.split(" ")
	if was.size() != words.size(): return now
	for i in words.size():
		if words[i] == was[i] or not (_digit.search(was[i]) or was[i] == "twice"): continue
		words[i] = _digit.sub(words[i], UP + "$0" + END)
	return " ".join(words)


static func colored(text_: String) -> String:
	return text_.replace(UP, "[color=#%s]" % COLOR.to_html(false)).replace(END, "[/color]")


## The numbers a text writes out: stacks, shares of health, damage and speed, and mana.
static func _grown(s: Dictionary, c: Dictionary, text_: String) -> String:
	var fx := Fx.of(s, c.name)
	var x: float = Fx.card_pow(s, c.name) * Show.shown_x(c.name)
	text_ = _stacks(s, c, fx, x, text_)
	for one in _shares(fx, x) + (_equip(fx, x, Show.stoke_of(c.name)) if fx.get("k") == "equip" else []):
		# DONE before a new number keeps the next pattern from finding it
		var find := RegEx.create_from_string(one[0].replace("#", _short(one[1])))
		text_ = find.sub(text_, one[2].replace("#", DONE + _short(one[3])), true)
	if fx.get("rain", {}).get("perMana") and Show.stoke_of(c.name) > 1.0:  # a Stoked All-in card counts half its mana
		text_ = text_.replace("Lasts %ss" % J.s(fx.rain.s), "Lasts %ss" % J.s(fx.rain.s * 0.5))
	return text_.replace(DONE, "")


static func _short(n: float) -> String: return ("%.1f" % n).trim_suffix(".0")


static func _stacks(s: Dictionary, c: Dictionary, fx: Dictionary, x: float, text_: String) -> String:
	var had := {}
	var has := {}
	if fx.get("k") == "fort":
		had = Imbue.read(plain(c), func(): return Show.card_numbers(s, c.name)).on
		has = Show.card_numbers(s, c.name).on
	var out := ""
	var at := 0
	for m in _word.search_all(text_):
		var k: String = STACKS.find_key(m.get_string(1))
		var n := float(m.get_string(2))
		var to := n
		if had.get(k) == n: to = has[k]
		elif _holds(fx, k, n): to = J.rnd(n * x)
		out += text_.substr(at, m.get_start(2) - at) + J.s(to)
		at = m.get_end()
	return out + text_.substr(at)


## Does the effect give n stacks of k somewhere that grows with the card's power?
static func _holds(fx: Variant, k: String, n: float) -> bool:
	if fx is Array: return fx.any(func(one): return _holds(one, k, n))
	if not fx is Dictionary: return false
	if fx.get("vent") == n and k == "burn": return true
	return GROWS.any(func(key):
		var v = fx.get(key)
		return v is Dictionary and v.get(k) == n or _holds(v, k, n))


## [how the text writes a number (#), the number, how to write the new one, the new one]
static func _shares(fx: Dictionary, x: float) -> Array:
	var out := []
	var share := func(find: String, put: String, n: Variant) -> void:
		if n: out.append([find, n * 100.0, put, n * 100.0 * x])
	var life := func(find: String, part: Variant, put := "") -> void:  # whole lives, as Hurt.lives
		if part: out.append([find, Hurt.lives(part), put if put else find.replace("\\", ""), Hurt.lives(part * x)])
	var heal: float = fx.get("repair", 0.0)
	life.call("\\+# li", heal)
	for d in J.arr(fx.get("delve")): life.call("\\+# lives and", d.get("repair"))
	share.call("heal(s?) #%", "heal$1 #%", heal)
	if fx.get("towerRepair"): share.call("heal(s?) #%", "heal$1 #%", heal + fx.towerRepair)  # turrets get both
	share.call("plus #% for", "plus #% for", fx.get("repairPerDrag"))
	for d in J.arr(fx.get("delve")): share.call("#% instead", "#% instead", d.get("repair"))
	life.call("Shield of #", fx.get("shield"))
	life.call("Shield of #", fx.get("quarry", 0.0) * Num.N.fortPow)
	if fx.get("bastion"): out.append(["at least #", fx.affLeast, "at least #", J.rnd(fx.affLeast * x)])
	if fx.get("k") == "fort": life.call("\\+# li", fx.get("wall", 0.0) * Num.N.wallLives * Num.N.fortPow)
	for k in ["lookout", "allDmg", "banner", "rich", "strong"]: share.call("\\+#% damage", "+#% damage", fx.get(k))
	if fx.get("watchFire"): share.call("\\+#% damage", "+#% damage", fx.get("watchPct", Num.N.watchPct))
	if fx.get("allRate") == 1.0: out.append(["twice as", 0.0, "#× as", 1.0 + x])
	if fx.get("mantlet"):  # as Traps.guard_at
		for k in [1.0, Num.N.mantletRanged]:
			out.append(["#% less", fx.mantlet * k * 100.0, "#% less", minf(0.8, fx.mantlet * k * minf(1.6, x)) * 100.0])
	for k in ["mana", "onPlayMana"]: if fx.get(k): out.append(["\\+# ◆", fx[k], "+# ◆", J.rnd(fx[k] * x)])
	for k in ["manaWell", "signalPyre", "sunAltar", "hearth"]:
		if not fx.get(k): continue
		var every: float = fx.get("wellEvery" if k == "manaWell" else "every", 20.0)
		out.append(["Every #s", every, "Every #s", every / x])
	if fx.get("k") == "spell" and fx.get("on"):
		if fx.on.get("stun"): out.append(["Stun #s", fx.on.stun * 0.5, "Stun #s", J.rnd(fx.on.stun * x) * 0.5])
		var back: float = fx.on.get("undertow", 0.0)
		if back: out.append(["back #%", back * Num.N.undertowPer, "back #%", J.rnd(back * x) * Num.N.undertowPer])
	return out


static func _equip(fx: Dictionary, x: float, stoke: float) -> Array:
	var adds := Reach.equip_adds(fx, x, stoke)
	var out := []
	if fx.get("stokedMult") and stoke > 1.0:  # Sun Crystal: the Stoke swaps its bonus
		out.append(["\\+#% damage, or .*", (fx.mult - 1.0) * 100.0, "+#%% damage with your Stoke %s× now." % J.s(stoke), adds.dmg * 100.0])
	elif fx.get("mult"): out.append(["\\+#% damage(?! to)", (fx.mult - 1.0) * 100.0, "+#% damage", adds.dmg * 100.0])
	if fx.get("rate") == 2.0: out.append(["twice as", 0.0, "#× as", 1.0 + adds.rate])
	elif fx.get("rate"): out.append(["#% faster", (fx.rate - 1.0) * 100.0, "#% faster", adds.rate * 100.0])
	return out


## What a pill of why() says when it is tapped, or nothing for another word.
static func meaning(word: String) -> String:
	if word.begins_with("Grown "):
		return "This card Grows in your hand: +%d%% strength for every 20s there, until you play the card." % roundi(Num.N.ripePer * 100.0)
	if word == THIRD: return "You played 2 other cards in the last %ss, so this spell pays out if you play this card now." % J.s(Num.N.latelyS)
	if word.contains("% for "):
		return "You played so many other cards in the last %ss. Each one raises the damage of this spell." % J.s(Num.N.latelyS)
	if word.ends_with("× stronger"): return "The next time you play this card, all its effects are this much stronger."
	return ""
