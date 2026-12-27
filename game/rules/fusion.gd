class_name Fusion
# Fusion: any two cards become one card, by one rule per pair of card types. A fused card is an ordinary card whose name says what
# it is made of ("Spray Tower + Undertow · Water Fusion"): its behaviour, cost, text and element are worked out from its parts and
# registered under that name, so the rules read it like any other card, and a save only has to keep the name.

const JOIN := " + "
const BY := " · "
## Which of the two leads: it gives the fused card its type (the dearer one leads when they are alike).
const LEAD := { "turret": 0.0, "fort": 1.0, "equip": 2.0, "spell": 3.0 }
const HIT := ["single", "pierce", "multi", "splash", "bigsplash"]  ## the wider shot stays


static func is_fused(name: String) -> bool:
	return name.contains(BY) and name.contains(JOIN)


## The two parts and the Fuse spell of a fused card's name, null for any other card.
static func parts_of(name: String):
	if not is_fused(name):
		return null
	var at := name.find(BY)
	var pair := name.left(at).split(JOIN)
	return { "a": pair[0], "b": pair[1], "by": name.substr(at + BY.length()) }


## Whether a Fuse spell's fused card is used once, then gone for the siege.
static func fused_is_spent(by: String) -> bool:
	var f = Cards.FX.get(by)
	return f.get("k") != "spell" or f.get("fuse") == null or f.fuse.spends == "card"


## Both lists of statuses in one, the higher stack of each.
static func add_on(a, b) -> Dictionary:
	var out: Dictionary = a.duplicate() if a != null else {}
	if b != null:
		for k in b: out[k] = maxf(out.get(k, 0.0), b[k])
	return out


## Turret + turret: both damages (per second, so a slow and a fast one add up), both shot effects, the longer range, both healths.
static func merge_turrets(a: Dictionary, b: Dictionary, ca: float, cb: float) -> Dictionary:
	var ra: float = a.get("rp", 1.0)
	var rb: float = b.get("rp", 1.0)
	var sps: float = maxf(a.sps, b.sps)
	var out: Dictionary = b.merged(a, true)
	out.rp = 1.0
	out.dmg = (a.dmg * ra * a.sps + b.dmg * rb * b.sps) / sps
	out.sps = sps
	out.hit = a.hit if HIT.find(a.hit) >= HIT.find(b.hit) else b.hit
	out.range = maxf(a.get("range", 3.0), b.get("range", 3.0))
	out.hpMult = ((ca + 1.0) * a.get("hpMult", 1.0) + (cb + 1.0) * b.get("hpMult", 1.0)) / (maxf(ca, cb) + 1.0)
	for k in ["pierce", "multi"]:
		if a.get(k) or b.get(k): out[k] = maxf(a.get(k, 0.0), b.get(k, 0.0))
	for k in ["perAff", "perBurn"]:
		if a.get(k) or b.get(k): out[k] = a.get(k, 0.0) * ra + b.get(k, 0.0) * rb
	var on := add_on(a.get("on"), b.get("on"))
	if on: out.on = on
	if a.get("strikeOn") != null or b.get("strikeOn") != null: out.strikeOn = add_on(a.get("strikeOn"), b.get("strikeOn"))
	out.erase("grow")
	out.erase("hitGrow")
	if a.get("hitGrow") or b.get("hitGrow"): out.grows = true
	return out


## A cost as a number: an X counts as 3.
static func num(cost) -> float:
	return cost if cost is float else 3.0


## Make sure a fused card exists: registers its behaviour and its card (at the parts' ranks) and returns its name.
static func define_fusion(name: String, ranks = null) -> String:
	var p = parts_of(name)
	if p == null:
		return name
	var parts := []
	for n in [p.a, p.b]:
		var rank: float = ranks.get(Evo.base(n), 1.0) if ranks != null else 1.0
		parts.append({ "name": n, "fx": Cards.ranked_fx(n, rank), "cost": num(Cards.ranked_cost(n, rank)) })
	if parts[0].fx == null or parts[1].fx == null:
		return name
	var lead: float = LEAD[parts[0].fx.k] - LEAD[parts[1].fx.k]
	if lead > 0.0 or (lead == 0.0 and parts[1].cost > parts[0].cost):
		parts.reverse()
	var a: Dictionary = parts[0]
	var b: Dictionary = parts[1]
	var once := fused_is_spent(p.by)
	var made: Array = _fused_seed(a, b, p.by, ranks) if a.fx.get("sow") != null or b.fx.k == "turret" and b.fx.get("sow") != null else _fused(a, b, once)
	var els := []
	for el in [Cards.element_of(a.name), Cards.element_of(b.name)]:
		if el != "Neutral" and not els.has(el): els.append(el)
	var card := { "name": name, "collection": Cards.CARD[a.name].collection, "element": els[0] if els else "Neutral", "type": Cards.CARD[a.name].type,
		"cost": maxf(a.cost, b.cost), "rarity": "Fused", "text": made[1] + (" One use per siege." if once else ""), "token": true, "fused": [a.name, b.name] }
	if els.size() > 1: card.element2 = els[1]
	Cards.CARD[name] = card
	Cards.FX[name] = made[0]
	Cards.RANKED[name] = [made[0], made[0], made[0]]
	return name


## The behaviour and text of two parts together; `a` leads.
static func _fused(a: Dictionary, b: Dictionary, once: bool) -> Array:
	var na: String = a.name
	var nb: String = b.name
	match a.fx.k + "+" + b.fx.k:
		"turret+turret":
			return [merge_turrets(a.fx, b.fx, a.cost, b.cost),
				"One turret with the damage and shot effects of both " + na + " and " + nb + ", and the longer range of the two."]
		"turret+fort":
			return [_with(a, { "under": nb }), na + " with " + nb + " on the same pad. " + nb + " activates at once and lasts as long as the turret stands."]
		"turret+equip":
			return [_with(a, { "built": nb }), na + " with " + nb + " built in. The effect of " + nb + " is doubled."]
		"turret+spell":
			return [_with(a, { "cast": { "name": nb, "pow": 0.5 } }), na + " that also casts " + nb + " once a wave, at half strength."]
		"fort+fort":
			var last := maxf(a.fx.get("last", 9.0), b.fx.get("last", 9.0))
			return [_with(a, { "also": nb, "last": last, "arm": minf(a.fx.get("arm", 1.0), b.fx.get("arm", 1.0)) }),
				na + " and " + nb + " on the same pad. Both last as long as the longer of the two."]
		"fort+equip":
			return [_with(a, { "gives": nb }), na + " that also gives the effect of " + nb + " to the turrets in range."]
		"fort+spell":
			return [_with(a, { "armNow": true, "cast": { "name": nb, "pow": 0.5 } }), na + " that activates at once and also casts " + nb + " once a wave, at half strength."]
		"equip+equip":
			return [_with(a, { "also": nb }), "One equip with the effects of both " + na + " and " + nb + "."]
		"equip+spell":
			return [_with(a, { "shotCast": { "name": nb, "pow": 0.25, "every": 10.0 } }), na + ". Every 10th shot also casts " + nb + " at quarter strength."]
	return [_both_spells(a, b, once), "Casts " + na + " and " + nb + " together, and counts as 2 links of the Chain."]


static func _with(part: Dictionary, more: Dictionary) -> Dictionary:
	return part.fx.merged(more, true)


## Two spells in one: what it aims at and shows is the more of the two.
static func _both_spells(a: Dictionary, b: Dictionary, once: bool) -> Dictionary:
	var fx := { "k": "spell", "both": [a.name, b.name] }
	if once: fx.spent = true
	var front := 0.0
	for part in [a.fx, b.fx]:
		front = maxf(front, part.get("front", part.get("nearest", part.get("rain", {}).get("front", 0.0))))
	if front: fx.front = front
	elif a.fx.get("toughest") or b.fx.get("toughest"): fx.toughest = true
	var dmg: float = a.fx.get("dmg", 0.0) + b.fx.get("dmg", 0.0)
	if dmg: fx.dmg = dmg
	if a.fx.get("on") != null or b.fx.get("on") != null: fx.on = add_on(a.fx.get("on"), b.fx.get("on"))
	return fx


## A Seed fused with a turret or another Seed: it grows, in the longer time of the two, into the fused turret.
static func _fused_seed(a: Dictionary, b: Dictionary, by: String, ranks) -> Array:
	var sow_a = a.fx.get("sow")
	var sow_b = b.fx.get("sow") if b.fx.k == "turret" else null
	var into := define_fusion(fusion_name(sow_a.into if sow_a != null else a.name, sow_b.into if sow_b != null else b.name, by), ranks)
	var sow: Dictionary = sow_a if sow_b == null or sow_a != null and sow_a.n >= sow_b.n else sow_b
	var text: String = Cards.CARD[into].text.trim_suffix(" One use per siege.")
	return [_with(a if sow_a != null else b, { "sow": sow.merged({ "into": into }, true) }),
		"In " + J.s(sow.n) + (" wave" if sow.n == 1.0 else " waves") + ": becomes a fused turret. " + text]


## The fused card two parts make with a Fuse spell.
static func fusion_name(a: String, b: String, by: String) -> String:
	return a + JOIN + b + BY + by


## Register a fused card (at this siege's ranks); a fused wall or low-profile turret stays one.
static func learn_fusion(s: Dictionary, name: String) -> String:
	define_fusion(name, s.ranks)
	var lead = Cards.CARD.get(name, {}).get("fused")
	if lead == null: return name
	var turret: bool = Cards.FX[name].k == "turret"
	if Cards.FX[name].k == "fort" and Fx.WALLS.has(lead[0]): Fx.WALLS[name] = true
	if Fx.LOW.has(lead[0]) and (not turret or Fx.LOW.has(lead[1]) or Cards.FX.get(lead[1], {}).get("k") != "turret"): Fx.LOW[name] = true
	var into = Cards.FX[name].get("sow", {}).get("into")
	if into: learn_fusion(s, into)
	return name


## Every card that can be fused now: hand and board, but never an X-cost card, a Fuse spell, a fused card or a Leviathan copy.
static func part_list(s: Dictionary, self_: Dictionary) -> Array:
	var ok: Callable = func(c):
		var f = Fx.of(s, c.name)
		if f.is_empty() or is_same(c, self_) or c.get("vanish") or is_fused(c.name) or Fx.is_x(c): return false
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
	var pair = valid_parts(s, c, fx, Aim.cur_pick.parts) if Aim.cur_pick.get("parts") != null else auto_parts(s, c, fx)
	var how: Dictionary = fx.fuse
	if pair == null:
		return
	var a: Dictionary = pair[0]
	var b: Dictionary = pair[1]
	var name: String = learn_fusion(s, fusion_name(a.name, b.name, c.name))
	var stays: Callable = func(c): return how.spends != "parts" or (c.uid != a.card.uid and c.uid != b.card.uid)
	var to_discard: Callable = func(cs): s.discard.append_array(Piles.home(cs).filter(stays).map(Piles.fresh))
	for p in pair:
		if p.at.get("pad") != null:
			var i: float = p.at.pad
			var t = s.slots[i]
			var f = s.back[i]
			if t != null:
				to_discard.call([t.card] + t.copies + t.equips)
				s.slots[i] = null
				for e in s.enemies:
					if e.get("tgt") == i:
						e.tgt = null
			elif f != null:
				Board.un_fort(s, f)
				to_discard.call([f.card] + f.copies + f.get("gear", []))
				s.back[i] = null
				Mana.forts_changed(s)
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
		out.rip = a.card.get("rip", 0.0) + b.card.get("rip", 0.0)
	to_discard.call(used)
	s.hand.append(out)
	Ledger.note(s.led, "fuse")
	s.fx.append({ "e": "say", "title": c.name, "text": a.name + " and " + b.name + " are fused into this card." })
	for k in ceili(how.get("draw", 0.0)):
		Piles.draw_one(s)
