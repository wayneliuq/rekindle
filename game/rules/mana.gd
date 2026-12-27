class_name Mana
## Mana and Affinity: gaining them, and what spills over.

static var harvesting := false  ## Early Harvest's mana may overflow into another Harvest; that one only counts
static var swelling := false  ## a Cistern's mana may overflow into another Swell; that one doesn't refill the Cistern


## Gain mana; anything past max turns into Affinity, 1 to 1.
static func gain_mana(s: Dictionary, n: float) -> void:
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
			add += fx.vault * f.lvl
	s.manaMax = (s.manaBase + add) * Omens.purse(s)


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
		s.aff = floorf(s.aff * Frost.kept(s))
		s.spent = 0.0
	s.affEl = el


## Playing an element's card: +1 Affinity (a card of two elements counts as the one you are on, so it never wipes Affinity).
static func affinity_for(s: Dictionary, name: String) -> void:
	var el: String = s.affEl if s.affEl and Cards.has_el(name, s.affEl) else Cards.element_of(name)
	if Cards.AFF_ELEMENTS.has(el):
		set_element(s, el)
		gain_affinity(s, 1.0)


## Affinity between the element's perks: 10, or 8 for Fire's Blaze with Twin Flames.
static func perk_every(s: Dictionary) -> float:
	var moon := _moon(s)
	if moon: return moon
	return 8.0 if s.affEl == "Fire" and s.sk.get("Twin Flames") else Num.N.swellEvery


## The Affinity between Swells under your best Moonwheel, or 0.
static func _moon(s: Dictionary) -> float:
	if s.affEl != "Water": return 0.0
	var best := 0.0
	for p in Lane.forts(s):
		var moon = Fx.of(s, p[0].card.name).get("moon")
		if moon and Fx.trap_on(p[0]):
			var every := maxf(5.0, moon - (p[0].lvl - 1.0))
			best = minf(best, every) if best else every
	return best


## The element's perk fires every perkEvery Affinity: Water's Swell, Fire's Blaze.
static func gain_affinity(s: Dictionary, n: float) -> void:
	var every: float = perk_every(s)
	var before: float = floorf(Frost.earned(s) / every)
	s.aff += n
	if _moon(s): s.tide += n
	s.affMax = maxf(s.affMax, s.aff)
	var perks: float = floorf(Frost.earned(s) / every) - before
	for i in int(perks):
		for k in ceili(s.eff.affDraw):
			if s.hand.size() < s.handMax:
				Piles.draw_one(s)  # Stormglass (heirloom), never past the hand limit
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
	Piles.draw_one(s)
	cistern_pay(s)
	harvesting = false


## Cistern: when your element's bonus triggers (Swell, Blaze or Early Harvest), +2 mana.
static func cistern_pay(s: Dictionary) -> void:
	if swelling: return
	swelling = true
	for pair in Lane.forts(s):
		var f: Dictionary = pair[0]
		var fx := Fx.of(s, f.card.name)
		if Fx.trap_on(f) and fx.get("cistern"):
			# +1 a level, not ×level: that paid enough for a loop
			gain_mana(s, fx.get("cisternMana", 1.0) + f.lvl - 1.0)
			if fx.get("cisternDraw"):
				Piles.draw_one(s)
	swelling = false


static func swell(s: Dictionary) -> void:
	s.swells += 1.0
	Ledger.note(s.led, "perk")
	s.fx.append({ "e": "swell", "n": s.swells })
	for h in s.hand: h.disc += 1.0
	# under a Moonwheel a Cistern still pays once every 10 Affinity, so cards never pay for themselves
	if not _moon(s): cistern_pay(s)
	elif s.tide >= Num.N.swellEvery:
		s.tide -= Num.N.swellEvery
		cistern_pay(s)
	for f in Lane.forts(s):
		var wash = Fx.of(s, f[0].card.name).get("swellOn")
		if wash and Fx.trap_on(f[0]): for e in Lane.live(s): Hurt.apply_on(s, e, wash, f[0].uid)
		if Fx.of(s, f[0].card.name).get("moon"): f[0].t -= 1.0  # seen at work
	for p in Lane.turrets(s):
		var tu: Dictionary = p[0]
		var fx := Fx.of(s, tu.card.name)
		if not fx.get("fountain"): continue
		for e in Lane.live(s):
			Hurt.damage(s, e, Num.N.fountainDmg * s.aff * fx.get("fountainN", 1.0))
			if fx.get("fountainOn") != null: Hurt.apply_on(s, e, fx.fountainOn, tu.uid)
