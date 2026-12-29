extends Control
## The game: one siege after another. This file owns the dynasty and the running siege, passes time, answers taps
## and decides what may open. The pages themselves are in the *_page.gd files, a card under the finger is card_drag.gd.

const TUNE := ["coast", "glass", "hedge", "fells"]  ## each realm's music

var d: Dictionary
var s: Dictionary
var ended := {}
var speed := 1
var paused := false
var discarding := false
var _rate := 1.0
var _acc := 0.0
var _hud_t := 0.0
var _looks := 0
var _save_t := 0.0
var _pass_t := 0.0
var _store_t := 0.0
var _ask := {}  ## a card that asks: uid, at (on the map), px (on the screen), parts
var place := []  ## the name and year of the castle that just fell
var _after: Array = []  ## what the player hears of once the last enemy has fallen on the map too
var _bonus_seen := 0  ## bonus picks that have already opened by themselves
var _evolving := -1  ## the pad whose building just became ready to evolve
var _fort := 0.0  ## the fortress's health a moment ago

var field := Field.new()
var hud := Hud.new()
var hand := Hand.new()
var moves := CardMoves.new()  ## cards flying to the deck and the discard pile
var sheet := Sheet.new()
var castle := Castle.new()
var tip := Sheet.new()
var hero := HeroPanel.new()  ## the hero who is selected
var drag := CardDrag.new()
var _soon := 0.0  ## seconds for which a tap on the wave button still waits for the boss to fall
var crier := Crier.new()  ## banners, news and what heroes say
var guide := Guide.new()
var summon := Summon.new()  ## the band in which an epic card is summoned
var warning := BossBand.new()  ## the one that warns of a boss
var tester := Tester.new()  ## test builds only


func _ready() -> void:
	J.boot()
	Look.boot()
	Art.boot()
	Words.boot()
	add_child(Sound.new())
	Prefs.boot()
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	RenderingServer.set_default_clear_color(Look.INK)
	crier.play = self
	drag.play = self
	castle.play = self
	guide.play = self
	tester.play = self
	for n in [field, hud, hand, hero, crier, guide, moves, drag.ghost, warning, summon, sheet, castle, tip, tester]: add_child(n)
	for n in [field, hud, moves, crier, summon, warning]: n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	moves.hud = hud
	field.boss_fell.connect(hud.sparks.bind(14))
	hud.field = field
	moves.hand = hand
	hand.deck = hud.counter.bind("deck")
	moves.field = field
	moves.z_index = 45
	summon.z_index = 55
	warning.z_index = 55
	warning.summon = summon
	sheet.z_index = 60
	castle.z_index = 65
	tip.z_index = 70
	tester.z_index = 75
	# a page can open while a finger is down: what that finger then lets go of means nothing any more
	hud.tapped.connect(func(what): if not covered(): _on_hud(what))
	hud.missed.connect(func(at): if not covered(): _on_map(at))
	hand.tapped.connect(func(uid): if not covered(): _on_card(uid))
	hand.pulled.connect(drag.pull)
	hand.dragged.connect(drag.move)
	hand.dropped.connect(drag.drop)
	sheet.closed.connect(_on_closed)
	castle.visibility_changed.connect(_curtain)
	hero.closed.connect(_pick_hero.bind(false))
	hero.freed.connect(func(): Heroes.roam(s); refresh())
	hero.asked.connect(_explain_power)
	hero.opened.connect(func(): explain_hero(s.heroId))
	hero.visible = false
	field.epics.summoned.connect(summon.begin)
	summon.skipped.connect(field.epics.hurry)
	resized.connect(_fit)
	tester.boot()
	Store.boot()
	Cloud.boot()
	_load()
	start_siege(true)
	_fit()
	_from_cloud()
	_income()


func _load() -> void:
	d = Dynasty.load_dynasty()
	if not Dynasty.heroes_open(d).has(d.hero): d.hero = "tallow"
	castle.d = d
	hud.d = d


func _fit() -> void:
	field.place(112.0, hud.dock_y(), 168.0)
	hand.position = Vector2(0, size.y - 440.0)
	hand.size = Vector2(size.x, 440)
	hero.position = Vector2(24, size.y - 440.0)
	hero.size = Vector2(size.x - 48, 400)
	crier.banner.position = Vector2(130, field.top + 560.0)
	crier.banner.size = Vector2(size.x - 260.0, 260)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT] and d:
		Dynasty.accrue(d, J.now())
		write()
		_to_cloud()
	elif what == NOTIFICATION_APPLICATION_RESUMED and d: _income()


# ---------------- a siege's life ----------------
## After everything the player did. What only time did goes through write(): another device's castle has that too.
func save() -> void:
	Cloud.played()
	write()


func write() -> void:
	Dynasty.save_dynasty(d)
	if s and not ended and not s.over: J.save_text(Dynasty.SIEGE_KEY, SiegeSave.write(s))


func _to_cloud(always := false) -> void:
	var siege = null
	if s and not ended and not s.over: siege = SiegeSave.write(s)
	Cloud.give(d, siege, always)


## A castle that was played on another device.
func _from_cloud() -> void:
	match Cloud.look(d, s.wave):
		"take": take_cloud()
		"ask": BackPage.cloud(self)


func keep_mine() -> void:
	Cloud.keep()
	sheet.close()
	write()
	_to_cloud()


func take_cloud() -> void:
	sheet.close()
	Cloud.take(Dynasty.SIEGE_KEY)
	crier.forget_news()
	_load()
	start_siege(true)
	flash("Castle updated", "From your iCloud", Look.GOLD)
	_income()
	write()


func start_siege(resume := false, omen := "", ask := true) -> void:
	ended = {}
	drag.cancel()
	_ask = {}
	crier.hush()
	discarding = false
	var saved = J.load_text(Dynasty.SIEGE_KEY) if resume else null
	var old = SiegeSave.read(saved) if saved else null
	if old and not Dynasty.was_paid(d, old):
		s = old
		s.autoplay = d.autoplay
	else:
		J.erase_text(Dynasty.SIEGE_KEY)
		Dynasty.apply_levels(d)  # income since the last fall
		s = new_siege(omen)
		Dynasty.number(d, s)
		if ask and Prizes.due(d): s.askOmen = true
		if Dynasty.hero_arrived(d) and d.sieges == 1.0: crier.speak(Words.titled(s.heroId), _hero().lines.arrive)
	if Tester.on: s.cantFall = Tester.safe
	_bonus_seen = 0
	_evolving = -1
	_fort = s.fort.hp
	_after.clear()
	field.start(s)
	_pick_hero(false)
	hud.s = s
	hud.d = d
	moves.start(s)
	warning.start()
	guide.clear()
	var built: Array = (s.slots + s.back).filter(func(on): return on != null).map(func(on): return on.card)
	Art.forget_turrets((s.hand + s.deck + s.discard + built).map(func(c): return c.name))
	refresh()


## A siege as the next castle starts it. The menus make one too, to show the numbers cards will have.
func new_siege(omen := "", with: String = d.hero, seed_ := J.u32(J.xor(J.now(), d.sieges * 7919.0))) -> Dictionary:
	var m: Dictionary = d.meta
	var deeds := Heroes.known(d, with)
	return Siege.new_siege({ "seed": seed_, "level": d.level, "ahead": Dynasty.ahead_wave(d), "autoplay": d.autoplay,
		"deck": _deck(), "ranks": m.ranks, "skills": m.skills, "research": m.research, "realm": d.realm, "omen": omen, "relics": d.omens.carry,
		"hero": Dynasty.hero_arrived(d), "heroId": with, "heroDeeds": deeds,
		"kit": Meta.kit(m, with, Heroes.rank_at(with, deeds), _deck()), "rebirths": m.rebirths, "bloodlines": m.bloodlines,
		"xpMult": d.bloodXp, "eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })


## The siege begins under this Omen, or under none.
func begin(omen: String) -> void:
	Prizes.choose(d, omen)
	sheet.close()
	start_siege(false, omen, false)
	save()


func next_castle() -> void:
	sheet.close()
	start_siege()


## Starts a new life at the level cap.
func reborn(line: Variant) -> void:
	var words := Dynasty.reincarnate(d, line, J.now())
	if not words: return
	J.erase_text(Dynasty.SIEGE_KEY)
	next_castle()
	flash("Reincarnated", words, Look.GOLD)
	save()


func erase() -> void:
	Dynasty.reset_dynasty()
	Cloud.forget()
	crier.forget_news()
	J.erase_text(Dynasty.SIEGE_KEY)
	_load()
	next_castle()
	_to_cloud(true)


## The hero of this siege.
func _hero() -> Dictionary:
	return Words.hero(s.heroId)


## The deck this castle starts with: card types the player has not been taught yet stay out.
func _deck() -> Array:
	var late := held_back()
	return _whole_deck().filter(func(n): return not n in late)


func _whole_deck() -> Array:
	return Cards.STARTER_DECK if not Dynasty.learned(d, "deck") or Meta.deck_problems(d.meta, d.meta.deck) else d.meta.deck


## The cards of the deck that join with a lesson the player has not had yet: this one, or any.
func held_back(lesson := "") -> Array:
	return _whole_deck().filter(func(n):
		var l: String = Guide.TYPE_LESSON.get(Cards.CARD[n].type, "")
		return l and not Dynasty.learned(d, l) and lesson in ["", l])


func finish_siege(moved := false) -> void:
	if ended: return
	for m in [sheet, tip]: m.close()
	if castle.visible: castle.close()
	drag.cancel()
	place = [Dynasty.castle_name(d), d.year]
	ended = Dynasty.end_siege(d, s, s.r.start)
	var beaten: bool = ended.realmOpened != ""
	if d.sieges >= 1.0: for l in ["shop", "deck"]: Dynasty.learn(d, l)
	Dynasty.save_dynasty(d)
	J.erase_text(Dynasty.SIEGE_KEY)
	Cloud.played()
	_to_cloud()
	paused = false
	crier.hush()
	Sound.play("learn" if moved else "fallen")
	await get_tree().create_timer(0.3 if moved else 1.1).timeout
	if ended.is_empty(): return
	FallPage.show(self, beaten, moved)
	_afterwards(ended)


## Once the player has had a moment with the page of the fallen castle: the full game, the one time when it is the way on, or
## Apple's question for a review. Not if they went on meanwhile.
func _afterwards(end: Dictionary) -> void:
	var offer: bool = end.get("behind", false)
	if not offer and not Store.review_due(d, end): return
	await get_tree().create_timer(2.2).timeout
	if not is_same(end, ended) or front() != sheet: return
	if offer: UnlockPage.open(self)
	else: Store.review()


## What the App Store says: twice a second, so a purchase opens the game at once, wherever it was made.
func _store(real: float) -> void:
	_store_t += real
	if _store_t < 0.5: return
	_store_t = 0.0
	var was := Dynasty.full
	var price := Store.price()
	var how := Store.look()
	if Dynasty.full != was: gate()
	if how: UnlockPage.heard(self, how)
	elif UnlockPage.shown(self) and not price:
		if Store.price(): UnlockPage.open(self)
		else: Store.ask_price()


## The full game opened or closed: the realms, packs, heroes and Omens follow at once.
func gate() -> void:
	if Dynasty.gate(d) and ended: d.realm = d.meta.realms - 1.0  # the realm that was just won is the next one, as always
	if not Dynasty.heroes_open(d).has(d.hero): d.hero = "tallow"
	Decks.restore(d)
	castle.pages.packs.part = ""
	write()
	if castle.visible:
		castle.renew()
		castle.go(castle.tab)
	if sheet.visible and sheet._box.has_node("MoreOmens"): OmenPage.show(self)
	if Dynasty.full: UnlockPage.thanks(self)
	elif UnlockPage.shown(self): tip.close()


# ---------------- what is open, and what is asked ----------------
## The page in front of the battle, or null.
func front() -> Control:
	for page in [tester.sheet, tip, castle, sheet]: if page.visible: return page
	return null


## Nothing of the battle is drawn while the castle's menus hide all of it.
func _curtain() -> void:
	var open := not castle.visible or castle.modulate.a < 1.0
	if field.visible == open: return
	field.visible = open
	hud.visible = open
	hand.visible = open and not field.chosen
	if open: _hud_t = 1.0  # the counters tell at once what changed meanwhile


func covered() -> bool:
	return front() != null


## Questions open by themselves here. A finger that was tapping the battle doesn't answer them by accident.
func _ask_next() -> void:
	if not _can_ask(): return
	_ask_most_urgent()
	if sheet.visible: sheet.wait_for_eyes()


## The one place where they open, the most urgent first. Each stays due until it is answered, so none is lost and none opens over
## another.
func _ask_most_urgent() -> void:
	if Cloud.on and Cloud.waiting: return BackPage.cloud(self)
	if d.away: return BackPage.away(self)
	if _evolving >= 0:
		PadPage.evolve(self, _evolving)
		_evolving = -1
		return
	if field.foes.dying() or crier.busy(): return
	var n: int = s.sp.picks.size()
	if s.get("askOmen"): OmenPage.show(self)
	elif s.get("aheadTo", 1.0) > 1.0 and s.wave == 0.0: SkipPage.start(self)
	elif Imbue.waiting(s): SkipPage.show(self)
	elif n > _bonus_seen: _show_bonus()
	_bonus_seen = mini(_bonus_seen, n)


func _can_ask() -> bool:
	return not covered() and ended.is_empty() and not drag.on() and summon.t < 0.0 and warning.t < 0.0


# ---------------- time ----------------
func held() -> bool:
	return paused or discarding or covered() or guide.holds() or not ended.is_empty()


func _eat(ev: Dictionary) -> void:
	field.eat(ev)
	if ev.e == "cleared": Cloud.played()
	crier.eat(ev)


func _process(real: float) -> void:
	real = minf(real, 0.25)
	Foil.tick(real)
	_curtain()
	drag.tick(real)
	summon.tick(real)
	warning.tick(real, covered())
	if _soon > 0.0:  # tapped a blink before the boss fell
		_soon -= real
		if not covered() and not Lane.boss_alive(s): _call()
	var slow := drag.on()
	if slow: _rate = minf(_rate, 1.0)
	_rate += ((Num.N.bulletTime if slow else float(speed)) - _rate) * minf(1.0, real * (10.0 if slow else 5.0))
	var pace := _rate * (Summon.SLOW if summon.slows() or warning.slows() else 1.0)
	if discarding and Piles.over_hand(s) == 0.0: discarding = false  # a spoil can take the card that was too many
	var run := not held()
	field.running = run
	if run:
		_acc = minf(_acc + real * pace, 0.8)
		while _acc >= Num.N.tick:
			Siege.step(s, Num.N.tick)
			_acc -= Num.N.tick
			if s.over: break
	var events: Array = s.fx.duplicate()
	s.fx.clear()
	for ev in events:
		if ev.e == "cleared" and field.foes.dying(): _after.append(ev)
		else: _eat(ev)
	if s.over and not ended: finish_siege()
	field.tick(real * pace if run else 0.0, real)
	if _after and not field.foes.dying():
		for ev in _after: _eat(ev)
		_after.clear()
	_hud_t += real
	if _hud_t > 0.1:
		_hud_t = 0.0
		if not ended:
			Dynasty.note_cleared(d, Lane.cleared_wave(s), s.bossKills.has(Lane.REALM_BOSS[s.realm]))
			for m in Prizes.reach(d, s): flash(OmenPage.title(m), "Won under %s" % Omens.NAME[s.omen], Look.GOLD)
		_looks = (_looks + 1) % 10
		if _looks and covered():  # behind a page the counters are looked at once a second
			_ask_next()
			guide.refresh()
		else: refresh()
	if s.fort.hp < _fort: Sound.play("hurt")
	_fort = s.fort.hp
	var boss: bool = s.enemies.any(func(e): return e.get("boss") and not e.dead and e.spawnAt <= s.t)
	Sound.music("hall" if castle.visible or ended else "boss" if boss else TUNE[s.realm])
	crier.tick(real)
	_store(real)
	_pass_t += real
	if _pass_t > 1.0:
		_pass_t = 0.0
		check_research()
		if _can_ask(): _from_cloud()
		_income()
	_save_t += real
	if _save_t > 8.0:
		_save_t = 0.0
		write()


## Adds what was earned since the last look. A longer absence waits for Collect.
func _income() -> void:
	var had: float = d.away.embers if d.away else 0.0
	var a: Dictionary = Dynasty.accrue(d, J.now())
	if sheet.about == "away" and d.away and d.away.embers != had: BackPage.away(self)
	elif not d.away and a.mins >= 1.0 and a.embers >= 1.0: flash("Welcome back", "+%s Sparks, +%s XP" % [Look.short(a.embers), Look.short(a.xp)])


func collect() -> void:
	Dynasty.collect_away(d)
	write()
	sheet.close()


## What was learned, researched or ranked up works at once in the siege being fought.
func study() -> void:
	if s and not ended: Siege.study(s, d.meta.skills, d.meta.research, d.meta.ranks, Deeds.chronicle_effects(d))


## Finishes research whose time is up. It works at once.
func check_research() -> void:
	var done = Meta.tick_research(d.meta, J.now())
	study()
	if done == null: return
	if d.away: d.away.research.append(done)
	else: crier.report("research", "%s is now level %s" % [done, J.s(Meta.lv(d.meta, done))])
	Dynasty.save_dynasty(d)


## Deeds and missions reached in this siege, looked at whenever a wave is called.
func _check_deeds() -> void:
	for k in Deeds.check_deeds(d, s):
		var key: Dictionary = Deeds.parse_key(k)
		var x: Dictionary = Deeds.DEED[key.id]
		crier.report("chronicle", "Secret deed: " + x.name if x.get("secret") else Deeds.tier_name(x, key.tier))
	for m in Missions.check(d, s): crier.report("chronicle", "Mission done: " + Missions.text(m))
	Missions.refresh(d, s)


# ---------------- what is on screen ----------------
func refresh() -> void:
	hud.view = { "over": not ended.is_empty(), "place": place if ended else [Dynasty.castle_name(d), d.year], "speed": speed, "paused": paused,
		"call": _call_view(), "waits": Castle.anything_waits(d) }
	hud.refresh()
	if not covered():  # what changes behind a page is seen once that closes
		moves.deal(s, Hand.faces(s, discarding))
	if field.chosen and (ended or discarding): _pick_hero(false)
	elif field.chosen: hero.show_hero(s)
	_ask_next()
	guide.refresh()


func _call_view() -> Dictionary:
	var boss := Lane.boss_alive(s)
	var out := { "kind": "go", "pulse": Lane.field_clear(s) and not s.over, "big": "", "early": false }
	if ended or s.over: return { "kind": "off", "early": false, "pulse": false, "big": "Fallen" }
	if boss: return { "kind": "off", "early": false, "pulse": false, "big": "Boss!", "soon": true }
	var over := Piles.over_hand(s)
	if over > 0.0: return { "kind": "discard", "early": false, "pulse": false,
		"big": ("Tap %s" % Parts.plural(over, "card") if discarding else "Discard " + J.s(over)) }
	out.early = s.wave > 0.0 and not Lane.field_clear(s)
	var w: float = s.wave + 1.0
	if fmod(w, 10.0) == 0.0:
		out.kind = "boss"
		out.big = Lane.boss_at(s.realm, w).name
	else: out.big = "Wave " + J.s(w)
	return out


# ---------------- the tutorial ----------------
func replay_lessons() -> void:
	paused = false
	guide.replay()
	flash("Tutorial on", "Each move is shown when the time comes")
	save()


func skip_lessons() -> void:
	var late := held_back()
	Dynasty.skip_lessons(d)
	Piles.shuffle_in(s, late)
	guide.forget()
	guide.clear()
	flash("Tutorial skipped", "Every kind of card is in your deck")
	save()


# ---------------- touches ----------------
func _on_hud(what: String) -> void:
	var arg := what.get_slice(":", 1)
	if what != "call": Sound.play("tap")
	match what.get_slice(":", 0):
		"call": _call()
		"speed": speed = { 1: 2, 2: 4, 4: 1 }[speed]
		"auto":
			d.autoplay = not d.autoplay
			s.autoplay = d.autoplay
			flash("Autoplay on" if d.autoplay else "Autoplay off",
				"Plays a card every %d seconds" % roundi(Num.N.autoplayEvery / s.eff.autoRate) if d.autoplay else "")
		"pause": paused = not paused
		"menu": castle.open()
		"missions": castle.open("book:missions")
		"bonus": _show_bonus()
		"dare":
			if Spoils.toggle_dare(s): flash("The Dare is on" if s.sp.dareOn else "The Dare is off",
				"Next wave, enemies have double health and one trait. Clear that wave to choose a spoil." if s.sp.dareOn else "")
			else: CounterPage.show(self, what)
		"flask": CounterPage.flask(self, int(arg))
		"aff":
			if Frost.can_hold(s): s.hold = not s.get("hold")
			_explain_counter(what)
		"soon": ComingPage.tap(self, hud.row.tile(what.trim_prefix("soon:")))
		_: _explain_counter(what)
	refresh()


func explain_wallet(what: String) -> void:
	CounterPage.wallet(self, what)


func explain(title: String, lines: Array) -> void:
	tip.page()
	tip.head(title, 72)
	for l in lines: tip.say(Words.icons(l, 40), 40)


## A hero's card and what the hero does.
func explain_hero(id: String, among := Dynasty.heroes_open(d)) -> void:
	HeroCard.page(tip, among, among.find(id), hero_deeds, keyword, func(to: int): explain_hero(among[to], among))


## What a hero has done, this siege included.
func hero_deeds(id: String) -> float:
	return Heroes.known(d, id) + (s.hero.get("done", 0.0) if s.heroId == id and not ended else 0.0)


func keyword(word: Variant) -> void:
	explain(str(word), [])
	Look.clear(tip._box)
	tip.head(str(word), 72)
	tip.say(Words.rules(Words.meaning(str(word)), 40, str(word)), 40, Look.PAPER, keyword)


func _on_map(at: Vector2) -> void:
	if ended or _on_hero(at): return
	var site := field.site_near(at)
	if site >= 0:
		var i := Lane.open_pad(s, site)
		if i >= 0.0:
			flash("Pad opened", "On the path: for turrets and Traps" if Lane.on_path(s, i) else "Beside the path: for turrets and Monuments")
			save()
		return
	var pad := field.pad_near(at)
	field.picked = -1
	if pad >= 0 and (s.slots[pad] != null or s.back[pad] != null): _show_pad(pad)


## Selects the hero, or sends the selected one to a place on the road.
func _on_hero(at: Vector2) -> bool:
	if field.on_hero(at):
		_pick_hero(not field.chosen)
		return true
	if not field.chosen: return false
	var to := field.way_near(at)
	if to:
		Heroes.send(s, to.path, to.at)
		field.hero.sent()
		Sound.play("lift")
		refresh()
	else: _pick_hero(false)
	return true


func _pick_hero(on: bool) -> void:
	field.chosen = on
	field.picked = -1
	hand.visible = field.visible and not on
	if on: Dynasty.learn(d, "hero")
	hero.show_hero(s if on else {})
	if on: Sound.play("tap")


func _explain_power(name_: String) -> void:
	CounterPage.power(self, name_)


func _call() -> void:
	if ended: return
	_soon = 0.0
	if Lane.boss_alive(s):
		_soon = 0.3
		return
	if Piles.over_hand(s) > 0.0:
		discarding = not discarding
		Sound.play("tap")
		return
	if Waves.call_wave(s):
		if s.hero.on and Dynasty.learn(d, "hero"): flash("Tap " + _hero().name, "Then tap the road to choose where to fight")
		_check_deeds()
		Prefs.buzz(20)
		Sound.play("wave")
		field.effects.horn()
		save()


func _on_card(uid: float) -> void:
	var i := _index(uid)
	if i < 0 or ended: return
	if discarding:
		Sound.play("discard")
		if CardPlay.salvage(s, i) and Piles.over_hand(s) == 0.0:
			discarding = false
			_call()
		refresh()
		return
	_show_card(s.hand[i].name, uid, hand.cards.map(func(c): return c.uid))


func _index(uid: float) -> int:
	for i in s.hand.size():
		if s.hand[i].uid == uid: return i
	return -1


func _on_closed() -> void:
	field.focus = []
	field.picked = -1
	_ask = {}


# ---------------- panels ----------------
## A line across the map that fades by itself.
func flash(big: String, small: String, color := Look.PAPER) -> void:
	crier.flash(big, small, color)


func _explain_counter(what: String) -> void:
	CounterPage.show(self, what)


func _show_pad(i: int) -> void:
	PadPage.show(self, i)


func _show_bonus() -> void:
	if s.sp.picks.is_empty(): return
	_bonus_seen = s.sp.picks.size()
	SpoilPage.show(self)


## One card whole. `among` is what a swipe goes through: uids of the hand, or names of a list.
func _show_card(name: String, uid := -1.0, among := []) -> void:
	CardPage.show(self, name, uid, among)


func _evolve(i: int, which: int) -> void:
	sheet.close()
	if Evo.evolve(s, i, which): save()
	refresh()


## The player takes down a building, without a question.
func take_down(i: int) -> void:
	sheet.close()
	if Board.take_down(s, i): save()
	refresh()


func _start_at(wave: float) -> void:
	s.aheadTo = 1.0
	HeadStart.skip_ahead(s, wave)
	sheet.close()
	save()
	refresh()


func _take(oi: int, burn: Variant = null) -> void:
	var o = J.at(s.sp.picks[0].offers, oi)
	if o and o.t == "burn" and not o.name and not burn:
		SpoilPage.remove(self, oi)
		return
	if o and o.t in ["flask", "heir"]: hud.gift(Art.spoil("flask" if o.t == "flask" else "relic", o.id), size * 0.5, o.t)
	Spoils.take_pick(s, 0.0, oi, burn)
	sheet.close()
	_bonus_seen = 0
	save()
	refresh()


func _play_ask(pick: Dictionary) -> void:
	var i := _index(_ask.uid)
	var at = _ask.at
	var uid: float = _ask.uid
	var px: Vector2 = _ask.px
	sheet.close()
	if i >= 0 and CardPlay.play(s, i, -1.0, at, pick):
		moves.put_down(uid, px)
		save()
	refresh()
