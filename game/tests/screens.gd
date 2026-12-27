extends SceneTree
## Photographs every screen in the states a player meets, and lists each text on it. It needs a window, and it replaces the save,
## so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --path game --resolution 1179x2556 -s tests/screens.gd -- /tmp/screens [name...]
## Writes <name>.png per screen and texts.txt.

var play: Control
var to := "/tmp/screens"
var only := []
var texts := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args: to = args[0]
	only = Array(args.slice(1))
	DirAccess.make_dir_recursive_absolute(to)
	change_scene_to_file("res://play/play.tscn")
	_run()


func _run() -> void:
	for i in 3: await process_frame
	play = current_scene
	Prefs.v.calm = true
	Prefs.v.music = 0.0
	Prefs.v.sound = 0.0
	var c: Castle = play.castle
	await shot("battle-first")
	play.skip_lessons()
	await shot("battle-new")
	await fall("fall-first", 6.0)
	await castle("home-first", "home")
	rich()
	c.close()
	play.sheet.close()
	play.start_siege()
	battle(24.0)
	await shot("battle")
	play.hero.show_hero(play.s)
	play.hand.visible = false
	await shot("battle-hero")
	play.hero.show_hero({})
	play.hand.visible = true
	play._show_card(play.s.hand[0].name, play.s.hand[0].uid)
	await shot("battle-card", play.sheet)
	for i in play.s.slots.size():
		if play.s.slots[i] != null:
			play._show_pad(i)
			break
	await shot("battle-turret", play.sheet)
	play._on_hud("deck")
	await shot("battle-deck", play.sheet)
	play._on_hud("level")
	await shot("battle-explain", play.tip)
	play.tip.close()
	Spoils.offer_spoils(play.s, "boss", 10.0, "Skerrow")
	play._show_bonus()
	await shot("battle-bonus", play.sheet)
	play.s.sp.picks.clear()
	for id in Omens.ORDER: if only.is_empty() or "omen-" + id in only: await omen(id)
	play.d.sieges = 4.0
	play.d.omens = Prizes.fresh()
	Prizes.choose(play.d, "feet")
	play.d.omens.marks.feet = 2.0
	play.start_siege()
	OmenPage.show(play)
	await shot("omen-pick", play.sheet)
	play.d.omens.relics = ["coin", "spyglass", "barnacle", "drum", "tooth"]
	play.d.omens.carry = ["coin", "barnacle", "tooth"]
	OmenPage._choose(play, "feet")
	await shot("omen-pick-relics", play.sheet)
	OmenPage._look(play, "drum", "feet")
	await shot("omen-relic-page", play.tip)
	play.tip.close()
	play.d.omens.picks = [5.0]
	OmenPage.show(play)
	await shot("omen-relic", play.sheet)
	play.d.omens = Prizes.fresh()
	Prizes.choose(play.d, "feet")
	play.start_siege(false, "feet", false)
	await fall("fall-omen", 34.0 + play.s.om.from)
	play.d.omens = Prizes.fresh()
	play.sheet.close()
	await castle("home-battle", "home")
	c.pages.home.move_on(c)
	await shot("home-move-on", c.pop)
	c.pages.home.settings(c)
	await shot("settings", c.pop)
	c.pages.home._flashes(c)
	await shot("flashes", c.pop)
	c.pages.home._credits(c)
	await shot("credits", c.pop)
	c.pages.home._titles(c)
	await shot("titles", c.pop)
	play.s.bossKills.append(Siege.REALM_BOSS[play.s.realm])
	await fall("fall-boss", 100.0)
	play.d.meta.wonPacks = 0.0
	play.sheet.close()
	play.start_siege()
	await fall("fall", 31.0)
	await castle("home-fallen", "home")
	play.explain_hero("tallow")
	await shot("hero", play.tip)
	play.tip.close()
	await castle("deck", "deck")
	c.pages.deck.spread = true
	c.pages.deck.draw()
	await shot("deck-open")
	c.pages.deck.spread = false
	c.pages.deck.grid = true
	c.pages.deck.again()
	await shot("deck-all")
	c.pages.deck.grid = false
	c.pages.deck.again()
	c.pages.deck.summary()
	await shot("deck-summary", c.pop)
	c.show_card("Archer Loft")
	await shot("deck-card", c.pop)
	play.d.meta.freePack = false
	play.d.meta.wonPacks = 10.0
	await castle("packs-won", "packs:")
	await castle("pack-won", "packs:rising-tide")
	await castle("home-won", "home")
	play.d.meta.wonPacks = 0.0
	play.d.meta.freePack = true
	await castle("deck-hero", "deck:hero")
	await castle("hero-pack", "packs:pell")
	await castle("packs", "packs:")
	await castle("pack", "packs:rising-tide")
	c.pages.packs._open(c, 1, "rising-tide")
	await shot("pack-opened")
	c.pages.packs._open(c, 10, "rising-tide")
	await shot("packs-opened")
	await castle("skills", "lab:skills")
	await castle("research", "lab:research")
	c._scroll.scroll_vertical = 0
	c.pages.lab._reset(c, 100.0)
	await shot("skills-reset", c.pop)
	c.pages.lab._skill(c, Meta.TIERS[0].skills[1])
	await shot("skill", c.pop)
	c.pages.lab._project(c, "Masonry")
	await shot("project", c.pop)
	await castle("missions", "book:missions")
	await castle("deeds", "book:deeds")
	await castle("enemies", "book:foes")
	await castle("story", "book:story")
	play.explain_wallet("sparks")
	await shot("wallet", play.tip)
	play.tip.close()
	play.d.level = Meta.level_cap(play.d.meta)
	await castle("home-cap", "home")
	c.pages.home._rebirth(c)
	await shot("reincarnate", c.pop)
	c.close()
	play.sheet.close()
	play.start_siege()
	play.d.away = { "xp": 420.0, "embers": 310.0, "mins": 540.0, "research": ["Masonry"] }
	play.s.sp.picks.clear()
	play.sheet.close()
	play._income()
	await shot("away", play.sheet)
	var f := FileAccess.open(to + "/texts.txt", FileAccess.WRITE)
	f.store_string(texts)
	f.close()
	quit()


## A player who has seen everything: realm 3 open, most cards owned, things waiting everywhere.
func rich() -> void:
	var d: Dictionary = play.d
	var m: Dictionary = d.meta
	Dynasty.skip_lessons(d)
	m.realms = 3.0
	d.level = 24.0
	d.xp = 900.0
	d.sieges = 6.0
	d.best = 34.0
	d.bestCleared = 33.0
	d.realmBest = [34.0, 12.0]
	d.embers = 1300.0
	m.emberEarned = 4000.0
	m.shards = 40.0
	m.freePack = true
	var i := 0
	for x in Cards.cards_in(3.0):
		i += 1
		if i % 3 and not m.owned.has(x.name): m.owned[x.name] = 1.0 + i % 3
	m.skills["Steady Hand"] = 1.0
	Meta.buy_hero(m, "garrow")
	m.heroes = { "garrow": 3000.0, "tallow": 700.0 }
	Decks.open(d).hero = "garrow"
	Decks.open(d).kits = { "garrow": ["Caltrops", "Undermine", "Powder Pouch", "Sapper's Hook"] }
	Decks.touch(d)
	d.titles = ["Keeper of the Coast"]
	d.claims = 6.0
	for f in Deeds.FOES.slice(0, 5): d.led.life["k:" + f.id] = 120.0
	d.led.life["b:" + Deeds.FOES[0].id] = 1.0
	Deeds.check_deeds(d)
	d.led.life["b"] = 4.0
	Missions.refresh(d)
	for won in [d.missions.daily[0], d.missions.weekly[1]]: won.have = Missions.MISSION[won.id].n
	d.missions.daily[1].have = Missions.MISSION[d.missions.daily[1].id].n - 1.0
	d.missions.weekly[0].have = 7.0
	Missions.check(d)
	d.lastSeen = J.now()


## A siege in full swing: turrets on the pads, a few enemies on the road.
func battle(wave: float) -> void:
	var s: Dictionary = play.s
	s.wave = wave
	s.manaMax = 5.0
	for i in s.slots.size():
		s.mana = 99.0
		for h in s.hand.size():
			if Siege.play(s, h, float(i)): break
		if s.hand.size() < 4:
			for n in 3:
				if s.deck: s.hand.append(s.deck.pop_back())
	s.mana = 3.0
	s.affEl = "Water"
	s.aff = 7.0
	s.xp = 400.0
	s.embers = 60.0
	s.fort.hp = s.fort["max"] * 0.7
	s.queue.clear()
	s.fx.clear()
	play.paused = true
	s.sp.picks.clear()
	play.sheet.close()
	for y in [70.0, 52.0, 44.0, 20.0]:
		var e := Siege.mob(s, 5.0, s.t)
		e.id = 5000.0 + y
		e.y = y
		s.enemies.append(e)


## A battle under an Omen, at a moment that shows what it does.
func omen(id: String) -> void:
	play.start_siege(false, id, false)
	var s: Dictionary = play.s
	battle(14.0)
	s.sp.calls = 14.0
	Siege.refill_plans(s)
	if id in ["variety", "toy"]: for n in ["Archer Loft", "Archer Loft"]:
		s.hand.append(Siege.inst(s, n))
		s.mana = 9.0
		Siege.play(s, s.hand.size() - 1.0, 1.0)
	if id == "helping": for e in s.enemies.slice(-2): Siege.damage(s, e, 1e9)
	if id == "helping": s.t += 0.4
	if id == "feet": s.om.clock = 18.0
	if id == "giants":
		s.enemies.clear()
		for i in 7:
			var e := Siege.mob(s, 15.0, s.t)
			e.merge({ "id": 6000.0 + i, "y": 30.0 + 9.0 * i, "size": 0.65 if i % 3 else 1.5, "foe": "vae:mob" }, true)
			s.enemies.append(e)
	if id == "sneak":
		var e := Siege._big(s, 20.0, 0, Siege.boss_at(s.realm, 20.0))
		e.merge({ "id": 7000.0, "y": 50.0, "stroll": Siege.boss_at(s.realm, 20.0).name, "ox": 0.0, "atk": 0.0, "spawnAt": s.t }, true)
		s.enemies.append(e)
	if id in ["twins", "smith"]:
		Siege.clear_tower(s, 0.0)
		Siege.clear_fort(s, 0.0)
		Siege.clear_tower(s, 3.0)
		Siege.clear_fort(s, 3.0)
		var name := "Water Cannon" if id == "twins" else "Tide Lens"
		play.field.aim = { "name": name, "pad": 0 if id == "twins" else -1, "site": -1, "at": play.field.pad_px(0) }
	await shot("omen-" + id)
	play.field.aim = {}
	if id == "chairs":
		play._on_hud("omen")
		await shot("omen-page", play.tip)
		play.tip.close()


func fall(name: String, wave: float) -> void:
	play.sheet.close()
	play.castle.close()
	play.s.wave = wave
	play.s.xp = 900.0
	play.s.embers = 3.0
	play.finish_siege()
	await create_timer(1.6).timeout
	await shot(name, play.sheet)


func castle(name: String, where: String) -> void:
	play.castle.pop.close()
	play.castle.open(where)
	await shot(name, play.castle)


func shot(name: String, top: Node = null) -> void:
	if only and not name in only: return
	for i in 4: await process_frame
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [to, name])
	texts += "\n== %s ==\n" % name
	_read(top if top else play)
	print(name)


func _read(n: Node) -> void:
	if n is CanvasItem and not n.is_visible_in_tree(): return
	var words: String = n.text if n is Label or n is Button else n.get_parsed_text() if n is RichTextLabel else ""
	if words: texts += words.replace("\n", " / ") + "\n"
	for c in n.get_children(): _read(c)
