class_name RuneActs
## What runes do when a card with one is drawn, played or discarded.

const ARDOR := 1.3
const ARDOR_S := 5.0
const LOOKS := 3.0  ## Specula: cards on top of the deck


## Has this rune waited long enough? Then it starts to wait again. All cards with the same rune share one clock.
static func _ready(s: Dictionary, id: String, secs: float) -> bool:
	if s.t < s.runeAt.get(id, -INF): return false
	s.runeAt[id] = s.t + secs
	return true


## Cards in the hand know since when they are there.
static func tick(s: Dictionary) -> void:
	for c in s.hand: if c.get("rune") and not c.has("inAt"): c.inAt = s.t


static func _stoke(s: Dictionary) -> void:
	s.stoke = maxf(s.stoke, 1.0)
	Fire.stoke(s)


## What a rune takes when its card is played, before the card does anything. Vorax: the rest of the hand.
static func takes(s: Dictionary, c: Dictionary) -> void:
	if Runes.has(c, "Sanguis"): s.fort.hp = maxf(1.0, s.fort.hp - 1.0)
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
		"Gemini": if Fx.of(s, c.name).k != "spell": Echo.copy(s, c, as_.get("paid", 0.0))


## Debitum: no ◆ come in for a while. `cost` is what the card would have cost.
static func owes(s: Dictionary, c: Dictionary, cost: float) -> void:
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
