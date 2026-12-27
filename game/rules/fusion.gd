class_name Fusion
## Fuse spells: which two cards of the hand and the map they take, and what becomes of them. What a fused card is: Fused.


## Every card that can be fused now: hand and board, but no X-cost card, no Fuse spell, no one-use card, nothing fused or imbued, and no
## copy that isn't part of the deck.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var ok: Callable = func(c): return not is_same(c, self_) and not c.get("vanish") and not c.get("imb") and _can(s, c.name)
	var out: Array = []
	for i in s.hand.size():
		var c = s.hand[i]
		if ok.call(c):
			out.append({ "at": { "hand": i }, "name": c.name, "card": c, "left": 1.0, "grow": c.get("grow0", 0.0), "lvl": c.get("lv0", 1.0) })
	for i in s.slots.size():
		var t = s.slots[i]
		if t != null and ok.call(t.card):
			out.append({ "at": { "pad": i }, "name": t.card.name, "card": t.card, "left": t.hp / t.max, "grow": t.get("grow", 0.0), "lvl": t.lvl })
	for i in s.back.size():
		var f = s.back[i]
		if f != null and not f.get("under") and ok.call(f.card):
			var left: float = minf(1.0, f.left / Board.fort_dur(s, f.card.name)) if Fx.trap_on(f) else 1.0
			out.append({ "at": { "pad": i }, "name": f.card.name, "card": f.card, "left": left, "grow": f.get("grow", 0.0), "lvl": f.lvl })
	return out


static func _can(s: Dictionary, name: String) -> bool:
	var fx := Fx.of(s, name)
	return not fx.is_empty() and not Fused.is_fused(name) and not Fx.costs_x(name) and not ["fuse", "spent", "revive"].any(func(k): return fx.get(k))


## Can this Fuse spell make a card of these two, `a` as the Base and `b` as the Essence?
static func pair_ok(s: Dictionary, el: String, a: String, b: String) -> bool:
	var kin: bool = Cards.element_of(a) != Cards.element_of(b) if el == "mixed" else Cards.has_el(a, el) and Cards.has_el(b, el)
	return kin and Fused.fits(Fx.of(s, a), Fx.of(s, b))


## The cards at two places, or null when they can't be fused in this order.
static func valid_parts(s: Dictionary, c: Dictionary, fx: Dictionary, picked: Array):
	var all := part_list(s, c)
	var a = _part_at(all, picked[0])
	var b = _part_at(all, picked[1])
	if a == null or b == null or is_same(a, b) or not pair_ok(s, fx.fuse.el, a.name, b.name): return null
	return [a, b]


static func _part_at(all: Array, at: Dictionary) -> Variant:
	var where := "hand" if at.get("hand") != null else "pad"
	return J.find(all, func(x): return x.at.get(where) != null and x.at[where] == at[where])


## The Base and the Essence worth fusing most: the mana saved (you pay for the dearer half only), less what a healthy card on the board
## would have gone on giving, plus a little for pairs that keep working (a spell or equip in a turret or Trap).
static func auto_parts(s: Dictionary, c: Dictionary, fx: Dictionary):
	var all := part_list(s, c)
	var best = null
	var v: float = -INF
	for a in all:
		for b in all:
			if is_same(a, b) or not pair_ok(s, fx.fuse.el, a.name, b.name): continue
			var w: float = fuse_worth(s, a, b)
			if w > v:
				v = w
				best = [a, b]
	return best


## The places of the cards that can go into the empty slot, when `base` and `essence` are the places of the cards in the two slots or null.
## With both empty: every card that can be the Base or the Essence of some pair.
static func options(s: Dictionary, c: Dictionary, base: Variant, essence: Variant) -> Array:
	var el: String = Fx.of(s, c.name).fuse.el
	var all := part_list(s, c)
	var a = _part_at(all, base) if base != null else null
	var b = _part_at(all, essence) if essence != null else null
	var ok := func(x: Dictionary, y: Dictionary) -> bool: return not is_same(x, y) and pair_ok(s, el, x.name, y.name)
	var can := func(x: Dictionary) -> bool:
		if a != null: return ok.call(a, x)
		if b != null: return ok.call(x, b)
		return all.any(func(y): return ok.call(x, y) or ok.call(y, x))
	return all.filter(can).map(func(x): return x.at)


## What the bot thinks of a pair. A spell belongs in what stands or is worn, and an equip in a turret; cards that are placed last longer
## than a spell.
static func fuse_worth(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var x := Fx.of(s, a.name)
	var y := Fx.of(s, b.name)
	var w: float = minf(Fx.cost_n(s, a.name), Fx.cost_n(s, b.name))
	for p in [a, b]:
		if p.at.get("pad") != null:
			w -= Fx.cost_n(s, p.name) * p.left * p.lvl
	var stands: bool = x.k == "turret" or x.k == "fort"
	if x.k == "spell" and y.k != "spell": return w - 3.0
	if y.k == "spell" and x.k != "spell":
		var hits: bool = Cards.deals_damage(y) or y.get("on") != null
		return w + ((2.0 if stands else 1.0) if hits or y.get("draw") or y.get("mana") or y.get("repair") else -1.0)
	if x.k == "turret" and y.k == "equip": return w + 1.0
	return w + (0.5 if x.k == y.k else 0.0) + (0.1 if Fx.cost_n(s, a.name) > Fx.cost_n(s, b.name) else 0.0)


## Two cards become one, in the hand. Both are spent; the equips and merged copies of one that stood on the map go to the discard pile.
static func fuse(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var pair = valid_parts(s, c, fx, s.cast.pick.parts) if s.cast.pick.get("parts") != null else auto_parts(s, c, fx)
	var how: Dictionary = fx.fuse
	if pair == null:
		return
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var out: Dictionary = Fx.inst(s, Fused.joined(a.name, b.name, c.name))
	out.lv0 = maxf(a.lvl, b.lvl)
	var less: float = how.get("disc", 0.0) + maxf(0.0, a.card.get("pdisc", 0.0))
	if less: out.pdisc = less
	if how.get("pow"): out.fpow = how.pow
	if how.get("deep"): out.deep = how.deep.duplicate()
	# Graftwork
	if how.get("grown") != null:
		out.grows0 = true
		out.grow0 = a.grow + b.grow + how.grown
		out.ripen = true
		out.rip = a.card.get("rip", 0.0) + b.card.get("rip", 0.0)
	s.fx.append({ "e": "fuse", "parts": pair.map(func(p): return { "uid": p.card.uid, "name": p.name, "pad": p.at.get("pad", -1) }), "into": out.uid })
	for p in pair: _spend(s, p)
	s.hand.append(out)
	Ledger.note(s.led, "fuse")
	for k in ceili(how.get("draw", 0.0)):
		Piles.draw_one(s)


static func _spend(s: Dictionary, p: Dictionary) -> void:
	for k in ["lv0", "grow0", "grows0"]: p.card.erase(k)  # the fused card has them now
	if p.at.get("pad") == null: s.hand = s.hand.filter(func(h): return not is_same(h, p.card))
	else:
		p.card.vanish = true  # so that no pile takes the card with the rest of its pad
		if s.slots[p.at.pad] != null: Board.clear_tower(s, p.at.pad)
		else: Board.clear_fort(s, p.at.pad)
		p.card.erase("vanish")
	Piles.burn(s, p.card)
