class_name LevelUps
## What a building gives at its level. The one source for its page, its text, and what a card dragged onto it says it would change, so
## they can't differ. Every building gains something with each level.

## How a card's text writes each of them: [what to find, what to put there]. # is the number now. With `_drop` the text says at level 2
## and more what the building does, no longer what a level adds.
const SAID := {
	"◆ each Surge": ["\\+[\\d.]+ ◆", "+# ◆"],
	"seconds between discounts": ["Every [\\d.]+s", "Every #"],
	"discounts that can wait": ["saves up [\\d.]+ such discounts?", "saves up # such discount"],
	"seconds between Water Surges": ["every [\\d.]+s", "every #"],
	"maximum ◆": ["\\+[\\d.]+ to your maximum", "# to your maximum"],
	"crystal speed": ["[\\d.]+% faster", "# faster"],
	"Stoke": ["Stoke [\\d.]+×", "Stoke #"],
	"Affinity for each that Grows": ["\\+[\\d.]+ Affinity", "+# Affinity"],
	"level of the Seeds": ["at the level of this Monument", "at level #"],
	"Affinity for each": ["\\+[\\d.]+ Affinity", "# Affinity"],
	"Affinity every 40s": ["\\+[\\d.]+ Affinity", "# Affinity"],
	"attack speed": ["attack (twice|[\\d.]+×) as", "attack # as"],
	"strength of the copies": ["at [\\d.]+% strength", "at # strength"],
	"Shield": ["Shield of [\\d.]+ (life|lives)", "Shield of # lives"],
	"least Shield": ["at least [\\d.]+ (life|lives)", "at least # lives"],
	"pull": ["back [\\d.]+%", "back #"],
}
## What a text says about levels, true at level 1 only.
const ADDS := ["(,? and|, plus) [^,.]*(\\.\\d+[^,.]*)? for each extra level( of this Monument)?", " Each extra level of this Monument adds [\\d.]+%\\.",
	" Discounts come [\\d.]+% faster for each extra level\\.",
	" for each (extra )?level of this Monument"]

static var _finds := {}


## A building's text with the numbers of its level, for what stands on the pad or else for a new one.
static func write(s: Dictionary, name: String, pad: float, text: String) -> String:
	var on = J.at(s.back, pad) if pad >= 0.0 else null
	if on == null or on.card.name != name:
		pad = s.slots.size()
		s = Show.after(s, name, pad)
		on = s.back[pad]
	if on.lvl > 1.0: text = without_adds(text)
	var now := gives(s, int(pad))
	for what in now:
		var said = SAID.get(what)
		if what.begins_with("damage") and Fx.is_monument(s, name): said = ["\\+[\\d.]+% damage", "# damage"]
		elif what in Raised.STACKS.values(): said = ["\\b%s \\d+(\\.\\d+)?" % what, "%s #" % what]
		if said == null or what in ["level of the Seeds", "Affinity every 40s"] and on.lvl == 1.0: continue
		var put: String = said[1].replace("#", "twice" if now[what] == "2×" and what == "attack speed" else now[what])
		if now[what] == "1": put = put.trim_suffix("lives") + ("life" if put.ends_with("lives") else "")
		elif put.ends_with("discount"): put += "s"
		text = _find(said[0]).sub(text, put)
	return text


static func without_adds(text: String) -> String:
	for one in ADDS: text = _find(one).sub(text, "")
	return text


static func _find(pattern: String) -> RegEx:
	if not _finds.has(pattern): _finds[pattern] = RegEx.create_from_string(pattern)
	return _finds[pattern]


## What playing this card on the building of the same name changes: its new "level", and "lines" of [what, now, then].
static func change(s: Dictionary, pad: int, name: String) -> Dictionary:
	var then := Show.after(s, name, pad)
	return { "level": Board.stands(then, pad).lvl, "lines": _differ(gives(s, pad), gives(then, pad)) }


## The same for the next plain card of its name.
static func next(s: Dictionary, pad: int) -> Array:
	return change(s, pad, card_of(Board.stands(s, pad))).lines


## The card that levels it up.
static func card_of(on: Dictionary) -> String:
	return J.orr(on.card.get("sprout"), Evo.base(on.card.name))


static func _differ(now: Dictionary, then: Dictionary) -> Array:
	return then.keys().filter(func(what): return now.get(what) != then[what]).map(func(what): return [what, now.get(what, "0"), then[what]])


## What the building on this pad gives now: { what: how much }.
static func gives(s: Dictionary, pad: int) -> Dictionary:
	var on: Dictionary = Board.stands(s, pad)
	if on.has("equips"):
		return { "damage/second": big(Show.pad_numbers(s, pad).dps), "health": big(Board.tower_hp(s, on.card.name, on.lvl, on.equips.size())) }
	return _monument(s, on) if Fx.is_monument(s, on.card.name) else _trap(s, on)


static func _trap(s: Dictionary, f: Dictionary) -> Dictionary:
	var h := Reach.fort_hits(s, f)
	var fx := Fx.of(s, f.card.name)
	var out := {}
	if fx.get("wall"): out["lives"] = "+" + J.s(Board.wall_add(s, f))
	if h.dmg: out["damage"] = big(h.dmg * Hurt.all_x(s))
	if h.dps: out["damage/second"] = big(h.dps * Hurt.all_x(s))
	for k in h.on:
		if k == "undertow": out["pull"] = _share(h.on[k] * Num.N.undertowPer / 100.0)
		else: out[k.capitalize()] = J.s(h.on[k])
	if fx.get("bastionPct"):
		out["Shield"] = _tenth(Num.N.lives * fx.bastionPct * Fx.f_pow(s, f))
		out["least Shield"] = J.s(Hurt.lives(fx.bastionPct * fx.affLeast * Fx.f_pow(s, f)))
	elif fx.get("quarry"): out["Shield"] = J.s(Hurt.lives(fx.quarry * Fx.f_pow(s, f)))
	elif fx.get("mimic"): out["strength of the copies"] = _share(fx.mimic * Fx.f_mult(s, f))
	return out


static func _monument(s: Dictionary, f: Dictionary) -> Dictionary:
	var fx := Fx.of(s, f.card.name)
	var x := Fx.f_mult(s, f)
	var out := {}
	if fx.get("cistern"): out["◆ each Surge"] = J.s(Mana.cistern_gives(f, fx))
	if fx.get("manaWell"):
		out["seconds between discounts"] = _secs(Traps.well_s(f, fx))
		out["discounts that can wait"] = J.s(f.lvl)
	if fx.get("moonEvery"): out["seconds between Water Surges"] = _secs(fx.moonEvery / x)
	if fx.get("watchFire"): out["damage"] = "+" + _share(fx.get("watchPct", Num.N.watchPct) * x)
	if fx.get("banner"): out["damage for each different turret"] = "+" + _share(fx.banner * x)
	if fx.get("vault"):
		out["maximum ◆"] = "+" + J.s(fx.vault * f.lvl)
		out["crystal speed"] = _share(Flow.fills(s, f))
	if fx.get("sunAltar"): out["Stoke"] = ("%.2f" % Piles.altar_x(s, f)).trim_suffix("0").trim_suffix(".0") + "×"
	if fx.get("tithe"): out["Affinity for each that Grows"] = _tenth(fx.tithe * Fx.lvl_mult(s, f.lvl))
	if fx.get("seedVault"): out["level of the Seeds"] = J.s(f.lvl)
	if fx.get("rich"): out["damage for each Growth"] = "+" + _tenth(fx.rich * x * 100.0) + "%"
	if fx.get("otherAff"): out["Affinity for each"] = "+" + J.s(fx.otherAff + f.lvl - 1.0)
	if fx.get("strong"): out["damage for each Affinity"] = "+" + _tenth(fx.strong * x * 100.0) + "%"
	if fx.get("store"): out["Affinity every 40s"] = "+" + J.s(f.lvl - 1.0)
	if fx.get("allRate"): out["attack speed"] = _tenth(1.0 + fx.allRate * x) + "×"
	if fx.get("allDmg"): out["damage"] = "+" + _share(fx.allDmg * x)
	return out


static func _share(x: float) -> String:
	return "%d%%" % roundi(x * 100.0)


static func _tenth(x: float) -> String:
	return ("%.1f" % x).trim_suffix(".0")


static func _secs(x: float) -> String:
	return _tenth(x) + "s"


## A number whole up to 100,000, so that every level shows.
static func big(x: float) -> String:
	return J.s(roundf(x)) if x < 100000.0 else Look.short(x)
