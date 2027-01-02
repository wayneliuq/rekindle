class_name Pit
## The five bosses of Coldharrow: the mine. (Its miners and Halla are in coldharrow.gd.) The Day Shift takes no turns: whoever falls is pulled
## back up on the rope, unless all three are down.

## Their powers (Bosses).
const DOES := {
	"The Cage": { "lift": { "wind": 2.0, "still": true, "word": "Going down",
		"say": "The Cage stops and lets out 2 miners. A hero in range is locked in for 8s, and deals double damage to The Cage from inside." } },
	"The Drift": { "slide": { "wind": 3.0, "word": "Avalanche",
		"say": "The Drift leans to one side of the road, then all turrets on that side are stunned for 6s. "
			+ "Stun or freeze The Drift to stop the avalanche." } },
	"Auger": { "drill": { "wind": 4.0, "heavy": 0.12, "still": true, "word": "New shaft",
		"say": "Auger drills a shaft further down the road, where enemies climb out. To stop the drill, stun or freeze Auger, or take 12% of "
			+ "Auger's health in 4s." } },
	"The Pitreeve": {
		"one": { "wind": 2.0, "word": "One ring", "say": "One ring: 3 miners climb out of the road." },
		"two": { "wind": 4.0, "word": "Two rings", "act": "Ring twice for down",
			"say": "Two rings: the marked turret is removed for this siege, unless you play a card on that turret within 4s." },
		"shift": { "wind": 2.5, "word": "Shift's over", "act": "The shift is over", "say": "The whistle blows, and all your turrets are stunned for 3s." } } }

const RIDES := 20.0  ## stops of The Cage until nobody is left to let off
const LOCKS := 16.0  ## how close the hero must be to be locked in
const LOCKED_S := 8.0
const INSIDE := 2.0  ## how much harder the hero hits from inside
const SNOW_S := 6.0
const SMALLER := 0.05  ## of its health, that each avalanche costs The Drift
const FALLS := 0.12  ## and when it falls on itself
const DRILLS := 30.0
const SHAFTS := 2
const JAM := 5.0
const PASSENGER := 0.4  ## health of a miner that joins, beside one on the road
const STOPS_S := 3.0


static func begins(s: Dictionary, e: Dictionary, what: String) -> String:
	match what:
		"slide":
			e.side = -e.get("side", 1.0)
			if not Lane.turrets(s).any(func(p): return on_side(s, p[1], e.side)): e.side = -e.side
			if not Lane.turrets(s): return ""
		"drill": return what if e.y > 36.0 and s.shafts.size() < SHAFTS else ""
		"two": return what if Bosses.strongest(s, e) else "one"
	return what


static func acts(s: Dictionary, e: Dictionary, what: String) -> void:
	match what:
		"lift": _opens(s, e)
		"slide":
			for p in Lane.turrets(s): if on_side(s, p[1], e.side): p[0].snowed = s.t + SNOW_S
			s.fx.append({ "e": "slide", "id": e.id, "side": e.side })
			_shrinks(e, SMALLER)
		"drill":
			s.shafts.append({ "y": maxf(22.0, e.y - DRILLS), "path": e.get("path"), "at": s.t })
			s.fx.append({ "e": "shaft", "id": e.id, "y": s.shafts[-1].y })
		"one":
			joins(s, e, 3, func(_k): return clampf(e.y - 6.0 - s.r.next() * 26.0, 14.0, 90.0))
			s.fx.append({ "e": "ring", "id": e.id })
		"two":
			var pad := Bosses.marked(s, e)
			if pad < 0: return
			s.fx.append({ "e": "shaftdown", "id": e.id, "pad": pad, "name": s.slots[pad].card.name, "of": s.slots[pad] })
			for c in Board.lift(s, pad): if not Epic.comes_back(c.name): Piles.burn(s, c)
			Ledger.note(s.led, "tfall")
		"shift":
			for p in Lane.turrets(s): p[0].restUntil = s.t + STOPS_S
			s.fx.append({ "e": "whistle", "id": e.id })


static func breaks(s: Dictionary, e: Dictionary, what: String) -> void:
	match what:
		"slide":
			_shrinks(e, FALLS)
			s.fx.append({ "e": "collapse", "id": e.id })
		"drill":
			Hurt.apply(s, e, "stun", JAM * 2.0, -44.0)
			e.jammed = s.t + JAM


## A card on the marked turret: the second ring calls for nobody.
static func touched(s: Dictionary, e: Dictionary, pad: float) -> void:
	if e.get("wind") == "two" and e.get("mark", -1.0) == pad: Bosses.breaks(s, e)


static func dashing(_s: Dictionary, _e: Dictionary) -> void: pass
static func arrives(_s: Dictionary, _e: Dictionary, _dash: Dictionary) -> void: pass


## Every second enemy that comes climbs out of a shaft instead.
static func passes(s: Dictionary) -> void:
	if not s.shafts: return
	for m in s.enemies:
		if m.dead or m.get("boss") or m.get("elite") or m.get("shard") or m.has("dug") or m.y < Lane.top(s, m) - 6.0: continue
		m.dug = true
		if fmod(m.id, 2.0) == 0.0: continue
		var hole: Dictionary = s.shafts[int(m.id / 2.0) % s.shafts.size()]
		m.y = hole.y
		m.path = hole.path
		m.climbs = s.t


static func lives(s: Dictionary, e: Dictionary) -> void:
	if e.boss == "The Cage" and locked(s): inside(s, e)


# ---------------- The Cage ----------------
static func _opens(s: Dictionary, e: Dictionary) -> void:
	if e.get("stops", 0.0) < RIDES: joins(s, e, 2, func(_k): return maxf(4.0, e.y - 3.0))
	e.stops = e.get("stops", 0.0) + 1.0
	s.fx.append({ "e": "lift", "id": e.id })
	if not Heroes.here(s) or not Lane.near(s, e, LOCKS): return
	s.hero.lockedTo = s.t + LOCKED_S
	s.hero.lockedBy = e.id
	s.fx.append({ "e": "locked", "id": e.id })


static func locked(s: Dictionary) -> bool:
	return s.hero.get("lockedTo", -1.0) > s.t


## The hero is in there, goes where it goes and hits it from within.
static func inside(s: Dictionary, e: Dictionary) -> void:
	if s.hero.get("lockedBy") != e.id: return
	s.hero.at = clampf(e.y, 0.0, Heroes.LIMIT)
	s.hero.path = J.nn(e.get("path"), 0.0)
	var was := Hurt.source(s, "hero")
	Hurt.damage(s, e, Heroes.attack(s) / Hurt.all_x(s) / Heroes.every(s.heroId) * INSIDE * Num.N.tick)
	s.cast = was


## Enemies who join on the road, with a part of the health of one.
static func joins(s: Dictionary, e: Dictionary, n: int, where: Callable) -> void:
	for k in n:
		var m := Lane.mob(s, e.wave, s.t)
		m.max *= PASSENGER
		m.hp = m.max
		m.y = where.call(k)
		m.path = e.get("path")
		m.shard = true  # worth as little as a Shardling
		m.climbs = s.t
		s.queue.append(m)


# ---------------- The Drift ----------------
static func on_side(s: Dictionary, pad: int, side: float) -> bool:
	return (Lane.pad_at(s, pad).x - 0.5) * side >= 0.0


static func _shrinks(e: Dictionary, by: float) -> void:
	e.hp = maxf(1.0, e.hp - e.max * by)
	e.small = minf(0.4, e.get("small", 0.0) + 0.07)


# ---------------- the end ----------------
static func ends(s: Dictionary, e: Dictionary, _beaten: bool) -> void:
	match e.boss:
		"The Cage": if s.hero.get("lockedBy") == e.id: s.hero.erase("lockedTo")
		"Auger": s.shafts = []
