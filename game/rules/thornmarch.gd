class_name Thornmarch
## The five bosses of Thornmarch: the harvest.

## Their powers (Bosses).
const DOES := {
	"The Yoke": { "charge": { "wind": 2.0, "word": "Horns",
		"say": "This ox charges a turret and tosses that turret onto another pad, or into your hand if no pad is free. Your hero or a Trap on the way "
			+ "stops the charge." } },
	"The Tattered Man": { "crow": { "wind": 1.5, "word": "Crow",
		"say": "A crow lands on a card in your hand. You can't play that card until you play a card beside that one." } },
	"Coulter the Ploughman": { "plough": { "wind": 2.0, "word": "Plough",
		"say": "Coulter dives under the road and destroys the next Trap on the way. That Trap deals double damage to Coulter." } },
	"The Gleaners": { "sack": { "wind": 2.0, "word": "Sack", "say": "This gleaner takes 1 ◆ you haven't spent. Beat the gleaner to get back twice "
		+ "the ◆ in the sack." } },
	"The Hayward": {
		"hedge": { "wind": 2.0, "word": "Hedge", "say": "The Hayward raises a hedge across the road, up to 3 at once. Hedges stop your turrets' shots." },
		"step": { "wind": 2.0, "word": "Hedge step", "act": "In the hedge",
			"say": "The Hayward jumps to the hedge furthest down the road and heals 3% of his health for each hedge." },
		"shell": { "wind": 2.5, "word": "Thorns", "act": "The last hedge",
			"say": "The Hayward wears all hedges for 8s. Each turret that hits him loses 2% of its health for each hedge, at most every 0.5s." } } }

const CHARGE := 34.0
const CHARGE_V := 36.0
const TOSSED := 0.3  ## health a turret loses when it is tossed
const DAZED := 3.0
const FURY := 2.0  ## the pace of the ox that is left
const DIVE_S := 4.0
const TEARS := 7.0
const TWICE := 2.0
const DROPS := 2.0
const HEDGES := 3
const AHEAD := 12.0  ## where the hedge grows, before him
const MENDS := 0.03
const SHELL_S := 8.0
const PRICK := 0.02
const PRICK_S := 0.5


static func begins(s: Dictionary, e: Dictionary, what: String) -> String:
	match what:
		"charge": return what if Bosses.ahead(s, e, CHARGE) else ""
		"crow":
			var free: Array = s.hand.filter(func(c): return not c.get("crow"))
			if free.size() < 2: return ""
			e.eyes = free[s.r.pick(free.size())].uid
		"plough": return what if e.y > 14.0 else ""
		"sack": return what if s.mana >= 1.0 else ""
		"step": if not s.hedges.any(func(h): return h.y < e.y - 4.0): return "hedge"
		"shell": if not s.hedges: return "hedge"
	return what


static func acts(s: Dictionary, e: Dictionary, what: String) -> void:
	match what:
		"charge":
			var pad := Bosses.marked(s, e)
			if pad < 0: return
			var to: float = maxf(2.0, Lane.stop_of(s, pad))
			e.dash = { "to": minf(e.y, to), "speed": CHARGE_V }
			s.fx.append({ "e": "charge", "id": e.id })
		"crow":
			var c = J.find(s.hand, func(c): return c.uid == e.eyes)
			if c == null: return
			c.crow = true
			s.fx.append({ "e": "crow", "id": e.id, "uid": c.uid, "name": c.name })
		"plough":
			e.digUntil = s.t + DIVE_S
			e.ploughs = true
			s.fx.append({ "e": "plough", "id": e.id })
		"sack":
			if s.mana < 1.0: return
			s.mana -= 1.0
			e.sack = e.get("sack", 0.0) + 1.0
			s.fx.append({ "e": "sack", "id": e.id })
		"hedge": _raises(s, e)
		"step": _steps(s, e)
		"shell":
			e.shell = float(s.hedges.size())
			e.shellTo = s.t + SHELL_S
			s.fx.append({ "e": "shell", "id": e.id, "ys": s.hedges.map(func(h): return h.y) })
			s.hedges = []


static func breaks(s: Dictionary, e: Dictionary, what: String) -> void:
	if what == "charge": Bosses.trips(s, e)


static func touched(_s: Dictionary, _e: Dictionary, _pad: float) -> void: pass
static func dashing(_s: Dictionary, _e: Dictionary) -> void: pass
static func passes(_s: Dictionary) -> void: pass


static func lives(s: Dictionary, e: Dictionary) -> void:
	if e.has("shellTo") and e.shellTo <= s.t: e.erase("shellTo")
	if e.get("ploughs"): _ploughs(s, e)


# ---------------- The Yoke ----------------
## The horns throw the turret onto the free pad that is furthest away, or into your hand when there is none.
static func arrives(s: Dictionary, e: Dictionary, _dash: Dictionary) -> void:
	var pad := Bosses.marked(s, e)
	if pad < 0: return
	var t := Board.taken(s, pad)
	var free: Array = range(s.slots.size()).filter(func(i): return i != pad and Board.stands(s, i) == null and Lane.fits(s, t.card.name, i))
	var from := Lane.pad_at(s, pad)
	free = J.sort(free, func(a, b): return RealmMap.gap(from, Lane.pad_at(s, b), Num.N.laneWidth) - RealmMap.gap(from, Lane.pad_at(s, a), Num.N.laneWidth))
	var to: int = free[0] if free else -1
	if to < 0: Piles.back_home(s, [t.card] + t.copies + t.equips)
	else:
		Board.put_back(s, to, t, maxf(1.0, t.hp - t.max * TOSSED))
		t.restUntil = s.t + DAZED
	s.fx.append({ "e": "toss", "id": e.id, "pad": pad, "to": to, "name": t.card.name, "of": t })


## One ox is dead: the other runs twice as fast.
static func _rages(s: Dictionary, e: Dictionary) -> void:
	for x in Lane.alive(s):
		if is_same(x, e) or x.get("boss") != e.boss or x.get("hurry"): continue
		x.hurry = FURY
		x.swift = true
		s.fx.append({ "e": "rage", "id": x.id })


# ---------------- The Tattered Man ----------------
## A card is played: the crows on the cards beside it fly off.
static func scares(s: Dictionary, ix: int) -> void:
	for i in [ix - 1, ix + 1]:
		var c = J.at(s.hand, i) if i >= 0 else null
		if c == null or not c.get("crow"): continue
		c.erase("crow")
		s.fx.append({ "e": "crowoff", "uid": c.uid })


# ---------------- Coulter ----------------
static func _ploughs(s: Dictionary, e: Dictionary) -> void:
	if not Lane.under(s, e):
		e.erase("ploughs")
		return
	var at := Lane.ep(s, e)
	for p in Lane.forts(s):
		if Fx.is_monument(s, p[0].card.name) or Epic.is_epic(p[0].card.name): continue
		if RealmMap.gap(at, Lane.pad_at(s, p[1]), Num.N.laneWidth) > TEARS: continue
		var f: Dictionary = p[0]
		var h := Reach.fort_hits(s, f)
		var hurts: float = maxf(h.get("dmg", 0.0), h.get("dps", 0.0) * Num.N.trapEvery)
		e.erase("ploughs")
		e.digUntil = -1.0
		s.fx.append({ "e": "tear", "id": e.id, "pad": p[1], "name": f.card.name })
		var was := Hurt.source(s, "fort", f.card.name, f.uid)
		Hurt.damage(s, e, hurts * TWICE)
		s.cast = was
		Board.fall_pad(s, p[1])
		return


# ---------------- The Hayward ----------------
static func _raises(s: Dictionary, e: Dictionary) -> void:
	var y := maxf(5.0, e.y - AHEAD)
	while s.hedges.any(func(h): return absf(h.y - y) < 5.0): y -= 5.0
	if y < 4.0: return
	if s.hedges.size() >= HEDGES: s.hedges.pop_front()
	var hp: float = e.max * Num.N.hedgeHp
	s.hedges.append({ "y": y, "hp": hp, "max": hp })
	s.fx.append({ "e": "hedgeup", "id": e.id, "y": y })


## The hedge that takes a straight shot at an enemy: the one closest before it.
static func in_way(s: Dictionary, target: Dictionary) -> Variant:
	return J.reduce(s.hedges, null, func(a, h): return h if target.y > h.y and (a == null or h.y > a.y) else a)


static func cuts(s: Dictionary, h: Dictionary, dmg: float) -> void:
	h.hp -= dmg
	if h.hp > 0.0: return
	s.hedges.erase(h)
	s.fx.append({ "e": "hedgecut", "y": h.y })


static func _steps(s: Dictionary, e: Dictionary) -> void:
	var to = J.reduce(s.hedges, null, func(a, h): return h if a == null or h.y < a.y else a)
	if to == null or to.y >= e.y: return
	s.fx.append({ "e": "step", "id": e.id, "from": e.y, "to": to.y })
	e.y = to.y + 1.0
	e.hp = minf(e.max * (1.0 - (Bosses.act(e) - 1.0) / Bosses.bars(e)), e.hp + e.max * MENDS * s.hedges.size())


## Turrets that hit his shell of thorns.
static func pricks(s: Dictionary, e: Dictionary, uid: float) -> void:
	if e.get("shellTo", -1.0) <= s.t: return
	var p = J.find(Lane.turrets(s), func(p): return p[0].uid == uid)
	if p == null or p[0].get("stungAt", -9.0) > s.t - PRICK_S: return
	p[0].stungAt = s.t
	Hurt.hurt_turret(s, p[0], minf(p[0].hp - 1.0, p[0].max * PRICK * e.shell))
	s.fx.append({ "e": "prick", "id": e.id, "pad": p[1] })


# ---------------- the end ----------------
static func ends(s: Dictionary, e: Dictionary, beaten: bool) -> void:
	match e.boss:
		"The Yoke": if beaten: _rages(s, e)
		"The Tattered Man":
			for c in s.hand.filter(func(c): return c.get("crow")):
				c.erase("crow")
				s.fx.append({ "e": "crowoff", "uid": c.uid })
		"The Gleaners":
			if beaten and e.get("sack"):
				Mana.gain_mana(s, e.sack * DROPS)
				s.fx.append({ "e": "spill", "id": e.id, "n": e.sack * DROPS })
		"The Hayward": s.hedges = []
