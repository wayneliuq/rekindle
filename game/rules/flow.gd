class_name Flow
## The clocks of a siege. Once it has begun nothing waits for the player: a crystal fills every few seconds, a card comes every few
## more, enemies keep walking in, and every 20 seconds (a round) the board gives what it gives "every 20s".
##
## `s.wave` counts the rounds. Data and cards count time in rounds too, so a "last" of 3 is 60 seconds; the screen multiplies by
## N.roundS. `s.danger` says how strong enemies are. It rises with
## time (N.riseS), and the player never sees it: the screen counts the seconds survived (`lived`) and those until the next elite or boss.


## The rounds that have passed, with the part of this one: what lasts or waits is measured against it. 1 until the siege begins.
static func now(s: Dictionary) -> float:
	return maxf(1.0, s.wave) + clampf((s.t - s.roundAt) / Num.N.roundS, 0.0, 0.999) if s.begun else 1.0


## Rounds as seconds, for the screen.
static func secs(rounds: float) -> float:
	return rounds * Num.N.roundS


## The seconds until a time that now() counts, whole and never under 0.
static func secs_to(s: Dictionary, at: float) -> float:
	return maxf(0.0, ceilf((at - now(s)) * Num.N.roundS - 0.001))


## The seconds this castle has survived. Those a head start skipped count too.
static func lived(s: Dictionary) -> float:
	return s.lived0 + s.t - s.beganAt + s.hurried if s.begun else 0.0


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
	s.beganAt = s.t
	s.roseAt = s.t + s.hurried
	s.nearAt = s.t
	s.midAt = s.t
	s.comesAt = s.t + Num.N.bigS
	s.fx.append({ "e": "begin" })
	round_(s)
	return true


static func tick(s: Dictionary, dt: float) -> void:
	if s.still: return
	_crystals(s, dt)
	_cards(s, dt)
	if s.t >= s.roundAt + Num.N.roundS - 0.001: round_(s)
	due(s)
	_hurry(s, dt)
	if s.t + s.hurried >= s.roseAt + Num.of_realm("riseS", s.realm) - 0.001:
		s.roseAt = s.t + s.hurried
		rise(s)
	Waves.run(s)


## The siege's clock runs faster and faster while nothing threatens the castle: no enemy past the middle of the road for N.calmMidS and none
## past its first quarter for N.calmNearS. The first who comes that far puts it back to normal. Time gained that way counts as survived.
static func _hurry(s: Dictionary, dt: float) -> void:
	for e in Lane.alive(s):
		if e.y < Num.N.calmNear: s.nearAt = s.t
		if e.y < Num.N.calmMid: s.midAt = s.t
	if s.t < Num.N.calmFrom or s.t - s.nearAt < Num.N.calmNearS or s.t - s.midAt < Num.N.calmMidS: s.haste = 1.0
	else: s.haste = minf(Num.N.hasteMost, s.haste * (1.0 + Num.N.hasteUp * dt))
	s.hurried += (s.haste - 1.0) * dt


# ---------------- crystals and cards ----------------
## Seconds from one crystal to the next, and from one card to the next.
static func crystal_s(s: Dictionary) -> float:
	var faster := 1.0
	for p in Lane.forts(s): if Fx.trap_on(p[0]): faster += fills(s, p[0])
	return Num.N.roundS / maxf(1.0, Num.N.roundS / Num.N.crystalS + s.eff.manaPerWave) / faster


## How many crystals fill in a second, with what a bargain makes of it.
static func crystals(s: Dictionary) -> float:
	return Deals.times(s, "dealFill") / crystal_s(s)


## Ember Vault: how much faster crystals fill.
static func fills(s: Dictionary, f: Dictionary) -> float:
	var own: float = Fx.of(s, f.card.name).get("fillFaster", 0.0)
	return (own + Num.N.vaultLevel * (f.lvl - 1.0)) * Runes.solo(s, f.card) if own else 0.0


static func card_s(s: Dictionary) -> float:
	return Num.N.roundS / maxf(1.0, Num.N.roundS / Num.N.cardS + s.eff.drawPerWave)


## One crystal at a time. With no room left it becomes Affinity, as all mana does.
static func _crystals(s: Dictionary, dt: float) -> void:
	s.crystal += dt * crystals(s)
	if s.crystal < 1.0: return
	s.crystal -= 1.0
	Mana.grow_room(s)
	Mana.gain_mana(s, Omens.crystal(s))
	s.fx.append({ "e": "crystal" })


## The mana that comes by itself within so many seconds, soonest first: how much, "n", and in how many seconds, "left". Whatever gives mana by
## the clock belongs here, so that the player can plan with it: crystals, buildings, and a payday, which is told from afar.
static func mana_ahead(s: Dictionary, within: float) -> Array:
	if not s.begun or s.over: return []
	var out := []
	var each := crystals(s)
	if Omens.on(s, "payday"): out.append({ "n": Omens.pays(s), "left": Omens.pays_in(s), "far": true })
	elif each > 0.0:
		for i in ceili(s.crystal + within * each): out.append({ "n": 1.0, "left": maxf(0.0, i + 1.0 - s.crystal) / each })
	for on in Lane.turrets(s) + Lane.forts(s):
		var fx := Fx.of(s, on[0].card.name)
		if on[0].get("sowAt") != null or not (on[0].has("equips") or Fx.trap_on(on[0])): continue
		if fx.get("evoMana") and fmod(s.wave + 1.0, fx.get("evoEvery", 1.0)) == 0.0:
			out.append({ "n": fx.evoMana, "left": maxf(0.0, s.roundAt + Num.N.roundS - s.t) })
		if fx.get("dealTithe"):  # as many as Grow now
			var n := floorf(fx.dealTithe * Fx.growing(s))
			if n > 0.0: out.append({ "n": n, "left": maxf(0.0, fx.titheS - on[0].t) })
	return J.sort(out.filter(func(x): return (x.left <= within or x.has("far")) and s.t + x.left >= s.debtTo), func(a, b): return a.left - b.left)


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
	if s.wave > 1.0 and fmod(s.wave, 3.0) == 1.0: _minute(s)
	if s.omen: Omens.called(s)
	Waves.gives(s)
	HeroFights.wave(s)
	Waves.earth_wave(s)
	Waves.on_each_wave(s)
	due(s)


## One minute more survived.
static func _minute(s: Dictionary) -> void:
	Ledger.note(s.led, "min")
	Ledger.top(s.led, "mx:min", floorf(lived(s) / 60.0 + 0.001))


## What was waiting for this moment, or lasted until it.
static func due(s: Dictionary) -> void:
	var at := now(s) + 0.0001
	while s.lately and s.lately[0] <= s.t - Num.N.latelyS: s.lately.pop_front()
	if s.ownHedge != null and s.ownHedge.get("until") != null and s.ownHedge.until <= at: s.ownHedge = null
	if s.lasting: s.lasting = s.lasting.filter(func(l): return l.until > at)
	if s.fires: s.fires = s.fires.filter(func(f): return f.until > at)
	if s.walk: s.walk = s.walk.filter(func(w): return w.until > s.t)
	if s.patches: s.patches = s.patches.filter(func(p): return p.until > at)
	Waves.hero_back(s, at)
	Waves.sprouts(s, at)
	Board.wake_traps(s)


# ---------------- Danger ----------------
## Enemies get stronger by the clock alone. Whoever slows or freezes them meets the same strength as whoever kills them fast.
static func rise(s: Dictionary) -> void:
	s.danger += 1.0
	var more := HeadStart.pay_ahead(s)
	s.fx.append({ "e": "danger", "n": s.danger, "xp": more.xp, "sparks": more.sparks })


# ---------------- time as the player reads it ----------------
## "4:05". An hour or more is rare and still reads as minutes.
static func clock(secs_: float) -> String:
	return "%d:%02d" % [floorf(secs_ / 60.0), fmod(floorf(secs_), 60.0)]
