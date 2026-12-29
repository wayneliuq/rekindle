class_name Trophies
## The power of a beaten boss, turned to your side for the rest of the siege. A trophy is a relic with a "boss" in data/spoils.json: it is
## never found any other way. A mini-boss offers its own among its spoils; a realm boss gives it on top of them.

const ASTRAY := 2.0  ## seconds an enemy walks back
const CHAINED := 3.0


## The trophy of a boss, "" when it has none or you have it already.
static func of(s: Dictionary, boss: String) -> String:
	var h = J.find(Spoils.HEIRLOOMS, func(x): return x.get("boss") == boss)
	return h.id if h != null and not s.sp.heirs.has(h.id) else ""


## Is this one due? Then its clock starts again.
static func _due(s: Dictionary, id: String, every: float) -> bool:
	if not every: return false
	if not s.trophyAt.has(id): s.trophyAt[id] = s.t + every
	return s.t >= s.trophyAt[id]


static func tick(s: Dictionary) -> void:
	if _due(s, "fogfin", s.eff.astrayEvery):
		var e = J.find(Lane.front(s, INF), func(x): return not x.get("boss") and not x.get("stroll"))
		if e != null:
			s.trophyAt.fogfin = s.t + s.eff.astrayEvery
			e.astray = s.t + ASTRAY
			s.fx.append({ "e": "astray", "id": e.id })
	if _due(s, "fluke", s.eff.chainEvery):
		var most = J.reduce(Lane.live(s), null, func(a, x): return x if a == null or x.hp > a.hp else a)
		if most != null:
			s.trophyAt.fluke = s.t + s.eff.chainEvery
			Hurt.apply(s, most, "stun", CHAINED * 2.0, -46.0)
			s.fx.append({ "e": "chained", "id": most.id })


## The gate swallows an enemy that would have cost lives. Too big a bite: a boss.
static func gulps(s: Dictionary, e: Dictionary) -> bool:
	if e.get("boss") or not _due(s, "maw", s.eff.gulpEvery): return false
	s.trophyAt.maw = s.t + s.eff.gulpEvery
	s.fx.append({ "e": "gulp", "id": e.id })
	return true


static func killed(s: Dictionary) -> void:
	if s.eff.killDraw and fmod(s.kills, s.eff.killDraw) == 0.0: Piles.draw_one(s)


## A surge comes: the sea pulls all who are on the road already a little way back.
static func surges(s: Dictionary) -> void:
	if not s.eff.surgePull: return
	for e in Lane.live(s): if not e.get("stroll"): Hurt.apply(s, e, "undertow", s.eff.surgePull, -47.0)
	s.fx.append({ "e": "pullback" })
