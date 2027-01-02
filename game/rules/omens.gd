class_name Omens
## An Omen bends one rule for a whole siege. Everything an Omen does is in this file; the rules ask here at the places an Omen
## touches. A siege without one has omen "" and plays as it always did.
##
## What each does in the odd cases is written beside it, and tests/omens.gd holds it to that.

const ORDER := ["payday", "helping", "chairs", "slate", "giants", "toy", "sneak", "feet", "variety", "twins", "smith", "star"]
const NAME := { "payday": "Payday", "helping": "Second Helping", "chairs": "Musical Chairs", "slate": "Clean Slate", "giants": "Giants and Mice",
	"toy": "New Toy", "sneak": "Sneak Preview", "feet": "Cold Feet", "variety": "Variety Show", "twins": "Two for One", "smith": "Clumsy Smith",
	"star": "Main Character" }
const SAY := {
	"payday": "%s mana is added every %ss, instead of 1 mana every %ss. Your maximum mana is doubled from %s to %s.",
	"helping": "Every 2nd enemy and every boss gets up once more after dying, with 10% of its health.",
	"chairs": "Every 60s, two random turrets swap places and are stunned for 5s.",
	"slate": "Every 20s, your hand is replaced with the same number of new cards.",
	"giants": "Enemies alternate between groups of a few giants with increased health and damage, and swarms of enemies with reduced health and damage.",
	"toy": "The last turret you built or leveled up deals 50% more damage. All your other turrets deal 50% less damage.",
	"sneak": "Bosses have 2× health. Bosses first walk down the path without attacking or taking down the fortress, then walk down again.",
	"feet": "All enemies walk 30% faster, but walk backwards for 3s every 20s.",
	"variety": "A card costs 1 less if the last card you played has another type, and 3 more if the last card has the same type. Each group of enemies also has Swift, Armoured or Ranged enemies, or comes in a swarm.",
	"twins": "Every turret you build is copied for free onto the closest empty pad. All your turrets have 50% less health and deal 30% less damage.",
	"smith": "Equips cost 0, but go on random turrets. An epic Equip back in your hand has its full cost. Turrets without an equip deal 40% less damage.",
	"star": "Your hero has twice the health and damage, and enemies attack your hero first. Your turrets deal 40% less damage.",
}
const ALWAYS := "Enemies have 60% more health, deal 60% more damage and give 40% more XP."  ## what all Omens have in common


const TOUGH := 1.6  ## times the health and attack of every enemy, whatever the Omen
const LEARNED := 1.4  ## times the XP of a kill; a siege under an Omen ends sooner, and this makes up for them
const PAY_EVERY := 2.0  ## rounds
const TIP := 1.0  ## mana on top of a payday
const PURSE := 2.0  ## times the mana you can hold
const REST_HP := 0.1  ## what an enemy gets up with
const LIE := 1.0  ## seconds it lies there; nothing can hit it meanwhile
const CHAIRS_EVERY := 3.0  ## rounds
const BREATH := 5.0  ## seconds after a swap in which the two don't shoot
const FEW := 1.0 / 3.0  ## times the enemies of a band, each as much stronger
const MANY := 2.0
const SLIM := 0.9  ## times the strength of a band of giants or mice, which are harder to fight than they add up to
const TOY := 1.5
const SULK := 0.5
const EARLY := 20.0  ## how many seconds before the elite that comes before it a boss strolls past
const GRAND := 2.0  ## times the health of a boss that strolls past first
const HAD_ENOUGH := 0.4  ## with this share of its health left it runs, so that every boss is still a fight
const RUNS := 4.0
const FEET_EVERY := 20.0
const FEET_FOR := 3.0
const HURRY := 1.3
const SAME := 3.0  ## what a card of the same type costs more
const FRAIL := 0.5
const SHARED := 0.7  ## the damage of each when all come in pairs
const BARE := 0.6  ## the damage of a turret the smith gave nothing
const STAR := 2.0
const EXTRAS := 0.6  ## the damage of the turrets beside the hero
const STAR_REACH := 2.0
const TALL := 1.7  ## how big the hero is drawn; twice as tall would hide the road


## What an Omen does, in words. Payday's numbers are those of this siege: how fast mana comes, and the most you hold.
static func says(s: Dictionary, id: String) -> String:
	if id != "payday": return SAY[id]
	var each := Flow.crystal_s(s)
	var secs: float = PAY_EVERY * Num.N.roundS
	var most: float = s.manaMax / purse(s)
	return SAY.payday % [J.s(floorf(secs / each) + TIP), J.s(secs), J.s(snappedf(each, 0.1)), J.s(most), J.s(most * PURSE)]


static func on(s: Dictionary, id: String) -> bool:
	return s.omen == id


static func begin(s: Dictionary, id: String, from := 1.0) -> void:
	if not NAME.has(id): return
	s.omen = id
	s.om = { "from": from }  # where the marks count from


## Joins the numbers of a siege: at its start, and whenever they are put together anew.
static func effects(s: Dictionary) -> void:
	if on(s, "star"):
		s.eff.heroHp *= STAR
		s.eff.heroDmg *= STAR


## Every enemy of an Omen, as it is made.
static func harden(s: Dictionary, e: Dictionary) -> void:
	e.max *= TOUGH
	e.hp = e.max
	e.atk *= TOUGH
	if on(s, "feet"): e.hurry = HURRY
	if on(s, "helping"):
		s.om.nth = s.om.get("nth", 0.0) + 1.0
		e.again = fmod(s.om.nth, 2.0) == 0.0


## Times the XP of a kill.
static func worth(s: Dictionary) -> float:
	return LEARNED if s.omen else 1.0


## Times the damage of the turret on this pad.
static func strength(s: Dictionary, i: int, t: Dictionary) -> float:
	match s.omen:
		"toy": return TOY if toy(s) == i else SULK
		"twins": return SHARED
		"smith": return BARE if t.equips.is_empty() else 1.0
		"star": return EXTRAS
	return 1.0


## Can this siege have it at all? "" or the reason why not.
static func why_not(id: String, deck: Array, hero: bool) -> String:
	if id == "star" and not hero: return "No hero has joined you yet"
	if id == "smith" and not deck.any(func(n): return Cards.CARD.get(n, {}).get("type") == "Equip"): return "Your deck has no Equips"
	return ""


# ---------------- Payday ----------------
## Only the crystals that fill by themselves wait. What discards, Traps, relics and kills give comes at once.
static func crystal(s: Dictionary) -> float:
	if not on(s, "payday"): return 1.0
	s.om.saved = s.om.get("saved", 0.0) + 1.0
	return 0.0


## The seconds until the next payday.
static func pays_in(s: Dictionary) -> float:
	return maxf(0.0, (PAY_EVERY - fmod(s.sp.calls, PAY_EVERY)) * Num.N.roundS - (s.t - s.roundAt))


## What the next payday gives: all that has been saved by then, and 1 more.
static func pays(s: Dictionary) -> float:
	return s.om.get("saved", 0.0) + TIP + (floorf(s.crystal + pays_in(s) * Flow.crystals(s) + 0.001) if s.begun else 0.0)


static func payday(s: Dictionary) -> void:
	if not on(s, "payday") or fmod(s.sp.calls, PAY_EVERY) != 0.0: return
	var n: float = s.om.get("saved", 0.0) + TIP
	s.om.saved = 0.0
	Mana.gain_mana(s, n)


static func purse(s: Dictionary) -> float:
	return PURSE if on(s, "payday") else 1.0


## How many rounds until something happens that comes every `every` rounds: 1 = with the next one.
static func calls_to(s: Dictionary, every: float) -> float:
	return every - fmod(s.sp.calls, every)


# ---------------- Second Helping ----------------
## Every other enemy, and every boss, that would die lies down, and gets up where it fell with what was on it. It dies once: the XP, the Sparks, what a
## kill gives, a split, a boss's spoils all come when it stays down.
static func gets_up(s: Dictionary, e: Dictionary) -> bool:
	if not on(s, "helping") or e.get("risen") or not (e.get("again") or e.get("boss")): return false
	e.risen = true
	e.hp = e.max * REST_HP
	e.downUntil = s.t + LIE
	e.blocked = false
	e.tgt = null
	var p := Lane.ep(s, e)
	s.fx.append({ "e": "down", "id": e.id, "x": p.x, "y": p.y })
	return true


static func down(s: Dictionary, e: Dictionary) -> bool:
	return e.get("downUntil", -1.0) > s.t


## Nothing can hit it, and nothing can dig it out as it could a Burrowing one.
static func away(s: Dictionary, e: Dictionary) -> bool:
	return e.get("gone") or down(s, e)


## What is left of an enemy, 1 to 0, for the bar of the siege.
static func left(s: Dictionary, e: Dictionary) -> float:
	var now := clampf(e.hp / e.max, 0.0, 1.0)
	return (now + (0.0 if e.get("risen") else REST_HP)) / (1.0 + REST_HP) if on(s, "helping") and (e.get("again") or e.get("boss")) else now


# ---------------- Musical Chairs ----------------
## The two turrets that swap next. It is settled by which turrets stand there, so it can be shown before it happens: it only
## changes when one of the two is gone or a new one draws an earlier place. A Seed waits.
static func chairs(s: Dictionary) -> Array:
	var turn := floorf(s.sp.calls / CHAIRS_EVERY)
	var all := range(s.slots.size()).filter(func(i): return s.slots[i] != null and s.slots[i].get("sowAt") == null)
	if all.size() < 2: return []
	var place := func(i): return fposmod(s.slots[i].uid * 0.618034 + turn * 0.414214, 1.0)
	all.sort_custom(func(a, b): return place.call(a) < place.call(b))
	return [all[0], all[1]]


## The pads to mark: in the last round before it.
static func marked(s: Dictionary) -> Array:
	return chairs(s) if on(s, "chairs") and calls_to(s, CHAIRS_EVERY) == 1.0 else []


## They take everything along: level, equips, growth and health. Pads and Traps stay.
static func swap(s: Dictionary, a: int, b: int) -> void:
	for row in [s.slots, s.back]:
		var x = row[a]
		row[a] = row[b]
		row[b] = x
	for e in s.enemies:
		if e.get("tgt") == a or e.get("tgt") == b: e.tgt = null
		if e.get("lock") == a or e.get("lock") == b: e.lock = null
	for k in ["job", "lvlOf"]:  # the turret Marl works on, and the one Odile's clockwork copies
		var i = s.hero.get(k)
		if i == a or i == b: s.hero[k] = b if i == a else a
	for i in [a, b]:
		s.slots[i].restUntil = s.t + BREATH
		Pads.mark(s, i)
	s.fx.append({ "e": "swap", "a": a, "b": b })


# ---------------- Clean Slate ----------------
## As many new cards as you held. The old ones go to the discard pile, only then, so none comes straight back. If the deck runs
## out, the rest stay in hand, and so does a card that isn't part of your deck, which a discard would lose.
static func slate(s: Dictionary) -> void:
	var keep: Array = s.hand.filter(func(c): return c.get("vanish") or Piles.fades(c))
	var old: Array = s.hand.filter(func(c): return not J.has(keep, c))
	s.hand = []
	for i in old.size(): if Piles.draw(s) == null: break
	var gone := old.slice(0, s.hand.size())
	s.hand.append_array(old.slice(gone.size()))
	s.hand.append_array(keep)
	Piles.to_pile(gone, s.discard)
	if gone: s.fx.append({ "e": "slate", "n": float(gone.size()) })


# ---------------- Giants and Mice ----------------
static func giants(w: float) -> bool:
	return fmod(w, 2.0) == 1.0


## How many enemies come in band b. Together they have nine tenths of the health and attack of a band under another Omen, and all of the XP and
## Sparks. Elites and bosses stay as they are.
static func many(s: Dictionary, b: float, crowd: bool) -> float:
	if not on(s, "giants"): return Waves.mobs_for(maxf(1.0, s.danger), crowd, Waves.surge(b))
	return maxf(2.0, J.rnd(Waves.mobs_for(maxf(1.0, s.danger), false, Waves.surge(b)) * (FEW if giants(b) else MANY)))


## A swarm of mice is a Crowd, for your Traps too; a few giants never are. In a Variety Show every band has one sign more.
static func signs(s: Dictionary, plan: Dictionary) -> Dictionary:
	if on(s, "variety"):
		var rest := ["swift", "armour", "ranged", "crowd"].filter(func(x): return not plan.signs.has(x))
		if rest: plan.signs.append(rest[s.r.pick(rest.size())])
	if not on(s, "giants"): return plan
	plan.signs = plan.signs.filter(func(x): return x != "crowd")
	if not giants(plan.w): plan.signs.append("crowd")
	return plan


static func grown(s: Dictionary, m: Dictionary, n: float) -> void:
	var by: float = Waves.mobs_for(maxf(1.0, s.danger), false, Waves.surge(s.band)) / n
	m.max *= by * SLIM
	m.hp = m.max
	m.atk *= by * SLIM
	m.pay = by
	m.size = 1.5 if by > 1.0 else 0.65


# ---------------- New Toy ----------------
## Every turret knows when a card of yours was last played on it. The newest one that stands is the toy: if it falls, the one before
## it is again. A Seed is no toy until it is a turret.
static func toy(s: Dictionary) -> int:
	var best := -1
	if not on(s, "toy"): return best
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or t.get("sowAt") != null or not t.get("toy"): continue
		if best < 0 or t.toy >= s.slots[best].toy: best = i
	return best


## A turret made or leveled up: newer than all that stand. Previews ask with one that isn't built, so nothing is counted here.
static func stamp(s: Dictionary, t: Dictionary) -> void:
	if on(s, "toy"): t.toy = 1.0 + s.slots.reduce(func(a, x): return maxf(a, x.get("toy", 0.0)) if x != null else a, 0.0)


# ---------------- Sneak Preview ----------------
## The next boss walks the road as an enemy that attacks nothing and that nothing stops. It isn't the boss yet: it
## stops no enemies from coming, wakes no hero's boss power and pays nothing. Turrets shoot at it when nobody else is in reach. With less than
## HAD_ENOUGH health it runs off, unhurt.
static func strolls(s: Dictionary) -> bool:
	return on(s, "sneak") and not Waves.boss_next(s) and Waves.big_one(s) == null and s.t >= s.comesAt - EARLY and not strolled(s)


static func strolled(s: Dictionary) -> bool:
	return s.om.get("strolled", 0.0) == s.bossAt


static func hurt_before(s: Dictionary, w: float, i: int) -> float:
	return J.at(J.arr(s.om.get("hurt", {}).get(J.k(w))), i) if on(s, "sneak") and J.at(J.arr(s.om.get("hurt", {}).get(J.k(w))), i) != null else 0.0


## After damage. True if it has had enough.
static func bruised(e: Dictionary) -> bool:
	if not e.get("stroll") or e.hp > e.max * HAD_ENOUGH: return false
	e.hp = e.max * HAD_ENOUGH
	e.gone = true
	return true


static func walked_past(s: Dictionary, e: Dictionary) -> void:
	e.dead = true
	var all: Dictionary = J.dflt(s.om, "hurt", {})
	var list: Array = J.dflt(all, J.k(e.nth), [])
	while list.size() <= e.ox: list.append(0.0)
	list[int(e.ox)] = 1.0 - e.hp / e.max
	s.fx.append({ "e": "strolled", "name": e.stroll, "left": e.hp / e.max })


# ---------------- Cold Feet ----------------
## One clock for all, so that it can be shown. It runs while enemies are on the road. Walking backwards they attack nothing, a hero
## or a hedge can't hold them, and they stop where they came from. Stunned ones stay; whoever has come up out of the ground stays up.
static func tick(s: Dictionary, dt: float) -> void:
	if on(s, "feet") and s.enemies.any(func(e): return not e.dead and e.spawnAt <= s.t): s.om.clock = s.om.get("clock", 0.0) + dt


static func cold(s: Dictionary) -> bool:
	return on(s, "feet") and fmod(s.om.get("clock", 0.0), FEET_EVERY) >= FEET_EVERY - FEET_FOR


## Seconds until they turn, 0 while they walk backwards.
static func turns_in(s: Dictionary) -> float:
	return maxf(0.0, FEET_EVERY - FEET_FOR - fmod(s.om.get("clock", 0.0), FEET_EVERY))


static func back_off(s: Dictionary, e: Dictionary, dt: float) -> void:
	e.blocked = false
	e.tgt = null
	if Hurt.stacks(s, e, "stun") > 0.0: return
	if e.get("burrowTo") != null and e.y <= e.burrowTo: e.up = true
	e.y = minf(Lane.top(s, e), e.y + Num.N.enemySpeed * (Num.N.swiftMult if e.swift else 1.0) * Hurt.drag_slow(Hurt.stacks(s, e, "drag")) * Lane.gait(e) * dt)


# ---------------- Variety Show ----------------
## The type is the one printed on the card. A discard, and what a hero casts, is no card played. A free card stays free, a card for
## all your mana costs all your mana, and like every discount this one never goes below 1.
static func fashion(s: Dictionary, name: String) -> float:
	var last: String = s.om.get("kind", "") if on(s, "variety") else ""
	if not last: return 0.0
	return SAME if Cards.CARD[name].type == last else -1.0


# ---------------- Two for One ----------------
## The twin takes the free pad closest to the turret; without one there is no twin. It comes with all the turret came with, but it is no card: when it
## falls or is replaced, nothing goes to your discard pile. It never pushes out what stands on a pad.
## The Warwolf takes down every other turret, so it has none.
static func twin_pad(s: Dictionary, at: Dictionary, but := -1) -> int:
	var best := -1
	var far := INF
	for i in s.slots.size():
		if i == but or s.slots[i] != null or s.back[i] != null: continue
		var d := RealmMap.gap(Lane.pad_at(s, i), at, Num.N.laneWidth)
		if d < far:
			far = d
			best = i
	return best


static func _twinned(s: Dictionary, name: String) -> bool:
	return on(s, "twins") and not Fx.of(s, name).get("devour")


## Before a card is dropped on pad i, or on a building place that is still shut: where the twin would stand, or -1.
static func twin_spot(s: Dictionary, name: String, i: int, site := -1) -> int:
	if not _twinned(s, name) or Fx.target_kind(name) != "slot" or (i < 0 and site < 0): return -1
	if i >= 0 and CardPlay.levels_up(s, name, i): return -1
	return twin_pad(s, RealmMap.map_of(s.realm).sites[site].pt if i < 0 else Lane.pad_at(s, i), i)


## The card of the twin, taken before the first turret uses up what the card carries.
static func double(s: Dictionary, c: Dictionary) -> Dictionary:
	return J.mix([c, { "uid": J.post(s, "uid", 1.0), "vanish": true, "twin": true, "of": null }]) if _twinned(s, c.name) else {}


static func bring_twin(s: Dictionary, i: int, c: Dictionary, paid: float) -> void:
	if not c: return
	var j := twin_pad(s, Lane.pad_at(s, i), i)
	if j < 0: return
	var t := Board.mk_tower(s, c, paid)
	t.twin = s.slots[i].uid
	s.slots[i].twin = t.uid
	s.slots[j] = t
	Board.plant(s, j)
	s.fx.append({ "e": "twin", "pad": float(j), "from": float(i) })


## Where the other of the two stands, as long as both do.
static func other(s: Dictionary, t: Dictionary) -> int:
	if not on(s, "twins") or not t.get("twin"): return -1
	for i in s.slots.size(): if s.slots[i] != null and s.slots[i].uid == t.twin: return i
	return -1


## A card that levels up one levels up both. An equip goes on one.
static func both_up(s: Dictionary, t: Dictionary, c: Dictionary, paid: float) -> void:
	var j := other(s, t)
	if j < 0: return
	Board.level_up(s, s.slots[j], J.mix([c, { "uid": J.post(s, "uid", 1.0), "vanish": true, "twin": true, "of": null }]), paid)
	s.fx.append({ "e": "twin", "pad": float(j), "from": float(s.slots.find(t)) })


# ---------------- Clumsy Smith ----------------
## Any turret, as likely as any other, wherever you drop the card. Only without a turret it is a Trap that can use it.
static func anvils(s: Dictionary, name: String) -> Array:
	var all := range(s.slots.size()).filter(func(i): return s.slots[i] != null)
	return all if all else range(s.back.size()).filter(func(i): return s.back[i] != null and Board.equip_fits(s, name, i))


static func smith(s: Dictionary, name: String) -> float:
	var all := anvils(s, name)
	return all[s.r.pick(all.size())] if all else -1.0


# ---------------- Main Character ----------------
## While the hero stands, enemies leave your turrets alone: they stop at the hero, whoever it is, and ranged ones shoot the hero. Those on another road
## still walk to the walls. They let go after a while, as ranged enemies do, so that nobody stands still forever. A hero who is
## knocked out leaves everything as it always is.
static func star(s: Dictionary) -> bool:
	return on(s, "star") and Heroes.here(s)


static func held(s: Dictionary, e: Dictionary) -> bool:
	return star(s) and Lane.near(s, e, Num.N.heroHold * STAR_REACH) and Enemies.stands(s, e)


## A ranged enemy with the hero in reach shoots. True if it did.
static func shot_at(s: Dictionary, e: Dictionary, dt: float) -> bool:
	if not star(s) or not Lane.near(s, e, Num.N.rangedReach) or not Enemies.stands(s, e): return false
	s.hero.hp -= e.atk * Num.N.rangedAtk * dt
	Enemies.strike(s, e, dt)
	if s.t >= e.get("shotT", 0.0):
		var p := Lane.ep(s, e)
		e.shotT = s.t + 1.0
		s.fx.append({ "e": "eshot", "x": p.x, "y": p.y, "x2": s.hero.x, "y2": s.hero.y })
	return true


# ---------------- what the rules ask ----------------
## A card of yours was played.
static func played(s: Dictionary, name: String) -> void:
	if on(s, "variety"): s.om.kind = Cards.CARD[name].type


## A round begins, before it gives anything.
static func called(s: Dictionary) -> void:
	s.sp.calls -= 1.0  # as it stood before: the pair that was marked
	if on(s, "slate"): slate(s)
	var two := chairs(s) if on(s, "chairs") and fmod(s.sp.calls + 1.0, CHAIRS_EVERY) == 0.0 else []
	if two: swap(s, two[0], two[1])
	s.sp.calls += 1.0


## The counter beside the Omen: how long until it does something, "" if there is nothing to count.
static func count(s: Dictionary) -> String:
	match s.omen:
		"payday": return _secs(s, PAY_EVERY)
		"chairs": return _secs(s, CHAIRS_EVERY)
		"sneak": return J.s(_stroll_in(s)) + "s" if _stroll_in(s) > 0.0 else ""
		"feet": return J.s(ceilf(turns_in(s))) + "s"
	return ""


## What it does next, for its page.
static func next(s: Dictionary) -> String:
	match s.omen:
		"payday":
			return "+%s mana in %s" % [J.s(pays(s)), _secs(s, PAY_EVERY)]
		"chairs":
			var two := chairs(s)
			if two.is_empty(): return "With fewer than two turrets, no turrets swap"
			return "%s and %s swap in %s" % [s.slots[two[0]].card.name, s.slots[two[1]].card.name, _secs(s, CHAIRS_EVERY)]
		"sneak":
			var name: String = Lane.boss_at(s.realm, s.bossAt).name
			return "%s walks down the path without attacking in %ss" % [name, J.s(_stroll_in(s))] if _stroll_in(s) > 0.0 else "%s comes to fight next" % name
		"giants": return "Next: %s" % ("a few giants" if giants(s.band + 1.0) else "a swarm of weaker enemies")
		"toy":
			var i := toy(s)
			return "%s deals 50%% more damage now" % s.slots[i].card.name if i >= 0 else ""
		"variety": return "The last card you played: %s" % s.om.kind if s.om.get("kind") else ""
	return ""


## Seconds until something comes that comes every so many rounds.
static func _secs(s: Dictionary, every: float) -> String:
	return J.s(Flow.secs_to(s, maxf(1.0, s.wave) + calls_to(s, every))) + "s"


## Seconds until the next boss strolls past, 0 when none is to come before its fight.
static func _stroll_in(s: Dictionary) -> float:
	return 0.0 if Waves.boss_next(s) or strolled(s) else maxf(0.0, Waves.big_in(s) - EARLY)
