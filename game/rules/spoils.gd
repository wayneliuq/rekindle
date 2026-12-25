class_name Spoils
# Spoils (systems/02-spoils.md): bosses, Dares and Omen birds offer picks during a siege. Everything is for this siege
# only. The Choice prompt (s.sp.picks) is generic: an offer list waiting beside Call wave, taken by the player or, when
# idle, by autoplay after 30 s. Pure and seeded from the siege's generator, so bot runs stay deterministic.

static var HEIRLOOMS: Array
static var FLASKS: Array
static var HEIR: Dictionary
static var FLASK: Dictionary
## What each heirloom changes (one Effects field or two each).
static var HEIR_FX: Dictionary
static var QUEUE_MAX: float
static var AUTO_PICK_S: float
static var DARE_EVERY: float
static var BIRD_S: float
static var FLASK_SLOTS: float
# ---------------- offers ----------------
static var RAR: Array
static var TEMPER: float
# ---------------- autoplay's choices (spec §B6) ----------------
static var RSCORE: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	HEIRLOOMS = J.data("spoils.json").heirlooms
	FLASKS = J.data("spoils.json").flasks
	HEIR = J.from_entries(HEIRLOOMS.map(func(h): return [h.id, h]))
	FLASK = J.from_entries(FLASKS.map(func(f): return [f.id, f]))
	HEIR_FX = {
		"lantern": func(e): e.firstTowerDisc += 1.0,
		"coin": func(e): e.salvMana += 1.0,
		"bellrope": func(e): e.drawEvery = 3.0,
		"spyglass": func(e): e.rangeAdd += 1.0,
		"plumb": func(e): e.fortDur *= 1.3,
		"feather": func(e): e.vsSwift *= 1.3,
		"barnacle": func(e): e.towerHp *= 1.3,
		"lamp": func(e): e.heroSoak += 1.0,
		"quivers": func(e): e.volleyEvery = 4.0,
		"conch": func(e): e.echoHalf = 0.5,
		"signet": func(e): e.mergeRefund += 1.0,
		"stormglass": func(e): e.affDraw += 1.0,
		"chain": func(e): e.dragDps += 10.0,
		"drum": func(e): e.earlyMana += 1.0,
		"pin": func(e): e.padPicks += 1.0,
		"dice": func(e): e.randFree = true,
		"locket": func(e): e.burnPass += 1.0,
		"cup": func(e): e.flaskSlots += 1.0,
		"thorns": func(e):
			e.dmgAll *= 1.5
			e.fortTaken *= 1.5
	,
		"glassheart": func(e):
			e.spellDmg *= 2.0
			e.towerDmg *= 0.75
	,
		"tooth": func(e):
			e.topTowerRate *= 2.0
			e.otherTowers *= 0.8
	,
		"hungry": func(e):
			e.manaMax += 1.0
			e.drawPerWave -= 1.0
	,
		"oathstone": func(e):
			e.fortsForever = true
			e.tax.fort += 1.0
	,
		"sunken": func(e):
			e.freeEvery = 10.0
			e.noSkip = true
	,
	}
	QUEUE_MAX = 3.0
	AUTO_PICK_S = 30.0
	DARE_EVERY = 5.0
	BIRD_S = 6.0
	FLASK_SLOTS = 2.0
	RAR = ["Common", "Uncommon", "Rare"]
	TEMPER = 1.5
	RSCORE = { "Common": 1.0, "Uncommon": 2.0, "Rare": 3.0 }


# type Heirloom = { id: string; name: string; icon: string; text: string; down?: string };

# type Flask = { id: string; name: string; icon: string; text: string; realm?: number };

# export type Offer =
#   | { t: 'card'; name: string; borrowed: boolean }
#   | { t: 'temper'; name: string }
#   | { t: 'burn'; name: string }
#   | { t: 'heir'; id: string }
#   | { t: 'flask'; id: string };

# type Source = 'boss' | 'hoard' | 'dare' | 'bird' | 'wave';

# type Pick = { from: Source; label: string; offers: Offer[]; at: number };

# What the dynasty has opened (the siege gets a copy at the start).
# export type SpoilCfg = { cards: boolean; heirs: string[]; dare: boolean; flasks: boolean; birds: boolean; pool: string[]; owned: Record<string, number>; /** a player's very first siege opens without a pick (too much at once) */ noDraft?: boolean };

# export type SpoilState = {
#   cfg: SpoilCfg | null; picks: Pick[]; heirs: string[]; flasks: string[]; tempered: string[]; borrowed: string[]; burned: number; taken: number;
#   dareOn: boolean; dareWave: number; dareNext: number; bird: { at: number; y: number } | null; birdNext: number; lastInput: number;
#   spoilWave: number; /** the wave fought (counted from the siege's start) whose elite carries the next bonus */ eliteDue: number; shards: number; calls: number; towerWave: number; echoWave: number; rallyUntil: number; freeNext: boolean;
# };

static func new_sp(cfg = null) -> Dictionary:
	if cfg == null: cfg = null
	return {
		"cfg": cfg,
		"picks": [],
		"heirs": [],
		"flasks": [],
		"tempered": [],
		"borrowed": [],
		"burned": 0.0,
		"taken": 0.0,
		"dareOn": false,
		"dareWave": 0.0,
		"dareNext": 0.0,
		"bird": null,
		"birdNext": 300.0,
		"lastInput": -1000000000.0,
		"spoilWave": -1.0,
		"eliteDue": Num.N.spoilEvery,
		"shards": 0.0,
		"calls": 0.0,
		"towerWave": -1.0,
		"echoWave": -1.0,
		"rallyUntil": -1.0,
		"freeNext": false,
	}


static func flask_slots(s: Dictionary) -> float:
	return FLASK_SLOTS + s.eff.flaskSlots


# ---------------- what the dynasty has opened ----------------
## Heirlooms open: the first 8 when heirlooms unlock, then 2 more for every different boss killed past the first three.
static func heir_pool(d: Dictionary) -> Array:
	if not Unlocks.is_open(d, "heirlooms"):
		return []
	var bosses: float = J.keys(d.led.life).filter(func(k: String): return k.begins_with("b:")).size()
	return J.slice(HEIRLOOMS, 0.0, minf(HEIRLOOMS.size(), (8.0 + (2.0 * maxf(0.0, (bosses - 3.0)))))).map(func(h): return h.id)


static func spoil_cfg(d: Dictionary):
	if not Unlocks.is_open(d, "spoils"):
		return null
	return {
		"cards": true,
		"heirs": heir_pool(d),
		"dare": Unlocks.is_open(d, "dare"),
		"flasks": Unlocks.is_open(d, "dare"),
		"birds": Unlocks.is_open(d, "birds"),
		"pool": Cards.cards_in(d.meta.realms).map(func(c): return c.name),
		"owned": J.mix([d.meta.owned]),
		"noDraft": ((d.sieges == 0.0) and (d.meta.rebirths == 0.0)),
	}


static func roll_card(s: Dictionary, not_: Array):
	var cfg = s.sp.cfg
	var roll: float = s.r.next()
	var rar: String = "Common" if (roll < 0.6) else ("Uncommon" if (roll < 0.9) else "Rare")
	var pool: Array = cfg.pool.filter(func(n): return (Cards.CARD.get(n) != null) and (not not_.has(n)))
	if s.affEl and (s.r.next() < 0.5):
		var el: Array = pool.filter(func(n: String): return (Cards.element_of(n) == s.affEl))
		if el.size():
			pool = el
	var same: Array = pool.filter(func(n: String): return (Cards.CARD.get(n).rarity == rar))
	if same.size():
		pool = same
	if not pool.size():
		return null
	var name: String = pool[s.r.pick(pool.size())]
	return { "t": "card", "name": name, "borrowed": (not (cfg.owned.get(name) if cfg.owned.get(name) != null else 0.0)) }


## Every card name this siege holds (deck, discard, hand, board).
static func siege_names(s: Dictionary) -> Array:
	var all: Array = J.cat([s.deck, s.discard, s.hand])
	for t in s.slots:
		if t != null:
			all.append_array(J.cat([[t.card], t.copies, t.equips]))
	for f in s.back:
		if J.g(f, "gear") != null:
			all.append_array(f.get("gear"))
	for f in s.back:
		if f != null:
			all.append_array(J.cat([[f.card], f.copies]))
	return J.copy(J.set_of(all.map(func(c): return c.name if Siege.one_pace else J.orr(c.get("sprout"), c.name))).keys())


static func roll_temper_burn(s: Dictionary):
	# Burn: about 1 pick in 6 offers it, and it removes ANY card the player chooses (name '' = your choice)
	if s.r.next() >= Num.N.burnShare:
		var names: Array = siege_names(s).filter(func(n: String): return (not s.sp.tempered.has(n)) and (Siege.one_pace or not Words.tempers(s, n).is_empty()))
		if not names.size():
			return null
		return { "t": "temper", "name": names[s.r.pick(names.size())] }
	return { "t": "burn", "name": "" } if (J.cat([s.deck, s.discard, s.hand]).size() > 1.0) else null


static func roll_flask(s: Dictionary):
	var fl: Array = FLASKS.filter(func(f): return ((f.get("realm") if f.get("realm") != null else 0.0) <= s.realm))
	return { "t": "flask", "id": fl[s.r.pick(fl.size())].id } if fl.size() else null


## Whether a relic can do anything in this siege.
static func works(s: Dictionary, id: String) -> bool:
	var own := siege_names(s)
	match id:
		"lamp": return s.hero.on
		"cup": return J.t(s.sp.cfg.get("flasks"))
		"plumb", "oathstone": return own.any(func(n): return J.g(Siege.fx_of(s, n), "k") == "fort")
		"locket": return own.any(func(n): return Words.now_text(s, n).contains("Burn"))
		"chain": return own.any(func(n): return Words.now_text(s, n).contains("Drag"))
		"conch", "glassheart": return own.any(func(n): return J.g(Siege.fx_of(s, n), "k") == "spell")
	return true


static func roll_heirs(s: Dictionary) -> Array:
	var pool: Array = s.sp.cfg.heirs.filter(func(id: String): return (not s.sp.heirs.has(id)) and (Siege.one_pace or works(s, id)))
	var out: Array = []
	var downs: float = 0.0
	while (out.size() < 3.0) and pool.size():
		var id: String = J.splice(pool, s.r.pick(pool.size()), 1.0, [])[0.0]
		if J.g(HEIR.get(id), "down"):
			if downs:
				continue
			downs += 1.0
		out.append({ "t": "heir", "id": id })
	return out


## The opening draft (Muster): the siege's first and biggest pick.
static func opening_draft(s: Dictionary) -> void:
	if (s.sp.cfg != null) and (not s.sp.cfg.get("noDraft")):
		offer_spoils(s, "hoard")


## Card names a Burn can remove (in the deck, the discard pile or the hand).
static func burnable(s: Dictionary) -> Array:
	return J.copy(J.set_of(J.cat([s.deck, s.discard, s.hand]).map(func(c): return c.name)).keys())


## The card a bot burns: the weakest by a simple score (cheap cards that deal no damage and build nothing go first).
static func burn_choice(s: Dictionary) -> String:
	var score: Callable = func(n: String):
		var fx = Siege.fx_of(s, n)
		var c: float = J.num(J.nn(J.g(Cards.CARD.get(n), "cost"), 2.0))
		return ((3.0 if (J.g(fx, "k") == "turret") else (2.0 if (J.g(fx, "k") == "fort") else (1.5 if (J.g(fx, "k") == "equip") else 1.0))) + (c * 0.5)) + (5.0 if s.sp.tempered.has(n) else 0.0)
	
	return J.nn(J.at(J.sort(burnable(s), func(a: String, b: String): return (score.call(a) - score.call(b))), 0.0), "")


## Make an offer and queue it (up to 3 wait; past that each turns into Shards).
static func offer_spoils(s: Dictionary, from: String, wave = null, boss = null):
	if wave == null: wave = s.wave
	if boss == null: boss = ""
	var cfg = s.sp.cfg
	if not (cfg != null):
		return null
	var heir_wave: bool = ((fmod(wave, 30.0)) == 0.0) or ((fmod(wave, 100.0)) == 0.0)
	var offers: Array = []
	var label: String = ""
	if (((from == "boss") and heir_wave) or (from == "hoard")) and cfg.heirs.size():
		offers = roll_heirs(s)
		label = "Choose a spoil"
		from = "hoard"
	if (not offers.size()) and (((from == "boss") or (from == "hoard")) or (from == "wave")):
		var a = roll_card(s, [])
		var b = roll_card(s, ([a.name] if (a != null) and (a.t == "card") else []))
		var c = roll_temper_burn(s)
		offers = [a, b, c].filter(func(x): return (x != null))
		label = "Choose a spoil"
		from = "boss"
	if from == "dare":
		offers = [roll_card(s, []), roll_temper_burn(s), (roll_flask(s) if cfg.flasks else null)].filter(func(x): return (x != null))
		label = "Dare won: choose a spoil"
	if from == "bird":
		offers = [(roll_flask(s) if cfg.flasks else null), roll_card(s, [])].filter(func(x): return (x != null))
		label = "Omen bird: choose a spoil"
	if not offers.size():
		return null
	if s.sp.picks.size() >= QUEUE_MAX:
		s.sp.shards += 10.0 if (from == "hoard") else 3.0
		Ledger.note(s.led, "sp:skip")
		return null
	var p: Dictionary = { "from": from, "label": label, "offers": offers, "at": s.t }
	s.sp.picks.append(p)
	return p


## The Shards a spoil pays when it is left. Those of a head start pay none.
static func worth(p: Dictionary) -> float:
	return 0.0 if p.get("early") else 10.0 if p.from == "hoard" else 3.0


# ---------------- taking a pick ----------------
## Take offer `oi` of pick `pi` (oi = -1 skips it for Shards). A Burn needs `burn`, the card the player chose.
static func take_pick(s: Dictionary, pi: float, oi: float, burn = null) -> bool:
	if burn == null: burn = ""
	var p = J.at(s.sp.picks, pi)
	if (not (p != null)) or s.over:
		return false
	var o = J.at(p.offers, oi)
	if ((J.g(o, "t") == "burn") and (not o.name)) and (not (find_card(s, burn.uid) if burn is Dictionary else burnable(s).has(burn))):
		return false
	J.splice(s.sp.picks, pi, 1.0, [])
	if oi < 0.0:
		s.sp.shards += worth(p)
		Ledger.note(s.led, "sp:skip")
		return true
	var o_2 = J.at(p.offers, oi)
	if not (o_2 != null):
		return false
	s.sp.taken += 1.0
	Ledger.note(s.led, "sp")
	if o_2.t == "card":
		var c: Dictionary = Siege.new_card(s, o_2.name)
		J.splice(s.deck, s.r.pick((s.deck.size() + 1.0)), 0.0, [c])
		s.fx.append({ "e": "todeck", "name": o_2.name })  # into the draw deck
		if o_2.borrowed:
			s.sp.borrowed.append(o_2.name)
		Ledger.note(s.led, "sp:card")
	elif o_2.t == "temper":
		temper(s, o_2.name)
	elif o_2.t == "burn":
		if burn is Dictionary:
			remove_card(s, burn.uid)
		else:
			burn_card(s, (o_2.name if o_2.name else burn))
	elif o_2.t == "heir":
		add_heir(s, o_2.id)
	elif o_2.t == "flask":
		if s.sp.flasks.size() >= flask_slots(s):
			s.sp.flasks.pop_front()
		s.sp.flasks.append(o_2.id)
		Ledger.note(s.led, "sp:flask")
	return true


static func temper(s: Dictionary, name: String) -> void:
	if s.sp.tempered.has(name):
		return
	s.sp.tempered.append(name)
	Ledger.note(s.led, "sp:temper")
	# cards already on the board get stronger now; the rest when they are played
	for t in s.slots:
		if t != null:
			if Evo.same(t, name):
				t.card["pow"] = (t.card.get("pow") if t.card.get("pow") != null else 1.0) * TEMPER
			for q in t.equips:
				if q.name == name:
					q["pow"] = (q.get("pow") if q.get("pow") != null else 1.0) * TEMPER
	for f in s.back:
		for q in J.nn(J.g(f, "gear"), []):
			if q.name == name:
				q["pow"] = (q.get("pow") if q.get("pow") != null else 1.0) * TEMPER
	for f in s.back:
		if Evo.same(f, name):
			f.card["pow"] = (f.card.get("pow") if f.card.get("pow") != null else 1.0) * TEMPER


static func burn_card(s: Dictionary, name: String) -> void:
	for pile in [s.deck, s.discard, s.hand]:
		var i: float = J.find_ix(pile, func(c): return (c.name == name))
		if i >= 0.0:
			J.splice(pile, i, 1.0, [])
			s.sp.burned += 1.0
			Ledger.note(s.led, "sp:burn")
			top(s)
			return


## Every card of this siege by where it is, for the player to choose one to remove: [place, cards].
static func places(s: Dictionary) -> Array:
	var on_map: Array = []
	for t in s.slots:
		if t != null: on_map.append_array(J.cat([[t.card], t.copies, t.equips]))
	for f in s.back:
		if f != null: on_map.append_array(J.cat([[f.card], f.copies, J.nn(f.get("gear"), [])]))
	return [["In your hand", s.hand], ["On the map", on_map.filter(func(c): return c.get("built") != false)], ["Draw deck", s.deck], ["Discard pile", s.discard]]


static func find_card(s: Dictionary, uid: float) -> bool:
	return places(s).any(func(p): return p[1].any(func(c): return c.uid == uid))


## Takes one card out of this siege at once, wherever it is. What was built with it goes: the rest of that pad's cards, its copies
## and equips, are discarded.
static func remove_card(s: Dictionary, uid: float) -> void:
	var is_it := func(c): return c.uid == uid
	for i in s.slots.size():
		var t = s.slots[i]
		var f = s.back[i]
		if t != null and t.equips.any(is_it):
			t.equips = t.equips.filter(func(c): return c.uid != uid)
			Siege.rehp(s, t)
		elif t != null and (is_it.call(t.card) or t.copies.any(is_it)):
			Siege.clear_tower(s, i)
			for e in s.enemies:
				if e.get("tgt") == i: e.tgt = null
		elif f != null and J.nn(f.get("gear"), []).any(is_it): f.gear = f.gear.filter(func(c): return c.uid != uid)
		elif f != null and (is_it.call(f.card) or f.copies.any(is_it)): Siege.clear_fort(s, i)
	for pile in ["deck", "discard", "hand"]: s[pile] = s[pile].filter(func(c): return c.uid != uid)
	s.sp.burned += 1.0
	Ledger.note(s.led, "sp:burn")
	top(s)


static func top(s: Dictionary) -> void:
	if (s.led.get("mx:burned") if s.led.get("mx:burned") != null else 0.0) < s.sp.burned:
		s.led["mx:burned"] = s.sp.burned


static func add_heir(s: Dictionary, id: String) -> void:
	var fx = HEIR_FX.get(id)
	if (not (fx != null)) or s.sp.heirs.has(id):
		return
	s.sp.heirs.append(id)
	fx.call(s.eff)
	Ledger.note(s.led, "sp:heir")
	Ledger.note(s.led, ("hl:" + id))
	if (s.led.get("mx:curse") if s.led.get("mx:curse") != null else 0.0) < s.sp.heirs.filter(func(h): return J.t(J.g(HEIR.get(h), "down"))).size():
		s.led["mx:curse"] = s.sp.heirs.filter(func(h): return J.t(J.g(HEIR.get(h), "down"))).size()
	# the ones that change the board right away
	if id == "hungry":
		s.manaBase += 1.0
		Siege.forts_changed(s)
	if id == "barnacle":
		Siege.retower(s, 1.3)
	if id == "pin":
		s.padPicks += 1.0
	if id == "plumb":
		for f in s.back:
			if f != null:
				f.left = J.rnd(f.left * 1.3)
	if id == "sunken":
		s.skip = 1.0


# ---------------- flasks ----------------
static func use_flask(s: Dictionary, i: float) -> bool:
	var id = J.at(s.sp.flasks, i)
	if (not id) or s.over:
		return false
	J.splice(s.sp.flasks, i, 1.0, [])
	Ledger.note(s.led, "flaskUsed")
	var sw1_ = id
	if sw1_ == "tide":
		s.mana = maxf(s.mana, s.manaMax)
	elif sw1_ == "ink":
		for k in int(ceilf(3.0)):
			Siege.draw_card(s)
	elif sw1_ == "mortar":
		Siege.repair_fort(s, 0.3)
	elif sw1_ == "storm":
		Siege.freeze_all(s, 2.0)
	elif sw1_ == "lime":
		s.sp.freeNext = true
	elif sw1_ == "wine":
		s.sp.rallyUntil = s.t + 15.0
	elif sw1_ == "oil":
		if s.hero.on:
			s.hero.hp = s.hero["max"]
			if s.hero.out > 0.0:
				s.hero.out = 0.0
				s.hero.homeUntil = -1.0
				s.fx.append({ "e": "hero", "what": "back" })
	elif sw1_ == "spirit":
		s.stoke = maxf(s.stoke, 1.0)
		s.sp.freeNext = true
	return true


# ---------------- the Dare and the birds ----------------
## Can the next call be Dared? Once every 5 waves, never onto a boss wave.
static func can_dare(s: Dictionary) -> bool:
	return (((not (not J.g(s.sp.cfg, "dare"))) and (s.wave >= s.sp.dareNext)) and ((fmod((s.wave + 1.0), 10.0)) != 0.0)) and (not s.sp.dareWave)


static func toggle_dare(s: Dictionary) -> bool:
	if (not can_dare(s)) and (not s.sp.dareOn):
		return false
	s.sp.dareOn = not s.sp.dareOn
	return true


static func catch_bird(s: Dictionary) -> bool:
	if (not (s.sp.bird != null)) or s.over:
		return false
	s.sp.bird = null
	Ledger.note(s.led, "bird")
	offer_spoils(s, "bird")
	return true


## Where the raven is (0..1 across the field), or null.
static func bird_x(s: Dictionary):
	return ((s.t - s.sp.bird.at) / float(BIRD_S)) if s.sp.bird != null else null


## Every tick: Dare cleared, birds, autoplay picks and flasks.
static func spoils_tick(s: Dictionary) -> void:
	var sp: Dictionary = s.sp
	if not (sp.cfg != null):
		return
	if (sp.dareWave and (not s.enemies.any(func(e): return ((not e.dead) and (e.wave <= sp.dareWave))))) and (not s.queue.any(func(e): return (e.wave <= sp.dareWave))):
		sp.dareWave = 0.0
		Ledger.note(s.led, "dare")
		offer_spoils(s, "dare")
	if (sp.bird != null) and ((s.t - sp.bird.at) > BIRD_S):
		sp.bird = null
	# birds come only while someone is playing (a tap in the last 60 s), every 6 to 10 minutes of that
	if ((sp.cfg.birds and (not (sp.bird != null))) and ((s.t - sp.lastInput) <= 60.0)) and (s.t >= sp.birdNext):
		sp.bird = { "at": s.t, "y": (30.0 + (s.r.next() * 50.0)) }
		sp.birdNext = (s.t + 360.0) + (s.r.next() * 240.0)
	if s.autoplay:
		if Imbue.waiting(s) and s.t >= AUTO_PICK_S: Imbue.auto(s)
		if (J.at(sp.picks, 0.0) != null) and ((s.t - J.at(sp.picks, 0.0).at) >= AUTO_PICK_S):
			auto_pick(s)
		auto_flask(s)


static func offer_score(s: Dictionary, o: Dictionary) -> float:
	if o.t == "heir":
		return 1.0 if J.g(HEIR.get(o.id), "down") else 10.0
	if o.t == "card":
		var fx = Siege.fx_of(s, o.name)
		var towers: float = J.truthy(s.slots).size()
		return ((3.0 + (J.nn(RSCORE.get(J.nn(J.g(Cards.CARD.get(o.name), "rarity"), "Common")), 1.0))) + (0.5 if s.affEl and (Cards.element_of(o.name) == s.affEl) else 0.0)) + ((0.3 if (towers < 4.0) else 0.0) if (J.g(fx, "k") == "turret") else (0.3 if (J.g(fx, "k") == "spell") and (towers >= 4.0) else 0.0))
	if o.t == "temper":
		return 5.5 + (1.0 if (o.name == most_played(s)) else 0.0)
	if o.t == "flask":
		return 4.0
	return 4.5  # burn (the bot removes its weakest card)


static func most_played(s: Dictionary) -> String:
	var best: String = ""
	var n: float = 0.0
	for k in J.keys(s.led):
		if k.begins_with("pc:") and (s.led.get(k) > n):
			n = s.led.get(k)
			best = J.sslice(k, 3.0)
	return best


static func auto_pick(s: Dictionary) -> bool:
	var p = J.at(s.sp.picks, 0.0)
	if not (p != null):
		return false
	var bi: float = 0.0
	var bv: float = -1.0
	var arr2_ = p.offers
	for i in arr2_.size():
		var o = arr2_[i]
		var v: float = offer_score(s, o)
		if v > bv:
			bv = v
			bi = i
	return take_pick(s, 0.0, bi, burn_choice(s))


static func auto_flask(s: Dictionary) -> bool:
	var l_: Array = Siege.live(s)
	for i in s.sp.flasks.size():
		var id: String = s.sp.flasks[i]
		var want: bool = (s.fort.hp < (s.fort["max"] * 0.4)) if (id == "mortar") else (((s.mana == 0.0) and s.hand.any(func(c): return (Siege.cost_of(s, c) >= 3.0))) if (id == "tide") else ((l_.filter(func(e): return (e.y < 30.0)).size() >= 5.0) if (id == "storm") else ((s.hero.on and (s.hero.out > 0.0)) if (id == "oil") else ((s.hand.size() <= 1.0) if (id == "ink") else (l_.any(func(e): return J.t(e.get("boss"))) if ((id == "wine") or (id == "lime")) or (id == "spirit") else false)))))
		if want:
			return use_flask(s, i)
	return false


