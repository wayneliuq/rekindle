class_name Vulkrave
## The five bosses of Vulkrave: glass and sun.

## Their powers (Bosses).
const DOES := {
	"Sirocco": { "dash": { "wind": 2.0, "word": "Sand dash",
		"say": "Sirocco dashes down the road. Turrets beside that part of the road are stunned for 4s. Stun, ice, your hero or a Trap on the way "
			+ "stops the dash." } },
	"Shardmaw": { "shed": { "wind": 2.0, "word": "Falls apart",
		"say": "Half the health Shardmaw lost since the last time breaks off as 3 chunks. Each chunk that reaches Shardmaw heals a third of that health." } },
	"Vitrex": { "mirror": { "wind": 1.5, "word": "Mirror",
		"say": "Vitrex raises a mirror for 4s. Shots at the mirror hurt the turret that fired instead of Vitrex. A spell breaks the mirror. After 3 "
			+ "broken mirrors, Vitrex raises no more." } },
	"Sirocco's Pack": { "pounce": { "wind": 1.5, "word": "Pounce", "say": "This hunter leaps at your hero, who loses 15% health. Without a hero, the "
		+ "closest turret loses 30% health." } },
	"Solmara": {
		"heat": { "wind": 2.5, "word": "Heat Wave",
			"say": "Your strongest turret returns to your hand. Play that card within 10s, or the card goes to your discard pile." },
		"noon": { "wind": 2.0, "word": "High noon", "act": "High noon",
			"say": "A sunbeam sweeps from left to right. Turrets in the beam are stunned for 4s, except beside a Monument or a wall." },
		"mask": { "wind": 3.0, "heavy": 0.15, "word": "Two suns", "act": "Her mask breaks",
			"say": "Your two strongest turrets return to your hand. From now on, Solmara takes double damage." } } }

const RUSH := 34.0  ## how far Sirocco dashes
const RUSH_V := 42.0  ## road a second
const JAMS := 15.0  ## how close to the road the turrets are that get the sand
const SAND_S := 4.0
const SHED := 0.5  ## share of what it lost that breaks off
const CHUNKS := 3
const CHUNK_HP := 1.1  ## health of a chunk, beside an enemy's
const BACK := 15.0  ## how far behind it they fall
const MIRROR_S := 4.0
const STING := 0.05  ## health a turret loses at each strike of its own shots
const STING_S := 0.5
const CRACKS := 3.0
const LEAP := 55.0
const BITE := 0.15  ## of the hero's health
const GNAW := 0.3  ## of a turret's
const NEAR := 2.5
const HOT_S := 10.0  ## seconds a hot card stays in the hand
const BEAM_S := 5.0
const BEAM := 0.05  ## half as wide, across the map
const LIT_S := 4.0
const SHADE := 14.0
const BARE := 2.0


static func begins(s: Dictionary, e: Dictionary, what: String) -> String:
	match what:
		"dash": return what if e.y > 12.0 else ""
		"shed": return what if e.get("fullAt", e.max) - e.hp > e.max * 0.04 else ""
		"mirror": return what if e.get("cracks", 0.0) < CRACKS else ""
		"pounce":
			e.erase("prey")
			if hunted(s, e): e.prey = "hero"
			return what if e.has("prey") or Bosses.nearest(s, e, LEAP) else ""
		"heat", "mask": return what if Bosses.strongest(s, e) else "noon" if what == "mask" else ""
	return what


static func acts(s: Dictionary, e: Dictionary, what: String) -> void:
	match what:
		"dash":
			e.dash = { "to": maxf(4.0, e.y - RUSH), "speed": RUSH_V }
			s.fx.append({ "e": "dash", "id": e.id })
		"shed": _sheds(s, e)
		"mirror":
			e.mirrorTo = s.t + MIRROR_S
			s.fx.append({ "e": "mirror", "id": e.id })
		"pounce": _pounces(s, e)
		"heat": _heats(s, e)
		"mask":
			_heats(s, e)
			if Bosses.strongest(s, e): _heats(s, e)
		"noon":
			s.beam = { "from": s.t, "until": s.t + BEAM_S }
			s.fx.append({ "e": "noon" })


static func breaks(s: Dictionary, e: Dictionary, what: String) -> void:
	if what == "dash": Bosses.trips(s, e)


static func touched(_s: Dictionary, _e: Dictionary, _pad: float) -> void: pass


static func arrives(s: Dictionary, e: Dictionary, _dash: Dictionary) -> void:
	if e.boss == "Sirocco's Pack": _bites(s, e)


static func passes(s: Dictionary) -> void:
	for c in s.hand.filter(func(c): return c.get("hotTo", INF) <= s.t):
		s.hand.erase(c)
		Piles.to_pile([c], s.discard)
		s.fx.append({ "e": "scorch", "name": c.name })
	if s.realm != 1.0: return
	for e in s.enemies: if e.has("mends") and not e.dead: _crawls(s, e)
	for p in Lane.turrets(s): if p[0].hp <= 0.0: Board.fall_pad(s, p[1])  # its own shots came back
	if s.beam == null: return
	var x := beam_x(s)
	for p in Lane.turrets(s): if absf(Lane.pad_at(s, p[1]).x - x) <= BEAM and not shaded(s, p[1]): p[0].litTo = s.t + LIT_S
	if s.beam.until <= s.t: s.beam = null


static func lives(s: Dictionary, e: Dictionary) -> void:
	if e.has("mirrorTo") and e.mirrorTo <= s.t: e.erase("mirrorTo")


# ---------------- Sirocco ----------------
static func dashing(s: Dictionary, e: Dictionary) -> void:
	if e.boss != "Sirocco": return
	var at := Lane.ep(s, e)
	for p in Lane.turrets(s):
		if p[0].get("sandTo", -1.0) > s.t + SAND_S - 0.5 or RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth) > JAMS: continue
		p[0].sandTo = s.t + SAND_S
		s.fx.append({ "e": "jam", "pad": p[1] })


# ---------------- Shardmaw ----------------
static func _sheds(s: Dictionary, e: Dictionary) -> void:
	var lost: float = e.get("fullAt", e.max) - e.hp
	e.fullAt = e.hp
	for i in CHUNKS:
		var m := Lane.mob(s, e.wave, s.t)
		m.max *= CHUNK_HP
		m.hp = m.max
		m.y = minf(Num.N.lane, e.y + BACK + 3.0 * i)
		m.path = e.get("path")
		m.shard = true
		m.mends = lost * SHED / CHUNKS
		m.to = e.id
		s.queue.append(m)
	s.fx.append({ "e": "shed", "id": e.id })


## A chunk of Shardmaw crawls back to it. Without it, a chunk is an enemy like any other.
static func _crawls(s: Dictionary, m: Dictionary) -> void:
	var e = J.find(s.enemies, func(x): return x.id == m.to and not x.dead)
	if e == null: m.erase("mends")
	elif m.spawnAt <= s.t and m.y - e.y <= NEAR:
		m.dead = true
		m.hp = 0.0
		e.hp = minf(e.max, e.hp + m.mends)
		e.fullAt = maxf(e.get("fullAt", 0.0), e.hp)
		s.fx.append({ "e": "mend", "id": e.id, "of": m.id })


# ---------------- Vitrex ----------------
## Does the raised mirror take this hit? A shot stings the turret that fired it; a spell cracks the mirror. Heroes and Traps get past it.
static func mirrors(s: Dictionary, e: Dictionary, spell: bool) -> bool:
	if e.get("mirrorTo", -1.0) <= s.t: return false
	if spell:
		if s.cast.get("rain"): return false
		e.erase("mirrorTo")
		e.cracks = e.get("cracks", 0.0) + 1.0
		if e.cracks >= CRACKS: e.armoured = false
		Ledger.note(s.led, "f:mirror")
		Ledger.top(s.led, "mx:mirror", s.led["f:mirror"])
		s.fx.append({ "e": "crack", "id": e.id, "last": e.cracks >= CRACKS })
		return true
	if s.cast.src != "turret": return false
	for p in Lane.turrets(s):
		var t: Dictionary = p[0]
		if t.uid != s.cast.uid or t.get("stungAt", -9.0) > s.t - STING_S: continue
		t.stungAt = s.t
		if Bosses.prey(s).any(func(x): return x[1] == p[1]) or t.hp > t.max * STING * 2.0: Hurt.hurt_turret(s, t, t.max * STING)
		s.fx.append({ "e": "stung", "id": e.id, "pad": p[1] })
	return true


# ---------------- Sirocco's Pack ----------------
## Is there a hero on the road this one can get to?
static func hunted(s: Dictionary, e: Dictionary) -> bool:
	if not Heroes.here(s): return false
	return Heroes.way(s) == J.nn(e.get("path"), 0.0) or maxf(e.y, Heroes.at(s)) < Heroes.fork(s.realm)


## They keep to the hero, back up the road too, and leave your gate alone. True while they do.
static func hunts(s: Dictionary, e: Dictionary, dt: float) -> bool:
	if e.boss != "Sirocco's Pack" or not hunted(s, e): return false
	var to := Heroes.at(s)
	if e.y > to + NEAR: return false
	e.tgt = null
	e.y = move_toward(e.y, to, Num.N.enemySpeed * Lane.gait(e) * Hurt.slow(s, e) * dt)
	return true


static func _pounces(s: Dictionary, e: Dictionary) -> void:
	var to: float = e.y
	if e.get("prey") == "hero" and hunted(s, e): to = Heroes.at(s) + 1.0
	else:
		e.erase("prey")
		var pad := Bosses.marked(s, e)
		if pad < 0: return
		to = clampf(Lane.stop_of(s, pad), 4.0, Num.N.lane)
	e.dash = { "to": clampf(to, e.y - LEAP, e.y + LEAP), "speed": maxf(40.0, absf(to - e.y) * 2.5), "sure": true }
	s.fx.append({ "e": "pounce", "id": e.id })


static func _bites(s: Dictionary, e: Dictionary) -> void:
	if e.get("prey") == "hero":
		if not Heroes.here(s) or absf(e.y - Heroes.at(s)) > 6.0: return
		s.hero.hp -= s.hero.max * BITE
		s.fx.append({ "e": "bite", "id": e.id })
		return
	var pad := Bosses.marked(s, e)
	if pad < 0: return
	var t: Dictionary = s.slots[pad]
	Hurt.hurt_turret(s, t, t.max * GNAW)
	s.fx.append({ "e": "bite", "id": e.id, "pad": pad })
	if t.hp <= 0.0: Board.fall_pad(s, pad)


# ---------------- Solmara ----------------
## The turret she aimed at goes back to your hand, red hot: it is lost if you don't play it soon. What it wore comes back as well.
static func _heats(s: Dictionary, e: Dictionary) -> void:
	var pad := Bosses.marked(s, e)
	if pad < 0: return
	var card: Dictionary = s.slots[pad].card
	Piles.back_home(s, Board.lift(s, pad))
	for c in s.hand: if c.uid == J.nn(card.get("of"), card.uid): c.hotTo = s.t + HOT_S  # one that vanishes, like a twin's, is not there
	s.fx.append({ "e": "heatwave", "id": e.id, "pad": pad, "name": card.name })


## Where the beam is, across the map.
static func beam_x(s: Dictionary) -> float:
	return lerpf(-0.05, 1.05, clampf((s.t - s.beam.from) / (s.beam.until - s.beam.from), 0.0, 1.0))


## Does a Monument or a wall stand close enough to give shade?
static func shaded(s: Dictionary, pad: int) -> bool:
	var at := Lane.pad_at(s, pad)
	var tall := func(name: String) -> bool: return Fx.is_monument(s, name) or Fx.is_wall(name)
	return Lane.forts(s).any(func(p): return tall.call(p[0].card.name) and RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth) <= SHADE)


## In her last act nothing covers her face.
static func bare(e: Dictionary) -> float:
	return BARE if e.get("boss") == "Solmara" and Bosses.act(e) == 3 else 1.0


static func ends(s: Dictionary, e: Dictionary, _beaten: bool) -> void:
	if e.boss != "Solmara": return
	s.beam = null
	for c in s.hand: c.erase("hotTo")
