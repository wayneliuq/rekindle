class_name Dynasty
## What lasts from castle to castle: levels, Sparks, realms, the Chronicle and the save. Each fall passes the crown to the next castle.

## First-hour lessons: each unlocks something at an action.
const LESSONS := ["spells", "draw", "danger", "forts", "shop", "equips", "pad", "begin", "merge", "price0", "price1", "price2", "price3", "swap",
	"shuffle", "skills", "affinity", "research", "deck", "chronicle", "realms",
	"ranks", "ranged", "resist", "spoils", "heirlooms", "dare"]
const NTH := ["First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth", "Tenth", "Eleventh", "Twelfth", "Thirteenth"]
const KEEP := 30  ## lines of the Chronicle, and lives before this one
const AWAY_MINS := 5.0  ## the player hears what a longer absence earned

const NEWER := "rekindle-newer"  ## a save this version can't read is kept here

static var KEY := "rekindle-v1"
static var SIEGE_KEY := "rekindle-siege-v1"  ## the siege that is being fought
static var CASTLES: Array  ## names in order, for each realm
static var BLOODLINES: Array  ## the mutations

## The full game, one purchase (play/store.gd sets this). Without it these stay open for good: the first realms with their packs,
## one hero from no realm, and these Omens. What was earned before is kept.
const FREE_REALMS := 2.0
const FREE_HEROES := 1
const FREE_OMENS := ["payday", "giants", "toy", "feet"]
static var full := true

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	CASTLES = Cards.REALMS.map(func(r): return J.data("castles.json").filter(func(c): return c.collection == r).map(func(c): return c.name))
	BLOODLINES = J.data("bloodlines.json").filter(func(b): return not b.get("later"))


static func new_dynasty() -> Dictionary:
	return {
		"v": 1.0,
		"lv3": true,
		"level": 0.0,
		"xp": 0.0,
		"banked": 0.0,
		"embers": 0.0,
		"embTotal": 0.0,
		"sieges": 0.0,
		"best": 0.0,
		"castleIx": 0.0,
		"year": 984.0,
		"autoplay": false,
		"chronicle": [],
		"bosses": [],
		"bestCleared": 0.0,
		"realmsCleared": 0.0,
		"lastSeen": 0.0,
		"meta": Meta.new_meta(),
		"realm": 0.0,
		"hero": "tallow",
		"tut": {},
		"away": null,
		"bloodXp": 1.0,
		"bankedLevels": 0.0,
		"house": "The First Kindling",
		"lineOffer": null,
		"gemsPaid": [],
		"packsPaid": [],
		"omens": Prizes.fresh(),
		"realmBest": [],  # by the hidden Danger, which the head start goes by
		"longest": [],  # in seconds, which the player sees
		"lastFall": {},
		"led": Ledger.new_led_book(),
		"deeds": {},
		"claim": [],
		"claims": 0.0,
		"perks": [],
		"titles": [],
		"title": "",
		"foeSense": [],
		"missions": Missions.fresh(),
		"houses": [],
		"founded": 984.0,
		"foundLine": "",
	}


static func castle_name(d: Dictionary) -> String:
	var names := _castles(d)
	return names[int(fmod(d.castleIx, names.size()))]


static func _castles(d: Dictionary) -> Array:
	return CASTLES[int(d.realm)]


## Tallis arrives at the start of siege 2.
static func hero_arrived(d: Dictionary) -> bool:
	return d.sieges >= 1.0


## Heroes you can take: one with each realm, and the ones who were bought.
static func heroes_open(d: Dictionary) -> Array:
	return ["tallow", "brask", "nye", "halla"].slice(0, int(d.meta.realms)) + d.meta.joined


static func learned(d: Dictionary, l: String) -> bool:
	return J.t(d.tut.get(l))


## Marks a lesson learned; true the first time.
static func learn(d: Dictionary, l: String) -> bool:
	if d.tut.get(l): return false
	d.tut[l] = true
	return true


static func skip_lessons(d: Dictionary) -> void:
	for l in LESSONS: d.tut[l] = true


## The best wave of a realm, 0 when there is none.
static func best_in(d: Dictionary, realm: float) -> float:
	return J.nn(J.at(d.realmBest, realm), 0.0)


## The longest siege of a realm in seconds. Sieges of older saves counted waves of about 20 seconds.
static func longest(d: Dictionary, realm: float) -> float:
	return J.nn(J.at(d.longest, realm), 0.0)


## A new line at the top of the Chronicle.
static func _write(d: Dictionary, text: String) -> void:
	d.chronicle.push_front(text)
	d.chronicle.resize(mini(d.chronicle.size(), KEEP))


# ---------------- a siege ends ----------------
## The castle falls: pays what the siege earned, opens realms and names the next castle. Returns what the castle page shows of it.
static func end_siege(d: Dictionary, s: Dictionary, seed_: float) -> Dictionary:
	if was_paid(d, s): return { "xp": 0.0, "embers": 0.0, "shards": 0.0, "wave": s.danger, "lived": Flow.lived(s), "newBest": false, "firsts": [],
		"realmOpened": "", "levelsGained": 0.0, "packs": 0.0 }
	Siege.fall(s)
	var line := "Year %s: %s fell after %s." % [J.s(d.year), castle_name(d), Flow.clock(Flow.lived(s))]
	var end := _pay(d, s)
	end.newBest = Flow.lived(s) > longest(d, s.realm)
	_records(d, s)
	end.firsts = first_kills(d, s)
	end.merge(_open_realms(d, s))
	end.levelsGained = apply_levels(d)
	_count_siege(d, s)
	_write(d, line)
	d.castleIx = 0.0 if end.realmOpened else fmod(d.castleIx + 1.0, _castles(d).size())
	d.year += 3.0 + fmod(seed_, 5.0)
	Deeds.check_deeds(d, s)
	Missions.check(d, s)
	Missions.refresh(d)
	end.packs = boss_packs(d)
	return end


## A siege carries the number of its castle, so one that was read back from an old file can't pay again.
static func number(d: Dictionary, s: Dictionary) -> void:
	s.no = d.sieges


static func was_paid(d: Dictionary, s: Dictionary) -> bool:
	return s.no >= 0.0 and s.no < d.sieges


## This dynasty as it would be if the siege ended now. Nothing changes.
static func after_siege(d: Dictionary, s: Dictionary) -> Dictionary:
	var copy := d.duplicate(true)
	end_siege(copy, s.duplicate(true), s.r.start)
	return copy


## XP, Sparks and Shards of a siege. Spoils that were won and not taken pay what skipping them pays.
static func _pay(d: Dictionary, s: Dictionary) -> Dictionary:
	var xp := J.rnd(s.xp)
	var embers := J.rnd(s.embers)
	add_income(d, xp, embers)
	Prizes.reach(d, s)
	d.sieges += 1.0
	var shards := J.rnd(J.nn(s.sp.get("shards"), 0.0))
	for p in s.sp.picks: shards += Spoils.worth(p)
	shards += 3.0 * s.sp.won.size()
	if not s.begun: shards = 0.0  # a castle that never fought
	d.meta.shards += shards
	Heroes.bank(d, s)
	if d.sieges == 1.0: d.meta.freePack = true
	return { "xp": xp, "embers": embers, "shards": shards, "wave": s.danger, "lived": Flow.lived(s) }


static func _records(d: Dictionary, s: Dictionary) -> void:
	d.best = maxf(d.best, s.danger)
	for b in s.bossKills: if not d.bosses.has(b): d.bosses.append(b)
	while d.realmBest.size() <= s.realm: d.realmBest.append(0.0)
	d.realmBest[int(s.realm)] = maxf(best_in(d, s.realm), s.danger)
	while d.longest.size() <= s.realm: d.longest.append(0.0)
	d.longest[int(s.realm)] = maxf(longest(d, s.realm), Flow.lived(s))
	if Lane.fought(s) > 0.0: d.lastFall[J.k(s.realm)] = { "wave": s.danger, "level": s.level, "lived": Flow.lived(s), "bosses": s.bossAt / 10.0 - 1.0 }


## Beating a realm boss opens the next realm and makes it the next castle's. `behind`: the next realm belongs to the full game.
static func _open_realms(d: Dictionary, s: Dictionary) -> Dictionary:
	var out := { "realmOpened": "" }
	for i in Cards.REALMS.size() - 1:
		var to := i + 2.0  # realms open once this boss is beaten
		if not s.bossKills.has(Lane.REALM_BOSS[i]) or d.meta.realms >= to: continue
		if not full and to > FREE_REALMS:
			if d.meta.reached < to: out.behind = true
			d.meta.reached = maxf(d.meta.reached, to)
			continue
		d.meta.realms = to
		d.realm = i + 1.0
		out.realmOpened = Cards.REALMS[i + 1]
	return out


## The siege's counters join those of this life and of all lives.
static func _count_siege(d: Dictionary, s: Dictionary) -> void:
	for led in [d.led.dyn, d.led.life]:
		Ledger.merge_led(led, s.led)
		Ledger.top(led, "mx:level", d.level)
	Ledger.note(d.led.dyn, "heirs")
	if s.danger <= 1.0: Ledger.note(d.led.life, "sec:w1")
	if d.sieges == 13.0 and castle_name(d) == "The Last Light": Ledger.note(d.led.life, "sec:13")


## Bosses of this siege that were never beaten before. The save remembers them for good, under the name `gemsPaid`.
static func first_kills(d: Dictionary, s: Dictionary) -> Array:
	var out := []
	for b in s.bossKills:
		if d.gemsPaid.has("boss:" + b): continue
		d.gemsPaid.append("boss:" + b)
		out.append(b)
	return out


## Free packs for every realm boss beaten and not paid for yet; returns how many were added. packsPaid stays in the save, so
## a boss never pays twice, not even after reincarnating.
static func boss_packs(d: Dictionary) -> float:
	var won := 0.0
	for b in Lane.REALM_BOSS:
		if not d.bosses.has(b) or d.packsPaid.has(b): continue
		d.packsPaid.append(b)
		won += Meta.BOSS_PACKS
	d.meta.wonPacks += won
	return won


## Opens the realms that were reached, or without the full game the free ones among them. True when a realm opened that was closed.
static func gate(d: Dictionary) -> bool:
	var m: Dictionary = d.meta
	var was: float = m.realms
	m.reached = maxf(m.reached, was)
	m.realms = m.reached if full else minf(m.reached, FREE_REALMS)
	if d.realm >= m.realms:
		d.realm = m.realms - 1.0
		d.castleIx = 0.0
	return m.realms > was


# ---------------- levels ----------------
## The wave a new castle may skip to: a share of the wave it should reach, from where the last one fell and the levels gained
## since, and short of the best wave of this realm. 1 = nothing to skip.
static func ahead_wave(d: Dictionary) -> float:
	var last = d.lastFall.get(J.k(d.realm))
	if last == null: return 1.0
	var reach: float = last.wave + log(Num.dmg_mult(d.level) / Num.dmg_mult(last.level)) / log(Num.of_realm("hpGrowth", d.realm))
	var most := minf(reach, best_in(d, d.realm))
	var to := floorf(maxf(most * Num.N.aheadShare, most - Num.N.musterBuffer))
	return to if to >= Num.N.aheadFrom else 1.0


## What the player reads of that skip, from the siege before: the seconds, and the bosses it had beaten by then.
static func ahead_part(d: Dictionary, what: String) -> float:
	var last = d.lastFall.get(J.k(d.realm))
	if last == null: return 0.0
	var part: float = minf(1.0, ahead_wave(d) / maxf(1.0, last.wave)) if ahead_wave(d) > 1.0 else 0.0
	return floorf(last.get(what, last.wave * Num.N.aheadS if what == "lived" else floorf(last.wave / 10.0)) * part + 0.001)


## Turns XP into levels, up to the cap; what comes after that is banked for the next life. Returns the levels gained.
static func apply_levels(d: Dictionary) -> float:
	var next := level_preview(d, d.xp)
	d.level += next.gain
	d.xp = next.into
	if next.capped and d.xp >= next.need:
		d.banked += d.xp
		d.xp = 0.0
	return next.gain


## What this much XP would bring: levels, and how far the one after those is.
static func level_preview(d: Dictionary, xp: float) -> Dictionary:
	var level: float = d.level
	var cap := Meta.level_cap(d.meta)
	while level < cap and xp >= Num.level_cost(level):
		xp -= Num.level_cost(level)
		level += 1.0
	return { "gain": level - d.level, "into": xp, "need": Num.level_cost(level), "capped": level >= cap }


# ---------------- reincarnation ----------------
static func can_reincarnate(d: Dictionary) -> bool:
	return d.level >= Meta.level_cap(d.meta)


## Levels' worth of XP past the cap.
static func banked_levels(d: Dictionary) -> float:
	var xp: float = d.banked + d.xp
	var n := 0.0
	while xp >= Num.level_cost(d.level + n) and n < 150.0:
		xp -= Num.level_cost(d.level + n)
		n += 1.0
	return n


## What a reincarnation gives now, for good.
static func rebirth_boost(d: Dictionary) -> Dictionary:
	var lives: float = d.meta.rebirths + 1.0
	var banked: float = d.bankedLevels + banked_levels(d)
	return { "dmg": pow(Num.heritage_dmg(), lives), "hp": pow(Num.heritage_hp(), lives), "xp": 1.0 + 0.5 * lives + 0.1 * banked,
		"cap": Num.N.levelCap + Num.N.capPerRebirth * lives }


## Three mutations to choose from that aren't carried yet.
static func offer_lines(d: Dictionary, seed_: float) -> Array:
	var pool := BLOODLINES.map(func(b): return b.name).filter(func(n): return not d.meta.bloodlines.has(n))
	var out := []
	var h := J.u32(seed_)
	while pool and out.size() < 3:
		h = J.u32(h * 1103515245.0 + 12345.0)
		out.append(pool.pop_at(int(fmod(h, pool.size()))))
	return out


## What comes before a new life: the siege being fought ends and pays, and what was earned while away is added.
static func settle(d: Dictionary, s: Variant = null) -> void:
	if s != null: end_siege(d, s, s.r.start)
	collect_away(d)


## A new life: level, skills, income while away and castle order start over; cards, ranks, Shards, Sparks, research, realms and mutations
## stay. Returns the line that goes into the Chronicle, "" when the time hasn't come.
static func reincarnate(d: Dictionary, line: Variant, _seed: float) -> String:
	if not can_reincarnate(d): return ""
	var boost := rebirth_boost(d)
	var m: Dictionary = d.meta
	d.houses.push_front(house_sum(d))
	d.houses.resize(mini(d.houses.size(), KEEP))
	d.led.dyn = {}
	d.bankedLevels += banked_levels(d)
	m.rebirths += 1.0
	d.bloodXp = boost.xp
	if BLOODLINES.any(func(b): return b.name == line) and not m.bloodlines.has(line): m.bloodlines.append(line)
	for part in ["level", "xp", "banked", "bestCleared", "realmsCleared", "castleIx"]: d[part] = 0.0
	d.lastFall = {}
	d.omens = Prizes.fresh()
	m.skills = {}
	m.freeRespec = true
	d.year = ceilf((d.year + 100.0) / 100.0) * 100.0
	d.house = kindling_name(m.rebirths + 1.0)
	d.founded = d.year
	d.foundLine = J.nn(line, "")
	d.lineOffer = null
	var text := "%s, Year %s.%s" % [d.house, J.s(d.year), " New mutation: %s." % line if line else ""]
	_write(d, text)
	return text


## The name of the nth life: the First Kindling, the Second Kindling…
static func kindling_name(n: float) -> String:
	return "The %s Kindling" % NTH[int(n) - 1] if n <= NTH.size() else "Kindling " + J.s(n)


## This life as the Chronicle lists it, also once it has ended.
static func house_sum(d: Dictionary) -> Dictionary:
	var realm: float = d.meta.realms - 1.0
	return { "name": d.house, "from": d.founded, "to": d.year, "line": d.foundLine, "realm": realm, "best": longest(d, realm),
		"level": d.led.dyn.get("mx:level", d.level), "heirs": d.led.dyn.get("heirs", 0.0), "chron": d.chronicle.duplicate() }


# ---------------- the save ----------------
## Reads a dynasty from this text, else from this device's save, else starts a new one. A save that a newer version wrote, or that is
## damaged, is put aside first: the new one takes its place.
static func load_dynasty(text: Variant = null) -> Dictionary:
	var mine = J.load_text(KEY) if text == null else null
	var d = J.parse(J.nn(text, J.nn(mine, "")))
	if not d is Dictionary or d.get("v") != 1.0:
		if mine: J.save_text(NEWER, mine)
		return new_dynasty()
	var out := _fit(new_dynasty(), d)
	Moved.castle(out)
	out.missions = Missions.restore(d.get("missions"))
	if d.get("decrees") is Dictionary:  # Royal Decrees became Missions: pay what they still owed on unclaimed deeds
		for n in J.vals(d.decrees.get("bonus")): if n is float: out.meta.shards += n
	out.erase("decrees")
	_true_times(out)
	boss_packs(out)  # saves from before realm bosses gave packs
	gate(out)
	if not (d.get("meta") is Dictionary and d.meta.get("deckOf") is float and d.meta.deckOf == Meta.DECK_SIZE): Decks.grow(out)
	Decks.restore(out)
	return out


## Until 2027 a head start counted its time once for every Danger it skipped, so a record could be hours. No siege lasts longer than its
## Danger takes to rise; a time far over that becomes that time.
static func _true_times(d: Dictionary) -> void:
	for i in d.longest.size():
		var most: float = best_in(d, i) * Num.of_realm("riseS", i)
		if most > 0.0 and d.longest[i] > most * 2.0: d.longest[i] = most
	for k in d.lastFall:
		var last = d.lastFall[k]
		if not last is Dictionary or not last.get("lived") is float: continue
		if last.lived > last.wave * Num.of_realm("riseS", float(k)) * 2.0:
			last.lived = last.wave * Num.of_realm("riseS", float(k))
			last.bosses = minf(J.nn(last.get("bosses"), 0.0), floorf(last.wave / 10.0))


## The saved values in the shape of a new dynasty. What is missing, null or of another type starts new; what only a newer version knows
## stays. A part that is null in a new dynasty (a job, an offer) is taken as it was saved.
static func _fit(fresh: Dictionary, saved: Dictionary) -> Dictionary:
	var out := saved.duplicate()
	for k in fresh:
		var was = saved.get(k)
		if fresh[k] == null: out[k] = was if was is Dictionary or was is Array else null
		elif typeof(was) != typeof(fresh[k]): out[k] = fresh[k]
		elif was is Dictionary and k != "owned": out[k] = _fit(fresh[k], was)  # no starter cards on top of the player's own
	return out


static func save_dynasty(d: Dictionary) -> void:
	J.save_text(KEY, J.json(d))


static func reset_dynasty() -> void:
	J.erase_text(KEY)


# ---------------- income while playing and while away ----------------
## Per minute: grows with the highest wave cleared and the realms cleared. Zero until a wave is cleared.
static func passive_rate(d: Dictionary) -> Dictionary:
	if d.bestCleared <= 0.0: return { "xp": 0.0, "embers": 0.0 }
	var w: float = maxf(0.0, d.bestCleared - 1.0)
	var rs: Dictionary = d.meta.research
	var xp: float = Num.N.passiveXp * (pow(Num.N.xpGrowth, w) * pow(Num.N.passiveRealmMult, d.realmsCleared))
	var embers: float = Num.N.passiveEmbers * (pow(Num.N.emberGrowth, w) * pow(Num.N.realmEmbers, d.realmsCleared))
	return { "xp": xp * Meta.research_mult(rs, "Quick Study"), "embers": embers * Meta.research_mult(rs, "Spark Coffers") }


## A newly cleared wave (and realm) raises the income at once.
static func note_cleared(d: Dictionary, wave: float, realm_boss_down: bool) -> void:
	d.bestCleared = maxf(d.bestCleared, wave)
	if realm_boss_down: d.realmsCleared = maxf(d.realmsCleared, d.realm + 1.0)


## Adds the income since lastSeen, up to the hours it is held. A long absence waits in d.away until the player can be told. Returns what was earned.
## When the clock goes back, lastSeen stays ahead, so no hour is paid twice; but not further than that many hours.
static func accrue(d: Dictionary, now: float) -> Dictionary:
	if not d.lastSeen: d.lastSeen = now
	var most := Meta.away_cap_h(d.meta) * 60.0
	var mins := clampf((now - d.lastSeen) / 60000.0, 0.0, most)
	d.lastSeen = clampf(d.lastSeen, now, now + most * 60000.0)
	var rate := passive_rate(d)
	var got := { "xp": rate.xp * mins, "embers": rate.embers * mins, "mins": mins }
	if mins < AWAY_MINS or got.xp < 1.0 and got.embers < 1.0:
		add_income(d, got.xp, got.embers)
		return got
	if d.away == null: d.away = { "xp": 0.0, "embers": 0.0, "mins": 0.0, "research": [] }
	for k in got: d.away[k] += got[k]
	return got


static func add_income(d: Dictionary, xp: float, embers: float) -> void:
	d.xp += xp
	d.embers += embers
	d.embTotal += embers
	d.meta.emberEarned += embers


## Adds the income that waits and writes the line. Returns the line, "" when nothing waits.
static func collect_away(d: Dictionary) -> String:
	if d.away == null: return ""
	var a: Dictionary = d.away
	d.away = null
	add_income(d, a.xp, a.embers)
	Ledger.note(d.led.life, "away:mins", J.rnd(a.mins))
	if a.mins >= 480.0: Ledger.note(d.led.life, "away8")
	Deeds.check_deeds(d)
	var time := "%.1f h" % (a.mins / 60.0) if a.mins >= 60.0 else "%s min" % J.s(J.rnd(a.mins))
	var text := "Year %s: while you were away %s, you earned %s Sparks and %s XP." % [J.s(d.year), time, J.loc(floorf(a.embers)), J.loc(floorf(a.xp))]
	_write(d, text)
	return text
