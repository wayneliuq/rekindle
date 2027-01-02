class_name Runes
## Runes: a card of rank 3 can carry one, and that copy always plays another way. Here stands what a rune changes about a card, its cost,
## strength, element and reach. What happens when such a card is played or discarded is in rune_acts.gd, and the runes that the player
## owns, makes and puts on cards are in runebook.gd. In a siege a card has its rune as `c.rune`. A building has the rune of the last card
## with one that was played on it. In a deck such a card is written "Card@Rune".

const RANK := 3.0  ## what a card needs to carry one
const BY := "@"
const TURNS := { "Mare": "Water", "Flamma": "Fire", "Tellus": "Earth" }
const LESS := ["Terra", "Fulgur", "Radix"]  ## cost 1 less, never below 1
const TOLL := { "Ignis": 1.0, "Specula": 1.0, "Ardor": 1.0, "Ostium": 1.0, "Reditus": 2.0, "Gemini": 2.0, "Nuntius": 1.0, "Praedium": 1.0,
	"Familia": 2.0, "Profundus": 2.0, "Tremor": 2.0, "Telum": 2.0, "Furor": 2.0 }
const ZERO := ["Sanguis", "Debitum", "Devotus"]
const SPENT := ["Terra", "Radix"]
## How many times as strong a card always is, and how many times as fast a building attacks.
const ALWAYS := { "Fulgur": 0.7, "Celer": 0.6, "Nimbus": 0.75, "Fornax": 1.5, "Incus": 4.0, "Diluvium": 0.5, "Sagitta": 4.0, "Oculus": 0.5, "Communis": 0.5,
	"Cicatrix": 0.5, "Tremor": 0.5, "Triplex": 0.5, "Chorus": 0.5, "Signum": 6.0, "Vinculum": 0.5 }
const RATE := { "Celer": 2.0, "Incus": 1.0 / 3.0, "Pulsus": 0.5 }
const SCAR := 0.2  ## Cicatrix: strength for each time it was played
const CHOIR := 0.4  ## Chorus: for each other turret with it
const BOND := 0.2  ## Vinculum: for each level
const HELD := 0.8  ## Cumulus: for every 2 ◆
const FAITH := 3.0  ## Devotus: Affinity for each ◆
const HOURS := 40.0  ## Horologium: seconds in the hand
const GUARD := 20.0  ## Custos: seconds from one time to the next
const SIGNAL := 16.0  ## Signum: seconds until the Trap is ready again
const FRESH := 5.0  ## Scintilla: seconds in the hand
const RIPE := 20.0  ## Rubus
const NO_AIM := ["Diluvium", "Sagitta"]  ## these find their enemies by themselves
const FAR := 200.0  ## Oculus, in map units: past every corner of the map
const LATER := 10.0  ## Fornax: seconds until the spell lands
const DEBT := 6.0  ## Debitum: seconds for each ◆
## What gives ◆ or lives when it is played. Such a card can't be had again and again, or it would pay for itself without end.
const PAYS := ["mana", "onPlayMana", "gauge", "rot", "hazard", "repair", "phoenix", "toll"]
## Spells that ask for something else than a place or an enemy.
const ASKS := ["fuse", "choose", "delve", "seek", "recall", "dig", "tinker", "rot"]
## What Solus doubles. The other Monuments do something that can't be had twice.
const DOUBLES := ["banner", "watchFire", "strong", "rich", "allRate", "allDmg", "cistern", "manaWell", "vault", "tithe", "otherAff", "moonEvery"]

static var _of := {}
static var _fits := {}
static var _bench := {}  ## a siege with every card at its highest rank, to read what a card does


## Everything the book says about one rune: "name", "level", "of" (what it is made of), "gives", "pays" and "on".
static func of(id: String) -> Dictionary:
	if not _of: for x in all(): _of[x.name] = x
	return _of.get(id, {})


static func all() -> Array:
	return J.data("runes.json")


static func has(c: Dictionary, id: String) -> bool:
	return c.get("rune") == id


# ---------------- a card in a deck ----------------
static func key(name: String, rune: String) -> String:
	return name + BY + rune if rune else name


static func card_of(key_: String) -> String:
	return key_.get_slice(BY, 0)


static func rune_of(key_: String) -> String:
	return key_.get_slice(BY, 1) if BY in key_ else ""


static func el_of(key_: String) -> String:
	return TURNS.get(rune_of(key_), Cards.element_of(card_of(key_)))


## A card of a deck in words.
static func said(key_: String) -> String:
	return "%s with %s" % [card_of(key_), rune_of(key_)] if BY in key_ else key_


## The card to look at where there is no siege: {} without a rune.
static func seen(key_: String) -> Dictionary:
	return { "uid": -1.0, "name": card_of(key_), "disc": 0.0, "rune": rune_of(key_) } if BY in key_ else {}


## The cost a card of a deck has on its face: what it costs when nothing else changes it.
static func printed(key_: String, rank := 1.0) -> String:
	var cost = Cards.ranked_cost(card_of(key_), rank)
	var id := rune_of(key_)
	if id: cost = Cards.ranked_cost(card_of(key_), maxf(rank, RANK))
	if not cost is float or not id: return J.s(cost)
	if id in ZERO: return "0"
	if id == "Rogus": return J.s(maxf(cost * 2.0, cost + 2.0))
	return J.s((maxf(minf(cost, 1.0), cost - 1.0) if id in LESS else cost) + TOLL.get(id, 0.0))


# ---------------- which card takes which ----------------
## Can a card of this name carry a rune at all? Cards that were fused, one-time cards and what other cards make can't.
static func takes(name: String) -> bool:
	return Cards.CARD.has(name) and not (Cards.CARD[name].get("token") or Gifts.is_gift(name) or Fusion.is_result(name) or Evo.is_form(name))


static func fits(name: String, id: String) -> bool:
	var both := key(name, id)
	if not _fits.has(both): _fits[both] = takes(name) and of(id) and _suits(name, id)
	return _fits[both]


static func _suits(name: String, id: String) -> bool:
	if not _bench:
		var top := {}
		for c in Cards.CARDS: top[c.name] = RANK
		_bench = Siege.new_siege({ "seed": 1.0, "level": 1.0, "hero": false, "deck": [], "ranks": top })
	var s := _bench
	var fx: Dictionary = Cards.ranked_fx(name, RANK)
	var cost = Cards.ranked_cost(name, RANK)
	var price: float = cost if cost is float else 0.0
	var on: String = of(id).on
	var builds: bool = fx.k in ["turret", "fort"]
	match on:
		"any": return true
		"lifts": return builds or Spoils.gains(s, name)
		"strong", "hits", "wears", "spells": return Spoils.gains(s, name) and (on == "strong" or on == "hits" and not builds
			or on == "wears" and fx.k == "equip" or on == "spells" and fx.k == "spell" and not ASKS.any(func(k): return fx.get(k)))
		"two": return price >= 2.0
		"cheap": return price >= 2.0 and Spoils.gains(s, name)
		"spare": return price >= 2.0 and not fx.get("spent")
		"again": return not _pays(fx) and not fx.get("spent")
		"zero": return _suits_zero(fx, price, name)
		"guns": return Spoils.gains(s, name) and (fx.k == "turret" or fx.k == "fort" and Cards.bursts(fx))
		"builds": return builds and not fx.get("sow")
		"reach": return fx.k == "turret" and not fx.get("sow") or fx.get("watchFire") or fx.get("mantlet")
		"aimed", "aim1": return _aimed(fx, on == "aim1")
		"priced": return price > 0.0 and (builds or Spoils.gains(s, name))
		"scars": return not builds and Spoils.gains(s, name)
		"faith": return _suits_zero(fx, price, name) and not fx.get("gainAff")
		"self": return fx.k == "spell" and price > 0.0 and Spoils.gains(s, name) and _goes_off(fx)
		"blow": return Cards.deals_damage(fx) and price > 0.0 and _goes_off(fx)
		"more": return builds and not ["sow", "devour", "delve", "delveAll"].any(func(k): return fx.get(k))
		"choir": return fx.k == "turret" and Spoils.gains(s, name)
		"traps": return fx.k == "fort" and Cards.bursts(fx) and Spoils.gains(s, name)
		"solo": return fx.get("monument", false) and DOUBLES.any(func(k): return fx.get(k))
	return Cards.element_of(name) != on


static func _suits_zero(fx: Dictionary, price: float, name: String) -> bool:
	return price >= 1.0 and not _pays(fx) and not fx.get("spent") and not Epic.comes_back(name)


## A spell that can go off without the player: it asks nothing and gives nothing that pays for cards.
static func _goes_off(fx: Dictionary) -> bool:
	return not (ASKS + ["spent", "once", "reflex"]).any(func(k): return fx.get(k)) and not _pays(fx)


static func _pays(fx: Dictionary) -> bool:
	return PAYS.any(func(k): return fx.get(k)) or fx.get("third", {}).has("mana")


## A spell that hits who is in a circle. `once`: and does no more than that, so it can hit a single enemy.
static func _aimed(fx: Dictionary, once: bool) -> bool:
	if fx.k != "spell" or not Cards.area_n(fx) or not (fx.get("dmg") or fx.get("on") or fx.get("rain") or fx.get("perAff")): return false
	return not (["match", "line", "sowPatch", "block", "burstNear"] + ASKS).any(func(k): return fx.get(k)) and not (once and fx.get("rain"))


# ---------------- what a card with a rune is ----------------
static func element(s: Dictionary, c: Dictionary) -> String:
	if has(c, "Ostium") and s.affEl: return s.affEl
	return TURNS.get(c.get("rune", ""), Cards.element_of(c.name))


## Does a card count as this element? A card of two elements counts as both, unless a rune gave it one.
static func has_el(s: Dictionary, c: Dictionary, el: String) -> bool:
	return element(s, c) == el if c.get("rune") else Cards.has_el(c.name, el)


static func in_debt(s: Dictionary) -> bool:
	return s.t < s.debtTo


static func here(s: Dictionary, c: Dictionary) -> float:
	return s.t - c.get("inAt", -INF)


## Silex: does this card come right after one of another element?
static func sparks(s: Dictionary, c: Dictionary) -> bool:
	return s.lastEl != "" and s.lastEl != "Neutral" and s.lastEl != element(s, c)


## What is taken off the cost, along with every other discount.
static func less(s: Dictionary, c: Dictionary) -> float:
	if not c.get("rune"): return 0.0
	return 1.0 if c.rune in LESS or c.rune == "Silex" and sparks(s, c) else 0.0


## What a rune adds to the cost after every discount, so that it is always paid.
static func toll(s: Dictionary, c: Dictionary) -> float:
	if not c.get("rune"): return 0.0
	match c.rune:
		"Scintilla": return 0.0 if here(s, c) <= FRESH else 1.0
		"Rubus": return 0.0 if here(s, c) >= RIPE and c.has("inAt") else 1.0
		"Silex": return 0.0 if sparks(s, c) else 1.0
	return TOLL.get(c.rune, 0.0)


## Is this copy playable now, whatever it costs?
static func playable(s: Dictionary, c: Dictionary) -> bool:
	match c.get("rune", ""):
		"Sanguis": return s.fort.hp > 1.0
		"Debitum": return not in_debt(s)
		"Devotus": return s.aff >= faith(s, c)
		"Plenus": return s.mana >= s.manaMax
		"Horologium", "Custos": return false
	return true


## Devotus: the Affinity this card takes instead of ◆.
static func faith(s: Dictionary, c: Dictionary) -> float:
	return FAITH * Piles.cost_without(s, c)


## Why a card that could be paid for can't be played: what is the matter, and the reason. Empty when its rune is not in the way.
static func held_up(s: Dictionary, c: Dictionary) -> Array:
	if playable(s, c): return []
	match c.rune:
		"Sanguis": return ["This card takes a life", "You have only 1 left"]
		"Devotus": return ["Needs %s Affinity" % J.s(ceilf(faith(s, c))), "You have %s" % J.s(floorf(s.aff))]
		"Plenus": return ["Needs all your crystals full", "You have %s of %s" % [J.s(floorf(s.mana)), J.s(s.manaMax)]]
		"Horologium": return ["You can't play this card", "Cast for free every 40 seconds in your hand"]
		"Custos": return ["You can't play this card", "Cast for free when an enemy is about to get through"]
	return ["No mana for %ds" % ceili(s.debtTo - s.t), "%s still has to be paid" % s.debtOf]


## How many times as strong a card with this rune always is.
static func always(c: Dictionary) -> float:
	return ALWAYS.get(c.get("rune", ""), 1.0) + SCAR * c.get("scar", 0.0)


## The same for a building on the map, where some runes count what stands beside it.
static func stands(s: Dictionary, c: Dictionary) -> float:
	match c.get("rune", ""):
		"Chorus": return always(c) + CHOIR * (s.slots.filter(func(t): return t != null and has(t.card, "Chorus")).size() - 1.0)
		"Solus": return solo(s, c)
	return always(c)


## Solus: 2 for the only Monument on the map.
static func solo(s: Dictionary, c: Dictionary) -> float:
	return 2.0 if has(c, "Solus") and s.back.filter(func(f): return f != null and Fx.is_monument(s, f.card.name)).size() == 1 else 1.0


## Vinculum: what the levels that its turret gained do for an equip.
static func bond(q: Dictionary, lvl: float) -> float:
	return 1.0 + BOND / ALWAYS.Vinculum * maxf(0.0, lvl - q.get("atLvl", lvl)) if has(q, "Vinculum") else 1.0


static func ties(q: Dictionary, lvl: float) -> void:
	if has(q, "Vinculum"): q.atLvl = lvl


static func rate(c: Dictionary) -> float:
	return RATE.get(c.get("rune", ""), 1.0)


## What a rune does for the play that comes now: `x` times the strength, and for a building `more` levels instead.
static func raises(s: Dictionary, c: Dictionary) -> Dictionary:
	var x := 1.0
	match c.get("rune", ""):
		"Scintilla": if here(s, c) <= FRESH: x = 1.5
		"Rubus": if c.has("inAt") and here(s, c) >= RIPE: x = 1.5
		"Vorax": x = 1.0 + 0.5 * others(s, c)
		"Finis": x = 3.0 if others(s, c) == 0.0 else 0.5
		"Plenus": return { "x": 3.0, "more": 2.0 }
		"Cumulus":
			var n: float = c.get("over", spare(s, c))
			return { "x": 1.0 + HELD * n, "more": n }
	return { "x": x, "more": (x - 1.0) * 2.0 }


## Cumulus: how many times 2 ◆ there are beside what the card costs.
static func spare(s: Dictionary, c: Dictionary) -> float:
	return maxf(0.0, floorf((s.mana - Piles.cost_of(s, c)) / 2.0))


static func others(s: Dictionary, c: Dictionary) -> float:
	return s.hand.filter(func(h): return h.uid != c.get("uid")).size()


## The effect of a spell as its rune changes it.
static func cast_as(c: Dictionary, fx: Dictionary) -> Dictionary:
	match c.get("rune", ""):
		"Diluvium":
			var out := J.lay([fx, { "all": true, "front": null, "nearest": null }])
			if fx.get("rain"): out.rain = J.lay([fx.rain, { "front": null }])
			return out
		"Sagitta": return fx.merged({ "only": true })
	return fx


## Does a spell, as it is cast, hit only the enemy with the most health? (Sagitta)
static func alone(cast: Dictionary) -> bool:
	return cast.has("only")
