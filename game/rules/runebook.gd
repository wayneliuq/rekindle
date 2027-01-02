class_name Runebook
## The runes a player owns: a random one for Shards, merging by recipe, and putting one on a single copy of a card, which then is a card
## of its own. `meta.runes` = loose runes by name, `meta.runed` = copies that carry one, by "Card@Rune"; `meta.owned` counts those too.
## Each function checks, takes what it costs and gives what was made, or does nothing at all.

const PRICE := 100.0  ## Shards for a random rune of level 1. Everything a rune costs follows from this number
const TRADE := 3.0  ## runes of level 1 that give one of your choice


static func loose(m: Dictionary, id: String) -> float:
	return m.runes.get(id, 0.0)


static func level(n: float) -> Array:
	return Runes.all().filter(func(r): return r.level == n)


## Runes show once a card of yours can carry one.
static func is_open(m: Dictionary) -> bool:
	return m.runes or m.runed or m.owned.keys().any(func(n): return Runes.takes(n) and Meta.rank_of(m, n) >= Runes.RANK)


static func _add(m: Dictionary, id: String, n: float) -> void:
	m.runes[id] = loose(m, id) + n
	if m.runes[id] <= 0.0: m.runes.erase(id)


# ---------------- getting and merging ----------------
## A random rune of level 1, each as likely as the others. Returns its name, or "" without enough Shards.
static func buy(m: Dictionary) -> String:
	if m.shards < PRICE: return ""
	m.shards -= PRICE
	var ones := level(1.0)
	m.runeN += 1.0
	var id: String = ones[Rng.new(J.u32(J.xor(J.now(), m.runeN * 2654435761.0))).pick(ones.size())].name
	_add(m, id, 1.0)
	return id


## What merging this rune takes from the loose ones: { rune: how many }. Parts that are missing are merged on the way. What can't be made
## is under "lacks": { rune of level 1: how many }.
static func bill(m: Dictionary, id: String) -> Dictionary:
	var left: Dictionary = m.runes.duplicate()
	var out := { "uses": {}, "lacks": {} }
	for part in Runes.of(id).get("of", []): take(left, part, out)
	return out


## Takes one rune out of `left`, or what it is made of, and writes that down in `out`.
static func take(left: Dictionary, id: String, out: Dictionary) -> void:
	if left.get(id, 0.0) > 0.0:
		left[id] -= 1.0
		out.uses[id] = out.uses.get(id, 0.0) + 1.0
	elif Runes.of(id).has("of"): for part in Runes.of(id).of: take(left, part, out)
	else: out.lacks[id] = out.lacks.get(id, 0.0) + 1.0


static func can_merge(m: Dictionary, id: String) -> bool:
	return Runes.of(id).has("of") and not bill(m, id).lacks


static func merge(m: Dictionary, id: String) -> bool:
	if not can_merge(m, id): return false
	var uses: Dictionary = bill(m, id).uses
	for part in uses: _add(m, part, -uses[part])
	_add(m, id, 1.0)
	return true


## What a trade for this rune of level 1 takes: the runes the player has most of. {} when there are too few others.
static func trade_bill(m: Dictionary, to: String) -> Dictionary:
	var out := {}
	for k in int(TRADE):
		var best := ""
		for r in level(1.0):
			var n: float = loose(m, r.name) - out.get(r.name, 0.0)
			if r.name != to and n > 0.0 and (not best or n > loose(m, best) - out.get(best, 0.0)): best = r.name
		if not best: return {}
		out[best] = out.get(best, 0.0) + 1.0
	return out


static func trade(m: Dictionary, to: String) -> bool:
	var uses := trade_bill(m, to)
	if Runes.of(to).get("level") != 1.0 or not uses: return false
	for id in uses: _add(m, id, -uses[id])
	_add(m, to, 1.0)
	return true


# ---------------- on a card ----------------
## How many copies there are of a card as a deck names it: those with this rune, or those without any.
static func copies(m: Dictionary, key: String) -> float:
	if Runes.rune_of(key): return m.runed.get(key, 0.0)
	var n: float = Meta.owned(m, key)
	for k in on_card(m, key): n -= m.runed[k]
	return maxf(0.0, n)


## The copies of a card that carry runes, as decks name them.
static func on_card(m: Dictionary, name: String) -> Array:
	return m.runed.keys().filter(func(k): return Runes.card_of(k) == name)


## Every card the player can put in a deck, as decks name it: each card of this list, and behind it its copies with runes.
static func keys(m: Dictionary, names: Array) -> Array:
	if not m.runed: return names
	var out := []
	for n in names:
		if copies(m, n) > 0.0: out.append(n)
		out += on_card(m, n)
	return out


static func can_put(m: Dictionary, key: String, to: String) -> bool:
	var name := Runes.card_of(key)
	return copies(m, key) > 0.0 and Runes.rune_of(key) != to and (not to
		or loose(m, to) > 0.0 and Meta.rank_of(m, name) >= Runes.RANK and Runes.fits(name, to))


## Puts a rune on one copy of `key`, or takes off the one it has (`to` is ""). Free at any time. The rune that comes off is loose again.
## Returns how decks name the copy now, or "". The open deck takes the copy with its new rune; other decks only if they would have one too many.
static func put(d: Dictionary, key: String, to: String) -> String:
	var m: Dictionary = d.meta
	if not can_put(m, key, to): return ""
	var was := Runes.rune_of(key)
	var now := Runes.key(Runes.card_of(key), to)
	if was:
		_add(m, was, 1.0)
		m.runed[key] -= 1.0
		if m.runed[key] <= 0.0: m.runed.erase(key)
	if to:
		_add(m, to, -1.0)
		m.runed[now] = m.runed.get(now, 0.0) + 1.0
	for deck in Decks.all(d): _swap(m, deck.cards, key, now, is_same(deck, Decks.open(d)) and not was)
	_swap(m, m.deck, key, now, false)
	Decks.touch(d)
	return now


static func _swap(m: Dictionary, cards: Array, key: String, now: String, once: bool) -> void:
	while cards.has(key) and (once or cards.count(key) > copies(m, key)):
		cards[cards.find(key)] = now
		once = false


## Makes the runes of a save fit to use: names that moved, and a rune goes back when its card is gone or can't carry it any more.
static func settle(m: Dictionary) -> void:
	for id in m.runes.keys(): if not Runes.of(id) or not m.runes[id] is float or m.runes[id] <= 0.0: m.runes.erase(id)
	var had: Dictionary = m.runed
	m.runed = {}
	for key in had:
		var id := Runes.rune_of(key)
		if not Runes.of(id) or not had[key] is float: continue
		var name := Moved.now(Runes.card_of(key))
		for i in int(had[key]):
			if Runes.takes(name) and Runes.fits(name, id) and Meta.rank_of(m, name) >= Runes.RANK and copies(m, name) > 0.0:
				m.runed[Runes.key(name, id)] = m.runed.get(Runes.key(name, id), 0.0) + 1.0
			else: _add(m, id, 1.0)
