class_name Echo
## Echo: a copy of a card that was played comes to the hand. It costs 0, has Fade and never makes another copy.


## Adds the copy. `x` is how strong it is beside the card itself, `paid` what an All-in card spent, which the copy counts. It has no rune.
## A new one shares nothing with the card: no discount, no growth in the hand.
## A building of more than one strength starts with as many levels instead. Gives the copy.
static func copy(s: Dictionary, c: Dictionary, paid: float, x := 1.0) -> Dictionary:
	var twin := Piles.clean(c.duplicate(true)).merged({ "uid": J.post(s, "uid", 1.0), "vanish": true, "fade": true }, true)
	for k in ["rune", "of", "lost", "scar"]: twin.erase(k)
	if x > 1.0 and Fx.builds(s, c.name): twin.start = c.get("start", 1.0) + x - 1.0
	elif x != 1.0: twin.fpow = c.get("fpow", 1.0) * x
	if Fx.costs_x(c.name): twin.counts = c.get("counts", paid - Runes.toll(s, c))
	Piles.to_hand(s, twin)
	s.fx.append({ "e": "echo", "name": c.name })
	return twin


## A turret, Trap, Monument or equip is played. Nothing puts a second building on the map by itself: the player chooses when and where.
## The two copies of Triplex are as weak as the card, so they keep its rune.
static func building(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float) -> void:
	if c.get("fade"): return
	var x := 1.0 if Runes.has(c, "Gemini") else 0.0
	if fx.k == "turret" and Omens.on(s, "twins"): x += 1.0
	if Runes.has(c, "Triplex"): for more in [x, 0.0]: copy(s, c, paid, 1.0 + more).rune = c.rune
	elif x: copy(s, c, paid, x)


## A copy of a turret by name that has reached this level already.
static func of(s: Dictionary, name: String, lvl := 1.0) -> Dictionary:
	var twin := copy(s, Fx.inst(s, name), Fx.cost_n(s, name))
	if lvl > 1.0: twin.lv0 = lvl
	return twin


## A spell is cast: everything that gives it Echo now, added up into one copy, because two copies of one card would be one too many to
## think about. A copy counts for none of it: not as the first spell of the round and not as one of the four of the Shard of the Mirror.
static func spell(s: Dictionary, c: Dictionary, fx: Dictionary, paid: float) -> void:
	if c.get("fade") or Gifts.is_gift(c.name): return
	var x := 1.0 if Epic.is_epic(c.name) else 0.0
	if s.eff.spellTwice:
		s.sp.spells = s.sp.get("spells", 0.0) + 1.0
		if fmod(s.sp.spells, s.eff.spellTwice) == 0.0: x += 1.0
	if s.sk.get("Spell Echo") and s.echoWave != s.wave:
		s.echoWave = s.wave
		x += 1.0
	if s.eff.echoHalf and s.sp.echoWave != s.wave:
		s.sp.echoWave = s.wave
		x += s.eff.echoHalf
	if Imbue.has(c, "echo"): x += Imbue.ECHO
	if s.firstSpellW != s.wave and not fx.get("field") and not fx.get("next"): x += Fx.last_sum(s, "relay")
	if s.echoNext and Aim.spell_aim(s, c.name) == "area":  # Long Echo
		x += s.echoNext
		s.echoNext = 0.0
	if Runes.has(c, "Gemini"): x += 1.0
	if x: copy(s, c, paid, x)


## The Ninth Bell: a copy of each of these spells, by name, at the power they were cast with.
static func again(s: Dictionary, name: String) -> void:
	copy(s, Fx.inst(s, name), Fx.cost_n(s, name))
