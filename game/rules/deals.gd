class_name Deals
## Level 15: the bargains of deal_list.gd at work. Every word that begins with "deal" is read here, and the places where the battle
## asks for one (a hit, a turret's numbers, a Trap's numbers, a lost life) call in from their own files.

static var at := 15.0  ## the level a building makes its bargain at; a simulation can change it


## Everything that stands and has made a bargain: [building, pad, its effect].
static func made(s: Dictionary) -> Array:
	var out := []
	for i in s.slots.size():
		var on = J.nn(s.slots[i], s.back[i])
		if on != null and Evo.is_deal(on.card.name) and on.get("on") != false: out.append([on, i, Fx.of(s, on.card.name)])
	return out


## The first that has this word, or null.
static func with(s: Dictionary, word: String) -> Variant:
	if not any(s): return null
	return J.find(made(s), func(d): return d[2].get(word))


## The word of all that have it, multiplied (1 when nobody does).
static func times(s: Dictionary, word: String) -> float:
	var x := 1.0
	if any(s): for d in made(s): x *= d[2].get(word, 1.0)
	return x


## Most sieges never see one, and the battle asks often.
static func any(s: Dictionary) -> bool:
	return s.get("deals", 0.0) > 0.0


# ---------------- the clock ----------------
## Is a building with a beat awake now? It works and sleeps by turns from the moment of its bargain.
static func awake(s: Dictionary, on: Dictionary, beat: Dictionary) -> bool:
	return fmod(s.t - on.get("dealT", 0.0), beat.on + beat.off) < beat.on


## What a beat makes of its speed or strength now.
static func pulse(s: Dictionary, on: Dictionary, fx: Dictionary) -> float:
	var beat = fx.get("dealBeat")
	return 1.0 if not beat else beat.rate if awake(s, on, beat) else beat.rest


## Does it do nothing for the moment, after what it did?
static func rests(s: Dictionary, on: Dictionary) -> bool:
	if on.get("restTo", 0.0) > s.t: return true
	return Evo.is_deal(on.card.name) and not on.has("equips") and pulse(s, on, Fx.of(s, on.card.name)) == 0.0


## How far a building with a bargain reaches, and whom it has in range.
static func far(s: Dictionary, on: Dictionary, pad: int) -> float:
	return Reach.reach_at(s, pad) if on.has("equips") else Reach.trap_reach_of(s, on)


static func in_reach(s: Dictionary, on: Dictionary, pad: int) -> Array:
	return Lane.in_area(s, Lane.pad_at(s, pad), far(s, on, pad))


static func has_in_reach(s: Dictionary, d: Array, e: Dictionary) -> bool:
	return RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, d[1]), Num.N.laneWidth) <= far(s, d[0], d[1])


# ---------------- a turret's numbers ----------------
## Turrets that stand in the range of a tyrant and stopped shooting, as { pad: the tyrant's pad }.
static func silenced(s: Dictionary) -> Dictionary:
	var out := {}
	for d in made(s) if any(s) else []:
		if not d[2].get("dealTyrant") or s.slots[d[1]] == null: continue
		for j in _subjects(s, d): if not out.has(j): out[j] = d[1]
	return out


static func _subjects(s: Dictionary, d: Array) -> Array:
	return Reach.near(s, d[1], Reach.reach_at(s, d[1])).filter(func(j):
		var fx := Fx.of(s, s.slots[j].card.name)
		if fx.get("dealTyrant"): return false
		if not d[2].get("dealOnly"): return true
		return Runes.element(s, s.slots[j].card.merged({ "name": Evo.base(s.slots[j].card.name) }, true)) == d[2].dealOnly)


## What its bargain makes of a turret's numbers. `c` is Turrets.tower_ctx().
static func on_turret(s: Dictionary, i: float, k: Dictionary, c: Dictionary) -> void:
	var fx: Dictionary = k.fx
	var tu: Dictionary = k.tu
	var x: float = c.dealt * (c.king[1] if c.king[0] == int(i) else 1.0)
	if not Shields.of(tu): x *= c.bare
	if c.law: x *= c.law.x if Fx.grows_t(s, tu) else c.law.else
	k.rate *= c.breath.get(int(i), 1.0)
	if Evo.is_deal(tu.card.name):
		x *= _strength(s, tu, fx) * _company(s, i, fx)
		for st in fx.get("dealOn", {}): if k.on.get(st): k.on[st] *= fx.dealOn[st]
		if fx.has("dealFrozen"): x *= 1.0 + fx.dealFrozen.each * c.frozen if c.frozen else fx.dealFrozen.else
		if fx.has("dealSun"): x *= 1.0 + tu.get("sun", 0.0)
		if fx.get("dealMute"): k.rate = 0.0
		if fx.has("dealHand"):
			x *= 1.0 + fx.dealHand.x * s.hand.size()
			if s.hand.size() < fx.dealHand.least: k.rate *= fx.dealHand.rate
		if fx.has("dealDrunk"): k.rate *= fx.dealDrunk.rate if tu.get("drunkTo", 0.0) > s.t else fx.dealDrunk.rest
		if not fx.get("bell"): k.rate *= pulse(s, tu, fx)
	k.shotDmg *= x
	k.perBurn *= x
	k.power *= x
	if fx.get("dealTyrant") and Lane.placed(s, i) and k.rate > 0.0:
		var all := 0.0
		for j in c.quiet: if c.quiet[j] == int(i): all += c.taken.get(j, 0.0)
		k.shotDmg += fx.dealTyrant * all / k.rate / maxf(0.01, k.mul)
	if tu.get("fed") and k.rate > 0.0: k.shotDmg += tu.fed / k.rate / maxf(0.01, k.mul)  # The Warwolf's meals


## How strong a lone wolf is: with no other turret in range, or on the map.
static func _company(s: Dictionary, i: float, fx: Dictionary) -> float:
	var how = fx.get("dealAlone")
	if how == null or not Lane.placed(s, i): return 1.0
	return how.x if not Reach.near(s, int(i), INF if how.get("all") else Reach.reach_at(s, i)) else how.else


## How many times as strong a building is by its bargain, for what counts the same on turrets and Traps.
static func _strength(s: Dictionary, on: Dictionary, fx: Dictionary) -> float:
	var x: float = fx.get("dealX", 1.0) + fx.get("dealBled", 0.0) * bled(s) + fx.get("dealEats", 0.0) * on.get("ate", 0.0)
	x += fx.get("dealMelts", 0.0) * on.get("melted", 0.0) + fx.get("dealGains", 0.0) * on.get("beats", 0.0) + fx.get("dealCrown", 0.0) * on.get("outlived", 0.0)
	if fx.has("dealCrowd"):
		var n: float = on.get("crowd", 0.0)
		x *= 1.0 + fx.dealCrowd.each * n if n >= fx.dealCrowd.few else fx.dealCrowd.x
	if fx.has("dealPatience"): x *= on.patience if on.get("patience") else fx.dealPatience.else
	if fx.has("dealBrink"): x *= fx.dealBrink.x if s.fort.hp < fx.dealBrink.under else fx.dealBrink.else
	if fx.get("dealButcher"): x *= on.get("butchered", 0.0) * fx.dealButcher + 1.0 if on.get("butchered") else 0.5
	return x


## What a bargain makes of a Trap's numbers.
static func on_trap(s: Dictionary, f: Dictionary, h: Dictionary) -> void:
	var fx := Fx.of(s, f.card.name)
	var x := _strength(s, f, fx)
	if not fx.get("monument"): x *= pulse(s, f, fx)
	if fx.has("dealShuts"): x *= fx.dealShuts.x if _phase(s, f, fx.dealShuts) == 0 else 0.0 if _phase(s, f, fx.dealShuts) == 1 else 1.0
	h.dps *= x
	h.dmg *= x
	h.on = pulls(fx, h.on)
	for st in fx.get("dealOn", {}): if h.on.get(st): h.on[st] *= fx.dealOn[st]
	if fx.has("dealAsh") and h.on.get("burn"): h.on.burn = 1.0 + floorf(f.get("ash", 0.0) / fx.dealAsh)


## The Closing Thorns: 0 while nobody gets through, 1 while it does nothing, 2 for the rest of the time.
static func _phase(s: Dictionary, on: Dictionary, how: Dictionary) -> int:
	return mini(2, int(fmod(s.t - on.get("dealT", 0.0), how.every) / how.secs))


## Is this enemy at a hedge that lets nobody through?
static func shut(s: Dictionary, e: Dictionary) -> bool:
	for d in made(s): if d[2].has("dealShuts") and _phase(s, d[0], d[2].dealShuts) == 0 and has_in_reach(s, d, e): return true
	return false


## The strength a Master Key leaves your other Traps. `like`: what a Linchpin copies.
static func ruled(s: Dictionary, f: Dictionary) -> float:
	return 1.0 if f.has("like") else times(s, "dealRule")


## A Trap that covers the whole road for a moment.
static func wide(s: Dictionary, f: Dictionary) -> float:
	var fx := Fx.of(s, f.card.name)
	return 200.0 if fx.get("dealFlood") and awake(s, f, fx.dealBeat) else 0.0


## Are two of your Traps the same? Then a Perfect Machine stands still.
static func alike(s: Dictionary) -> bool:
	var seen := {}
	for p in Lane.forts(s):
		var name := Evo.base(p[0].card.name)
		if Fx.is_monument(s, name): continue
		if seen.has(name): return true
		seen[name] = true
	return false


## The Final Tithe: a mana for each of yours that Grows, and a Growth of each.
static func tithes(s: Dictionary, each: float) -> void:
	Mana.gain_mana(s, floorf(each * Fx.growing(s)))
	for t in s.slots: if t != null and Fx.grows_t(s, t): t.grow = maxf(0.0, t.get("grow", 0.0) - 1.0)
	for f in s.back: if f != null and Fx.grows_f(s, f): f.grow = maxf(0.0, f.get("grow", 0.0) - 1.0)


## Has a Caldera enough Burn for a Burst?
static func full(f: Dictionary, fx: Dictionary) -> bool:
	return f.get("heap", 0.0) >= fx.get("dealHeap", 0.001)


## A pull that goes further, or less far.
static func pulls(fx: Dictionary, on: Dictionary) -> Dictionary:
	return on.merged({ "undertow": on.undertow * fx.dealPull }, true) if fx.has("dealPull") and on.get("undertow") else on


## How many times the damage a turret in the range of a Beacon of Ruin takes.
static func ruin(s: Dictionary, pad: int) -> float:
	var x := 1.0
	if any(s): for d in made(s): if d[2].has("dealRuin") and RealmMap.gap(Lane.pad_at(s, pad), Lane.pad_at(s, d[1]), Num.N.laneWidth) <= d[2].get("watchReach",
		Num.N.monReach): x *= d[2].dealRuin
	return x


## The Affinity a turret counts, with what a bargain adds.
static func aff(s: Dictionary, fx: Dictionary) -> float:
	return fx.get("dealBledAff", 0.0) * bled(s)


## What all turrets share: { dealt: times their damage, bare: without a Shield, king: [pad, times], jealous: { pad: times },
## quiet: who doesn't shoot, taken: their damage }.
static func shared(s: Dictionary, c: Dictionary) -> void:
	c.merge({ "dealt": 1.0, "bare": 1.0, "king": [-1, 1.0], "quiet": {}, "taken": {}, "breath": {}, "law": null, "frozen": 0.0 })
	if not any(s): return
	for d in made(s):
		var fx: Dictionary = d[2]
		if fx.has("dealShielded"): c.bare *= fx.dealShielded
		if fx.get("dealKing"): c.king = [Landless.best_turret(s), fx.dealKing]
		if fx.has("dealLaw"): c.law = fx.dealLaw
		if fx.has("dealFrozen"): c.frozen = float(Lane.live(s).filter(func(e): return Frost.frozen(s, e)).size())
		if fx.has("dealThrone"): c.dealt *= fx.dealThrone.x if _elements(s) >= int(fx.dealThrone.n) else fx.dealThrone.else
		c.dealt *= 1.0 + fx.get("dealBledAll", 0.0) * bled(s) + fx.get("dealHoard", 0.0) * s.mana
		if fx.has("dealPassage"): c.dealt *= 1.0 + fx.dealPassage.each * d[0].get("fell", 0.0)
		if fx.has("dealBreath"): for j in Reach.near(s, d[1], Reach.reach_at(s, d[1])): c.breath[j] = fx.dealBreath if awake(s, d[0], fx.dealBeat) else 0.0
	var quiet := silenced(s)
	for j in quiet: c.taken[j] = Turrets.dps_of(s, Turrets.tower_calc(s, j, c)) / maxf(0.01, Hurt.all_x(s))
	c.quiet = quiet


## The different elements you played in the last 20 seconds.
static func _elements(s: Dictionary) -> int:
	var n := 0
	for el in s.get("els", {}): if s.t - s.els[el] <= Num.N.roundS: n += 1
	return n


## The Watch Fire of a jealous bargain warms only the closest building.
static func warms(s: Dictionary, f: Dictionary, pad: int, to: int) -> float:
	var fx := Fx.of(s, f.card.name)
	if not fx.get("dealJealous"): return 1.0
	return fx.dealJealous if Lane.nearest_pad(s, pad, func(j): return j != pad and (s.slots[j] != null or s.back[j] != null and not Fx.is_monument(s,
		s.back[j].card.name))) == to else 0.0


## A hermit's equip counts so many times.
static func worn(s: Dictionary, t: Dictionary, own: Array) -> Array:
	var n = Fx.of(s, t.card.name).get("dealHermit")
	return own.map(func(q): return J.mix([q, { "part": n, "pow": q.get("pow", 1.0) * n }])) if n else own


# ---------------- a hit ----------------
## How much more a building's hit does to this enemy.
static func vs(fx: Dictionary, e: Dictionary) -> float:
	if not fx.has("dealBig"): return 1.0
	return fx.dealBig if e.get("boss") or e.get("elite") else fx.dealSmall


## What the Burn on an enemy counts for a Pyre Engine, and what is left of it after the shot.
static func burning(fx: Dictionary, e: Dictionary) -> float:
	var x: float = fx.get("dealBurnEats", 1.0)
	return x if not fx.has("dealBurnBig") else fx.dealBurnBig if e.get("boss") or e.get("elite") else fx.dealBurnSmall


static func burnt(s: Dictionary, fx: Dictionary, e: Dictionary) -> void:
	if not fx.get("dealBurnEats") or e.dead: return
	Hurt.collect(s, Hurt.stacks(s, e, "burn"))
	e.st.burn = []


## Winter's Executioner: a frozen enemy that isn't a boss dies of one shot.
static func executes(s: Dictionary, fx: Dictionary, e: Dictionary) -> bool:
	if not fx.get("dealExecutes") or e.get("boss") or not Frost.frozen(s, e): return false
	Hurt.damage(s, e, e.max * 1000.0)
	return true


## What this enemy takes more from everything: it stands in the range of a Knell of the Deep, or frozen in that of a Cruel Mirror.
static func doomed(s: Dictionary, e: Dictionary) -> float:
	var x := 1.0
	for d in made(s):
		if d[2].has("dealDoom") and has_in_reach(s, d, e): x *= d[2].dealDoom
		if d[2].has("dealMirror") and Frost.frozen(s, e) and has_in_reach(s, d, e): x *= d[2].dealMirror
	return x


## How much faster enemies walk for what your buildings were given.
static func haste(s: Dictionary, e: Dictionary) -> float:
	var x := 1.0
	for d in made(s):
		if d[2].has("dealHaste") and (not d[2].has("dealDoom") or not has_in_reach(s, d, e)): x *= d[2].dealHaste
		if d[2].has("dealHasteIn") and has_in_reach(s, d, e): x *= d[2].dealHasteIn
	return x


## A Trap's Burst: how strong it is against this many.
static func mob(fx: Dictionary, n: int) -> float:
	return 1.0 if not fx.has("dealMob") else fx.dealMob.x if n >= fx.dealMob.n else 0.0


## The Greedy Pump is weaker while there is little Affinity.
static func thirsty(s: Dictionary, f: Dictionary, fx: Dictionary) -> float:
	return fx.dealPumps.else if fx.has("dealPumps") and s.aff < fx.dealPumps.least and not f.get("more") else 1.0


## The Long Drop takes the healthiest of them whole, but no boss.
static func swallows(s: Dictionary, f: Dictionary, hit: Array) -> void:
	var of: Array = J.sort(hit.filter(func(e): return not e.dead and not e.get("boss")), func(a, b): return b.hp - a.hp)
	if of.is_empty(): return
	f.kills = f.get("kills", 0.0) + 1.0
	Hurt.damage(s, of[0], of[0].max * 1000.0)


## The lives lost in this siege.
static func bled(s: Dictionary) -> float:
	return s.get("bled", 0.0)


# ---------------- crystals, cards ----------------
## The most cards you hold.
static func holds(s: Dictionary) -> float:
	var n: float = Num.N.handMax
	for d in made(s): n = minf(n, d[2].get("dealHold", n))
	return n


## The most Affinity you hold.
static func aff_most(s: Dictionary) -> float:
	var n := INF
	if any(s): for d in made(s): n = minf(n, d[2].get("dealAffMost", n))
	return n


const CHEAP_FROM := 3.0  ## The Narrow Cup: cards that cost so much

## What a card of this cost costs less.
static func cheaper(s: Dictionary, c: Dictionary, cost: float) -> float:
	var n := 0.0
	if any(s): for d in made(s):
		if cost >= CHEAP_FROM: n += d[2].get("dealCheap", 0.0)
		if d[2].has("dealHouse") and Runes.element(s, c) != "Neutral": n += -d[2].dealHouse if Runes.has_el(s, c, "Water") else d[2].dealHouse
	return n


## The Red Ledger: the lives that pay for what is missing of a cost, or -1 when they can't. The last life never pays.
static func ledger(s: Dictionary, cost: float) -> float:
	var book = with(s, "dealLedger")
	if book == null: return -1.0
	var n := ceilf(ceilf(cost - s.mana) / book[2].dealLedger)
	return n if n < s.fort.hp else -1.0


static func owes(s: Dictionary, n: float) -> void:
	Board.shrink(s, n)
	s.fx.append({ "e": "say", "title": "The Red Ledger", "text": "%d %s paid for the ◆ you were short of." % [n, "life" if n == 1.0 else "lives"] })
	DealActs.lives_lost(s, n)


## A Water Surge strikes for a Great Fountain: how many times its damage.
static func surge_x(tu: Dictionary, fx: Dictionary) -> float:
	if not fx.has("dealSaved"): return 1.0
	tu.saved = tu.get("saved", 0.0) + 1.0
	return fx.dealSaved.x if fmod(tu.saved, fx.dealSaved.nth) == 0.0 else 0.0


## A bargain is made or undone: what counts for the whole castle changes.
static func settle(s: Dictionary) -> void:
	s.deals = standing(s)
	s.handMax = holds(s)
	var now := times(s, "dealFrail")
	if now == s.get("frail", 1.0): return
	s.frail = now
	for t in s.slots:
		if t == null: continue
		var part: float = t.hp / maxf(1.0, t.max)
		Board.rehp(s, t)
		t.hp = t.max * part


## A turret's part of its health while a bargain makes the others frail.
static func frail(s: Dictionary, name: String) -> float:
	return s.get("frail", 1.0) if not Fx.of(s, name).get("dealFrail") else 1.0


static func standing(s: Dictionary) -> float:
	var n := 0.0
	for row in [s.slots, s.back]: for on in row: if on != null and Evo.is_deal(on.card.name): n += 1.0
	return n


## The Drowned Choir and the Knife of the Sun: a card they made free, or Stoked, is spent.
static func spent(s: Dictionary, c: Dictionary, word: String) -> void:
	if c.get("vanish") or with(s, word) == null: return
	Piles.gone(s, c)
	c.vanish = true


## A Trap went off: what it has gathered by waiting is gone.
static func went_off(f: Dictionary, fx: Dictionary) -> void:
	if fx.has("dealGains"): f.beats = f.get("beats", 0.0) + 1.0
	if not fx.has("dealPatience"): return
	f.patience = 0.0
	f.waited = 0.0
