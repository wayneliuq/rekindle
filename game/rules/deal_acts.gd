class_name DealActs
## What the bargains of level 15 do when something happens: a life lost, a spell, a death, a fall, and by the clock. What they make of
## numbers is in deals.gd.

const HEDGE_BEAT := 1.0  ## Martyr of the Wood gives back what it took once in so many seconds
const RISEN_HIT := 0.05  ## the share of its own health one of the Restless Dead takes from an enemy each second


## The lives lost in this siege count for some.
static func lives_lost(s: Dictionary, n: float) -> void:
	s.bled = Deals.bled(s) + n
	if not Deals.any(s): return
	for d in Deals.made(s):
		var fx: Dictionary = d[2]
		if fx.get("dealBledMana"): Mana.gain_mana(s, fx.dealBledMana * n)
		if fx.get("dealBledSurge"): for i in int(n): Mana.swell(s)
		if fx.get("dealBledGain"): Mana.gain_affinity(s, fx.dealBledGain * n)
		if fx.get("dealBledGrow"): Board.grow_tower(s, d[0], fx.dealBledGrow * n)
		if fx.get("dealBledAllGrow"): for p in Lane.turrets(s): Board.grow_tower(s, p[0], fx.dealBledAllGrow * n)


## A card was played.
static func played(s: Dictionary, c: Dictionary, spell: bool) -> void:
	var el := Runes.element(s, c)
	s.lastEl = el
	if Cards.AFF_ELEMENTS.has(el): J.dflt(s, "els", {})[el] = s.t
	if not spell: return
	s.castAt = s.t
	if not Deals.any(s): return
	for d in Deals.made(s):
		if d[2].has("dealDrunk") and Runes.has_el(s, c, d[2].dealDrunk.el): d[0].drunkTo = s.t + d[2].dealDrunk.secs
		if d[2].get("dealSpellGrow"): Board.grow_tower(s, d[0], d[2].dealSpellGrow)
		if d[2].get("dealHolds") and d[0].get("saved"): _lets_go(s, d)


## The Held Breath: every blast it saved, at once.
static func _lets_go(s: Dictionary, d: Array) -> void:
	var foes := Deals.in_reach(s, d[0], d[1])
	if not foes: return
	var n: float = d[0].saved * d[2].dealHolds
	d[0].saved = 0.0
	_blow(s, d, foes, func(_e): return Reach.fort_hits(s, d[0]).dmg * n)


## Hits these enemies at once, each for what `dmg` says. The map shows it before it hurts.
static func _blow(s: Dictionary, d: Array, foes: Array, dmg: Callable) -> void:
	var turret: bool = d[0].has("equips")
	var was := Hurt.source(s, "turret" if turret else "fort", d[0].card.name, d[0].uid)
	var from: int = s.fx.size()
	s.fx.append({ "e": "quake", "pad": d[1], "r": Deals.far(s, d[0], d[1]) } if turret
		else { "e": "burst", "pad": d[1], "ids": foes.map(func(e): return e.id) })
	for e in foes: Hurt.damage(s, e, dmg.call(e))
	s.cast = was
	Hurt.lands(s, from)


# ---------------- deaths ----------------
## An enemy died.
static func died(s: Dictionary, e: Dictionary) -> void:
	if not Deals.any(s): return
	var big: bool = e.get("boss") or e.get("elite")
	for d in Deals.made(s):
		var on: Dictionary = d[0]
		var fx: Dictionary = d[2]
		if fx.get("dealKillMana"):
			on.paidFor = on.get("paidFor", 0.0) + 1.0
			if on.paidFor >= fx.dealKillMana:
				on.paidFor = 0.0
				Mana.gain_mana(s, 1.0)
		if fx.get("dealAsh") and Hurt.stacks(s, e, "burn") > 0.0: on.ash = on.get("ash", 0.0) + 1.0
		if not ["dealButcher", "dealBones", "dealGiants", "dealRisen"].any(func(k): return fx.has(k)) or not Deals.has_in_reach(s, d, e): continue
		if fx.get("dealButcher") and big: on.butchered = on.get("butchered", 0.0) + 1.0
		if fx.get("dealBones"): on.grow = on.get("grow", 0.0) + fx.dealBones
		if fx.get("dealGiants") and big: on.grow = on.get("grow", 0.0) + (fx.dealGiants.boss if e.get("boss") else fx.dealGiants.elite)
		if fx.get("dealRisen") and not e.get("boss"): _rises(s, e, fx.dealRisen)


const LOOKS := ["rope", "shard", "shatter", "ranged", "swift", "armoured", "elite", "size"]  ## what an enemy is drawn by

## The Restless Dead: it stands up again and walks back up the road.
static func _rises(s: Dictionary, e: Dictionary, secs: float) -> void:
	J.dflt(s, "undead", []).append({ "id": e.id, "path": e.get("path", 0.0), "x": e.x, "y": e.y, "until": s.t + secs, "hit": e.max * RISEN_HIT,
		"like": { "id": e.id, "hp": e.max, "max": e.max }.merged(LOOKS.reduce(func(a, k): return a.merged({ k: e[k] }) if e.has(k) else a, {})) })


static func _risen(s: Dictionary, dt: float) -> void:
	if not s.get("undead"): return
	s.undead = s.undead.filter(func(r): return r.until > s.t)
	var was := Hurt.source(s, "fort", "The Old Barrow")
	for r in s.undead:
		var foe = Lane.enemy_at(s, Lane.ep(s, r))
		if foe != null and Lane.dist(s, r, foe) <= Num.N.contact: Hurt.damage(s, foe, r.hit * dt / maxf(0.01, Hurt.all_x(s)))
		else: r.y = minf(Lane.top(s, r) - 5.0, r.y + Num.N.enemySpeed * dt)
	s.cast = was


## Chain of Hells: whoever dies of an explosion explodes as well, each one stronger than the last.
static func chain(s: Dictionary, e: Dictionary, dmg: float, x: float, more: float) -> void:
	var next: Array = [e]
	while next:
		var was: Array = Lane.live(s)
		for o in next: Hurt.boom(s, o, dmg, x)
		next = was.filter(func(o): return o.dead)
		dmg *= more


## All Burn that is still to come on this enemy, at once.
static func embers(s: Dictionary, e: Dictionary, fx: Dictionary) -> float:
	var n := 0.0
	for x in e.st.get("burn", []): n += x.n * minf(Num.N.statusS, maxf(0.0, x.until - s.t))
	return fx.dealEmbers * Num.N.burnDps * n * Fire.heat(s, e)


# ---------------- turrets that are hit, and that fall ----------------
## The damage a turret takes. Glass breaks at the first hit.
static func hurt(s: Dictionary, t: Dictionary, dmg: float) -> float:
	var fx := Fx.of(s, t.card.name)
	if fx.get("dealGlass") and dmg > 0.0: return t.max * 100.0
	dmg *= fx.get("dealTakes", 1.0)
	if fx.get("dealBack"): t.back = t.get("back", 0.0) + dmg
	return dmg


## Can this turret be healed?
static func heals(s: Dictionary, t: Dictionary) -> bool:
	return not s.get("deals") or not Fx.of(s, t.card.name).get("dealScar") and Deals.with(s, "dealNoHeal") == null


## A turret is about to fall. It is back later when an Immortal Orchard keeps it: true then, and nothing else happens.
static func returns(s: Dictionary, t: Dictionary, pad: int) -> bool:
	var orchard = Deals.with(s, "dealReturns")
	if orchard == null or s.fort.hp <= 1.0: return false
	J.dflt(s, "orchard", []).append({ "t": Board.taken(s, pad), "pad": pad, "at": s.t + orchard[2].dealReturns })
	s.fx.append({ "e": "lost", "pad": pad, "name": t.card.name })
	return true


static func _comes_back(s: Dictionary) -> void:
	for o in s.get("orchard", []).duplicate():
		if o.at > s.t: continue
		var free := func(j: int) -> bool: return s.slots[j] == null and s.back[j] == null
		var pad: float = o.pad if free.call(int(o.pad)) else Lane.nearest_pad(s, o.pad, free)
		if pad < 0.0: continue  # it waits for a pad
		s.orchard.erase(o)
		Board.put_back(s, pad, o.t)
		_pays_life(s)
		s.fx.append({ "e": "pulledup", "pad": pad })


## A life as a price. Never the last one.
static func _pays_life(s: Dictionary) -> void:
	if s.fort.hp <= 1.0: return
	s.fort.hp -= 1.0
	lives_lost(s, 1.0)


## A turret falls, and still stands: its last blow.
static func last_blow(s: Dictionary, t: Dictionary, pad: int) -> void:
	if not Deals.any(s) or t.get("sowAt") != null: return
	var fx := Fx.of(s, t.card.name)
	if fx.get("dealNeedles"): Epic.patches(s, fx.dealNeedles)
	var harvest = Deals.with(s, "dealHarvest")
	if not fx.get("dealLastShots") and harvest == null: return
	var k: Dictionary = Turrets.tower_calc(s, pad)
	var dmg: float = k.shotDmg * k.mul * (fx.get("dealLastShots", 0.0) + (harvest[2].dealHarvest * Turrets.pace(k) if harvest != null else 0.0))
	_blow(s, [t, pad, fx], Deals.in_reach(s, t, pad), func(_e): return dmg)


## A turret fell, and is gone.
static func fell(s: Dictionary, t: Dictionary) -> void:
	if not Deals.any(s) or t.get("sowAt") != null: return
	for d in Deals.made(s):
		if d[2].get("dealCrown"): d[0].outlived = d[0].get("outlived", 0.0) + 1.0
		if d[2].get("dealEvergreen"): for p in Lane.turrets(s): Board.grow_tower(s, p[0], t.get("grow", 0.0))


## An Open Shaft drops this enemy: true when a Grave of Kings keeps it.
static func drops(s: Dictionary, f: Dictionary, fx: Dictionary, e: Dictionary) -> bool:
	if fx.has("dealPassage"):
		f.fell = f.get("fell", 0.0) + 1.0
		e.hurry = e.get("hurry", 1.0) * fx.dealPassage.faster
	if not fx.get("dealKings"): return false
	Hurt.damage(s, e, e.max * 1000.0)
	return true


# ---------------- every 20 seconds ----------------
static func round_(s: Dictionary) -> void:
	if not Deals.any(s): return
	for d in Deals.made(s):
		var on: Dictionary = d[0]
		var fx: Dictionary = d[2]
		if fx.get("dealEats"): on.ate = on.get("ate", 0.0) + _eats(s, on, _cheapest(s))
		if fx.get("dealGate"): _gate(s, fx.dealGate)
		if fx.get("dealGreed"): _greed(s, on, fx.dealGreed)
		if fx.get("dealMelts"): on.melted = on.get("melted", 0.0) + _eats(s, on, _equip(s))
		if fx.get("dealThrows"): _throws(s, on)
		if fx.get("dealAudit"): _audit(s, on, fx.dealAudit)
		if fx.get("dealReaps"): _reaps(s, d)
		if fx.get("dealQuake"): _quake(s, d)


static func _cheapest(s: Dictionary) -> int:
	var best := -1
	for i in s.hand.size():
		if s.hand[i].get("crow"): continue
		if best < 0 or Piles.cost_of(s, s.hand[i]) < Piles.cost_of(s, s.hand[best]): best = i
	return best


static func _equip(s: Dictionary) -> int:
	for i in s.hand.size(): if Fx.of(s, s.hand[i].name).get("k") == "equip": return i
	return -1


static func _dearest(s: Dictionary) -> int:
	var best := -1
	for i in s.hand.size():
		if s.hand[i].get("crow") or Fx.is_x(s.hand[i]): continue
		if best < 0 or Piles.cost_of(s, s.hand[i]) > Piles.cost_of(s, s.hand[best]): best = i
	return best


## It eats this card from the hand, which goes to the Spent pile: 1. With none it goes hungry: 0.
static func _eats(s: Dictionary, on: Dictionary, i: int) -> float:
	if i < 0: return 0.0
	var c: Dictionary = s.hand.pop_at(i)
	Piles.burn(s, c)
	s.fx.append({ "e": "eaten", "uid": c.uid, "name": c.name, "by": on.uid })
	return 1.0


static func _greed(s: Dictionary, on: Dictionary, more: float) -> void:
	var i := _cheapest(s)
	if i < 0: return
	var n: float = Piles.cost_of(s, s.hand[i]) + more
	_eats(s, on, i)
	Mana.gain_mana(s, n)


static func _throws(s: Dictionary, on: Dictionary) -> void:
	var i := _dearest(s)
	if i < 0: return
	var n: float = Piles.cost_of(s, s.hand[i])
	var c: Dictionary = s.hand.pop_at(i)
	Piles.discard(s, c)
	s.fx.append({ "e": "eaten", "uid": c.uid, "name": c.name, "by": on.uid })
	Board.grow_tower(s, on, n)


static func _gate(s: Dictionary, less: float) -> void:
	var dear := _dearest(s)
	if s.hand.size() < 2 or dear < 0: return
	var best: Dictionary = s.hand[dear]
	best.disc += less
	var i := _cheapest(s)
	if i >= 0 and not is_same(s.hand[i], best): Piles.discard(s, s.hand.pop_at(i))


static func _audit(s: Dictionary, on: Dictionary, each: float) -> void:
	var up := floorf(s.aff / each)
	if up and Frost.delve(s, s.aff): Board.stronger(s, on, up)


## Harvest of Thorns: what all Thorns in range would do in their time, so many times over. They are gone.
static func _reaps(s: Dictionary, d: Array) -> void:
	var foes := Deals.in_reach(s, d[0], d[1]).filter(func(e): return Hurt.stacks(s, e, "thorns") > 0.0)
	if not foes: return
	var strong: float = d[2].dealReaps * Num.N.thornDps * Num.N.statusS * Fx.f_pow(s, d[0])
	_blow(s, d, foes, func(e): return strong * Hurt.stacks(s, e, "thorns"))
	for e in foes: e.st.thorns = []


## When the Mountain Falls: so many of its shots for everyone.
static func _quake(s: Dictionary, d: Array) -> void:
	var k: Dictionary = Turrets.tower_calc(s, d[1])
	if Lane.live(s): _blow(s, d, Lane.live(s), func(_e): return k.shotDmg * k.mul * d[2].dealQuake)


# ---------------- the clock ----------------
## A step of the clock, before anything fights.
static func tick(s: Dictionary, dt: float) -> void:
	if Deals.standing(s) != s.get("deals", 0.0): Deals.settle(s)
	if s.get("orchard"): _comes_back(s)
	_risen(s, dt)
	if not Deals.any(s): return
	for d in Deals.made(s):
		var on: Dictionary = d[0]
		var fx: Dictionary = d[2]
		if fx.has("dealBeat"): _sleeps(s, on, d[1], fx)
		if fx.has("dealCrowd"): on.crowd = float(Deals.in_reach(s, on, d[1]).size())
		if fx.has("dealClose"): _closes(s, on, d[1], fx.dealClose, dt)
		if fx.has("dealFades"): _fades(s, on, fx.dealFades)
		if fx.has("dealWalk"): Walkers.walk(s, on, d[1], fx.dealWalk, dt)
		if fx.has("dealSunder"): _sunders(s, on, d[1])
		if fx.has("dealMaze"): _maze(s, d)
		if fx.has("dealPatience"): _waits(s, on, fx.dealPatience, dt)
		if fx.has("dealBack"): _gives_back(s, d, dt)
		if fx.has("dealSun"): _warms(s, d, dt)
		if fx.get("dealNoon") and Deals.awake(s, on, fx.dealBeat): s.stoke = maxf(1.0, s.stoke)
		_by_clock(s, d, dt)


## Turrets that sleep by their beat, or by that of a Bellows, say so on the map (TurretStatus).
static func _sleeps(s: Dictionary, on: Dictionary, pad: int, fx: Dictionary) -> void:
	if Deals.awake(s, on, fx.dealBeat) or not on.has("equips"): return
	var beat: Dictionary = fx.dealBeat
	var to: float = s.t + beat.on + beat.off - fposmod(s.t - on.dealT, beat.on + beat.off)
	if fx.has("dealBreath"): for j in Reach.near(s, pad, Reach.reach_at(s, pad)): s.slots[j].restUntil = to
	elif beat.rest == 0.0: on.restUntil = to


## Is it time again? `every` seconds, counted on the building.
static func _due(on: Dictionary, every: float, dt: float) -> bool:
	on.dealC = on.get("dealC", 0.0) + dt
	if on.dealC < every: return false
	on.dealC -= every
	return true


static func _by_clock(s: Dictionary, d: Array, dt: float) -> void:
	var on: Dictionary = d[0]
	var fx: Dictionary = d[2]
	if fx.has("dealDrinks") and _due(on, fx.dealDrinks, dt): _drinks(s, on)
	if fx.has("dealHunger") and _due(on, fx.dealHunger.every, dt): _devours(s, on, d[1], fx.dealHunger.x)
	if fx.has("dealDay") and _due(on, fx.dealDay.every, dt): for e in Lane.live(s): Hurt.apply_on(s, e, fx.dealDay.on, on.uid + 0.5)
	if fx.has("dealMoot") and _due(on, fx.dealMoot.every, dt):
		for i in int(fx.dealMoot.n):
			var c = Piles.draw(s)
			if c != null: c.disc -= fx.dealMoot.dearer
	if fx.has("dealDen") and Lane.live(s) and _due(on, fx.dealDen.every, dt):
		var foes := J.sort(Deals.in_reach(s, on, d[1]), func(a, b): return b.hp - a.hp)
		# what it does in a second is halved by the price; the beast's bite is not
		if foes: _blow(s, d, [foes[0]], func(_e): return Reach.fort_hits(s, on).dps / fx.dealX * fx.dealDen.secs)
		else: on.dealC = fx.dealDen.every  # the beast waits for someone to come


## The Closing Sea and Thin Ice: everyone in range loses a part of their health, then nothing is there for a while.
static func _closes(s: Dictionary, on: Dictionary, pad: int, how: Dictionary, dt: float) -> void:
	on.sea = on.get("sea", 0.0) + dt
	if on.sea < how.every or Deals.rests(s, on): return
	var foes := Deals.in_reach(s, on, pad)
	if foes.size() < how.get("few", 1.0): return
	on.sea = 0.0
	on.restTo = s.t + how.rest
	_blow(s, [on, pad], foes, func(e): return e.max * (how.boss if e.get("boss") else how.part) / maxf(0.01, Hurt.all_x(s)))


## Red Harvest: without a kill it forgets a part of them.
static func _fades(s: Dictionary, on: Dictionary, how: Dictionary) -> void:
	if on.get("kills", 0.0) != on.get("killsWere", -1.0):
		on.killsWere = on.get("kills", 0.0)
		on.fadeT = s.t
	elif s.t - on.get("fadeT", s.t) >= how.secs:
		on.kills = floorf(on.get("kills", 0.0) * (1.0 - how.part))
		on.killsWere = on.kills
		on.fadeT = s.t


static func _drinks(s: Dictionary, on: Dictionary) -> void:
	var n := floorf(s.mana)
	if n < 1.0: return
	s.mana -= n
	on.card.x = on.card.get("x", 0.0) + n
	s.fx.append({ "e": "drinks", "by": on.uid, "n": n })


## Hunger Without End: the weakest other turret is gone, and its damage counts for the Warwolf.
static func _devours(s: Dictionary, on: Dictionary, pad: int, times: float) -> void:
	var prey := J.sort(Lane.turrets(s).filter(func(p): return p[1] != pad), func(a, b): return Turrets.tower_dps(s, a[1]) - Turrets.tower_dps(s, b[1]))
	if not prey: return
	var meal: Array = prey[0]
	on.fed = on.get("fed", 0.0) + times * Turrets.tower_dps(s, meal[1]) / maxf(0.01, Hurt.all_x(s))
	Board.clear_tower(s, meal[1])
	s.fx.append({ "e": "lost", "pad": meal[1], "name": meal[0].card.name })


## The Patient Jaw: an armed Trap that waits gets stronger.
static func _waits(s: Dictionary, on: Dictionary, how: Dictionary, dt: float) -> void:
	if not on.get("armed") or not s.begun: return
	on.waited = on.get("waited", 0.0) + dt
	if on.waited < how.secs: return
	on.waited = 0.0
	on.patience = minf(how.most, on.get("patience", 1.0) * how.x)


## Martyr of the Wood: what it took goes to everyone in range.
static func _gives_back(s: Dictionary, d: Array, dt: float) -> void:
	if not _due(d[0], HEDGE_BEAT, dt) or not d[0].get("back"): return
	var n: float = d[0].back * d[2].dealBack
	d[0].back = 0.0
	var foes := Deals.in_reach(s, d[0], d[1])
	if foes: _blow(s, d, foes, func(_e): return n)


## The Black Sun: hotter and hotter, until nobody was in range for a while.
static func _warms(s: Dictionary, d: Array, dt: float) -> void:
	var how: Dictionary = d[2].dealSun
	if Deals.in_reach(s, d[0], d[1]): d[0].sunAt = s.t
	if s.t - d[0].get("sunAt", s.t) >= how.cold: d[0].sun = 0.0
	else: d[0].sun = d[0].get("sun", 0.0) + dt / how.secs


## The Endless Maze: whoever comes out of it for the first time is back at its start.
static func _maze(s: Dictionary, d: Array) -> void:
	for e in Lane.live(s):
		if e.get("mazed"): continue
		if Deals.has_in_reach(s, d, e):
			if not e.has("maze"): e.maze = e.y
			continue
		if not e.has("maze") or e.y >= e.maze: continue
		var at := Lane.ep(s, e)
		s.fx.append({ "e": "fell", "id": e.id, "x": at.x, "y": at.y })
		e.y = e.maze
		e.wasY = e.y
		e.mazed = true
		e.hurry = e.get("hurry", 1.0) * d[2].dealMaze


## The Sundered Oak: its other half comes to the hand as a free copy, with the same level and Growth. Once both stand, they grow
## together, and one can't stand without the other.
static func _sunders(s: Dictionary, on: Dictionary, pad: int) -> void:
	if on.card.has("half"):  # the copy is built now
		var first = J.find(s.slots, func(t): return t != null and t.uid == on.card.half and not t.get("half"))
		on.card.erase("half")
		on.parted = true
		if first != null:
			on.half = first.uid
			first.half = on.uid
	if not on.get("parted"):
		on.parted = true
		var twin := Echo.of(s, Piles.own_name(on.card), on.lvl)
		twin.merge({ "form": { "name": on.card.name, "pow": on.card.get("pow", 1.0) }, "half": on.uid, "grow0": on.get("grow", 0.0) })
	if not on.get("half"): return
	var half = J.find(s.slots, func(t): return t != null and t.uid == on.half)
	if half == null:
		Board.clear_tower(s, pad)
		s.fx.append({ "e": "lost", "pad": float(pad), "name": on.card.name })
		return
	if half.lvl < on.lvl: Board.stronger(s, half, on.lvl - half.lvl)
	if half.get("grow", 0.0) < on.get("grow", 0.0): Board.grow_tower(s, half, on.grow - half.get("grow", 0.0))
