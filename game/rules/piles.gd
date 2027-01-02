class_name Piles
## The hand, the deck and the discard pile: what cards cost, and how they are drawn, found and put back.


static func cost_of(s: Dictionary, c: Dictionary) -> float:
	var printed = printed_cost(s, c)
	if printed is String or c.get("fade"): return 0.0
	return 0.0 if c.get("rune", "") in Runes.ZERO else _mana(s, c, printed) + Runes.toll(s, c)


static func _mana(s: Dictionary, c: Dictionary, printed: Variant) -> float:
	if _free(s, c, Fx.of(s, c.name)): return 0.0
	# Blaze: the next card costs 1 more. Stoke: double
	var cost := _price(s, c, J.nn(printed, 0.0), 1.0 if s.blaze > 0.0 or c.get("blaze") else 0.0)
	if Runes.has(c, "Rogus"): return maxf(cost * 2.0, cost + 2.0)
	if s.stoke <= 0.0: return cost
	return cost + 2.0 if Runes.has(c, "Carbo") and stoke_tax(s) > 1.0 else cost * stoke_tax(s)


## What a card that costs 0 because of its rune would cost without it.
static func cost_without(s: Dictionary, c: Dictionary) -> float:
	return _mana(s, c, printed_cost(s, c))


## Does this card cost nothing if it is the next one? An epic equip that came back costs its mana also under the Clumsy Smith, or one
## card could be played without end.
static func _free(s: Dictionary, c: Dictionary, fx: Dictionary) -> bool:
	if fx.get("k") == "spell" and s.eff.firstSpellFree and not s.spell0: return true  # First Words (deed perk)
	if Omens.on(s, "smith") and fx.get("k") == "equip" and not c.get("home"): return true
	if s.sp.freeNext or s.free > 0.0: return true  # Still Water, The Deep Spring
	return false


## What a card counts in a fusion: its cost now (an X is 0), without what waits for the next card you play. On the map only its own.
static func counted(s: Dictionary, c: Dictionary, in_hand: bool) -> float:
	var printed = Cards.ranked_cost(own_name(c), Fx.rank_in(s, c.name))
	if not printed is float: return 0.0
	return _price(s, c, printed, 0.0) if in_hand else printed - minf(0.0, c.get("pdisc", 0.0))


## A cost with every discount and what makes cards dearer.
static func _price(s: Dictionary, c: Dictionary, base: float, tax: float) -> float:
	var fx := Fx.of(s, c.name)
	base = Epic.price(s, fx, base)
	var less: float = s.nextDisc + c.get("pdisc", 0.0) + (1.0 if s.quick > 0.0 else 0.0) + (1.0 if s.well > 0.0 else 0.0) + Deals.cheaper(s, c, base)
	less += Runes.less(s, c)
	if fx.get("k") == "turret": less += s.nextTurretDisc + (s.eff.firstTowerDisc if s.sp.towerWave != s.wave else 0.0)
	var fashion := Omens.fashion(s, c.name)
	less -= minf(0.0, fashion)
	tax += maxf(0.0, fashion) + (s.eff.tax.get(fx.k) if fx else 0.0)
	if s.sp.cardWave != s.wave: tax += s.eff.firstCardTax  # Sunken Crown
	# Common Cause: Neutral cards 1 cheaper with no Affinity
	var common := 0.0
	if s.sk.get("Common Cause") and s.aff == 0.0 and Runes.element(s, c) == "Neutral": common = 1.0
	# discounts never take a card below 1 mana (printed 0s stay 0), so no loop is free; Bone Dice and Sunken Crown (heirlooms) do
	var least: float = 0.0 if c.disc >= 99.0 else minf(1.0, base)
	var cost := maxf(least, base + tax - c.disc - less - common)
	return minf(cost, 1.0) if c.get("cheapTo", -1.0) > Flow.now(s) else cost


## The printed cost (rank included), for showing when a card got cheaper.
static func printed_cost(s: Dictionary, c: Dictionary):
	return Cards.ranked_cost(c.name, Fx.rank_in(s, c.name))


## The mana an All-in (X) card spends if played now: all of it (Last Coin keeps 1).
static func x_paid(s: Dictionary) -> float:
	return s.mana - (1.0 if s.sk.get("Last Coin") and s.mana > 1.0 else 0.0)


static func can_afford(s: Dictionary, c: Dictionary) -> bool:
	if c.get("crow"): return false  # the Tattered Man's
	if c.get("rune") and not Runes.playable(s, c): return false
	if Fx.is_x(c): return s.mana >= 1.0 + Runes.toll(s, c)
	var cost := cost_of(s, c)
	return s.mana >= cost or Frost.shortfall(s, cost) >= 0.0 or Deals.ledger(s, cost) >= 0.0


## What the Sun Altars working now multiply a Stoked card by.
static func sun_altars(s: Dictionary) -> Array:
	return Lane.forts(s).filter(func(p): return Fx.trap_on(p[0]) and Fx.of(s, p[0].card.name).get("sunAltar")).map(func(p): return altar_x(s, p[0]))


## A Sun Altar's own Stoke, stronger with each level.
static func altar_x(s: Dictionary, f: Dictionary) -> float:
	return Fx.of(s, f.card.name).get("stokeX", 3.0) + Num.N.altarLevel * (f.lvl - 1.0)


## What a Stoke does to the cost of the next card, and to what an All-in card pays for a point: double, or nothing with a Sun Altar.
static func stoke_tax(s: Dictionary) -> float:
	return 1.0 if sun_altars(s) else 2.0


## What a Stoke multiplies the next card by: ×3, Sunforged ×4, a rank 3 Sun Altar ×3.5 (the best of them).
static func stoke_x(s: Dictionary) -> float:
	return ([4.0 if s.sk.get("Sunforged") else 3.0] + sun_altars(s)).max()


## The n dearest cards in hand cost 1 less. A discount is for one card, never for the whole hand (docs/DESIGN.md, Balance).
static func discount_max(s: Dictionary, n: float) -> void:
	discount_dearest(s, s.hand, n)


static func discount_dearest(s: Dictionary, among: Array, n: float) -> void:
	var list: Array = J.sort(among.filter(func(h): return not Fx.is_x(h)), func(a, b): return cost_of(s, b) - cost_of(s, a))
	for c in list.slice(0, int(n)): c.disc += 1.0


## How many cards have to leave the hand before the next one can come: 0 while there is room.
static func over(s: Dictionary) -> int:
	return maxi(0, s.hand.size() - int(s.handMax) + 1)


## The card that comes with the clock: the only one that waits while the hand is full.
static func draw_one(s: Dictionary) -> Variant:
	return draw(s) if s.hand.size() < s.handMax else null


## A card, a relic, a skill or a Surge draws: a full hand doesn't stop it, and neither does it stop anything else that gives a card.
static func draw(s: Dictionary) -> Variant:
	if not s.deck:
		# the discard pile reshuffles once a wave: a draw engine can run through the deck, not around it forever
		if not s.discard or s.shuffleWave == s.wave:
			return null
		s.shuffleWave = s.wave
		s.deck = shuffle(s, s.discard.map(clean))
		s.discard = []
		if Fx.has_line(s, "Second Sight"):
			s.mana = maxf(0.0, s.mana - 2.0)  # Second Sight: reshuffling costs 2 mana
	var c: Dictionary = s.deck.pop_back()
	s.hand.append(c)
	if Runes.has(c, "Nuntius"): draw(s)
	return c


## Take a card to the hand (Seek, Recall, Pearl Diver).
static func take(s: Dictionary, from: Array, i: float):
	if i < 0.0:
		return null
	var c = from.pop_at(int(i))
	c.disc = 0.0
	s.hand.append(c)
	return c


## The name of a card that stands: that of the Seed it grew from, or without the form it took.
static func own_name(c: Dictionary) -> String:
	return J.orr(c.get("sprout"), c.name)


## Does this card Fade: is it gone for this siege once it is discarded, for no mana? One-time cards and the free copies of epic spells do.
static func fades(c: Dictionary) -> bool:
	return c.get("fade", false) or Gifts.is_gift(c.name)


## A card from the hand is discarded.
static func discard(s: Dictionary, c: Dictionary) -> void:
	if fades(c): burn(s, c)
	else: to_pile([c], s.discard)


## A card that something made goes to the hand.
static func to_hand(s: Dictionary, c: Dictionary) -> void:
	s.hand.append(c)


## A sprouted turret's card is its Seed again.
static func as_seed(c: Dictionary) -> Dictionary:
	return J.lay([c, { "name": c.sprout, "sprout": null }]) if c.get("sprout") else c


## What a card has only while it is in the hand or as it was last played. All else on it is its own for the siege.
const PASSING := ["rip", "blaze", "boost", "held", "pow", "more", "stoke", "x", "cheapTo", "crow", "hotTo", "home", "inAt", "part", "over", "atLvl", "castAt"]


## A card as it leaves the hand or the map.
static func clean(c: Dictionary) -> Dictionary:
	c = as_seed(c)
	c.disc = 0.0
	for k in PASSING: if k != "rip" or not Runes.has(c, "Profundus"): c.erase(k)
	return c


## A building or equip is played: its card goes to the discard pile at once, and a stand-in for it stays on the map. An imbued one stays
## itself, or its powers would be in two places. An epic equip goes back to the hand instead, also an imbued one, and so does a card with the
## rune Reditus. A card with a rune that spends it is gone.
static func stand_in(s: Dictionary, c: Dictionary) -> Dictionary:
	var again := Epic.comes_back(c.name) or Runes.has(c, "Reditus")
	if c.get("vanish") or c.get("imb") and not again: return c
	var on := J.mix([c, { "uid": J.post(s, "uid", 1.0), "vanish": true, "of": c.uid }])
	for k in ["lv0", "grow0", "grows0", "lost", "bite"]: c.erase(k)
	if c.get("rune", "") in Runes.SPENT:
		s.ash.append(clean(c))
		return on
	to_pile([c], s.hand if again else s.discard)
	if again: s.hand[-1].home = true
	return on


## Takes the card of a stand-in out of the pile it is in, or null when it is gone. Any other card is its own.
static func fetch(s: Dictionary, c: Dictionary) -> Variant:
	if c.get("of") == null:
		if c.get("vanish"): return null
		return c
	for pile in [s.discard, s.deck, s.hand]:
		var i := J.find_ix(pile, func(x): return x.uid == c.of)
		if i >= 0: return pile.pop_at(int(i)).duplicate(true)  # a look ahead shares the cards of the piles
	return null


## The one way for cards from the hand or the map into a pile, or back into the hand.
static func to_pile(cards: Array, pile: Array) -> void:
	for c in cards: if not c.get("vanish"): pile.append(clean(c))


## Cards that come back to the hand.
static func back_home(s: Dictionary, cards: Array) -> void:
	for c in cards:
		c = fetch(s, c)
		if c != null: to_pile([c], s.hand)


## A card is spent: it is gone until the next siege, and can be seen in the Spent pile. A copy that was never part of the deck is not.
static func burn(s: Dictionary, c: Dictionary) -> void:
	var card = fetch(s, c)
	if card != null: s.ash.append(clean(card))


## The same for a card that is on its way somewhere: a copy of it lies in the Spent pile.
static func gone(s: Dictionary, c: Dictionary) -> void:
	s.ash.append(clean(c.duplicate(true)))


## Does a card Ripen in hand: its own text, or Ripen given by Patience, Fallow Field or the Almanac (a card that boosts a keyword gives it).
static func ripens(s: Dictionary, c: Dictionary) -> bool:
	return c.get("ripen") or c.get("rune", "") in ["Humus", "Profundus"] or Fx.of(s, c.name).get("ripen")


## The best card in the deck for a Seek: the dearest you could play with full mana (never the card that is seeking).
static func seek_ix(s: Dictionary, q: Dictionary, self_: String) -> float:
	var best: float = -1.0
	var v: float = -1.0
	for i in s.deck.size():
		var d = s.deck[i]
		var fx = Fx.of(s, d.name)
		if fx.is_empty() or d.name == self_:
			continue
		if q.k == "fort" and Fx.is_monument(s, d.name):
			continue  # "Take a Trap"
		var wanted: bool = fx.k == "turret" and fx.get("sow") != null if q.k == "seed" else fx.k == q.k
		if not wanted:
			continue
		if q.get("el") and not Runes.has_el(s, d, q.el):
			continue
		var c: float = cost_of(s, d)
		var w: float = (c if c <= s.manaMax else 0.0) + (0.5 if fx.k == "spell" and Cards.deals_damage(fx) else 0.0)
		if w > v:
			v = w
			best = i
	return best


## What a Recall takes from the discard pile: your last other Water spell; the dearest Fire spell; the dearest building. Never another Recall card.
static func recall_ix(s: Dictionary, what: String, self_: String) -> float:
	var ok: Callable = func(d):
		var fx = Fx.of(s, d.name)
		return d.name != self_ and not (fx.get("k") == "spell" and fx.get("recall"))
	if what == "lastWater":
		for i in range(s.discard.size() - 1, -1, -1):
			if Runes.has_el(s, s.discard[i], "Water") and Fx.of(s, s.discard[i].name).get("k") == "spell" and ok.call(s.discard[i]): return i
		return -1.0
	var best: float = -1.0
	var v: float = -1.0
	for i in s.discard.size():
		var d = s.discard[i]
		var fx = Fx.of(s, d.name)
		if not ok.call(d) or (fx.get("k") != "spell" or not Runes.has_el(s, d, "Fire") if what == "fire" else not fx.get("k") in ["turret", "fort"]):
			continue
		var c: float = Fx.cost_n(s, d.name)
		if c > v:
			v = c
			best = i
	return best


static func shuffle(s: Dictionary, a: Array) -> Array:
	for i in range(a.size() - 1, 0, -1):
		var j: float = s.r.pick(i + 1.0)
		var held = a[i]
		a[i] = a[j]
		a[j] = held
	return a


## A first-hour lesson adds cards mid-siege: they are shuffled into the deck.
static func shuffle_in(s: Dictionary, names: Array) -> void:
	for n in names:
		s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), Fx.inst(s, n))


## One card a draw can go back for a new one.
static func swap(s: Dictionary, i: int) -> bool:
	if s.over or not s.swap or i < 0 or i >= s.hand.size() or s.deck.size() + s.discard.size() == 0: return false
	if fades(s.hand[i]) and not s.deck and (not s.discard or s.shuffleWave == s.wave): return false  # it can't go under the deck to come back
	s.swap = false
	var c: Dictionary = s.hand.pop_at(i)
	var got = draw(s)
	if got == null: s.deck.insert(0, clean(c))
	else: discard(s, c)
	if got == null: got = draw(s)
	Ledger.note(s.led, "swap")
	s.fx.append({ "e": "swapped", "uid": got.uid if got != null else 0.0, "name": c.name })
	return true


## A new hand for 2 crystals: as many cards as it held, from the whole deck, shuffled. Cards that Fade stay in it.
static func reshuffle(s: Dictionary) -> bool:
	var old: Array = s.hand.filter(func(c): return not fades(c))
	if s.over or s.mana < Pads.SHUFFLE or not old: return false
	s.mana -= Pads.SHUFFLE
	var n: int = s.hand.size()
	s.hand = s.hand.filter(fades)
	s.deck = shuffle(s, s.deck + s.discard.map(clean))
	s.discard = []
	while s.hand.size() < n and s.deck: s.hand.append(s.deck.pop_back())
	to_pile(old, s.discard)
	while s.hand.size() < n and s.discard: s.hand.append(s.discard.pop_back())
	Ledger.note(s.led, "shuffle")
	s.fx.append({ "e": "newhand", "n": float(n) })
	return true


## The next few cards of the deck, top first (Second Sight).
static func peek(s: Dictionary, n: float) -> Array:
	var top: Array = J.slice(s.deck, -n)
	top.reverse()
	return top


## A castle that skipped waves is still building: its Traps are ready at once.
static func building_ahead(s: Dictionary) -> bool:
	return s.ahead != null and not s.begun


## While it builds, each card played brings the next one from the deck that is not a spell: there is nothing to cast at yet.
static func draw_to_build(s: Dictionary) -> void:
	if s.sp.imbued and s.hand.size() + 1.0 >= s.handMax: return  # the imbued card takes a place
	for i in range(s.deck.size() - 1, -1, -1):
		if Cards.CARD.get(s.deck[i].name, {}).get("type") == "Spell" or s.hand.size() >= s.handMax: continue
		s.hand.append(s.deck.pop_at(i))
		s.ahead.draws -= 1.0
		return
