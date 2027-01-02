class_name Fx
## What a card is and does in this siege: its numbers after rank and research, and the bonuses that many places ask for.

const REALM_LEN := 50.0

## See is_low() and is_wall(). Evo.boot() adds the evolved ones to both.
static var LOW := J.set_of(["Leviathan Ballista", "Trebuchet", "Glass Obelisk",
	"Furnace Mortar", "The Warwolf", "Snow Mortar", "Frost Lance", "Blast Crew", "Motherlode"])

static var WALLS := J.set_of(["Stone Wall", "Drowned Bastion", "Thorn Hedge", ])


static func has_line(s: Dictionary, name: String) -> bool:
	return s.lines.has(name)


## A card's rank in this siege (a form has its base card's).
static func rank_in(s: Dictionary, name: String) -> float:
	return s.ranks.get(Evo.base(name), 1.0)


static var _ranks := {}  ## the ranks `_known` was worked out for: study() gives a siege new ones
static var _known := {}


## What a card does at its rank in this siege; empty for a card that nobody knows.
static func of(s: Dictionary, name: String) -> Dictionary:
	if not is_same(s.ranks, _ranks):
		_ranks = s.ranks
		_known = {}
	var fx = _known.get(name)
	if fx == null:
		fx = J.nn(Cards.ranked_fx(name, rank_in(s, name)), {})
		_known[name] = fx
	return fx


## A card's own power in this siege: its rank's stand-in power, Wild Spark (×2 / ×0.5) and Temper (×1.5). Play adds the
## next-card boosts (Stoke, Blaze) on top; every number a card shows uses this, so the boosts keep their own markers.
static func card_pow(s: Dictionary, name: String) -> float:
	var own := Evo.base(name)
	var power: float = of(s, name).get("rp", 1.0)
	if s.wild != null: power *= 2.0 if s.wild.up == own else (0.5 if s.wild.down == own else 1.0)
	return power * Spoils.TEMPER if s.sp.tempered.has(own) else power


## The power a card was played with beyond its own (Stoke, Blaze, Ripen).
static func extra(s: Dictionary, c: Dictionary) -> float:
	return c.get("pow", 1.0) / card_pow(s, c.name)


## A new card. `key` is its name, with its rune if it has one, as a deck has it.
static func inst(s: Dictionary, key: String) -> Dictionary:
	var c := { "uid": J.post(s, "uid", 1.0), "name": Runes.card_of(key), "disc": 0.0 }
	if Runes.rune_of(key): c.rune = Runes.rune_of(key)
	return c


## Does this card spend all your mana? A free copy of one doesn't.
static func is_x(c: Dictionary) -> bool:
	return costs_x(c.name) and not c.get("fade")


static func costs_x(name: String) -> bool:
	return Cards.CARD.get(name, {}).get("cost") is String


## A card's cost as a number: an X counts as 3.
static func cost_n(s: Dictionary, name: String) -> float:
	var n = Cards.ranked_cost(name, rank_in(s, name))
	return n if n is float else 3.0


## What a card needs as a target: a turret slot, an existing turret, a back-row slot, or nothing.
## `c`: the card itself, because a rune can make an equip of a spell (Telum).
static func target_kind(name: String, c := {}) -> String:
	if Runes.has(c, "Telum"): return "turret"
	return { "Turret": "slot", "Equip": "turret", "Trap": "back", "Monument": "back" }.get(Cards.CARD.get(name, {}).get("type"), "none")


## A Monument stands beside the path, a Trap on it; turrets go anywhere.
static func is_monument(s: Dictionary, name: String) -> bool:
	return of(s, name).get("monument", false)


static func is_part(s: Dictionary, c: Dictionary) -> bool:
	return of(s, c.name).get("k") in ["turret", "equip"]


static func equip_has(s: Dictionary, equips: Array, key: String) -> bool:
	return equips.any(func(q): return of(s, q.name).get(key))


## One number of the lasting spells at work, added up over all of them (a yes or no counts 1 for each yes). Those that last for the
## rest of the siege hold every copy you cast as `n`.
static func last_sum(s: Dictionary, k: String) -> float:
	var n: float = 0.0
	for l in s.lasting:
		n += J.num(of(s, l.name).get("field", {}).get(k, 0.0)) * l.get("n", 1.0)
	return n


static func once_used(s: Dictionary, name: String) -> bool:
	return s.onceW.get(name) == s.wave


## The seconds until a card that is playable once every 20s can be played again, and 0 when it can be played now.
static func rests(s: Dictionary, name: String) -> float:
	return maxf(0.0, s.roundAt + Num.N.roundS - s.t) if once_used(s, name) else 0.0


## The same for a card that is cast for free from the hand by itself: until it can do that again. The player can play it meanwhile.
static func recasts(s: Dictionary, name: String) -> float:
	return rests(s, "reflex:" + name)


## A merged level's strength: Lv 1 = 1, each level +N.mergeBonus.
static func lvl_mult(_s: Dictionary, lvl: float) -> float:
	return 1.0 + Num.N.mergeBonus * (lvl - 1.0)


## A fortification's strength: its level, times the Stoke/Blaze it was played with.
static func f_mult(s: Dictionary, f: Dictionary) -> float:
	var flat = of(s, f.card.name).get("perGrowth")  # The Old Barrow: each wave of growth counts the same
	var level: float = 1.0 + Num.N.mergeBonus * (1.0 + s.eff.fortLevel) * (f.lvl - 1.0)
	return level * s.eff.fortDmg * Landless.founded(s, f) * Runes.stands(s, f.card) * f.card.get("pow", 1.0) * (1.0
		+ flat * f.get("grow", 0.0) if flat else gm(f.get("grow", 0.0)))


## Direct fort effects (damage, burns, wall health) are ×N.fortPow: forts crumble after a few waves, so they hit harder per wave.
static func f_pow(s: Dictionary, f: Dictionary) -> float:
	return f_mult(s, f) * Num.N.fortPow


## What only counts in whole numbers, like lives and stacks: `x` rounded, and at least 1 more with each level.
static func whole(s: Dictionary, f: Dictionary, x: float) -> float:
	var first: float = x / (1.0 + Num.N.mergeBonus * (1.0 + s.eff.fortLevel) * (f.lvl - 1.0))
	return maxf(J.rnd(x), J.rnd(first) + f.lvl - 1.0)


## Growth's multiplier: +N.growPer a wave at first, tapering (no cap) so a turret that stands for 80 waves doesn't outrun every
## enemy: 1 + growPer × T × ln(1 + g / T) with T = N.growTaper (0 = no taper).
static func gm(g: float) -> float:
	return 1.0 + Num.N.growPer * Num.N.growTaper * log(1.0 + g / Num.N.growTaper)


## Health scale of what is built: the level's growth and Heritage (s.fortMult).
static func hp_scale(s: Dictionary) -> float:
	return J.pw(Num.N.fortPerLevel, s.level) * s.fortMult


## Stoke and Blaze multiply status stacks too (Cinder is a mark: it stays 1).
static func pow_on(on: Dictionary, pow_: float) -> Dictionary:
	if pow_ == 1.0: return on
	var out := {}
	for k in on: out[k] = on[k] if k == "cinder" else J.rnd(on[k] * pow_)
	return out


## Walls are rubble across the road: unbreakable, enemies climb over them slowly and get hurt.
static func is_wall(name: String) -> bool:
	return WALLS.has(name)


## Turrets of low Threat: enemies turn to others first. 
static func is_low(name: String) -> bool:
	return LOW.has(name)


## A Trap is working (face-up; old saves always are).
static func trap_on(f) -> bool:
	return f != null and f.get("on") != false


## Does an enemy carry this sign?
static func has_sign(e: Dictionary, sign_: String) -> bool:
	match sign_:
		"swift": return e.swift
		"armour": return e.armoured
		"ranged": return e.get("ranged", false)
		"elite": return e.get("elite") or e.get("boss")
	return false


## A Trap's bonus sign: it is stronger against enemies with that wave sign (the preview lights it up).
static func sign_of(s: Dictionary, name: String):
	return of(s, name).get("sign")


static func gear_fx(s: Dictionary, f: Dictionary) -> Array:
	return f.get("gear", []).map(func(c): return of(s, c.name))


## Does a turret Grow each wave: its card, a card that gave it Grows, or an equip that gives it (a card that boosts
## a keyword gives that keyword to a card that lacks it). A Seed doesn't; Elder Hedge grows by hits instead.
static func grows_t(s: Dictionary, t: Dictionary) -> bool:
	var fx = of(s, t.card.name)
	if t.get("sowAt") != null or fx.get("hitGrow"):
		return false
	return fx.get("grows") or t.get("grows") or t.equips.any(func(q): return of(s, q.name).get("giveGrow"))


## Buildings of yours that Grow (Tithe Barn).
static func growing(s: Dictionary) -> float:
	return s.slots.filter(func(t): return t != null and grows_t(s, t)).size() + s.back.filter(func(f): return f != null and grows_f(s, f)).size()


static func grows_f(s: Dictionary, f: Dictionary) -> bool:
	return f.get("grows") or gear_fx(s, f).any(func(q): return q.get("giveGrow")) or of(s, f.card.name).get("grows")


## Tidecaller's Oath (skill): what spells leave behind lasts 50% longer.
static func oath(s: Dictionary) -> float:
	return 1.5 if s.sk.get("Tidecaller's Oath") else 1.0


## Is this a card with levels: a turret, a Trap or a Monument?
static func builds(s: Dictionary, name: String) -> bool:
	return of(s, name).get("k") in ["turret", "fort"]
