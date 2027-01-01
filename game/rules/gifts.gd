class_name Gifts
## One-time cards. Spoils offer them, they cost nothing and come to the hand, and once played they are spent. They are ordinary
## spells of data/cards.json, marked "gift", and never in a pack, a deck or the collection. What is their own is here; Stun, pulls and
## the rest are the words that every spell can have.

const RALLY := 3.0  ## times the damage of your turrets in their Finest Hour
const CLOSE := 35.0  ## how much of the road is left when autoplay thinks that it gets tight
const CROWD := 5

static var _all := []


static func names() -> Array:
	if not _all: _all = Cards.CARDS.filter(func(c): return c.get("gift")).map(func(c): return c.name)
	return _all


static func is_gift(name: String) -> bool:
	return Cards.CARD.get(name, {}).get("gift", false)


## One that this siege neither holds nor already offers.
static func roll(s: Dictionary) -> Variant:
	var had: Array = (s.hand + s.deck + s.discard).map(func(c): return c.name) + Spoils.offered(s, "gift", "name")
	var free := names().filter(func(n): return not had.has(n))
	if not free: return null
	return { "t": "gift", "name": free[s.r.pick(free.size())] }


## It comes to the hand, or with a full one on top of the deck: then it is the next card you draw.
static func take(s: Dictionary, name: String) -> Dictionary:
	var c := Fx.inst(s, name)
	if s.hand.size() < s.handMax: Piles.to_hand(s, c)
	else: s.deck.append(c)
	return c


# ---------------- what they do ----------------
## Why this card would be wasted now, or "".
static func wasted(s: Dictionary, fx: Dictionary) -> String:
	if fx.get("all") and Lane.live(s).is_empty(): return "No enemies are on the road"
	if (fx.get("safeS") or fx.get("rallyS") or fx.get("raise")) and _best(s) < 0: return "Build a turret first"
	return ""


static func cast(s: Dictionary, fx: Dictionary, pow_: float) -> void:
	if fx.get("safeS"): s.sp.safeUntil = maxf(s.sp.safeUntil, s.t + fx.safeS)
	if fx.get("rallyS"): s.sp.rallyUntil = maxf(s.sp.rallyUntil, s.t + fx.rallyS)
	if fx.get("fill"): s.mana = maxf(s.mana, s.manaMax)
	if fx.get("raise"): _raise(s, J.rnd(fx["raise"] * pow_))
	if fx.get("dawn"): Hurt.repair(s, 1.0, J.rnd(fx.dawn * pow_))
	if fx.get("reckon"): for e in Lane.live(s): _reckon(s, e, fx.reckonBoss if e.get("boss") else fx.reckon)


## Nothing can hurt or take a turret now.
static func safe(s: Dictionary) -> bool:
	return s.sp.safeUntil > s.t


## The turret with the most damage/second, or -1.
static func _best(s: Dictionary) -> int:
	var best := -1
	var most := -1.0
	for i in s.slots.size():
		if s.slots[i] == null or s.slots[i].get("sowAt") != null: continue
		var its := Turrets.tower_dps(s, i)
		if its > most:
			most = its
			best = i
	return best


static func _raise(s: Dictionary, n: float) -> void:
	var i := _best(s)
	if i < 0: return
	var t: Dictionary = s.slots[i]
	t.lvl += n
	Board.rehp(s, t)
	t.hp = t.max
	Board.note_merge(s, t.lvl, true)
	s.fx.append({ "e": "raised", "pad": i, "n": n })


## A part of the health it has left, whatever protects it. A boss still stops at the end of its bar.
static func _reckon(s: Dictionary, e: Dictionary, part: float) -> void:
	var d: float = e.hp * part
	var at := Lane.ep(s, e)
	e.hp -= d
	if e.get("boss"): Bosses.holds(s, e)
	s.fx.append({ "e": "hit", "x": at.x, "y": at.y, "dmg": J.rnd(d), "all": d, "crit": false, "id": e.id })


# ---------------- autoplay ----------------
## Autoplay keeps them for when they help.
static func wants(s: Dictionary, fx: Dictionary) -> bool:
	var foes := Lane.live(s)
	var boss: bool = foes.any(func(e): return e.get("boss"))
	if fx.get("dawn"): return s.fort.hp <= s.fort.max * 0.5
	if fx.get("raise"): return true
	if fx.get("fill"): return s.mana < 1.0 and s.hand.size() >= 4
	if fx.get("rallyS"): return boss
	if fx.get("safeS"): return Lane.turrets(s).any(func(p): return p[0].hp < p[0].max * 0.5)
	return foes.filter(func(e): return e.y < CLOSE).size() >= CROWD or foes.any(func(e): return e.get("boss") and e.y < CLOSE)
