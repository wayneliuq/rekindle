extends Control
## The game: one siege after another. This file owns the dynasty and the running siege, passes time, turns touches into
## plays and opens the panels. All rules are in rules/, all drawing is in field.gd, hand.gd, hud.gd and card.gd.

static var SIEGE_KEY := "rekindle-siege-v1"
const TUNE := ["coast", "glass", "hedge", "fells"]  ## each realm's music
const NOISE := { "swell": "perk", "blaze": "perk", "harvest": "perk", "snap": "perk", "stoke": "perk", "boss": "boss", "trap": "trap", "evolve": "perk", "lost": "lost", "eshot": "harpoon" }  ## what happened -> its sound

var d: Dictionary
var s: Dictionary
var ended := {}
var speed := 1
var paused := false
var discarding := false
var _rate := 1.0
var _acc := 0.0
var _hud_t := 0.0
var _save_t := 0.0
var _pass_t := 0.0
var _store_t := 0.0
var _drag := -1.0  ## uid of the card being dragged
var _ask := {}  ## a card that asks: uid, at (on the map), px (on the screen), parts
var _told: Array = []  ## lines a hero still has to say
var _line_t := 0.0
var place := []  ## the name and year of the castle that just fell
var _after: Array = []  ## what the player hears of once the last enemy has fallen on the map too
var _bonus_seen := 0  ## bonus picks that have already opened by themselves
var _evolving := -1  ## the pad whose building just became ready to evolve
var _banner_until := 0.0
var _news: Array = []  ## deeds just done, waiting for their line on screen
var _news_t := 0.0
var _fort := 0.0  ## the fortress's health a moment ago

var field := Field.new()
var hud := Hud.new()
var hand := Hand.new()
var moves := CardMoves.new()  ## cards flying to the deck and the discard pile
var ghost := CardFace.new()
var sheet := Sheet.new()
var castle := Castle.new()
var tip := Sheet.new()
var hero := HeroPanel.new()  ## the hero who is selected
var banner := VBoxContainer.new()
var line := PanelContainer.new()  ## what a hero says
var guide := Guide.new()
var news := PanelContainer.new()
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
	castle.play = self
	guide.play = self
	tester.play = self
	for n in [field, hud, hand, hero, banner, line, news, guide, moves, ghost, sheet, castle, tip, tester]: add_child(n)
	for n in [field, hud, moves]: n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	moves.hud = hud
	hud.field = field
	moves.hand = hand
	hand.deck = hud.counter.bind("deck")
	moves.field = field
	moves.z_index = 45
	ghost.z_index = 50
	sheet.z_index = 60
	castle.z_index = 65
	tip.z_index = 70
	tester.z_index = 75
	ghost.visible = false
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.92), Color.TRANSPARENT, 0, 30, 28))
	line.visible = false
	line.gui_input.connect(func(ev): if Look.let_go(ev): _hush())
	news.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.95), Look.GOLD, 3, 22, 18))
	news.mouse_filter = MOUSE_FILTER_IGNORE
	news.modulate.a = 0.0
	# a page can open while a finger is down: what that finger then lets go of means nothing any more
	hud.tapped.connect(func(what): if not covered(): _on_hud(what))
	hud.missed.connect(func(at): if not covered(): _on_map(at))
	hand.tapped.connect(func(uid): if not covered(): _on_card(uid))
	hand.pulled.connect(_on_pull)
	hand.dragged.connect(_on_drag)
	hand.dropped.connect(func(at): if covered(): _drop_drag() else: _on_drop(at))
	sheet.closed.connect(_on_closed)
	hero.closed.connect(_pick_hero.bind(false))
	hero.freed.connect(func(): Heroes.roam(s); refresh())
	hero.asked.connect(_explain_power)
	hero.opened.connect(func(): explain_hero(s.heroId))
	hero.visible = false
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
	banner.position = Vector2(130, field.top + 560.0)
	banner.size = Vector2(size.x - 260.0, 260)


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
	if s and not ended and not s.over: J.save_text(SIEGE_KEY, Siege.save_siege(s))


func _to_cloud(always := false) -> void:
	Cloud.give(d, Siege.save_siege(s) if s and not ended and not s.over else null, always)


## A castle that was played on another device.
func _from_cloud() -> void:
	match Cloud.look(d, s.wave):
		"take": _take_cloud()
		"ask": _show_cloud()


func _show_cloud() -> void:
	sheet.page(false)
	sheet.head("Which castle do you keep?")
	sheet.say("You also played on another device. The other castle is deleted.", 38, Look.DIM)
	var h := sheet.row([])
	for it in [["This device", d.level, d.sieges], ["iCloud", Cloud.waiting.level, Cloud.waiting.sieges]]:
		var v := VBoxContainer.new()
		v.size_flags_horizontal = SIZE_EXPAND_FILL
		for l in [Look.label(it[0], 42, Look.GOLD, Look.bold), Look.label("Level %s" % J.s(it[1]), 60, Look.PAPER, Look.bold), Look.label("Castle %s" % J.s(it[2] + 1.0), 36, Look.DIM)]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		h.add_child(v)
	sheet.row([Look.button("Keep this", _keep_mine), Look.button("Use iCloud", _take_cloud)])


func _keep_mine() -> void:
	Cloud.keep()
	sheet.close()
	write()
	_to_cloud()


func _take_cloud() -> void:
	sheet.close()
	Cloud.take(SIEGE_KEY)
	_news.clear()
	_load()
	start_siege(true)
	flash("Castle updated", "From your iCloud", Look.GOLD)
	_income()
	write()


func start_siege(resume := false, omen := "", ask := true) -> void:
	ended = {}
	_drop_drag()
	_ask = {}
	_told.clear()
	_hush()
	discarding = false
	var saved = J.load_text(SIEGE_KEY) if resume else null
	var old = Siege.load_siege(saved) if saved else null
	if old:
		s = old
		s.autoplay = d.autoplay
	else:
		J.erase_text(SIEGE_KEY)
		Dynasty.apply_levels(d)  # income since the last fall
		s = new_siege(J.u32(J.xor(J.now(), d.sieges * 7919.0)), omen)
		if ask and Prizes.due(d): s.askOmen = true
		if Dynasty.hero_arrived(d) and d.sieges == 1.0: speak(Words.titled(s.heroId), _hero().lines.arrive)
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
	guide.clear()
	var built: Array = (s.slots + s.back).filter(func(on): return on != null).map(func(on): return on.card)
	Art.forget_turrets((s.hand + s.deck + s.discard + built).map(func(c): return c.name))
	refresh()


## A siege as the next castle starts it. The menus make one too, to show the numbers cards will have.
func new_siege(seed_ := J.u32(J.xor(J.now(), d.sieges * 7919.0)), omen := "") -> Dictionary:
	var m: Dictionary = d.meta
	return Siege.new_siege({ "seed": seed_, "level": d.level, "startWave": 1.0, "ahead": Dynasty.ahead_wave(d), "deck": _deck(), "hero": Dynasty.hero_arrived(d), "autoplay": d.autoplay,
		"ranks": m.ranks, "skills": m.skills, "research": m.research, "realm": d.realm, "heroId": d.hero, "heroDeeds": Heroes.known(d, d.hero), "kit": Meta.kit(m, d.hero, Heroes.rank_at(d.hero, Heroes.known(d, d.hero)), _deck()), "rebirths": m.rebirths, "bloodlines": m.bloodlines, "xpMult": d.bloodXp, "eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d), "omen": omen, "relics": d.omens.carry })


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
	J.erase_text(SIEGE_KEY)
	next_castle()
	flash("Reincarnated", words, Look.GOLD)
	save()


func erase() -> void:
	Dynasty.reset_dynasty()
	Cloud.forget()
	_news.clear()
	J.erase_text(SIEGE_KEY)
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
	_drop_drag()
	place = [Dynasty.castle_name(d), d.year]
	ended = Dynasty.end_siege(d, s, s.r.seed)
	var beaten: bool = ended.realmOpened != ""
	if d.sieges >= 1.0: for l in ["shop", "deck"]: Dynasty.learn(d, l)
	Dynasty.save_dynasty(d)
	J.erase_text(SIEGE_KEY)
	Cloud.played()
	_to_cloud()
	paused = false
	_told.clear()
	_hush()
	Sound.play("learn" if moved else "fallen")
	await get_tree().create_timer(0.3 if moved else 1.1).timeout
	_show_fall(beaten, moved)


func _show_fall(beaten: bool, moved := false) -> void:
	if ended.is_empty(): return
	sheet.page(false)
	var first_win: bool = beaten or ended.gemFor.has(Siege.REALM_BOSS[s.realm] + " (realm cleared)")  # the last realm opens no other
	sheet.head(Siege.REALM_BOSS[s.realm] + " is beaten" if first_win else "You move on" if moved else "The castle has fallen", 96)
	sheet._box.add_child(HomePage.prepare_button(d, castle.open))
	if ended.levelsGained:
		sheet.head("Level %s → %s" % [J.s(d.level - ended.levelsGained), J.s(d.level)], 90, Look.PAPER)
		sheet.say("%.2f× damage" % pow(Num.N.dmgPerLevel, ended.levelsGained), 40, Look.GREEN)
	sheet.totals([[J.s(ended.wave), "Best wave yet" if ended.newBest else "Wave", "call-wave"], ["+" + Look.short(ended.xp), "XP", "xp"], ["+" + Look.short(ended.embers), "Sparks", "embers"]] + ([["+" + J.s(ended.shards), "Shards", "shards"]] if ended.shards else []))
	if s.get("omen"): sheet._box.add_child(OmenPage.marks(d, s.omen, s.om.from, OmenPage.prize_page.bind(self)))
	if d.sieges == 1.0: sheet.say(Words.titled("tallow") + ", has seen the fires. He joins you at your next castle.", 40, Look.SEA)
	if beaten:
		var info := Words.realm(d.realm)
		sheet.say("%s is open: %s. Its cards are in Packs." % [info.name, info.tag] + (" %s, can now join you." % Words.titled("brask") if d.realm == 1.0 else ""), 40, Look.SEA)
	elif first_win and not ended.get("behind"): sheet.say("Every realm is cleared.", 40, Look.SEA)
	if ended.get("behind"): sheet.say("Both free realms are cleared. %s comes next, with the full game." % Words.realm(Dynasty.FREE_REALMS).name, 40, Look.SEA)
	if ended.packs: sheet.say("You win %s free packs." % J.s(ended.packs), 40, Look.GOLD)
	sheet._box.add_child(Look.button("Rekindle", next_castle, true))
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


func covered() -> bool:
	return front() != null


## The one place where questions open by themselves, the most urgent first. Each stays due until it is answered, so none is lost
## and none opens over another.
func _ask_next() -> void:
	if not _can_ask(): return
	if Cloud.waiting: return _show_cloud()
	if d.away: return _show_away()
	if _evolving >= 0:
		_show_evolve(_evolving)
		_evolving = -1
		return
	if field.dying() or Time.get_ticks_msec() <= _banner_until: return
	var n: int = s.sp.picks.size()
	if s.get("askOmen"): OmenPage.show(self)
	elif s.get("aheadTo", 1.0) > 1.0 and s.wave == 0.0: SkipPage.start(self)
	elif Imbue.waiting(s): SkipPage.show(self)
	elif n > _bonus_seen: _show_bonus()
	_bonus_seen = mini(_bonus_seen, n)


func _can_ask() -> bool:
	return not covered() and ended.is_empty() and _drag < 0.0


# ---------------- time ----------------
func held() -> bool:
	return paused or discarding or covered() or guide.holds() or not ended.is_empty()


func _process(real: float) -> void:
	real = minf(real, 0.25)
	Foil.tick(real)
	var slow := _drag >= 0.0
	if slow: _rate = minf(_rate, 1.0)
	_rate += ((Num.N.bulletTime if slow else float(speed)) - _rate) * minf(1.0, real * (10.0 if slow else 5.0))
	if discarding and Siege.over_hand(s) == 0.0: discarding = false  # a spoil can take the card that was too many
	var run := not held()
	field.running = run
	if run:
		_acc = minf(_acc + real * _rate, 0.8)
		while _acc >= Num.N.tick:
			Siege.step(s, Num.N.tick)
			_acc -= Num.N.tick
			if s.over: break
	var events: Array = s.fx.duplicate()
	s.fx.clear()
	for ev in events:
		if ev.e == "cleared" and field.dying(): _after.append(ev)
		else: _eat(ev)
	if s.over and not ended: finish_siege()
	field.tick(real * _rate if run else 0.0, real)
	if _after and not field.dying():
		for ev in _after: _eat(ev)
		_after.clear()
	_hud_t += real
	if _hud_t > 0.1:
		_hud_t = 0.0
		if not ended:
			Dynasty.note_cleared(d, Siege.cleared_wave(s), s.bossKills.has(Siege.REALM_BOSS[s.realm]))
			for m in Prizes.reach(d, s): flash(OmenPage.title(m), "Won under %s" % Omens.NAME[s.omen], Look.GOLD)
		refresh()
	if s.fort.hp < _fort: Sound.play("hurt")
	_fort = s.fort.hp
	Sound.music("hall" if castle.visible or ended else "boss" if s.enemies.any(func(e): return e.get("boss") and not e.dead and e.spawnAt <= s.t) else TUNE[s.realm])
	_tell_news(real)
	_tell_line(real)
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


func _eat(ev: Dictionary) -> void:
	field.eat(ev)
	if NOISE.has(ev.e): Sound.play(NOISE[ev.e])
	match ev.e:
		"say": flash(ev.title, ev.text)
		"trap": flash(ev.name, "Active for %s waves" % J.s(J.nn(J.g(J.at(s.back, ev.pad), "left"), 1.0)))
		"swell":
			hud.glow("aff")
			flash(Words.PERKS.Water.name + "!", "Every card in your hand costs 1 less")
		"blaze", "harvest":
			var perk: Dictionary = Words.PERKS.Fire if ev.e == "blaze" else Words.PERKS.Earth
			hud.glow("aff")
			flash(perk.name + "!", perk.what[0].to_upper() + perk.what.substr(1), perk.color)
		"snap":
			hud.glow("aff")
			flash("%s Affinity spent" % J.s(Frost.SNAP_EVERY), Words.SNAP.what[0].to_upper() + Words.SNAP.what.substr(1), Words.SNAP.color)
		"spend": hud.glow("aff")
		"stoke": flash("Stoke", "This card's effects are 3× stronger", Words.PERKS.Fire.color)
		"boss":
			var b: Dictionary = Siege.boss_at(s.realm, s.wave)
			flash(ev.name, ["A boss rises from the shallows", "A boss rises from the glass", "A boss breaks through the hedge", "A boss comes up from the mine"][s.realm] + (", Swift" if b.get("swift") else "") + (", Armoured" if b.get("armoured") else ""), Look.CORAL)
			Prefs.buzz(60)
		"cleared":
			Cloud.played()
			var gain := []
			if ev.xp >= 1.0: gain.append("+%s XP" % Look.short(ev.xp))
			if ev.sparks >= 1.0: gain.append("+%s Sparks" % Look.short(ev.sparks))
			Sound.play("boss-dead" if ev.boss else "cleared")
			flash("%s is dead" % ev.boss if ev.boss else "Wave %s cleared" % J.s(ev.wave), ", ".join(gain), Look.GOLD)
		"todeck": flash(ev.name, "Added to your deck")
		"hero":
			if ev.what == "home": speak(Words.titled(s.heroId), _hero().lines.home)
			elif ev.what == "rank":
				var p: Dictionary = _hero().skills[ev.n - 1]
				flash("%s: rank %d" % [_hero().name, ev.n], "New power: " + p.name, Look.GOLD)
				Sound.play("learn")


## Adds what was earned since the last look. A longer absence waits for Collect.
func _income() -> void:
	var had: float = d.away.embers if d.away else 0.0
	var a: Dictionary = Dynasty.accrue(d, J.now())
	if sheet.about == "away" and d.away and d.away.embers != had: _show_away()
	elif not d.away and a.mins >= 1.0 and a.embers >= 1.0: flash("Welcome back", "+%s Sparks, +%s XP" % [Look.short(a.embers), Look.short(a.xp)])


func _show_away() -> void:
	var away: Dictionary = d.away
	sheet.page(false)
	sheet.about = "away"
	sheet.head("While you were away")
	sheet.say(Parts.plural(snappedf(away.mins / 60.0, 0.1), "hour") if away.mins >= 60.0 else Parts.plural(roundf(away.mins), "minute"), 40, Look.DIM)
	sheet.totals([["+" + Look.short(away.embers), "Sparks", "embers"], ["+" + Look.short(away.xp), "XP", "xp"]])
	if away.research: sheet.say("Research finished: %s." % ", ".join(away.research), 38, Look.SEA)
	sheet._box.add_child(Look.button("Collect", _collect, true))


func _collect() -> void:
	Dynasty.collect_away(d)
	write()
	sheet.close()


## What was learned, researched or ranked up works at once in the siege being fought.
func study() -> void:
	if s and not ended: Siege.study(s, d.meta.skills, d.meta.research, d.meta.ranks, Deeds.chronicle_effects(d))


## Finishes research whose time is up. It works at once.
func check_research() -> void:
	study()
	for i in 2:
		var done = Meta.tick_research(d.meta, J.now())
		if done == null: continue
		if d.away: d.away.research.append(done)
		else: _news.append(["research", "%s is now level %s" % [done, J.s(Meta.lv(d.meta, done))]])
		study()
		Dynasty.save_dynasty(d)


## Deeds and missions reached in this siege, looked at whenever a wave is called.
func _check_deeds() -> void:
	for k in Deeds.check_deeds(d, s):
		var key: Dictionary = Deeds.parse_key(k)
		var x: Dictionary = Deeds.DEED[key.id]
		_news.append(["chronicle", "Secret deed: " + x.name if x.get("secret") else Deeds.tier_name(x, key.tier)])
	for m in Missions.check(d, s): _news.append(["chronicle", "Mission done: " + Missions.text(m)])
	Missions.refresh(d, s)


## One short line at a time, over the fortress wall.
func _tell_news(real: float) -> void:
	_news_t -= real
	if not _news or _news_t > 0.0 or held(): return
	var n: Array = _news.pop_front()
	_news_t = 3.0
	Look.clear(news)
	news.add_child(Parts.line([Look.icon(n[0], 46), Look.label(n[1], 38, Look.PAPER, Look.bold)]))
	news.size = Vector2.ZERO
	news.position = Vector2((size.x - news.get_combined_minimum_size().x) * 0.5, hud.dock_y() - 130.0)
	var tw := create_tween()
	tw.tween_property(news, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.2)
	tw.tween_property(news, "modulate:a", 0.0, 0.4)


# ---------------- what is on screen ----------------
func refresh() -> void:
	hud.view = { "over": not ended.is_empty(), "place": place if ended else [Dynasty.castle_name(d), d.year], "speed": speed, "paused": paused, "call": _call_view(), "waits": Castle.anything_waits(d) }
	hud.refresh()
	if not covered():  # what changes behind a page is seen once that closes
		moves.look(s)  # finds the cards that left where they still lie in the hand
		hand.set_cards(_hand_view())
	if field.chosen and (ended or discarding): _pick_hero(false)
	elif field.chosen: hero.show_hero(s)
	_ask_next()
	guide.refresh()


func _call_view() -> Dictionary:
	var boss := Siege.boss_alive(s)
	var out := { "kind": "go", "pulse": Siege.field_clear(s) and not s.over, "big": "", "early": false }
	if ended or s.over: return { "kind": "off", "early": false, "pulse": false, "big": "Fallen" }
	if boss: return { "kind": "off", "early": false, "pulse": false, "big": "Boss!" }
	var over := Siege.over_hand(s)
	if over > 0.0: return { "kind": "discard", "early": false, "pulse": false, "big": ("Tap %s" % Parts.plural(over, "card") if discarding else "Discard " + J.s(over)) }
	out.early = s.wave > 0.0 and not Siege.field_clear(s)
	var many := Siege.next_call_size(s)
	var w: float = s.wave + many
	if fmod(w, 10.0) == 0.0:
		out.kind = "boss"
		out.big = Siege.boss_at(s.realm, w).name
	elif many > 1.0: out.big = "Waves %s–%s" % [J.s(s.wave + 1.0), J.s(w)]
	else: out.big = "Wave " + J.s(w)
	return out


func _hand_view() -> Array:
	var at := {}  # when the same printed cost and type meet, the name decides, so the order never jumps
	for c in s.hand:
		var p = Siege.printed_cost(s, c)
		at[c.uid] = [Look.TYPE_ORDER.get(Cards.CARD[c.name].type, 9), float(p) if p is float or p is int else 99.0, c.name, c.uid]
	var list: Array = s.hand.duplicate()
	list.sort_custom(func(a, b): return at[a.uid] < at[b.uid])
	return list.map(_face)


func _face(c: Dictionary) -> Dictionary:
	var arm := Siege.arm_of(s, c.name)
	var out := { "uid": c.uid, "name": c.name, "cost": _cost(c), "look": _cost_look(c), "chips": Words.chips(s, c.name, -1.0, c), "imbued": c.has("imb"), "poor": not Siege.can_afford(s, c) and not discarding, "wait": "" }
	if arm: out.chips = out.chips.slice(0, 3)
	if discarding: out.mark = Color(Look.CORAL, 0.8)
	return out


func _cost(c: Dictionary) -> String:
	return "X" if Siege.is_x(c) else J.s(Siege.cost_of(s, c))


func _cost_look(c: Dictionary) -> String:
	if Siege.is_x(c): return ""
	var now := Siege.cost_of(s, c)
	var was: float = Siege.printed_cost(s, c)
	return "cheap" if now < was else ("dear" if now > was else "")


## A line across the map that fades by itself.
func flash(big: String, small: String, color := Look.PAPER) -> void:
	Look.clear(banner)
	for l in [[big, 92, color, Look.title], [small, 40, Look.PAPER, Look.bold]]:
		if not l[0]: continue
		var x := Look.label(l[0], l[1], l[2], l[3])
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		x.add_theme_constant_override("outline_size", 18)
		x.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.9))
		banner.add_child(x)
	banner.modulate.a = 0.0
	if banner.has_meta("tween"): banner.get_meta("tween").kill()
	var t := create_tween()
	banner.set_meta("tween", t)
	t.tween_property(banner, "modulate:a", 1.0, 0.15)
	t.tween_interval(1.5)
	t.tween_property(banner, "modulate:a", 0.0, 0.4)
	_banner_until = Time.get_ticks_msec() + 1700.0


# ---------------- what heroes say, and the tutorial ----------------
func speak(who: String, words: String) -> void:
	_told.append([who, words])


## One line at a time, over the map. It leaves by itself or at a tap, and waits while something else needs the player.
func _tell_line(real: float) -> void:
	if held() or guide.visible:
		line.visible = false
		return
	if _line_t <= 0.0:
		if _told.is_empty(): return
		var t: Array = _told.pop_front()
		_line_t = 3.0 + t[1].length() * 0.045
		Look.clear(line)
		var v := Parts.column(10)
		v.add_child(Look.label(t[0], 36, Look.GOLD, Look.bold))
		v.add_child(Look.rich(t[1], 38))
		line.add_child(v)
	_line_t -= real
	line.visible = _line_t > 0.0
	line.modulate.a = clampf(_line_t * 3.0, 0.0, 1.0)
	line.position = Vector2(Look.EDGE, 350)
	line.size = Vector2(size.x - Look.EDGE * 2, 0)


func _hush() -> void:
	_line_t = 0.0
	line.visible = false


func replay_lessons() -> void:
	paused = false
	guide.replay()
	flash("Tutorial on", "Each move is shown when the time comes")
	save()


func skip_lessons() -> void:
	var late := held_back()
	Dynasty.skip_lessons(d)
	Siege.shuffle_in(s, late)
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
			flash("Autoplay on" if d.autoplay else "Autoplay off", "Plays a card every %d seconds" % roundi(Num.N.autoplayEvery / s.eff.autoRate) if d.autoplay else "")
		"pause": paused = not paused
		"menu": castle.open()
		"missions": castle.open("book:missions")
		"bonus": _show_bonus()
		"dare":
			if Spoils.toggle_dare(s): flash("The Dare is on" if s.sp.dareOn else "The Dare is off", "Next wave, enemies have double health and one trait. Clear that wave to choose a spoil." if s.sp.dareOn else "")
			else: explain("Dare", ["Makes the next wave elite. Clear that wave to choose a spoil.", "You can Dare again at wave %s." % J.s(maxf(s.sp.dareNext, s.wave + 1.0))])
		"flask":
			var f: Dictionary = Spoils.FLASK[s.sp.flasks[int(arg)]]
			tip.page()
			tip.pic(Art.spoil("flask", f.id), 260)
			tip.head(f.name, 72)
			tip.say(Words.rules(f.text, 40), 40)
			tip.act(Look.button("Use", func(): Spoils.use_flask(s, float(arg)); tip.close(); save()))
		"relics":
			tip.page()
			tip.head("Relics", 72)
			for ids in Imbue.listed(s):
				var face: Variant = Art.spoil("relic", ids[0]) if ids.size() == 1 else SkipPage.together(ids, 150.0)
				tip.beside(face, "[b]%s[/b]\n%s" % [Imbue.relic_name(ids), "\n".join(ids.map(SkipPage.says))], 38)
		"deck": _show_list("Your deck", s.deck.map(func(c): return c.name))
		"pile": _show_list("Discard pile", s.discard.map(func(c): return c.name))
		"omen":
			explain(Omens.NAME[s.omen], [Omens.SAY[s.omen], Omens.ALWAYS] + ([Omens.next(s) + "."] if Omens.next(s) else []))
			if s.om.has("from"): tip.add(OmenPage.marks(d, s.omen, s.om.from, OmenPage.prize_page.bind(self)))
		"lasting": _show_card(arg, -1.0, s.lasting.map(func(l): return l.name))
		_: _explain_counter(what)
	refresh()


func _explain_counter(what: String) -> void:
	match what:
		"level":
			var p: Dictionary = Dynasty.level_preview(d, d.xp + (0.0 if ended else s.xp))
			var away: Dictionary = Dynasty.passive_rate(d)
			explain("Level " + J.s(d.level), ["Each level makes your turrets, Traps and spells stronger."] + (["[b]+%s[/b] earned so far, added when you start your next castle." % J.s(p.gain)] if p.gain else []) + ["This is the highest level until you reincarnate." if p.capped else "%s / %s XP to the next level." % [Look.short(p.into), Look.short(p.need)]]
				+ (["While you're away you earn %.1f XP and %.1f Sparks a minute, for up to %s hours." % [away.xp, away.embers, J.s(Meta.away_cap_h(d.meta))]] if away.embers > 0.0 else []))
		"sparks":
			var r: Dictionary = Dynasty.passive_rate(d)
			explain("%s Sparks" % Look.short(d.embers + s.embers), ["You get Sparks from enemies you kill. They buy card packs, ranks and research.", "You also earn %.1f Sparks a minute, even with the game closed." % r.embers])
		"mana": explain("%s / %s mana" % [J.s(s.mana), J.s(s.manaMax)], ["You spend mana to play cards. The number on a card is its cost.", ("%s: %s." % [Omens.NAME.payday, Omens.next(s)] if Omens.on(s, "payday") else "Each wave you call gives +%s mana." % J.s(Num.N.manaPerWave + s.eff.manaPerWave)) + " Discarding a card gives +%s." % J.s(Siege.salvage_mana(s)), "When your mana is full, you gain Affinity instead."])
		"health": explain("%s / %s health" % [Look.short(s.fort.hp), Look.short(s.fort.max)], ["Your fortress. The siege ends when its health reaches 0."] + (["[b]+%s[/b] Shield takes damage first." % Look.short(s.fort.shield)] if s.fort.shield > 0.0 else []))
		"next": explain("Next waves", ["What is special about the enemies of the next waves. The number after a trait is how many enemies have that trait.", "Orange means a Trap on the map or in your hand is strong against that trait.", "The border of the wave button fills as the waves on the road are beaten. A blue button calls the next wave early.", "Your best cleared wave: %s." % J.s(d.bestCleared)])
		"aff":
			var every := Siege.perk_every(s)
			var perk: Dictionary = Words.PERKS.get(s.affEl, Words.PERKS.Water)
			var el: String = s.affEl if s.affEl else "Water"
			var held := []
			if Frost.can_hold(s):
				s.hold = not s.get("hold")
				held = ["[b]Holding on.[/b] Nothing spends your Affinity. Tap your Affinity again to let cards spend." if s.hold else "[b]Cards may spend your Affinity.[/b] Tap your Affinity again to hold on."]
				if el == "Water": held.push_front("Every %s Affinity you spend: %s." % [J.s(Frost.SNAP_EVERY), Words.SNAP.what])
			explain("%s Affinity %s" % [el, J.s(s.aff)], ["Every %s %s Affinity: [b]%s[/b], %s." % [J.s(every), el, perk.name, perk.what], "The next %s comes in %s more." % [perk.name, J.s(every - fmod(Frost.earned(s), every))],
				"Spells deal +%d%% damage. Playing a card of another element resets the bonus to 0." % roundi(s.aff * Num.N.affDmg * 100.0)] + held)


func explain_wallet(what: String) -> void:
	if what == "shards": explain("%s Shards" % J.loc(floorf(d.meta.shards)), ["Shards rank your cards up.", "You get them from deeds and weekly missions, and from any copy of a card past the third."])
	else:
		var more := ["[b]+%s[/b] more when this siege ends." % Look.short(floorf(s.embers))] if not ended and s.embers >= 1.0 else []
		explain("%s Sparks" % J.loc(floorf(d.embers)), ["Sparks buy card packs, ranks and research. You earn them by killing enemies, from missions and while you're away."] + more)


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
		var i := Siege.open_pad(s, site)
		if i >= 0.0:
			flash("Pad opened", "On the path: for turrets and Traps" if Siege.on_path(s, i) else "Beside the path: for turrets and Monuments")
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
		field.sent()
		Sound.play("lift")
		refresh()
	else: _pick_hero(false)
	return true


func _pick_hero(on: bool) -> void:
	field.chosen = on
	field.picked = -1
	hand.visible = not on
	if on: Dynasty.learn(d, "hero")
	hero.show_hero(s if on else {})
	if on: Sound.play("tap")


func _explain_power(name_: String) -> void:
	for p in _hero().skills:
		if p.name != name_: continue
		tip.page()
		tip.head(p.name, 72)
		tip.say(Words.rules(p.text, 40), 40, Look.PAPER, keyword)
		if Heroes.rank(s) < p.rank: tip.say("Opens at rank %s" % J.s(p.rank), 36, Look.DIM)
	var with := Heroes.carried(s)
	if with.has(name_): _show_pad_card(with, with.find(name_))


func _call() -> void:
	if ended: return
	if Siege.over_hand(s) > 0.0:
		discarding = not discarding
		Sound.play("tap")
		return
	if Siege.call_wave(s):
		if s.hero.on and Dynasty.learn(d, "hero"): flash("Tap " + _hero().name, "Then tap the road to choose where to fight")
		_check_deeds()
		Prefs.buzz(20)
		Sound.play("wave")
		save()


func _on_card(uid: float) -> void:
	var i := _index(uid)
	if i < 0 or ended: return
	if discarding:
		Sound.play("discard")
		if Siege.salvage(s, i) and Siege.over_hand(s) == 0.0:
			discarding = false
			_call()
		refresh()
		return
	_show_card(s.hand[i].name, uid, hand.cards.map(func(c): return c.uid))


func _index(uid: float) -> int:
	for i in s.hand.size():
		if s.hand[i].uid == uid: return i
	return -1


func _on_pull(uid: float, at: Vector2) -> void:
	var i := _index(uid)
	if i < 0 or ended or discarding or covered():
		hand.cancel()
		return
	_drag = uid
	Sound.play("lift")
	field.picked = -1
	ghost.set_width(230)
	ghost.show_card(_face(s.hand[i]))
	ghost.visible = true
	_on_drag(at)


func _on_drag(at: Vector2) -> void:
	var i := _index(_drag)
	if i < 0: return _drop_drag()
	var name: String = s.hand[i].name
	var near := { "pad": -1, "site": -1 }
	var free := Siege.target_kind(name) == "none" or _finds_its_own(name)
	if not free: near = field.target(at, name)
	field.aim = { "name": name, "card": s.hand[i], "pad": near.pad, "site": near.site, "at": at }
	var over_map: bool = at.y < hud.dock_y()
	# over the map the card gets out of the way: small, above and beside the finger
	var small := 0.62 if over_map else 1.0
	ghost.scale = Vector2.ONE * small
	ghost.modulate.a = 0.85 if over_map else 1.0
	ghost.position = at - Vector2(ghost.size.x * 0.5, ghost.size.y * (1.12 if over_map else 0.7)) + (Vector2(0, -90) if over_map and free else Vector2.ZERO)


func _drop_drag() -> void:
	_drag = -1.0
	ghost.visible = false
	field.aim = {}
	hand.cancel()


func _on_drop(at: Vector2) -> void:
	var i := _index(_drag)
	_drop_drag()
	if i < 0 or ended or at.y >= hud.dock_y(): return
	var c: Dictionary = s.hand[i]
	if not Siege.can_afford(s, c):
		Sound.play("no")
		flash("Not enough mana", "Discard a card or call the next wave", Look.CORAL)
		return
	var ok := false
	if Siege.target_kind(c.name) == "none":
		var spot = field.spot(at)
		if spot == null: return
		var fx = Siege.fx_of(s, c.name)
		if fx.k == "spell" and (fx.get("choose") or fx.get("fuse")):
			_ask = { "uid": c.uid, "at": spot, "px": at, "parts": [] }
			_show_ask()
			return
		ok = Siege.play(s, i, -1.0, spot)
		if ok: moves.put_down(c.uid, at)
		if not ok: flash("You can't cast that now", _why_not(c), Look.CORAL)
	elif _finds_its_own(c.name):
		if field.spot(at) == null: return
		field.loose = at
		ok = Siege.play(s, i)
		if ok: Sound.play("equip")
		else: flash("Build a turret first", "", Look.CORAL)
	else:
		var near := field.target(at, c.name)
		var pad: float = near.pad
		if pad < 0.0 and near.site >= 0: pad = Siege.open_pad(s, near.site)
		if pad < 0.0: return
		ok = Siege.play(s, i, pad)
		if ok:
			field.landed(int(pad))
			Sound.play("equip" if Cards.CARD[c.name].type == "Equip" else "build")
			if Evo.ready(J.nn(s.slots[pad], s.back[pad])): _evolving = int(pad)
		else: flash("That can't go there", "", Look.CORAL)
	if ok:
		Prefs.buzz(15)
		save()
	refresh()


## An Equip under the Clumsy Smith: drop the card anywhere on the map.
func _finds_its_own(name: String) -> bool:
	return Omens.on(s, "smith") and Cards.CARD[name].type == "Equip"


func _why_not(c: Dictionary) -> String:
	return "Only once a wave" if Siege.once_used(s, c.name) else "Nothing to do right now"


func _on_closed() -> void:
	field.focus = []
	field.picked = -1
	_ask = {}


# ---------------- panels ----------------
## One card whole. `among` is what a swipe goes through: uids of the hand, or names of a list.
func _show_card(name: String, uid := -1.0, among := []) -> void:
	var i := _index(uid)
	var held := i >= 0
	var all := J.once(among) if among.has(uid if held else name) else [uid if held else name]
	var cost := func(at: int) -> String: return _cost(s.hand[_index(all[at])]) if held else J.s(Cards.CARD[all[at]].cost)
	var named := func(at: int) -> String: return s.hand[_index(all[at])].name if held else all[at]
	sheet.page(true, true, 0.8)
	CardFace.page(sheet, s, all, all.find(uid if held else name), named, cost, keyword, func(to: int): _show_card(named.call(to), all[to] if held else -1.0, all), func(at: int) -> Dictionary: return s.hand[_index(all[at])] if held else {})
	sheet.tags(Words.spoiled(s, name, s.hand[i] if held else {}), keyword)
	if i >= 0:
		if not Siege.can_afford(s, s.hand[i]): sheet.say("Not enough mana: this card costs %s ◆".replace("◆", Words.icons("◆", 38)) % _cost(s.hand[i]), 38, Look.CORAL)
		var gain := J.s(Siege.salvage_mana(s))
		sheet.act(Look.deal(["Discard for +" + gain, "@mana"], func():
			var at := _index(uid)
			sheet.close()
			if at >= 0 and Siege.salvage(s, at):
				Sound.play("discard")
				save()
			refresh()))


func _show_pad(i: int) -> void:
	field.picked = i
	var on: Dictionary = J.nn(s.slots[i], s.back[i])
	var name: String = on.card.name
	sheet.page(true, false, 0.35)
	sheet.head(("Imbued " if Imbue.on(on) != null else "") + name + (", level " + J.s(on.lvl) if on.lvl > 1.0 else ""), 72)
	var facts := []
	if s.slots[i] != null:
		var n = Siege.pad_numbers(s, i)
		facts = [[Look.short(n.dps), "damage a second", "damage"], [J.s(roundf(n.reach / Num.N.rangeUnit)), "range", "range"], ["%s / %s" % [Look.short(on.hp), Look.short(on.max)], "health", "health"]]
	elif Siege.trap_on(on): facts = [[Words.waves(on.left), "waves left", "timer"]]
	else: facts = [[J.s(Siege.waves_to_go(s, on)), "waves until active", "asleep"], [Words.waves(on.left), "waves active", "timer"]]
	sheet.totals(facts)
	sheet.say(Words.rules(Words.now_text(s, name, i, J.nn(Imbue.on(on), {})), 40), 40, Look.PAPER, keyword)
	if Imbue.on(on) != null: SkipPage.powers(sheet, s, Imbue.on(on), keyword)
	_pad_cards(on)
	if Evo.ready(on): sheet.act(Look.button("Evolve", _show_evolve.bind(i), true))
	else: sheet.say("Play another %s here for level %s." % [J.orr(on.card.get("sprout"), name), J.s(on.lvl + 1.0)], 34, Look.DIM)


## The cards that lie on this building, one pile for each name. A tap shows the card whole, and closing that comes back here.
func _pad_cards(on: Dictionary) -> void:
	var cards := []  # one of each kind, and how many
	var count := []
	for c in J.cat([[on.card], on.copies, J.nn(on.get("equips"), J.arr(on.get("gear")))]):
		var one := J.mix([{ "name": J.orr(c.get("sprout"), c.name) }, { "imb": c.imb, "fpow": c.fpow } if c.get("imb") else {}])
		if cards.has(one): count[cards.find(one)] += 1
		else:
			cards.append(one)
			count.append(1)
	var piles := HFlowContainer.new()
	piles.alignment = FlowContainer.ALIGNMENT_CENTER
	piles.add_theme_constant_override("h_separation", 48)
	piles.add_theme_constant_override("v_separation", 16)
	piles.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in cards.size(): piles.add_child(CardFace.pile(cards[i].name, J.s(Cards.CARD[cards[i].name].cost), Words.chips(s, cards[i].name, -1.0, cards[i]), count[i], _show_pad_card.bind(cards, i), 176.0, cards[i].has("imb")))
	sheet.add(piles)


## `cards` are names, or cards where a card may be imbued.
func _show_pad_card(cards: Array, at: int) -> void:
	var one := func(i: int) -> Dictionary: return cards[i] if cards[i] is Dictionary else { "name": cards[i] }
	tip.page(true, true, 0.8)
	CardFace.page(tip, s, cards, at, func(i: int) -> String: return one.call(i).name, func(i: int) -> String: return J.s(Cards.CARD[one.call(i).name].cost), keyword, func(to: int): _show_pad_card(cards, to), one)


## A building at level 3 takes one of two forms. "Later" leaves the choice on the map, under a gold arrow.
func _show_evolve(i: int) -> void:
	var on = J.nn(s.slots[i], s.back[i])
	if not Evo.ready(on): return
	var card: Dictionary = Cards.CARD[on.card.name]
	field.picked = i
	sheet.page(false, false, 0.45)
	sheet.head("%s evolves" % card.name)
	var forms := Evo.forms(card.name)
	for k in 2:
		sheet.offer(Art.card(card.name), forms[k].name, "", Words.rules(forms[k].say, 35), Evo.as_form(s, i, k, func(): return Words.chips(s, forms[k].name, i)), _evolve.bind(i, k), keyword)
	sheet.row([Look.button("Later", sheet.close)])


func _evolve(i: int, which: int) -> void:
	sheet.close()
	if Evo.evolve(s, i, which): save()
	refresh()


func _start_at(wave: float) -> void:
	s.aheadTo = 1.0
	Siege.skip_ahead(s, wave)
	sheet.close()
	save()
	refresh()


func _show_bonus() -> void:
	if s.sp.picks.is_empty(): return
	_bonus_seen = s.sp.picks.size()
	var p: Dictionary = s.sp.picks[0]
	sheet.page(false)
	sheet.head(p.label)
	if Dynasty.learn(d, "spoils"): sheet.say("Take one to keep until this castle falls.", 40)
	for oi in p.offers.size():
		var o: Dictionary = p.offers[oi]
		var take := func() -> void: _take(oi)
		var face := SpoilFace.of(s, o)
		match o.t:
			"card": sheet.offer(face, o.name, Words.type_line(s, o.name), Words.rules(Words.now_text(s, o.name), 35), [], take, keyword, false, ["Borrowed"])
			"temper": sheet.offer(face, o.name, "All your copies, 1.5× stronger", Words.rules(Words.now_text(s, o.name), 35), Words.tempers(s, o.name), take, keyword, false, ["Tempered"])
			"burn": sheet.offer(face, o.name if o.name else "A card you choose", "", "Take one copy out, so you draw your best cards more often.", [], take, keyword, false, ["Remove"])
			"heir":
				var h: Dictionary = Spoils.HEIR[o.id]
				sheet.offer(face, h.name, "", Words.rules(h.text, 35) + (" [color=#f0785a]%s[/color]" % h.down if h.get("down") else ""), [], take, keyword, false, ["Relic"])
			"flask":
				var f: Dictionary = Spoils.FLASK[o.id]
				sheet.offer(face, f.name, "", Words.rules(f.text, 35), [], take, keyword, false, ["Flask"])
	var shards := int(Spoils.worth(p))
	sheet.row([Look.button("Later", sheet.close), Look.deal(["Skip for +%d" % shards, "@shards"] if shards else ["Skip"], func(): _take(-1))])


func _take(oi: int, burn = null) -> void:
	var o = J.at(s.sp.picks[0].offers, oi)
	if o and o.t == "burn" and not o.name and not burn:
		_show_remove(oi)
		return
	Spoils.take_pick(s, 0.0, oi, burn)
	sheet.close()
	_bonus_seen = 0
	save()
	refresh()


## Every card of this siege, by where it is. The one tapped leaves at once.
func _show_remove(oi: int) -> void:
	sheet.page(true, false, 0.72, false)
	sheet.head("Remove a card", 76)
	for p in Spoils.places(s):
		if p[1].is_empty(): continue
		sheet._box.add_child(Look.label("%s (%d)" % [p[0], p[1].size()], 40, Look.GOLD, Look.bold))
		var many := {}
		for c in p[1]: many.get_or_add(c.name, []).append(c.uid)
		for n in _in_order(many.keys()):
			sheet.offer(SpoilFace.of(s, { "t": "card", "name": n }), n + (" ×%d" % many[n].size() if many[n].size() > 1 else ""), Words.type_line(s, n), "", [], func(): _take(oi, { "uid": many[n][0] }))
	sheet.act(Look.button("Back", _show_bonus))


## The hand's order: by type, cost and name.
func _in_order(list: Array) -> Array:
	list.sort_custom(func(a, b): return [Look.TYPE_ORDER.get(Cards.CARD[a].type, 9), str(Cards.CARD[a].cost), a] < [Look.TYPE_ORDER.get(Cards.CARD[b].type, 9), str(Cards.CARD[b].cost), b])
	return list


## Cards as a list to read and compare. A tap opens the card.
func _show_list(title: String, names: Array) -> void:
	sheet.page()
	sheet.head("%s (%d)" % [title, names.size()], 76)
	var many := {}
	for n in names: many[n] = many.get(n, 0) + 1
	var list := _in_order(many.keys())
	for n in list:
		var press := func() -> void:
			_show_card(n, -1.0, list)
		sheet.offer(Art.card(n), n + (" ×%d" % many[n] if many[n] > 1 else ""), Words.type_line(s, n), Words.icons(Words.now_text(s, n), 35), _with_cost(n), press, keyword, false, Words.spoiled(s, n))


## A card's number chips with its cost in front.
func _with_cost(name: String) -> Array:
	return [{ "icon": "mana", "t": J.s(Cards.CARD[name].cost) }] + Words.chips(s, name)


## A card that asks: choose one of its effects, or two cards to fuse. It is played, and paid for, only once that is settled.
func _show_ask() -> void:
	var i := _index(_ask.uid)
	if i < 0: return sheet.close()
	var c: Dictionary = s.hand[i]
	var fx: Dictionary = Siege.fx_of(s, c.name)
	var ask := _ask
	sheet.page(true, false, 0.5)
	_ask = ask
	sheet.head(c.name)
	if fx.get("choose"):
		for m in fx.choose.size():
			var mode: Dictionary = fx.choose[m]
			var r = Siege.try_pick(s, c.uid, { "mode": float(m) })
			var got = J.at(J.g(r, "got"), 0.0) if mode.get("seek") else null
			var text := "Take [b]%s[/b] from your deck." % got.name if got else "Your deck has none left."
			if mode.get("dmg"): text = "%s damage to each. %d %s Soaked now." % [Look.short(r.dmg), int(r.hits), "is" if r.hits == 1.0 else "are"] if r and r.hits else "No enemy is Soaked right now."
			sheet.offer(Art.card(got.name) if got else Art.icon("soak"), "Hit every Soaked enemy" if mode.get("dmg") else mode.label, "", text, [], func(): _play_ask({ "mode": float(m) }), Callable(), r == null)
	else:
		if not Siege.castable(s, c):
			sheet.say(_why_not(c) if Siege.once_used(s, c.name) else "You don't have two cards to fuse.", 40)
			return
		var parts: Array = ask.parts
		var open: Array = Siege.fuse_options(s, c, J.at(parts, 0.0))
		field.focus = open.filter(func(p): return p.has("pad")).map(func(p): return int(p.pad))
		sheet.say("Tap two cards to fuse. Cards on the map can be fused too.", 38, Look.DIM)
		var grid := HFlowContainer.new()
		grid.alignment = FlowContainer.ALIGNMENT_CENTER
		grid.add_theme_constant_override("h_separation", 26)
		grid.add_theme_constant_override("v_separation", 30)
		for p in parts + open:
			if p in parts and grid.get_child_count() >= parts.size(): continue
			var card: Dictionary = s.hand[p.hand] if p.has("hand") else J.nn(s.slots[p.pad], s.back[p.pad]).card
			var face := CardFace.small(card.name, _cost(card), Words.chips(s, card.name), 230)
			if p in parts: face.show_card(J.mix([face.data, { "mark": Look.SEA }]))
			if p.has("pad"): face.show_card(J.mix([face.data, { "wait": "On the map" }]))
			face.mouse_filter = MOUSE_FILTER_PASS
			face.gui_input.connect(func(ev):
				if not Look.let_go(ev): return
				if p in parts: parts.erase(p)
				else: ask.parts = parts.slice(0, 1) + [p]
				_show_ask.call_deferred())
			grid.add_child(face)
		sheet._box.add_child(grid)
		if parts.size() == 2:
			var r = Siege.try_pick(s, c.uid, { "parts": parts })
			var made = J.find(J.nn(J.g(r, "got"), []), func(x): return Cards.CARD.has(x.name) and Cards.CARD[x.name].get("fused"))
			if made: sheet.offer(Art.card(made.name), made.name, Cards.CARD[made.name].type, Words.rules(Words.now_text(s, made.name), 35), [{ "icon": "mana", "t": J.s(made.cost) }], func(): _play_ask({ "parts": parts }), keyword)
			sheet._box.add_child(Look.button("Fuse", func(): _play_ask({ "parts": parts }), true))
		else: sheet.act(Look.button("Pick the best pair", func():
			var best = Siege.auto_parts(s, c, fx)
			if best: ask.parts = best.map(func(x): return x.at)
			_show_ask()))


func _play_ask(pick: Dictionary) -> void:
	var i := _index(_ask.uid)
	var at = _ask.at
	var uid: float = _ask.uid
	var px: Vector2 = _ask.px
	sheet.close()
	if i >= 0 and Siege.play(s, i, -1.0, at, pick):
		moves.put_down(uid, px)
		save()
	refresh()
