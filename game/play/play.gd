extends Control
## The game: one siege after another. This file owns the dynasty and the running siege, passes time, answers taps
## and decides what may open. The pages themselves are in the *_page.gd files, a card under the finger is card_drag.gd.

const TUNE := ["coast", "glass", "hedge", "fells"]  ## each realm's music

var d: Dictionary
var s: Dictionary
var ended := {}  ## what the siege brought that has just ended, until the next castle stands
var last := {}  ## the same, until the next siege begins
var home := false  ## the player has not left the castle since the last siege ended
var preparing := false:  ## a question about the next siege is open over the castle page
	set(v):
		if v == preparing: return
		preparing = v
		sheet.z_index = 66 if v else 60
		move_child(sheet, castle.get_index())  # a finger reaches what comes later in the tree first
var _made := ""  ## the realm, hero and deck the castle that waits for its siege was made with
const SLOW := 0.22  ## the speed while a card comes, and while one is under the finger
const MOMENT := 1.1  ## seconds for which a new card slows everything down

var speed := 1.0:  ## times as fast as the clock on the wall; 0 is a pause
	set(v):
		if v > 0.0: _went = v
		speed = v
var paused: bool:
	get: return speed == 0.0
	set(v): speed = 0.0 if v else _went
var _went := 1.0  ## the speed before the pause
var _moment := 0.0  ## seconds the slow moment still lasts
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
var pad := PadCard.new()  ## the next pad, beside the hand
var toll := Toll.new()  ## paying for a pad with cards or a building
var close := CloseCall.new()
var dusk := TextureRect.new()  ## what the slow moment lays over the edges of the map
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
	Frames.boot()
	theme = Look.theme()
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	RenderingServer.set_default_clear_color(Look.INK)
	crier.play = self
	drag.play = self
	pad.play = self
	toll.play = self
	castle.play = self
	guide.play = self
	tester.play = self
	for n in [field, dusk, close, hud, pad, hand, hero, crier, guide, moves, toll, drag.ghost, warning, summon, sheet, castle, tip, tester]: add_child(n)
	for n in [field, hud, moves, crier, summon, warning]: n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_make_dusk()
	moves.hud = hud
	field.boss_fell.connect(hud.sparks.bind(14))
	hud.field = field
	moves.hand = hand
	hand.deck = hud.deck_at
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
	field.place(112.0, hud.dock_y())
	var y := hud.dock_y() + Hud.HAND
	dusk.size = Vector2(size.x, hud.dock_y())
	close.size = Vector2(size.x, 420.0)
	close.position.y = hud.dock_y() - 420.0
	pad.position = Vector2(0, y)
	pad.size = Vector2(300, 390)
	hand.position = Vector2(300, y)
	hand.size = Vector2(size.x - 300.0, 390)
	hero.position = Vector2(24, y - 14.0)
	hero.size = Vector2(size.x - 48, 390)
	crier.banner.position = Vector2(130, 720.0)
	crier.banner.size = Vector2(size.x - 260.0, 260)
	crier.pause.position = Vector2(0, 370.0)  # below the health of a boss
	crier.pause.size.x = size.x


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


## `seed_`: for a castle that is made again before its siege, so that nobody gets other cards by it.
func start_siege(resume := false, omen := "", ask := true, seed_ := -1.0) -> void:
	ended = {}
	drag.cancel()
	pad.cancel()
	toll.stop()
	_ask = {}
	crier.hush()
	_moment = 0.0
	close.start()
	var saved = J.load_text(Dynasty.SIEGE_KEY) if resume else null
	var old = SiegeSave.read(saved) if saved else null
	if old and not Dynasty.was_paid(d, old):
		s = old
		s.autoplay = d.autoplay
	else:
		J.erase_text(Dynasty.SIEGE_KEY)
		Dynasty.apply_levels(d)  # income since the last fall
		s = new_siege(omen, d.hero, seed_) if seed_ >= 0.0 else new_siege(omen)
		Dynasty.number(d, s)
		if ask and Prizes.due(d): s.askOmen = true
		if Dynasty.hero_arrived(d) and d.sieges == 1.0: crier.speak(Words.titled(s.heroId), _hero().lines.arrive)
	if Tester.on: s.cantFall = Tester.safe
	_made = _plan()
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
	Art.forget_turrets((s.hand + s.deck + s.discard + built + Bosses.carried(s)).map(func(c): return c.name))
	refresh()


## A siege as the next castle starts it. The menus make one too, to show the numbers cards will have.
func new_siege(omen := "", with: String = d.hero, seed_ := J.u32(J.xor(J.now(), d.sieges * 7919.0))) -> Dictionary:
	var m: Dictionary = d.meta
	var deeds := Heroes.known(d, with)
	return Siege.new_siege({ "seed": seed_, "level": d.level, "ahead": Dynasty.ahead_wave(d), "aheadS": Dynasty.ahead_part(d, "lived"),
		"aheadBosses": Dynasty.ahead_part(d, "bosses"), "autoplay": d.autoplay,
		"deck": _deck(), "ranks": m.ranks, "skills": m.skills, "research": m.research, "realm": d.realm, "omen": omen, "relics": d.omens.carry,
		"hero": Dynasty.hero_arrived(d), "heroId": with, "heroDeeds": deeds,
		"kit": Meta.kit(m, with, Heroes.rank_at(with, deeds), _deck()), "rebirths": m.rebirths, "bloodlines": m.bloodlines,
		"xpMult": d.bloodXp, "eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })


## What decides how the next castle is made.
func _plan() -> String:
	return J.json([d.realm, d.hero, _whole_deck(), d.meta.kits])


## Another realm, hero or deck was chosen before the siege began: the castle is made again with it.
func prepare() -> void:
	if s.begun or ended or _plan() == _made: return
	var fits: bool = Omens.why_not(s.omen, _deck(), Dynasty.hero_arrived(d)) == ""
	start_siege(false, s.omen if fits else "", s.get("askOmen", false) or not fits, s.r.start)


## The siege will stand under this Omen, or under none. The player may think again until it begins.
func begin(omen: String) -> void:
	answered()
	start_siege(false, omen, false, s.r.start)
	save()


## Closes a question that was answered. The next one comes where this one stood.
func answered() -> void:
	var was := preparing
	sheet.close()
	preparing = was


func change_deck() -> void:
	sheet.close()
	if castle.visible: castle.go("deck")
	else: castle.open("deck")


## The castle page asks for one of these before the siege: "omen", "start" or "spoil". An answer may be changed.
func ask_from_castle(what: String) -> void:
	preparing = true
	if what == "start" and s.aheadTo <= 1.0 and not Imbue.waiting(s): start_siege(false, s.omen, s.get("askOmen", false), s.r.start)
	if what == "omen": OmenPage.show(self)
	elif what == "spoil": _show_bonus()
	else: _ask_siege()


func next_castle() -> void:
	sheet.close()
	if castle.visible: castle.close()
	start_siege()


## Starts a new life at the level cap.
func reborn(line: Variant) -> void:
	var words := Dynasty.reincarnate(d, line, J.now())
	if not words: return
	last = {}
	J.erase_text(Dynasty.SIEGE_KEY)
	next_castle()
	flash("Reincarnated", words, Look.GOLD)
	save()


func erase() -> void:
	last = {}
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
		var l: String = Guide.TYPE_LESSON.get(Cards.CARD[Runes.card_of(n)].type, "")
		return l and not Dynasty.learned(d, l) and lesson in ["", l])


func finish_siege(moved := false) -> void:
	if ended: return
	for m in [sheet, tip]: m.close()
	if castle.visible: castle.close()
	drag.cancel()
	place = [Dynasty.castle_name(d), d.year]
	ended = Dynasty.end_siege(d, s, s.r.start)
	ended.moved = moved
	ended.realm = s.realm
	if d.sieges >= 1.0: for l in ["shop", "deck"]: Dynasty.learn(d, l)
	Dynasty.save_dynasty(d)
	J.erase_text(Dynasty.SIEGE_KEY)
	Cloud.played()
	_to_cloud()
	paused = false
	pad.cancel()
	toll.stop()
	crier.hush()
	Sound.play("learn" if moved else "fallen")
	await get_tree().create_timer(0.3 if moved else 1.1).timeout
	if ended.is_empty(): return
	last = ended
	castle.pages.home.brought.send(castle, last)
	castle.open("home", true)
	start_siege()
	home = true
	castle.refresh()
	write()
	_afterwards(last)


## Once the player has had a moment with what the siege brought: the full game, the one time when it is the way on, or
## Apple's question for a review. Not if they went on meanwhile.
func _afterwards(end: Dictionary) -> void:
	var offer: bool = end.get("behind", false)
	if not offer and not Store.review_due(d, end): return
	await get_tree().create_timer(2.2).timeout
	if not is_same(end, last) or front() != castle or castle.tab != "home" or castle.pop.visible: return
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
	if Dynasty.gate(d) and not s.begun: d.realm = d.meta.realms - 1.0  # the realm that was just won is the next one, as always
	if not Dynasty.heroes_open(d).has(d.hero): d.hero = "tallow"
	Decks.restore(d)
	castle.pages.packs.part = ""
	prepare()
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
	for page in [tester.sheet, tip] + ([sheet, castle] if preparing else [castle, sheet]): if page.visible: return page
	return null


## Nothing of the battle is drawn while the castle's menus hide all of it.
func _curtain() -> void:
	var open := not castle.visible or castle.modulate.a < 1.0
	if field.visible == open: return
	field.visible = open
	hud.visible = open
	hand.visible = open and not field.chosen
	pad.visible = hand.visible
	if open: _hud_t = 1.0  # the counters tell at once what changed meanwhile


func covered() -> bool:
	return front() != null


## Questions open by themselves here. A finger that was tapping the battle doesn't answer them by accident.
func _ask_next() -> void:
	if preparing and front() == castle:
		_ask_siege()
		preparing = sheet.visible
		if not preparing: castle.refresh()
		return
	if not _can_ask(): return
	_ask_most_urgent()
	if sheet.visible: sheet.wait_for_eyes()


## The one place where they open, the most urgent first. Each stays due until it is answered, so none is lost and none opens over
## another.
func _ask_most_urgent() -> void:
	if Cloud.on and Cloud.waiting: return BackPage.cloud(self)
	if d.away: return _welcome()
	if d.meta.grew and d.sieges > 0.0:
		flash("Your decks grew", "Every full deck got %s more cards" % J.s(d.meta.grew), Look.GOLD, 3.0)
		d.meta.grew = 0.0
		return write()
	if _evolving >= 0:
		PadPage.evolve(self, _evolving)
		_evolving = -1
		return
	if field.foes.dying() or crier.busy(): return
	if RealmPage.due(self):
		RealmPage.show(self)
		return
	_ask_siege()


## What a siege needs to know, most of it before it begins.
func _ask_siege() -> void:
	var n: int = s.sp.picks.size()
	if s.get("askOmen"): OmenPage.show(self)
	elif s.get("aheadTo", 1.0) > 1.0 and s.wave == 0.0: SkipPage.start(self)
	elif Imbue.waiting(s): SkipPage.show(self)
	elif n > _bonus_seen: _show_bonus()
	_bonus_seen = mini(_bonus_seen, n)


func _can_ask() -> bool:
	return not covered() and ended.is_empty() and not dragging() and summon.t < 0.0 and warning.t < 0.0


# ---------------- time ----------------
func held() -> bool:
	return paused or covered() or toll.on() or guide.holds() or not ended.is_empty()


## Is a card or a pad under the finger, or a pad being paid for?
func dragging() -> bool:
	return drag.on() or pad.on() or toll.on()


## Everything slows down while something is under the finger, and for a moment when a card comes.
func slow() -> bool:
	return not held() and s.begun and (_moment > 0.0 or dragging())


func _make_dusk() -> void:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color("1a4a5000"))
	g.gradient.set_color(1, Color("0a2c34e0"))
	g.gradient.set_offset(0, 0.45)
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.05, 0.95)
	dusk.texture = g
	dusk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dusk.mouse_filter = MOUSE_FILTER_IGNORE
	dusk.modulate.a = 0.0


func _eat(ev: Dictionary) -> void:
	match ev.e:
		"drew":
			if not summon.slows() and not warning.slows():  # else it goes to the hand by the short way, or nobody would see it
				_moment = MOMENT / maxf(1.0, sqrt(speed))
				moves.show_draw(ev.uid, _moment)
			_hud_t = 1.0
		"danger":
			Cloud.played()
			_check_deeds()
	field.eat(ev)
	crier.eat(ev)


## How fast the battle goes now: a new card, a card under the finger, an enemy at the gate and the bands all slow it down.
func _pace(real: float) -> float:
	var slows := slow()
	if not held():
		_moment = maxf(0.0, _moment - real)
		if not summon.slows() and not warning.slows(): close.tick(s, real)
	close.glow(real)
	if slows or close.slows(): _rate = minf(_rate, 1.0)
	var aim := minf(speed, SLOW if slows else CloseCall.SLOW if close.slows() else speed)
	_rate += (aim - _rate) * minf(1.0, real * (14.0 if aim < speed else 5.0))
	dusk.modulate.a = move_toward(dusk.modulate.a, 1.0 if slows else 0.0, real * 4.0)
	return warning.pace(_rate * (Summon.SLOW if summon.slows() else 1.0))


func _process(real: float) -> void:
	real = minf(real, 0.25)
	Foil.tick(real)
	_curtain()
	drag.tick(real)
	summon.tick(real)
	warning.tick(real, covered())
	var pace := _pace(real)
	var run := not held()
	field.running = run
	field.covered = covered()
	field.hush = crier.busy() or crier.banner.modulate.a > 0.05
	if run:
		_acc = minf(_acc + real * pace, 0.8)
		while _acc >= Num.N.tick:
			Siege.step(s, Num.N.tick)
			_acc -= Num.N.tick
			if s.over: break
	var events: Array = s.fx.duplicate()
	s.fx.clear()
	for ev in events:
		if ev.e == "bossdown" and field.foes.dying(): _after.append(ev)
		else: _eat(ev)
	if s.over and not ended: finish_siege()
	field.passes(real * pace if run else 0.0, real)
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
	Frames.tick(_moves())


## Does anything on the screen move, so that thirty pictures a second are too few?
func _moves() -> bool:
	return field.moving() and field.visible or moves.flying() or hud.moves() or hand.moves() or dragging() or summon.t >= 0.0 or warning.t >= 0.0 \
		or slow() or guide.visible or not get_tree().get_processed_tweens().is_empty()


## Adds what was earned since the last look. After a longer absence the siege is paused, and _welcome() says what came.
func _income() -> void:
	var a: Dictionary = Dynasty.accrue(d, J.now())
	if d.away:
		if a.mins >= Dynasty.AWAY_MINS and s.begun and ended.is_empty(): paused = true
	elif a.mins >= 1.0 and a.embers >= 1.0: flash("Welcome back", "+%s Sparks, +%s XP" % [Look.short(a.embers), Look.short(a.xp)])


## What a longer absence earned is added at once and flies to its counters.
func _welcome() -> void:
	var got: Dictionary = d.away
	Dynasty.collect_away(d)
	write()
	flash("Welcome back", "+%s Sparks, +%s XP" % [Look.short(got.embers), Look.short(got.xp)], Look.GOLD, 3.0)
	var from := Vector2(size.x * 0.5, 860.0)
	if got.embers >= 1.0: hud.sparks(from, 8)
	if got.xp >= 1.0: hud.sparks(from, 8, "level")
	Sound.play("claim")
	for one in got.research: crier.report("research", "%s is finished" % one)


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


## Deeds and missions reached in this siege, looked at whenever Danger rises.
func _check_deeds() -> void:
	for k in Deeds.check_deeds(d, s):
		var key: Dictionary = Deeds.parse_key(k)
		var x: Dictionary = Deeds.DEED[key.id]
		crier.report("chronicle", "Secret deed: " + x.name if x.get("secret") else Deeds.tier_name(x, key.tier))
	for m in Missions.check(d, s): crier.report("chronicle", "Mission done: " + Missions.text(m))
	Missions.refresh(d, s)


# ---------------- what is on screen ----------------
func refresh() -> void:
	hud.view = { "over": not ended.is_empty(), "place": place if ended else [Dynasty.castle_name(d), d.year], "speed": speed,
		"swap": drag.on() and s.swap, "waits": Castle.anything_waits(d) }
	hud.refresh()
	if not covered():  # what changes behind a page is seen once that closes
		moves.deal(s, Hand.faces(s))
	if field.chosen and ended: _pick_hero(false)
	elif field.chosen: hero.show_hero(s)
	_ask_next()
	guide.refresh()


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
	Sound.play("tap")
	match what.get_slice(":", 0):
		"speed": speed = Hud.SPEEDS[int(arg)]
		"auto":
			d.autoplay = not d.autoplay
			s.autoplay = d.autoplay
			flash("Autoplay on" if d.autoplay else "Autoplay off",
				"Plays a card every %d seconds" % roundi(Num.N.autoplayEvery / s.eff.autoRate) if d.autoplay else "")
		"menu": castle.open()
		"missions": castle.open("book:missions")
		"bonus": _show_bonus()
		"dare":
			if Spoils.toggle_dare(s): flash("The Dare is on" if s.sp.dareOn else "The Dare is off",
				"The next enemies have double health and one trait. Beat them all to choose a spoil." if s.sp.dareOn else "")
			else: CounterPage.show(self, what)
		"aff":
			if Frost.can_hold(s): s.hold = not s.get("hold")
			_explain_counter(what)
		"soon": ComingPage.tap(self, hud.row.tile(what.trim_prefix("soon:")))
		_: _explain_counter(what)
	refresh()


func explain_wallet(what: String) -> void:
	CounterPage.wallet(self, what)


## A few words in a bubble beside what was tapped.
func explain(title: String, lines: Array) -> void:
	tip.page()
	tip.bubble()
	tip.head(title, 56)
	for l in lines: tip.say(Words.icons(l, 38), 38)


## A hero's card and what the hero does.
func explain_hero(id: String, among := Dynasty.heroes_open(d)) -> void:
	HeroCard.page(tip, among, among.find(id), hero_deeds, keyword, func(to: int): explain_hero(among[to], among))


## What a hero has done, this siege included.
func hero_deeds(id: String) -> float:
	return Heroes.known(d, id) + (s.hero.get("done", 0.0) if s.heroId == id and not ended else 0.0)


func keyword(word: Variant) -> void:
	explain(str(word), [])
	tip.say(Words.rules(Words.meaning(str(word)), 38, str(word)), 38, Look.PAPER, keyword)


func _on_map(at: Vector2) -> void:
	if ended or _on_hero(at): return
	if field.on_call(at): return _begin()
	var i := field.pad_near(at)
	field.picked = -1
	if i >= 0 and RuneActs.pull(s, i): return Prefs.buzz(15)
	if i >= 0 and (s.slots[i] != null or s.back[i] != null): _show_pad(i)
	elif i >= 0: flash(Pads.KIND[Pads.kind(s, i)].name, Pads.KIND[Pads.kind(s, i)].say)


## The next pad goes onto the map. `with`: the cards or the building that pay for it.
func put_pad(site: float, with := {}) -> void:
	if Pads.place(s, site, with) >= 0.0:
		Prefs.buzz(15)
		save()
	refresh()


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
	pad.visible = hand.visible
	if on: Dynasty.learn(d, "hero")
	hero.show_hero(s if on else {})
	if on: Sound.play("tap")


func _explain_power(name_: String) -> void:
	CounterPage.power(self, name_)


## The player calls the siege: from now on enemies come, and the clocks run.
func _begin() -> void:
	if not Flow.begin(s): return
	last = {}
	Prizes.choose(d, s.omen)
	if s.hero.on and Dynasty.learn(d, "hero"): flash("Tap " + _hero().name, "Then tap the road to choose where to fight")
	else: flash("Here they come", RealmPage.goal(self), Look.GOLD)
	_check_deeds()
	Prefs.buzz(20)
	Sound.play("wave")
	field.effects.horn()
	save()
	refresh()


func _on_card(uid: float) -> void:
	var i := _index(uid)
	if i < 0 or ended: return
	_show_card(s.hand[i].name, uid, hand.cards.map(func(c): return c.uid))


func _index(uid: float) -> int:
	for i in s.hand.size():
		if s.hand[i].uid == uid: return i
	return -1


func _on_closed() -> void:
	field.focus = []
	field.picked = -1
	_ask = {}
	if preparing:
		preparing = false
		if castle.visible: castle.refresh()


# ---------------- panels ----------------
## A line across the map that fades by itself.
func flash(big: String, small: String, color := Look.PAPER, stay := 1.5) -> void:
	crier.flash(big, small, color, stay)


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


func _stay(i: int) -> void:
	sheet.close()
	Evo.stay(s, i)
	save()
	refresh()


## The player takes down a building, without a question.
func take_down(i: int) -> void:
	sheet.close()
	if Board.take_down(s, i): save()
	refresh()


func _start_at(wave: float) -> void:
	HeadStart.skip_ahead(s, wave)
	s.aheadTo = 1.0  # after the skip, which reads it
	answered()
	save()
	refresh()


func _take(oi: int, burn: Variant = null) -> void:
	var o = J.at(s.sp.picks[0].offers, oi)
	if o and o.t == "burn" and not o.name and not burn:
		SpoilPage.remove(self, oi)
		return
	if o and o.t == "heir": hud.gift(Art.relic(o.id), size * 0.5, o.t)
	var next: float = s.uid
	Spoils.take_pick(s, 0.0, oi, burn)
	if o and o.t == "gift": moves.put_down(next, size * 0.5)  # it comes to the hand from the page
	answered()
	_bonus_seen = 0
	save()
	refresh()


func _play_ask(pick: Dictionary) -> void:
	var i := _index(_ask.uid)
	var at = _ask.at
	var uid: float = _ask.uid
	var px: Vector2 = _ask.px
	var near: Dictionary = _ask.get("near", {})
	sheet.close()
	if i >= 0 and near:
		if drag._build(i, s.hand[i], near, pick): save()
	elif i >= 0 and CardPlay.play(s, i, -1.0, at, pick):
		moves.put_down(uid, px)
		save()
	refresh()
