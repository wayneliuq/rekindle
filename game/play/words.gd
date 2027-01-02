class_name Words
## Card texts with live numbers, the number chips a card shows, and keywords that explain themselves.

const DAMAGE := ["dmg", "dps", "per", "perAff", "perBurn", "allIn", "vsBurning", "perRip", "perCast", "perGrow", "muster", "perOther"]
const GLYPHS := { "⚔": "damage", "◎": "range", "↣": "pierce", "♥": "health", "⏳": "timer", "◆": "mana", "✦": "spell", "⛨": "fort" }
const STATUS := { "soak": Color("2c54aa"), "drag": Color("1e6e6e"), "undertow": Color("28488c"), "stun": Color("806c1c"), "burn": Color("a8481a"),
	"scorch": Color("8c2f1a"), "cinder": Color("5a4a48"), "thorns": Color("4c6a22"), "seeded": Color("5d6a1e"), "chill": Color("2f6f96") }
## What each element's Affinity gives.
const PERKS := {
	"Water": { "name": "Water Surge", "color": Color("6fe0c4"), "what": "the most expensive card in your hand costs 1 less" },
	"Fire": { "name": "Fire Surge", "color": Color("ff9a4a"), "what": "your next card costs 1 more and gets Stoke 1.5×" },
	"Earth": { "name": "Earth Surge", "color": Color("a8c66c"), "what": "+2 mana and Draw 1" } }
## What spending water Affinity gives.
const SNAP := { "color": Color("9fd8f4"), "what": "the front enemy freezes for 6s" }
const SIGNS := { "swift": "Swift", "armour": "Armoured", "ranged": "Ranged", "elite": "Elite", "crowd": "Crowd" }

## The kinds of spoils, each a pill that explains itself.
const SPOIL := {
	"Borrowed": "One copy is added to your deck until this castle falls, but not to your collection.",
	"Tempered": "Every copy of this card, also those on the map, is 1.5× stronger until this castle falls.",
	"Remove": "One copy leaves your deck until this castle falls. The card stays in your collection.",
	"Imbued": "This card has powers of its own until this castle falls.",
	"Relic": "Works until this castle falls. Your Relics are above your hand.",
	"One-time": "This card is added to your hand and costs 0. The card is gone for the rest of this siege once you play or discard the card." }

## What every epic card does, told once, on the word Epic. The rules are in epic.gd.
const EPIC := ("Does something each time you play the card, then stands firm. A turret can't be destroyed for %d seconds. A Trap gives all "
	+ "your Traps a level. A Monument draws a card. Both are active immediately. An equip comes back to your hand at its full cost as soon "
	+ "as you play the equip. A spell has Echo: a copy that costs 0 comes to your hand, and is gone once you play or discard the copy.")

## The same in a few words, behind the type of an epic card.
const EPIC_LINE := { "Turret": "indestructible for %ds", "Trap": "+1 level to all your Traps", "Monument": "+1 card each play",
	"Equip": "returns to hand when played", "Spell": "Echo" }

## What is true of every status that stacks.
const STACKS := (" Stacks from different cards add up, but one card can't go past its own number."
	+ " Lasts 4s from turrets and Traps, 12s from spells. New stacks restart the time.")

static var _words := {}
static var _finder: RegEx
static var _number: RegEx
static var _spends := RegEx.create_from_string("[^.]*[Ss]pends? all your ◆[^.]*\\.")
static var _count := RegEx.create_from_string("\\b(Soak|Drag|Burn|Thorns|Chill|Pierce|Stun|Draw) (\\d)")  ## stays on one line
static var _lasts := RegEx.create_from_string("^Lasts \\d+s\\.( |\\n)?")


static func boot() -> void:
	if _finder: return
	for k in J.data("keywords.json"):
		for form in [k.word] + J.arr(k.get("forms")): _words[form] = k
	var forms := _words.keys().filter(func(f): return not _words[f].get("type"))  # Trap and Monument: a tap on the card's type explains them
	forms.sort_custom(func(a, b): return a.length() > b.length())
	_finder = RegEx.create_from_string("\\b(%s)\\b" % "|".join(forms))
	_number = RegEx.create_from_string("\\{([\\d.,]+)\\}")


## What the card does now, at the rank it has in this siege.
static func now_text(s: Dictionary, name: String, pad := -1.0, c := {}) -> String:
	if c:
		var text: String = Imbue.read(c, func(): return now_text(s, name, pad))
		if c.get("ready"): text = Raised.text(s, c, now_text(s, name, pad, Raised.plain(c)), text)
		if c.get("fade"): text = _faded(c, text)
		if c.get("start") or c.get("fade") and c.get("lv0"): text += " Starts at level %s." % J.s(maxf(c.get("start", 1.0), c.get("lv0", 1.0)))
		return _lasts.sub(text, "") if c.get("imb") else text  # its own line says how long
	var form = J.g(Cards.CARD.get(name), "say")
	var printed: String = J.nn(J.g(Cards.CARD.get(name), "text"), "")
	var own := _fill(s, name, Evo.kept(name, RankText.ranked_text(Evo.base(name), printed, rank_of(s, name))), 1.0, pad)
	if Fx.of(s, name).get("k") == "fort": own = LevelUps.write(s, name, pad, own)
	return own + ("\nEvolved: " + told(s, Evo.before(name) if Evo.is_deal(name) else name, form, pad) if form else "") + (
		"\nBargain: " + told(s, name, J.nn(J.g(Cards.CARD.get(name), "deal"), ""), pad) if Evo.is_deal(name) else "")


## What the free copy of an epic spell says: that it Fades, and how much mana it counts where the card itself would spend yours.
static func _faded(c: Dictionary, text: String) -> String:
	return "Fade." + ("\n" if text.begins_with("Enemies:") else " ") + (_spends.sub(text, "Counts as %s ◆ spent." % J.s(c.counts)) if c.has("counts") else text)


## What a form or a bargain says, with its numbers in this siege.
static func told(s: Dictionary, name: String, text: String, pad := -1.0) -> String:
	return _fill(s, name, Evo.told(text, name, rank_of(s, name)), 1.0, pad)


## The line for rank 2 or 3.
static func rank_line(s: Dictionary, name: String, rank: float) -> String:
	return _fill(s, name, J.nn(J.at(J.g(Cards.CARD.get(name), "ranks"), rank - 2.0), ""), rank, -1.0)


static func rank_of(s: Dictionary, name: String) -> float:
	return Fx.rank_in(s, name)


## The stones a card shows for its rank: 0 for a card that has no higher ranks, like a fused one.
static func stones(s: Dictionary, name: String) -> int:
	var ranks: Array = J.nn(J.g(Cards.CARD.get(Evo.base(name)), "ranks"), [])
	return int(rank_of(s, name)) if ranks.any(func(line): return line != "") else 0


## A number in braces is the card's own damage: it is looked up in the card's effect and shown as it lands now.
static func _fill(s: Dictionary, name: String, text: String, line: float, pad: float) -> String:
	if not text.contains("{"): return text
	if not _number: boot()
	var fx := Fx.of(s, name)
	var trap: bool = fx.get("k") == "fort"
	var k: float = 1.0 if trap else Show.text_scale(s, name, pad)
	var out := ""
	var at := 0
	for m in _number.search_all(text):
		var n := float(m.get_string(1).replace(",", ""))
		var least: float = fx.get("affLeast", 1.0) if text.substr(0, m.get_start()).ends_with("minimum ") else 1.0
		n /= least  # what the least Affinity gives: as many times the number for one
		var v: float
		if trap: v = Show.trap_damage(s, name, pad, text.substr(m.get_end()).begins_with(" damage/second"))
		elif n == Num.N.fountainDmg and fx.get("fountain"): v = n * Hurt.all_x(s)
		else: v = _card_number(name, line, n, rank_of(s, name) if line == 1.0 else line) * k
		v *= least
		out += text.substr(at, m.get_start() - at) + ("%s" % snappedf(v, 0.1) if v < 10.0 else LevelUps.big(v) if pad >= 0.0 else Look.short(v))
		at = m.get_end()
	return out + text.substr(at)


static func _card_number(name: String, line: float, n: float, rank: float) -> float:
	var path = _path(Cards.ranked_fx(Evo.base(name), line), n)
	if path == null: return n
	var now = Cards.ranked_fx(name, maxf(line, rank))
	for key in path: now = J.g(now, key)
	return now if now is float or now is int else n


static func _path(fx: Variant, n: float) -> Variant:
	if not fx is Dictionary: return null
	for key in fx:
		var v = fx[key]
		if (v is float or v is int) and float(v) == n and DAMAGE.has(key): return [key]
		var deep = _path(v, n)
		if deep != null: return [key] + deep
	return null


## Rules text as rich text: glyphs become icons, and each keyword can be tapped the first time it appears.
static func rules(text: String, size := 36, skip := "") -> String:
	text = _count.sub(text, "$1\u00A0$2", true)
	var seen := { skip: true }
	var out := ""
	var at := 0
	for m in _finder.search_all(text):
		var k: Dictionary = _words[m.get_string()]
		if seen.has(k.word): continue
		seen[k.word] = true
		out += text.substr(at, m.get_start() - at) + "[color=#9fe6dc][url=%s]%s[/url][/color]" % [k.word, m.get_string()]
		at = m.get_end()
	return icons(out + text.substr(at), size)


static func icons(text: String, size := 36) -> String:
	for g in GLYPHS: text = text.replace(g, "[img=%d]%sicons/%s.png[/img]" % [size, Art.DIR, GLYPHS[g]])
	return Raised.colored(text.replace(RankText.ENEMIES, "[b][color=#ff9a7a]%s[/color][/b]" % RankText.ENEMIES))


static func meaning(word: String) -> String:
	if SPOIL.has(word): return SPOIL[word]
	if word == "Epic": return EPIC % int(Epic.FIRM * Num.N.roundS)
	if Raised.meaning(word): return Raised.meaning(word)
	boot()
	var k: Dictionary = _words.get("Stoke" if word.begins_with("Stoke ") else word, {})
	return k.get("meaning", "") + (STACKS if k.get("stacks") else "")


# ---------------- number chips ----------------
static func _chip(icon: String, t: String, color := Color("33291f")) -> Dictionary:
	return { "icon": icon, "t": t, "c": color }


static func _statuses(on: Variant) -> Array:
	var out := []
	for k in (on if on is Dictionary else {}):
		if on[k] <= 0.0: continue
		var much := J.s(on[k])
		if k == "stun": much = J.s(on[k] * 0.5) + "s"
		elif k == "undertow": much = "%d%%" % roundi(on[k] * Num.N.undertowPer)
		out.append(_chip(k, much, STATUS.get(k, Look.SLATE)))
	return out


## What Temper would change on this card: its numbers now and after, or nothing.
static func tempers(s: Dictionary, name: String) -> Array:
	var had: Array = s.sp.tempered
	s.sp.tempered = had.filter(func(n): return n != name)
	var before := chips(s, name)
	var said := now_text(s, name)
	s.sp.tempered = s.sp.tempered + [name]
	var after := chips(s, name)
	var says := now_text(s, name)
	s.sp.tempered = had
	var out := []
	for i in mini(before.size(), after.size()):
		if before[i].t != after[i].t: out.append(after[i].merged({ "t": "%s → %s" % [before[i].t, after[i].t] }, true))
	if out.is_empty() and said != says: out = after
	if out.is_empty() and Fx.of(s, name).get("repair") and Spoils.gains(s, name):  # the same whole lives, but turrets heal more
		var part: float = Fx.of(s, name).repair + Fx.of(s, name).get("towerRepair", 0.0)
		out.append(_chip("health", "%s%% → %s%%" % [J.s(J.rnd(part * 100.0)), J.s(J.rnd(part * Spoils.TEMPER * 100.0))]))
	return out


## The numbers a card shows, as they land now, from the same rules the battle uses. `c` is the card itself where there is
## one: an imbued card has numbers of its own.
static func chips(s: Dictionary, name: String, pad := -1.0, c := {}) -> Array:
	if c:
		var now: Array = Imbue.read(c, func(): return chips(s, name, pad))
		return Raised.chips(now, chips(s, name, pad, Raised.plain(c)), c) if c.get("ready") else now
	var fx = Fx.of(s, name)
	if fx.is_empty(): return []
	if fx.k == "turret" or fx.k == "fort":
		var built = J.g(J.g(J.nn(J.at(s.slots, pad), J.at(s.back, pad)), "card"), "name") if pad >= 0.0 else null
		var n = Show.pad_numbers(s, pad) if built == name else Show.card_numbers(s, name)
		if n == null: return []
		if n.k == "turret":
			return ([_chip("damage", Look.short(n.dps))] if n.dps else []) + [_chip("range", str(roundi(n.reach / Num.N.rangeUnit)))] + _statuses(n.on)
		var out := []
		if n.dmg: out.append(_chip("spell", Look.short(n.dmg * Hurt.all_x(s))))
		if n.zone: out.append(_chip("damage", Look.short(n.zone * Hurt.all_x(s))))
		if n.banner: out.append(_chip("damage", "+%d%%" % roundi(n.banner * 100.0)))
		return out + _statuses(n.on)
	var pow_: float = Fx.card_pow(s, name) * Show.shown_x(name)
	if fx.k == "equip":
		var a: Dictionary = Reach.equip_adds(fx, pow_, Show.stoke_of(name))
		var out := []
		if J.t(a.get("dmg")): out.append(_chip("damage", "×%s" % snappedf(1.0 + a.dmg, 0.01)))
		if J.t(a.get("rate")): out.append(_chip("timer", "+%d%%" % roundi(a.rate * 100.0)))
		if J.t(fx.get("pierce")): out.append(_chip("pierce", J.s(fx.pierce)))
		return out.slice(0, 2) + _statuses(a.get("on"))
	var out := []
	var hit := func(base: float) -> String: return Look.short(Show.spell_hit(s, name, base))
	if J.t(fx.get("dmg")): out.append(_chip("spell", hit.call(fx.dmg)))
	elif J.t(fx.get("muster")): out.append(_chip("spell", hit.call(fx.muster * maxf(1.0, Spells.mustered(s)))))
	elif fx.get("rain"): out.append(_chip("spell", hit.call(fx.rain.dps) + "/s"))
	elif J.t(fx.get("allIn")):
		var counts: float = Imbue.now(name).get("counts", 0.0)  # a free copy knows its mana, so its damage is known
		out.append(_chip("spell", hit.call(fx.allIn * Show.mana_x(s, name) * maxf(1.0, counts)) + ("" if counts else "×")))
	elif J.t(fx.get("perAff")) and s.aff: out.append(_chip("spell", hit.call(fx.perAff * s.aff)))
	elif J.t(fx.get("draw")): out.append(_chip("cards", "+" + J.s(fx.draw)))
	elif J.t(fx.get("repair")): out.append(_chip("health", "+" + J.s(Hurt.lives(fx.repair * pow_))))
	if fx.get("field"): out.append(_chip("timer", time(Flow.secs(J.nn(fx.get("fieldW"), Num.N.fieldWaves)))))
	if Aim.spell_aim(s, name) == "area": out.append(_chip("range", "%.1f" % (Aim.aim_radius(s, name) / Num.N.rangeUnit)))
	if Show.pays_third(name):  # first, where the next card of the hand doesn't cover the chip
		var what: String = fx.third.keys()[0]
		out.push_front(_chip("mana" if what == "mana" else "cards", "+" + J.s(fx.third[what])))
	return out.slice(0, 2) + _statuses(Show.spell_on(s, name))


## Seconds as a player reads them: "40s", from two minutes on "3 min".
static func time(secs: float) -> String:
	return "∞" if secs > Imbue.FOREVER * 0.5 * Num.N.roundS else "%d min" % roundi(secs / 60.0) if secs >= 120.0 else "%ds" % ceili(secs)


## What a relic does, its cost in red. `links` makes its keywords stand out.
static func relic(id: String, size := 38, links := true) -> String:
	var h: Dictionary = Spoils.HEIR[id]
	return (rules(h.text, size) if links else icons(h.text, size)) + (" [color=#f0785a]%s[/color]" % h.down if h.get("down") else "")


## The pills a card carries in this siege: what spoils did to it.
static func spoiled(s: Dictionary, name: String, c := {}) -> Array:
	return (["Imbued"] if c.get("imb") else []) + (["Borrowed"] if s.sp.borrowed.has(name) else []) + (["Tempered"] if s.sp.tempered.has(name) else [])


static func type_line(s: Dictionary, name: String, own := {}) -> String:
	var c: Dictionary = Cards.CARD.get(name, {})
	var rank := rank_of(s, name)
	var element: String = Runes.TURNS.get(own.get("rune", ""), c.get("element", "Neutral"))
	element = element + " " if element != "Neutral" else ""
	return ("Epic " if c.get("epic") else "") + element + c.get("type", "") + (", Rank " + J.s(rank) if rank > 1.0 and not Fusion.is_result(name) else "")


## What its being epic means for this card, or "".
static func epic_line(name: String) -> String:
	if not Epic.is_epic(name): return ""
	var line: String = EPIC_LINE.get(Cards.CARD[name].type, "")
	return line % int(Epic.FIRM * Num.N.roundS) if "%" in line else line


## What the game tells of a boss, by its name in Lane.BOSSES: "name", "tag", "trait" and "signs", which are its powers in a few words.
static func boss(name: String) -> Dictionary:
	return J.find(Deeds.FOES, func(f): return f.boss and (f.id == name or name.begins_with(f.id + " the ")))


## The rarity as a player reads it. The packs count an epic card as a Rare.
static func rarity(name: String) -> String:
	return "Epic" if Epic.is_epic(name) else Cards.CARD[name].rarity


static func realm(i: float) -> Dictionary:
	return J.find(J.data("collections.json"), func(x): return x.id == Cards.REALMS[i])


static func hero(id: String) -> Dictionary:
	return J.find(J.data("heroes.json"), func(h): return h.id == id)


## Heroes are always shown with their title: "Tallis, Ancient Lighthouse Keeper".
static func titled(id: String) -> String:
	var h := hero(id)
	return "%s, %s" % [h.name, h.tag]
