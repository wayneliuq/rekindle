class_name Mana
## Mana and Affinity: gaining them, and what spills over.

static var harvesting := false  ## Early Harvest's mana may overflow into another Harvest; that one only counts
static var swelling := false  ## a Cistern's mana may overflow into another Swell; that one doesn't refill the Cistern


## Gain mana; anything past max turns into Affinity, 1 to 1.
static func gain_mana(s: Dictionary, n: float) -> void:
	if Runes.in_debt(s): return
	var room: float = maxf(0.0, s.manaMax - s.mana)
	var add: float = minf(room, n)
	s.mana += add
	if n <= add: return
	gain_affinity(s, n - add)
	if s.sk.get("Overflow"): overflow_volley(s, n - add)


## Overflow (skill): mana past max also fires a volley across the front: 40 damage per point at the front 5.
static func overflow_volley(s: Dictionary, n: float) -> void:
	var was := Hurt.source(s, "skill")
	for e in Lane.front(s, 5.0):
		Hurt.damage(s, e, 40.0 * n)
	s.cast = was


## Back-row cards that change the board's numbers (Ember Vault: max mana).
static func forts_changed(s: Dictionary) -> void:
	var add: float = 0.0
	for pair in Lane.forts(s):
		var f = pair[0]
		var fx = Fx.of(s, f.card.name)
		if Fx.trap_on(f) and fx.get("k") == "fort" and fx.get("vault"):
			add += fx.vault * f.lvl * Runes.solo(s, f.card)
	var own: float = s.manaBase + s.room + Pads.springs(s)
	s.manaMax = (minf(own, maxf(Num.N.manaCap, s.manaBase)) + add) * Omens.purse(s)


## Room for one more crystal every N.roomS seconds.
static func grow_room(s: Dictionary) -> void:
	var now := floorf((s.t + (s.ahead.to * Num.N.aheadS if s.ahead != null else 0.0)) / Num.N.roomS)
	if now <= s.room: return
	s.room = now
	forts_changed(s)


## Playing a card of another element switches the primary element: its Affinity starts again from 0 (Twin Crowns keeps both).
static func set_element(s: Dictionary, el: String) -> void:
	if s.affEl == el:
		return
	if not s.affEl:
		s.affEl = el
		return
	if s.sk.get("Twin Crowns"):
		var keep: float = s.aff
		s.aff = s.affOther
		s.affOther = keep
		var spent: float = s.spent
		s.spent = s.spentOther
		s.spentOther = spent
	else:
		s.aff = 0.0
		s.spent = 0.0
	s.affEl = el


## Playing an element's card: +1 Affinity (a card of two elements counts as the one you are on, so it never wipes Affinity).
static func affinity_for(s: Dictionary, c: Dictionary) -> void:
	var el: String = s.affEl if s.affEl and Runes.has_el(s, c, s.affEl) else Runes.element(s, c)
	if Cards.AFF_ELEMENTS.has(el):
		var more := Frost.other_gives(s) if s.affEl and el != s.affEl else 0.0
		if more: return gain_affinity(s, more)  # Ice House: you stay on your element
		set_element(s, el)
		gain_affinity(s, 1.0)


## Affinity between the element's perks: 10, or 8 for Fire's Blaze with Twin Flames.
static func perk_every(s: Dictionary) -> float:
	return (8.0 if s.affEl == "Fire" and s.sk.get("Twin Flames") else Num.N.swellEvery) * Deals.times(s, "dealThirst")


## The element's perk fires every perkEvery Affinity: Water's Swell, Fire's Blaze.
static func gain_affinity(s: Dictionary, n: float) -> void:
	var every: float = perk_every(s)
	var before: float = floorf(Frost.earned(s) / every)
	s.aff = minf(s.aff + n, maxf(s.aff, Deals.aff_most(s)))
	s.affMax = maxf(s.affMax, s.aff)
	var perks: float = floorf(Frost.earned(s) / every) - before
	for i in int(perks):
		for k in ceili(s.eff.affDraw): Piles.draw(s)  # Stormglass (heirloom)
	var el: String = s.affEl
	for i in int(perks):
		match el:
			"Fire": blaze(s)
			"Earth": harvest(s)
			_: swell(s)


static func blaze(s: Dictionary) -> void:
	s.blazes += 1.0
	Ledger.note(s.led, "perk")
	s.blaze = minf(s.blaze + 1.0, 3.0)
	s.fx.append({ "e": "blaze", "n": s.blazes })
	cistern_pay(s)


static func harvest(s: Dictionary) -> void:
	s.fx.append({ "e": "harvest" })
	Ledger.note(s.led, "harvest")
	if harvesting:
		return
	harvesting = true
	gain_mana(s, Num.N.harvestMana)
	Piles.draw(s)
	cistern_pay(s)
	harvesting = false


## Cistern: when your element's bonus triggers (Swell, Blaze or Early Harvest), +2 mana.
static func cistern_pay(s: Dictionary) -> void:
	if swelling: return
	if s.t < s.cisternAt: return
	swelling = true
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		var fx := Fx.of(s, f.card.name)
		if Fx.trap_on(f) and fx.get("cistern"):
			# once in a round, and little more with each level: else Surges pay for the next Surge
			var gives := cistern_gives(s, f, fx)
			s.cisternAt = s.t + Num.N.roundS
			if fx.get("dealPast"): s.mana += gives
			elif not fx.get("dealTears") or s.fort.hp < s.fort.max: gain_mana(s, gives)
			if fx.get("cisternDraw"):
				Piles.draw(s)
	swelling = false


static func cistern_gives(s: Dictionary, f: Dictionary, fx: Dictionary) -> float:
	return (fx.get("cisternMana", 1.0) + Num.N.cisternLevel * (f.lvl - 1.0)) * Runes.solo(s, f.card)


static func swell(s: Dictionary) -> void:
	s.swells += 1.0
	Ledger.note(s.led, "perk")
	s.fx.append({ "e": "swell", "n": s.swells })
	Piles.discount_max(s, 1.0)
	cistern_pay(s)
	for f in Lane.forts(s):
		var wash = Fx.of(s, f[0].card.name).get("swellOn")
		if wash and Fx.trap_on(f[0]): Epic.wash(s, f[0], wash)
	for p in Lane.turrets(s):
		var tu: Dictionary = p[0]
		var fx := Fx.of(s, tu.card.name)
		if not fx.get("fountain"): continue
		var saved := Deals.surge_x(tu, fx)
		for e in Lane.live(s):
			Hurt.damage(s, e, saved * Num.N.fountainDmg * Epic.aff(fx, s.aff))
			if fx.get("fountainOn") != null: Hurt.apply_on(s, e, fx.fountainOn, tu.uid)
