class_name Spoils
## Bosses, waves and Dares offer picks during a siege, for this siege only. They wait in s.sp.picks for the player, or for autoplay. The
## siege's own generator rolls them, so a replay finds the same.

const QUEUE_MAX := 3.0  ## picks that wait at most
const AUTO_PICK_S := 30.0  ## autoplay takes a pick after this long
const FLASK_SLOTS := 2.0
const TEMPER := 1.5  ## a Tempered card's power
const RSCORE := { "Common": 1.0, "Uncommon": 2.0, "Rare": 3.0 }  ## what autoplay thinks of a card's rarity
## Words of card effects (Cards.WORDS) that give a status without naming it.
const GIVES_AS := { "burn": ["vent", "elOn"], "drag": ["bell"] }
## Words of spells that a Temper makes stronger.
const SPELL_GAINS := ["dmg", "on", "rain", "muster", "match", "allIn", "perAff", "perRip", "perGrow"]

static var HEIRLOOMS: Array
static var FLASKS: Array
static var HEIR := {}  ## heirlooms by id
static var FLASK := {}  ## flasks by id

static var _ready := false


static func boot() -> void:
	if _ready: return
	_ready = true
	HEIRLOOMS = J.data("spoils.json").heirlooms
	FLASKS = J.data("spoils.json").flasks
	for h in HEIRLOOMS: HEIR[h.id] = h
	for f in FLASKS: FLASK[f.id] = f


static func new_sp(cfg: Variant = null) -> Dictionary:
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
		"spoilWave": -1.0,
		"shards": 0.0,
		"calls": 0.0,
		"towerWave": -1.0,
		"echoWave": -1.0,
		"rallyUntil": -1.0,
		"freeNext": false,
		"cardWave": -1.0,  # the wave of the last card played
		"won": [],  # what the fight has won and the next cleared wave offers: [what gave it, wave, boss]
		"skip": {},  # what a head start still asks for (Imbue)
		"fused": [],  # the relics that a head start fused into one
		"imbued": false,  # there is an imbued card
		"owed": [],  # spoils that older saves still wait for
	}


static func flask_slots(s: Dictionary) -> float:
	return FLASK_SLOTS + s.eff.flaskSlots


# ---------------- what the dynasty has opened ----------------
## Heirlooms open: the first 8 when heirlooms unlock, then 2 more for every different boss killed past the first three.
static func heir_pool(d: Dictionary) -> Array:
	if not Unlocks.is_open(d, "heirlooms"):
		return []
	var bosses: int = d.led.life.keys().filter(func(k: String): return k.begins_with("b:")).size()
	return HEIRLOOMS.filter(func(h): return not h.has("boss")).slice(0, 8 + 2 * maxi(0, bosses - 3)).map(func(h): return h.id)


## What a siege of this dynasty can win, or null before Spoils open.
static func spoil_cfg(d: Dictionary) -> Variant:
	if not Unlocks.is_open(d, "spoils"):
		return null
	return {
		"cards": true,
		"birds": false,  # TestFlight build 40 asks for it, and may get this siege through iCloud
		"heirs": heir_pool(d),
		"dare": Unlocks.is_open(d, "dare"),
		"flasks": Unlocks.is_open(d, "dare"),
		"pool": Cards.cards_in(d.meta.realms).map(func(c): return c.name),
		"owned": d.meta.owned.duplicate(),
		"noDraft": d.sieges == 0.0 and d.meta.rebirths == 0.0,
	}


static func roll_card(s: Dictionary, not_: Array) -> Variant:
	var cfg = s.sp.cfg
	var roll: float = s.r.next()
	var rar: String = "Common" if roll < 0.6 else ("Uncommon" if roll < 0.9 else "Rare")
	var pool: Array = cfg.pool.filter(func(n): return Cards.CARD.get(n) != null and not not_.has(n))
	if s.affEl and s.r.next() < 0.5:
		var el: Array = pool.filter(func(n: String): return Cards.element_of(n) == s.affEl)
		if el:
			pool = el
	var same: Array = pool.filter(func(n: String): return Cards.CARD[n].rarity == rar)
	if same:
		pool = same
	if not pool:
		return null
	var name: String = pool[s.r.pick(pool.size())]
	return { "t": "card", "name": name, "borrowed": not cfg.owned.get(name, 0.0) }


## Every card name this siege holds (deck, discard, hand, board).
static func siege_names(s: Dictionary) -> Array:
	var all: Array = s.deck + s.discard + s.hand
	for t in s.slots:
		if t != null: all += [t.card] + t.copies + t.equips
	for f in s.back:
		if f != null: all += f.get("gear", [])
	for f in s.back:
		if f != null: all += [f.card] + f.copies
	return J.once(all.map(func(c): return c.sprout if c.get("sprout") else c.name))


## What the picks that wait already offer of this kind ("heir", "temper"): taken twice, the second would do nothing.
static func _offered(s: Dictionary, kind: String, key: String) -> Array:
	var out := []
	for p in s.sp.picks: for o in p.offers: if o.t == kind: out.append(o[key])
	return out


## A Temper for a card that gains from one, or a Burn: that removes any card the player chooses (name "" = the player's choice).
static func roll_temper_burn(s: Dictionary) -> Variant:
	if s.r.next() < Num.N.burnShare:
		if s.deck.size() + s.discard.size() + s.hand.size() <= 1: return null
		return { "t": "burn", "name": "" }
	var had: Array = s.sp.tempered + _offered(s, "temper", "name")
	var names: Array = siege_names(s).filter(func(n: String): return not had.has(n) and gains(s, n))
	if not names: return null
	return { "t": "temper", "name": names[s.r.pick(names.size())] }


static func roll_flask(s: Dictionary) -> Variant:
	var fl: Array = FLASKS.filter(func(f): return f.get("realm", 0.0) <= s.realm)
	if not fl: return null
	return { "t": "flask", "id": fl[s.r.pick(fl.size())].id }


static func _has_word(fx: Variant, word: String) -> bool:
	if fx is Dictionary: return fx.has(word) or fx.values().any(_has_word.bind(word))
	return fx is Array and fx.any(_has_word.bind(word))


## Does this card give enemies the status? One that only gains from enemies who have the status doesn't.
static func gives(s: Dictionary, name: String, status: String) -> bool:
	var fx := Fx.of(s, name)
	if fx.get("k") == "fort" and Reach.fort_hits(s, Board.new_fort(Show.probe(s, name))).on.has(status): return true
	return ([status] + GIVES_AS.get(status, [])).any(func(word: String): return _has_word(fx, word))


## Does 1.5x power change what this card does to enemies, turrets or the fortress? Seeds, draws and the like stay as they are.
static func gains(s: Dictionary, name: String) -> bool:
	var fx := Fx.of(s, name)
	match fx.get("k"):
		"turret": return not fx.has("sow") or fx.sow.n == 0.0
		"fort":
			var hits := Reach.fort_hits(s, Board.new_fort(Show.probe(s, name)))
			return not hits.on.is_empty() or hits.dmg > 0.0 or hits.dps > 0.0 or hits.banner > 0.0
		"equip":
			var adds := Reach.equip_adds(fx, 1.0)
			return adds.dmg != 0.0 or adds.rate != 0.0 or not adds.on.is_empty()
		"spell": return SPELL_GAINS.any(func(word: String): return J.t(fx.get(word))) or J.t(fx.get("repair")) and not fx.get("draw")
	return false


## Whether a relic can do anything in this siege.
static func works(s: Dictionary, id: String) -> bool:
	var own := siege_names(s)
	match id:
		"lamp": return s.hero.on
		"cup": return s.sp.cfg.get("flasks", false)
		"plumb", "oathstone": return own.any(func(n): return Fx.of(s, n).get("k") == "fort")
		"locket": return own.any(func(n): return gives(s, n, "burn"))
		"chain": return own.any(func(n): return gives(s, n, "drag"))
		"conch", "glassheart": return own.any(func(n): return Fx.of(s, n).get("k") == "spell")
	return true


static func roll_heirs(s: Dictionary) -> Array:
	var had: Array = s.sp.heirs + _offered(s, "heir", "id")
	var pool: Array = s.sp.cfg.heirs.filter(func(id: String): return not had.has(id) and works(s, id))
	var out := []
	var cursed := false  # one with a downside at most
	while out.size() < 3 and pool:
		var id: String = pool.pop_at(int(s.r.pick(pool.size())))
		if HEIR.get(id, {}).get("down"):
			if cursed: continue
			cursed = true
		out.append({ "t": "heir", "id": id })
	return out


## The opening draft (Muster): the siege's first and biggest pick.
static func opening_draft(s: Dictionary) -> void:
	if s.sp.cfg != null and not s.sp.cfg.get("noDraft"):
		offer_spoils(s, "hoard")


## Card names a Burn can remove (in the deck, the discard pile or the hand).
static func burnable(s: Dictionary) -> Array:
	return J.once((s.deck + s.discard + s.hand).map(func(c): return c.name))


## The card a bot burns: the weakest by a simple score (cheap cards that deal no damage and build nothing go first).
static func burn_choice(s: Dictionary) -> String:
	var names := burnable(s)
	var score := func(n: String) -> float:
		var kind: float = { "turret": 3.0, "fort": 2.0, "equip": 1.5 }.get(Fx.of(s, n).get("k"), 1.0)
		return kind + Fx.cost_n(s, n) * 0.5 + (5.0 if s.sp.tempered.has(n) else 0.0)
	J.sort(names, func(a: String, b: String): return score.call(a) - score.call(b))
	return names[0] if names else ""


## Make an offer and queue it (up to 3 wait; past that each turns into Shards). The trophy of a beaten boss is among it (Trophies).
static func offer_spoils(s: Dictionary, from: String, wave: float = s.danger, boss := "") -> Variant:
	var cfg = s.sp.cfg
	if cfg == null:
		return null
	var offers := []
	var label := "Choose a spoil"
	var trophy := Trophies.of(s, boss) if boss else ""
	if trophy and Lane.REALM_BOSS.has(boss):
		add_heir(s, trophy)
		s.fx.append({ "e": "trophy", "id": trophy })
		trophy = ""
	if cfg.heirs and (from == "hoard" or from == "boss" and fmod(wave, Fx.REALM_LEN) in [0.0, 30.0]):
		offers = roll_heirs(s)
		from = "hoard"
	if from == "dare":
		offers = [roll_card(s, []), roll_temper_burn(s)]
		if cfg.flasks: offers.append(roll_flask(s))
		label = "Dare won: choose a spoil"
	elif not offers:
		var first = roll_card(s, [])
		var second = roll_card(s, [first.name] if first != null else [])
		offers = [first, second, roll_temper_burn(s)]
		from = "boss"
	offers = offers.filter(func(x): return x != null)
	if trophy: offers = [{ "t": "heir", "id": trophy }] + offers.slice(0, 2)
	if not offers:
		return null
	if s.sp.picks.size() >= QUEUE_MAX:
		s.sp.shards += 10.0 if from == "hoard" else 3.0
		Ledger.note(s.led, "sp:skip")
		return null
	var p := { "from": from, "label": label, "offers": offers, "at": s.t }
	s.sp.picks.append(p)
	return p


## The Shards a spoil pays when it is left. Those of a head start pay none.
static func worth(p: Dictionary) -> float:
	return 0.0 if p.get("early") else 10.0 if p.from == "hoard" else 3.0


# ---------------- taking a pick ----------------
## Take offer `oi` of pick `pi` (oi = -1 skips it for Shards). A Burn needs `burn`: the card the player chose, or a name.
static func take_pick(s: Dictionary, pi: float, oi: float, burn: Variant = "") -> bool:
	var p = J.at(s.sp.picks, pi)
	if p == null or s.over:
		return false
	var o = J.at(p.offers, oi)
	if o != null and o.t == "burn" and not o.name and not (find_card(s, burn.uid) if burn is Dictionary else burnable(s).has(burn)):
		return false
	s.sp.picks.remove_at(int(pi))
	if oi < 0.0:
		s.sp.shards += worth(p)
		Ledger.note(s.led, "sp:skip")
		return true
	if o == null:
		return false
	s.sp.taken += 1.0
	Ledger.note(s.led, "sp")
	match o.t:
		"card":
			var c := Fx.inst(s, o.name)
			s.deck.insert(int(s.r.pick(s.deck.size() + 1.0)), c)
			s.fx.append({ "e": "todeck", "name": o.name })
			if o.borrowed: s.sp.borrowed.append(o.name)
			Ledger.note(s.led, "sp:card")
		"temper":
			temper(s, o.name)
		"burn":
			if burn is Dictionary: remove_card(s, burn.uid)
			else: burn_card(s, o.name if o.name else burn)
		"heir":
			add_heir(s, o.id)
		"flask":
			if s.sp.flasks.size() >= flask_slots(s): s.sp.flasks.pop_front()
			s.sp.flasks.append(o.id)
			Ledger.note(s.led, "sp:flask")
	return true


## Tempers every card of this name: those on the board now, the rest when they are played.
static func temper(s: Dictionary, name: String) -> void:
	if s.sp.tempered.has(name):
		return
	s.sp.tempered.append(name)
	Ledger.note(s.led, "sp:temper")
	for x in s.slots + s.back:
		if x == null: continue
		if Evo.same(x, name): x.card.pow = x.card.get("pow", 1.0) * TEMPER
		for q in x.get("equips", x.get("gear", [])):
			if q.name == name: q.pow = q.get("pow", 1.0) * TEMPER


static func _burned(s: Dictionary) -> void:
	s.sp.burned += 1.0
	Ledger.note(s.led, "sp:burn")
	Ledger.top(s.led, "mx:burned", s.sp.burned)


static func burn_card(s: Dictionary, name: String) -> void:
	for pile in [s.deck, s.discard, s.hand]:
		var i: float = J.find_ix(pile, func(c): return c.name == name)
		if i >= 0.0:
			pile.remove_at(int(i))
			_burned(s)
			return


## Every card of this siege by where it is, for the player to choose one to remove: [place, cards].
static func places(s: Dictionary) -> Array:
	var on_map: Array = []
	for t in s.slots:
		if t != null: on_map.append_array(J.cat([[t.card], t.copies, t.equips]))
	for f in s.back:
		if f != null: on_map.append_array(J.cat([[f.card], f.copies, f.get("gear", [])]))
	on_map = on_map.filter(func(c): return c.get("of") == null and not c.get("twin"))  # the card of a stand-in is in a pile
	return [["In your hand", s.hand], ["On the map", on_map], ["Draw deck", s.deck], ["Discard pile", s.discard]]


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
			Board.rehp(s, t)
		elif t != null and (is_it.call(t.card) or t.copies.any(is_it)):
			Board.clear_tower(s, i)
			for e in s.enemies:
				if e.get("tgt") == i: e.tgt = null
		elif f != null and f.get("gear", []).any(is_it): f.gear = f.gear.filter(func(c): return c.uid != uid)
		elif f != null and (is_it.call(f.card) or f.copies.any(is_it)): Board.clear_fort(s, i)
	for pile in ["deck", "discard", "hand"]: s[pile] = s[pile].filter(func(c): return c.uid != uid)
	_burned(s)


static func add_heir(s: Dictionary, id: String) -> void:
	if not HEIR.has(id) or s.sp.heirs.has(id):
		return
	s.sp.heirs.append(id)
	put_on(s.eff, id)
	Ledger.note(s.led, "sp:heir")
	Ledger.note(s.led, "hl:" + id)
	var cursed: int = s.sp.heirs.filter(func(h): return HEIR.get(h, {}).get("down")).size()
	Ledger.top(s.led, "mx:curse", cursed)
	match id:  # the ones that change the board right away
		"hungry":
			s.manaBase += 1.0
			Mana.forts_changed(s)
		"gleansack":
			s.manaBase += 2.0
			Mana.forts_changed(s)
		"barnacle":
			Board.retower(s, 1.3)
		"pin":
			s.pads.free += 1.0
		"plumb":
			pass


## What an heirloom changes in a siege's effects (or a relic, which is an heirloom brought along).
static func put_on(e: Dictionary, id: String) -> void:
	match id:
		"lantern": e.firstTowerDisc += 1.0
		"coin": e.salvMana += 1.0
		"bellrope": e.drawEvery = 3.0
		"spyglass": e.rangeAdd += 1.0
		"plumb": e.fortDmg *= 1.15
		"feather": e.vsSwift *= 1.3
		"barnacle": e.towerHp *= 1.3
		"lamp": e.heroSoak += 1.0
		"quivers": e.volleyEvery = 4.0
		"conch": e.echoHalf = 0.5
		"signet": e.mergeRefund += 1.0
		"stormglass": e.affDraw += 1.0
		"chain": e.dragDps += 10.0
		"drum": e.earlyMana += 1.0
		"pin": e.padPicks += 1.0
		"dice": e.randFree = true
		"locket": e.burnPass += 1.0
		"cup": e.flaskSlots += 1.0
		"thorns":
			e.dmgAll *= 1.5
			e.fortTaken *= 1.5
		"glassheart":
			e.spellDmg *= 2.0
			e.towerDmg *= 0.75
		"tooth":
			e.topTowerRate *= 2.0
			e.otherTowers *= 0.8
		"hungry":
			e.manaMax += 1.0
			e.drawPerWave -= 1.0
		"oathstone":
			e.fortDmg *= 1.4
			e.tax.fort += 1.0
		"fogfin": e.astrayEvery = 20.0
		"maw": e.gulpEvery = 30.0
		"fluke": e.chainEvery = 20.0
		"jaws": e.killDraw = 20.0
		"wreckcrown": e.surgePull = 0.4
		"sandpaws": e.freshRate = 8.0
		"shardtooth": e.burstGlass = 0.1
		"mirrorplate": e.spellTwice = 4.0
		"packfang": e.heroPack = 1.4
		"sunmask": e.bestDmg = 1.5
		"oxyoke": e.besideDmg = 1.15
		"crowcoat": e.crowBack = 4.0
		"ploughblade": e.trapFast = 2.0
		"gleansack": e.manaMax += 2.0
		"billhook": e.hedgeEvery = 40.0
		"cagekey": e.heroBack = 60.0
		"driftheart": e.snowEvery = 30.0
		"augerbit": e.noArmour = true
		"shiftrope": e.pulledUp = 60.0
		"reevebell": e.drawSecs = 30.0
		"sunken":
			e.freeEvery = 9.0
			e.firstCardTax += 1.0


# ---------------- flasks ----------------
static func use_flask(s: Dictionary, i: float) -> bool:
	var id = J.at(s.sp.flasks, i)
	if not id or s.over:
		return false
	s.sp.flasks.remove_at(int(i))
	Ledger.note(s.led, "flaskUsed")
	match id:
		"tide": s.mana = maxf(s.mana, s.manaMax)
		"ink": for k in 3: Piles.draw_one(s)
		"mortar": Hurt.repair(s, 0.3, Hurt.lives(0.3))
		"storm": Hurt.freeze_all(s, 2.0)
		"lime": s.sp.freeNext = true
		"wine": s.sp.rallyUntil = s.t + 15.0
		"oil":
			if s.hero.on:
				s.hero.hp = s.hero.max
				if s.hero.out > 0.0:
					s.hero.out = 0.0
					s.hero.homeUntil = -1.0
					s.fx.append({ "e": "hero", "what": "back" })
		"spirit":
			s.stoke = maxf(s.stoke, 1.0)
			s.sp.freeNext = true
	return true


# ---------------- the Dare ----------------
## Can the next enemies be Dared? Once every 5 bands.
static func can_dare(s: Dictionary) -> bool:
	return s.sp.cfg != null and s.sp.cfg.get("dare", false) and s.band >= s.sp.dareNext and not s.sp.dareWave


static func toggle_dare(s: Dictionary) -> bool:
	if not can_dare(s) and not s.sp.dareOn:
		return false
	s.sp.dareOn = not s.sp.dareOn
	return true


## Every tick: Dare cleared, autoplay picks and flasks.
static func spoils_tick(s: Dictionary) -> void:
	var sp: Dictionary = s.sp
	if sp.cfg == null:
		return
	if sp.dareWave and not s.enemies.any(func(e): return not e.dead and e.band <= sp.dareWave) and not s.queue.any(func(e): return e.band <= sp.dareWave):
		sp.dareWave = 0.0
		Ledger.note(s.led, "dare")
		offer_spoils(s, "dare")
	if s.autoplay:
		if Imbue.waiting(s) and s.t >= AUTO_PICK_S: Imbue.auto(s)
		if sp.picks and s.t - sp.picks[0].at >= AUTO_PICK_S:
			auto_pick(s)
		auto_flask(s)


## How much autoplay wants an offer.
static func offer_score(s: Dictionary, o: Dictionary) -> float:
	match o.t:
		"heir": return 1.0 if HEIR.get(o.id, {}).get("down") else 10.0
		"temper": return 5.5 + (1.0 if o.name == most_played(s) else 0.0)
		"burn": return 4.5
		"flask": return 4.0
	var kind = Fx.of(s, o.name).get("k")
	var few: bool = s.slots.filter(func(t): return t != null).size() < 4
	var fits := 0.3 if kind == "turret" and few or kind == "spell" and not few else 0.0
	return 3.0 + RSCORE.get(Cards.CARD.get(o.name, {}).get("rarity", "Common"), 1.0) + (0.5 if s.affEl and Cards.element_of(o.name) == s.affEl else 0.0) + fits


static func most_played(s: Dictionary) -> String:
	var best := ""
	var most := 0.0
	for k in s.led:
		if k.begins_with("pc:") and s.led[k] > most:
			most = s.led[k]
			best = k.substr(3)
	return best


static func auto_pick(s: Dictionary) -> bool:
	if not s.sp.picks:
		return false
	var offers: Array = s.sp.picks[0].offers
	var best := 0.0
	var most := -1.0
	for i in offers.size():
		var v := offer_score(s, offers[i])
		if v > most:
			most = v
			best = i
	return take_pick(s, 0.0, best, burn_choice(s))


## Uses the first flask that helps now.
static func auto_flask(s: Dictionary) -> bool:
	var foes := Lane.live(s)
	for i in s.sp.flasks.size():
		var want := false
		match s.sp.flasks[i]:
			"mortar": want = s.fort.hp < s.fort.max * 0.4
			"tide": want = s.mana == 0.0 and s.hand.any(func(c): return Piles.cost_of(s, c) >= 3.0)
			"storm": want = foes.filter(func(e): return e.y < 30.0).size() >= 5
			"oil": want = s.hero.on and s.hero.out > 0.0
			"ink": want = s.hand.size() <= 1
			"wine", "lime", "spirit": want = foes.any(func(e): return e.get("boss"))
		if want:
			return use_flask(s, i)
	return false


