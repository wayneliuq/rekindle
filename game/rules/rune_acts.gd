class_name RuneActs
## What runes do when a card with one is drawn, played or discarded.

const ARDOR := 1.3
const ARDOR_S := 5.0
const LOOKS := 3.0  ## Specula: cards on top of the deck
const DART := 15.0  ## Telum: seconds from one cast to the next
const DART_X := 0.4
const FURY := 0.5  ## Furor
const QUAKES := 3  ## Tremor: how often it lands again
const QUAKE_S := 10.0


## Has this rune waited long enough? Then it starts to wait again. All cards with the same rune share one clock.
static func _ready(s: Dictionary, id: String, secs: float) -> bool:
	if s.t < s.runeAt.get(id, -INF): return false
	s.runeAt[id] = s.t + secs
	return true


## Cards in the hand know since when they are there. What casts by the clock does so as long as there is an enemy for it.
static func tick(s: Dictionary) -> void:
	for c in s.hand.duplicate():
		if not c.get("rune"): continue
		if not c.has("inAt"): c.inAt = s.t
		if Runes.has(c, "Horologium") and Runes.here(s, c) >= Runes.HOURS and Lane.live(s):
			c.inAt = s.t
			_freely(s, c, 1.0)
	for i in s.slots.size(): if s.slots[i] != null: for q in s.slots[i].equips: if Runes.has(q, "Telum"): _darts(s, i, q)


## A spell with a rune is cast for free: the card stays where it is, and what it gives besides, like cards, counts in full numbers only.
static func _freely(s: Dictionary, c: Dictionary, x: float) -> void:
	s.fx.append({ "e": "say", "title": c.name, "text": "Cast for free" })
	var strong: float = c.get("fpow", 1.0) * Spells.hand_x(s, c) * x
	c.rip = 0.0
	Spells.small_cast(s, c.name, strong, c.uid, true)
	s.fx.append({ "e": "spell", "name": c.name })


## Custos: an enemy is about to get through.
static func guards(s: Dictionary) -> void:
	var c = J.find(s.hand, func(h): return Runes.has(h, "Custos"))
	if c != null and _ready(s, "Custos", Runes.GUARD): _freely(s, c, 1.0)


## Telum: a turret casts the spell it wears at the enemy in its range that is closest to the gate.
static func _darts(s: Dictionary, pad: int, q: Dictionary) -> void:
	if s.slots[pad].get("sowAt") != null or s.t < q.get("castAt", 0.0): return
	var me := Lane.pad_at(s, pad)
	var far := Reach.reach_at(s, pad)
	var foes: Array = Lane.live(s).filter(func(e): return RealmMap.gap(Lane.ep(s, e), me, Num.N.laneWidth) <= far)
	if not foes: return
	q.castAt = s.t + DART
	var first: Dictionary = foes.reduce(func(a, b): return b if b.y < a.y else a)
	Spells.again(s, J.lay([{ "name": q.name, "pow": q.get("pow", 1.0) * DART_X, "fx": Fx.of(s, q.name), "x": q.get("x") }]), q.uid, Lane.ep(s, first))


## Tremor: the spell lands again on the same spot, or where it would have gone by itself.
static func quakes(s: Dictionary, c: Dictionary, pow_: float, aim: Variant) -> void:
	var at = aim if aim != null else Aim.auto_aim(s, Aim.radius(Cards.area_n(Fx.of(s, c.name)), Imbue.has(c, "wide")))
	for k in QUAKES: s.later.append(J.lay([{ "t": s.t + QUAKE_S * (k + 1.0), "at": at, "name": c.name, "pow": pow_, "x": c.get("x"), "every": QUAKE_S }]))


## Pulsus: every card you play lets these buildings attack at once.
static func beats(s: Dictionary) -> void:
	for t in s.slots: if t != null and Runes.has(t.card, "Pulsus"): t.cd = 0.0
	for p in Lane.forts(s): if Runes.has(p[0].card, "Pulsus") and Fx.trap_on(p[0]):
		p[0].armed = true
		s.trapsArmed = true


# ---------------- Signum ----------------
## Is there a Trap on this pad that waits for the player's tap?
static func waits(s: Dictionary, pad: int) -> bool:
	var f = J.at(s.back, pad)
	return f != null and Runes.has(f.card, "Signum") and f.get("armed", false) and Fx.trap_on(f)


## The player taps it: it bursts if an enemy is close enough. What lets it burst twice still does.
static func pull(s: Dictionary, pad: int) -> bool:
	if s.over or not waits(s, pad): return false
	var f: Dictionary = s.back[pad]
	var was: float = f.get("shots", 0.0)
	f.pulled = s.t + 0.5
	Traps.spring(s, f, pad)
	if f.get("shots", 0.0) > was: return true
	f.erase("pulled")
	return false


static func _stoke(s: Dictionary) -> void:
	s.stoke = maxf(s.stoke, 1.0)
	Fire.stoke(s)


## What a rune takes when its card is played, before the card does anything. Vorax: the rest of the hand.
static func takes(s: Dictionary, c: Dictionary) -> void:
	c.erase("over")
	match c.get("rune", ""):
		"Sanguis": s.fort.hp = maxf(1.0, s.fort.hp - 1.0)
		"Cumulus": s.mana = 0.0
		"Cicatrix": c.scar = c.get("scar", 0.0) + 1.0
	if not Runes.has(c, "Vorax"): return
	var left: Array = s.hand
	s.hand = []
	for h in left: Piles.discard(s, h)


## A card with a rune was played, and what it does itself is done. `as_`: is it your "third" card in a few seconds, what the player chose
## ("pick") and what was "paid". A spell with Gemini already has its Echo.
static func played(s: Dictionary, c: Dictionary, as_: Dictionary) -> void:
	match c.get("rune", ""):
		"Ignis": _stoke(s)
		"Radix", "Nimbus": Piles.draw(s)
		"Specula": Spells.dig(s, { "dig": LOOKS }, as_.get("pick", {}))
		"Ardor": s.ardorTo = s.t + ARDOR_S
		"Tympanum": if as_.third: _stoke(s)
		"Ostium": if s.affEl: Mana.gain_affinity(s, 2.0)
		"Communis": s.sp.shared = true
		"Familia": _kin(s)
		"Gemini": if Fx.of(s, c.name).k != "spell": Echo.copy(s, c, as_.get("paid", 0.0))


## Familia: the next card of the deck with a level 3 rune.
static func _kin(s: Dictionary) -> void:
	for i in range(s.deck.size() - 1, -1, -1):
		if Runes.of(s.deck[i].get("rune", "")).get("level") == 3.0:
			Piles.take(s, s.deck, i)
			return


## A card that cost no ◆ takes its price. `cost` is what it would have cost. Devotus: Affinity. Debitum: no ◆ come in for a while.
static func owes(s: Dictionary, c: Dictionary, cost: float) -> void:
	if Runes.has(c, "Devotus"): return Frost.spend(s, Runes.FAITH * cost)
	s.debtOf = c.name
	s.debtTo = s.t + Runes.DEBT * cost


## How many more ◆ a card with this rune gives when it is discarded now.
static func gives(s: Dictionary, c: Dictionary) -> float:
	match c.get("rune", ""):
		"Aqua": return 1.0
		"Unda": return 2.0 if s.t >= s.runeAt.get("Unda", -INF) else 0.0
	return 0.0


## A card with a rune was discarded for ◆. Returns how many more it gives.
static func discarded(s: Dictionary, c: Dictionary) -> float:
	match c.get("rune", ""):
		"Unda":
			var more := gives(s, c)
			_ready(s, "Unda", 10.0)
			return more
		"Vapor": if _ready(s, "Vapor", 20.0): _stoke(s)
		"Procella": if _ready(s, "Procella", 20.0): Piles.draw(s)
		"Palus": _heal(s)
		"Furor": if Lane.live(s): _freely(s, c, FURY)
		"Fumus":
			var was := Hurt.source(s, "skill")
			for e in Lane.front(s, 3.0): Hurt.apply(s, e, "burn", 2.0, -3.5)
			s.cast = was
	return gives(s, c)


static func _heal(s: Dictionary) -> void:
	var hurt: Array = s.slots.filter(func(t): return t != null and t.hp < t.max)
	if not hurt or not _ready(s, "Palus", 10.0): return
	var t: Dictionary = hurt.reduce(func(a, b): return b if b.hp / b.max < a.hp / a.max else a)
	t.hp = minf(t.max, t.hp + t.max * 0.5)
	s.fx.append({ "e": "pulledup", "pad": s.slots.find(t) })


## Viator: the building of this card that has the rune stands on the pad it is played on, with its levels and equips. What stood there
## goes, and leaves its own equips.
static func walks(s: Dictionary, c: Dictionary, pad: float) -> void:
	if not Runes.has(c, "Viator"): return
	for at in s.slots.size():
		var b = Board.stands(s, at)
		if b == null or at == int(pad) or not Runes.has(b.card, "Viator") or not Evo.same(b, c.name): continue
		Board.move(s, at, int(pad))
		s.fx.append({ "e": "walked", "from": at, "pad": int(pad) })
		return
