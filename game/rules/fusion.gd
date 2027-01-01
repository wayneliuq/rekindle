class_name Fusion
## Two cards become one. Their element picks a list of seven results and their mana together picks the card on it, so the same two
## numbers always make the same card, whichever Fuse card does it. Fuse cards differ only in what they take and how they count.
## The results are ordinary cards of data/cards.json, whose `total` is the least mana that makes them. Both cards are spent.
##
## `fx.fuse`: el (an element; "same" for two of one element; "any"), less and more (the total can count so much lower or higher),
## ripe (the same for each wave of growth, up to this many) with grown to start with, zero (for this Affinity one card counts as 0), draw.

const TOP := 10.0  ## every mana above this starts a showpiece half a level higher

static var _lists := {}


## The seven results of an element, from the lowest total up.
static func results(el: String) -> Array:
	if not _lists: for c in Cards.CARDS: if c.has("total"): J.dflt(_lists, c.element, []).append(c.name)
	return _lists[el]


static func is_result(name: String) -> bool:
	return Cards.CARD.get(name, {}).has("total")


## The card that this much mana makes.
static func result(el: String, total: float) -> String:
	return results(el).filter(func(n): return Cards.CARD[n].total <= total)[-1]


## The totals that make the `i`-th result, as the player reads them: 1, 2–3, 10+.
static func span(el: String, i: int) -> String:
	var names := results(el)
	var from: float = Cards.CARD[names[i]].total
	if i == names.size() - 1: return J.s(from) + "+"
	var to: float = Cards.CARD[names[i + 1]].total - 1.0
	return J.s(from) + ("–" + J.s(to) if to > from else "")


## What a result is counted under. By element and total, so that a new name keeps the count.
static func count_key(name: String) -> String:
	return "%s:%s" % [Cards.CARD[name].element, J.s(Cards.CARD[name].total)]


## The level a result starts at.
static func level(total: float) -> float:
	return 1.0 + maxf(0.0, total - TOP) * 0.5


## Every card that can be fused now, in the hand and on the map, with what it counts. A discount counts only in the hand, what makes
## the next card free or dearer nowhere.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var out := []
	for i in s.hand.size():
		var c: Dictionary = s.hand[i]
		if not is_same(c, self_) and _can(s, c): out.append({ "at": { "hand": i }, "card": c, "name": c.name, "cost": Piles.counted(s, c, true) })
	for i in s.slots.size():
		var on = J.nn(s.slots[i], s.back[i])
		if on == null or not _can(s, on.card): continue
		out.append({ "at": { "pad": i }, "card": on.card, "name": Piles.own_name(on.card), "cost": Piles.counted(s, on.card, false), "on": on })
	return out


## No result, no one-time card, no Fuse card and no copy that isn't part of the deck.
static func _can(s: Dictionary, c: Dictionary) -> bool:
	var fx := Fx.of(s, c.name)
	return (not c.get("vanish") or c.get("of") != null) and not fx.is_empty() and fx.get("fuse") == null and not is_result(c.name) and not Gifts.is_gift(c.name)


static func part_at(all: Array, at: Variant) -> Variant:
	if at == null: return null
	var where := "hand" if at.get("hand") != null else "pad"
	return J.find(all, func(x): return x.at.get(where) != null and x.at[where] == at[where])


## The element most of your cards have: the list for two Neutral cards.
static func home(s: Dictionary) -> String:
	var many := {}
	var all: Array = s.hand + s.deck + s.discard + s.ash
	for on in s.slots + s.back: if on != null: all = all + [on.card] + on.copies + on.get("equips", []) + on.get("gear", [])
	for c in all: if not is_result(c.name): many[Cards.element_of(c.name)] = many.get(Cards.element_of(c.name), 0) + 1
	var best := "Water"
	for el in Cards.AFF_ELEMENTS: if many.get(el, 0) > many.get(best, 0): best = el
	return best


## The element whose list these two use, or "" when this Fuse card doesn't take them. `b` can still be missing.
static func element(s: Dictionary, how: Dictionary, a: Dictionary, b: Variant) -> String:
	var one := Cards.element_of(a.name)
	var two := Cards.element_of(b.name) if b != null else one
	if how.el == "any": return one if one != "Neutral" else two if two != "Neutral" else home(s)
	if one != two or how.el != "same" and one != how.el: return ""
	return one if one != "Neutral" else home(s)


## How much higher and lower this very Fuse card can count now.
static func _more(c: Dictionary, how: Dictionary) -> float:
	return how.get("more", 0.0) + minf(how.get("ripe", 0.0), how.get("grown", 0.0) + c.get("rip", 0.0))


## What these two can become, the plain total first: { into, total, spend (the Affinity it takes) }, each result once.
static func options(s: Dictionary, c: Dictionary, how: Dictionary, a: Dictionary, b: Dictionary) -> Array:
	var el := element(s, how, a, b)
	if not el or is_same(a.card, b.card): return []
	var sum: float = a.cost + b.cost
	var ways := [[sum, 0.0]]
	for k in range(1, int(_more(c, how)) + 1): ways.append([sum + k, 0.0])
	for k in range(1, int(minf(sum, how.get("less", 0.0))) + 1): ways.append([sum - k, 0.0])
	if how.get("zero") and s.aff >= how.zero: for part in [a, b]: ways.append([sum - part.cost, how.zero])
	var out := []
	for way in ways:
		var into := result(el, way[0])
		var had = J.find(out, func(o): return o.into == into)
		if had == null: out.append({ "into": into, "total": way[0], "spend": way[1] })
		elif way[0] > maxf(TOP, had.total) and not way[1]: had.total = way[0]  # a higher level for nothing
	return out


## What a play fuses: { a, b, into, total, spend }, or null when it can't. `pick`: the `parts`, two places, and `into`, the result
## where there is a choice. Without a pick the bot's own.
static func settle(s: Dictionary, c: Dictionary, fx: Dictionary, pick := {}) -> Variant:
	if pick.get("fusion"): return pick.fusion
	var all := part_list(s, c)
	if pick.get("parts") == null: return _best(s, c, fx.fuse, all)
	var a = part_at(all, pick.parts[0])
	var b = part_at(all, pick.parts[1])
	if a == null or b == null: return null
	var can := options(s, c, fx.fuse, a, b)
	var way = J.find(can, func(o): return o.into == pick.into) if pick.get("into") else J.at(can, 0)
	return way.merged({ "a": a, "b": b }) if way != null else null


static func _best(s: Dictionary, c: Dictionary, how: Dictionary, all: Array) -> Variant:
	var best = null
	var most := -INF
	for a in all: for b in all:
		if is_same(a, b): continue
		for way in options(s, c, how, a, b):
			var w := gain(s, a, b, way)
			if w > most:
				most = w
				best = way.merged({ "a": a, "b": b })
	return best


const WORTH := [7.0, 7.0, 4.5, 6.5, 9.0, 11.0, 13.0]  ## what the bot thinks of each result, in mana


## What the bot thinks it gains by a fusion, in mana.
static func gain(s: Dictionary, a: Dictionary, b: Dictionary, way: Dictionary) -> float:
	var w: float = WORTH[results(Cards.element_of(way.into)).find(way.into)] * level(way.total) - Cards.CARD[way.into].cost - way.spend * 0.3
	for p in [a, b]:
		if p.at.has("hand"): w -= 1.5
		else: w -= (Fx.cost_n(s, p.name) + 1.5) * p.on.lvl * (p.on.hp / p.on.max if p.on.has("equips") else 1.0)
	return w


## The card that comes of it, still without its number.
static func made(way: Dictionary) -> Dictionary:
	var out := { "name": way.into, "disc": 0.0 }
	if level(way.total) > 1.0: out.start = level(way.total)
	return out


## Two cards become one, in the hand. Both are spent; the equips and merged copies of one that stood on the map go to the discard pile.
static func fuse(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var way = settle(s, c, fx, s.cast.pick)
	if way == null: return
	s.cast.pick = {}
	if way.spend: Frost.spend(s, way.spend)
	var out := made(way).merged(Fx.inst(s, way.into))
	var both := [way.a, way.b]
	s.fx.append({ "e": "fuse", "parts": both.map(func(p): return { "uid": p.card.uid, "name": p.name, "pad": p.at.get("pad", -1) }), "into": out.uid })
	for p in both: _spend(s, p)
	Piles.to_hand(s, out)
	Ledger.note(s.led, "fuse")
	Ledger.note(s.led, "fu:" + count_key(way.into))
	for k in int(fx.fuse.get("draw", 0.0)): Piles.draw_one(s)


static func _spend(s: Dictionary, p: Dictionary) -> void:
	if p.at.has("hand"): s.hand = s.hand.filter(func(h): return not is_same(h, p.card))
	else:
		p.card.vanish = true  # so that no pile takes the card with the rest of its pad
		if s.slots[p.at.pad] != null: Board.clear_tower(s, p.at.pad)
		else: Board.clear_fort(s, p.at.pad)
		p.card.erase("vanish")
	Piles.burn(s, p.card)
