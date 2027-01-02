class_name CardPlay
## Playing or salvaging a card from the hand.


## Plays a card from the hand on a pad (or, for a spell, at `aim`). False when that is not possible: then nothing has changed. `pick` has
## what the player chose, and with Praedium the "site" that gets a pad.
static func play(s: Dictionary, hand_ix: float, target := -1.0, aim = null, pick := {}) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	var fx := Fx.of(s, c.name)
	if fx.is_empty() or not Piles.can_afford(s, c) or (fx.k == "spell" and not Spells.castable(s, c, fx, pick)):
		return false
	var kind := Fx.target_kind(c.name, c)
	var brings: bool = target < 0.0 and pick.has("site") and Pads.brought(s, c).has(pick.site)
	if (kind == "slot" or kind == "back") and not brings and (target < 0.0 or target >= s.slots.size()):
		return false
	if fx.k == "equip" and Omens.on(s, "smith"):
		target = Omens.smith(s, c.name)
		if target < 0.0: return false
		s.fx.append({ "e": "smith", "pad": target, "name": c.name })
	if kind == "none" and not s.begun: return false  # nothing to cast at before the siege is called
	if not brings and not (Board.equip_fits(s, c.name, target, c) if kind == "turret" else Lane.fits(s, c.name, target)):
		return false
	if brings: target = Pads.add(s, pick.site, "plain")
	if fx.get("fuse") != null: pick = { "fusion": Fusion.settle(s, c, fx, pick) }  # as the hand is now
	var third := Spells.third(s)
	var would: float = Piles.cost_without(s, c) if c.get("rune", "") in ["Debitum", "Devotus"] else 0.0
	if Runes.has(c, "Cumulus"): c.over = Runes.spare(s, c)
	var paid := _pay(s, c, fx)
	var pow_ := _charge(s, c, paid)
	_use_up(s, c, fx)
	if would: RuneActs.owes(s, c, would)
	Spells.noteplay(s, c, fx.k, paid)
	if fx.k == "turret" and fx.get("grow"): _another(s, c)
	Thornmarch.scares(s, int(hand_ix))
	s.hand.remove_at(int(hand_ix))
	RuneActs.takes(s, c)
	c.erase("hotTo")
	c.disc = 0.0
	c.erase("back")
	s.plays += 1.0
	if s.omen: Omens.played(s, c.name)
	var epic := Epic.is_epic(c.name)
	if kind == "none":
		if epic: Epic.land(s, c, fx)
		Spells.resolve_spell(s, c, fx, paid, pow_, aim, pick)
	else:
		RuneActs.walks(s, c, target)
		var merges := levels_up(s, c.name, target)
		c = Piles.stand_in(s, c)
		var more := [c.duplicate(true), c.duplicate(true)] if Runes.has(c, "Triplex") else []
		build(s, c, fx, target, paid)
		_trebles(s, more, fx, target)
		_built(s, fx, target, merges)
		Bosses.touched(s, target)
	s.lately.append(s.t)
	_on_play(s, fx, pow_)
	Trophies.played(s)
	Mana.affinity_for(s, c)
	RuneActs.played(s, c, { "third": third, "pick": pick, "paid": paid })
	if epic and (kind == "turret" or kind != "none" and levels_up(s, c.name, target)): Epic.land(s, c, fx, target)  # it stands there now
	RuneActs.beats(s)
	if Piles.building_ahead(s) and s.ahead.draws > 0.0: Piles.draw_to_build(s)
	return true


## Leviathan Ballista: every play adds a copy that costs 1 more, for this siege only.
static func _another(s: Dictionary, c: Dictionary) -> void:
	var copy := Fx.inst(s, c.name)
	copy.pdisc = c.get("pdisc", 0.0) - 1.0
	copy.grown = true
	s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), copy)


## Triplex: the same building on the closest empty pads that it can stand on.
static func _trebles(s: Dictionary, more: Array, fx: Dictionary, pad: float) -> void:
	for c in more:
		var to := Lane.nearest_pad(s, pad, func(j): return Board.stands(s, j) == null and Lane.fits(s, c.name, j))
		if to < 0.0: return
		for k in ["of", "lv0", "grow0", "grows0"]: c.erase(k)
		c.merge({ "uid": J.post(s, "uid", 1.0), "vanish": true }, true)
		if fx.k == "turret": _new_turret(s, c, to, 0.0, null)
		else: _build_fort(s, c, fx, to)
		s.fx.append({ "e": "twin", "from": int(pad), "pad": int(to) })


## Takes the card's price from the mana, and returns it.
static func _pay(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var paid: float = Piles.x_paid(s) if Fx.is_x(c) else Piles.cost_of(s, c)
	if Fx.is_x(c):
		s.mana = maxf(s.mana - paid, minf(paid, fx.get("leaveMana", 0.0)))
	else:
		if s.mana < paid:  # Company Store
			if Frost.shortfall(s, paid) >= 0.0: Frost.spend(s, Frost.shortfall(s, paid))
			else: Deals.owes(s, Deals.ledger(s, paid))
		s.mana = maxf(0.0, s.mana - paid)
	Heroes.played(s, paid)
	Landless.played(s, c.name)
	return paid


## What waits for the next card, if that is `c`: a Stoke and a Blaze, each 1 when there is none.
static func waiting(s: Dictionary, c: Dictionary) -> Dictionary:
	return { "stoke": Piles.stoke_x(s) if s.stoke > 0.0 else 3.0 if Runes.has(c, "Rogus") else 1.0, "blaze": 1.5 if s.blaze > 0.0 or c.get("blaze") else 1.0 }


## What those do for `c`: `x` times the strength, and for a turret, Trap or Monument `more` levels instead. A Stoke is always worth the
## same 2 more, however strong it is, or a Sun Altar would raise its own Stoke faster and faster.
static func raises(s: Dictionary, c: Dictionary) -> Dictionary:
	var next := waiting(s, c)
	var rune := Runes.raises(s, c)
	if not Fx.builds(s, c.name): return { "x": next.stoke * next.blaze * rune.x, "more": 0.0 }
	return { "x": 1.0, "more": rune.more + (2.0 if next.stoke > 1.0 else 0.0) + (1.0 if next.blaze > 1.0 else 0.0) }


## The power a card is played with. A Stoked All-in spell counts half its mana, without a Sun Altar.
static func _charge(s: Dictionary, c: Dictionary, paid: float) -> float:
	var stoked: bool = s.stoke > 0.0 or Runes.has(c, "Rogus")
	var next := waiting(s, c)
	var by := raises(s, c)
	var pow_ := Spells.play_pow(s, c, by.x)
	c.more = by.more
	if stoked: c.stoke = next.stoke
	else: c.erase("stoke")
	# what its rune costs doesn't count, and a free copy counts the mana that its original spent
	var counts: float = c.get("counts", paid - Runes.toll(s, c) if Fx.is_x(c) else 0.0)
	c.x = counts / Piles.stoke_tax(s) if stoked and not Fx.builds(s, c.name) else counts
	return pow_


## What waited for the next card is used up, and what this one leaves for the card after it starts to wait.
static func _use_up(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	# an All-in card or a free copy costs what it does, so what makes a card free waits
	var priced: bool = not Fx.is_x(c) and not c.get("fade") and not c.get("rune", "") in Runes.ZERO
	if priced:
		if s.sp.freeNext: s.sp.freeNext = false
		elif s.free > 0.0:
			s.free -= 1.0
			Deals.spent(s, c, "dealGone")
		s.sp.cardWave = s.wave
		if fx.k == "spell" and s.eff.firstSpellFree: s.spell0 = true
	if s.stoke > 0.0:
		s.stoke = maxf(0.0, s.stoke - 1.0)
		Deals.spent(s, c, "dealKnife")
		s.fx.append({ "e": "stoke", "x": c.stoke, "levels": c.more + 1.0 })
		if s.sk.get("Stoker's Rhythm"): Piles.draw(s)
	if s.blaze > 0.0: s.blaze -= 1.0
	c.blaze = false
	if s.quick > 0.0: s.quick -= 1.0
	if s.well > 0.0 and priced: s.well -= 1.0
	if s.nextDiscLeft > 1.0:
		s.nextDiscLeft -= 1.0
	else:
		s.nextDisc = 0.0
		s.nextDiscLeft = 0.0
	if fx.k == "turret":
		s.nextTurretDisc = 0.0
		s.sp.towerWave = s.wave
	if fx.k != "turret" and fx.k != "spell": return
	if s.sk.get("Two Banners") and s.lastKind and fx.k != s.lastKind and s.bannersW != s.wave:
		s.bannersW = s.wave
		s.nextDisc += 1.0
	s.lastKind = fx.k


## What a turret, an equip or a Trap makes of the pad it is played on: a level more, or a new building. The previews (Show.after) do
## the same to a copy, so what they show is what a play does.
static func build(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	match fx.k:
		"turret": _build_turret(s, c, fx, pad, paid)
		"equip", "spell": _attach(s, c, pad, paid)
		"fort": _build_fort(s, c, fx, pad)
	Epic.gives(s, Evo.base(c.name), fx)


## What the player gets besides the building.
static func _built(s: Dictionary, fx: Dictionary, pad: float, merges: bool) -> void:
	if fx.k == "turret":
		if merges and s.eff.mergeRefund: Mana.gain_mana(s, s.eff.mergeRefund)
		if not merges:
			Ledger.note(s.led, "tb")
			Ledger.note(s.led, "tb:on" if Lane.on_path(s, pad) else "tb:off")
	elif fx.k == "equip":
		Ledger.note(s.led, "eq")
		Ledger.top(s.led, "mx:eq", s.slots[pad].equips.size() if s.slots[pad] != null else s.back[pad].gear.size())
		return
	elif merges and fx.get("seedVault"): Board.vault_sow(s, fx.seedVault, s.back[pad].lvl)
	Board.note_full(s)


## "When played" of a turret or an equip.
static func _on_play(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("onPlayMana"): Mana.gain_mana(s, J.rnd(fx.onPlayMana * pow_))


static func _build_turret(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	var meal := _devour(s, pad, c.name) if fx.get("devour") else {}
	if fx.get("delve") or fx.get("delveAll"): meal = { "lvl": Frost.delved(s, fx).get("lvl", 0.0), "equips": [] }
	var old = s.slots[pad]
	if Evo.same(old, c.name):
		Board.level_up(s, old, c, paid)
		Omens.both_up(s, old, c, paid)
		Board.note_merge(s, old.lvl, true)
	else:
		_new_turret(s, c, pad, paid, old)
	if meal: _fed(s, s.slots[pad], meal)
	Epic.grown(s, s.slots[pad], fx)


## A new turret takes the pad, at its own level. The equips of the turret before it stay; its cards go to the discard pile.
static func _new_turret(s: Dictionary, c: Dictionary, pad: float, paid: float, old) -> void:
	var keep: Array = old.equips if old != null else []
	if old != null:
		old.equips = []
		old.card.lost = true
	Board.clear_tower(s, pad)
	Board.clear_fort(s, pad)
	var twin := Omens.double(s, c)
	var t := Board.mk_tower(s, c, paid)
	s.slots[pad] = t
	if keep:
		t.equips.append_array(keep)
		for q in keep: Runes.ties(q, t.lvl)
		Board.rehp(s, t)
		t.hp = t.max
	Pads.built(s, pad)
	Board.plant(s, pad)
	Omens.bring_twin(s, int(pad), twin, paid)


static func _attach(s: Dictionary, c: Dictionary, pad: float, paid: float) -> void:
	var t = s.slots[pad]
	if t != null: Board.attach(s, t, c, paid)
	else: Board.attach_trap(s, s.back[pad], c)
	Board.on_worn(s, t if t != null else s.back[pad], c)


static func _build_fort(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float) -> void:
	var old = s.back[pad]
	if Evo.same(old, c.name):
		Board.level_up(s, old, c, 0.0)
		Board.note_merge(s, old.lvl, false)
	else:
		var under = Board.stands(s, pad)
		var worn: Array = J.arr(J.g(under, "gear"))
		if worn: under.gear = []
		if under != null: under.card.lost = true
		Board.clear_fort(s, pad)
		Board.clear_tower(s, pad)
		var f := Board.mk_fort(s, c)
		s.back[pad] = f
		for q in worn:
			if Board.equip_fits(s, q.name, pad): J.dflt(f, "gear", []).append(q)
			else: Piles.to_pile([q], s.discard)
		Pads.built(s, pad)
		Board.activate(s, f, pad, "armed")
		Ledger.note(s.led, "fb")
		if not fx.get("monument") and not s.trapNames.has(Evo.base(c.name)): s.trapNames.append(Evo.base(c.name))
	Mana.forts_changed(s)


## Does this card level up what stands on pad i? The same card does, whatever form it took. There is no highest level.
static func levels_up(s: Dictionary, name: String, i: float) -> bool:
	var on = J.at(s.slots, i) if Fx.target_kind(name) == "slot" else (J.at(s.back, i) if Fx.target_kind(name) == "back" else null)
	return Evo.same(on, name)


## The Warwolf is played on this pad: every other turret is taken down, and one it does not level up counts too. Their cards go to the
## hand, but not another Warwolf: two would take each other down without end.
static func _devour(s: Dictionary, target: float, name: String) -> Dictionary:
	var onto := int(target) if Evo.same(s.slots[target], name) else -1
	var meal := { "lvl": levels(s, onto), "equips": [], "ate": 0.0 }
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or i == onto: continue
		meal.ate += 1.0
		meal.equips.append_array(t.equips)
		t.equips = []
		var cards := Board.lift(s, i)
		var card = null
		if not Fx.of(s, t.card.name).get("devour"): card = Piles.fetch(s, cards.pop_front())
		if card != null:
			Piles.to_pile([card], s.hand)
			s.hand[-1].cheapTo = Flow.now(s) + 1.0
		Piles.to_pile(cards, s.discard)
	return meal


## The levels of all turrets but the one on this pad.
static func levels(s: Dictionary, but: int) -> float:
	var n := 0.0
	for i in s.slots.size(): if s.slots[i] != null and i != but: n += s.slots[i].lvl
	return n


static func _fed(s: Dictionary, t: Dictionary, meal: Dictionary) -> void:
	t.lvl += meal.lvl
	if meal.get("ate"): t.ate = meal.ate
	for q in meal.equips: Board.attach(s, t, q, 0.0)
	Board.rehp(s, t)
	t.hp = t.max


## Mana a discarded card gives now: +1, +2 for Salvager's first of the wave, 0 with Banked Coals.
static func salvage_mana(s: Dictionary) -> float:
	return s.eff.salvMana + (1.0 if s.sk.get("Salvager") and s.salvWave != s.wave else 0.0)


## Discard a card from hand for +1 mana (past max it becomes Affinity). One that Fades gives none.
static func salvage(s: Dictionary, hand_ix: float) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	s.hand.remove_at(int(hand_ix))
	Piles.discard(s, c)
	Landless.discarded(s, c)
	Ledger.note(s.led, "salv")
	# Salvager: the first salvage each wave gives +2
	var mana: float = 0.0 if Piles.fades(c) else salvage_mana(s)
	if s.sk.get("Salvager") and mana:
		s.salvWave = s.wave
	if not Piles.fades(c): mana += RuneActs.discarded(s, c)
	if mana: Mana.gain_mana(s, mana)
	# Ash Salvage (skill): salvaging Burns the front 3
	if s.sk.get("Ash Salvage"):
		var was := Hurt.source(s, "skill")
		for e in Lane.front(s, 3.0):
			Hurt.apply(s, e, "burn", 1.0 + s.sk["Ash Salvage"], -3.0)
		s.cast = was
	return true


## Fresh Orders (skill): once per wave, shuffle the hand into the deck and draw that many.
static func fresh_orders(s: Dictionary) -> bool:
	if not s.sk.get("Fresh Orders") or s.freshWave == s.wave or s.over or not s.hand:
		return false
	s.freshWave = s.wave
	var n: float = s.hand.size()
	s.deck = Piles.shuffle(s, s.deck + s.hand.filter(func(c): return not Piles.fades(c)).map(Piles.clean))
	s.hand = s.hand.filter(Piles.fades)
	while s.hand.size() < n and Piles.draw(s) != null: pass
	return true
