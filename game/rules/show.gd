class_name Show
## Numbers for the screens. Nothing in the rules asks for them.


## What the next band of enemies brings, by sign (the numbers the preview shows); k bands further on with k > 0.
static func preview_wave(s: Dictionary, k := 0.0) -> Dictionary:
	return preview_for(s, Waves.plan_of(s, s.band + 1.0 + k))


static func preview_for(s: Dictionary, plan: Dictionary) -> Dictionary:
	var crowd: bool = plan.signs.has("crowd")
	var out := { "w": plan.w, "mobs": Omens.many(s, plan.w, crowd), "swift": 0.0, "armour": 0.0, "ranged": 0.0,
		"crowd": crowd }
	for i in ceili(out.mobs):
		var t: Dictionary = Waves.mob_traits(s.danger, i, plan.signs)
		if t.swift: out.swift += 1.0
		if t.armoured: out.armour += 1.0
		if t.ranged: out.ranged += 1.0
	if Omens.on(s, "giants") and Omens.giants(plan.w): out.giants = true
	return out


## Play a card on a copy of the siege, to show what a pick would do: the cards it brings to the hand (with what they'd cost), how
## many enemies it hits and for how much each. Null when it can't be played that way.
static func try_pick(s: Dictionary, uid: float, pick: Dictionary):
	var t = SiegeSave.read(SiegeSave.write(s))
	if t == null:
		return null
	var had: Dictionary = J.set_of(t.hand.map(func(h): return h.uid))
	if not CardPlay.play(t, J.find_ix(t.hand, func(h): return h.uid == uid), -1.0, null, pick):
		return null
	var sum: Dictionary = {}
	for e in t.fx:
		if e.e == "hit" and e.get("id") != null: sum[e.id] = sum.get(e.id, 0.0) + e.dmg
	var got: Array = t.hand.filter(func(h): return not had.has(float(h.uid))).map(func(h): return { "name": h.name, "cost": Piles.cost_of(t, h) })
	return { "got": got, "hits": sum.size(), "dmg": ([0.0] + sum.values()).max() }


## The numbers of what stands on a pad: every badge, pad face, popover, detail line and drop preview reads them here.
static func pad_numbers(s: Dictionary, pad: float):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	if t != null:
		var k = Turrets.tower_calc(s, pad)
		if k == null:
			return null
		return { "k": "turret", "dps": Turrets.dps_of(s, k), "fastest": Turrets.pace(k) < k.rate, "reach": Reach.reach_at(s, pad), "pierce": k.pierce, "on": k.on, "hp": t.max, "threat": Enemies.threat_of(s, pad),
			"dmg": 0.0, "banner": 0.0 }
	if f != null:
		var h := Reach.fort_hits(s, f)
		return { "k": "fort", "dps": 0.0, "reach": Reach.reach_of(s, f.card.name), "pierce": 0.0, "on": h.on, "hp": 0.0, "threat": 0.0,
			"dmg": h.dmg, "zone": h.dps, "banner": h.banner }
	return null


## A card of the hand with what playing it now would add, for the numbers it shows: `ready` holds how many times stronger it would be
## (x), how many levels more a building gets (more), what a Stoke and a Blaze are, and how many times the damage of a spell the cards played just before it make
## (lately), and "third" when a spell would pay out as the third card. The very card itself when nothing would.
static func ready(s: Dictionary, c: Dictionary) -> Dictionary:
	var next := CardPlay.waiting(s, c)
	var by := CardPlay.raises(s, c)
	var x: float = Spells.hand_x(s, c) * by.x
	var fx := Fx.of(s, c.name)
	var lately: float = Spells.lately_x(s, fx) if fx.get("k") == "spell" and "{" in Cards.CARD[c.name].text else 1.0
	var third: bool = fx.has("third") and Spells.third(s)
	if x == 1.0 and lately == 1.0 and not third and not by.more: return c
	return c.merged({ "ready": next.merged({ "x": x, "more": by.more, "lately": lately, "third": third }) }, true)


## Does playing this very card now pay out as the third card?
static func pays_third(name: String) -> bool:
	return _ready_of(name).get("third", false)


static func _ready_of(name: String) -> Dictionary:
	return Imbue.now(name).get("ready", {})


## The Stoke this very card would be played with, 1 without one.
static func stoke_of(name: String) -> float:
	return _ready_of(name).get("stoke", 1.0)


## What each mana counts for an All-in spell: half when it is Stoked, without a Sun Altar.
static func mana_x(s: Dictionary, name: String) -> float:
	return 1.0 / Piles.stoke_tax(s) if stoke_of(name) > 1.0 and Fx.of(s, name).get("allIn") and not Fx.builds(s, name) else 1.0


## The card as it would be played now: its power, and an All-in card with the mana it would spend.
static func probe(s: Dictionary, name: String) -> Dictionary:
	var c := { "uid": -1.0, "name": name, "disc": 0.0, "pow": Fx.card_pow(s, name) }
	c.x = Piles.x_paid(s) * mana_x(s, name) if Fx.is_x(c) else 0.0
	var own := Imbue.now(name)
	if own:
		if own.get("imb"): c.imb = own.imb
		c.pow *= shown_x(name)
		if own.get("rune"):
			c.rune = own.rune
			if Fx.builds(s, name): c.pow /= Runes.always(own)  # the building counts it already
		if stoke_of(name) > 1.0: c.stoke = stoke_of(name)
		c.more = _ready_of(name).get("more", 0.0)
		for k in ["lv0", "start", "grow0", "grows0"]: if own.get(k): c[k] = own[k]
	return c


## What this very card's strength adds to the numbers it shows: an imbue's, and what playing it now would.
static func shown_x(name: String) -> float:
	return Imbue.now(name).get("fpow", 1.0) * _ready_of(name).get("x", 1.0) * Runes.always(Imbue.now(name))


## What building a card can't change: a copy to look at shares it with the siege.
const SHARED := ["eff", "effBase", "sk", "rs", "ranks", "hero", "queue", "plan", "plans", "roads", "pads", "ground", "lobs", "rains", "lasting", "sp"]


## The siege as it would be with this card built on pad `pad` (one past the last is a pad off the map), and nobody on the road: the one
## gateway for the numbers of what does not stand yet.
static func after(s: Dictionary, name: String, pad: float) -> Dictionary:
	var out := s.merged({ "enemies": [], "fx": [], "led": {}, "r": Rng.new(s.r.start, s.r.state()) }, true)
	for k in out: if (out[k] is Dictionary or out[k] is Array) and k not in SHARED: out[k] = out[k].duplicate(k not in ["deck", "hand", "discard"])
	if pad >= out.slots.size():
		out.slots.append(null)
		out.back.append(null)
	out.lately.append(s.t)  # Tuning Fork counts the card itself
	CardPlay.build(out, probe(s, name), Fx.of(s, name), pad, 0.0)
	return out


## The numbers of the pad a tower or fort card makes when built now on a free pad (no Neighbours or Watch Fire yet; Banners,
## heirlooms, Temper and rank all count). Equips and spells: null.
static func card_numbers(s: Dictionary, name: String):
	return pad_numbers(after(s, name, s.slots.size()), s.slots.size()) if Fx.of(s, name).get("k") in ["turret", "fort"] else null


## Dragging a card onto a built pad: the pad's number now and after the drop, each in its own unit (damage a second for a turret,
## damage for a Trap).
static func drop_preview(s: Dictionary, pad: float, name: String):
	var t = J.at(s.slots, pad)
	var f = J.at(s.back, pad)
	var fx := Fx.of(s, name)
	if fx.is_empty() or (t == null and f == null) or (fx.k == "equip" and Omens.on(s, "smith")):
		return null
	if fx.k != "turret" and fx.k != "fort" and not (t != null and fx.k == "equip"):
		return null  # as play() refuses
	var now: Dictionary = pad_numbers(s, pad)
	var then: Dictionary = pad_numbers(after(s, name, pad), pad)
	return { "now": _head(now), "nowIn": _unit(now), "after": _head(then), "afterIn": _unit(then),
		"replace": fx.k != "equip" and not CardPlay.levels_up(s, name, pad) }


static func _head(n: Dictionary) -> float:
	return n.dps if n.k == "turret" else n.dmg


static func _unit(n: Dictionary) -> String:
	return "dps" if n.k == "turret" else "dmg"


## A spell's damage per enemy hit, as it would land now (its own power, spell power, research, level, Affinity,
## and the cards played just before it).
static func spell_hit(s: Dictionary, name: String, base: float) -> float:
	return base * Fx.card_pow(s, name) * shown_x(name) * _ready_of(name).get("lately", 1.0) * s.eff.spellDmg * Hurt.all_x(s) \
		* (1.0 + Num.N.affDmg * s.aff)


## The statuses a spell puts on each enemy it hits, at its own power.
static func spell_on(s: Dictionary, name: String) -> Dictionary:
	var fx = Fx.of(s, name)
	return Fx.pow_on(fx.on, Fx.card_pow(s, name) * shown_x(name)) if fx.get("k") == "spell" and fx.get("on") != null else {}


## What a damage number written on a card is worth now: a spell's as spell_hit, a turret's damage a second with its level, skills
## and equips (the turret on pad `pad`, else one built now).
static func text_scale(s: Dictionary, name: String, pad := -1.0) -> float:
	var kind = Fx.of(s, name).get("k")
	if kind == "spell":
		return spell_hit(s, name, mana_x(s, name))
	if kind != "turret":
		return 1.0
	if pad >= 0.0 and s.slots[pad] != null and s.slots[pad].card.name == name:
		return _turret_scale(s, pad)
	return _turret_scale(after(s, name, s.slots.size()), s.slots.size()) * mana_x(s, name)


static func _turret_scale(s: Dictionary, pad: float) -> float:
	var k = Turrets.tower_calc(s, pad)
	return k.power * Turrets.pace(k) / k.fx.sps * k.mul * Hurt.all_x(s) if k != null else 1.0


## The damage a Trap's text names, as it lands now: each Burst's, or a second's on a Zone or Rubble (the Trap built on pad `pad`,
## its growth and equips included, else one set now).
static func trap_damage(s: Dictionary, name: String, pad := -1.0, each_s := false) -> float:
	var built = s.back[pad] if pad >= 0.0 else null
	var h := Reach.fort_hits(s, built if built != null and built.card.name == name else after(s, name, s.slots.size()).back[-1])
	return (h.dps if each_s and h.dps or not h.dmg else h.dmg) * Hurt.all_x(s)
