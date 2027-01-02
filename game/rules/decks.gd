class_name Decks
## The player's decks: up to six, each with a name, a hero and the cards that hero takes along. One of them is open in the menus.
## `meta.deck`, `hero` and `meta.kits` stay what the next castle starts with: the last deck that was opened or changed with all 40
## cards. A deck that isn't finished is kept, and changes nothing in play.
##   meta.decks = [{ name, hero, cards: [names], kits: { hero: [names] } }], meta.deckAt = the open one, meta.deckGo = the one in play,
##   or -1 when the deck in play was deleted

const MOST := 6
const LONGEST := 14  ## letters in a name
const MARK := "RK1"  ## what every deck code starts with


static func all(d: Dictionary) -> Array:
	if not d.meta.decks: restore(d)
	return d.meta.decks


## Makes the decks of a save fit to use: a save from before there were several gets its one deck, and what can't be read is left out.
static func restore(d: Dictionary) -> void:
	var m: Dictionary = d.meta
	Runebook.settle(m)
	var out := []
	for x in m.decks:
		if not x is Dictionary: continue
		var kits := {}
		if x.get("kits") is Dictionary: for id in x.kits: kits[id] = _known(_list(x.kits[id]))
		var name := str(J.nn(x.get("name"), "Deck")).left(LONGEST)
		out.append({ "name": name, "hero": _hero(d, x.get("hero")), "cards": _owned(m, _known(_list(x.get("cards")))), "kits": kits })
	if out.is_empty():
		var cards := _known(m.deck)
		var sorted := cards.duplicate()
		var starter := Cards.STARTER_DECK.duplicate()
		for l in [sorted, starter]: l.sort()
		out.append({ "name": "Starter" if sorted == starter else "My deck", "hero": _hero(d, d.hero), "cards": cards, "kits": m.kits.duplicate(true) })
	m.decks = out.slice(0, MOST)
	m.deckAt = clampf(m.deckAt, 0.0, m.decks.size() - 1.0) if m.get("deckAt") is float else 0.0
	m.deckGo = clampf(m.deckGo, -1.0, m.decks.size() - 1.0) if m.get("deckGo") is float else 0.0


## Decks had 30 cards once. Each full one gets ten more that fit it, and the player the cards that starters have now. `m.grew` is how
## many cards the deck in play got, until the player has been told.
static func grow(d: Dictionary) -> void:
	var m: Dictionary = d.meta
	m.deckOf = Meta.DECK_SIZE
	for n in Cards.STARTER_DECK: m.owned[n] = maxf(Meta.owned(m, n), Cards.STARTER_DECK.count(n))
	for x in m.decks + [m]:
		var list: String = "deck" if is_same(x, m) else "cards"
		if not x is Dictionary or _list(x.get(list)).size() != 30: continue
		var cards := _owned(m, _known(x[list]))
		var free := {}
		for c in Meta.pool(m):
			var n: float = Runebook.copies(m, c.name) - cards.count(c.name)
			if n > 0.0: free[c.name] = n
		x[list] = Combos.fill(cards, free).deck
	m.grew = 10.0


static func _list(x: Variant) -> Array:
	return x if x is Array else []


static func _known(list: Array) -> Array:
	return list.filter(func(n): return n is String and Cards.CARD.has(Runes.card_of(n)) and not Cards.CARD[Runes.card_of(n)].get("token"))


static func _owned(m: Dictionary, list: Array) -> Array:
	var out := []
	for n in list: if out.size() < 99 and out.count(n) < Runebook.copies(m, n): out.append(n)
	return out


static func _hero(d: Dictionary, id: Variant) -> String:
	return id if id is String and Dynasty.heroes_open(d).has(id) else "tallow"


static func open(d: Dictionary) -> Dictionary:
	return all(d)[int(d.meta.deckAt)]


static func full(deck: Dictionary) -> bool:
	return deck.cards.size() == int(Meta.DECK_SIZE)


## The open deck goes to the next castle once all its cards are chosen. The menus change decks only through DeckHistory, which
## calls this each time.
static func touch(d: Dictionary) -> void:
	var deck := open(d)
	if not full(deck) or Meta.deck_problems(d.meta, deck.cards): return
	d.meta.deckGo = d.meta.deckAt
	d.meta.deck = deck.cards.duplicate()
	d.hero = deck.hero
	d.meta.kits[deck.hero] = J.nn(deck.kits.get(deck.hero), []).duplicate()


static func pick(d: Dictionary, i: int) -> void:
	d.meta.deckAt = clampf(i, 0.0, all(d).size() - 1.0)
	touch(d)


# ---------------- cards in and out ----------------
## What the open deck's hero takes along, as far as this rank and the copies left allow.
static func kit(d: Dictionary, rank: int) -> Array:
	var deck := open(d)
	return Meta.fit_kit(d.meta, J.nn(deck.kits.get(deck.hero), []), rank, deck.cards) if Dynasty.hero_arrived(d) else []


## Copies that are neither in the open deck nor with its hero.
static func left(d: Dictionary, name: String, rank: int) -> int:
	return int(Runebook.copies(d.meta, name)) - open(d).cards.count(name) - kit(d, rank).count(name)


static func room(d: Dictionary, name: String, rank: int) -> bool:
	var row := Heroes.fits(name)
	return row != "" and kit(d, rank).filter(func(n): return Heroes.fits(n) == row).size() < Heroes.slots(rank)


static func add(d: Dictionary, name: String, copies := 1) -> void:
	for i in copies: open(d).cards.append(name)


static func take(d: Dictionary, name: String, copies := 1) -> void:
	var cards: Array = open(d).cards
	for i in copies: if cards.has(name): cards.remove_at(cards.rfind(name))


## One more or one less with the hero.
static func give(d: Dictionary, name: String, by: int, rank: int) -> void:
	var now := kit(d, rank)
	if by > 0: now.append(name)
	elif now.has(name): now.remove_at(now.rfind(name))
	open(d).kits[open(d).hero] = now


## How many more copies there are of every card that can be in a deck.
static func spare(d: Dictionary, rank: int) -> Dictionary:
	var out := {}
	for c in Meta.pool(d.meta):
		var n := left(d, c.name, rank)
		if n > 0: out[c.name] = n
	return out


## Fills the open deck, and says with which element.
static func fill(d: Dictionary, rank: int) -> String:
	var r := Combos.fill(open(d).cards, spare(d, rank))
	open(d).cards = r.deck
	return r.element


# ---------------- decks ----------------
static func fresh(d: Dictionary, hero: String, cards := []) -> void:
	var names := all(d).map(func(x): return x.name)
	var called: String = J.find(J.data("heroes.json"), func(h): return h.id == hero).name
	var name := called
	var i := 2
	while names.has(name):
		name = "%s %d" % [called, i]
		i += 1
	d.meta.decks.append({ "name": name, "hero": hero, "cards": _owned(d.meta, cards), "kits": {} })
	pick(d, d.meta.decks.size() - 1)


static func double(d: Dictionary) -> void:
	var two: Dictionary = open(d).duplicate(true)
	two.name = two.name.left(LONGEST - 2) + " 2"
	d.meta.decks.append(two)
	pick(d, d.meta.decks.size() - 1)


## The last deck can't go. What the next castle starts with stays until another deck is finished or picked.
static func drop(d: Dictionary) -> void:
	if all(d).size() < 2: return
	var i := int(d.meta.deckAt)
	d.meta.decks.remove_at(i)
	if d.meta.deckGo == i: d.meta.deckGo = -1.0
	elif d.meta.deckGo > i: d.meta.deckGo -= 1.0
	pick(d, maxi(0, i - 1))


# ---------------- codes ----------------
## A deck as a line of text to send to a friend. Cards are named, so a code still works after new cards came.
static func code(deck: Dictionary) -> String:
	var n := {}
	for c in deck.cards: n[_coded(c)] = n.get(_coded(c), 0) + 1
	return "%s.%s.%s" % [MARK, deck.hero, ".".join(n.keys().map(func(c): return "%s-%d" % [c, n[c]]))]


## A rune is behind the name of its card.
static func _coded(key: String) -> String:
	return _short(Runes.card_of(key)) + ("*" + Runes.rune_of(key).to_lower() if Runes.rune_of(key) else "")


static func _short(name: String) -> String:
	return name.to_lower().replace(" ", "_").replace("-", "~").replace(".", "")


## The hero and the cards of a code, as far as they are owned, or {} when this is no code.
static func read(d: Dictionary, text: String) -> Dictionary:
	var parts := text.strip_edges().split(".")
	if parts.size() < 2 or parts[0] != MARK: return {}
	var by := {}
	for c in Meta.pool(d.meta): by[_short(c.name)] = c.name
	var cards := []
	for p in parts.slice(2):
		var short := p.get_slice("-", 0).get_slice("*", 0)
		var name: String = by.get(short, "")
		if not name: name = J.nn(J.find(by.values(), func(n): return Moved.OLD.get(n, []).any(func(was): return _short(was) == short)), "")
		if not name: continue
		var key := Runes.key(name, p.get_slice("-", 0).get_slice("*", 1).capitalize() if "*" in p else "")
		for i in clampi(int(p.get_slice("-", 1)), 0, int(Num.N.maxCopies)):
			cards.append(key if cards.count(key) < Runebook.copies(d.meta, key) else name)  # without that rune the card itself
	return { "hero": _hero(d, parts[1]), "cards": _owned(d.meta, cards) }
