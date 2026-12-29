class_name CardPlay
## Playing or salvaging a card from the hand.


## Plays a card from the hand on a pad (or, for a spell, at `aim`). False when that is not possible: then nothing has changed.
static func play(s: Dictionary, hand_ix: float, target := -1.0, aim = null, pick := {}) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	var fx := Fx.of(s, c.name)
	if fx.is_empty() or not Piles.can_afford(s, c) or (fx.k == "spell" and not Spells.castable(s, c, fx, pick)):
		return false
	var kind := Fx.target_kind(c.name)
	if (kind == "slot" or kind == "back") and (target < 0.0 or target >= s.slots.size()):
		return false
	if kind == "turret" and Omens.on(s, "smith"):
		target = Omens.smith(s, c.name)
		if target < 0.0: return false
		s.fx.append({ "e": "smith", "pad": target, "name": c.name })
	if fx.k == "spell" and not s.begun: return false  # nothing to cast at before the siege is called
	if kind != "turret" and not lands_on(s, c.name, target) or (kind == "turret" and not Board.equip_fits(s, c.name, target)):
		return false
	if fx.get("fuse") != null: pick = { "fusion": Fusion.settle(s, c, fx, pick) }  # as the hand is now
	var paid := _pay(s, c, fx)
	var pow_ := _charge(s, c, paid)
	_use_up(s, c, fx)
	Spells.noteplay(s, c.name, fx.k, paid)
	if fx.k == "turret" and fx.get("grow"):  # Leviathan Ballista: every play adds a copy that costs 1 more, for this siege only
		var copy := Fx.inst(s, c.name)
		copy.pdisc = c.get("pdisc", 0.0) - 1.0
		copy.grown = true
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), copy)
	s.hand.remove_at(int(hand_ix))
	c.disc = 0.0
	c.erase("back")
	s.plays += 1.0
	if s.omen: Omens.played(s, c.name)
	var epic := Epic.is_epic(c.name)
	if kind == "none":
		if epic: Epic.land(s, c, fx)
		Spells.resolve_spell(s, c, fx, paid, pow_, aim, pick)
	else:
		var merges := stays(s, c.name, target, pick)
		build(s, c, fx, target, paid, merges)
		_built(s, fx, target, merges)
	_on_play(s, fx, pow_)
	Mana.affinity_for(s, c.name)
	if epic and (kind == "turret" or kind != "none" and levels_up(s, c.name, target)): Epic.land(s, c, fx, target)  # it stands there now
	if Piles.building_ahead(s) and s.ahead.draws > 0.0: Piles.draw_to_build(s)
	return true


## Takes the card's price from the mana, and returns it.
static func _pay(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var paid: float = Piles.x_paid(s) if Fx.is_x(c) else Piles.cost_of(s, c)
	if Fx.is_x(c):
		s.mana = maxf(s.mana - paid, minf(paid, fx.get("leaveMana", 0.0)))
	else:
		if s.mana < paid: Frost.spend(s, Frost.shortfall(s, paid))  # Company Store
		s.mana = maxf(0.0, s.mana - paid)
	Heroes.played(s, paid)
	Landless.played(s, c.name)
	return paid


## What waits for the next card, if that is `c`: a Stoke and a Blaze, each 1 when there is none.
static func waiting(s: Dictionary, c: Dictionary) -> Dictionary:
	return { "stoke": Piles.stoke_x(s) if s.stoke > 0.0 else 1.0, "blaze": 1.5 if s.blaze > 0.0 or c.get("blaze") else 1.0 }


## The power a card is played with. A Stoked All-in card counts half its mana, without a Sun Altar.
static func _charge(s: Dictionary, c: Dictionary, paid: float) -> float:
	var stoked: bool = s.stoke > 0.0
	var next := waiting(s, c)
	var pow_ := Spells.play_pow(s, c, next.stoke * next.blaze)
	if stoked: c.stoke = next.stoke
	else: c.erase("stoke")
	c.x = (paid / Piles.stoke_tax(s) if stoked else paid) if Fx.is_x(c) else 0.0
	return pow_


## What waited for the next card is used up, and what this one leaves for the card after it starts to wait.
static func _use_up(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	if not Fx.is_x(c):  # an All-in card spends all mana whatever it costs, so what makes a card free waits for the next one
		if s.sp.freeNext: s.sp.freeNext = false
		elif s.free > 0.0: s.free -= 1.0
		s.sp.cardWave = s.wave
		if fx.k == "spell" and s.eff.firstSpellFree: s.spell0 = true
	if s.stoke > 0.0:
		s.stoke = maxf(0.0, s.stoke - 1.0)
		s.fx.append({ "e": "stoke", "x": c.stoke })
		if s.sk.get("Stoker's Rhythm"): Piles.draw_one(s)
	if s.blaze > 0.0: s.blaze -= 1.0
	c.blaze = false
	if s.quick > 0.0: s.quick -= 1.0
	if s.nextDiscLeft > 1.0:
		s.nextDiscLeft -= 1.0
	else:
		s.nextDisc = 0.0
		s.nextDiscLeft = 0.0
	if fx.k == "turret":
		s.nextTurretDisc = 0.0
		s.sp.towerWave = s.wave
	if fx.k != "turret" and fx.k != "spell": return
	if s.sk.get("Two Banners") and s.lastKind and fx.k != s.lastKind: s.nextDisc += 1.0
	s.lastKind = fx.k


## What a turret, an equip or a Trap makes of the pad it is played on: a level more, or a new building. The previews (Show.after) do
## the same to a copy, so what they show is what a play does.
static func build(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float, keep := false) -> void:
	if keep and fx.k in ["turret", "fort"] and not levels_up(s, c.name, pad): return _reinforce(s, c, pad, paid)
	match fx.k:
		"turret": _build_turret(s, c, fx, pad, paid)
		"equip": _attach(s, c, pad, paid)
		"fort": _build_fort(s, c, fx, pad)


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
	Board.note_full(s)


## "When played" of a turret or an equip.
static func _on_play(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("onPlay") == "discountMax": Piles.discount_max(s, fx.get("discountMaxN", 1.0))
	if fx.get("onPlayMana"): Mana.gain_mana(s, J.rnd(fx.onPlayMana * pow_))
	if fx.k == "equip" and fx.get("discountRand"): for k in ceili(fx.get("discountN", 1.0)): Piles.discount_rand(s)


static func _build_turret(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	var meal := _devour(s, pad, c.name) if fx.get("devour") else {}
	if fx.get("delve"): meal = { "lvl": Frost.delved(s, fx).get("lvl", 0.0), "equips": [] }
	var old = s.slots[pad]
	if Evo.same(old, c.name):
		Board.level_up(s, old, c, paid)
		Omens.both_up(s, old, c, paid)
		Board.note_merge(s, old.lvl, true)
	else:
		_new_turret(s, c, pad, paid, old)
	if meal: _fed(s, s.slots[pad], meal)
	Epic.grown(s, s.slots[pad], fx)


## A new turret takes the pad, as strong as what stood there and one stronger. It keeps the equips; the other cards go to the discard pile.
static func _new_turret(s: Dictionary, c: Dictionary, pad: float, paid: float, old) -> void:
	var was: float = J.nn(J.g(Board.stands(s, pad), "lvl"), 0.0)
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
		Board.rehp(s, t)
		t.hp = t.max
	Board.stronger(s, t, was)
	Pads.built(s, pad, was == 0.0)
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
		var f := Board.mk_fort(s, c, Piles.building_ahead(s))
		s.back[pad] = f
		for q in worn:
			if Board.equip_fits(s, q.name, pad): J.dflt(f, "gear", []).append(q)
			else: Piles.to_pile([q], s.discard)
		Board.stronger(s, f, under.lvl if under != null else 0.0)
		Pads.built(s, pad, under == null)
		if not Fx.trap_on(f) and not fx.get("monument") and HeroFights.short_fuse(s, int(pad)):
			f.armAt -= 1.0
			if f.armAt <= Flow.now(s): Board.activate(s, f, pad, "armed")
		if fx.get("monument") or Epic.is_epic(c.name): Board.activate(s, f, pad, "armed")
		Ledger.note(s.led, "fb")
		if not Fx.trap_on(f): Ledger.note(s.led, "trap:set")
		if not fx.get("monument") and not s.trapNames.has(Evo.base(c.name)): s.trapNames.append(Evo.base(c.name))
	Imbue.wake(s)
	Mana.forts_changed(s)


## The building stays and the card makes it stronger: always for its own card and where the card could not stand, else as the player
## chooses ("keep").
static func stays(s: Dictionary, name: String, pad: float, pick: Dictionary) -> bool:
	if levels_up(s, name, pad): return true
	return Fx.target_kind(name) in ["slot", "back"] and Board.stands(s, pad) != null and (pick.get("keep", false) or not Lane.fits(s, name, pad))


## Can this card be dropped on pad i? On any building, and on an empty pad where it can stand.
static func lands_on(s: Dictionary, name: String, pad: float) -> bool:
	return Lane.fits(s, name, pad) or Board.stands(s, pad) != null


static func _reinforce(s: Dictionary, c: Dictionary, pad: float, paid: float) -> void:
	var on: Dictionary = Board.stands(s, pad)
	Board.stronger(s, on, 1.0)
	if on.has("paid"): on.paid += paid
	Board.note_merge(s, on.lvl, on.has("equips"))
	Piles.to_pile([c], s.discard)
	Mana.forts_changed(s)
	s.fx.append({ "e": "stronger", "pad": pad })


## Does this card level up what stands on pad i? The same card does, whatever form it took. There is no highest level.
static func levels_up(s: Dictionary, name: String, i: float) -> bool:
	var on = J.at(s.slots, i) if Fx.target_kind(name) == "slot" else (J.at(s.back, i) if Fx.target_kind(name) == "back" else null)
	return Evo.same(on, name)


## The Warwolf is played on this pad: every other turret is taken down, and one it does not level up counts too. Their cards go to the
## hand while there is room, but not another Warwolf: two would take each other down without end.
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
		var back: bool = s.hand.size() < s.handMax and not Fx.of(s, t.card.name).get("devour") and not t.card.get("vanish")
		if back:
			Piles.to_pile([cards.pop_front()], s.hand)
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


## Discard a card from hand for +1 mana (past max it becomes Affinity).
static func salvage(s: Dictionary, hand_ix: float) -> bool:
	var c = J.at(s.hand, hand_ix)
	if c == null or s.over:
		return false
	s.hand.remove_at(int(hand_ix))
	Piles.to_pile([c], s.discard)
	Landless.discarded(s, c)
	Ledger.note(s.led, "salv")
	# Salvager: the first salvage each wave gives +2
	var mana: float = salvage_mana(s)
	if s.sk.get("Salvager"):
		s.salvWave = s.wave
	# Fuel the Pyre: the next fire card salvaged gives +1 more (rank 2: +2)
	var fuel: float = Fx.of(s, "Fuel the Pyre").get("fuelMana", 1.0) if s.fuel > 0.0 and Cards.element_of(c.name) == "Fire" else 0.0
	if fuel:
		s.fuel -= 1.0
	if mana + fuel:
		Mana.gain_mana(s, mana + fuel)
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
	s.deck = Piles.shuffle(s, s.deck + s.hand.map(Piles.clean))
	s.hand = []
	for i in ceili(n):
		Piles.draw_one(s)
	return true
