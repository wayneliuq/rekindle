class_name Meta
## What a player owns between sieges: cards, packs, today's offer, Shards and ranks, heroes, skills and research (`d.meta`).
## Every purchase is one function here that checks, takes the price and gives what was bought, or does nothing at all.

# ---------------- packs ----------------
const PACK_PRICE := 200.0
const PACK_SIZE := 4.0
const PITY_RARE := 10.0  ## packs until a Rare is certain
const ODDS := [["Common", 0.68], ["Uncommon", 0.26], ["Rare", 0.06]]
const PACK_BUNDLE := 10.0
const BUNDLE_FREE := 1.0  ## ten packs at once cost nine
const BOSS_PACKS := 10.0  ## free packs for the first win over each realm boss
const SHARD_VALUE := { "Common": 1.0, "Uncommon": 3.0, "Rare": 10.0 }
const RARITY_FACTOR := { "Common": 1.0, "Uncommon": 2.0, "Rare": 4.0 }
# ---------------- today's offer ----------------
const OFFER_SIZE := 5.0
const OFFER_FRESH := 2.0  ## how many of them are cards the player doesn't own
const BUY_OWNED := { "Common": 60.0, "Uncommon": 150.0, "Rare": 400.0 }
const BUY_NEW := { "Common": 120.0, "Uncommon": 300.0, "Rare": 800.0 }
# ---------------- the rest ----------------
const DECK_SIZE := 40.0
const HERO_PRICE := 3000.0  ## a hero with one of each of their cards
const SHARD_PRICE := { "Common": 200.0, "Uncommon": 300.0, "Rare": 500.0, "Epic": 1000.0 }  ## one more copy, from a hero who is with you
const SET_PART := 0.5  ## a hero's own cards come as a set, for this part of what one more copy of each would cost
const FIRST_COPY := 4.0  ## a card the player doesn't own yet costs so many times as much
const RESPEC_PRICE := 500.0  ## doubles with each one that was paid
const RESEARCH_UNLOCK := 300.0  ## Sparks earned in all before research opens

## One pack for each realm, named by how it plays. The neutral machines are in every pack but the first.
static var THEMES := [
	{ "id": "rising-tide", "name": "Rising Tide", "realm": 1.0, "has": func(c): return c.collection == "vaelbrine" },
	{ "id": "firebreak", "name": "Firebreak", "realm": 2.0, "has": func(c): return c.collection == "vulkrave" or J.t(c.get("shared")) },
	{ "id": "long-furrow", "name": "The Long Furrow", "realm": 3.0, "has": func(c): return c.collection == "thornmarch" or J.t(c.get("shared")) },
	{ "id": "deep-seam", "name": "Deep Seam", "realm": 4.0, "has": func(c): return c.collection == "coldharrow" or J.t(c.get("shared")) },
]
static var TIERS: Array  ## the skill tree, lowest tier first
static var SKILL: Dictionary
static var PROJECTS: Array
static var PROJECT: Dictionary

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	TIERS = []
	for tree in J.data("trees.json"):
		for t in tree.tiers:
			var skills: Array = t.skills.map(func(sk): return sk.merged({ "gate": t.gate }))
			TIERS.append({ "name": t.name, "gate": t.gate, "skills": skills })
			for sk in skills: SKILL[sk.name] = sk
	PROJECTS = J.data("research.json")
	for p in PROJECTS: PROJECT[p.name] = p


static func new_meta() -> Dictionary:
	var cards := {}
	for n in Cards.STARTER_DECK: cards[n] = cards.get(n, 0.0) + 1.0
	return {
		"owned": cards,
		"ranks": {},
		"runes": {},
		"runed": {},
		"runeN": 0.0,
		"shards": 0.0,
		"dry": {},
		"packs": 0.0,
		"freePack": false,
		"wonPacks": 0.0,
		"rarePacks": 0.0,
		"deck": Cards.STARTER_DECK.duplicate(),
		"deckOf": DECK_SIZE,
		"grew": 0.0,
		"decks": [],
		"deckAt": 0.0,
		"deckGo": 0.0,
		"kits": {},
		"heroes": {},
		"joined": [],
		"offer": null,
		"skills": {},
		"paidRespecs": 0.0,
		"freeRespec": true,
		"research": {},
		"job": null,
		"job2": null,
		"emberEarned": 0.0,
		"realms": 1.0,
		"reached": 1.0,
		"rebirths": 0.0,
		"bloodlines": [],
	}


static func has_line(m: Dictionary, name: String) -> bool:
	return m.bloodlines.has(name)


static func owned(m: Dictionary, name: String) -> float:
	return m.owned.get(name, 0.0)


## Takes the price from the player's Sparks, or nothing when there are too few. Only purchases call this.
static func pay(d: Dictionary, sparks: float) -> bool:
	if d.embers + 1e-9 < sparks: return false
	d.embers -= sparks
	return true


# ---------------- packs ----------------
## The packs on sale: each needs its realm open.
static func themes_for(m: Dictionary) -> Array:
	return THEMES.filter(func(t): return t.realm <= m.realms)


static func theme_pool(theme: String, realms := 1.0) -> Array:
	var t: Dictionary = J.find(THEMES, func(x): return x.id == theme)
	return Cards.cards_in(realms).filter(t.has) if t.realm <= realms else []


static func theme_complete(m: Dictionary, theme: String) -> bool:
	return theme_pool(theme, m.realms).all(func(c): return owned(m, c.name) > 0.0)


## Packs that can be opened now for nothing: the gift of the first castle and those won from realm bosses.
static func free_packs(m: Dictionary) -> float:
	return m.wonPacks + (1.0 if m.freePack else 0.0)


static func pack_price(m: Dictionary, n := 1.0) -> float:
	var one := J.rnd(PACK_PRICE * (1.15 if has_line(m, "Shard Hoarder") else 1.0))
	return one * (n - BUNDLE_FREE if n >= PACK_BUNDLE else n)


## Packs until a Rare is certain.
static func pity_rare(m: Dictionary) -> float:
	return J.rnd(PITY_RARE * (1.25 if has_line(m, "Hard Bargainer") else 1.0))


## Shards a copy past the limit melts into.
static func shards_for(m: Dictionary, name: String) -> float:
	var press := research_mult(m.research, "Shard Press") * (1.5 if has_line(m, "Shard Hoarder") else 1.0)
	return J.rnd(SHARD_VALUE[Cards.CARD[name].rarity] * press)


## Adds one copy; past the copy limit it melts into Shards. Returns "new", "copy" or the Shards gained.
static func add_card(m: Dictionary, name: String) -> Variant:
	var have := owned(m, name)
	if have >= Num.N.maxCopies:
		var shards := shards_for(m, name)
		m.shards += shards
		return shards
	m.owned[name] = have + 1.0
	return "copy" if have else "new"


## Opens up to `n` packs at once: the gift of the first castle by itself, then those that were won, then paid ones. Returns the cards
## in the order drawn, none when the pack isn't on sale or can't be paid.
static func open_packs(d: Dictionary, theme: String, n: float, now: float) -> Array:
	var m: Dictionary = d.meta
	if n < 1.0 or not themes_for(m).any(func(t): return t.id == theme): return []
	var gift: bool = m.freePack
	var won: bool = not gift and m.wonPacks > 0.0
	if gift:
		n = 1.0
		m.freePack = false
	elif won:
		n = minf(n, m.wonPacks)
		m.wonPacks -= n
	elif not pay(d, pack_price(m, n)): return []
	var out := []
	for i in int(n):
		var sure: bool = won and m.rarePacks > 0.0
		if sure: m.rarePacks -= 1.0
		out += open_pack(m, theme, J.u32(J.xor(now, m.packs * 2654435761.0)), gift, sure)
	return out


## Opens one pack. Until all of its cards are owned every pack holds a new one, and a Rare comes in time (pity_rare).
## `all_new`: the free first pack swaps every card you own for one you don't, so it never starts with Shards.
## `sure_rare`: a pack won under an Omen.
static func open_pack(m: Dictionary, theme: String, seed_: float, all_new := false, sure_rare := false) -> Array:
	var r := Rng.new(seed_)
	var among := theme_pool(theme, m.realms)
	var picks := _draw(among, r)
	var rares := among.filter(func(c): return c.rarity == "Rare")
	var is_rare := func(n: String) -> bool: return Cards.CARD[n].rarity == "Rare"
	if (sure_rare or m.dry.get(theme, 0.0) + 1.0 >= pity_rare(m)) and rares and not picks.any(is_rare):
		picks[-1] = rares[r.pick(rares.size())].name
	var missing := _missing(m, among, picks)
	if missing and picks.all(func(n): return owned(m, n) > 0.0):
		var slot := picks.find_custom(func(n): return not is_rare.call(n))
		picks[maxi(0, slot)] = missing[r.pick(missing.size())].name
	if all_new: _swap_owned(m, among, picks, r)
	m.dry[theme] = 0.0 if picks.any(is_rare) else m.dry.get(theme, 0.0) + 1.0
	m.packs += 1.0
	return picks.map(func(name): return { "name": name, "result": add_card(m, name) })


## Four cards by the odds alone.
static func _draw(among: Array, r: Rng) -> Array:
	var by := {}
	for o in ODDS: by[o[0]] = among.filter(func(c): return c.rarity == o[0])
	var picks := []
	for i in int(PACK_SIZE):
		var x := r.next()
		var rarity := "Common"
		for o in ODDS:
			x -= o[1]
			if x >= 0.0 or by[o[0]].is_empty(): continue
			rarity = o[0]
			break
		var list: Array = by[rarity]
		picks.append(list[r.pick(list.size())].name)
	return picks


static func _missing(m: Dictionary, among: Array, picks: Array) -> Array:
	return among.filter(func(c): return owned(m, c.name) == 0.0 and not picks.has(c.name))


## Puts a card that isn't owned in the place of each that is, or that was drawn twice; of the same rarity while there is one.
static func _swap_owned(m: Dictionary, among: Array, picks: Array, r: Rng) -> void:
	for i in picks.size():
		if owned(m, picks[i]) == 0.0 and picks.find(picks[i]) == i: continue
		var fresh := _missing(m, among, picks)
		var same := fresh.filter(func(c): return c.rarity == Cards.CARD[picks[i]].rarity)
		var from := same if same else fresh
		if from: picks[i] = from[r.pick(from.size())].name


## Each card's chance on one draw, and how those chances split between new cards, more copies and Shards. What a pack
## guarantees comes on top.
static func draw_odds(m: Dictionary, theme: String) -> Dictionary:
	var among := theme_pool(theme, m.realms)
	var out := { "per": {}, "fresh": 0.0, "copy": 0.0, "shards": 0.0 }
	for o in ODDS:
		var kind := among.filter(func(c): return c.rarity == o[0])
		for c in kind: out.per[c.name] = o[1] / kind.size()
	for c in among:
		var n := owned(m, c.name)
		out["shards" if n >= Num.N.maxCopies else "copy" if n else "fresh"] += out.per[c.name]
	return out


# ---------------- today's offer ----------------
## Today's cards, new at local midnight: some to own and the rest more copies.
static func refresh_offer(m: Dictionary, now: float) -> Dictionary:
	var day := J.day(now)
	if m.offer != null and m.offer.day == day: return m.offer
	var h := 0.0
	for letter in day: h = J.u32(h * 31.0 + letter.unicode_at(0))
	var r := Rng.new(J.xor(h, m.packs))
	var pick := func(list: Array, n: float) -> Array:
		var out := []
		while list and out.size() < n: out.append(list.pop_at(int(r.pick(list.size()))))
		return out
	var bargain := has_line(m, "Hard Bargainer")
	var among := Cards.cards_in(m.realms)
	var fresh: Array = pick.call(among.filter(func(c): return owned(m, c.name) == 0.0), OFFER_FRESH)
	var have: Array = pick.call(among.filter(func(c): return owned(m, c.name) > 0.0), OFFER_SIZE + (1.0 if bargain else 0.0) - fresh.size())
	var at := func(price: Dictionary, c: Dictionary) -> Dictionary:
		return { "name": c.name, "price": J.rnd(price[c.rarity] * (0.8 if bargain else 1.0)), "sold": false }
	m.offer = { "day": day, "cards": have.map(func(c): return at.call(BUY_OWNED, c)) + fresh.map(func(c): return at.call(BUY_NEW, c)) }
	return m.offer


## Buys one card of today's offer.
static func buy_offer(d: Dictionary, i: int) -> bool:
	var it: Dictionary = d.meta.offer.cards[i]
	if it.sold or not pay(d, it.price): return false
	it.sold = true
	add_card(d.meta, it.name)
	return true


# ---------------- ranks and decks ----------------
## What rank `to` of a card costs, or null when there is no such rank.
static func rank_cost(name: String, to: float) -> Variant:
	if not Cards.CARD.has(name) or to < 2.0 or to > 3.0: return null
	var rarity: String = Cards.CARD[name].rarity
	return { "shards": (4.0 if to == 2.0 else 12.0) * SHARD_VALUE[rarity], "embers": (400.0 if to == 2.0 else 1500.0) * RARITY_FACTOR[rarity] }


static func rank_of(m: Dictionary, name: String) -> float:
	return m.ranks.get(name, 1.0)


## The next rank of a card, for Shards and Sparks.
static func rank_up(d: Dictionary, name: String) -> bool:
	var m: Dictionary = d.meta
	var to := rank_of(m, name) + 1.0
	var cost = rank_cost(name, to)
	if cost == null or owned(m, name) < 1.0 or m.shards < cost.shards or not pay(d, cost.embers): return false
	m.shards -= cost.shards
	m.ranks[name] = to
	return true


## Why a siege can't start with this deck, or null.
static func deck_problems(m: Dictionary, deck: Array) -> Variant:
	if deck.size() != int(DECK_SIZE):
		return "Your deck needs exactly %s cards (current: %d)." % [J.s(DECK_SIZE), deck.size()]
	for c in deck:
		var own := Runebook.copies(m, c)
		if deck.count(c) > own: return "Your deck has more copies of %s than you own (%s)." % [Runes.card_of(c), J.s(own)]
	return null


# ---------------- heroes ----------------
## The heroes who can be bought: everyone who comes from no realm.
static func for_sale() -> Array:
	return J.data("heroes.json").filter(func(h): return h.get("pack"))


static func has_hero(m: Dictionary, id: String) -> bool:
	return m.joined.has(id)


## Without the full game one hero from no realm can join, whom the player picks. The others wait.
static func hero_waits(m: Dictionary, id: String) -> bool:
	return not Dynasty.full and not has_hero(m, id) and m.joined.size() >= Dynasty.FREE_HEROES


## A hero joins for Sparks, with one of each of their cards. More copies are in the hero's shop.
static func hire(d: Dictionary, id: String) -> bool:
	if has_hero(d.meta, id) or hero_waits(d.meta, id) or not pay(d, HERO_PRICE): return false
	buy_hero(d.meta, id)
	return true


static func buy_hero(m: Dictionary, id: String) -> void:
	if not has_hero(m, id): m.joined.append(id)
	for c in Cards.of_hero(id): m.owned[c.name] = minf(Num.N.maxCopies, owned(m, c.name) + 1.0)


## The single cards a hero sells for Shards, always all of them: the cards of their realm in its element, and the neutral ones that suit
## them ("sells" in heroes.json). Their own cards come as a set (buy_set). Each card of a pack is sold by one hero. Nothing from a realm that isn't open yet.
static func stock(m: Dictionary, id: String) -> Array:
	var h: Dictionary = J.find(J.data("heroes.json"), func(x): return x.id == id)
	var suits := func(c: Dictionary) -> bool: return c.element != "Neutral" and c.collection == h.collection or h.get("sells", []).has(c.name)
	return Cards.cards_in(m.realms).filter(suits)


## What one more copy of a card costs when it is owned already.
static func copy_price(name: String) -> float:
	return SHARD_PRICE["Epic" if Epic.is_epic(name) else Cards.CARD[name].rarity]


static func shard_price(m: Dictionary, name: String) -> float:
	return copy_price(name) * (1.0 if owned(m, name) else FIRST_COPY)


## What one of each of a hero's own cards costs, owned or not. Cards that are complete cost nothing; 0 when all of them are.
static func set_price(m: Dictionary, id: String) -> float:
	return Cards.of_hero(id).reduce(func(n, c): return n + (copy_price(c.name) if owned(m, c.name) < Num.N.maxCopies else 0.0), 0.0) * SET_PART


static func buy_set(d: Dictionary, id: String) -> bool:
	var price := set_price(d.meta, id)
	if not Dynasty.heroes_open(d).has(id) or price <= 0.0 or d.meta.shards < price: return false
	d.meta.shards -= price
	buy_hero(d.meta, id)
	return true


## One more copy of a card from a hero who is with you, up to the most a player can have.
static func buy_from(d: Dictionary, id: String, name: String) -> bool:
	var m: Dictionary = d.meta
	if not Dynasty.heroes_open(d).has(id) or not stock(m, id).any(func(c): return c.name == name): return false
	var price := shard_price(m, name)
	if owned(m, name) >= Num.N.maxCopies or m.shards < price: return false
	m.shards -= price
	add_card(m, name)
	return true


## Every card a deck can be built from: the realms reached, and the cards of the heroes who joined. A card stays, also when its
## realm closed because the purchase was refunded.
static func pool(m: Dictionary) -> Array:
	var reached := func(c: Dictionary) -> bool: return Cards.REALMS.find(c.collection) < m.realms or not Dynasty.full and m.owned.has(c.name)
	return Cards.cards_in(float(Cards.REALMS.size())).filter(reached) + Cards.CARDS.filter(func(c): return c.get("hero") and has_hero(m, c.hero))


## The spells and equips a hero takes along: one of each per rank, and no copy that the deck already uses.
static func kit(m: Dictionary, id: String, rank: int, deck: Array) -> Array:
	return fit_kit(m, m.kits.get(id, []), rank, deck)


static func fit_kit(m: Dictionary, names: Array, rank: int, deck: Array) -> Array:
	var room := { "spell": Heroes.slots(rank), "equip": Heroes.slots(rank) }
	var out := []
	for n in names:
		var row := Heroes.fits(n)
		if not row or room[row] <= 0 or deck.count(n) + out.count(n) >= Runebook.copies(m, n): continue
		room[row] -= 1
		out.append(n)
	return out


# ---------------- skill tree ----------------
## The highest level of this life.
static func level_cap(m: Dictionary) -> float:
	return Num.N.levelCap + Num.N.capPerRebirth * m.rebirths


static func points_spent(m: Dictionary) -> float:
	var sum := 0.0
	for name in m.skills: if SKILL.has(name): sum += SKILL[name].points * m.skills[name]
	return sum


static func points_at(level: float) -> float:
	return floorf(level / Num.N.levelsPerPoint)


static func points_free(m: Dictionary, level: float) -> float:
	return points_at(minf(level, level_cap(m))) - points_spent(m)


## Why a skill can't be learned now, or null.
static func can_learn(m: Dictionary, level: float, name: String) -> Variant:
	if not SKILL.has(name): return "Unknown skill."
	var sk: Dictionary = SKILL[name]
	if m.skills.get(name, 0.0) >= sk.max: return "You have this skill at its highest rank."
	if points_spent(m) < sk.gate: return "Spend %s more points to open this tier." % J.s(sk.gate - points_spent(m))
	var free := points_free(m, level)
	if free < sk.points: return "This skill costs %s point%s (current: %s)." % [J.s(sk.points), "s" if sk.points > 1.0 else "", J.s(free)]
	return null


static func learn(m: Dictionary, level: float, name: String) -> bool:
	if can_learn(m, level, name) != null: return false
	m.skills[name] = m.skills.get(name, 0.0) + 1.0
	return true


## The first reset of each life is free.
static func respec_price(m: Dictionary) -> float:
	return 0.0 if m.freeRespec else _paid_respec(m, m.paidRespecs)


## What the reset after the next one will cost.
static func later_respec_price(m: Dictionary) -> float:
	return _paid_respec(m, m.paidRespecs + (0.0 if m.freeRespec else 1.0))


## Forgets all skills, so their points can be spent again.
static func respec(d: Dictionary) -> bool:
	var m: Dictionary = d.meta
	if m.skills.is_empty() or not pay(d, respec_price(m)): return false
	if m.freeRespec: m.freeRespec = false
	else: m.paidRespecs += 1.0
	m.skills = {}
	return true


static func _paid_respec(m: Dictionary, paid: float) -> float:
	return RESPEC_PRICE * pow(2.0, paid) * (2.0 if has_line(m, "Spark-Hungry") else 1.0)


# ---------------- research ----------------
static func lv(m: Dictionary, name: String) -> float:
	return m.research.get(name, 0.0)


## A percent project's multiplier at the levels in `rs`.
static func research_mult(rs: Dictionary, name: String) -> float:
	return 1.0 + (PROJECT[name].step if PROJECT.has(name) else 0.0) / 100.0 * rs.get(name, 0.0)


## Hours of income held while away, with this many levels of Long Watch.
static func away_cap_h(m: Dictionary, long_watch := lv(m, "Long Watch")) -> float:
	return Num.N.passiveCapH + PROJECT["Long Watch"].step * long_watch + (4.0 if has_line(m, "Slow Burn") else 0.0)


## What a project raises, what it gives now and at the next level.
static func research_nums(m: Dictionary, name: String) -> Dictionary:
	var p: Dictionary = PROJECT[name]
	var gives := func(level: float) -> String: return J.s(away_cap_h(m, level)) + "h" if p.unit == "h" else "+%s%s" % [J.s(p.step * level), p.unit]
	return { "stat": p.stat, "now": gives.call(lv(m, name)), "next": gives.call(lv(m, name) + 1.0) }


## The later realms' projects open with the second realm.
static func projects_for(m: Dictionary) -> Array:
	return PROJECTS.filter(func(p): return p.collection == "vaelbrine" or m.realms >= 2.0)


static func list_price(m: Dictionary, name: String) -> float:
	return J.rnd(100.0 * pow(1.45, lv(m, name)))


## The first project is free once research opens: nothing researched or running yet.
static func first_project_free(m: Dictionary) -> bool:
	return m.emberEarned >= RESEARCH_UNLOCK and m.research.is_empty() and m.job == null


## What starting it costs now.
static func research_price(m: Dictionary, name: String) -> float:
	return 0.0 if first_project_free(m) else list_price(m, name)


## In milliseconds.
static func research_time(m: Dictionary, name: String) -> float:
	return 5.0 * 60.0 * 1000.0 * pow(1.08, lv(m, name)) * (0.7 if has_line(m, "Pleomane's Notes") else 1.0)


## What finishing the running project at once costs.
static func rush_price(m: Dictionary) -> float:
	return J.rnd(maxf(50.0, m.job.price) * (2.0 if has_line(m, "Pleomane's Notes") else 1.0)) if m.job != null else 0.0


## Starts a project, paying its price with `take`. The job keeps the list price, so rushing even the free first project costs what that
## level is worth.
static func start_research(m: Dictionary, name: String, now: float, take: Callable) -> bool:
	if m.job != null or m.emberEarned < RESEARCH_UNLOCK: return false
	if not take.call(research_price(m, name)): return false
	var time := research_time(m, name)
	m.job = { "name": name, "ends": now + time, "time": time, "price": list_price(m, name) }
	return true


## How long the running project takes in all. Projects that were started before the save knew are worked out again.
static func job_time(m: Dictionary) -> float:
	return m.job.get("time", research_time(m, m.job.name))


## Finishes the running project now, for its price. tick_research then gives the level.
static func rush(d: Dictionary, now: float) -> bool:
	if d.meta.job == null or not pay(d, rush_price(d.meta)): return false
	d.meta.job.ends = now
	return true


## Finishes the running project once its time is up. Returns its name, or null. A clock that was ahead when the project started and
## was then set right doesn't make the project longer.
static func tick_research(m: Dictionary, now: float) -> Variant:
	if m.job == null: return null
	m.job.ends = minf(m.job.ends, now + job_time(m))
	if now < m.job.ends: return null
	var name: String = m.job.name
	m.research[name] = lv(m, name) + 1.0
	m.job = null
	return name
