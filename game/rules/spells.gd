class_name Spells
## Casting a spell, and every word a spell can have.


## Spell damage from the chain (1 = as written on the card).
static func spell_power(s: Dictionary) -> float:
	return 1.0 + Num.N.chain * s.chain


## The chain a spell plays into: the running chain if it is related (same element, or either is Neutral), else 0 (it breaks).
static func chain_for(s: Dictionary, name: String) -> float:
	var el: String = Cards.element_of(name)
	return s.chain if el == "Neutral" or s.chainEl == "Neutral" or Cards.has_el(name, s.chainEl) else 0.0


## How many different cards you have played in this siege.
static func mustered(s: Dictionary) -> float:
	return s.led.keys().filter(func(k): return k.begins_with("pc:")).size()


## A spell's Chosen effect laid over the card.
static func chosen(s: Dictionary, c: Dictionary, fx: Dictionary) -> Dictionary:
	if fx.get("choose") == null: return fx
	var i: float = s.cast.pick.mode if s.cast.pick.get("mode") != null else pick_mode(s, c, fx)
	return J.lay([fx, J.at(fx.choose, i), { "choose": null }])


## The effect of a Choose one card that does the most now (the bot's pick, and the default): hit when many are marked, else the
## search for what you lack.
static func pick_mode(s: Dictionary, c: Dictionary, fx: Dictionary) -> float:
	var best: float = -1.0
	var v: float = 0.0
	var turrets_up: float = s.slots.filter(func(t): return t != null).size()
	var free: bool = Lane.free_pad(s) >= 0.0
	for i in fx.choose.size():
		var m: Dictionary = fx.choose[i]
		var w: float = 0.0
		if m.get("dmg"):
			var n: float = Lane.live(s).filter(func(e): return Hurt.stacks(s, e, "soak" if m.get("soakedOnly") else "burn") > 0.0).size()
			w = 6.0 if n >= 5.0 else n * 0.5
		elif m.get("seek") != null:
			var at: float = -1.0 if Fx.once_used(s, c.name) else Piles.seek_ix(s, m.seek, c.name)
			if at < 0.0: continue
			match m.seek.k:
				"turret": w = 4.0 if free and turrets_up < 4.0 else 2.0
				"fort": w = 3.0 if free else 1.5
				_: w = 2.5
		elif m.get("stoke"):
			var hot: bool = s.hand.any(func(h): return not is_same(h, c) and 2.0 * Piles.cost_of(s, h) <= s.mana - Piles.cost_of(s, c) and Cards.deals_damage(Fx.of(s, h.name)))
			w = 5.0 if not s.stoke and hot else 0.1
		elif m.get("hedge") != null:
			w = 5.0 if s.ownHedge == null and Lane.live(s).filter(func(e): return e.y < 50.0).size() >= 4 else 0.0
		if w > v:
			v = w
			best = i
	return best


## Can this spell do anything now? (Once a wave cards already used, a search that would find nothing, nothing to fuse.)
static func castable(s: Dictionary, c: Dictionary, fx := {}, pick := {}) -> bool:
	if fx.is_empty(): fx = Fx.of(s, c.name)
	if fx.get("once") and Fx.once_used(s, c.name):
		return false
	if fx.get("fuse") != null:
		return (Fusion.valid_parts(s, c, fx, pick.parts) if pick.get("parts") != null else Fusion.auto_parts(s, c, fx)) != null
	if fx.get("seek") != null and fx.get("once"):
		return Piles.seek_ix(s, fx.seek, c.name) >= 0.0
	if fx.get("recall") and fx.get("once"):
		return Piles.recall_ix(s, fx.recall, c.name) >= 0.0
	if fx.get("rot"):
		return s.back.any(func(f): return f != null and Fx.trap_on(f) and not f.get("under") and not Fx.is_monument(s, f.card.name))
	if fx.get("spare") != null:
		return s.hand.any(func(h): return not is_same(h, c) and Fx.is_part(s, h))
	if fx.get("revive") != null:
		return false  # only as a Reflex
	if fx.get("armSooner"):
		return not Lane.forts(s).is_empty()
	if fx.get("vent"):
		return s.slots.any(func(t): return t != null and t.get("sowAt") == null)
	if fx.get("choose") != null and pick.get("mode") != null:
		var m = J.at(fx.choose, pick.mode)
		return m != null and not (m.get("seek") != null and (Fx.once_used(s, c.name) or Piles.seek_ix(s, m.seek, c.name) < 0.0))
	return fx.get("choose") == null or pick_mode(s, c, fx) >= 0.0


## A spell leaves the hand and is cast: with its echoes, the draws of the first and the linked spell, the mana a kill gives back, and
## where the card goes.
static func resolve_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, aim, pick := {}, pad := -1.0) -> void:
	var first: bool = s.firstSpellW != s.wave
	var breaks: bool = s.chain > 0.0 and chain_for(s, c.name) == 0.0
	if not (breaks and HeroFights.keeps_chain(s)): s.chain = chain_for(s, c.name)  # an unrelated spell breaks the Chain (other cards don't)
	var linked: bool = s.chain >= 1.0
	var kills: float = s.kills
	var was := Hurt.source(s, "spell:" + c.name, c.name, 0.0, { "aim": aim, "pick": pick, "pad": pad })
	fx = _delved(s, fx, aim)
	cast_spell(s, c, fx, paid, pow_)
	var what := J.lay([{ "name": c.name, "pow": pow_, "fx": fx, "x": c.get("x", paid), "rips": s.cast.get("rips", 0.0), "imb": c.get("imb") }])
	_cast_again(s, c, fx, paid, pow_, aim, first)
	HeroFights.spell(s, what)
	_rung(s, what, aim)
	Hurt.source(s, "other")
	c.held = 0.0
	if linked and s.chainDrawW != s.wave:  # once a wave
		s.chainDrawW = s.wave
		Piles.draw_one(s)
	if first:
		s.firstSpellW = s.wave
		for k in ceili(Num.N.firstSpellDraw): Piles.draw_one(s)
	if Imbue.has(c, "draw"): Piles.draw_one(s)
	if linked and s.gauge != null and s.gauge.w == s.wave and s.gauge.left > 0.0:  # Pressure Gauge
		s.gauge.left -= 1.0
		Mana.gain_mana(s, 1.0)
	s.chain += 2.0 if fx.get("both") != null else 1.0
	var el := Cards.element_of(c.name)
	if el != "Neutral" or not s.chainEl: s.chainEl = el
	s.fx.append({ "e": "spell", "name": c.name })
	if s.kills > kills: Mana.gain_mana(s, Num.N.spellKillMana)
	if fx.get("guest"): Guests.invite(s, c, fx.guest, aim if aim != null else _landed(s, fx))
	if fx.get("spent"): Piles.burn(s, c)
	else: Piles.to_pile([c], s.hand if Imbue.again(s, c) else s.discard)
	s.spellsCast += 1.0
	s.recent.append(c.name)
	if s.recent.size() > 12: s.recent.pop_front()
	s.cast = was


## Where a spell comes down that nobody aimed: among the enemies, or on the stretch that your turrets cover.
static func _landed(s: Dictionary, fx: Dictionary) -> Dictionary:
	var at = Aim.auto_aim(s, Aim.radius(Cards.area_n(fx), false)) if Cards.area_n(fx) else null
	return at if at != null else Aim.road_spot(s)


## What a spell does with the Affinity it spends now; a fused one for each of its halves.
static func _delved(s: Dictionary, fx: Dictionary, aim) -> Dictionary:
	if fx.get("both") == null: return Frost.delved(s, fx, aim)
	var halves := {}
	for name in fx.both: halves[name] = Frost.delved(s, Fx.of(s, name), aim)
	return fx.merged({ "halves": halves })


## Spell Echo, Echoing Conch and Clockwork Relay cast the first spell of each wave again.
static func _cast_again(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, aim, first: bool) -> void:
	if s.sk.get("Spell Echo") and s.echoWave != s.wave:
		s.echoWave = s.wave
		cast_spell(s, c, fx, paid, pow_)
	if s.eff.echoHalf and s.sp.echoWave != s.wave:
		s.sp.echoWave = s.wave
		cast_spell(s, c, fx, paid, pow_ * s.eff.echoHalf)
	if Imbue.has(c, "echo"): cast_spell(s, c, fx, paid, pow_ * Imbue.ECHO)
	var relay: float = Fx.last_sum(s, "relay") if first and fx.get("field") == null and fx.get("next") == null else 0.0
	if relay: small_cast(s, c.name, relay * (pow_ / Fx.card_pow(s, c.name)), c.uid, true, aim, paid)


## What casting a spell sets off: a Long Echo that waits for an aimed one, Full Circle, and Bell Ropes.
static func _rung(s: Dictionary, what: Dictionary, aim) -> void:
	if what.fx.get("echoNext"): s.echoNext = what.fx.echoNext
	elif s.echoNext and Aim.spell_aim(s, what.name) == "area":
		var at = aim if aim != null else Aim.auto_aim(s, Aim.aim_radius(s, what.name))
		if at != null:
			for k in int(s.echoNext): s.later.append(what.merged({ "t": s.t + 5.0 * (k + 1.0), "at": { "x": at.x, "y": at.y } }))
			s.echoNext = 0.0
	var mend := Fx.last_sum(s, "spellRepair")
	if mend: Hurt.repair(s, mend)
	for t in s.slots:
		if t != null and Fx.equip_has(s, t.equips, "ring"): t.cd = 0.0
	for f in Lane.forts(s):
		if Fx.trap_on(f[0]) and Fx.equip_has(s, f[0].get("gear", []), "ring"):
			f[0].armed = true
			s.trapsArmed = true
	if Fx.equip_has(s, s.hero.get("gear", []), "ring"): s.hero.swing = maxf(s.hero.swing, 5.0)


## The spell in a fused turret, Trap or equip is cast, with all that its card says, but outside the Chain.
static func cast_within(s: Dictionary, name: String, mul: float, uid: float) -> void:
	var c := { "uid": uid, "name": name, "disc": 0.0, "vanish": true }
	var chain: float = s.chain
	var was := Hurt.source(s, "spell:" + name, name)
	var fx := Frost.delved(s, chosen(s, c, Fx.of(s, name)))
	s.chain = 0.0
	cast_spell(s, c, fx, Fx.cost_n(s, name), Fx.card_pow(s, name) * mul)
	if fx.get("echoNext"): s.echoNext = fx.echoNext
	s.chain = chain
	s.cast = was


## Cast a card's spell as a side effect (Clockwork Relay): its own Chain, no Affinity, draws and mana
## rounded down. Without `util` it only lands (see again()).
static func small_cast(s: Dictionary, name: String, mul: float, uid: float, util := true, aim = null, paid = null) -> void:
	var f0 := Fx.of(s, name)
	if f0.get("k") != "spell": return
	if not util: return again(s, J.lay([{ "name": name, "pow": Fx.card_pow(s, name) * mul, "fx": f0, "x": paid }]), uid, aim)
	var c: Dictionary = { "uid": uid, "name": name, "disc": 0.0, "vanish": true }
	if paid != null: c.x = paid
	var chain: float = s.chain
	var was := Hurt.source(s, "spell:" + name, name, 0.0, { "aim": aim })
	var fx: Dictionary = chosen(s, c, f0).duplicate()
	for k in ["fuse", "fallow", "rot", "spare", "once", "discardAfter", "drawIfHits", "spendAff"]: fx.erase(k)
	for k in ["draw", "mana"]: if fx.get(k): fx[k] = floorf(fx[k] * minf(1.0, mul))
	s.chain = 0.0
	cast_spell(s, c, fx, paid if paid != null else Fx.cost_n(s, name), Fx.card_pow(s, name) * mul)
	s.chain = chain
	s.cast = was


## A spell lands once more, as an echo or by a hero or a shot: it hits, stays on the ground and repairs, and does nothing else its card
## says. `what`: its "name", "pow" and "fx", and of the cast it repeats the mana "x", the growth "rips" and the imbue "imb".
static func again(s: Dictionary, what: Dictionary, uid: float, aim = null) -> void:
	var chain: float = s.chain
	var was := Hurt.source(s, "spell:" + what.name, what.name, 0.0, { "aim": aim })
	var from: int = s.fx.size()
	var c := J.lay([{ "uid": uid, "name": what.name, "disc": 0.0, "vanish": true, "x": what.get("x"), "rips": what.get("rips"), "imb": what.get("imb") }])
	s.chain = 0.0
	_cast_spell(s, c, what.fx, what.get("x", Fx.cost_n(s, what.name)), what.pow, true)
	Hurt.lands(s, from)
	s.chain = chain
	s.cast = was


## The power a card is played with: its own, times Stoke, Blaze, the waves it ripened and what a Recall, an imbue or a Fuse gave it.
static func play_pow(s: Dictionary, c: Dictionary, stoke := 1.0, blaze := 1.0) -> float:
	var ripe: float = 1.0 + Num.N.ripePer * c.get("rip", 0.0) if Piles.ripens(s, c) else 1.0
	c.rip = 0.0
	c.pow = Fx.card_pow(s, c.name) * stoke * blaze * ripe * c.get("boost", 1.0) * c.get("fpow", 1.0) * Frost.deep(s, c)
	if not c.get("vanish"): c.erase("boost")
	return c.pow


## Reflex: a card in hand answers its trigger, free. Each card does so once a wave.
static func reflex(s: Dictionary, on: String, pad := -1.0) -> bool:
	var i: float = J.find_ix(s.hand, func(h):
		var f = Fx.of(s, h.name)
		return f.get("k") == "spell" and f.get("reflex") == on and s.onceW.get("reflex:" + h.name) != s.wave
	)
	if i < 0.0:
		return false
	var c = s.hand.pop_at(int(i))
	var fx: Dictionary = Fx.of(s, c.name)
	s.reflexW = s.wave
	s.onceW["reflex:" + c.name] = s.wave
	s.plays += 1.0
	Ledger.note(s.led, "reflex")
	noteplay(s, c.name, "spell", 0.0)
	var was := Hurt.source(s, "other")
	s.fx.append({ "e": "say", "title": Cards.shown(c.name), "text": "Cast for free" })
	c.disc = 0.0
	resolve_spell(s, c, fx, 0.0, play_pow(s, c), null, {}, pad)
	Mana.affinity_for(s, c.name)
	s.cast = was
	return true


## Casts a spell that lasts several waves, or starts its waves over if it is still active.
static func set_lasting(s: Dictionary, name: String, from: float, until: float, uid: float, pow_: float) -> void:
	var l = J.find(s.lasting, func(x): return x.name == name)
	if l != null:
		l.until = maxf(l.until, until)
		l.pow = maxf(l.pow, pow_)
	else:
		s.lasting.append({ "name": name, "from": from, "until": until, "uid": uid, "pow": pow_ })


## Casts a spell: `pow_` is the power it is cast at (card, rank and boosts).
static func cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_ := 1.0) -> void:
	var from: int = s.fx.size()
	_cast_spell(s, c, fx, paid, pow_)
	Hurt.lands(s, from)


## With `lands` it does no more than again() says.
static func _cast_spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, lands := false) -> void:
	if fx.get("both") != null: return _cast_both(s, c, fx, paid, pow_, lands)
	fx = _as_cast(s, c, fx)
	var n: float = Cards.area_n(fx)
	var r: float = s.cast.get("r", Aim.radius(n, Imbue.has(c, "wide")))
	var at = null
	if n:
		at = s.cast.aim if s.cast.aim != null else Aim.auto_aim(s, r)
		if at == null and (fx.get("match") != null or fx.get("line") != null): at = Aim.road_spot(s)
	# Flare Rocket, Landslide rank 3: Burrowing enemies in the circle (or everywhere) come up first
	var one = null
	if fx.get("toughest"): one = Lane.enemy_at(s, s.cast.aim) if s.cast.aim != null else J.at(J.sort(Lane.live(s), func(a, b): return b.hp - a.hp), 0)
	if fx.get("unburrow"):
		for e in Lane.alive(s):
			if Lane.under(s, e) and (fx.get("all") or (at != null and RealmMap.gap(Lane.ep(s, e), at, Num.N.laneWidth) <= r)): Lane.surface(s, e)
	var sp: float = spell_power(s) * pow_ * s.eff.spellDmg
	var targets := _spell_hits(s, c, fx, paid, pow_, sp, at, r, one, lands)
	_stays(s, c, fx, paid, pow_, sp, at, r)
	if lands:
		_repair(s, fx, pow_)
		return
	Frost.cast(s, c, fx, targets)
	if fx.get("stoke"):
		s.stoke = 1.0
		Fire.stoke(s)
	words(s, c, fx, pow_)
	_cast_on_board(s, fx, pow_)
	_cast_on_hand(s, fx)
	_cast_pays(s, c, fx, pow_, targets.size())
	_cast_on_fort(s, c, fx, pow_)
	if fx.get("draw"): _cast_draws(s, fx)
	if fx.get("copy"): _cast_copies(s, fx)
	var oath := Fx.oath(s)
	if fx.get("horn"):
		s.hornUntil = s.t + fx.horn * oath
		s.hornRate = fx.get("hornRate", 1.5)
	if fx.get("gainAff"): Mana.gain_affinity(s, fx.gainAff)


## A fused spell casts its halves, one after the other, on the same circle.
static func _cast_both(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, lands: bool) -> void:
	var whole: Dictionary = s.cast
	var pick: Dictionary = whole.pick
	var r := Aim.radius(Cards.area_n(fx), Imbue.has(c, "wide"))
	for name in fx.both:
		var from: int = s.fx.size()
		s.cast = s.cast.merged({ "src": "spell:" + name, "card": name, "r": r, "pick": pick }, true)
		pick = {}  # what the player chose is for the Base
		_cast_spell(s, J.mix([c, { "name": name }]), fx.get("halves", {}).get(name, Fx.of(s, name)), paid, pow_ / Fx.card_pow(s, c.name) * Fx.card_pow(s, name), lands)
		Hurt.lands(s, from)
	whole.rips = s.cast.get("rips", 0.0)
	s.cast = whole


## What stays where a spell landed: a match or a line of fire that waits, and what rains on.
static func _stays(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, sp: float, at, r: float) -> void:
	var oath := Fx.oath(s)
	var n := Cards.area_n(fx)
	if fx.get("match") != null and at != null:
		var lit: Dictionary = fx["match"]
		s.matches.append({ "x": at.x, "y": at.y, "r": r, "w": s.wave, "dmg": lit.dmg, "per": lit.per, "at": lit.at, "pow": sp, "name": c.name })
	if fx.get("line") != null and at != null: s.fires.append({ "y": at.y, "w": Lane.own_wave(s), "on": Fx.pow_on(fx.line, pow_), "uid": c.uid })
	# an aimed damage spell keeps hitting its circle for N.lingerS seconds at N.linger of its hit a second
	if fx.get("dmg") and at != null and fx.get("rain") == null:
		s.rains.append({ "name": c.name, "pow": sp, "until": s.t + Num.N.lingerS * oath, "dps": fx.dmg * Num.N.linger, "front": n, "at": at, "r": r })
	if fx.get("rain") != null:
		var rain: Dictionary = fx.rain
		var on = null
		var wide = null
		if rain.get("front"):
			on = at if at != null else { "x": 0.5, "y": 30.0 }
			wide = r
		s.rains.append({ "name": c.name, "pow": sp, "until": s.t + rain.s * oath * (c.get("x", paid) if rain.get("perMana") else 1.0),
			"dps": rain.dps, "front": rain.get("front"), "soak": rain.get("soak"), "at": on, "r": wide })


## The card's effect with the numbers it has at this moment: the Chosen one, damage that counts something, the element's status.
static func _as_cast(s: Dictionary, c: Dictionary, fx: Dictionary) -> Dictionary:
	if fx.get("choose") != null: fx = chosen(s, c, fx)
	fx = fx.duplicate()
	if fx.get("perCast"): fx.dmg = fx.get("dmg", 0.0) + fx.perCast * s.spellsCast  # Ember Count
	if fx.get("perGrow"):  # Harvest Moon
		var grown := 0.0
		for t in s.slots: if t != null: grown += t.get("grow", 0.0)
		fx.dmg = fx.perGrow * grown
	if fx.get("muster"): fx.dmg = fx.muster * mustered(s)  # Grand Muster
	if fx.get("elOn"):  # Counterweight
		var st = { "Water": "soak", "Fire": "burn", "Earth": "thorns" }.get(s.affEl)
		if st: fx.on = J.mix([fx.get("on"), { st: fx.elOn }])
	return fx


## Who a spell hits, and the hits. Returns the enemies.
static func _spell_hits(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float, pow_: float, sp: float, at, r: float, one, lands: bool) -> Array:
	var targets := []
	if fx.get("all"): targets = Lane.live(s)
	elif Cards.area_n(fx) and fx.get("rain") == null: targets = Lane.in_area(s, at, r) if at != null else []
	elif one != null: targets = [one]
	elif fx.get("nearWalls"): targets = Lane.live(s).filter(func(e): return e.y < Num.N.nearWalls)
	if at != null and fx.get("rain") == null: s.fx.append({ "e": "aim", "x": at.x, "y": at.y, "r": r, "name": c.name })
	var in_circle: float = targets.size()  # Focus counts the circle only
	if fx.get("everyone"): targets += Lane.live(s).filter(func(e): return not J.has(targets, e))  # Flame Wave, Glass Volley rank 3
	if fx.get("twoToughest") and one != null:  # Firebolt rank 3
		targets.append_array(J.slice(J.sort(Lane.live(s).filter(func(e): return not is_same(e, one)), func(a, b): return b.hp - a.hp), 0.0, 1.0))
	Ledger.top(s.led, "mx:aoe", targets.size())
	if fx.get("burningOnly"): targets = targets.filter(func(e): return Hurt.stacks(s, e, "burn") > 0.0)
	if fx.get("soakedOnly"): targets = targets.filter(func(e): return Hurt.stacks(s, e, "soak") > 0.0)
	# Focus: a spell with fewer enemies in its circle than its N puts the missing hits on the front one
	var focus: float = maxf(1.0, fx.front - in_circle + 1.0) if fx.get("front") and in_circle else 1.0
	# Ripe Reckoning: damage for every Ripen stack on the cards in hand, which then lose it (rank 3: keep half)
	var rips: float = c.get("rips", 0.0)
	if fx.get("perRip") and not c.has("rips"):
		for h in s.hand:
			rips += h.get("rip", 0.0)
			if not lands: h.rip = floorf(h.get("rip", 0.0) * fx.keepRip) if fx.get("keepRip") else 0.0
		s.cast.rips = rips
	if targets: s.fx.append({ "e": "cast", "name": c.name, "ids": targets.map(func(e): return e.id) })
	for e in targets:
		var here: float = focus if is_same(e, targets[0]) else 1.0
		if fx.get("dmg"):
			var d: float = fx.dmg * fx.get("dmgX", 1.0) + fx.get("perOther", 0.0) * (in_circle - 1.0)
			if fx.get("perStack") != null: d += fx.perStack.dmg * Hurt.stacks(s, e, fx.perStack.st)
			if fx.get("vsSoaked") and Hurt.stacks(s, e, "soak") > 0.0: d *= fx.vsSoaked
			Hurt.damage(s, e, d * sp * here)
		if fx.get("allIn"): Hurt.damage(s, e, fx.allIn * c.get("x", paid) * sp * here)  # the mana it was played with
		if fx.get("vsBurning") and Hurt.stacks(s, e, "burn") > 0.0: Hurt.damage(s, e, fx.vsBurning * sp)
		if fx.get("perAff"): Hurt.damage(s, e, fx.perAff * s.aff * sp * here)
		if fx.get("perRip") and rips: Hurt.damage(s, e, fx.perRip * rips * sp * here)
		if fx.get("shardKill") and e.get("shard") and not e.dead:
			e.hp = 0.0
			Hurt.kill(s, e)
		if fx.get("on") != null: Hurt.apply_on(s, e, Fx.pow_on(fx.on, pow_), c.uid, Num.N.spellStatusS * Fx.oath(s))  # spells' statuses last longer than turrets'
	return targets


## Mend the Hedge (turrets), Overgrowth (turrets and Traps): repaired or grown at once, and those without Grows gain it.
static func _cast_on_board(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("towerRepair"):
		for t in s.slots: if t != null: t.hp = minf(t.max, t.hp + t.max * fx.towerRepair * pow_)
	if not fx.get("growAll"): return
	for t in s.slots:
		if t != null and t.get("sowAt") == null:
			t.grows = true
			Board.grow_tower(s, t, fx.growAll)
	if fx.get("towerRepair"): return
	for f in s.back:
		if f != null and not Fx.is_monument(s, f.card.name):
			f.grows = true
			f.grow = f.get("grow", 0.0) + fx.growAll


static func _cast_on_hand(s: Dictionary, fx: Dictionary) -> void:
	if fx.get("ripenHand"):  # Patience
		for h in s.hand:
			h.ripen = true
			h.rip = h.get("rip", 0.0) + fx.ripenHand
	if fx.get("fallow"):  # Fallow Field
		s.fallow = s.hand.size() + fx.fallow
		Piles.to_pile(s.hand, s.discard)
		s.hand = []


## Mana, discounts and what else a spell gives you to play with.
static func _cast_pays(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float, hits: int) -> void:
	# Kindling: past max, up to N.manaOver
	if fx.get("mana"): s.mana = maxf(s.mana, minf(s.manaMax + Num.N.manaOver, s.mana + J.rnd(fx.mana * pow_)))
	if fx.get("fuelPyre"): s.fuel += fx.get("fuelN", 1.0)
	# Scorching Sun rank 3
	if fx.get("arrive") != null: s.walk.append({ "from": 0.0, "to": 1e9, "until": s.t + fx.arrive.s, "on": Fx.pow_on(fx.arrive.on, pow_), "uid": c.uid })
	if fx.get("tinker"): tinker(s)
	if fx.get("spendAff"): Frost.spend(s, s.aff - fx.get("leaveAff", 0.0))
	if fx.get("drawIfHits") and hits >= fx.drawIfHits: Piles.draw_one(s)
	if fx.get("discountRand"): for k in ceili(fx.get("discountN", 1.0)): Piles.discount_rand(s)
	if fx.get("nextDisc"):
		s.nextDisc += fx.nextDisc
		if fx.get("nextDiscCards"): s.nextDiscLeft = maxf(s.nextDiscLeft, fx.nextDiscCards)


static func _cast_on_fort(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("toll"):  # Paid in Full: never the last of the fortress
		s.fort.hp = maxf(1.0, s.fort.hp - s.fort.max * fx.toll)
		s.onceW[c.name] = s.wave
	if fx.get("heroHeal") and s.hero.on:
		HeroFights.heal(s)
		if s.hero.out > 0.0:
			s.hero.out = 0.0
			s.hero.homeUntil = -1.0
			s.fx.append({ "e": "hero", "what": "back" })
	if fx.get("swellOnPlay"): Mana.swell(s)
	_repair(s, fx, pow_)


static func _repair(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if not fx.get("repair"): return
	var dragged: float = Lane.live(s).filter(func(e): return Hurt.stacks(s, e, "drag") > 0.0).size()
	Hurt.repair(s, (fx.repair + fx.get("repairPerDrag", 0.0) * dragged) * pow_, fx.get("repairShield", false))


static func _cast_draws(s: Dictionary, fx: Dictionary) -> void:
	for i in ceili(fx.draw):
		var d = Piles.draw_one(s)
		if d == null: continue
		if fx.get("waterDrawDisc") and Cards.is_water(d.name): d.disc += 1.0
		if fx.get("blazeDraw"): d.blaze = true
		if i == 0 and fx.get("ripFirst"):
			d.ripen = true
			d.rip = d.get("rip", 0.0) + 1.0
	for i in ceili(fx.get("discardAfter", 0.0)):
		if not s.hand: break
		var cheapest := 0
		for j in s.hand.size(): if Piles.cost_of(s, s.hand[j]) < Piles.cost_of(s, s.hand[cheapest]): cheapest = j
		Piles.to_pile([s.hand.pop_at(cheapest)], s.discard)


## Shuffles copies of the dearest card in hand into the deck.
static func _cast_copies(s: Dictionary, fx: Dictionary) -> void:
	var best = null
	for h in s.hand:
		if h.get("vanish") or not (fx.copy == "any" or Cards.is_water(h.name)): continue
		if best == null or (9.0 if Fx.is_x(h) else Piles.cost_of(s, h)) > Piles.cost_of(s, best): best = h
	if best == null: return
	for k in ceili(fx.get("copyN", 1.0)):
		var twin := Fx.inst(s, best.name)
		if fx.get("copyDisc"): twin.pdisc = fx.copyDisc
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), twin)


## The words that do more than hit: lasting spells, searches, Traps, Vent, Hedge, Fuse.
static func words(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("field") != null:
		set_lasting(s, c.name, Lane.own_wave(s), Lane.own_wave(s) + fx.get("fieldW", Num.N.fieldWaves) - 1.0, c.uid, pow_)
		Ledger.note(s.led, "field")
	if fx.get("next") != null: set_lasting(s, c.name, s.wave + 1.0, s.wave + fx.next.waves, c.uid, pow_)
	if fx.get("shield"): s.fort.shield = maxf(s.fort.shield, s.fort.max * fx.shield * pow_)
	if fx.get("seek") != null and not Fx.once_used(s, c.name): _seek(s, c, fx)
	if fx.get("recall") and not Fx.once_used(s, c.name): _recall(s, c, fx)
	if fx.get("dig"): _dig(s, fx)
	_word_traps(s, c, fx)
	if fx.get("vent"): _vent(s, c, fx, pow_)
	if fx.get("hedge") != null:
		var hp: float = Num.N.towerHp0 * Num.N.hedgeOwn * Fx.hp_scale(s) * s.eff.towerHp * fx.hedge.hp * pow_
		s.ownHedge = { "y": Num.N.hedgeY, "hp": hp, "max": hp, "thorns": J.rnd(fx.hedge.thorns * pow_), "uid": c.uid }
	if fx.get("rot") and not Fx.once_used(s, c.name): _rot(s, c, fx)
	if fx.get("revive") != null and J.at(s.slots, s.cast.pad) != null:  # Root and Branch
		var t: Dictionary = s.slots[s.cast.pad]
		if fx.revive.grow:
			t.grows = true
			Board.grow_tower(s, t, fx.revive.grow)
		t.hp = t.max * minf(1.0, fx.revive.hp * pow_)
	if fx.get("spare") != null and not Fx.once_used(s, c.name): _spare(s, c, fx)
	if fx.get("gauge"):
		s.gauge = { "w": s.wave, "left": fx.gauge }
		s.onceW[c.name] = s.wave
	if fx.get("fuse") != null and not Fx.once_used(s, c.name):
		s.onceW[c.name] = s.wave
		Fusion.fuse(s, c, fx)


## Seek: the best card of a kind comes from the deck, which is shuffled then.
static func _seek(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var d = Piles.take(s, s.deck, Piles.seek_ix(s, fx.seek, c.name))
	if d == null: return
	if fx.get("seekDisc"): d.disc += fx.seekDisc
	if fx.get("seekRip"):
		d.ripen = true
		d.rip = d.get("rip", 0.0) + fx.seekRip
	s.onceW[c.name] = s.wave
	Piles.shuffle(s, s.deck)


static func _recall(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var d = Piles.take(s, s.discard, Piles.recall_ix(s, fx.recall, c.name))
	if d == null: return
	s.onceW[c.name] = s.wave
	if fx.get("recallDisc"): d.disc += fx.recallDisc
	if fx.get("recallPow"): d.boost = fx.recallPow
	if fx.get("recallGrow"):
		d.grow0 = d.get("grow0", 0.0) + fx.recallGrow
		d.grows0 = true


static func _dig(s: Dictionary, fx: Dictionary) -> void:
	var top: Array = J.splice(s.deck, maxf(0.0, s.deck.size() - fx.dig), s.deck.size(), [])
	if not top: return
	var worth := func(x): return Fx.cost_n(s, x.name) if Piles.cost_of(s, x) <= s.manaMax else 0.0
	var best := 0
	for i in top.size(): if worth.call(top[i]) > worth.call(top[best]): best = i
	var found: Dictionary = top.pop_at(best)
	s.deck = top + s.deck
	s.deck.append(found)
	var got = Piles.take(s, s.deck, s.deck.size() - 1.0)
	if got != null and fx.get("digDisc"): got.disc += fx.digDisc


static func _word_traps(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	if fx.get("armSooner"):
		for pair in Lane.forts(s):
			var f: Dictionary = pair[0]
			if Fx.trap_on(f): continue
			f.armAt = f.get("armAt", s.wave + 1.0) - fx.armSooner
			if s.wave >= f.armAt and is_same(s.back[pair[1]], f): Board.activate(s, f, pair[1], "the sluice opened")
	if fx.get("lastMore"):  # False Floor
		s.onceW[c.name] = s.wave
		for pair in Lane.forts(s): if Fx.trap_on(pair[0]) and not Fx.is_monument(s, pair[0].card.name): pair[0].left += fx.lastMore
	if fx.get("reburst"):  # Sluice Order: Burst Traps go off again at once
		s.trapsArmed = true
		for pair in Lane.forts(s): if Fx.trap_on(pair[0]): pair[0].armed = true


## Vent: the turret nearest the drop (or the strongest one) runs hot at once and burns the enemies in its range.
static func _vent(s: Dictionary, c: Dictionary, fx: Dictionary, pow_: float) -> void:
	var pad: float = s.cast.pad
	if pad < 0.0 and s.cast.aim != null:
		var least := 1e9
		for j in s.slots.size():
			if s.slots[j] == null or s.slots[j].get("sowAt") != null: continue
			var d: float = RealmMap.gap(Lane.pad_at(s, j), s.cast.aim, Num.N.laneWidth)
			if d < least:
				least = d
				pad = j
	if pad < 0.0:
		var most := -1.0
		for j in s.slots.size():
			var t = s.slots[j]
			if t == null or t.get("sowAt") != null: continue
			var d: float = Turrets.tower_dps(s, j) * (1.0 - t.get("heat", 0.0) / 2.0)
			if d > most:
				most = d
				pad = j
	var hot = J.at(s.slots, pad)
	if hot == null: return
	hot.heats = true
	hot.heat = 1.0
	hot.hot = 0.0
	hot.coolW = s.wave
	for e in Lane.live(s):
		if RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, pad), Num.N.laneWidth) <= Reach.reach_t(s, hot): Hurt.apply(s, e, "burn", J.rnd(fx.vent * pow_), c.uid, Num.N.spellStatusS)


## Rot: the Trap that pays most is dug up for its waves in mana.
static func _rot(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var best := -1
	var most := -1.0
	for i in s.back.size():
		var f = s.back[i]
		if f == null or not Fx.trap_on(f) or f.get("under") or Fx.is_monument(s, f.card.name): continue
		var w: float = minf(f.left, fx.rot) - f.left / 100.0
		if w > most:
			most = w
			best = i
	if best < 0: return
	var dug: Dictionary = s.back[best]
	s.onceW[c.name] = s.wave
	var mana: float = minf(J.rnd(dug.left), fx.rot)
	dug.card.lost = true
	Board.clear_fort(s, best)
	Mana.gain_mana(s, mana)


## Spare Parts: the cheapest turret or equip in hand (rather one you hold twice) goes, for cards and mana.
static func _spare(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var best := -1
	var least := 1e9
	for i in s.hand.size():
		var h: Dictionary = s.hand[i]
		if not Fx.is_part(s, h): continue
		var w: float = Fx.cost_n(s, h.name) - (2.0 if s.hand.filter(func(x): return x.name == h.name).size() > 1 else 0.0)
		if w < least:
			least = w
			best = i
	if best < 0: return
	s.onceW[c.name] = s.wave
	var d: Dictionary = s.hand.pop_at(best)
	Piles.to_pile([d], s.discard)
	if fx.spare.get("mana"): Mana.gain_mana(s, fx.spare.mana)
	for k in ceili(fx.spare.draw): Piles.draw_one(s)


## Tinker's Bench: move an equip from the weakest equipped turret to the strongest turret.
static func tinker(s: Dictionary) -> void:
	var ts: Array = s.slots.filter(func(t): return t != null and t.get("sowAt") == null)
	if ts.size() < 2: return
	var strength := func(t):
		var fx := Fx.of(s, t.card.name)
		return (fx.dmg * fx.sps + fx.get("allIn", 0.0) * t.card.get("x", 0.0)) * Fx.lvl_mult(s, t.lvl) * t.card.get("pow", 1.0) if fx.get("k") == "turret" else 0.0
	J.sort(ts, func(a, b): return strength.call(b) - strength.call(a))
	for k in range(ts.size() - 1, 0, -1):
		var loose := Board.loose(ts[k].equips)
		if loose: return Board.hand_over(s, ts[k], ts[0], loose[-1])


## Phoenix Rite rank 3: once a siege, when the fortress would fall, it casts itself from the deck or discard pile.
static func rise(s: Dictionary) -> bool:
	if s.risen:
		return false
	for pile in [s.deck, s.discard]:
		var i: float = J.find_ix(pile, func(c): return Fx.of(s, c.name).get("phoenix"))
		if i < 0.0:
			continue
		var c: Dictionary = pile.pop_at(int(i))
		s.risen = true
		s.fort.hp = 0.0
		c.disc = 0.0
		s.fx.append({ "e": "say", "title": Cards.shown(c.name), "text": "The fortress rises again!" })
		noteplay(s, c.name, "spell", 0.0)
		resolve_spell(s, c, Fx.of(s, c.name), 0.0, play_pow(s, c), null)
		return s.fort.hp > 0.0
	return false


static func noteplay(s: Dictionary, name: String, k: String, paid: float) -> void:
	var led: Dictionary = s.led
	Ledger.note(led, "p")
	Ledger.note(led, "p:" + { "turret": "t", "equip": "e", "spell": "s" }.get(k, "f"))
	Ledger.note(led, "p:" + Cards.element_of(name).to_lower())
	if not Fused.is_fused(name):
		Ledger.note(led, "pc:" + name)  # the Chronicle counts printed cards
	if Fx.costs_x(name):
		Ledger.top(led, "mx:allin", paid)
