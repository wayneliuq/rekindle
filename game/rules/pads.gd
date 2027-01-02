class_name Pads
## The pads: a small deck of its own that the realm fills, the place each pad takes, what it costs and what it gives.
##
## The next pad card is always ready. `s.pads` keeps the deck: "unused" (its last is the ready one), "used", "free" (pads that still cost
## nothing) and "bought" (those that were paid for). `s.ground` has the kind of each pad on the map, in the order of s.padIds.

const APART := 8.0  ## map units between two pads at least: one step of the grid is less, a step askew is more
const FREE := 3.0  ## pads a siege starts with
const MOST := 12.0  ## on the map
const SHUFFLE := 2.0  ## crystals, the same in every realm
const AHEAD := 8.0  ## a head start brings a free pad for every so much Danger it skips
const HIGH := 1.2  ## times the range on High Ground
const KILN := 4.0  ## growth that a building on a Kiln starts with
const VEIN := 0.5  ## Affinity with every card that comes

## Every pad card: its name, and what it gives, on the card and in full.
const KIND := {
	"plain": { "name": "Pad", "gives": "No bonus", "say": "A place for one building." },
	"found": { "name": "Foundation", "gives": "+1 level", "say": "What you build here starts at level 2 instead of level 1." },
	"high": { "name": "High Ground", "gives": "+20% range", "say": "What stands here has 20% more range." },
	"spring": { "name": "Spring", "gives": "Room for\n+1 crystal", "say": "Your maximum mana goes up by 1." },
	"kiln": { "name": "Kiln", "gives": "4 Growth\nat once", "say": "What you build here starts with 4 Growth." },
	"root": { "name": "Rootbed", "gives": "Buildings\ngrow here", "say": "What stands here Grows." },
	"vein": { "name": "Vein", "gives": "+1 Affinity,\n2 cards", "say": "While something stands here, every 2nd card you get gives you +1 Affinity." } }
const DECK := [["plain", "found", "high", "spring"], ["plain", "found", "high", "kiln"], ["plain", "found", "high", "root"],
	["plain", "found", "high", "vein"]]


static func fresh(realm: float) -> Dictionary:
	return { "unused": DECK[realm].duplicate(), "used": [], "free": FREE, "bought": 0.0 }


## The pad that comes next.
static func ready(s: Dictionary) -> String:
	return s.pads.unused[-1]


static func kind(s: Dictionary, i: float) -> String:
	return J.nn(J.at(s.ground, i), "plain")


static func room(s: Dictionary) -> bool:
	return s.padIds.size() < most(s)


static func most(s: Dictionary) -> float:
	return MOST + s.eff.padPicks


# ---------------- the price ----------------
## What the next pad costs: "what" is "free", "mana", "cards", "building" or "affinity", and "n" how much of it (for a building, the least
## strength it must have).
static func price(s: Dictionary) -> Dictionary:
	if s.pads.free > 0.0: return { "what": "free", "n": 0.0 }
	var k: float = s.pads.bought
	match int(s.realm):
		1:
			var n := floorf(k * 0.25 + 0.5)
			return { "what": "cards" if n else "free", "n": n }
		2: return { "what": "building", "n": maxf(1.0, k) }
		3: return { "what": "affinity", "n": J.rnd(2.0 + 1.3 * k) }
	return { "what": "mana", "n": minf(6.0, 1.0 + floorf(k * 0.5)) }


## Can it be paid now?
static func payable(s: Dictionary) -> bool:
	var p := price(s)
	match p.what:
		"mana": return s.mana >= p.n
		"cards": return s.hand.size() >= p.n
		"building": return offering(s) >= 0
		"affinity": return s.aff >= p.n
	return true


## The building that pays for the next pad: the weakest that is strong enough; or -1.
static func offering(s: Dictionary) -> int:
	var all := range(s.slots.size()).filter(func(i): return Board.stands(s, i) != null)
	if all.size() < 2: return -1
	J.sort(all, func(a, b): return Board.stands(s, a).lvl - Board.stands(s, b).lvl)
	var strong := all.filter(func(i): return Board.stands(s, i).lvl >= price(s).n)
	return strong[0] if strong else -1


## The cards that would pay: those the player chose, filled up with what has been held longest.
static func _tolls(s: Dictionary, n: int, chosen: Array) -> Array:
	var rest: Array = J.sort(s.hand.filter(func(c): return not chosen.has(c.uid)), func(a, b): return b.get("held", 0.0) - a.get("held", 0.0))
	return (s.hand.filter(func(c): return chosen.has(c.uid)) + rest).slice(0, n)


static func _pay(s: Dictionary, with: Dictionary) -> void:
	var p := price(s)
	match p.what:
		"mana": s.mana -= p.n
		"affinity": Frost.spend(s, p.n)
		"building": Board.take_down(s, with.get("pad", offering(s)))
		"cards":
			var gone := _tolls(s, int(p.n), with.get("cards", []))
			s.hand = s.hand.filter(func(c): return not J.has(gone, c))
			for c in gone: Piles.discard(s, c)
			s.fx.append({ "e": "tolls", "names": gone.map(func(c): return c.name) })
	if s.pads.free > 0.0: s.pads.free -= 1.0
	else: s.pads.bought += 1.0


## Places where a card with the rune Praedium can be built, with a pad of its own.
static func brought(s: Dictionary, c: Dictionary) -> Array:
	if not Runes.has(c, "Praedium") or not room(s): return []
	var all: Array = RealmMap.map_of(s.realm).sites
	return open(s).filter(func(k): return Fx.target_kind(c.name) != "back" or all[int(k)].on != Fx.is_monument(s, c.name))


# ---------------- playing the card ----------------
## Places the pad can go to now.
static func sites(s: Dictionary) -> Array:
	return open(s) if room(s) and payable(s) else []


## Places with nothing on them or right beside them, so that no building hides another.
static func open(s: Dictionary) -> Array:
	var all: Array = RealmMap.map_of(s.realm).sites
	var out := []
	for k in all.size():
		if not s.padIds.any(func(id): return id == k or RealmMap.gap(all[id].pt, all[k].pt, Num.N.laneWidth) < APART): out.append(float(k))
	return out


## Puts the ready pad on a place and pays for it. `with`: the "cards" (uids) or the "pad" that the player pays with. Gives the new pad,
## or -1.
static func place(s: Dictionary, site: float, with := {}) -> float:
	if s.over or not sites(s).has(site): return -1.0
	if with.has("pad") and (Board.stands(s, with.pad) == null or Board.stands(s, with.pad).lvl < price(s).n): return -1.0
	_pay(s, with)
	var k: String = s.pads.unused.pop_back()
	s.pads.used.append(k)
	if s.pads.unused.is_empty():
		s.pads.unused = Piles.shuffle(s, s.pads.used)
		s.pads.used = []
	return add(s, site, k)


## A pad of this kind stands there from now on.
static func add(s: Dictionary, site: float, k: String) -> float:
	s.padIds.append(site)
	s.ground.append(k)
	s.slots.append(null)
	s.back.append(null)
	if k == "spring": Mana.forts_changed(s)
	Ledger.note(s.led, "site")
	Ledger.top(s.led, "mx:sites", s.slots.size())
	s.fx.append({ "e": "pad", "pad": s.slots.size() - 1.0, "kind": k })
	return s.slots.size() - 1.0


## All pad cards go back in, and another one comes up if there is one.
static func shuffle(s: Dictionary) -> bool:
	if s.over or s.mana < SHUFFLE: return false
	s.mana -= SHUFFLE
	var was := ready(s)
	s.pads.unused = Piles.shuffle(s, s.pads.unused + s.pads.used)
	s.pads.used = []
	if ready(s) == was: s.pads.unused.insert(0, s.pads.unused.pop_back())
	Ledger.note(s.led, "shuffle")
	s.fx.append({ "e": "padshuffle" })
	return true


# ---------------- what the ground gives ----------------
static func springs(s: Dictionary) -> float:
	return s.ground.filter(func(k): return k == "spring").size()


## A new building stands on pad i. Foundation makes each of them start a level higher.
static func built(s: Dictionary, i: float) -> void:
	var on: Dictionary = Board.stands(s, i)
	mark(s, i)
	match kind(s, i):
		"found": Board.stronger(s, on, 1.0)
		"kiln": if on.get("sowAt") == null: _grow(s, on, KILN)


## Rootbed: a round of growth for what stands there.
static func grows(s: Dictionary) -> void:
	for i in s.slots.size():
		var on = Board.stands(s, i)
		if kind(s, i) == "root" and on != null and on.get("sowAt") == null: _grow(s, on, 1.0)


static func _grow(s: Dictionary, on: Dictionary, n: float) -> void:
	on.grows = true
	if on.has("equips"): Board.grow_tower(s, on, n)
	else: on.grow = on.get("grow", 0.0) + n


## Veins, with every card that comes.
static func beat(s: Dictionary) -> void:
	if not s.affEl: return
	for i in s.slots.size(): if kind(s, i) == "vein" and Board.stands(s, i) != null: Mana.gain_affinity(s, VEIN)


## What stands on High Ground knows it, so that its range can be told without its pad.
static func mark(s: Dictionary, i: float) -> void:
	var on = Board.stands(s, i)
	if on == null: return
	if kind(s, i) == "high": on.high = true
	else: on.erase("high")


static func far(on: Dictionary) -> float:
	return HIGH if on.get("high") else 1.0
