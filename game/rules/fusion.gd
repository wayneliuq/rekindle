class_name Fusion
## Fuse spells: which two cards of the hand and the map they take, and what becomes of them. What a fused card is: Fused.


## Every card that can be fused now: hand and board, but never an X-cost card, a Fuse spell, a fused card or a Leviathan copy.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var ok: Callable = func(c):
		var f = Fx.of(s, c.name)
		if f.is_empty() or is_same(c, self_) or c.get("vanish") or Fused.is_fused(c.name) or Fx.is_x(c): return false
		return not (f.k == "spell" and (f.get("fuse") != null or f.get("revive") != null))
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


static func pair_ok(el: String, a: String, b: String) -> bool:
	return Cards.element_of(a) != Cards.element_of(b) if el == "mixed" else Cards.has_el(a, el) and Cards.has_el(b, el)


static func valid_parts(s: Dictionary, c: Dictionary, fx: Dictionary, picked: Array):
	var all := part_list(s, c)
	var part := func(at: Dictionary): return J.find(all, func(x): return x.at.get("hand") == at.hand if at.get("hand") != null else x.at.get("pad") == at.get("pad"))
	var a = part.call(picked[0])
	var b = part.call(picked[1])
	if a == null or b == null or is_same(a, b) or not pair_ok(fx.fuse.el, a.name, b.name): return null
	return [a, b]


## The two cards worth fusing most: the mana saved (you pay for the dearer half only), less what a healthy card on the board would have
## gone on giving, plus a little for pairs that keep working (a spell or equip built into a turret or Trap).
static func auto_parts(s: Dictionary, c: Dictionary, fx: Dictionary):
	var all := part_list(s, c)
	var best = null
	var v: float = -INF
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Dictionary = all[i]
			var b: Dictionary = all[j]
			if not pair_ok(fx.fuse.el, a.name, b.name):
				continue
			var w: float = fuse_worth(s, a, b)
			if w > v:
				v = w
				best = [a, b]
	return best


## The cards a Fuse spell can take now: with none tapped, every card that has a partner; with one tapped, the partners it has.
static func fuse_options(s: Dictionary, c: Dictionary, first = null) -> Array:
	var fx: Dictionary = Fx.of(s, c.name)
	var all := part_list(s, c)
	var ok := func(a, b): return not is_same(a, b) and pair_ok(fx.fuse.el, a.name, b.name)
	var with := all
	if first != null: with = all.filter(func(x): return x.at.get("hand") == first.get("hand") and x.at.get("pad") == first.get("pad"))
	return all.filter(func(a): return with.any(func(b): return ok.call(a, b))).map(func(a): return a.at)


static func fuse_worth(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	var both: Array = [a, b].map(func(p): return Fx.of(s, p.name))
	var kinds: Array = both.map(func(f): return f.k)
	var spell = J.find(both, func(f): return f.k == "spell")
	var hits: bool = spell != null and (Cards.deals_damage(spell) or spell.get("on") != null)
	var w: float = minf(Fx.cost_n(s, a.name), Fx.cost_n(s, b.name))
	for p in [a, b]:
		if p.at.get("pad") != null:
			w -= Fx.cost_n(s, p.name) * p.left * p.lvl
	if (kinds.has("turret") or kinds.has("fort")) and spell != null:
		w += 2.0 if hits else -1.0
	elif kinds.has("equip") and spell != null:
		w += 0.5 if hits else -3.0
	elif kinds.has("turret") and kinds.has("equip"):
		w += 1.0
	elif kinds[0] == kinds[1]:
		w += 0.5
	return w


## Two cards become one (in hand). One of three things is spent for the siege, by the Fuse spell: the fused card, its
## two parts, or the spell itself. The rest goes to the discard pile, with a board part's equips and merged copies.
static func fuse(s: Dictionary, c: Dictionary, fx: Dictionary) -> void:
	var pair = valid_parts(s, c, fx, s.cast.pick.parts) if s.cast.pick.get("parts") != null else auto_parts(s, c, fx)
	var how: Dictionary = fx.fuse
	if pair == null:
		return
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var name := Fused.joined(a.name, b.name, c.name)
	var rips: float = a.card.get("rip", 0.0) + b.card.get("rip", 0.0)
	for p in pair:
		for k in ["lv0", "grow0", "grows0"]: p.card.erase(k)  # the fused card has them now
		if how.spends == "parts": p.card.vanish = true
		if p.at.get("pad") == null: continue
		if s.slots[p.at.pad] != null: Board.clear_tower(s, p.at.pad)
		else: Board.clear_fort(s, p.at.pad)
	var used: Array = s.hand.filter(func(h): return is_same(h, a.card) or is_same(h, b.card))
	s.hand = s.hand.filter(func(h): return not J.has(used, h))
	var out: Dictionary = Fx.inst(s, name)
	if how.spends == "card":
		out.vanish = true
	out.lv0 = maxf(a.lvl, b.lvl)
	if how.get("disc"): out.pdisc = how.disc
	if how.get("pow"): out.fpow = how.pow
	if how.get("deep"): out.deep = how.deep.duplicate()
	# Graftwork
	if how.get("grown") != null:
		out.grows0 = true
		out.grow0 = a.grow + b.grow + how.grown
		out.ripen = true
		out.rip = rips
	Piles.to_pile(used, s.discard)
	s.hand.append(out)
	Ledger.note(s.led, "fuse")
	s.fx.append({ "e": "say", "title": c.name, "text": a.name + " and " + b.name + " are fused into this card." })
	for k in ceili(how.get("draw", 0.0)):
		Piles.draw_one(s)
