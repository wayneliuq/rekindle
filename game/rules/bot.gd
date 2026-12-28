class_name Bot
## Autoplay: which card it plays, and where.

static var cover_memo := {}  ## what pad_cover has worked out
const BOT_PLAYS := 40.0  ## cards the bot plays in one think at most: some free cards bring each other back forever
const NOWHERE := -1e9  ## the score of a pad that a card cannot stand on


## One think of the bot: play what it can, up to BOT_PLAYS cards. Returns how many it played.
static func think(s: Dictionary) -> float:
	var n := 0.0
	while n < BOT_PLAYS and auto_play(s):
		n += 1.0
	return n


## Plays one card by itself, slowly picked: true when one was played.
static func auto_play(s: Dictionary) -> bool:
	for pad in Evo.waiting(s): Evo.evolve(s, pad, Evo.bot_choice(s, pad))
	var order: Array = range(s.hand.size())
	J.sort(order, func(a: int, b: int): return _chain_place(s, s.hand[b]) - _chain_place(s, s.hand[a]))
	var saving := _saves_up(s)
	for i in order:
		var c: Dictionary = s.hand[i]
		if saving and Piles.cost_of(s, c) > 0.0: continue
		if not Piles.can_afford(s, c) or (Fx.is_x(c) and s.mana < s.manaMax - 1.0) or _bot_waits(s, c, Fx.of(s, c.name)):
			continue
		var kind := Fx.target_kind(c.name)
		var target := _bot_target(s, c, kind)
		if target < 0.0 and kind in ["slot", "back", "turret"]:
			continue
		if CardPlay.play(s, i, target):
			return true
	return false


## Is there a fused card in hand that full mana would pay for, with a place to go? Then the mana waits for it.
static func _saves_up(s: Dictionary) -> bool:
	for c in s.hand:
		if not Fusion.is_result(c.name) or Piles.can_afford(s, c) or Piles.cost_of(s, c) > s.manaMax: continue
		var kind := Fx.target_kind(c.name)
		if kind in ["slot", "back", "turret"] and _bot_target(s, c, kind) >= 0.0: return true
	return false


## Spells go first (setups, then payoffs), so they chain.
static func _chain_place(s: Dictionary, c: Dictionary) -> float:
	var fx := Fx.of(s, c.name)
	if fx.get("k") != "spell": return 0.0
	return 1.0 if fx.get("vsSoaked") or fx.get("perStack") != null else 2.0


## The pad a card goes on when it plays itself, -1 for none.
static func _bot_target(s: Dictionary, c: Dictionary, kind: String) -> float:
	if kind == "turret":
		var turret: float = J.find_ix(s.slots, func(t): return t != null)
		return turret if turret >= 0.0 else J.find_ixi(s.back, func(f, j): return f != null and Board.equip_fits(s, c.name, j))
	if kind != "slot" and kind != "back":
		return -1.0
	if s.padPicks > 0.0 and best_pad(s, c.name) < 0.0:
		open_best_site(s, c.name)
	var target := best_pad(s, c.name)
	var row: Array = s.slots if kind == "slot" else s.back
	var same: float = J.find_ixi(row, func(_x, j): return CardPlay.levels_up(s, c.name, j))
	if same >= 0.0 and (target < 0.0 or row[same].lvl < Num.N.mergeMaxLvl):  # past this level it fills the empty pads first
		target = same
	return target if target >= 0.0 else weak_pad(s, c)


## Is this a card that should stay in hand for now?
static func _bot_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if fx.get("k") == "spell" and (not wants(s, c, fx) or _spell_waits(s, c, fx)):
		return true
	if fx.get("devour") and CardPlay.levels(s, -1) < 4.0: return true  # The Warwolf waits for turrets worth taking down
	if fx.get("mimic") and Lane.forts(s).filter(func(p): return not Fx.is_monument(s, p[0].card.name)).size() < 2: return true
	return fx.get("crown") and s.slots.filter(func(t): return t != null and not t.equips.is_empty()).size() < 2


static func _spell_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	var foes := Lane.live(s)
	var boss: bool = foes.any(func(e): return e.get("boss"))
	var up: Array = s.slots.filter(func(t): return t != null)
	# earth: growth and repair want turrets; Ripe Reckoning wants a ripe hand; Fallow Field a thin hand; Patience a full one
	if fx.get("growAll") and up.filter(func(t): return t.get("sowAt") == null).size() < 2: return true
	if fx.get("towerRepair") and not up.any(func(t): return t.hp < t.max * 0.7): return true
	if fx.get("perRip") and not boss and J.reduce(s.hand, 0.0, func(a: float, h): return a + h.get("rip", 0.0)) < 6.0: return true
	if fx.get("fallow") and s.hand.size() > 3: return true
	if fx.get("ripenHand") and s.hand.size() < 4: return true
	# damage waits for a crowd or a boss
	if foes.size() < 5 and not boss:
		if ["dmg", "rain", "perAff", "horn", "allIn", "vsBurning"].any(func(k): return fx.get(k)): return true
		if fx.has("on") and ["burn", "thorns", "seeded"].any(func(k): return fx.on.get(k)): return true
	# fire: Stoke right before something worth tripling; Wildfire needs Burning enemies; Tinker needs two turrets; Phoenix Rite when it hurts
	if fx.get("stoke") and (s.stoke or s.mana - Piles.cost_of(s, c) < 3.0 or s.hand.size() < 2): return true
	if fx.get("burningOnly") and foes.filter(func(e): return Hurt.stacks(s, e, "burn") > 0.0).size() < 3: return true
	if fx.get("tinker") and up.size() < 2: return true
	if fx.get("nearWalls") and s.fort.hp > s.fort.max * 0.7 and foes.filter(func(e): return e.y < Num.N.nearWalls).size() < 3: return true
	# payoffs wait until the front enemy carries their status (a setup card plays first), unless it is a boss
	if fx.get("vsSoaked") or fx.get("perStack") != null:
		if not foes: return true
		var first: Dictionary = Lane.front(s, 1.0)[0]
		if Hurt.stacks(s, first, "soak" if fx.get("vsSoaked") else fx.perStack.st) == 0.0 and not first.get("boss"): return true
	# Standing Orders (skill): damage spells wait for 10 Affinity
	if s.sk.get("Standing Orders") and Cards.deals_damage(fx) and s.aff < 10.0 and not boss: return true
	return fx.get("spendAff") and s.aff < 20.0 and not boss


## Is now a good time for a spell? Spells that last several waves go down before a wave walks in, answers stay in hand for their
## trigger, searches fill a thin hand, a Fuse spell waits for a pair that gains something.
static func wants(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if not Spells.castable(s, c, fx):
		return false
	var foes := Lane.live(s)
	var early: bool = not foes or s.queue.size() > s.batch.total / 2.0
	var big: bool = foes.any(func(e): return e.get("boss"))
	if fx.get("next") != null and s.lasting.any(func(l): return l.name == c.name and l.until > s.wave):
		return false
	if fx.get("field") != null:
		return early and not s.lasting.any(func(l): return l.name == c.name and l.until > Lane.own_wave(s)) and _wants_field(s, fx.field)
	if fx.get("fuse") != null:
		var best = Fusion.settle(s, c, fx)
		return best != null and Fusion.gain(s, best.a, best.b, best) >= 1.0
	if fx.get("mark") or fx.get("delve"): return Frost.bot_wants(s, fx)
	if fx.get("reflex"):
		if s.reflexW != s.wave and s.hand.size() < s.handMax - 1.0: return false
		if fx.get("nearWalls"): return foes.filter(func(e): return e.y < Num.N.nearWalls).size() >= 3
		return foes.size() >= 3 if fx.get("vent") else foes.size() >= 5 or big
	if fx.get("match") != null or fx.get("line") != null:
		return early or foes.size() >= 4 or big
	if fx.get("rot"):
		return s.back.any(func(f): return f != null and Fx.trap_on(f) and not Fx.is_monument(s, f.card.name) and f.left >= 2.0 and f.left <= fx.rot + 1.0)
	if fx.get("armSooner"):
		if s.back.any(func(f): return f != null and not Fx.trap_on(f) and Board.arms_in(s, f) > 1.0): return true
		return foes.size() >= 4 and s.back.any(func(f): return f != null and Fx.trap_on(f) and not f.get("armed") and _springs(Fx.of(s, f.card.name)))
	if fx.get("spare") != null:
		return s.hand.size() <= 6 and (Lane.free_pad(s) < 0.0 or s.hand.filter(func(h): return Fx.is_part(s, h)).size() >= 2)
	if fx.get("gauge"):
		return s.hand.filter(func(h): return not is_same(h, c) and Fx.of(s, h.name).get("k") == "spell" and Piles.cost_of(s, h) <= maxf(1.0, s.mana - 1.0)).size() >= 2
	if fx.get("choose") != null:
		var mode := Spells.pick_mode(s, c, fx)
		var m = J.at(fx.choose, mode)
		return m != null and (not m.get("stoke") or mode >= 0.0) and (m.get("seek") == null or s.hand.size() <= 6)
	if fx.get("seek") != null or fx.get("dig") or (fx.get("recall") and fx.get("once")):
		return s.hand.size() <= 6
	if fx.get("muster"): return Spells.mustered(s) >= 8.0 and (big or foes.size() >= 8)
	if fx.get("perGrow"):
		return J.reduce(s.slots, 0.0, func(a: float, t): return a + (t.get("grow", 0.0) if t != null else 0.0)) >= 8.0
	return true


## Does the board gain from this lasting spell?
static func _wants_field(s: Dictionary, f: Dictionary) -> bool:
	var built: Callable = func(el: String): return s.slots.any(func(t): return t != null and Cards.has_el(t.card.name, el))
	if f.get("growMore") or f.get("heat"):
		return s.slots.filter(func(t): return t != null and t.get("sowAt") == null).size() >= 2
	if f.get("waterReach"):
		return built.call("Water")
	if f.get("burnStays"):
		return built.call("Fire") or s.affEl == "Fire"
	if f.get("relay"):
		return (s.hand + s.deck).filter(func(h): return Fx.of(s, h.name).get("k") == "spell").size() >= 6
	return true


static func _springs(fx: Dictionary) -> bool:
	return fx.get("spikes") or fx.get("floodgate") or fx.get("cinderTrap")


## How much of the road lies within `r` of a pad, and how far up it reaches.
static func pad_cover(s: Dictionary, i: float, r: float) -> Dictionary:
	var key: String = J.s(s.realm) + ":" + J.s(J.at(s.padIds, i)) + ":" + J.s(r)
	if cover_memo.has(key):
		return cover_memo[key]
	var p := Lane.pad_at(s, i)
	var cover := 0.0
	var first := 0.0
	for path in RealmMap.map_of(s.realm).paths:
		for y in range(0, 101, 2):
			if RealmMap.gap(RealmMap.point_at(path, y, 0.0, Num.N.laneWidth), p, Num.N.laneWidth) <= r:
				cover += 2.0
				first = maxf(first, y)
	cover_memo[key] = { "cover": cover, "first": first }
	return cover_memo[key]


## Where autoplay builds: towers where most path is in range; walls, zones and traps where your towers shoot and most path passes
## close; forts that only give mana, cards or shields at the back, out of harm's way.
static func pad_score(s: Dictionary, i: float, name: String) -> float:
	var sow = Fx.of(s, name).get("sow")
	if sow != null:
		name = sow.into  # a Seed goes where its turret will want to be
	if not Lane.fits(s, name, i):
		return NOWHERE
	var fx := Fx.of(s, name)
	if fx.get("k") == "turret":
		return pad_cover(s, i, Reach.reach_of(s, name)).cover
	if fx.get("k") != "fort":
		return 0.0
	var guns := 0.0
	var near_by := 0.0
	for j in s.slots.size():
		var t = s.slots[j]
		if t == null: continue
		var d := RealmMap.gap(Lane.pad_at(s, i), Lane.pad_at(s, j), Num.N.laneWidth)
		if Fx.of(s, t.card.name).get("k") == "turret" and d <= Reach.reach_t(s, t): guns += 1.0
		if d <= fx.get("watchReach", Num.N.monReach): near_by += 1.0
	if Fx.is_wall(name):
		return guns * 100.0 + pad_cover(s, i, Num.N.rubbleReach).cover
	if ["moat", "trench", "floodgate", "spikes", "cinderTrap", "caldera", "barrow", "mimic", "zone", "cairn"].any(func(k): return fx.get(k)):
		return guns * 100.0 + pad_cover(s, i, Num.N.moatReach if fx.get("moat") else Num.N.trapReach).cover
	if fx.get("watchFire") or fx.get("mantlet") or fx.get("lookout"):
		return near_by
	return -pad_cover(s, i, Num.N.sight).cover


## The free pad that scores best for a card, -1 for none.
static func best_pad(s: Dictionary, name: String) -> float:
	var best := -1.0
	var most := NOWHERE
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null:
			continue
		var v := pad_score(s, i, name)
		if v > most:
			most = v
			best = i
	return best


## The bot (and autoplay) spends a pad unlock on the site that scores best for this card.
static func open_best_site(s: Dictionary, name: String) -> void:
	var best := -1.0
	var most := NOWHERE
	for k in Lane.candidates(s):
		s.padIds.append(k)
		s.slots.append(null)
		s.back.append(null)
		var i := best_pad(s, name)
		var v: float = pad_score(s, i, name) if i == s.slots.size() - 1.0 else NOWHERE
		s.padIds.pop_back()
		s.slots.pop_back()
		s.back.pop_back()
		if v > most:
			most = v
			best = k
	if best >= 0.0:
		Lane.open_pad(s, best)


## With every pad taken, the bot rebuilds the pad worth least (mana in it) when the new card costs more.
static func weak_pad(s: Dictionary, c: Dictionary) -> float:
	var cost: float = s.mana if Fx.costs_x(c.name) else J.nn(Cards.CARD.get(c.name, {}).get("cost"), 0.0)
	var best := -1.0
	var least := 1e9
	for i in s.slots.size():
		var t = s.slots[i]
		var f = s.back[i]
		if Fx.is_monument(s, c.name) and not Lane.fits(s, c.name, i):
			continue
		var worth := 0.0
		if t != null:
			worth = t.paid * (t.hp / t.max)
		elif f != null:  # forts never wear down, so the bot keeps them unless it has much better
			worth = (Cards.CARD.get(f.card.name, {}).get("cost", 1.0) + 2.0) * f.lvl
		if worth < least:
			least = worth
			best = i
	# a Trap never pushes a road turret out for want of a worse pad on the road
	return best if best >= 0.0 and Lane.fits(s, c.name, best) and cost >= least + 1.0 else -1.0
