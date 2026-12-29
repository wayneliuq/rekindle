class_name Vaelbrine
## The five bosses of Vaelbrine. The sea takes things: sight, turrets, cards.

## Their powers by boss: "wind" seconds of wind-up, "heavy" the share of its health that breaks the wind-up when it is lost in that time,
## and the words of the clock in the row of what is coming.
const DOES := {
	"Skerrow": { "fog": { "wind": 2.0, "word": "Fog", "say": "Breathes a bank of fog. Turrets see enemies in the fog only from right beside them." } },
	"Barnacus": { "swallow": { "wind": 2.5, "word": "Swallow",
		"say": "Swallows the nearest turret. That turret shoots from inside and comes out when Barnacus is beaten." } },
	"Hullgrim": { "hook": { "wind": 2.0, "word": "Anchor",
		"say": "Chains a turret, hauls himself there and smashes that turret. Any card you play on that turret snaps the chain." } },
	"Skerrow's Brood": { "steal": { "wind": 2.0, "word": "Theft", "say": "Snatches a card from your hand. Beat the thief to get the card back." } },
	"Drownmother": {
		"tide": { "wind": 2.5, "word": "Tide", "say": "The sea floods the turrets near the shore. They stop shooting for 6s." },
		"call": { "wind": 2.5, "word": "The call", "act": "The drowned answer", "say": "The last 6 enemies you beat stand up again where they fell." },
		"drown": { "wind": 3.0, "heavy": 0.15, "act": "She drags you down", "word": "Undertow",
			"say": "Drags your strongest turret under. Stun, freeze or hit her hard to stop her." } } }

const FOG_S := 8.0
const FOG_R := 15.0
const BESIDE := 13.0  ## a turret sees an enemy in the fog from this close
const GULP := 28.0  ## how far Barnacus reaches for a turret
const CHAIN := 28.0  ## how much of the road Hullgrim's anchor flies
const HAUL := 5.0  ## seconds until he is there
const FALL_S := 5.0  ## how long he lies there, without his armour, when the chain snaps
const FLOOD_S := 6.0
const SHORE := [0.7, 0.55, 0.4, 0.28]  ## how far each tide of Drownmother comes, across the map: the sea is at 1
const CALLS := 6  ## how many she calls back
const RISEN := 0.4  ## and the share of their health


## The power of its next turn. They go round, the newest first when an act begins.
static func next(e: Dictionary) -> String:
	var all: Array = DOES[e.boss].keys()
	var n := Bosses.act(e)
	if e.get("fresh"): return all[n - 1]
	return all[int(e.get("turn", 0.0)) % n]


## What it starts to do now, "" when there is nothing to do it to.
static func begins(s: Dictionary, e: Dictionary) -> String:
	var what := next(e)
	var all: Array = DOES[e.boss].keys()
	e.fresh = false
	e.turn = float((all.find(what) + 1) % Bosses.act(e))
	e.mark = -1.0
	match what:
		"swallow": return what if e.get("belly", []).size() < ceili((Lane.turrets(s).size() + e.get("belly", []).size()) / 3.0) and _nearest(s, e) else ""
		"hook": return what if e.get("hook") == null and _ahead(s, e) else ""
		"steal": return what if not e.has("loot") and s.hand.size() >= 2 else ""
		"call": return what if s.graves.size() >= 3 else _rises(e)
		"drown": return what if _strongest(s, e) else _rises(e)
		"tide": return _rises(e)
	return what


static func acts(s: Dictionary, e: Dictionary, what: String) -> void:
	match what:
		"fog":
			var at := Lane.ep(s, e.merged({ "y": maxf(0.0, e.y - 5.0) }, true))
			s.fogs.append({ "x": at.x, "y": at.y, "from": s.t, "until": s.t + FOG_S })
			s.fx.append({ "e": "fog", "x": at.x, "y": at.y })
		"swallow": _swallow(s, e)
		"hook": _hooks(s, e)
		"steal": _steals(s, e)
		"tide":
			s.flood = { "line": e.shore, "from": s.t, "until": s.t + FLOOD_S }
			s.fx.append({ "e": "flood", "line": e.shore })
		"call": _calls(s, e)
		"drown":
			var pad := Bosses.marked(s, e)
			if pad < 0: return
			s.fx.append({ "e": "drown", "pad": pad, "name": s.slots[pad].card.name, "of": s.slots[pad] })
			Board.fall_pad(s, pad)


## Fog lifts and the sea goes back.
static func passes(s: Dictionary) -> void:
	if s.fogs: s.fogs = s.fogs.filter(func(x): return x.until > s.t)
	if s.flood != null and s.flood.until <= s.t: s.flood = null


## What goes on between its turns.
static func lives(s: Dictionary, e: Dictionary) -> void:
	if e.has("bareTo") and s.t >= e.bareTo:
		e.erase("bareTo")
		e.armoured = true
	if e.get("hook") != null:
		var t = s.slots[e.hook.pad]
		if t == null or t.uid != e.hook.uid: e.erase("hook")  # it was taken down or has fallen
		else: t.boundTo = s.t + 0.2
	if e.get("belly") and s.t >= e.get("bellyT", 0.0):
		e.bellyT = s.t + 1.0
		for x in e.belly.duplicate():
			var was := Hurt.source(s, "turret", x.t.card.name, x.t.uid)
			Hurt.damage(s, e, x.dps)
			s.cast = was
			if e.dead: return


# ---------------- Skerrow ----------------
## Can't a turret at `me` see this enemy for fog?
static func hides(s: Dictionary, e: Dictionary, me: Dictionary) -> bool:
	if not s.fogs: return false
	var at := Lane.ep(s, e)
	return RealmMap.gap(at, me, Num.N.laneWidth) > BESIDE and s.fogs.any(func(x): return RealmMap.gap(at, x, Num.N.laneWidth) <= FOG_R)


# ---------------- Barnacus ----------------
static func _nearest(s: Dictionary, e: Dictionary) -> bool:
	var far := func(p): return RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, p[1]), Num.N.laneWidth)
	var near: Array = J.sort(Bosses.prey(s).filter(func(p): return far.call(p) <= GULP), func(a, b): return far.call(a) - far.call(b))
	if near: Bosses.aim(e, near[0])
	return not near.is_empty()


static func _swallow(s: Dictionary, e: Dictionary) -> void:
	var pad := Bosses.marked(s, e)
	if pad < 0: return
	var dps := Turrets.tower_dps(s, pad) / Hurt.all_x(s)
	var t := Board.taken(s, pad)
	J.dflt(e, "belly", []).append({ "t": t, "pad": float(pad), "dps": dps })
	s.fx.append({ "e": "swallow", "id": e.id, "pad": pad, "name": t.card.name })


## It bursts, and what it swallowed stands on its pad again, whole. Where something new was built, it takes a free one.
static func _bursts(s: Dictionary, e: Dictionary) -> void:
	for x in e.belly:
		var pad: float = x.pad if Board.stands(s, x.pad) == null else Lane.free_pad(s)
		if pad < 0.0: Piles.to_pile([x.t.card] + x.t.copies + x.t.equips, s.discard)
		else:
			Board.put_back(s, pad, x.t)
			s.fx.append({ "e": "burstout", "id": e.id, "pad": pad, "name": x.t.card.name })
	e.belly = []


# ---------------- Hullgrim ----------------
## The turret he comes to next, on the road or beside it.
static func _ahead(s: Dictionary, e: Dictionary) -> bool:
	var left := func(p): return e.y - Lane.stop_of(s, p[1])
	var on: Array = J.sort(Bosses.prey(s).filter(func(p): return left.call(p) > 4.0 and left.call(p) <= CHAIN), func(a, b): return left.call(a) - left.call(b))
	if on: Bosses.aim(e, on[0])
	return not on.is_empty()


static func _hooks(s: Dictionary, e: Dictionary) -> void:
	var pad := Bosses.marked(s, e)
	if pad < 0: return
	var to: float = Lane.stop_of(s, pad)
	e.hook = { "pad": float(pad), "uid": s.slots[pad].uid, "to": to, "speed": maxf(1.0, e.y - to) / HAUL }
	s.fx.append({ "e": "hook", "id": e.id, "pad": pad })


## He pulls himself along the chain instead of walking, and smashes what it holds when he is there.
static func hauls(s: Dictionary, e: Dictionary, dt: float) -> void:
	e.tgt = null
	e.y = maxf(e.hook.to, e.y - e.hook.speed * Hurt.drag_slow(Hurt.stacks(s, e, "drag")) * dt)
	if e.y > e.hook.to: return
	var pad: int = int(e.hook.pad)
	e.erase("hook")
	if not Bosses.prey(s).any(func(p): return p[1] == pad): return
	s.fx.append({ "e": "smash", "id": e.id, "pad": pad, "name": s.slots[pad].card.name })
	Board.fall_pad(s, pad)


static func snaps(s: Dictionary, e: Dictionary) -> void:
	var pad: float = e.hook.pad
	e.erase("hook")
	if s.slots[pad] != null: s.slots[pad].erase("boundTo")
	Hurt.apply(s, e, "stun", FALL_S * 2.0, -45.0)
	e.armoured = false
	e.bareTo = s.t + FALL_S
	Ledger.note(s.led, "f:snap")
	s.fx.append({ "e": "unchain", "id": e.id, "pad": pad })


# ---------------- Skerrow's Brood ----------------
static func _steals(s: Dictionary, e: Dictionary) -> void:
	if s.hand.size() < 2: return
	e.loot = s.hand.pop_at(int(s.r.pick(s.hand.size())))
	s.fx.append({ "e": "steal", "id": e.id, "name": e.loot.name })


static func _drops(s: Dictionary, e: Dictionary, beaten: bool) -> void:
	var c: Dictionary = e.loot
	e.erase("loot")
	if not beaten: Piles.burn(s, c)
	elif s.hand.size() >= s.handMax: Piles.to_pile([c], s.discard)
	else:
		c.disc += 99.0
		Piles.to_hand(s, c)
	s.fx.append({ "e": "loot", "id": e.id, "name": c.name, "back": beaten })


# ---------------- Drownmother ----------------
## Each tide comes further inland. The line is known while she winds up.
static func _rises(e: Dictionary) -> String:
	e.shore = SHORE[mini(int(e.get("tides", 0.0)), SHORE.size() - 1)]
	e.tides = e.get("tides", 0.0) + 1.0
	return "tide"


static func flooded(s: Dictionary, pad: int) -> bool:
	return s.flood != null and s.flood.until > s.t and Lane.pad_at(s, pad).x > s.flood.line


## An enemy fell: she may call it back later.
static func remembers(s: Dictionary, e: Dictionary) -> void:
	if s.realm != 0.0 or e.get("boss") or e.get("shard") or e.get("elite"): return
	s.graves.append({ "x": e.x, "y": maxf(12.0, e.y), "path": J.nn(e.get("path"), 0.0), "max": e.max,
		"swift": e.swift, "armoured": e.armoured, "ranged": J.t(e.get("ranged")) })
	if s.graves.size() > CALLS: s.graves.pop_front()


static func _calls(s: Dictionary, e: Dictionary) -> void:
	for g in s.graves:
		var m := Lane.mob(s, e.wave, s.t)
		m.merge(g, true)
		m.max = g.max * RISEN
		m.hp = m.max
		m.shard = true  # worth as little as a Shardling, and nobody is called twice
		m.climbs = s.t
		s.queue.append(m)
		var at := Lane.ep(s, m)
		s.fx.append({ "e": "called", "x": at.x, "y": at.y })
	s.graves = []


static func _strongest(s: Dictionary, e: Dictionary) -> bool:
	var best := []
	var most := -1.0
	for p in Bosses.prey(s):
		var dps := Turrets.tower_dps(s, p[1])
		if dps <= most: continue
		most = dps
		best = p
	if best: Bosses.aim(e, best)
	return not best.is_empty()


# ---------------- the end ----------------
## What they took: back when they are beaten, gone when they got through.
static func ends(s: Dictionary, e: Dictionary, beaten: bool) -> void:
	if e.get("belly"):
		if beaten: _bursts(s, e)
		else:
			for x in e.belly: Piles.to_pile([x.t.card] + x.t.copies + x.t.equips, s.discard)
			s.fx.append({ "e": "digest", "id": e.id, "n": e.belly.size() })
			e.belly = []
	if e.has("loot"): _drops(s, e, beaten)
	if e.boss == "Skerrow": for x in s.fogs: x.until = minf(x.until, s.t + 0.8)
	if e.boss == "Drownmother" and s.flood != null: s.flood.until = minf(s.flood.until, s.t + 0.8)
