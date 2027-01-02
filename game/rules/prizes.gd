class_name Prizes
## What Omens leave behind between sieges. Before every siege from the third on you may pick one of 3 new Omens, or the
## last one again as long as its final mark isn't reached. Each Omen has 5 marks: the damage dealt in one siege (Hurt.dealt). A mark
## pays once in a life. Relics won this way come along into every siege. A reincarnation clears it all.

const FROM := 2.0  ## sieges behind you when the first Omens are offered
const NEW := 3
## "danger": a mark takes as much damage as all enemies have health that come until then, in the first realm and without a head start. Enemies
## gain health by a part, so the same step of Danger from mark to mark is the same time of fighting, about 2 minutes.
const MARKS := [
	{ "danger": 30.0, "shards": 10.0 },
	{ "danger": 40.0, "pack": 1.0 },
	{ "danger": 50.0, "relic": 1.0 },
	{ "danger": 60.0, "pack": 1.0, "rare": 1.0 },
	{ "danger": 70.0, "relic": 1.0 },
]
const HARDER := 2.5  ## times the damage for every Omen that is finished in this life
const MORE := 0.2  ## of the first prize, added to Shards and packs for every Omen that is finished in this life
const RICHER := 0.5  ## and the part by which every reincarnation raises all of them, as it does with XP
const CARRY := 3  ## relics that come along at once
const FIRST := 8  ## relics that can be won before any are open in Spoils
## No use from the first wave on: without a new card each wave a siege ends far sooner.
const NEVER := ["hungry"]


static func fresh() -> Dictionary:
	return { "marks": {}, "last": "", "offer": [], "for": -1.0, "relics": [], "carry": [], "picks": [] }


static func due(d: Dictionary) -> bool:
	return d.sieges >= FROM or d.meta.rebirths > 0.0


static func marks(d: Dictionary, id: String) -> int:
	return int(d.omens.marks.get(id, 0.0))


static func finished(d: Dictionary, id: String) -> bool:
	return marks(d, id) >= MARKS.size()


## Can it be played, or does it come with the full game?
static func is_open(id: String) -> bool:
	return Dynasty.full or Dynasty.FREE_OMENS.has(id)


## The Omens chosen in this life: the last one, then those with marks left to win, then the finished ones.
static func met(d: Dictionary) -> Array:
	var all := Omens.ORDER.filter(func(id): return d.omens.marks.has(id))
	var out := all.filter(func(id): return id == d.omens.last)
	for done in [false, true]: out += all.filter(func(id): return not out.has(id) and finished(d, id) == done)
	return out


# ---------------- which Omens are on offer ----------------
## The one that isn't finished yet first, then 3 that are new in this life. With fewer than 3 new ones left, those that were left behind
## unfinished come back, then the finished ones. What is offered stays until the next siege, except an Omen that this deck can't have.
static func offer(d: Dictionary, deck: Array, hero: bool) -> Array:
	var o: Dictionary = d.omens
	var can := Omens.ORDER.filter(func(id): return is_open(id) and Omens.why_not(id, deck, hero) == "")
	var again: Array = [o.last] if can.has(o.last) and not finished(d, o.last) else []
	if o.for != d.sieges:
		o.for = d.sieges
		o.offer = []
	o.offer = o.offer.filter(func(id): return can.has(id) and not again.has(id))
	var r := Rng.new(J.u32(J.xor(d.year * 7919.0, d.sieges * 2654435761.0 + d.meta.rebirths)))
	var rest := can.filter(func(id): return not again.has(id) and not o.offer.has(id))
	for kind in [func(id): return not o.marks.has(id), func(id): return not finished(d, id), func(_id): return true]:
		var left := rest.filter(kind)
		while o.offer.size() < NEW and left:
			var id: String = left.pop_at(int(r.pick(left.size())))
			o.offer.append(id)
			rest.erase(id)
	return again + o.offer


## The Omen of the next siege, "" for none. An Omen counts as met once it is picked.
static func choose(d: Dictionary, id: String) -> void:
	if not id: return
	d.omens.last = id
	if not d.omens.marks.has(id): d.omens.marks[id] = 0.0


# ---------------- marks ----------------
## The health of all enemies who come until this Danger, under an Omen in the first realm.
static func health(danger: float) -> float:
	var sizes: float = (Num.N.lullX * (Num.N.surgeEvery - 1.0) + Num.N.surgeX) / Num.N.surgeEvery
	var bands: float = Num.of_realm("riseS", 0.0) / Num.N.bandS
	var sum := 0.0
	for w in range(1, int(danger) + 1): sum += Num.mobs_in(float(w)) * Num.mob_hp(float(w))
	return sum * sizes * bands * Omens.TOUGH


## The damage that mark i takes now. It grows with every Omen finished, and by all that reincarnations add to your damage.
## A head start changes nothing about it: whoever skips still has to deal all of it.
static func needs(d: Dictionary, i: int) -> float:
	return health(MARKS[i].danger) * harder(d)


static func harder(d: Dictionary) -> float:
	return J.pw(HARDER, finished_all(d)) * J.pw(Num.heritage_dmg(), d.meta.rebirths)


## What mark i wins now: Shards and packs grow with every Omen finished, and a new life starts over from a higher first prize. A relic stays
## one relic, and one pack has the sure Rare.
static func prize(d: Dictionary, i: int) -> Dictionary:
	var m: Dictionary = MARKS[i].duplicate()
	var size: float = (1.0 + MORE * finished_all(d)) * (1.0 + RICHER * d.meta.rebirths)
	for k in ["shards", "pack"]: if m.has(k): m[k] = floorf(m[k] * size + 0.001)
	return m


## How many Omens are finished in this life.
static func finished_all(d: Dictionary) -> float:
	return float(Omens.ORDER.filter(func(id): return finished(d, id)).size())


## The damage this siege still has to deal for the next mark of its Omen.
static func to_next(d: Dictionary, s: Dictionary) -> float:
	return 0.0 if finished(d, s.omen) else maxf(0.0, needs(d, marks(d, s.omen)) - s.dealt)


## How much of that damage is dealt, 0 to 1.
static func part(d: Dictionary, s: Dictionary) -> float:
	return 1.0 if finished(d, s.omen) else clampf(s.dealt / needs(d, marks(d, s.omen)), 0.0, 1.0)


## Pays the marks this siege has reached and the Omen hasn't paid in this life. Gives them.
static func reach(d: Dictionary, s: Dictionary) -> Array:
	var id: String = s.omen
	if not id: return []
	var got := []
	while not finished(d, id) and s.dealt >= needs(d, marks(d, id)):
		var m := prize(d, marks(d, id))
		d.omens.marks[id] = marks(d, id) + 1.0
		d.meta.shards += m.get("shards", 0.0)
		d.meta.wonPacks += m.get("pack", 0.0)
		d.meta.rarePacks += m.get("rare", 0.0)
		if m.get("relic"): win_relic(d)
		got.append(m)
	return got


# ---------------- relics ----------------
## Relics that can be won: those open in Spoils that you haven't won in this life and that are of use from the first wave on.
static func pool(d: Dictionary) -> Array:
	var open := Spoils.heir_pool(d)
	if open.is_empty(): open = Spoils.HEIRLOOMS.slice(0, FIRST).map(func(h): return h.id)
	return open.filter(func(id): return not NEVER.has(id) and not d.omens.relics.has(id))


static func win_relic(d: Dictionary) -> void:
	d.omens.picks.append(J.u32(J.xor(J.now(), d.meta.shards * 7919.0 + d.omens.picks.size())))


## The three to choose from for a relic that was won, or none if there is nothing left to win.
static func relic_offer(d: Dictionary) -> Array:
	if d.omens.picks.is_empty(): return []
	var r := Rng.new(d.omens.picks[0])
	var all := pool(d)
	var out := []
	while out.size() < 3 and all: out.append(all.pop_at(int(r.pick(all.size()))))
	return out


static func take_relic(d: Dictionary, id: String) -> void:
	d.omens.picks.pop_front()
	if not id or d.omens.relics.has(id): return
	d.omens.relics.append(id)
	if d.omens.carry.size() < CARRY: d.omens.carry.append(id)


## Carries it along or leaves it at home. With three already along, the one that came first makes room.
static func swap(d: Dictionary, id: String) -> void:
	var c: Array = d.omens.carry
	if c.has(id): c.erase(id)
	elif d.omens.relics.has(id):
		if c.size() >= CARRY: c.pop_front()
		c.append(id)


## A new siege starts with them, as if each had been found before the first wave.
static func bring(s: Dictionary, ids: Array) -> void:
	for id in ids:
		if not Spoils.HEIR.has(id) or s.sp.heirs.has(id): continue
		s.sp.heirs.append(id)
		Spoils.put_on(s.eff, id)
