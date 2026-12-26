class_name Meta
# Between sieges (prototype): the card collection, Spark packs with pity, the rotating offer, Shards and
# card ranks, the deck, the skill tree and the research workshop. Plain TypeScript, no DOM; the
# dynasty save carries the state. Numbers follow SPEC §5-§7 (placeholders).

# ---------------- packs ----------------
static var PACK_PRICE: float
static var PACK_SIZE: float
static var PITY_RARE: float
static var ODDS: Array
## Packs: one pack per collection, named by how it plays, the realm as its subtitle; a collection's pack
##  opens with its realm. This replaced the Tide / Garrison / Engines / Arcana / Forge themes.
static var THEMES: Array
## Ten packs at once cost nine.
static var PACK_BUNDLE: float
static var BUNDLE_FREE: float
## Free packs for the first win over each realm boss.
const BOSS_PACKS := 10.0
static var SHARD_VALUE: Dictionary
static var RARITY_FACTOR: Dictionary
# ---------------- rotating offer ----------------
static var BUY_OWNED: Dictionary
static var BUY_NEW: Dictionary
# ---------------- deck ----------------
static var DECK_SIZE: float
static var TIERS: Array
static var SKILL: Dictionary
static var PROJECTS: Array
static var PROJECT: Dictionary
static var RESEARCH_UNLOCK: float
static var GEM_UPS: Array

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	PACK_PRICE = 200.0
	PACK_SIZE = 4.0
	PITY_RARE = 10.0
	ODDS = [["Common", 0.68], ["Uncommon", 0.26], ["Rare", 0.06]]
	THEMES = [{ "id": "rising-tide", "name": "Rising Tide", "blurb": "Vaelbrine", "has": func(c): return (c.collection == "vaelbrine"), "realm": 1.0 }, { "id": "firebreak", "name": "Firebreak", "blurb": "Vulkrave", "has": func(c): return ((c.collection == "vulkrave") or (not (not c.get("shared")))), "realm": 2.0 }, { "id": "long-furrow", "name": "The Long Furrow", "blurb": "Thornmarch", "has": func(c): return ((c.collection == "thornmarch") or (not (not c.get("shared")))), "realm": 3.0 }, { "id": "deep-seam", "name": "Deep Seam", "blurb": "Coldharrow", "has": func(c): return ((c.collection == "coldharrow") or (not (not c.get("shared")))), "realm": 4.0 }]
	PACK_BUNDLE = 10.0
	BUNDLE_FREE = 1.0
	SHARD_VALUE = { "Common": 1.0, "Uncommon": 3.0, "Rare": 10.0 }
	RARITY_FACTOR = { "Common": 1.0, "Uncommon": 2.0, "Rare": 4.0 }
	BUY_OWNED = { "Common": 60.0, "Uncommon": 150.0, "Rare": 400.0 }
	BUY_NEW = { "Common": 120.0, "Uncommon": 300.0, "Rare": 800.0 }
	DECK_SIZE = 30.0
	TIERS = []
	for col in J.data("trees.json"):
		for t in col.tiers:
			var gate: float = J.num(J.nn(J.g(J.rx_match(t.gate, r"(\d+) points"), J.k(1.0)), 0.0))
			var tier: float = TIERS.size() + 1.0
			TIERS.append({ "name": t.name, "gate": gate, "collection": col.collection, "skills": t.skills.map(func(s): return J.mix([s, { "tier": tier, "gate": gate, "collection": col.collection }])) })
	SKILL = J.from_entries(J.flat(TIERS.map(func(t): return t.skills)).map(func(s): return [s.name, s]))
	PROJECTS = J.data("research.json")
	PROJECT = J.from_entries(PROJECTS.map(func(p): return [p.name, p]))
	RESEARCH_UNLOCK = 300.0
	GEM_UPS = [{ "id": "slot2", "name": "Second research slot", "price": 250.0, "text": "Run 2 research projects at the same time" }, { "id": "presets", "name": "Deck presets", "price": 100.0, "text": "Save up to 3 decks and switch between them" }, { "id": "offer", "name": "Bigger daily offer", "price": 150.0, "text": "Gain 1 extra card in each daily offer" }, { "id": "respec", "name": "Spare skill reset", "price": 100.0, "text": "Gain 1 extra free reset for your skill tree after each reincarnation" }]


# export type Meta = {
#   /** copies owned per card (at most N.maxCopies; extra copies melt into Shards) */ owned: Record<string, number>;
#   /** permanent rank per card, 1 to 3 */ ranks: Record<string, number>;
#   shards: number;
#   /** packs opened per theme since the last Rare in it */ dry: Record<string, number>;
#   packs: number; freePack: boolean; /** free packs won from realm bosses, not opened yet */ wonPacks: number; /** how many of them hold a sure Rare */ rarePacks: number;
#   /** the deck for the next siege (30 cards) */ deck: string[];
#   offer: { day: string; cards: { name: string; price: number; sold: boolean }[] } | null;
#   skills: Record<string, number>; paidRespecs: number; freeRespec: boolean;
#   research: Record<string, number>; job: Job | null;
#   /** Gem upgrades (SPEC §7.5, one-time, kept forever): second research slot, deck presets, +1 offer card, +1 free respec */ gemUps: Partial<Record<GemUp, true>>; job2: Job | null; presets: (string[] | null)[]; extraRespec: boolean;
#   emberEarned: number;
#   /** realms reached (1 = Vaelbrine; beating Drownmother opens Vulkrave) */ realms: number;
#   /** reincarnations done, and the bloodline traits picked (they stack) */ rebirths: number; bloodlines: string[];
# };

# export type Job = { name: string; ends: number; price: number };

static func new_meta() -> Dictionary:
	var owned: Dictionary = {}
	for n in Cards.STARTER_DECK:
		owned[n] = (owned.get(n) if owned.get(n) != null else 0.0) + 1.0
	return {
		"owned": owned,
		"ranks": {},
		"shards": 0.0,
		"dry": {},
		"packs": 0.0,
		"freePack": false,
		"wonPacks": 0.0,
		"rarePacks": 0.0,
		"deck": J.slice(Cards.STARTER_DECK),
		"offer": null,
		"skills": {},
		"paidRespecs": 0.0,
		"freeRespec": true,
		"research": {},
		"job": null,
		"emberEarned": 0.0,
		"realms": 1.0,
		"rebirths": 0.0,
		"bloodlines": [],
		"gemUps": {},
		"job2": null,
		"presets": [null, null, null],
		"extraRespec": false,
	}


## The packs on sale: each needs its realm open.
static func themes_for(m: Dictionary) -> Array:
	return THEMES.filter(func(t): return ((t.get("realm") if t.get("realm") != null else 1.0) <= m.realms))


static func theme_pool(theme: String, realms = null) -> Array:
	if realms == null: realms = 1.0
	var t = J.find(THEMES, func(x): return (x.id == theme))
	# the neutral machines are in every pack
	return [] if ((t.get("realm") if t.get("realm") != null else 1.0) > realms) else Cards.cards_in(realms).filter(func(c): return t["has"].call(c))


static func theme_complete(m: Dictionary, theme: String) -> bool:
	return theme_pool(theme, m.realms).all(func(c): return ((m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0) > 0.0))


static func has_line(m: Dictionary, name: String) -> bool:
	return m.bloodlines.has(name)


## Packs that can be opened now for nothing: the gift of the first castle and those won from realm bosses.
static func free_packs(m: Dictionary) -> float:
	return m.wonPacks + (1.0 if m.freePack else 0.0)


## Price of n packs (Shard Hoarder: +15%).
static func pack_price(m: Dictionary, n = null) -> float:
	if n == null: n = 1.0
	return J.rnd((PACK_PRICE * (1.15 if has_line(m, "Shard Hoarder") else 1.0))) * ((n - BUNDLE_FREE) if (n >= PACK_BUNDLE) else n)


## Packs without a Rare before one is guaranteed (Hard Bargainer: 25% slower).
static func pity_rare(m: Dictionary) -> float:
	return J.rnd((PITY_RARE * (1.25 if has_line(m, "Hard Bargainer") else 1.0)))


static func shard_press(m: Dictionary) -> float:
	return research_mult(m.research, "Shard Press") * (1.5 if has_line(m, "Shard Hoarder") else 1.0)


## Shards a copy past the limit melts into.
static func shards_for(m: Dictionary, name: String) -> float:
	return J.rnd((SHARD_VALUE.get(Cards.CARD.get(name).rarity) * shard_press(m)))


## Add one copy; past the copy limit it melts into Shards. Returns 'new', 'copy' or the Shards gained.
static func add_card(m: Dictionary, name: String):
	var have: float = m.owned.get(name) if m.owned.get(name) != null else 0.0
	if have >= Num.N.maxCopies:
		var sh: float = shards_for(m, name)
		m.shards += sh
		return sh
	m.owned[name] = have + 1.0
	return "copy" if have else "new"


# export type PackCard = { name: string; result: 'new' | 'copy' | number };

## Open a pack of a theme. Pity: until the theme is complete, every pack holds at least one card you don't own;
##  a Rare is guaranteed by the 10th pack in a theme without one.
## allNew: the first (free) pack swaps every card you already own for one you don't, so it never starts with Shards.
static func open_pack(m: Dictionary, theme: String, seed_: float, all_new = null) -> Array:
	if all_new == null: all_new = false
	var r: Rng = Rng.new(seed_)
	var pool: Array = theme_pool(theme, m.realms)
	var by_rarity: Callable = func(rar: String): return pool.filter(func(c): return (c.rarity == rar))
	var roll_rarity: Callable = func():
		var x: float = r.next()
		for it1_ in ODDS:
			var rar = J.at(it1_, 0)
			var p = J.at(it1_, 1)
			x -= p
			if (x < 0.0) and by_rarity.call(rar).size():
				return rar
		return "Common"
	
	var picks: Array = []
	for i in int(ceilf(PACK_SIZE)):
		var list: Array = by_rarity.call(roll_rarity.call())
		picks.append(list[r.pick(list.size())].name)
	var rares: Array = by_rarity.call("Rare")
	if ((((m.dry.get(theme) if m.dry.get(theme) != null else 0.0) + 1.0) >= pity_rare(m)) and rares.size()) and (not picks.any(func(n: String): return (Cards.CARD.get(n).rarity == "Rare"))):
		picks[(PACK_SIZE - 1.0)] = rares[r.pick(rares.size())].name
	var unowned: Array = pool.filter(func(c): return ((not (m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0)) and (not picks.has(c.name))))
	if unowned.size() and picks.all(func(n: String): return ((m.owned.get(n) if m.owned.get(n) != null else 0.0) > 0.0)):
		var slot: float = J.find_ix(picks, func(n: String): return (Cards.CARD.get(n).rarity != "Rare"))
		picks[(slot if (slot >= 0.0) else 0.0)] = unowned[r.pick(unowned.size())].name
	if all_new:
		for i in picks.size():
			if (not (m.owned.get(picks[i]) if m.owned.get(picks[i]) != null else 0.0)) and (picks.find(picks[i]) == i):
				continue
			var fresh: Array = pool.filter(func(c): return ((not (m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0)) and (not picks.has(c.name))))
			var same: Array = fresh.filter(func(c): return (c.rarity == Cards.CARD.get(picks[i]).rarity))
			var from: Array = same if same.size() else fresh
			if from.size():
				picks[i] = from[r.pick(from.size())].name
	m.dry[theme] = 0.0 if picks.any(func(n: String): return (Cards.CARD.get(n).rarity == "Rare")) else ((m.dry.get(theme) if m.dry.get(theme) != null else 0.0) + 1.0)
	m.packs += 1.0
	return picks.map(func(name: String): return { "name": name, "result": add_card(m, name) })


## Each card's chance on one draw, and how those chances split between new cards, more copies and Shards. The pack
##  guarantees (a card you lack, a Rare in time) come on top.
static func draw_odds(m: Dictionary, theme: String) -> Dictionary:
	var pool: Array = theme_pool(theme, m.realms)
	var out: Dictionary = { "per": {}, "fresh": 0.0, "copy": 0.0, "shards": 0.0 }
	for c in pool:
		var p: float = J.find(ODDS, func(o): return (o[0.0] == c.rarity))[1.0] / float(pool.filter(func(x): return (x.rarity == c.rarity)).size())
		var n: float = m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0
		out.per[c.name] = p
		out[("shards" if (n >= Num.N.maxCopies) else ("copy" if n else "fresh"))] += p
	return out


static func day_key(now: float) -> String:
	return J.day(now)


## 5 cards, refreshed at local midnight: 3 you own (buy a copy) and 2 you don't (or more owned when all are owned).
static func refresh_offer(m: Dictionary, now: float) -> Dictionary:
	var day: String = day_key(now)
	if J.g(m.offer, "day") == day:
		return m.offer
	var h: float = 0.0
	for ch in day:
		h = J.u32(((h * 31.0) + float(ch.unicode_at(int(0.0)))))
	var r: Rng = Rng.new(J.xor(h, m.packs))
	var pick: Callable = func(list, n: float):
		var a: Array = J.slice(list)
		var out: Array = []
		while a.size() and (out.size() < n):
			out.append(J.splice(a, r.pick(a.size()), 1.0, [])[0.0])
		return out
	
	var pool: Array = Cards.cards_in(m.realms)
	var size: float = (5.0 + (1.0 if has_line(m, "Hard Bargainer") else 0.0)) + (1.0 if J.g(m.gemUps, "offer") else 0.0)
	var off: float = 0.8 if has_line(m, "Hard Bargainer") else 1.0
	var fresh: Array = pick.call(pool.filter(func(c): return (not (m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0))), 2.0)
	var have: Array = pick.call(pool.filter(func(c): return (((m.owned.get(c.name) if m.owned.get(c.name) != null else 0.0) > 0.0) and (not J.has(fresh, c)))), (size - fresh.size()))
	m.offer = { "day": day, "cards": J.cat([have.map(func(c): return { "name": c.name, "price": J.rnd((BUY_OWNED.get(c.rarity) * off)), "sold": false }), fresh.map(func(c): return { "name": c.name, "price": J.rnd((BUY_NEW.get(c.rarity) * off)), "sold": false })]) }
	return m.offer


# ---------------- ranks ----------------
static func rank_cost(name: String, to: float):
	var c = Cards.CARD.get(name)
	if ((not (c != null)) or (to < 2.0)) or (to > 3.0):
		return null
	var v: float = SHARD_VALUE.get(c.rarity)
	var f: float = RARITY_FACTOR.get(c.rarity)
	return { "shards": (4.0 * v), "embers": (400.0 * f) } if (to == 2.0) else { "shards": (12.0 * v), "embers": (1500.0 * f) }


static func rank_of(m: Dictionary, name: String) -> float:
	return m.ranks.get(name) if m.ranks.get(name) != null else 1.0


static func deck_problems(m: Dictionary, deck: Array):
	if deck.size() != DECK_SIZE:
		return "Your deck needs exactly " + J.s(DECK_SIZE) + " cards (current: " + J.s(deck.size()) + ")."
	var n: Dictionary = {}
	for c in deck:
		n[c] = (n.get(c) if n.get(c) != null else 0.0) + 1.0
	for c in J.keys(n):
		if n.get(c) > (m.owned.get(c) if m.owned.get(c) != null else 0.0):
			return "Your deck has more copies of " + c + " than you own (" + J.s((m.owned.get(c) if m.owned.get(c) != null else 0.0)) + ")."
	return null


# ---------------- heroes ----------------
const HERO_PRICE := 3000.0  ## a hero with one of each of their cards
const SET_PRICE := 500.0  ## one more of each

## The heroes who can be bought: everyone who comes from no realm.
static func for_sale() -> Array:
	return J.data("heroes.json").filter(func(h): return h.get("pack"))


static func has_hero(m: Dictionary, id: String) -> bool:
	return m.get("joined", []).has(id)


## What the next thing in a hero's pack costs: the hero, then a second and a third set of the cards; 0 when there is nothing left.
static func hero_price(m: Dictionary, id: String) -> float:
	if not has_hero(m, id): return HERO_PRICE
	return SET_PRICE if Cards.of_hero(id).any(func(c): return J.nn(m.owned.get(c.name), 0.0) < Num.N.maxCopies) else 0.0


## Without the full game one hero from no realm can join, whom the player picks. The others wait.
static func hero_waits(m: Dictionary, id: String) -> bool:
	return not Dynasty.full and not has_hero(m, id) and m.get("joined", []).size() >= Dynasty.FREE_HEROES


## The hero joins (the first time) and one of each card is added. The caller takes the Sparks.
static func buy_hero(m: Dictionary, id: String) -> void:
	if not has_hero(m, id): J.dflt(m, "joined", []).append(id)
	for c in Cards.of_hero(id): m.owned[c.name] = minf(Num.N.maxCopies, J.nn(m.owned.get(c.name), 0.0) + 1.0)


## Every card a deck can be built from: the realms reached, and the cards of the heroes who joined. A card stays, also when its
## realm closed because the purchase was refunded.
static func pool(m: Dictionary) -> Array:
	var realms: float = m.realms
	return Cards.cards_in(float(Cards.REALMS.size())).filter(func(c): return Cards.REALMS.find(c.collection) < realms or not Dynasty.full and m.owned.has(c.name)) + Cards.CARDS.filter(func(c): return c.get("hero") and has_hero(m, c.hero))


## The spells and equips a hero takes along: one of each per rank, and no copy that the deck already uses.
static func kit(m: Dictionary, id: String, rank: int, deck: Array) -> Array:
	return fit_kit(m, J.nn(J.g(m.get("kits"), id), []), rank, deck)


static func fit_kit(m: Dictionary, names: Array, rank: int, deck: Array) -> Array:
	var room := { "spell": Heroes.slots(rank), "equip": Heroes.slots(rank) }
	var out := []
	for n in names:
		var row := Heroes.fits(n)
		if not row or room[row] <= 0 or deck.count(n) + out.count(n) >= J.nn(m.owned.get(n), 0.0): continue
		room[row] -= 1
		out.append(n)
	return out


# ---------------- skill tree ----------------
# type Skill = { name: string; points: number; max: number; text: string; tier: number; gate: number; collection: string };

# type TreeJson = { collection: string; tiers: { name: string; gate: string; skills: { name: string; points: number; max: number; text: string }[] }[] }[];

## Every skill works in the prototype; tiers open by points spent (the level cap rises with each reincarnation).
static func playable_skill(_sk: Dictionary) -> bool:
	return true


## The dynasty level cap: 60, +30 per reincarnation.
static func level_cap(m: Dictionary) -> float:
	return Num.N.levelCap + (Num.N.capPerRebirth * m.rebirths)


static func points_spent(m: Dictionary) -> float:
	return J.reduce(J.entries(m.skills), 0.0, func(a: float, p1_):
		var n = J.at(p1_, 0)
		var r = J.at(p1_, 1)
		return a + ((J.nn(J.g(SKILL.get(n), "points"), 0.0)) * r)
	)


## Skill points: one every N.levelsPerPoint dynasty levels (3), so the tree keeps its old budget of about 20 by the cap.
static func points_at(level: float) -> float:
	return floorf((level / float(Num.N.levelsPerPoint)))


static func points_free(m: Dictionary, level: float) -> float:
	return points_at(minf(level, level_cap(m))) - points_spent(m)


static func can_learn(m: Dictionary, level: float, name: String):
	var sk = SKILL.get(name)
	if not (sk != null):
		return "Unknown skill."
	if (m.skills.get(name) if m.skills.get(name) != null else 0.0) >= sk["max"]:
		return "You have this skill at its highest rank."
	if points_spent(m) < sk.gate:
		return "Spend " + J.s((sk.gate - points_spent(m))) + " more points to open this tier."
	if points_free(m, level) < sk.points:
		return "This skill costs " + J.s(sk.points) + " point" + ("s" if (sk.points > 1.0) else "") + " (current: " + J.s(points_free(m, level)) + ")."
	return null


static func learn(m: Dictionary, level: float, name: String) -> bool:
	if can_learn(m, level, name):
		return false
	m.skills[name] = (m.skills.get(name) if m.skills.get(name) != null else 0.0) + 1.0
	return true


## Respec: the first each dynasty is free, then 500 × 2^k Sparks.
static func respec_price(m: Dictionary) -> float:
	return 0.0 if m.freeRespec or m.extraRespec else ((500.0 * J.pw(2.0, m.paidRespecs)) * (2.0 if has_line(m, "Spark-Hungry") else 1.0))


# ---------------- research ----------------
# A research project (data/research.json owns its numbers): each level gives +step of `stat`, in percent or in hours
#  held offline (unit 'h'); `lever` names the siege multiplier (Eff) it raises, when it has one.
# type Project = { name: string; perLevel: string; collection: string; stat: string; step: number; unit: '%' | 'h'; lever?: string };

## A percent project's multiplier at the levels in `rs`: 1 + step% per level.
static func research_mult(rs: Dictionary, name: String) -> float:
	return 1.0 + (((J.nn(J.g(PROJECT.get(name), "step"), 0.0)) / 100.0) * (rs.get(name) if rs.get(name) != null else 0.0))


## Hours of passive income held while away: the base cap, Long Watch's hours per level, Slow Burn's +4.
static func away_cap_h(m: Dictionary, long_watch = null) -> float:
	if long_watch == null: long_watch = (m.research.get("Long Watch") if m.research.get("Long Watch") != null else 0.0)
	return (Num.N.passiveCapH + ((J.nn(J.g(PROJECT.get("Long Watch"), "step"), 0.0)) * long_watch)) + (4.0 if has_line(m, "Slow Burn") else 0.0)


## The research panel's numbers (UI review: numbers, not prose): a project's stat, what it gives now and at the next level.
static func research_nums(m: Dictionary, name: String) -> Dictionary:
	var p = PROJECT.get(name)
	var l: float = lv(m, name)
	var at: Callable = func(k: float): return ((J.s(away_cap_h(m, k)) + "h") if (p.unit == "h") else ("+" + J.s(p.step * k) + "%"))
	return { "stat": p.stat, "now": at.call(l), "next": at.call(l + 1.0) }


## Projects on offer: Vulkrave's open with the realm.
static func projects_for(m: Dictionary) -> Array:
	return PROJECTS.filter(func(p): return ((p.collection == "vaelbrine") or (m.realms >= 2.0)))


## A project's price at its next level: 100 × 1.45 per level done.
static func list_price(m: Dictionary, name: String) -> float:
	return J.rnd((100.0 * J.pw(1.45, (m.research.get(name) if m.research.get(name) != null else 0.0))))


## The first project is free once research opens: nothing researched or running yet.
static func first_project_free(m: Dictionary) -> bool:
	return (((m.emberEarned >= RESEARCH_UNLOCK) and (not J.keys(m.research).size())) and (not (m.job != null))) and (not (m.job2 != null))


## What starting it costs now.
static func research_price(m: Dictionary, name: String) -> float:
	return 0.0 if first_project_free(m) else list_price(m, name)


static func research_time(m: Dictionary, name: String) -> float:
	return (((5.0 * 60.0) * 1000.0) * J.pw(1.08, (m.research.get(name) if m.research.get(name) != null else 0.0))) * (0.7 if has_line(m, "Pleomane's Notes") else 1.0)


static func rush_price(m: Dictionary, k = null) -> float:
	if k == null: k = "job"
	var j = m.get(k)
	return J.rnd((maxf(50.0, j.price) * (2.0 if has_line(m, "Pleomane's Notes") else 1.0))) if j != null else 0.0


## Start a project in the free slot, paying its price with `pay` (Sparks belong to the dynasty). The job keeps the list price,
##  so rushing even the free first project costs what that level is worth. False when it can't start or isn't paid.
static func start_research(m: Dictionary, name: String, now: float, pay: Callable) -> bool:
	var slot = free_job_slot(m)
	if ((not slot) or (m.emberEarned < RESEARCH_UNLOCK)) or [m.job, m.job2].any(func(j): return (J.g(j, "name") == name)):
		return false
	var p: float = research_price(m, name)
	if not pay.call(p):
		return false
	m[slot] = { "name": name, "ends": (now + research_time(m, name)), "price": maxf(p, list_price(m, name)) }
	return true


## Finish a running project whose timer is up. Returns the project's name when one completed.
static func tick_research(m: Dictionary, now: float):
	for k in ["job", "job2"]:
		var j = m.get(k)
		if (not (j != null)) or (now < j.ends):
			continue
		m.research[j.name] = (m.research.get(j.name) if m.research.get(j.name) != null else 0.0) + 1.0
		m[k] = null
		return j.name
	return null


## The research slot a new project goes in: the first, or the second once bought with Gems; null when both are busy.
static func free_job_slot(m: Dictionary):
	return "job" if not (m.job != null) else ("job2" if J.g(m.gemUps, "slot2") and (not (m.job2 != null)) else null)


# ---------------- Gem upgrades (SPEC §7.5): one-time, convenience only, paid from the shared platform wallet ----------------
# export type GemUp = 'slot2' | 'presets' | 'offer' | 'respec';

## An upgrade's line with what the player has now (say the current number).
static func gem_up_text(m: Dictionary, g: Dictionary) -> String:
	var has: float = 1.0 if m.gemUps.get(g.id) else 0.0
	var now: float = { "slot2": (1.0 + has), "presets": (3.0 if has else 1.0), "offer": ((5.0 + (1.0 if has_line(m, "Hard Bargainer") else 0.0)) + has), "respec": (1.0 + has) }.get(g.id)
	return g.text + " (current: " + J.s(now) + ")."


## Apply a Gem upgrade (the caller takes the Gems).
static func buy_gem_up(m: Dictionary, id: String) -> bool:
	if m.gemUps.get(id) or (not GEM_UPS.any(func(g): return (g.id == id))):
		return false
	m.gemUps[id] = true
	if id == "respec":
		m.extraRespec = true
	if id == "offer":
		m.offer = null  # re-roll today's offer with the extra card
	return true


static func lv(m: Dictionary, name: String) -> float:
	return m.research.get(name) if m.research.get(name) != null else 0.0


