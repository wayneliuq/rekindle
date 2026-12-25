class_name Missions
## Three missions a day and three a week. A mission stays until it is finished: only finished ones make room for new ones, daily ones
## the next day and weekly ones the next Monday. What counts is what the Ledger counted since the mission came.

const DAILY := ["fight", "build", "cast"]  ## one of each kind, so the three never look alike
const WEEKLY := ["days", "long", "play"]
const PAY := { "daily": { "sparks": 100.0, "shards": 0.0 }, "weekly": { "sparks": 500.0, "shards": 10.0 } }
const DAY_MS := 86400000.0

static var ALL: Array
static var MISSION: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	ALL = J.data("missions.json")
	MISSION = J.from_entries(ALL.map(func(x): return [x.id, x]))


## A slot holds { id, have, seen, done, paid }: how far it is, the counter when it was last looked at, the day (or week) it was
## finished on (-1 = not yet) and whether it was claimed. `count` is how many daily missions were ever finished.
static func fresh() -> Dictionary:
	return { "daily": [null, null, null], "weekly": [null, null, null], "swap": -1.0, "count": 0.0 }


## Missions as a save holds them; what this version can't read becomes an empty slot.
static func restore(saved: Variant) -> Dictionary:
	var out := fresh()
	if not saved is Dictionary: return out
	for part in ["swap", "count"]: if saved.get(part) is float: out[part] = saved[part]
	for list in PAY:
		if not saved.get(list) is Array: continue
		for i in 3:
			var m = J.at(saved[list], i)
			if m is Dictionary and MISSION.has(m.get("id")) and MISSION[m.id].kind == _kinds(list)[i]:
				out[list][i] = J.mix([_new(m.id, 0.0), m])
	return out


static func is_open(d: Dictionary) -> bool:
	return Unlocks.is_open(d, "missions")


static func _kinds(list: String) -> Array:
	return DAILY if list == "daily" else WEEKLY


static func _new(id: String, seen: float) -> Dictionary:
	return { "id": id, "have": 0.0, "seen": seen, "done": -1.0, "paid": false }


# ---------------- days and weeks ----------------
## The day where the player is, as a number.
static func day(now: float) -> float:
	return floorf((now + Time.get_time_zone_from_system().bias * 60000.0) / DAY_MS)


## The week, as a number. Weeks start on Monday.
static func week(now: float) -> float:
	return floorf((day(now) + 3.0) / 7.0)


static func _date(list: String, now: float) -> float:
	return day(now) if list == "daily" else week(now)


static func to_midnight(now: float) -> float:
	return (day(now) + 1.0) * DAY_MS - Time.get_time_zone_from_system().bias * 60000.0 - now


# ---------------- which missions come ----------------
## The deck the player fights with.
static func _deck(d: Dictionary) -> Array:
	return Cards.STARTER_DECK if Meta.deck_problems(d.meta, d.meta.deck) else d.meta.deck


## Can this player do the mission: with the deck in use, or (needs.owned) with a deck they could build?
static func fits(d: Dictionary, x: Dictionary) -> bool:
	var need = x.get("needs")
	if need == null: return true
	if need.has("open"): return Unlocks.is_open(d, need.open)
	if need.has("owned"): return J.keys(d.meta.owned).reduce(func(sum, n): return sum + (d.meta.owned[n] if Cards.CARD.has(n) and Cards.element_of(n) == need.owned else 0.0), 0.0) >= need.n
	return _deck(d).filter(func(n): return need.type.has(Cards.CARD[n].type) if need.has("type") else Cards.element_of(n) == need.element).size() >= need.n


static func _choices(d: Dictionary, list: String, i: int) -> Array:
	var now_ = d.missions[list][i]
	return ALL.filter(func(x): return x.kind == _kinds(list)[i] and fits(d, x) and (now_ == null or x.id != now_.id))


## Puts new missions where there is none, or where one was claimed and finished on an earlier day (or week).
static func refresh(d: Dictionary, s = null, now = null) -> void:
	if not is_open(d): return
	if now == null: now = J.now()
	for list in PAY:
		var date := _date(list, now)
		for i in 3:
			var m = d.missions[list][i]
			if m == null or (m.paid and m.done < date): _deal(d, list, i, date * 8.0 + i, s)


static func _deal(d: Dictionary, list: String, i: int, seed_: float, s) -> void:
	var among := _choices(d, list, i)
	if not among: among = ALL.filter(func(x): return x.kind == _kinds(list)[i] and fits(d, x))
	var x: Dictionary = among[int(Rng.new(seed_).pick(among.size()))]
	d.missions[list][i] = _new(x.id, _count(d, x, s))


## One swap a day, for any mission that is not finished and has another to take its place.
static func can_swap(d: Dictionary, list: String, i: int, now = null) -> bool:
	if now == null: now = J.now()
	var m = d.missions[list][i]
	return m != null and m.done < 0.0 and d.missions.swap != day(now) and not _choices(d, list, i).is_empty()


static func swap(d: Dictionary, list: String, i: int, s = null, now = null) -> bool:
	if now == null: now = J.now()
	if not can_swap(d, list, i, now): return false
	_deal(d, list, i, day(now) * 8.0 + i + 5000.0, s)
	d.missions.swap = day(now)
	return true


# ---------------- how far they are ----------------
static func _count(d: Dictionary, x: Dictionary, s) -> float:
	if x.get("key") == "daily": return d.missions.count
	return Ledger.read(d.led.life, x.key, Deeds.running_led(s)) if x.has("key") else 0.0


## What one siege gives a mission that has to be done in one siege.
static func _in_siege(x: Dictionary, s) -> float:
	if s == null: return 0.0
	var l: Dictionary = s.led
	var waves: float = J.nn(l.get("w"), 0.0)
	match x.siege:
		"noTurret": return 0.0 if l.get("tb") else waves
		"noSpell": return 0.0 if l.get("p:s") else waves
	if x.siege.begins_with("only:"): return waves if l.get("p") and l.get("p:" + x.siege.substr(5)) == l.p else 0.0
	return J.nn(l.get(x.siege), 0.0)


static func have(d: Dictionary, m: Dictionary, s = null) -> float:
	var x: Dictionary = MISSION[m.id]
	if m.done >= 0.0: return x.n
	return minf(x.n, maxf(m.have, _in_siege(x, s)) if x.has("siege") else m.have + maxf(0.0, _count(d, x, s) - m.seen))


static func text(m: Dictionary) -> String:
	var x: Dictionary = MISSION[m.id]
	return x.text.replace("{n}", J.loc(x.n))


## Counts what happened since the last look. Returns the missions that are finished now and were not before.
static func check(d: Dictionary, s = null, now = null) -> Array:
	var out := []
	if not is_open(d): return out
	if now == null: now = J.now()
	for list in PAY:  # the daily ones first: a weekly one counts them
		for m in d.missions[list]:
			if m == null or m.done >= 0.0: continue
			var x: Dictionary = MISSION[m.id]
			m.have = have(d, m, s)
			m.seen = _count(d, x, s)
			if m.have < x.n: continue
			m.done = _date(list, now)
			if list == "daily": d.missions.count += 1.0
			out.append(m)
	return out


# ---------------- pay ----------------
## The finished missions that wait for Claim, as [list, place].
static func waiting(d: Dictionary) -> Array:
	var out := []
	for list in PAY:
		for i in 3:
			var m = d.missions[list][i]
			if m != null and m.done >= 0.0 and not m.paid: out.append([list, i])
	return out


## Pays one finished mission. Returns what it paid, or null.
static func claim(d: Dictionary, list: String, i: int) -> Variant:
	if not waiting(d).has([list, i]): return null
	d.missions[list][i].paid = true
	Dynasty.add_income(d, 0.0, PAY[list].sparks)
	d.meta.shards += PAY[list].shards
	return PAY[list]
