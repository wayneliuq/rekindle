class_name Bosses
## What the powers of all bosses have in common. Each power comes once a turn (N.turnS, the time between two of your cards). First it winds up,
## with a mark on the map where it will strike; whoever stuns or freezes it in that time has broken it. Then it acts.
##
## What a boss does is told by the file of its realm: DOES has its powers, begins() picks one and its target, acts() does it.
## On the boss: "skillT" when its next turn begins, "wind" the power it winds up for, "windTo" until when, "mark" the pad it aims at.

const FIRST := 4.0  ## seconds from its arrival to its first turn
const AGAIN := 1.0  ## seconds until it looks again when there was nothing to do


## Does this boss take turns? The others still have clocks of their own (Enemies.boss_skills).
static func turns(name: String) -> bool:
	return Vaelbrine.DOES.has(name)


## What its next turn, or the one it winds up for, will be.
static func power(e: Dictionary) -> Dictionary:
	return Vaelbrine.DOES[e.boss][e.get("wind", Vaelbrine.next(e))]


# ---------------- acts ----------------
## A realm boss has a health bar for each of its powers. Which one it is on, from 1: its acts add up, so it has that many of its powers.
static func act(e: Dictionary) -> int:
	return int(e.get("act", 1.0))


static func bars(e: Dictionary) -> int:
	return Vaelbrine.DOES[e.boss].size() if e.get("boss") and turns(e.boss) else 1


## No hit goes past the end of a bar. There the next act begins at once, with its new power.
static func holds(s: Dictionary, e: Dictionary) -> void:
	var n := bars(e)
	if act(e) >= n: return
	var least: float = e.max * (1.0 - act(e) / float(n))
	if e.hp > least: return
	e.hp = least
	e.act = act(e) + 1.0
	e.fresh = true
	e.skillT = minf(e.get("skillT", 0.0), s.t + AGAIN)
	s.fx.append({ "e": "act", "id": e.id, "what": Vaelbrine.DOES[e.boss].keys()[act(e) - 1], "boss": e.boss })


# ---------------- turns ----------------
static func run(s: Dictionary) -> void:
	Vaelbrine.passes(s)
	for e in Lane.alive(s):
		if not e.get("boss") or not turns(e.boss): continue
		Vaelbrine.lives(s, e)
		if not e.dead: _turn(s, e)


static func _turn(s: Dictionary, e: Dictionary) -> void:
	holds(s, e)
	var held := Frost.frozen(s, e) or Hurt.stacks(s, e, "stun") > 0.0
	if e.has("wind"):
		var does := power(e)
		if held or does.get("heavy") and e.windHp - e.hp >= e.max * does.heavy: _breaks(s, e)
		elif s.t >= e.windTo:
			var what: String = e.wind
			e.erase("wind")
			Vaelbrine.acts(s, e, what)
		return
	if held or s.t < e.get("skillT", 0.0) or Omens.away(s, e): return
	var what := Vaelbrine.begins(s, e)
	if not what:
		e.skillT = s.t + AGAIN
		return
	e.wind = what
	e.windTo = s.t + power(e).wind
	e.windHp = e.hp
	e.skillT = s.t + Num.N.turnS / act(e)  # each of its powers comes once a turn
	s.fx.append({ "e": "windup", "id": e.id, "what": what, "pad": e.get("mark", -1.0), "secs": power(e).wind })


static func _breaks(s: Dictionary, e: Dictionary) -> void:
	s.fx.append({ "e": "balk", "id": e.id, "what": e.wind })
	e.erase("wind")
	Ledger.note(s.led, "balk")


## Turrets a boss may take: no Seed, no epic that still stands firm, none with a Root Anchor, and never the last one. Gives [turret, pad].
static func prey(s: Dictionary) -> Array:
	var all := Lane.turrets(s)
	if all.size() < 2: return []
	return all.filter(func(p): return not Epic.firm(s, p[0]) and not Board.anchored(s, p[0]))


## The turret a boss aimed at, if it still stands there and may be taken.
static func marked(s: Dictionary, e: Dictionary) -> int:
	var hit = J.find(prey(s), func(p): return p[1] == int(e.get("mark", -1.0)) and p[0].uid == e.get("markUid"))
	return hit[1] if hit != null else -1


static func aim(e: Dictionary, p: Array) -> void:
	e.mark = float(p[1])
	e.markUid = p[0].uid


## The cards that bosses carry off right now.
static func carried(s: Dictionary) -> Array:
	var out := []
	for e in s.enemies:
		if e.dead: continue
		if e.has("loot"): out.append(e.loot)
		for x in e.get("belly", []): out.append_array([x.t.card] + x.t.copies + x.t.equips)
	return out


## A card was played on this pad.
static func touched(s: Dictionary, pad: float) -> void:
	for e in Lane.alive(s): if e.get("hook") != null and e.hook.pad == pad: Vaelbrine.snaps(s, e)


## It is dead, or through the gate.
static func ends(s: Dictionary, e: Dictionary, beaten: bool) -> void:
	if turns(e.boss): Vaelbrine.ends(s, e, beaten)
