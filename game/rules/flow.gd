class_name Flow
## The clocks of a siege. Once it has begun nothing waits for the player: a crystal fills every few seconds, a card comes every few
## more, enemies keep walking in, and every 20 seconds (a round) the board gives what it gives "every 20s".
##
## `s.wave` counts the rounds. Data and cards count time in rounds too, so a "last" of 3 is 60 seconds; the screen multiplies by
## N.roundS. `s.danger` says how strong enemies are. It rises with those you defeat, never with time.


## The rounds that have passed, with the part of this one: what lasts or waits is measured against it. 1 until the siege begins.
static func now(s: Dictionary) -> float:
	return maxf(1.0, s.wave) + clampf((s.t - s.roundAt) / Num.N.roundS, 0.0, 0.999) if s.begun else 1.0


## Rounds as seconds, for the screen.
static func secs(rounds: float) -> float:
	return rounds * Num.N.roundS


## The seconds until a time that now() counts, whole and never under 0.
static func secs_to(s: Dictionary, at: float) -> float:
	return maxf(0.0, ceilf((at - now(s)) * Num.N.roundS - 0.001))


## The player calls the siege: from here on all clocks run.
static func begin(s: Dictionary) -> bool:
	if s.begun or s.over: return false
	if Imbue.waiting(s): Imbue.auto(s)
	if Piles.building_ahead(s):  # what is left over of a head start's mana counts as Affinity, like all mana over the limit
		s.ahead.draws = 0.0
		var over: float = maxf(0.0, s.mana - s.manaMax)
		s.mana -= over
		Mana.gain_mana(s, over)
	s.begun = true
	s.danger = maxf(1.0, s.danger)
	s.bandAt = s.t
	s.fx.append({ "e": "begin" })
	Ledger.top(s.led, "mx:wave", s.danger)
	round_(s)
	return true


static func tick(s: Dictionary, dt: float) -> void:
	if s.still: return
	_crystals(s, dt)
	_cards(s, dt)
	if s.t >= s.roundAt + Num.N.roundS - 0.001: round_(s)
	due(s)
	Waves.run(s)


# ---------------- crystals and cards ----------------
## Seconds from one crystal to the next, and from one card to the next.
static func crystal_s(s: Dictionary) -> float:
	return Num.N.roundS / maxf(1.0, Num.N.roundS / Num.N.crystalS + s.eff.manaPerWave)


static func card_s(s: Dictionary) -> float:
	return Num.N.roundS / maxf(1.0, Num.N.roundS / Num.N.cardS + s.eff.drawPerWave)


## One crystal at a time. With no room left it becomes Affinity, as all mana does.
static func _crystals(s: Dictionary, dt: float) -> void:
	s.crystal += dt / crystal_s(s)
	if s.crystal < 1.0: return
	s.crystal -= 1.0
	Mana.grow_room(s)
	Mana.gain_mana(s, Omens.crystal(s))
	s.fx.append({ "e": "crystal" })


## With a full hand the card waits until there is room for it.
static func _cards(s: Dictionary, dt: float) -> void:
	s.card = minf(1.0, s.card + dt / card_s(s))
	if s.card < 1.0: return
	if not s.beat: _beat(s)
	if s.hand.size() >= s.handMax: return
	s.card = 0.0
	s.beat = false
	var c = Piles.draw_one(s)
	if c != null: s.fx.append({ "e": "drew", "uid": c.uid })


## What comes with every card, whether there is room for it or not: the swap is ready again, and Veins pay.
static func _beat(s: Dictionary) -> void:
	s.beat = true
	s.swap = true
	Pads.beat(s)


# ---------------- the round ----------------
static func round_(s: Dictionary) -> void:
	s.wave += 1.0
	s.roundAt = s.t
	s.sp.calls += 1.0
	Ledger.top(s.led, "mx:aff", s.aff)
	if s.omen: Omens.called(s)
	Waves.gives(s)
	HeroFights.wave(s)
	Waves.earth_wave(s)
	Waves.on_each_wave(s)
	due(s)


## What was waiting for this moment, or lasted until it.
static func due(s: Dictionary) -> void:
	var at := now(s) + 0.0001
	if s.chain > 0.0 and s.t > s.chainAt + Num.N.roundS: s.chain = 0.0
	if s.ownHedge != null and s.ownHedge.until <= at: s.ownHedge = null
	if s.gauge != null and s.gauge.until <= at: s.gauge = null
	if s.lasting: s.lasting = s.lasting.filter(func(l): return l.until > at)
	if s.fires: s.fires = s.fires.filter(func(f): return f.until > at)
	if s.walk: s.walk = s.walk.filter(func(w): return w.until > s.t)
	if s.patches: s.patches = s.patches.filter(func(p): return p.until > at)
	if s.fallow and at >= s.fallowAt: Waves.fallow(s)
	Waves.hero_back(s, at)
	Waves.sprouts(s, at)
	Board.wake_traps(s, at)


# ---------------- Danger ----------------
## An enemy was defeated. So many of them make one Danger more.
static func felled(s: Dictionary) -> void:
	s.beaten += 1.0
	while s.beaten >= Num.mobs_in(s.danger):
		s.beaten -= Num.mobs_in(s.danger)
		rise(s)


static func rise(s: Dictionary) -> void:
	s.danger += 1.0
	Ledger.note(s.led, "w")
	Ledger.top(s.led, "mx:wave", s.danger)
	if s.fort.hp < s.fort.max * 0.1: Ledger.note(s.led, "low")
	var more := HeadStart.pay_ahead(s)
	s.fx.append({ "e": "danger", "n": s.danger, "xp": more.xp, "sparks": more.sparks })


## How much of the way to the next Danger is done, 0 to 1.
static func part(s: Dictionary) -> float:
	return clampf(s.beaten / Num.mobs_in(maxf(1.0, s.danger)), 0.0, 1.0)
