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
	_pulls(s)
	_throws(s)
	var order: Array = range(s.hand.size())
	J.sort(order, func(a: int, b: int): return _place(s, s.hand[b]) - _place(s, s.hand[a]))
	var saving := _saves_up(s)
	for i in order:
		if i >= s.hand.size(): return true  # what a play before took along: look again at what is left
		var c: Dictionary = s.hand[i]
		if saving and Piles.cost_of(s, c) > 0.0: continue
		if not Piles.can_afford(s, c) or (Fx.is_x(c) and s.mana < s.manaMax - 1.0) or _bot_waits(s, c, Fx.of(s, c.name)):
			continue
		var kind := Fx.target_kind(c.name, c)
		var had: int = s.hand.size()
		var site := _own_site(s, c)
		if site >= 0.0 and CardPlay.play(s, i, -1.0, null, { "site": site }): return true
		var target := _bot_target(s, c, kind)
		if s.hand.size() != had: return true  # cards paid for a new pad: look again at what is left
		if target < 0.0 and kind in ["slot", "back", "turret"]:
			continue
		if CardPlay.play(s, i, target):
			return true
	return false


## Signum: a Trap bursts for a crowd or a boss.
static func _pulls(s: Dictionary) -> void:
	for i in s.back.size():
		if not RuneActs.waits(s, i): continue
		var far := Reach.trap_reach_of(s, s.back[i])
		var near: Array = Lane.live(s).filter(func(e): return RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, i), Num.N.laneWidth) <= far)
		if near.size() >= 3 or near.any(func(e): return e.get("boss") or e.get("elite")) or near.any(func(e): return e.y < 30.0): RuneActs.pull(s, i)


## Furor: a spell is discarded for a crowd or a boss.
static func _throws(s: Dictionary) -> void:
	var foes := Lane.live(s)
	if foes.size() < 4 and not foes.any(func(e): return e.get("boss")): return
	var i: float = J.find_ix(s.hand, func(c): return Runes.has(c, "Furor"))
	if i >= 0.0: CardPlay.salvage(s, i)


## Praedium: with no good pad free, where the card brings its own; or -1.
static func _own_site(s: Dictionary, c: Dictionary) -> float:
	var all := Pads.brought(s, c)
	if not all or best_pad(s, c.name) >= 0.0: return -1.0
	var site := best_site(s, c.name)
	return site if all.has(site) else all[0]


## Is there a fused card in hand that full mana would pay for, with a place to go? Then the mana waits for it. It also waits for the
## first two turrets: one alone doesn't hold the road.
static func _saves_up(s: Dictionary) -> bool:
	var guns: Array = s.hand.filter(func(c): return _first_two(s, c))
	if guns.any(func(c): return Piles.can_afford(s, c)): return false
	for c in s.hand:
		if not (Fusion.is_result(c.name) or J.has(guns, c)) or Piles.can_afford(s, c) or Piles.cost_of(s, c) > s.manaMax: continue
		var kind := Fx.target_kind(c.name, c)
		if kind in ["slot", "back", "turret"] and _bot_target(s, c, kind) >= 0.0: return true
	return false


static func _first_two(s: Dictionary, c: Dictionary) -> bool:
	return Fx.of(s, c.name).get("k") == "turret" and Lane.turrets(s).size() < 2


## The first turrets go first, then spells: setups, then payoffs.
static func _place(s: Dictionary, c: Dictionary) -> float:
	var fx := Fx.of(s, c.name)
	if _first_two(s, c): return 4.0
	if fx.get("k") != "spell": return 0.0
	if fx.has("third"): return 3.0 if Spells.third(s) else 1.0
	return 1.0 if fx.get("vsSoaked") or fx.get("perStack") != null or fx.get("perLately") or fx.get("gauge") else 2.0


## The pad a card goes on when it plays itself, -1 for none.
static func _bot_target(s: Dictionary, c: Dictionary, kind: String) -> float:
	if kind == "turret":
		var turret := _least_worn(s)
		return turret if turret >= 0.0 else J.find_ixi(s.back, func(f, j): return f != null and Board.equip_fits(s, c.name, j))
	if kind != "slot" and kind != "back":
		return -1.0
	if best_pad(s, c.name) < 0.0 and _wants_pad(s): Pads.place(s, best_site(s, c.name))
	var target := best_pad(s, c.name)
	var row: Array = s.slots if kind == "slot" else s.back
	var same: float = J.find_ixi(row, func(_x, j): return CardPlay.levels_up(s, c.name, j))
	if same >= 0.0 and (target < 0.0 or row[same].lvl < Num.N.mergeMaxLvl):  # past this level it fills the empty pads first
		if target < 0.0 or not c.get("fade") or s.slots.filter(func(t): return t != null).size() >= 3: target = same  # early on a free copy is another turret
	return target if target >= 0.0 else over_pad(s, c)


## The turret with the fewest equips, -1 without one.
static func _least_worn(s: Dictionary) -> float:
	var best := -1.0
	var least := INF
	for i in s.slots.size():
		if s.slots[i] == null or s.slots[i].equips.size() >= least: continue
		least = s.slots[i].equips.size()
		best = i
	return best


## With nothing left to play, the bot changes the card it has held longest, and gets a new hand when all of it waits for something.
static func change(s: Dictionary) -> bool:
	if not s.hand or s.hand.size() < s.handMax - 2.0: return false
	if s.swap:
		var all: Array = range(s.hand.size())
		J.sort(all, func(a: int, b: int): return s.hand[b].get("held", 0.0) - s.hand[a].get("held", 0.0))
		return Piles.swap(s, all[0])
	return s.mana >= s.manaMax and s.hand.size() >= s.handMax and not s.beat and Piles.reshuffle(s)


## Is this a card that should stay in hand for now?
static func _bot_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if c.get("rune") and _rune_waits(s, c): return true
	if Runes.has(c, "Telum"): return false
	if fx.get("k") == "spell" and (not wants(s, c, fx) or not Gifts.is_gift(c.name) and _spell_waits(s, c, fx)):
		return true
	if fx.get("devour") and Lane.turrets(s).size() < 3: return true  # The Warwolf waits for turrets to take down
	return fx.get("mimic") and s.trapNames.is_empty()


## A rune whose price is small at the right moment: a debt once the mana is spent, the hand once nothing in it can be paid for, a life
## while there are plenty.
static func _rune_waits(s: Dictionary, c: Dictionary) -> bool:
	match c.rune:
		"Debitum": return s.mana >= 2.0 or Lane.turrets(s).size() < 2
		"Vorax": return s.hand.any(func(h): return h.uid != c.uid and not Runes.has(h, "Vorax") and Piles.can_afford(s, h))
		"Sanguis": return s.fort.hp <= 8.0
		"Cumulus": return s.mana < s.manaMax - 1.0 and not _first_two(s, c)
		"Finis": return s.hand.size() > 1 and s.hand.size() < s.handMax
		"Rubus": return Runes.here(s, c) < Runes.RIPE and s.hand.size() < s.handMax and not _first_two(s, c)
	return false


static func _spell_waits(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	var foes := Lane.live(s)
	var boss: bool = foes.any(func(e): return e.get("boss"))
	var up: Array = s.slots.filter(func(t): return t != null)
	# earth: growth and repair want turrets; Ripe Reckoning wants a ripe hand; Patience a full one
	if fx.get("growAll") and up.filter(func(t): return t.get("sowAt") == null).size() < 2: return true
	if fx.get("perRip") and not boss and J.reduce(s.hand, 0.0, func(a: float, h): return a + h.get("rip", 0.0)) < 6.0: return true
	if fx.get("shift") and s.hand.size() > 4: return true
	if fx.get("reburst") and not (foes.size() >= 4 and s.back.any(func(f): return f != null and Cards.bursts(Fx.of(s, f.card.name)))): return true
	if fx.get("shieldBlast") != null and (up.is_empty() or up.any(func(t): return t.get("blast"))): return true
	if fx.get("ripenHand") and s.hand.size() < 4: return true
	# damage waits for a crowd or a boss
	if foes.size() < 5 and not boss:
		if ["dmg", "rain", "perAff", "horn", "allIn", "vsBurning"].any(func(k): return fx.get(k)): return true
		if fx.has("on") and ["burn", "thorns", "seeded"].any(func(k): return fx.on.get(k)): return true
	# fire: Stoke right before something worth tripling; Wildfire needs Burning enemies; Tinker needs two turrets; Phoenix Rite when it hurts
	if fx.get("stoke") and (s.stoke or s.mana - Piles.cost_of(s, c) < 3.0 or s.hand.size() < 2): return true
	if fx.get("burningOnly") and foes.filter(func(e): return Hurt.stacks(s, e, "burn") > 0.0).size() < 3: return true
	if fx.get("tinker") and not up.any(func(t): return t.equips) or fx.get("tinker") and up.size() < 2: return true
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
	if Gifts.is_gift(c.name): return Gifts.wants(s, fx)
	var foes := Lane.live(s)
	var early: bool = not foes or s.queue.size() > s.batch.total / 2.0
	var big: bool = foes.any(func(e): return e.get("boss"))
	if fx.get("next") != null and s.lasting.any(func(l): return l.name == c.name):
		return false
	if fx.get("forever"): return true
	if fx.get("field") != null:
		return early and not s.lasting.any(func(l): return l.name == c.name) and _wants_field(s, fx.field)
	if fx.get("fuse") != null:
		var best = Fusion.settle(s, c, fx)
		return best != null and Fusion.gain(s, best.a, best.b, best) >= 1.0
	if fx.get("mark") or fx.get("delve"): return Frost.bot_wants(s, fx)
	if fx.get("reflex"):
		if s.reflexW != s.wave and s.hand.size() < s.handMax - 1.0: return false
		if fx.get("nearWalls"): return foes.filter(func(e): return e.y < Num.N.nearWalls).size() >= 3
		return foes.size() >= 5 or big
	if fx.get("match") != null or fx.get("line") != null:
		return early or foes.size() >= 4 or big
	if fx.get("rot"):
		var plain := func(i: int) -> bool: return Board.stands(s, i) != null and Board.stands(s, i).lvl <= 1.0
		return Lane.free_pad(s) < 0.0 and s.mana < 2.0 and range(s.slots.size()).any(plain)
	if fx.get("hedge") != null: return s.ownHedge == null and (foes.size() >= 4 or big)
	if fx.get("gauge"): return s.lately.size() >= 1
	if fx.get("choose") != null:
		var mode := Spells.pick_mode(s, c, fx)
		var m = J.at(fx.choose, mode)
		return m != null and (not m.get("stoke") or mode >= 0.0) and (m.get("seek") == null or s.hand.size() <= 6)
	if fx.get("seek") != null or fx.get("dig") or fx.get("recall"):
		return s.hand.size() <= 6
	if fx.get("muster"): return Spells.mustered(s) >= 6.0 and (big or foes.size() >= 6)
	if fx.get("perGrow"):
		return J.reduce(s.slots, 0.0, func(a: float, t): return a + (t.get("grow", 0.0) if t != null else 0.0)) >= 8.0
	return true


## Does the board gain from this lasting spell?
static func _wants_field(s: Dictionary, f: Dictionary) -> bool:
	var built: Callable = func(el: String): return s.slots.any(func(t): return t != null and Runes.has_el(s, t.card, el))
	if f.get("hot"):
		return s.slots.filter(func(t): return t != null and t.get("sowAt") == null).size() >= 2
	if f.get("burnStays"):
		return built.call("Fire") or s.affEl == "Fire"
	if f.get("relay"):
		return (s.hand + s.deck).filter(func(h): return Fx.of(s, h.name).get("k") == "spell").size() >= 6
	return true


## How much of the road lies within `r` of a pad, and how far up it reaches. The wilds don't count: else every turret would go to the top,
## and nothing would stand near the gate.
static func pad_cover(s: Dictionary, i: float, r: float) -> Dictionary:
	var key: String = RealmMap.map_of(s.realm).name + ":" + J.s(J.at(s.padIds, i)) + ":" + J.s(r)
	if cover_memo.has(key):
		return cover_memo[key]
	var p := Lane.pad_at(s, i)
	var cover := 0.0
	var first := 0.0
	var m := RealmMap.map_of(s.realm)
	for path in m.paths:
		for y in range(0, int(Num.N.lane) + 1, 2):
			if RealmMap.gap(RealmMap.point_at(path, y, 0.0, Num.N.laneWidth), p, Num.N.laneWidth) <= r:
				cover += 2.0
				first = maxf(first, y)
	cover_memo[key] = { "cover": cover, "first": first }
	return cover_memo[key]


## Where autoplay builds: towers where most path is in range; walls, zones and traps where your towers shoot and most path passes
## close; forts that only give mana, cards or Shields at the back, out of harm's way.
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
	if ["moat", "trench", "floodgate", "spikes", "cinderTrap", "caldera", "barrow", "mimic", "zone", "shaft", "cairn"].any(func(k): return fx.get(k)):
		return guns * 100.0 + pad_cover(s, i, Num.N.moatReach if fx.get("moat") else Num.N.trapReach).cover
	if fx.get("watchFire"):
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


## The free place that scores best for this card, or -1.
static func best_site(s: Dictionary, name: String) -> float:
	var best := -1.0
	var most := NOWHERE
	var i: int = s.slots.size()
	for k in Pads.open(s):
		s.padIds.append(k)
		s.slots.append(null)
		s.back.append(null)
		var v := pad_score(s, i, name)
		s.padIds.pop_back()
		s.slots.pop_back()
		s.back.pop_back()
		if v > most:
			most = v
			best = k
	return best


## Does the bot take the next pad now? It never gives up cards it can play for one, and saves no building for it.
static func _wants_pad(s: Dictionary) -> bool:
	var p := Pads.price(s)
	return Pads.room(s) and Pads.payable(s) and (p.what != "cards" or s.hand.size() >= p.n + 2.0)


## How good a building is by itself: its cost, and a little for its rarity.
static func worth(name: String) -> float:
	var c: Dictionary = Cards.CARD.get(name, {})
	return (c.cost if c.get("cost") is float else 4.0) + { "Uncommon": 0.5, "Rare": 1.0 }.get(c.get("rarity"), 0.0)


## With every pad taken: the weakest building of the card's kind that it is clearly better than, or -1. What has levels stays.
static func over_pad(s: Dictionary, c: Dictionary) -> float:
	var best := -1.0
	var least: float = worth(c.name) - 0.4
	for i in s.slots.size():
		var on = Board.stands(s, i)
		if on == null or on.get("sowAt") != null or on.lvl > 1.0: continue
		if (s.slots[i] != null) != (Fx.target_kind(c.name) == "slot") or not Lane.fits(s, c.name, i): continue
		var its := worth(Piles.own_name(on.card))
		if its >= least: continue
		least = its
		best = i
	return best
