class_name Hurt
## Statuses, damage and death, and the blows the fortress takes.

static var _blows := 0.0
const BLOWS := ["shot", "falcon", "shard", "burst", "cast", "epic", "quake"]  ## events that say so before they hurt; lands() needs them


## Who acts from now on, for damage and what it counts as: `src` ("turret", "fort", "hero", "spell:<name>"...), the card and the
## building behind it, and for a spell its `aim`, the player's `pick` and the `pad` a Reflex answers for. Always set as a whole.
## Gives the one before, to put back with s.cast = was.
static func source(s: Dictionary, src: String, card := "", uid := 0.0, more := {}) -> Dictionary:
	var was: Dictionary = s.cast
	s.cast = { "src": src, "card": card, "uid": uid, "aim": null, "pick": {}, "pad": -1.0 }.merged(more, true)
	return was


static func stacks(s: Dictionary, e: Dictionary, st: String) -> float:
	var n: float = 0.0
	for x in e.st.get(st, []): if x.until > s.t: n += x.n
	return n  # no cap: every stack adds the same flat amount


## Drag slows linearly in strength but never stops an enemy: speed ÷ (1 + 0.25 per stack).
static func drag_slow(n: float) -> float:
	return 1.0 / (1.0 + Num.N.dragPer * n)


## What the Burn on an enemy adds to a hit: `per` for each stack.
static func burn_x(s: Dictionary, e: Dictionary, per: float) -> float:
	return 1.0 + per * stacks(s, e, "burn") if per else 1.0


## The statuses Mortar and Pestle counts, and those that Fever Dose doubles.
const KINDS := ["soak", "drag", "burn", "thorns", "chill"]

static func kinds_on(s: Dictionary, e: Dictionary) -> float:
	return KINDS.filter(func(st): return stacks(s, e, st) > 0.0).size() + (1.0 if stacks(s, e, "stun") > 0.0 or Frost.frozen(s, e) else 0.0)


## A hit's own luck, and what it does once for each enemy: the die of Loaded Dice; Talon's first strike, which also pulls; a random status.
static func luck(s: Dictionary, e: Dictionary, g: Dictionary, uid: float) -> float:
	var x := 1.0
	for d in g.dice: x *= 1.0 + (d[0][s.r.pick(d[0].size())] - 1.0) * d[1]
	if g.firstX > 1.0:
		var known: Array = J.dflt(e, "met", [])
		if not known.has(uid):
			known.append(uid)
			x *= g.firstX
			apply(s, e, "undertow", 1.0, uid)
	if g.anyOn: apply(s, e, ["soak", "burn", "thorns", "chill"][s.r.pick(4.0)], g.anyOn, uid + 0.25)
	return x


## A status on an enemy doubles: as much again as all others put there. `src` is who doubles it, so that this never doubles itself.
static func double(s: Dictionary, e: Dictionary, st: String, src: float, dur: float = Num.N.statusS) -> void:
	var n: float = 0.0
	for x in e.st.get(st, []): if x.until > s.t and x.src != src: n += x.n
	if n > 0.0: apply(s, e, st, n, src, dur)


## Fever Dose: every status on an enemy doubles and goes on to those around it.
static func fever(s: Dictionary, e: Dictionary, src: float) -> void:
	for st in KINDS: double(s, e, st, src, Num.N.spellStatusS)
	var now := {}
	for st in KINDS: if stacks(s, e, st) > 0.0: now[st] = stacks(s, e, st)
	var at := Lane.ep(s, e)
	s.fx.append({ "e": "aim", "x": at.x, "y": at.y, "r": 15.0 })
	for x in Lane.by_distance(s, e): if Lane.dist(s, x, e) < 15.0: apply_on(s, x, now, src, Num.N.spellStatusS)


## Tide Lens: a hit on a Soaked enemy goes on to the closest other Soaked one.
static func leap(s: Dictionary, hit: Array, dmg: float, x: float) -> void:
	var wet = J.find(hit, func(e): return stacks(s, e, "soak") > 0.0)
	if wet == null: return
	var to = J.find(Lane.by_distance(s, wet), func(e): return stacks(s, e, "soak") > 0.0 and not hit.any(func(h): return is_same(h, e)))
	if to == null: return
	var a := Lane.ep(s, wet)
	var b := Lane.ep(s, to)
	s.fx.append({ "e": "leap", "x": a.x, "y": a.y, "x2": b.x, "y2": b.y })
	damage(s, to, dmg, x)


## A defeated enemy explodes. Those who die of that don't.
static func boom(s: Dictionary, e: Dictionary, dmg: float, x: float) -> void:
	var at := Lane.ep(s, e)
	s.fx.append({ "e": "blast", "x": at.x, "y": at.y, "r": Num.N.splash })
	for o in Lane.live(s): if Lane.dist(s, o, e) <= Num.N.splash: damage(s, o, dmg, x)


## `x` with what a turret or a lob deals more to an enemy with certain statuses.
static func vs_statuses(s: Dictionary, e: Dictionary, x: float, more: Dictionary) -> float:
	if more.vsDrag and stacks(s, e, "drag") > 0.0: x *= 1.0 + more.vsDrag
	if more.vsSoak and stacks(s, e, "soak") > 0.0: x *= 1.0 + more.vsSoak
	if more.get("vsThorn") and stacks(s, e, "thorns") > 0.0: x *= 1.0 + more.vsThorn
	if more.get("perStatus"): x *= 1.0 + more.perStatus * kinds_on(s, e)
	x *= burn_x(s, e, more.get("vsBurn", 0.0))
	var dry := Fx.last_sum(s, "vsBurning")  # Drought
	return x * (1.0 + dry) if dry and stacks(s, e, "burn") > 0.0 else x


## How much of its speed Drag leaves an enemy. While it resists, only the Drag that came with the last pull slows it.
static func slow(s: Dictionary, e: Dictionary) -> float:
	if not Lane.resists(s, e): return drag_slow(stacks(s, e, "drag"))
	return drag_slow(J.reduce(e.st.drag, 0.0, func(a, x): return a + (x.n if x.until > s.t and x.src == e.heldBy else 0.0)))


## Does something hold this enemy where it is?
static func held(s: Dictionary, e: Dictionary) -> bool:
	return Frost.frozen(s, e) or Frost.stuck(s, e) or stacks(s, e, "stun") > 0.0


## Stuns a boss brings on itself (Auger's jam, a dash that was tripped): they work at any time.
const ITS_OWN := [-44.0, -45.0]

## Can this pull take hold now?
static func _takes(s: Dictionary, e: Dictionary, src: float) -> bool:
	return not Lane.resists(s, e) or e.heldAt == s.t and e.heldBy == src


## A source can't push a status past its own number; different sources add up.
static func apply(s: Dictionary, e: Dictionary, st: String, n: float, src: float, dur: float = Num.N.statusS) -> void:
	if e.dead or Lane.under(s, e):
		return  # nothing lands on the dead (or counts in the Ledger), or on a Burrowing enemy
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.share(s, e, func(x): apply(s, x, st, n, src, dur))
	if st == "soak" and dur == Num.N.statusS:
		dur += s.eff.soakSecs  # Deep Drench (deed perk): tower and fort Soak lasts longer
	if st == "stun" and held(s, e) and not src in ITS_OWN: return  # stuns always work, but don't stack
	if st == "undertow" and not _takes(s, e, src): return Lane.shrugs(s, e)
	if st == "undertow":
		Lane.hold(s, e, 0.0, src)
		e.y = minf(Num.N.lane, e.y + Num.N.undertowPer * n)
		e.blocked = false
		e.tgt = null
		return
	if st == "stun":
		dur = 0.5 * n
	elif s.sk.get("Long Burn"):
		dur *= 1.5  # Long Burn (skill): statuses last 50% longer
	if st == "burn" and s.get("deals"): dur *= Deals.times(s, "dealBurnS")
	var list: Array = e.st.get(st, []).filter(func(x): return x.until > s.t)
	e.st[st] = list
	var mine = J.find(list, func(x): return x.src == src)
	var grew := n
	if mine != null:
		var was: float = mine.n
		# Deep Wounds (skill): a card can push its statuses 1 (rank 2: 2) stacks past its own number, one more with each hit
		mine.n = maxf(was, minf(n + s.sk.get("Deep Wounds", 0.0), maxf(was + 1.0, n)))
		mine.until = maxf(mine.until, s.t + dur)
		grew = mine.n - was
	else:
		list.append({ "src": src, "n": n, "until": s.t + dur })
	if grew > 0.0:
		Ledger.note(s.led, "st:" + st, grew)
		Ledger.top(s.led, "mx:stack", stacks(s, e, st))
	if st == "burn" and Frost.frozen(s, e): Frost.melt(s, e)
	elif st == "chill" or (st == "soak" and e.st.get("chill")): Frost.check(s, e)
	if st == "soak" and not e.soaked:
		e.soaked = true
		s.hero.soaks += 1.0
		Heroes.did(s, "tallow")
		Ledger.note(s.led, "soaked")


static func apply_on(s: Dictionary, e: Dictionary, on: Dictionary, src: float, dur: float = Num.N.statusS) -> void:
	for k in on: apply(s, e, k, on[k], src, dur)


## Stuns every enemy.
static func freeze_all(s: Dictionary, secs: float) -> void:
	for e in Lane.live(s):
		apply(s, e, "stun", J.rnd(secs / 0.5), -30.0)


## What all damage is multiplied by, whoever deals it: the level, and Crown of Thorns (heirloom).
static func all_x(s: Dictionary) -> float:
	return s.mult * s.eff.dmgAll


## Hurts an enemy: `extra` multiplies the hit. Returns the damage dealt.
static func damage(s: Dictionary, e: Dictionary, base: float, extra := 1.0, crit := false) -> float:
	if e.get("rope") and not Coldharrow.sharing: return Coldharrow.split(s, e, base, extra, crit)
	if e.dead or base <= 0.0 or Lane.under(s, e):
		return 0.0
	var spell: bool = s.cast.src.begins_with("spell:")
	if e.has("mirrorTo") and Vulkrave.mirrors(s, e, spell): return 0.0
	extra = _hit_mult(s, e, extra)
	var d: float = base * all_x(s) * (1.0 + Num.N.affDmg * s.aff if spell else 1.0) * extra
	d *= 1.0 + Num.N.soakPer * s.eff.statusPow * stacks(s, e, "soak")
	if crit: d *= 2.0
	if not is_finite(d) or d <= 0.0:
		return 0.0  # a bad number never reaches an enemy's health (a NaN would make it unkillable)
	if Frost.frozen(s, e): e.iceHeld = e.get("iceHeld", 0.0) + minf(d, e.hp)
	if d > e.max:
		Ledger.top(s.led, "mx:hitx", floorf(d / e.max))
	var had: float = e.hp
	e.hp -= d
	if e.get("boss"): Bosses.holds(s, e)
	var real: float = minf(d, had - maxf(0.0, e.hp))
	s.dmgBy[s.cast.src] = s.dmgBy.get(s.cast.src, 0.0) + real
	var tower: float = s.cast.uid if s.cast.src == "turret" else 0.0
	if tower:
		var by := "t" + J.s(tower)
		s.dmgBy[by] = s.dmgBy.get(by, 0.0) + real
	if spell: s.dmgBy.spell = s.dmgBy.get("spell", 0.0) + real
	if d >= 1.0:
		var p: Dictionary = Lane.ep(s, e)
		s.fx.append({ "e": "hit", "x": p.x, "y": p.y, "dmg": J.rnd(d), "all": d, "crit": crit, "id": e.id })
	if tower and e.has("shellTo"): Thornmarch.pricks(s, e, tower)
	if e.get("stroll") and Omens.bruised(e): return d
	if e.hp <= 0.0: kill(s, e)
	return d


## What makes this enemy take more or less from any hit, on top of `extra`.
static func _hit_mult(s: Dictionary, e: Dictionary, extra: float) -> float:
	if e.get("foe") and s.eff.dmgVsFoe.get(e.foe): extra *= s.eff.dmgVsFoe[e.foe]  # Foe-sense (Chronicle)
	if e.swift and s.eff.vsSwift != 1.0: extra *= s.eff.vsSwift  # Gull Feather (heirloom)
	if s.cast.src == "turret" and HeroFights.spotted(s, e): extra *= HeroFights.SPOT
	if HeroFights.grudge(s, e): extra *= 1.5
	if s.cast.src == "turret" and Landless.marked(s, e): extra *= Landless.PREY
	if s.get("deals"): extra *= Deals.doomed(s, e)
	extra *= Vulkrave.bare(e)
	return extra


## What is shown must land before it hurts. The rules settle a shot, a Burst, a spell or a hero's blow at once, but the map needs
## time to show it: so everything that came of one (since `from` in s.fx) carries its number as "by", and field.gd holds it back
## until the shot, the spikes or the blade is there. New things that hurt from afar must tell so BEFORE they hurt, and be in BLOWS.
static func lands(s: Dictionary, from: int) -> void:
	var by := 0.0
	var lead := 0.0  # the blow that shards fly off from
	for i in range(from, s.fx.size()):
		var ev: Dictionary = s.fx[i]
		var blow: bool = ev.e in BLOWS or ev.e == "hero" and ev.what == "sweep"
		if ev.has("n"):  # a spell cast in between has its own already
			by = 0.0
			continue
		if ev.has("by"): continue
		if ev.e in ["lob", "shatter"] or ev.e == "hero" and not blow: by = 0.0
		if ev.e == "shard": ev.by = lead
		elif by and not blow: ev.by = by
		if blow:
			_blows += 1.0
			ev.n = _blows
			by = ev.n
			if ev.e != "shard": lead = by


## Burn hurts every second per stack (Scorch: +10% per stack), harder the longer it burns (Fire); Burn + Soak on one enemy bursts into Steam.
static func status_ticks(s: Dictionary, dt: float) -> void:
	var was := source(s, "status")
	if s.eff.dragDps:  # Undertow Chain (heirloom)
		for e in Lane.live(s):
			var drag := stacks(s, e, "drag")
			if drag: damage(s, e, s.eff.dragDps * drag * dt)
	_thorn_reactions(s)
	if _calderas(s):
		for e in Lane.alive(s):
			for x in e.st.burn: if x.until <= s.t and x.until > s.t - dt: collect(s, x.n)
	# Burn grows with Fire Affinity, as spells do
	var pact: float = 2.0 if s.sk.get("Pyromancer's Pact") else 1.0
	var fire: float = 1.0 + Num.N.affDmg * s.aff if s.affEl == "Fire" else 1.0
	for e in Lane.live(s):
		var burn := stacks(s, e, "burn")
		if not burn:
			continue
		Fire.burns(s, e, dt)
		damage(s, e, Fire.heat(s, e) * (Num.N.burnDps * burn * (1.0 + Num.N.scorchPer * stacks(s, e, "scorch")) * pact * s.eff.statusPow * fire * dt))
		var soak := stacks(s, e, "soak")
		if soak and s.t >= e.get("steamAt", 0.0) and not e.dead:
			_steam(s, e, burn + soak)
	s.cast = was


## Earth reactions: Mire (Thorns + Soak) holds an enemy fast; Briarfire (Thorns + Burn) sends its Burn to every Thorned enemy.
static func _thorn_reactions(s: Dictionary) -> void:
	for e in Lane.live(s):
		if not stacks(s, e, "thorns"):
			continue
		if stacks(s, e, "soak") and s.t >= e.get("mireAt", 0.0):
			e.mireAt = s.t + Num.N.mireEvery
			apply(s, e, "stun", Num.N.mireStun, -13.0)
			Ledger.note(s.led, "rx:mire")
		var burn := stacks(s, e, "burn")
		if burn and s.t >= e.get("briarAt", 0.0):
			e.briarAt = s.t + Num.N.briarEvery
			Ledger.note(s.led, "rx:briar")
			for x in Lane.live(s):
				if not is_same(x, e) and stacks(s, x, "thorns") and stacks(s, x, "burn") < burn:
					x.briarAt = maxf(x.get("briarAt", 0.0), s.t + Num.N.briarEvery)
					apply(s, x, "burn", burn, -12.0)


## Steam: Burn and Soak on one enemy burst around it and are used up (Steamworks keeps the Soak).
static func _steam(s: Dictionary, e: Dictionary, sum: float) -> void:
	e.steamAt = s.t + Num.N.steamEvery
	var p := Lane.ep(s, e)
	s.fx.append({ "e": "steam", "x": p.x, "y": p.y })
	var burst: float = Num.N.steamPer * sum * s.eff.statusPow
	Ledger.note(s.led, "rx:steam")
	for x in Lane.live(s):
		if Lane.dist(s, x, e) < 10.0 * (1.0 + s.eff.steamSpread):
			damage(s, x, burst)
	if not e.dead: collect(s, stacks(s, e, "burn"))
	e.st.burn = []
	if not s.sk.get("Steamworks"):
		e.st.soak = []


static func kill(s: Dictionary, e: Dictionary) -> void:
	if e.get("boss") == "The Day Shift" and Coldharrow.goes_down(s, e): return
	if Omens.gets_up(s, e): return
	e.dead = true
	s.kills += 1.0
	_mourn(s, e)
	DealActs.died(s, e)
	Frost.died(s, e)
	if e.get("boss") or e.get("elite"): s.bigDown += 1.0
	Vaelbrine.remembers(s, e)
	Trophies.killed(s, e)
	if e.get("boss"):
		Heroes.did(s, "brask")
		Bosses.ends(s, e, true)
	_kill_notes(s, e)
	_kill_pays(s, e)
	if stacks(s, e, "seeded") > 0.0:
		Lane.add_patch(s, Lane.ep(s, e), Num.N.patchWaves)
		Ledger.note(s.led, "patch")
	if s.realm == 3.0 and e.get("boss"): Coldharrow.beaten(s, e)
	var p: Dictionary = Lane.ep(s, e)
	s.fx.append({ "e": "kill", "id": e.id, "x": p.x, "y": p.y, "boss": J.t(e.get("boss")) })
	_spread_burn(s, e)
	if e.get("shatter"): _shatter(s, e)


static func _kill_notes(s: Dictionary, e: Dictionary) -> void:
	Ledger.note(s.led, "k")
	Ledger.note(s.led, "k:" + (e.foe if e.get("foe") else Ledger.foe_id(s.realm, e)))
	if e.get("ranged"): Ledger.note(s.led, "kr")
	if not e.get("boss"): return
	var last: bool = not s.enemies.any(func(x): return not x.dead and x.get("boss") and not is_same(x, e)) and not s.queue.any(func(x): return x.get("boss"))
	if s.sp.spoilWave != e.get("nth", s.bossAt) and last and not s.slipped:
		s.sp.spoilWave = e.get("nth", s.bossAt)
		s.sp.won.append(["boss", e.get("nth", s.bossAt), e.boss])
		s.fx.append({ "e": "bossdown", "name": e.boss })
		if s.fort.hp <= 3.0: Ledger.note(s.led, "low")
	Ledger.note(s.led, "b")
	Ledger.note(s.led, "b:" + e.boss)
	if Lane.REALM_BOSS.has(e.boss) and not s.led.get("f:ko"): Ledger.note(s.led, "flaw:" + e.boss)


static func _kill_pays(s: Dictionary, e: Dictionary) -> void:
	var boss: bool = J.t(e.get("boss"))
	var part: float = (0.3 if e.get("shard") else 1.0) * e.get("pay", 1.0)
	var xp: float = kill_xp(s, e.wave, boss) * part * Omens.worth(s)
	var sparks: float = kill_embers(s, e.wave, boss) * part
	s.xp += xp
	s.embers += sparks
	# the elite's bonus and the boss's open at once
	if e.get("carry"):
		e.carry = false
		s.sp.won.append(["wave", e.wave, ""])
	if boss: s.bossKills.append(e.boss)
	# High Water: the first Soaked enemies to die each wave give mana
	var soaked: float = Fx.last_sum(s, "soakMana")
	if soaked and stacks(s, e, "soak") > 0.0:
		if s.soakPaid.w != s.wave: s.soakPaid = { "w": s.wave, "n": 0.0 }
		if s.soakPaid.n < soaked:
			s.soakPaid.n += 1.0
			Mana.gain_mana(s, 1.0)


## XP and Sparks scale with the realm (×2 per step); bloodlines and research add on.
static func xp_factor(s: Dictionary) -> float:
	return J.pw(Num.N.realmReward, s.realm) * s.xpMult * s.eff.xp


static func ember_factor(s: Dictionary) -> float:
	return J.pw(Num.N.realmEmbers, s.realm) * s.eff.embers


static func kill_xp(s: Dictionary, w: float, boss: bool) -> float:
	return Num.N.xp0 * J.pw(Num.N.xpGrowth, w - 1.0) * (Num.N.bossXp if boss else 1.0) * xp_factor(s)


static func kill_embers(s: Dictionary, w: float, boss: bool) -> float:
	return Num.N.ember0 * J.pw(Num.N.emberGrowth, w - 1.0) * (Num.N.bossEmbers * (2.0 if Fx.has_line(s, "Stormborn") else 1.0) if boss else 1.0) * ember_factor(s)


## Cinder: its Burn spreads to enemies nearby; Conflagration (skill) and Ember Locket (heirloom): to the nearest enemy.
static func _spread_burn(s: Dictionary, e: Dictionary) -> void:
	var burn: float = stacks(s, e, "burn")
	if burn <= 0.0: return
	var cinder: bool = stacks(s, e, "cinder") > 0.0
	if cinder or s.sk.get("Conflagration"):
		var others := Lane.by_distance(s, e)
		var to: Array = J.slice(others.filter(func(x): return Lane.dist(s, x, e) < 15.0), 0.0, 4.0) if cinder else []
		if s.sk.get("Conflagration") and others and not J.has(to, others[0]): to.append(others[0])
		for x in to: apply(s, x, "burn", burn, -10.0 - e.id)
	for p in Lane.turrets(s):  # Brazier Tower
		var n: float = Fx.of(s, p[0].card.name).get("spread", 0.0)
		if n and RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, p[1]), Num.N.laneWidth) <= Reach.reach_at(s, p[1]):
			var plague: bool = Fx.of(s, p[0].card.name).get("dealPlague", false)
			var next: Array = Deals.in_reach(s, p[0], p[1]) if plague \
		else Lane.by_distance(s, e).filter(func(o): return Lane.dist(s, o, e) < 15.0).slice(0, int(n))
			for x in next: apply(s, x, "burn", burn, -10.0 - e.id)
	if s.eff.burnPass:
		var others := Lane.by_distance(s, e)
		if others: apply(s, others[0], "burn", s.eff.burnPass, -11.0)


## Shattering: splits into Shardlings (30% health).
static func _shatter(s: Dictionary, e: Dictionary) -> void:
	for k in ceili(e.shatter):
		var m: Dictionary = Lane.mob(s, e.wave, s.t)
		m.max = e.max * (0.15 if e.get("boss") else Num.N.shardlingHp)
		m.hp = m.max
		m.atk = e.atk * 0.5
		m.shard = true
		if e.get("pay"): m.pay = e.pay
		if e.get("size"): m.size = e.size
		m.x = maxf(0.05, minf(0.95, e.x + (k - (e.shatter - 1.0) / 2.0) * 0.08))
		m.y = e.y + 1.0
		m.path = e.get("path", 0.0)
		s.queue.append(m)


## An enemy died: its Burn goes to the Calderas, and an Old Barrow near it grows.
static func _mourn(s: Dictionary, e: Dictionary) -> void:
	collect(s, stacks(s, e, "burn"))
	for p in Lane.forts(s):
		var feed = Fx.of(s, p[0].card.name).get("feed")
		if feed and Fx.trap_on(p[0]) and RealmMap.gap(Lane.ep(s, e), Lane.pad_at(s, p[1]), Num.N.laneWidth) <= Reach.trap_reach_of(s, p[0]):
			p[0].grow = p[0].get("grow", 0.0) + feed
			p[0].t -= 1.0  # seen at work


## The Calderas at work, and what Linchpins copy of them.
static func _calderas(s: Dictionary) -> Array:
	var out := []
	for p in Lane.forts(s):
		if not Fx.trap_on(p[0]): continue
		for f in [p[0]] + p[0].get("mimics", []): if Fx.of(s, f.card.name).get("caldera"): out.append(f)
	return out


static func collect(s: Dictionary, n: float) -> void:
	if n > 0.0: for f in _calderas(s): f.heap = f.get("heap", 0.0) + n


## An enemy hits a turret. The Ledger keeps the wear in mana (at the target level turrets should fall a
## little faster than 2 mana and 1 card a wave can replace them): the share of its health lost × the mana it cost.
static func hurt_turret(s: Dictionary, p: Dictionary, dmg: float) -> void:
	if Gifts.safe(s): return
	if Evo.is_deal(p.card.name): dmg = DealActs.hurt(s, p, dmg)
	dmg *= 1.0 - J.reduce(p.equips, 0.0, func(a: float, q): return maxf(a, Fx.of(s, q.name).get("tough", 0.0)))  # Buttressed Base
	var hit: float = minf(maxf(0.0, p.hp), dmg)
	p.hp -= dmg
	var worth: float = p.paid
	if not worth: worth = J.num(Cards.CARD.get(p.card.name, {}).get("cost"))
	Ledger.note(s.led, "twear", hit / maxf(1.0, p.max) * (worth if worth else 2.0))


## Enemies got through the gate. The Shield goes first. Lives are whole: what is less than one waits until it adds up to one.
static func hit_fort(s: Dictionary, n: float) -> void:
	s.fort.wear += n
	var hit: float = floorf(s.fort.wear + 0.001)
	if hit < 1.0: return
	s.fort.wear = maxf(0.0, s.fort.wear - hit)
	s.fort.shield = minf(s.fort.shield, s.fort.max * Num.N.shieldMost)
	if s.fort.shield > 0.0:
		var kept: float = minf(s.fort.shield, hit)
		s.fort.shield -= kept
		hit -= kept
		if s.fort.shield <= 0.0: _shield_breaks(s)
	s.fort.hp -= hit
	if hit > 0.0: DealActs.lives_lost(s, hit)
	if hit > 0.0 and not s.led.get("f:dmg"): s.led["f:dmg"] = s.t


## Keystone: the Shield breaks over everyone on the road.
static func _shield_breaks(s: Dictionary) -> void:
	if not s.fort.get("blast"): return
	var was := source(s, "spell:Keystone", "Keystone")
	s.fx.append({ "e": "shieldblast" })
	var dmg: float = s.fort.blast
	s.fort.blast = 0.0
	for e in Lane.live(s): damage(s, e, dmg)
	s.cast = was


## A share of the castle's lives, in whole ones, at least 1.
static func lives(part: float) -> float:
	return maxf(1.0, J.rnd(Num.N.lives * part))


## Lives come back, whole ones as in hit_fort. `shield`: those there is no room for become Shield.
static func gain_lives(s: Dictionary, n: float, shield := false) -> void:
	s.fort.mend += n
	var whole: float = floorf(s.fort.mend + 0.001)
	if whole < 1.0: return
	s.fort.mend = maxf(0.0, s.fort.mend - whole)
	if shield: s.fort.shield += maxf(0.0, s.fort.hp + whole - s.fort.max)
	s.fort.hp = minf(s.fort.max, s.fort.hp + whole)


## Heals every turret by this share of its health, and the castle by `n` lives.
static func repair(s: Dictionary, frac: float, n: float, shield := false) -> void:
	if n: gain_lives(s, n, shield)
	# turrets never heal on their own
	for p in s.slots:
		if p != null and DealActs.heals(s, p):
			p.hp = minf(p.max, p.hp + p.max * frac)


## The hero was knocked out (during a realm-boss fight that spoils "Flawless").
static func note_ko(s: Dictionary) -> void:
	s.led["f:ko"] = 1.0
