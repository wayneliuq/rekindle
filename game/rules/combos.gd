class_name Combos
## How cards go together, and what fills a deck. A card gives something (Soak, 1 less to pay) or likes something (Soaked enemies, a card
## worth paying less for). One that gives and one that likes the same thing are a combo. All of this is read from the cards' own texts, so a
## new card takes part by itself.

const STATUS := { "Soak": "Soaked", "Drag": "Dragged", "Burn": "Burning", "Thorns": "Thorned", "Chill": "frozen" }  ## what cards put on enemies, and an enemy that has some
const SHAPE := { "Turret": 14, "Spell": 16, "Equip": 4, "Trap": 4, "Monument": 2 }  ## the kinds of cards in 40
const CURVE := [3, 8, 13, 12, 3, 1]  ## how many of the 40 cost 0, 1, 2, 3, 4, and more

static var _traits := {}
static var _bits := {}
static var _found := {}


static func cost(name: String) -> float:
	var v = Cards.CARD[name].cost
	return float(v) if v is float or v is int else 6.0


static func _says(text: String, what: String) -> bool:
	if not _found.has(what): _found[what] = RegEx.create_from_string(what)
	return _found[what].search(text) != null


## What a card gives and what a card likes: [names, names].
static func traits(name: String) -> Array:
	if _traits.has(name): return _traits[name]
	var c: Dictionary = Cards.CARD[name]
	var t: String = c.get("text", "")
	var gives := []
	var likes := []
	for k in STATUS:
		if _says(t, "\\b%s \\d" % k): gives.append(k)
		if _says(t, "\\b%s\\b" % STATUS[k]) or _says(t, "(each|every) %s stack|%s never" % [k, k]): likes.append(k)
	if _says(t, "\\bcosts? 1 less"): gives.append("Discount")
	if cost(name) >= 4.0: likes.append("Discount")
	if _says(t, "Stoke 3× your next"): gives.append("Stoke")
	if c.element == "Fire" and (cost(name) >= 4.0 or t.contains("played with Stoke 3×")): likes.append("Stoke")
	if _says(t, "never Overheats|full Heat at once"): gives.append("Heat")
	if _says(t, "^Heat\\."): likes.append("Heat")
	if _says(t, "(?<!that |never )\\bGrows([.]|,(?! also in your hand,))"): gives.append("Growth")
	if _says(t, "Grows in your hand\\.|Grows, also in your hand\\."): gives.append("Ripen")
	if _says(t, "Grows there|Growth of the cards in your hand|Growth in your hand|already has \\d Growth"): likes.append("Ripen")
	elif _says(t, "that Grows|gain Grows|\\d (extra |more )?Growth|each Growth"): likes.append("Growth")
	if _says(t, "Ignore Seeds") and c.type == "Turret": gives.append("Seeds")
	if _says(t, "\\bSeeds?\\b") and c.type != "Turret": likes.append("Seeds")
	var affinity: String = c.element + " Affinity"
	if c.collection == "coldharrow" and c.element != "Neutral":  # Coldharrow saves Affinity up to spend a lot at once
		if _says(t, "\\+\\d Affinity"): gives.append(affinity)
		if _says(t, "-\\d+ Affinity|With \\d+ Affinity|Affinity you (hold|spend)|spend Affinity"): likes.append(affinity)
	elif c.element != "Neutral":
		if c.type == "Spell" and cost(name) <= 1.0: gives.append(affinity)
		if _says(t, "for each Affinity|all your Affinity"): likes.append(affinity)
	_traits[name] = [gives, likes]
	return _traits[name]


static func _masks(name: String) -> Vector2i:
	if not _bits.has(name):
		var out := Vector2i.ZERO
		for side in 2: for k in traits(name)[side]: out[side] |= 1 << _bit(k)
		_bits[name] = out
	return _bits[name]


static var _known := []
static func _bit(k: String) -> int:
	if not _known.has(k): _known.append(k)
	return _known.find(k)


static func _ones(n: int) -> int:
	var out := 0
	while n:
		n &= n - 1
		out += 1
	return out


## How much a turret shoots for its cost, from -1.5 to 1.5, by the damage written on the card.
static func _strong(c: Dictionary) -> float:
	if not _found.has("dps"): _found.dps = RegEx.create_from_string("(\\d+) DPS$")
	var m = _found.dps.search(c.get("stats", ""))
	return clampf((float(m.get_string(1)) / cost(c.name) - 9.0) / 4.0, -1.5, 1.5) if m else 0.0


## 2 for each thing that one gives and the other likes.
static func pair(a: String, b: String) -> int:
	var x := _masks(a)
	var y := _masks(b)
	return 2 * (_ones(x[0] & y[1]) + _ones(y[0] & x[1]))


static func partners(name: String, among: Array) -> Array:
	return among.filter(func(n): return n != name and pair(name, n) > 0)


## Fills `deck` up to 40 from what is free: `free` says how many more copies there are of each card. Returns the whole deck and the
## element chosen: the one most cards in it have, or with only Neutral ones, the one with the most combos and the most cards.
static func fill(deck: Array, free: Dictionary, full := int(Meta.DECK_SIZE)) -> Dictionary:
	var have := {}
	for n in deck.map(Runes.card_of): have[n] = have.get(n, 0) + 1
	var rest := free.duplicate()
	var element := ""
	var top := -INF
	for e in ["Water", "Fire", "Earth"]:
		var worth := 100.0 * deck.filter(func(n): return Runes.el_of(n) == e).size()
		for n in rest: if rest[n] > 0 and Cards.CARD[n].element == e:
			worth += minf(2.0, rest[n]) * 0.2
			for d in have: worth += pair(n, d)
		if worth > top:
			top = worth
			element = e
	var out := deck.duplicate()
	var kinds := {}
	var costs := [0, 0, 0, 0, 0, 0]
	var given := {}
	var count := func(n: String) -> void:
		kinds[Cards.CARD[n].type] = kinds.get(Cards.CARD[n].type, 0) + 1
		costs[mini(5, int(cost(n)))] += 1
		for k in traits(n)[0]: given[k] = given.get(k, 0) + 1
	for n in deck: count.call(Runes.card_of(n))
	while out.size() < full:
		var best := ""
		top = -INF
		for n in rest:
			if rest[n] < 1: continue
			var c: Dictionary = Cards.CARD[n]
			var got: int = have.get(n, 0)
			var price := cost(n)
			var v := 5.0 if c.element == element else 1.0 if c.element == "Neutral" else -30.0
			v += clampf(SHAPE[c.type] - kinds.get(c.type, 0), -3, 3) * (2.4 if c.type == "Turret" else 1.5)  # the parts a deck needs, turrets first
			v += clampf(CURVE[mini(5, int(price))] - costs[mini(5, int(price))], -3, 2) * 1.2  # the spread of costs
			if price >= 4.0: v -= 1.5 * maxf(0.0, costs[4] + costs[5] - 1.0)  # few that cost a lot
			var combo := 0.0
			for d in have: combo += pair(n, d) * minf(2.0, have[d]) * 0.4
			v += minf(6.0, combo)
			for k in traits(n)[1]: if STATUS.has(k) and given.get(k, 0) < 2 and not traits(n)[0].has(k): v -= 4.0  # nothing to feed on yet
			if c.get("text", "").contains("Fuse two"): v -= 4.0  # needs a plan of its own
			if c.type == "Turret": v += _strong(c) + (3.0 if got and price < 5.0 else 0.0)  # two of the same turret make one of a higher level
			else:
				if got == 1 and price < 4.0: v += 1.5  # pairs, and rarely three
				if got == 2: v -= 1.0
			if got and price >= (5.0 if c.type == "Turret" else 4.0): v -= 4.0
			if v > top:
				top = v
				best = n
		if not best: break
		out.append(best)
		rest[best] -= 1
		have[best] = have.get(best, 0) + 1
		count.call(best)
	return { "deck": out, "element": element }


## What a deck is short of, in a few words each.
static func lacks(deck: Array) -> Array:
	if deck.size() < 8: return []
	deck = deck.map(Runes.card_of)
	var out := []
	var least := { "Turret": 8, "Spell": 8, "Equip": 2, "Trap": 1 }
	for t in least:
		if deck.filter(func(n): return Cards.CARD[n].type == t).size() < least[t]: out.append("Few %ss" % (t if t == "Trap" else t.to_lower()))
	if deck.filter(func(n): return cost(n) <= 1.0).size() < 5: out.append("Few cheap cards")
	if deck.filter(func(n): return cost(n) >= 4.0).size() > 7: out.append("Many expensive cards")
	for k in STATUS:
		if deck.any(func(n): return traits(n)[1].has(k)) and deck.filter(func(n): return traits(n)[0].has(k)).size() < 2: out.append("Little " + k)
	return out
