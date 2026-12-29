class_name HeadStart
## A siege that starts later, as strong as its enemies are by then: what it is given for the minutes it skipped. `to` is the hidden Danger
## at the start; the player reads the time (`secs`).

## Before the first wave: go straight to wave `to`. The castle gets mana at once and a new card for each one it plays, to build
## with, and the spoils of the skipped waves. Their XP and Sparks come with the waves it clears (pay_ahead), so starting
## castles over and over pays nothing.
static func skip_ahead(s: Dictionary, to: float) -> bool:
	if s.over or s.begun or s.ahead != null or to < 2.0: return false
	s.lived0 = secs(s, to)
	s.came = came(s, to)
	s.bossAt = s.came * 5.0 + 10.0
	s.ahead = { "to": to, "paid": 0.0, "draws": ahead_draws(to) }
	s.mana += ahead_mana(to)
	s.danger = to
	s.pads.free += floorf(to / Pads.AHEAD)
	Mana.grow_room(s)
	s.plans = []  # those rolled before were for Danger 1
	Waves.refill_plans(s)
	Imbue.begin(s, to)
	s.fx.append({ "e": "skip", "from": 1.0, "to": to })
	return true


## The seconds that a start at this Danger skips.
static func secs(s: Dictionary, to: float) -> float:
	return to * (s.aheadS / s.aheadTo if s.aheadS else Num.N.aheadS) if to >= 2.0 else 0.0


## The elites and bosses that it skips, in turns. Never a boss that no castle has beaten.
static func came(s: Dictionary, to: float) -> float:
	return 2.0 * floorf((s.aheadBosses * to / s.aheadTo if s.aheadS else to / 10.0) + 0.001)


## The spoils of the elites and bosses that a start at Danger `to` skips: [what gave it, which boss, its name].
static func ahead_spoils(s: Dictionary, to: float) -> Array:
	var out := []
	for i in int(came(s, to)):
		var nth: float = floorf(i / 2.0) * 10.0 + 10.0
		if i % 2 == 1: out.append(["boss", nth, Lane.boss_at(s.realm, nth).name])
		elif s.sp.cfg != null: out.append(["wave", nth, ""])
	return out


static func ahead_mana(to: float) -> float:
	return minf(to * 2.0, Num.N.aheadMana)


static func ahead_draws(to: float) -> float:
	return minf(to, Num.N.aheadDraws)


## Every Danger more also pays for the next ones that were skipped. Gives what it paid.
static func pay_ahead(s: Dictionary) -> Dictionary:
	var out := { "xp": 0.0, "sparks": 0.0 }
	if s.ahead == null: return out
	for i in int(Num.N.aheadPays):
		var w: float = s.ahead.paid + 1.0
		if w >= s.ahead.to: break
		s.ahead.paid = w
		var foes: float = Num.mobs_in(w)
		out.xp += foes * Hurt.kill_xp(s, w, false)
		out.sparks += foes * Hurt.kill_embers(s, w, false)
		if fmod(w, 10.0) == 0.0:
			var many: float = Lane.boss_at(s.realm, w).get("n", 1.0)
			out.xp += many * Hurt.kill_xp(s, w, true)
			out.sparks += many * Hurt.kill_embers(s, w, true)
	s.xp += out.xp
	s.embers += out.sparks
	return out
