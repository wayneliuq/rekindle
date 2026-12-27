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
	if (kind == "back" and not Lane.fits(s, c.name, target)) or (kind == "turret" and not Board.equip_fits(s, c.name, target)):
		return false
	var paid := _pay(s, c, fx)
	var pow_ := _charge(s, c, paid)
	_use_up(s, c, fx)
	Spells.noteplay(s, c.name, fx.k, paid)
	if fx.k == "turret" and fx.get("grow"):  # Leviathan Ballista: every play adds a copy that costs 1 more, for this siege only
		var copy := Fx.inst(s, c.name)
		copy.pdisc = c.get("pdisc", 0.0) - 1.0
		copy.grown = true
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), copy)
	if pick.get("parts") != null: pick = pick.merged({ "parts": pick.parts.map(func(q): return _moved_up(q, hand_ix)) }, true)
	s.hand.remove_at(int(hand_ix))
	c.disc = 0.0
	c.erase("back")
	s.plays += 1.0
	if s.omen: Omens.played(s, c.name)
	if kind == "none":
		Spells.resolve_spell(s, c, fx, paid, pow_, aim, pick)
	else:
		var merges := levels_up(s, c.name, target)
		build(s, c, fx, target, paid)
		_built(s, fx, target, merges, pow_)
	Mana.affinity_for(s, c.name)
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


## The power a card is played with: its own, times Stoke, Blaze, the waves it ripened and what an imbue gave. A Stoked All-in card
## counts half its mana.
static func _charge(s: Dictionary, c: Dictionary, paid: float) -> float:
	var stoked: bool = s.stoke > 0.0
	var stoke: float = Piles.stoke_x(s) if stoked else 1.0
	var blaze: float = 1.5 if s.blaze > 0.0 or c.get("blaze") else 1.0
	var ripe: float = 1.0 + Num.N.ripePer * c.get("rip", 0.0) if Piles.ripens(s, c) else 1.0
	c.rip = 0.0
	c.pow = Fx.card_pow(s, c.name) * stoke * blaze * ripe * c.get("boost", 1.0) * c.get("fpow", 1.0) * Frost.deep(s, c)
	if not c.get("vanish"): c.erase("boost")
	if stoked: c.stoke = stoke
	else: c.erase("stoke")
	c.x = (paid / 2.0 if stoked else paid) if Fx.is_x(c) else 0.0
	return c.pow


## What waited for the next card is used up, and what this one leaves for the card after it starts to wait.
static func _use_up(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	s.sp.freeNext = false
	if s.stoke > 0.0:
		s.stoke = 0.0
		s.fx.append({ "e": "stoke" })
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
	if fx.k == "spell" and s.eff.firstSpellFree: s.spell0 = true
	if fx.k != "turret" and fx.k != "spell": return
	if s.sk.get("Two Banners") and s.lastKind and fx.k != s.lastKind: s.nextDisc += 1.0
	s.lastKind = fx.k


## A part of a Fuse to the right of a card that leaves the hand moves one place.
static func _moved_up(part: Dictionary, hand_ix: float) -> Dictionary:
	return { "hand": part.hand - 1.0 } if part.get("hand") != null and part.hand > hand_ix else part


## What a turret, an equip or a Trap makes of the pad it is played on: a level more, or a new building. The previews (Show.after) do
## the same to a copy, so what they show is what a play does.
static func build(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	match fx.k:
		"turret": _build_turret(s, c, fx, pad, paid)
		"equip": _attach(s, c, fx, pad, paid)
		"fort": _build_fort(s, c, fx, pad)


## What the player gets besides the building.
static func _built(s: Dictionary, fx: Dictionary, pad: float, merges: bool, pow_: float) -> void:
	if fx.k == "turret":
		if merges and s.eff.mergeRefund: Mana.gain_mana(s, s.eff.mergeRefund)
		if not merges:
			Ledger.note(s.led, "tb")
			Ledger.note(s.led, "tb:on" if Lane.on_path(s, pad) else "tb:off")
		if fx.get("onPlay") == "discountMax": for k in ceili(fx.get("discountMaxN", 1.0)): Piles.discount_max(s, k)
		if fx.get("onPlayMana"): Mana.gain_mana(s, J.rnd(fx.onPlayMana * pow_))
	elif fx.k == "equip":
		Ledger.note(s.led, "eq")
		Ledger.top(s.led, "mx:eq", s.slots[pad].equips.size() if s.slots[pad] != null else s.back[pad].gear.size())
		if fx.get("discountRand"): for k in ceili(fx.get("discountN", 1.0)): Piles.discount_rand(s)
		return
	Board.note_full(s)


static func _build_turret(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	var meal := _devour(s, pad, c.name, fx) if fx.get("devour") else {}
	if fx.get("delve"): meal = { "lvl": Frost.delved(s, fx).get("lvl", 0.0), "equips": [] }
	var old = s.slots[pad]
	if Evo.same(old, c.name):
		Board.level_up(s, old, c, paid)
		Omens.both_up(s, old, c, paid)
		Board.note_merge(s, old.lvl, true)
	else:
		_new_turret(s, c, pad, paid, old)
	if meal: _fed(s, s.slots[pad], meal)


## A new turret takes the pad; the cards of what stood there go to the discard pile.
static func _new_turret(s: Dictionary, c: Dictionary, pad: float, paid: float, old) -> void:
	var keep := Board.kept_equips(s, old)
	if old != null: s.discard.append_array(Piles.home([old.card] + old.equips.filter(func(q): return not J.has(keep, q)) + old.copies))
	Board.clear_fort(s, pad)
	var twin := Omens.double(s, c)
	var t := Board.mk_tower(s, c, paid)
	s.slots[pad] = t
	if keep:
		t.equips.append_array(keep)
		Board.rehp(s, t)
		t.hp = t.max
	Board.plant(s, pad)
	Omens.bring_twin(s, int(pad), twin, paid)


static func _attach(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float, paid: float) -> void:
	var t = s.slots[pad]
	var f = s.back[pad]
	if t != null: Board.attach(s, t, c, paid)
	else: Board.attach_trap(s, f, c)
	if not fx.get("growNow"): return  # Root Anchor
	if t != null: Board.grow_tower(s, t, fx.growNow)
	else: f.grow = f.get("grow", 0.0) + fx.growNow


static func _build_fort(s: Dictionary, c: Dictionary, fx: Dictionary, pad: float) -> void:
	if s.back[pad] != null and s.back[pad].get("under"): Board.clear_tower(s, pad)  # the Trap under a fused turret goes with the turret
	var old = s.back[pad]
	if Evo.same(old, c.name):
		Board.level_up(s, old, c, 0.0)
		Board.note_merge(s, old.lvl, false)
	else:
		if old != null: s.discard.append_array(Piles.home([old.card] + old.copies + old.get("gear", [])))
		Board.clear_tower(s, pad)
		var f := Board.mk_fort(s, c, Piles.building_ahead(s))
		s.back[pad] = f
		if not Fx.trap_on(f) and not fx.get("monument") and HeroFights.short_fuse(s, int(pad)):
			f.armAt -= 1.0
			if f.armAt <= s.wave: Board.activate(s, f, pad, "armed")
		if fx.get("armNow") or fx.get("monument"): Board.activate(s, f, pad, "armed")
		Board.start_fresh(s, f)
		Ledger.note(s.led, "fb")
		if not Fx.trap_on(f): Ledger.note(s.led, "trap:set")
	Imbue.wake(s)
	Mana.forts_changed(s)


## Does this card level up what stands on pad i? The same card does, whatever form it took. There is no highest level.
static func levels_up(s: Dictionary, name: String, i: float) -> bool:
	var on = J.at(s.slots, i) if Fx.target_kind(name) == "slot" else (J.at(s.back, i) if Fx.target_kind(name) == "back" else null)
	return Evo.same(on, name)


## The Warwolf is played on this pad: every other turret is taken down, and one it does not level up counts too.
static func _devour(s: Dictionary, target: float, name: String, fx: Dictionary) -> Dictionary:
	var onto := int(target) if Evo.same(s.slots[target], name) else -1
	var meal := { "lvl": levels(s, onto), "equips": [] }
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or i == onto: continue
		if fx.get("devourEquips"):
			meal.equips.append_array(t.equips.filter(func(q): return not q.get("built")))
			t.equips = t.equips.filter(func(q): return q.get("built"))
		Board.clear_tower(s, i)
		for e in s.enemies: if e.get("tgt") == i: e.tgt = null
	return meal


## The levels of all turrets but the one on this pad.
static func levels(s: Dictionary, but: int) -> float:
	var n := 0.0
	for i in s.slots.size(): if s.slots[i] != null and i != but: n += s.slots[i].lvl
	return n


static func _fed(s: Dictionary, t: Dictionary, meal: Dictionary) -> void:
	t.lvl += meal.lvl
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
	c.disc = 0.0
	c.blaze = false
	c.rip = 0.0
	c.erase("boost")
	s.discard.append_array(Piles.home([c]))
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
		var was: String = s.src
		s.src = "skill"
		for e in Lane.front(s, 3.0):
			Hurt.apply(s, e, "burn", 1.0 + s.sk["Ash Salvage"], -3.0)
		s.src = was
	return true


## The bot's discard: salvage the longest-held cards until the next call fits.
static func trim_hand(s: Dictionary) -> void:
	# at most one pass over the hand: a Swell's draw (Stormglass) can refill it as fast as it is trimmed
	for turn in s.hand.size() + 4:
		if Piles.over_hand(s) <= 0.0 or not s.hand: return
		var oldest := 0
		for i in s.hand.size(): if s.hand[i].get("held", 0.0) > s.hand[oldest].get("held", 0.0): oldest = i
		if not salvage(s, oldest): return


## Fresh Orders (skill): once per wave, shuffle the hand into the deck and draw that many.
static func fresh_orders(s: Dictionary) -> bool:
	if not s.sk.get("Fresh Orders") or s.freshWave == s.wave or s.over or not s.hand:
		return false
	s.freshWave = s.wave
	var n: float = s.hand.size()
	s.deck = Piles.shuffle(s, s.deck + s.hand.map(func(c): return J.mix([c, { "disc": 0.0 }])))
	s.hand = []
	for i in ceili(n):
		Piles.draw_one(s)
	return true
