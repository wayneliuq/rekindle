class_name Dynasty
# The dynasty between sieges (prototype): XP banks during a siege and new levels apply to the next
# heir; Sparks add up; each fall passes the crown to the next castle.

## Castles in order, per realm.
static var CASTLES_BY_REALM: Array
static var CASTLES: Array
## The bloodline bank (the two marked later need hero deeds and two-hero sieges first).
static var BLOODLINES: Array
## First-hour lessons: each unlocks on an action (SPEC §9).
static var LESSONS: Array
# ---------------- Gems (SPEC §7.5): shared platform wallet, milestones only, each pays once ----------------
static var GEMS: Dictionary
static var KEY: String
## Kindling words: bloodlines became mutations with new names, Heirloom Coffers became Spark Coffers.
static var OLD_LINE: Dictionary
static var ORD: Array

## The full game, one purchase (play/store.gd sets this). Without it these stay open for good: the first realms with their packs,
## one hero from no realm, and these Omens. What was earned before is kept, and a purchase never makes anyone stronger or faster.
static var full := true
const FREE_REALMS := 2.0
const FREE_HEROES := 1
const FREE_OMENS := ["payday", "giants", "toy", "feet"]

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	CASTLES_BY_REALM = Cards.REALMS.map(func(r: String): return J.data("castles.json").filter(func(c): return (c.collection == r)).map(func(c): return c.name))
	CASTLES = CASTLES_BY_REALM[0.0]
	BLOODLINES = J.data("bloodlines.json").filter(func(b): return (not b.get("later")))
	LESSONS = ["spells", "draw", "forts", "shop", "equips", "salvage", "skills", "affinity", "research", "deck", "chronicle", "realms", "ranks", "sites", "ranged", "spoils", "heirlooms", "dare"]
	GEMS = { "miniBoss": 5.0, "realmBoss": 25.0, "realmClear": 25.0 }
	KEY = "rekindle-v1"
	OLD_LINE = {
		"Salt-Blooded": "Slow Burn",
		"Merchant Princes": "Hard Bargainer",
		"Iron Line": "Iron Will",
		"Storied House": "Old Stories",
		"Scholars' Blood": "Pleomane's Notes",
		"Wild Blood": "Wild Spark",
		"Shard-Kin": "Shard Hoarder",
		"Gilded Heirs": "Spark-Hungry",
		"Seers' Line": "Second Sight",
		"Twin Born": "Split Spark",
		"Founders' Luck": "Old Habits",
	}
	ORD = ["First", "Second", "Third", "Fourth", "Fifth", "Sixth", "Seventh", "Eighth", "Ninth", "Tenth", "Eleventh", "Twelfth", "Thirteenth"]


# type Bloodline = { name: string; boon: string; cost?: string; later?: boolean };

# export type Lesson = typeof LESSONS[number];

# export type Dynasty = {
#   v: 1; level: number; xp: number; banked: number; embers: number; embTotal: number;
#   sieges: number; best: number; castleIx: number; year: number; sandbox: boolean; autoplay: boolean;
#   chronicle: string[]; bosses: string[];
#   /** Passive income: grows with the highest wave cleared and realms cleared in this dynasty; resets on reincarnation. */
#   bestCleared: number; realmsCleared: number; lastSeen: number;
#   /** collection, deck, ranks, skills, research */ meta: Meta;
#   /** the realm and hero chosen for the next siege */ realm: number; hero: string;
#   /** first-hour lessons learned */ tut: Partial<Record<Lesson, true>>;
#   /** income from time away, waiting for Collect on the Chronicle card */ away: { xp: number; embers: number; mins: number; research: string[] } | null;
#   /** reincarnation: XP multiplier from the bloodline, levels' worth of XP banked past the cap over all reincarnations, the house's name, bloodlines on offer */
#   bloodXp: number; bankedLevels: number; house: string; lineOffer: string[] | null;
#   /** platform: the lifetime leaderboard run id, Gem milestones already paid, best wave per realm */ run: string; gemsPaid: string[]; realmBest: number[];
#   /** playtest kit: set once any dev tool is used; the leaderboard then gets no score from this dynasty */ devUsed?: boolean;
#   /** levels were tripled (2026-12-14): saves without this flag have their level ×3 on load */ lv3?: boolean;
#   /** Muster: per realm, the wave the last heir fell at and the level it fought with */ lastFall?: Record<number, { wave: number; level: number }>;
#   /** the Chronicle (spec 01-chronicle): the Ledger, deed tiers done, tiers waiting for Claim, tiers claimed so far,
#    *  deed perks, titles and looks earned (and the ones shown), Foe-sense foes, Missions, past dynasties, recent deeds */
#   led: LedBook; deeds: Record<string, number>; claim: string[]; claims: number; perks: string[]; titles: string[]; title: string;
#   looks: string[]; look: string; foeSense: string[]; missions: Missions; houses: HouseSum[]; founded: number; foundLine: string; deedLog: string[];
# };

# One finished dynasty, for the Chronicle's Houses page.
# type HouseSum = { name: string; from: number; to: number; line: string; realm: number; best: number; level: number; heirs: number; chron: string[] };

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
		"sandbox": false,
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
		"run": "",
		"gemsPaid": [],
		"packsPaid": [],
		"omens": Prizes.fresh(),
		"realmBest": [],
		"led": Ledger.new_led_book(),
		"deeds": {},
		"claim": [],
		"claims": 0.0,
		"perks": [],
		"titles": [],
		"title": "",
		"looks": [],
		"look": "",
		"foeSense": [],
		"missions": Missions.fresh(),
		"houses": [],
		"founded": 984.0,
		"foundLine": "",
		"deedLog": [],
	}


static func castle_name(d: Dictionary) -> String:
	var list: Array = J.at(CASTLES_BY_REALM, d.realm) if J.at(CASTLES_BY_REALM, d.realm) != null else CASTLES
	return J.nn(J.at(list, fmod(d.castleIx, list.size())), "Saltmarrow")


## Tallis arrives at the start of siege 2.
static func hero_arrived(d: Dictionary) -> bool:
	return d.sieges >= 1.0


## Heroes you can take: one with each realm, and the ones who were bought.
static func heroes_open(d: Dictionary) -> Array:
	return ["tallow", "brask", "nye", "halla"].slice(0, int(d.meta.realms)) + d.meta.get("joined", [])


static func learned(d: Dictionary, l: String) -> bool:
	return J.t(d.tut.get(l))


## Mark a lesson learned; returns true the first time.
static func learn(d: Dictionary, l: String) -> bool:
	if d.tut.get(l):
		return false
	d.tut[l] = true
	return true


static func skip_lessons(d: Dictionary) -> void:
	for l in LESSONS:
		d.tut[l] = true


# export type SiegeEnd = { line: string; levelsGained: number; xp: number; embers: number; wave: number; newBest: boolean; realmOpened: string; gems: number; gemFor: string[]; deeds: string[]; /** Shards from Spoils past the queue */ shards: number };

static func end_siege(d: Dictionary, s: Dictionary, seed_: float) -> Dictionary:
	Siege.fall(s)  # a siege ended any other way (Rewind, a bot's time cap) falls first, and pays the same
	var line: String = "Year " + J.s(d.year) + ": " + castle_name(d) + " fell at wave " + J.s(s.wave) + "."
	var xp: float = J.rnd(s.xp)
	var embers: float = J.rnd(s.embers)
	d.xp += xp
	d.embers += embers
	d.embTotal += embers
	Prizes.reach(d, s)
	d.sieges += 1.0
	d.meta.emberEarned += embers
	var shards: float = J.rnd(J.nn(J.g(s.sp, "shards"), 0.0))
	if not Siege.one_pace:  # spoils won but not taken yet pay what skipping them pays
		for p in s.sp.picks: shards += Spoils.worth(p)
		shards += 3.0 * s.sp.get("won", []).size()
		if s.sp.calls == 0.0: shards = 0.0  # a castle that never fought
		Heroes.bank(d, s)
	d.meta.shards += shards  # Spoils left untaken turn into Shards
	if d.sieges == 1.0:
		d.meta.freePack = true  # the first fall gives one free pack
	var new_best: bool = s.wave > d.best
	d.best = maxf(d.best, s.wave)
	for b in s.bossKills:
		if not d.bosses.has(b):
			d.bosses.append(b)
	while d.realmBest.size() <= s.realm:
		d.realmBest.append(0.0)
	d.realmBest[s.realm] = maxf((J.at(d.realmBest, s.realm) if J.at(d.realmBest, s.realm) != null else 0.0), s.wave)
	(J.dflt(d, "lastFall", {}))[J.k(s.realm)] = { "wave": s.wave, "level": s.level }
	var t1_ = gem_milestones(d, s)
	var gems = t1_.get("gems")
	var gem_for = t1_.get("gemFor")
	# beating a realm boss opens the next realm (its cards, packs, research and hero), selected by default
	var realm_opened: String = ""
	var behind := false  # the next realm belongs to the full game
	var arr2_ = Siege.REALM_BOSS
	for i in arr2_.size():
		var b = arr2_[i]
		if (s.bossKills.has(b) and (d.meta.realms < (i + 2.0))) and ((i + 1.0) < Cards.REALMS.size()):
			if not full and i + 2.0 > FREE_REALMS:
				behind = behind or J.nn(d.meta.get("reached"), 1.0) < i + 2.0
				d.meta.reached = maxf(J.nn(d.meta.get("reached"), 1.0), i + 2.0)
				continue
			d.meta.realms = i + 2.0
			d.realm = i + 1.0
			realm_opened = Cards.REALMS[(i + 1.0)]
	var levels_gained: float = apply_levels(d)
	# the Chronicle: the siege's counters join the dynasty's and the lifetime's; a few deeds are about the siege's end
	var life: Dictionary = d.led.life
	Ledger.merge_led(d.led.dyn, s.led)
	Ledger.merge_led(life, s.led)
	Ledger.top(life, "mx:level", d.level)
	Ledger.top(d.led.dyn, "mx:level", d.level)
	Ledger.note(d.led.dyn, "heirs")
	if s.wave <= 1.0:
		Ledger.note(life, "sec:w1")
	if (d.sieges == 13.0) and (castle_name(d) == "The Last Light"):
		Ledger.note(life, "sec:13")
	d.chronicle.push_front(line)
	J.resize(d.chronicle, minf(d.chronicle.size(), 30.0))
	d.castleIx = 0.0 if realm_opened else fmod((d.castleIx + 1.0), (J.at(CASTLES_BY_REALM, d.realm) if J.at(CASTLES_BY_REALM, d.realm) != null else CASTLES).size())
	d.year += 3.0 + (fmod(seed_, 5.0))
	var deeds: Array = Deeds.check_deeds(d, s)
	Missions.check(d, s)
	Missions.refresh(d)
	var end := { "line": line, "levelsGained": levels_gained, "xp": xp, "embers": embers, "wave": s.wave, "newBest": new_best, "realmOpened": realm_opened, "gems": gems, "gemFor": gem_for, "deeds": deeds, "shards": shards }
	if not Siege.one_pace: end.packs = boss_packs(d)
	if behind: end.behind = true
	return end


## Opens the realms that were reached, or without the full game the free ones among them. True when a realm opened that was closed.
static func gate(d: Dictionary) -> bool:
	var m: Dictionary = d.meta
	var was: float = m.realms
	var got: float = maxf(J.nn(m.get("reached"), 1.0), was)
	m.realms = got if full else minf(got, FREE_REALMS)
	if got > m.realms or m.has("reached"): m.reached = got
	if d.realm >= m.realms:
		d.realm = m.realms - 1.0
		d.castleIx = 0.0
	return m.realms > was


## Gems a siege earns: the first kill of each mini-boss 5, of each realm boss 25, plus 25 for clearing the realm the
##  first time. Paid milestones are kept in the save so they never pay twice (not even after reincarnating).
static func gem_milestones(d: Dictionary, s: Dictionary) -> Dictionary:
	var gems: float = 0.0
	var gem_for: Array = []
	for b in s.bossKills:
		var key: String = "boss:" + b
		if d.gemsPaid.has(key):
			continue
		d.gemsPaid.append(key)
		if Siege.REALM_BOSS.has(b):
			gems += GEMS.realmBoss + GEMS.realmClear
			gem_for.append((b + " (realm cleared)"))
		else:
			gems += GEMS.miniBoss
			gem_for.append(b)
	return { "gems": gems, "gemFor": gem_for }


## Free packs for every realm boss beaten and not paid for yet; returns how many were added. packsPaid stays in the save, so
## a boss never pays twice, not even after reincarnating.
static func boss_packs(d: Dictionary) -> float:
	var won := 0.0
	for b in Siege.REALM_BOSS:
		if not d.bosses.has(b) or d.packsPaid.has(b): continue
		d.packsPaid.append(b)
		won += Meta.BOSS_PACKS
	d.meta.wonPacks += won
	return won


## The leaderboard's second number: highest realm reached × 1000 + the best wave in it.
static func board_stat(d: Dictionary) -> float:
	var r: float = maxf(0.0, (d.meta.realms - 1.0))
	return ((r + 1.0) * 1000.0) + minf(999.0, (J.at(d.realmBest, r) if J.at(d.realmBest, r) != null else (d.best if (r == 0.0) else 0.0)))


## Turn banked XP into levels, up to the cap (20, +10 per reincarnation); XP past the cap keeps banking.
## Muster: the wave the next heir starts at, so no time goes to waves that are too easy. The last
##  heir's fall wave plus the waves its new power buys (log of the damage gained over log of enemy health growth) is
##  where this heir should fall; it starts N.musterBuffer waves before that, never past the realm's best less a margin.
static func muster_wave(d: Dictionary) -> float:
	var lf = J.g(d.get("lastFall"), J.k(d.realm))
	if not (lf != null):
		return 1.0
	var best: float = J.at(d.realmBest, d.realm) if J.at(d.realmBest, d.realm) != null else 0.0
	var predicted: float = lf.wave + (log((Num.dmg_mult(d.level) / float(Num.dmg_mult(lf.level)))) / float(log(Num.N.hpGrowth)))
	return maxf(1.0, floorf(minf((predicted - Num.N.musterBuffer), (best - Num.N.musterMargin))))


## The wave a new castle may skip to: a share of the wave it should reach, from where the last one fell and the levels gained
## since, and short of the best wave of this realm. 1 = nothing to skip.
static func ahead_wave(d: Dictionary) -> float:
	var last = J.g(d.get("lastFall"), J.k(d.realm))
	if last == null: return 1.0
	var best: float = J.nn(J.at(d.realmBest, d.realm), 0.0)
	var reach: float = last.wave + log(Num.dmg_mult(d.level) / float(Num.dmg_mult(last.level))) / log(Num.N.hpGrowth)
	var to := floorf(maxf(minf(reach, best) * Num.N.aheadShare, minf(reach, best) - Num.N.musterBuffer))
	if fmod(to, 10.0) == 0.0: to -= 1.0
	return to if to >= Num.N.aheadFrom else 1.0


static func apply_levels(d: Dictionary) -> float:
	var n: float = 0.0
	while d.xp >= Num.level_cost(d.level):
		if d.level >= Meta.level_cap(d.meta):
			d.banked += d.xp
			d.xp = 0.0
			break
		d.xp -= Num.level_cost(d.level)
		d.level += 1.0
		n += 1.0
	return n


## What the next heir gets from XP banked so far (nothing changes): levels gained, and the XP into / needed for the
##  level after those. Stops at the cap like applyLevels.
static func level_preview(d: Dictionary, xp: float) -> Dictionary:
	var lv: float = d.level
	var gain: float = 0.0
	var cap: float = Meta.level_cap(d.meta)
	while (lv < cap) and (xp >= Num.level_cost(lv)):
		xp -= Num.level_cost(lv)
		lv += 1.0
		gain += 1.0
	return { "gain": gain, "into": xp, "need": Num.level_cost(lv), "capped": (lv >= cap) }


# ---------------- reincarnation (SPEC §3.4, Reincarnation v2) ----------------
static func can_reincarnate(d: Dictionary) -> bool:
	return d.level >= Meta.level_cap(d.meta)


## Levels' worth of XP banked past the cap (on the same cost curve).
static func banked_levels(d: Dictionary) -> float:
	var xp: float = d.banked + d.xp
	var n: float = 0.0
	var lv: float = d.level
	while (xp >= Num.level_cost(lv)) and (n < 150.0):
		xp -= Num.level_cost(lv)
		lv += 1.0
		n += 1.0
	return n


## What a reincarnation gives now: Heritage ×2 damage and ×1.5 health for good, and the bloodline XP multiplier.
static func rebirth_boost(d: Dictionary) -> Dictionary:
	var r_: float = d.meta.rebirths + 1.0
	var b_: float = d.bankedLevels + banked_levels(d)
	return { "dmg": J.pw(Num.heritage_dmg(), r_), "hp": J.pw(Num.heritage_hp(), r_), "xp": ((1.0 + (0.5 * r_)) + (0.1 * b_)), "cap": (Num.N.levelCap + (Num.N.capPerRebirth * r_)) }


## Three bloodline traits to choose from (ones you already carry are left out).
static func offer_lines(d: Dictionary, seed_: float) -> Array:
	var pool: Array = BLOODLINES.filter(func(b): return (not d.meta.bloodlines.has(b.name))).map(func(b): return b.name)
	var out: Array = []
	var h: float = J.u32(seed_)
	while pool.size() and (out.size() < 3.0):
		h = J.u32(((h * 1103515245.0) + 12345.0))
		out.append(J.splice(pool, fmod(h, pool.size()), 1.0, [])[0.0])
	return out


## Found a new dynasty: level, skills, passive income and castle order reset; cards, ranks, Shards, Sparks, research, realms and bloodlines stay.
static func reincarnate(d: Dictionary, line, seed_: float) -> String:
	if not can_reincarnate(d):
		return ""
	var boost: Dictionary = rebirth_boost(d)
	d.houses.push_front(house_sum(d))
	J.resize(d.houses, minf(d.houses.size(), 30.0))
	d.led.dyn = {}
	d.bankedLevels += banked_levels(d)
	d.meta.rebirths += 1.0
	d.bloodXp = boost.xp
	if (line and BLOODLINES.any(func(b): return (b.name == line))) and (not d.meta.bloodlines.has(line)):
		d.meta.bloodlines.append(line)
	d.level = 0.0
	d.xp = 0.0
	d.banked = 0.0
	d.bestCleared = 0.0
	d.realmsCleared = 0.0
	d.castleIx = 0.0
	d.lastFall = {}
	d.omens = Prizes.fresh()
	d.meta.skills = {}
	d.meta.freeRespec = true
	d.meta.extraRespec = J.t(J.g(d.meta.gemUps, "respec"))
	d.year = ceilf(((d.year + 100.0) / 100.0)) * 100.0
	d.house = kindling_name(d.meta.rebirths + 1.0)
	d.founded = d.year
	d.foundLine = line if line != null else ""
	d.lineOffer = null
	var text: String = d.house + ", Year " + J.s(d.year) + "." + ((" New mutation: " + line + ".") if line else "")
	d.chronicle.push_front(text)
	J.resize(d.chronicle, minf(d.chronicle.size(), 30.0))
	return text


## The name of your nth life (1 = the first): the First Kindling, the Second Kindling…
static func kindling_name(n: float) -> String:
	return ("The " + J.s(J.at(ORD, (n - 1.0))) + " Kindling") if J.at(ORD, (n - 1.0)) else ("Kindling " + J.s(n))


## Saves from before the kindling words: old bloodline and research names, "The House of X" lives.
static func rename_old(d: Dictionary) -> void:
	var ln: Callable = func(x: String): return (OLD_LINE.get(x) if OLD_LINE.get(x) != null else x)
	var m: Dictionary = d.meta
	m.bloodlines = m.bloodlines.map(ln)
	if d.lineOffer != null:
		d.lineOffer = d.lineOffer.map(ln)
	d.foundLine = ln.call((d.foundLine if d.foundLine != null else ""))
	if m.research.get("Heirloom Coffers") != null:
		m.research["Spark Coffers"] = m.research.get("Heirloom Coffers")
		m.research.erase("Heirloom Coffers")
	for j in [m.job, m.job2]:
		if J.g(j, "name") == "Heirloom Coffers":
			j.name = "Spark Coffers"
	if d.house.begins_with("The House of"):
		d.house = kindling_name(m.rebirths + 1.0)
	var arr3_ = d.houses
	for i in arr3_.size():
		var h = arr3_[i]
		h.line = ln.call(h.line)
		if h.name.begins_with("The House of"):
			h.name = kindling_name(m.rebirths - i)


## Read a dynasty from a save string (the platform slot), else from this phone's save, else a fresh one.
static func load_dynasty(from_slot = null) -> Dictionary:
	var raw = from_slot if from_slot != null else J.load_text(KEY)
	if raw:
		var d = J.parse(raw.replace("\"Confluence\"", "\"Water Fusion\""))
		if d is Dictionary and d.get("v") == 1.0:
			var fresh: Dictionary = new_dynasty()
			var old: bool = d.get("tut") == null
			var out: Dictionary = J.mix([fresh, d, { "meta": J.mix([fresh.meta, J.nn(d.get("meta"), {})]) }])
			if old and (out.sieges > 0.0):
				skip_lessons(out)  # saves from before the first-hour lessons already know everything
			if out.bosses.has("Drownmother") and (out.meta.realms < 2.0):
				out.meta.realms = 2.0
			if (not out.realmBest.size()) and out.best:
				out.realmBest = [out.best]
			# same power: 3 new levels = 1 old level
			if not d.get("lv3"):
				out.level *= 3.0
				out.lv3 = true
			if d.get("led") == null:
				backfill_chronicle(out)  # saves from before the Chronicle: credit what the save already knows
			out.missions = Missions.restore(d.get("missions"))
			if d.get("decrees") is Dictionary:  # saves from before Missions: pay what Royal Decrees still owed on unclaimed deeds
				for n in J.vals(d.decrees.get("bonus")): if n is float: out.meta.shards += n
			out.erase("decrees")
			rename_old(out)
			boss_packs(out)  # saves from before realm bosses gave packs
			gate(out)
			Decks.restore(out)
			return out
	return new_dynasty()


static func save_dynasty(d: Dictionary) -> void:
	J.save_text(KEY, J.json(d))


static func reset_dynasty() -> void:
	J.erase_text(KEY)


# ---------------- passive income (open or closed) ----------------
## Per minute: base × kill growth^(highest wave cleared − 1) × the realm bonus per realm cleared. Zero until a wave is cleared.
static func passive_rate(d: Dictionary) -> Dictionary:
	if d.bestCleared <= 0.0:
		return { "xp": 0.0, "embers": 0.0 }
	# XP follows kill XP's growth per wave, Sparks kill Sparks' (rebalance v1: 12 h away ≈ one 30-minute rewind of active play)
	var w: float = maxf(0.0, (d.bestCleared - 1.0))
	var mx: float = J.pw(Num.N.xpGrowth, w) * J.pw(Num.N.passiveRealmMult, d.realmsCleared)
	var me: float = J.pw(Num.N.emberGrowth, w) * J.pw(Num.N.realmEmbers, d.realmsCleared)
	var rs: Dictionary = d.meta.research  # Quick Study and Spark Coffers count for passive income too
	return { "xp": ((Num.N.passiveXp * mx) * Meta.research_mult(rs, "Quick Study")), "embers": ((Num.N.passiveEmbers * me) * Meta.research_mult(rs, "Spark Coffers")) }


## Note a newly cleared max wave (and a realm clear) as soon as it happens, so passive income rises at once.
static func note_cleared(d: Dictionary, wave: float, realm_boss_down: bool) -> void:
	if wave > d.bestCleared:
		d.bestCleared = wave
	if realm_boss_down:
		d.realmsCleared = maxf(d.realmsCleared, (d.realm + 1.0))


## Add passive income for the time since lastSeen (capped). Returns what was added.
static func accrue(d: Dictionary, now: float) -> Dictionary:
	if not d.lastSeen:
		d.lastSeen = now
		return { "xp": 0.0, "embers": 0.0, "mins": 0.0 }
	var cap_h: float = Meta.away_cap_h(d.meta)
	var mins: float = minf((cap_h * 60.0), maxf(0.0, ((now - d.lastSeen) / 60000.0)))
	d.lastSeen = now
	var r: Dictionary = passive_rate(d)
	var xp: float = r.xp * mins
	var embers: float = r.embers * mins
	# 5 minutes or more away: it waits on the Chronicle card for Collect; shorter gaps add at once
	if (mins >= 5.0) and ((xp >= 1.0) or (embers >= 1.0)):
		var a: Dictionary = d.away if d.away != null else { "xp": 0.0, "embers": 0.0, "mins": 0.0, "research": [] }
		a.xp += xp
		a.embers += embers
		a.mins += mins
		d.away = a
		return { "xp": xp, "embers": embers, "mins": mins }
	add_income(d, xp, embers)
	return { "xp": xp, "embers": embers, "mins": mins }


static func add_income(d: Dictionary, xp: float, embers: float) -> void:
	d.xp += xp
	d.embers += embers
	d.embTotal += embers
	d.meta.emberEarned += embers


## How long the house rested, as players read it: "45 min" or "2.5 h".
static func away_label(mins: float) -> String:
	return (J.fixed((mins / 60.0), 1.0) + " h") if (mins >= 60.0) else (J.s(J.rnd(mins)) + " min")


## Collect the Chronicle card: adds the income and writes the entry.
static func collect_away(d: Dictionary) -> String:
	var a = d.away
	if not (a != null):
		return ""
	add_income(d, a.xp, a.embers)
	d.away = null
	Ledger.note(d.led.life, "away:mins", J.rnd(a.mins))
	if a.mins >= 480.0:
		Ledger.note(d.led.life, "away8")
	Deeds.check_deeds(d)
	var text: String = "Year " + J.s(d.year) + ": while you were away " + away_label(a.mins) + ", you earned " + J.loc(floorf(a.embers)) + " Sparks and " + J.loc(floorf(a.xp)) + " XP."
	d.chronicle.push_front(text)
	J.resize(d.chronicle, minf(d.chronicle.size(), 30.0))
	return text


## The current dynasty as a Houses-page entry (also kept when it ends).
static func house_sum(d: Dictionary) -> Dictionary:
	var r: float = maxf(0.0, (d.meta.realms - 1.0))
	return { "name": d.house, "from": d.founded, "to": d.year, "line": d.foundLine, "realm": r, "best": (J.at(d.realmBest, r) if J.at(d.realmBest, r) != null else d.best), "level": (d.led.dyn.get("mx:level") if d.led.dyn.get("mx:level") != null else d.level), "heirs": (d.led.dyn.get("heirs") if d.led.dyn.get("heirs") != null else 0.0), "chron": J.slice(d.chronicle, 0.0, 30.0) }


## Saves from before the Chronicle: bosses beaten, best wave and level count at once; counts the save never kept start at 0.
static func backfill_chronicle(d: Dictionary) -> void:
	d.led = Ledger.new_led_book()
	var life: Dictionary = d.led.life
	for b in d.bosses:
		life[("b:" + b)] = 1.0
		life[("k:" + b)] = 1.0
		life["b"] = (life.get("b") if life.get("b") != null else 0.0) + 1.0
	Ledger.top(life, "mx:wave", d.best)
	Ledger.top(life, "mx:level", d.level)
	Ledger.top(d.led.dyn, "mx:level", d.level)
	d.founded = (floorf(d.year / 100.0) * 100.0) if d.meta.rebirths else 984.0
	Deeds.check_deeds(d)


