class_name Trophies
## The power of a beaten boss, turned to your side for the rest of the siege. A trophy is a relic with a "boss" in data/spoils.json: it is
## never found any other way. A mini-boss offers its own among its spoils; a realm boss gives it on top of them.

const ASTRAY := 2.0  ## seconds an enemy walks back
const CHAINED := 3.0
const SNOWED := 2.0
const FRESH := 2.0  ## how much faster a new turret shoots
const CUTS := 10.0  ## how far glass flies
const BESIDE := 13.0  ## pads side by side
const PACK := 2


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
	if _due(s, "billhook", s.eff.hedgeEvery) and s.ownHedge == null and Lane.live(s):
		s.trophyAt.billhook = s.t + s.eff.hedgeEvery
		var hp: float = Num.N.towerHp0 * Num.N.hedgeOwn * Fx.hp_scale(s) * s.eff.towerHp
		s.ownHedge = { "y": Num.N.hedgeY, "hp": hp, "max": hp, "thorns": 1.0, "uid": J.post(s, "uid", 1.0), "until": Flow.now(s) + 1.0 }
	if _due(s, "driftheart", s.eff.snowEvery) and Lane.live(s):
		s.trophyAt.driftheart = s.t + s.eff.snowEvery
		Hurt.freeze_all(s, SNOWED)
		s.fx.append({ "e": "snowall" })
	if _due(s, "reevebell", s.eff.drawSecs) and Piles.draw_one(s) != null: s.trophyAt.reevebell = s.t + s.eff.drawSecs


## The gate swallows an enemy that would have cost lives. Too big a bite: a boss.
static func gulps(s: Dictionary, e: Dictionary) -> bool:
	if e.get("boss") or not _due(s, "maw", s.eff.gulpEvery): return false
	s.trophyAt.maw = s.t + s.eff.gulpEvery
	s.fx.append({ "e": "gulp", "id": e.id })
	return true


static func killed(s: Dictionary, e: Dictionary) -> void:
	if s.eff.killDraw and fmod(s.kills, s.eff.killDraw) == 0.0: Piles.draw_one(s)
	if s.eff.burstGlass and not _bursting: _cuts(s, e)


static var _bursting := false

## A beaten enemy is glass: it cuts those beside it. Whoever falls by that doesn't burst.
static func _cuts(s: Dictionary, e: Dictionary) -> void:
	_bursting = true
	for x in Lane.live(s): if not is_same(x, e) and Lane.dist(s, x, e) <= CUTS: Hurt.damage(s, x, e.max * s.eff.burstGlass / Hurt.all_x(s))
	_bursting = false
	var at := Lane.ep(s, e)
	s.fx.append({ "e": "glass", "x": at.x, "y": at.y })


static func beside(s: Dictionary, i: float) -> bool:
	var at := Lane.pad_at(s, i)
	return Lane.turrets(s).any(func(p): return p[1] != int(i) and RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth) <= BESIDE)


static func in_pack(s: Dictionary) -> float:
	if s.eff.heroPack == 1.0: return 1.0
	var far := Heroes.reach(s, Heroes.gear(s))
	return s.eff.heroPack if Lane.live(s).filter(func(e): return Lane.near(s, e, far)).size() >= PACK else 1.0


## A knocked-out hero is back at once.
static func revives(s: Dictionary) -> bool:
	if not _due(s, "cagekey", s.eff.heroBack): return false
	s.trophyAt.cagekey = s.t + s.eff.heroBack
	s.hero.hp = s.hero.max
	s.hero.rest = false
	s.fx.append({ "e": "hero", "what": "back" })
	return true


## A turret that falls is pulled back up.
static func saves(s: Dictionary, t: Dictionary, pad: int) -> bool:
	if t.get("sowAt") != null or not _due(s, "shiftrope", s.eff.pulledUp): return false
	s.trophyAt.shiftrope = s.t + s.eff.pulledUp
	t.hp = t.max
	s.fx.append({ "e": "pulledup", "pad": pad })
	return true


## A crow brings back a card.
static func played(s: Dictionary) -> void:
	if not s.eff.crowBack or fmod(s.plays, s.eff.crowBack) != 0.0 or not s.discard or s.hand.size() >= s.handMax: return
	Piles.take(s, s.discard, s.r.pick(s.discard.size()))
	s.fx.append({ "e": "crowback" })


## A surge comes: the sea pulls all who are on the road already a little way back.
static func surges(s: Dictionary) -> void:
	if not s.eff.surgePull: return
	for e in Lane.live(s): if not e.get("stroll"): Hurt.apply(s, e, "undertow", s.eff.surgePull, -47.0)
	s.fx.append({ "e": "pullback" })
