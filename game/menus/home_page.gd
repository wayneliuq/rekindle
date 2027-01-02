class_name HomePage
extends CastlePage
## The castle, where every siege ends: its name, what the last siege brought, what the player can do right now, each one tap away, the
## realm for the next castle, and the way on or back to the battle.

const PAGES := "https://github.com/wayneliuq/rekindle/blob/main/docs/"  ## what anyone can read about the game

var brought := Brought.new()
var _title: Control  ## the button with the title
var _level_row: Control


func build(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var play := c.play
	var where := Look.label(Dynasty.castle_name(d), 150, Look.PAPER, Look.title)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where.add_theme_constant_override("outline_size", 22)
	where.add_theme_color_override("font_outline_color", Color(Look.INK, 0.85))
	box.add_child(where)
	if d.titles:
		var b := Look.fill(Look.deal([d.title if d.title else "Choose a title", "▾"], _titles.bind(c), false, 38), Color(Look.INK, 0.6), 40)
		b.custom_minimum_size.y = 80
		b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		box.add_child(b)
		_title = b
	var news := brought.plate(c)
	if news: box.add_child(news)
	box.add_child(_hall(c))
	if Dynasty.can_reincarnate(d):
		box.add_child(_again(c))
		box.add_child(_hall(c))
	_now(c, box)
	var omen := OmenList.row(c)
	if omen: box.add_child(omen)
	_level_row = null
	if not Dynasty.can_reincarnate(d): _level(c, box)  # a full bar leads nowhere
	if not play.s.begun:
		box.add_child(_next(c))
		c.foot.add_child(Look.button("Rekindle", rekindle.bind(c), not Dynasty.can_reincarnate(d)))
	else:
		var gain: float = Dynasty.level_preview(d, d.xp + play.s.xp).gain
		var move := Look.button("Next castle", move_on.bind(c))
		if gain: Parts.badge(move, "+%s %s" % [J.s(gain), "level" if gain == 1.0 else "levels"])
		move.custom_minimum_size.x = 330
		c.foot.add_child(Parts.line([move, Parts.grow(Look.button("Back to the battle", c.close, true))], 20))


## A piece of the hall in sight. A tap on what stands or hangs there leads to where that was earned.
func _hall(c: Castle) -> Control:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_PASS
	gap.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			var to := c.earned.leads(ev.position + gap.global_position)
			if to and Castle.tab_open(c.d, to.get_slice(":", 0)): c.go(to))
	return gap


## Reincarnate, in the middle of the page: at the highest level nothing else brings the player further.
func _again(c: Castle) -> Button:
	var b := Look.button("Reincarnate", _rebirth.bind(c), true)
	b.custom_minimum_size = Vector2(680, 170)
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	b.add_theme_font_override("font", Look.title)
	b.add_theme_font_size_override("font_size", 84)
	Parts.badge(b, Parts.DOT)
	return b


## On to the castle that waits for its siege. At the highest level it brings no more levels, so that is asked first.
func rekindle(c: Castle) -> void:
	if Dynasty.can_reincarnate(c.d): _sure(c)
	else: c.close()


func _sure(c: Castle) -> void:
	c.pop.page(true, false, 0.72, false)
	c.pop.head("Are you sure?", 80)
	c.pop.say("Level %s is the highest for now. You can't gain levels until you reincarnate." % J.s(c.d.level), 40)
	c.pop.row([Look.button("Rekindle anyway", c.close), Look.deal(["Reincarnate"], _rebirth.bind(c), true)])


## Leaving a castle for the next one: what it gives, in the numbers the next castle will have.
func move_on(c: Castle) -> void:
	var d := c.d
	var s: Dictionary = c.play.s
	var after := Dynasty.after_siege(d, s)
	var gain: float = after.level - d.level
	var next_level: Dictionary = Dynasty.level_preview(after, after.xp)
	c.pop.page(true, false, 0.72, false)
	c.pop.head("Take your experience to the next castle", 72)
	c.pop.totals([["%s → %s" % [J.s(d.level), J.s(after.level)] if gain else J.s(d.level), "Level", "level"],
		["+%s%%" % J.loc(roundf((pow(Num.N.dmgPerLevel, gain) - 1.0) * 100.0)), "Damage", "damage"],
		[Flow.clock(Dynasty.ahead_part(after, "lived")), "Start time", "timer"]])
	if not gain: c.pop.say("You have no new level yet. %s more XP gives you the next one." % Look.short(next_level.need - next_level.into), 38, Look.CORAL)
	c.pop.say("Everything on the map disappears, and so do your spoils. You keep your cards, Sparks, Shards and research.", 38, Look.DIM)
	c.pop.row([Look.button("Keep fighting", c.pop.close), Look.deal(["Move on"], func(): c.pop.close(); c.close(); c.play.finish_siege(true), true)])


## What waits for the player now, most useful first. Nothing shows that can't be done at once.
static func waiting(c: Castle) -> Array:
	var d := c.d
	var m: Dictionary = d.meta
	var out := []
	var packs := Meta.free_packs(m)
	if Castle.tab_open(d, "packs") and packs: out.append(["spoils", "Free pack" if packs == 1.0 else "%s free packs" % J.s(packs), "Open", c.go.bind("packs:")])
	var free := Meta.points_free(m, d.level)
	if Castle.part_open(d, "skills") and free > 0.0: out.append(["skills", Parts.plural(free, "skill point"), "Spend", c.go.bind("lab:skills")])
	if can_research(d): out.append(["research", "Research is idle", "Start", c.go.bind("lab:research")])
	var done := Missions.waiting(d)
	if done:
		var words := "Mission done" if done.size() == 1 else "%d missions done" % done.size()
		out.append(["chronicle", words, "Claim", func(): c.pages.book._claim_missions(c, done)])
	var deeds := Deeds.waiting(d)
	if deeds: out.append(["chronicle", "Deed done" if deeds.size() == 1 else "%d deeds done" % deeds.size(), "Claim", func(): c.pages.book._claim(c, deeds)])
	if Castle.tab_open(d, "deck"):
		var up: Array = m.owned.keys().filter(func(n):
			var cost = Meta.rank_cost(n, Meta.rank_of(m, n) + 1.0)
			return cost != null and m.shards >= cost.shards and d.embers >= cost.embers)
		if up: out.append(["cards", "1 card" if up.size() == 1 else "%d cards" % up.size(), "Rank up", c.show_card.bind(up[0], up)])
	return out


## Is no project running, and is there one that can be paid for?
static func can_research(d: Dictionary) -> bool:
	var m: Dictionary = d.meta
	if not Castle.part_open(d, "research") or m.emberEarned < Meta.RESEARCH_UNLOCK or m.job != null: return false
	return Meta.projects_for(m).any(func(p): return Meta.research_price(m, p.name) <= d.embers)


func _now(c: Castle, box: VBoxContainer) -> void:
	_pairs(waiting(c), Color(Look.PANEL, 0.94), box)


## Buttons two to a row: each an icon or a picture, words, a pill or "", and what a tap does.
func _pairs(list: Array, fill: Color, box: VBoxContainer) -> void:
	var row: HBoxContainer = null
	for w in list:
		var b := Look.fill(Look.button("", w[3]), fill, 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 116
		var sign_: Texture2D = w[0] if w[0] is Texture2D else Art.icon(w[0])
		var seen := Look.picture(sign_, Vector2(70, 92) if w[0] is Texture2D else Vector2(62, 62))
		var h := Parts.line([seen, Parts.grow(Look.fit(Look.label(w[1], 40, Look.PAPER, Look.bold), 250.0 if w[2] else 350.0))], 16)
		if w[2]: h.add_child(Parts.pill([w[2]]))
		Parts.inside(b, h, 22, 20)
		if row == null or row.get_child_count() == 2:  # two to a row; an odd one gets the whole row
			row = Parts.line([], 20)
			box.add_child(row)
		row.add_child(b)


## Your level and how far the next one is. A tap says more.
func _level(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var now: Dictionary = Dynasty.level_preview(d, d.xp + c.play.s.xp)
	var b := Look.fill(Look.button("", c.play._explain_counter.bind("level")), Color(Look.PANEL, 0.94), 24)
	var h := Parts.line([Look.icon("level", 54), Look.label(J.s(d.level), 46, Look.PAPER, Look.bold)], 20)
	if now.gain: h.add_child(Look.label("+" + J.s(now.gain), 46, Look.GREEN, Look.bold))
	h.add_child(Parts.middle(Parts.bar(1.0 if now.capped else now.into / now.need)))
	Parts.inside(b, h, 28)
	box.add_child(b)
	_level_row = b


## Where on the screen XP is kept.
func level_row(c: Castle) -> Control:
	return _level_row if c.tab == "home" and is_instance_valid(_level_row) else c.tab_button("home")


## All there is to choose before the siege is called: the realm, the deck, the hero, the Omen, where the siege starts, and a first spoil.
func _next(c: Castle) -> Control:
	var v := Parts.column(20)
	if c.d.meta.realms > 1.0 or UnlockPage.shows(c.d): _realms(c, v)
	_pairs(_choices(c), Color(Look.SLATE, 0.6), v)
	return Parts.plate(v)


func _choices(c: Castle) -> Array:
	var d := c.d
	var play := c.play
	var s: Dictionary = play.s
	var out := []
	if Castle.tab_open(d, "deck"):
		out.append(["cards", Decks.open(d).name, "", c.go.bind("deck:")])
		if Dynasty.hero_arrived(d): out.append([HeroCard.portrait(d.hero), Words.hero(d.hero).name, "", c.go.bind("deck:hero")])
	if Prizes.due(d):
		var omen: String = Omens.NAME[s.omen] if s.omen else "Omen" if s.get("askOmen", false) else "No Omen"
		out.append(["omen-" + (s.omen if s.omen else "slate"), omen, "Choose" if s.get("askOmen", false) else "", play.ask_from_castle.bind("omen")])
	if Dynasty.ahead_wave(d) > 1.0:
		var later: bool = s.aheadTo > 1.0
		out.append(["timer", "Start time" if later else "Start at " + Flow.clock(s.lived0), "Choose" if later or Imbue.waiting(s) else "",
			play.ask_from_castle.bind("start")])
	if s.sp.picks: out.append(["spoils", "First spoil", "Choose", play.ask_from_castle.bind("spoil")])
	return out


func _realms(c: Castle, v: VBoxContainer) -> void:
	var d := c.d
	var realms := range(int(d.meta.realms)).map(func(r): return [str(r), Words.realm(r).name, "", ""])
	if UnlockPage.shows(d): realms.append(["more", Words.realm(d.meta.realms).name, "lock", ""])
	v.add_child(Parts.choices(realms, J.s(d.realm), func(r: String):
		if r == "more":
			UnlockPage.open(c.play)
			return
		if d.realm != r.to_float(): d.castleIx = 0.0
		d.realm = r.to_float()
		c.changed()))


func settings(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Settings")
	var box := c.pop._box
	for it in [["music", "Music"], ["sound", "Sound"]]:
		var s := Slide.new(Prefs.v[it[0]], Prefs.LEVELS.size() - 1.0)
		s.moved.connect(func(to: float): Prefs.put(it[0], to))
		box.add_child(Parts.line([Parts.grow(Parts.middle(Look.label(it[1], 42, Look.PAPER, Look.bold))), s]))
	for it in [["buzz", "Vibration"], ["numbers", "Damage numbers"], ["calm", "Reduce motion"], ["saver", "Battery saver"]]:
		box.add_child(Parts.switch_(it[1], Prefs.v[it[0]], func(): Prefs.put(it[0], not Prefs.v[it[0]]); settings(c)))
	if Cloud.on: c.pop.say("Your castle is saved to iCloud when this device is signed in.", 32, Look.DIM)
	var gone := "Your level, cards, Sparks, Shards, research and deeds are deleted for good, on this device and in iCloud."
	var erase := Look.button("Erase everything", func():
		Parts.ask(c.pop, "Erase everything?", gone, "Erase", func(): c.close(); c.play.erase(), 80, Look.CORAL))
	erase.add_theme_color_override("font_color", Look.CORAL)
	var first: bool = c.d.sieges == 0.0 and not Dynasty.LESSONS.all(func(l): return Dynasty.learned(c.d, l))
	var skip := func(): c.pop.close(); c.play.skip_lessons(); c.renew(); c.refresh()
	var replay := func():
		c.play.replay_lessons()
		c.pop.close()
		if c.play.home: rekindle(c)
		else: c.close()
	var row := [Look.button("Skip tutorial", skip) if first else Look.button("Replay tutorial", replay), Look.button("Credits", _credits.bind(c))]
	if UnlockPage.sold(): row.append(Look.button("Full game", func(): c.pop.close(); UnlockPage.open(c.play)))
	c.pop.row(row)
	c.pop.row([Look.button("Privacy", OS.shell_open.bind(PAGES + "privacy.md")), Look.button("Support", OS.shell_open.bind(PAGES + "support.md")),
		Look.button("Flashing lights", _flashes.bind(c))])
	if not Tester.on: c.pop.act(erase)  # that would also be the castle being tested; the tester menu starts over


## France asks for these words with every video game, and they are good to have anywhere.
func _flashes(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Flashing lights")
	c.pop.say("Rekindle has flashing lights. Flashing lights cause seizures in a small number of people, even in people who never had one.", 38)
	c.pop.say("Stop playing and see a doctor if you feel dizzy, your sight changes or your muscles twitch.", 38)
	c.pop.say("Reduce motion makes the flash of each hit 75% weaker.", 38)
	c.pop.act(Look.button("Back", settings.bind(c)))


## The licenses of the engine, of what is inside it, and of the fonts ask to be shown with the game.
func _credits(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Credits")
	c.pop.say("Rekindle's code is open source under the MIT license. Its art, music, story and name are reserved.", 36)
	var texts := [["Godot Engine", Engine.get_license_text()]]
	for f in [["Grenze Gotisch, a font (changed as Rekindle Title)", "grenze-gotisch"], ["Grenze, a font (changed as Rekindle Text)", "grenze"]]:
		texts.append([f[0], FileAccess.get_file_as_string("res://ui/fonts/OFL-%s.txt" % f[1])])
	var parts := ""
	for it in Engine.get_copyright_info():
		parts += it.name + "\n"
		for p in it.parts: parts += "  © " + "\n  © ".join(p.copyright) + "\n  License: " + p.license + "\n"
	texts.append(["Inside Godot", parts])
	var all := Engine.get_license_info()
	texts.append(["Licenses inside Godot", "\n\n\n".join(all.keys().map(func(name): return name + "\n\n" + all[name].strip_edges()))])
	for t in texts:
		c.pop._box.add_child(Look.button(t[0], func():
			c.pop.page(true, false, 0.72, false)
			c.pop.head(t[0], 60)
			c.pop.say(t[1].strip_edges().replace("[", "[lb]"), 28, Look.DIM, Callable(), false)
			c.pop.act(Look.button("Back", _credits.bind(c)))))


## Where on the screen the titles are kept.
func titles(c: Castle) -> Control:
	return _title if c.tab == "home" and is_instance_valid(_title) else c.tab_button("home")


func _titles(c: Castle) -> void:
	c.pop.page()
	c.pop.bubble()
	for t in [""] + c.d.titles:
		c.pop.row([Look.button(t if t else "No title", func(): c.d.title = t; c.pop.close(); c.changed())])


# ---------------- reincarnation ----------------
func _rebirth(c: Castle) -> void:
	var d := c.d
	if d.lineOffer == null:
		d.lineOffer = Dynasty.offer_lines(d, J.u32(J.xor(J.now(), d.meta.rebirths * 2654435761.0)))
		c.play.save()
	var after := Dynasty.after_siege(d, c.play.s) if c.play.s.begun else d.duplicate(true)
	Dynasty.settle(after)
	var b: Dictionary = Dynasty.rebirth_boost(after)
	c.pop.page()
	c.pop.head("Reincarnate")
	c.pop.say("Start again from level 0 and keep these for good:", 38)
	c.pop.totals([[Look.short(b.dmg) + "×", "damage", "damage"], ["%.1f×" % b.hp, "health", "health"], ["%.1f×" % b.xp, "XP", "xp"]])
	var resets := "[b]Resets:[/b] your level, skills, income while away, castle order and this siege. Your level cap rises to %s." % J.s(b.cap)
	var keeps := "[b]Keeps:[/b] cards, ranks, Shards, Sparks, research, mutations and the Chronicle."
	c.pop.say(resets + "\n" + keeps, 34, Look.DIM, Callable(), false)
	c.pop.head("Choose a mutation", 60)
	for name in d.lineOffer:
		var line: Dictionary = J.find(Dynasty.BLOODLINES, func(x): return x.name == name)
		var cost: String = "  [color=#f0785a]%s[/color]" % Words.icons(line.cost, 35) if line.get("cost") else ""
		c.pop.offer(null, name, "", Words.icons(line.boon, 35) + cost, [], _begin_life.bind(c, name))
	c.pop.act(Look.button("No mutation", func(): _begin_life(c, null)))


func _begin_life(c: Castle, mutation: Variant) -> void:
	c.close()
	Dynasty.settle(c.d, c.play.s if c.play.s.begun else null)
	c.play.reborn(mutation)
