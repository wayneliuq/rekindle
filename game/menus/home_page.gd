class_name HomePage
extends RefCounted
## The castle: its name, what the player can do right now, each one tap away, the realm and hero for the next castle after a fall,
## and the way back to the battle.

const PAGES := "https://github.com/wayneliuq/rekindle/blob/main/docs/"  ## what anyone can read about the game

var part := ""


func enter(_c: Castle) -> void: pass


func tick(_c: Castle) -> void: pass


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
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_PASS
	gap.gui_input.connect(func(ev):
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed:
			var to := c.earned.leads(ev.position + gap.global_position)
			if to and Castle.tab_open(d, to.get_slice(":", 0)): c.go(to))
	box.add_child(gap)

	_now(c, box)
	_level(c, box)
	if play.ended:
		_next(c, box)
		c.foot.add_child(Look.button("Rekindle", func(): c.close(); play.next_castle(), true))
	else:
		var gain: float = Dynasty.level_preview(d, d.xp + play.s.xp).gain
		var move := Look.button("Next castle", move_on.bind(c))
		if gain: Parts.badge(move, "+%s %s" % [J.s(gain), "level" if gain == 1.0 else "levels"])
		move.custom_minimum_size.x = 330
		c.foot.add_child(Parts.line([move, Parts.grow(Look.button("Back to the battle", c.close, true))], 20))


## Leaving a castle for the next one: what it gives, in the numbers the next castle will have.
func move_on(c: Castle) -> void:
	var d := c.d
	var s: Dictionary = c.play.s
	var up: Dictionary = Dynasty.level_preview(d, d.xp + s.xp)
	var after := { "realm": d.realm, "level": d.level + up.gain, "lastFall": { J.k(d.realm): { "wave": s.wave, "level": s.level } }, "realmBest": d.realmBest.duplicate() }
	while after.realmBest.size() <= d.realm: after.realmBest.append(0.0)
	after.realmBest[d.realm] = maxf(after.realmBest[d.realm], s.wave)
	c.pop.page(true, false, 0.72, false)
	c.pop.head("Take your experience to the next castle", 72)
	c.pop.totals([["%s → %s" % [J.s(d.level), J.s(after.level)] if up.gain else J.s(d.level), "Level", "xp"],
		["+%s%%" % J.loc(roundf((pow(Num.N.dmgPerLevel, up.gain) - 1.0) * 100.0)), "Damage", "damage"],
		[J.s(Dynasty.ahead_wave(after)), "First wave", "call-wave"]])
	if not up.gain: c.pop.say("You have no new level yet. %s more XP gives you the next one." % Look.short(up.need - up.into), 38, Look.CORAL)
	c.pop.say("Everything on the map disappears, and so do your spoils. You keep your cards, Sparks, Shards and research.", 38, Look.DIM)
	c.pop.row([Look.button("Keep fighting", c.pop.close), Look.deal(["Move on"], func(): c.pop.close(); c.close(); c.play.finish_siege(true), true)])


## Your level and how far the next one is. A tap says more.
## What waits for the player now, most useful first. Nothing shows that can't be done at once.
static func waiting(c: Castle) -> Array:
	var d := c.d
	var m: Dictionary = d.meta
	var out := []
	var packs := Meta.free_packs(m)
	if Castle.tab_open(d, "packs") and packs: out.append(["spoils", "Free pack" if packs == 1.0 else "%s free packs" % J.s(packs), "Open", c.go.bind("packs:")])
	var free := Meta.points_free(m, d.level)
	if Castle.part_open(d, "skills") and free > 0.0: out.append(["skills", "1 skill point" if free == 1.0 else "%s skill points" % J.s(free), "Spend", c.go.bind("lab:skills")])
	if can_research(d): out.append(["research", "Research is idle", "Start", c.go.bind("lab:research")])
	var done := Missions.waiting(d)
	if done: out.append(["chronicle", "Mission done" if done.size() == 1 else "%d missions done" % done.size(), "Claim", func(): c.pages.book._claim_missions(c, done)])
	if d.claim: out.append(["chronicle", "Deed done" if d.claim.size() == 1 else "%d deeds done" % d.claim.size(), "Claim", func(): c.pages.book._claim(c, d.claim.duplicate())])
	if Castle.tab_open(d, "deck"):
		var up: Array = m.owned.keys().filter(func(n):
			var cost = Meta.rank_cost(n, Meta.rank_of(m, n) + 1.0)
			return cost != null and m.shards >= cost.shards and d.embers >= cost.embers)
		if up: out.append(["cards", "1 card" if up.size() == 1 else "%d cards" % up.size(), "Rank up", c.show_card.bind(up[0], up)])
	return out


## Is a research table free, with a project that can be paid for?
static func can_research(d: Dictionary) -> bool:
	var m: Dictionary = d.meta
	if not Castle.part_open(d, "research") or m.emberEarned < Meta.RESEARCH_UNLOCK or Meta.free_job_slot(m) == null: return false
	return Meta.projects_for(m).any(func(p): return Meta.research_price(m, p.name) <= d.embers and not LabPage._running(m, p.name))


func _now(c: Castle, box: VBoxContainer) -> void:
	var row: HBoxContainer
	for w in waiting(c).slice(0, 4):
		var b := Look.fill(Look.button("", w[3]), Color(Look.PANEL, 0.94), 24)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 128
		var h := Parts.line([Look.icon(w[0], 62), Parts.grow(Look.fit(Look.label(w[1], 40, Look.PAPER, Look.bold), 250.0)), Parts.pill([w[2]])], 16)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 22
		h.offset_right = -20
		b.add_child(h)
		if row == null or row.get_child_count() == 2:  # two to a row; an odd one gets the whole row
			row = Parts.line([], 20)
			box.add_child(row)
		row.add_child(b)


func _level(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var now: Dictionary = Dynasty.level_preview(d, d.xp + (0.0 if c.play.ended else c.play.s.xp))
	var b := Look.fill(Look.button("", c.play._explain_counter.bind("level")), Color(Look.PANEL, 0.94), 24)
	var h := Parts.line([Look.icon("xp", 54), Look.label("Level " + J.s(d.level), 46, Look.PAPER, Look.bold)], 20)
	if now.gain: h.add_child(Look.label("+" + J.s(now.gain), 46, Look.GREEN, Look.bold))
	h.add_child(Parts.middle(Parts.bar(1.0 if now.capped else now.into / now.need)))
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 28
	h.offset_right = -28
	b.add_child(h)
	if not Dynasty.can_reincarnate(d):
		box.add_child(b)
		return
	var again := Look.deal(["Reincarnate"], _rebirth.bind(c), true)
	Parts.badge(again, Parts.DOT)
	box.add_child(Parts.line([Parts.grow(b), again], 20))


## At the top of the screen when a castle falls: the way to everything that can be changed before the next one.
static func prepare_button(d: Dictionary, press: Callable) -> Button:
	var b := Look.button("Prepare your next castle", press)
	b.custom_minimum_size.y = 130
	b.add_theme_font_size_override("font_size", 48)
	if Castle.anything_waits(d): Parts.badge(b, Parts.DOT)
	return b


## The realm and the hero for the next castle.
func _next(c: Castle, box: VBoxContainer) -> void:
	var open: Array = Dynasty.heroes_open(c.d)
	var row := Parts.line([], 56)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	for h in J.data("heroes.json"): row.add_child(_hero(c, h.id, open.has(h.id), open.size() > 1))
	if open.size() == 1:  # no realm to choose yet
		box.add_child(row)
		return
	var v := Parts.column(24)
	_realms(c, v)
	v.add_child(row)
	box.add_child(Parts.plate(v))


func _realms(c: Castle, v: VBoxContainer) -> void:
	var d := c.d
	var realms := range(int(d.meta.realms)).map(func(r): return [str(r), Words.realm(r).name, "", ""])
	v.add_child(Parts.choices(realms, J.s(d.realm), func(r: String):
		if d.realm != r.to_float(): d.castleIx = 0.0
		d.realm = r.to_float()
		c.changed()))
	var info := Words.realm(d.realm)
	var words := Parts.note("[center]%s[/center]" % ("Enemies resist %s, bosses most of all" % info.resist.get_slice(" ", 0) if info.resist else "Enemies resist nothing"), 34)
	v.add_child(words)


## A hero's card. The first tap chooses the hero, the next one opens the card; a hero who has not come yet lies face down.
func _hero(c: Castle, id: String, here: bool, choose: bool) -> Control:
	var face := HeroCard.small(id, Heroes.rank_at(id, c.play.hero_deeds(id)), 330.0, not here)
	var on: bool = here and choose and c.d.hero == id
	if on: face.mark = Look.GOLD
	elif here and choose: face.modulate = Color(0.72, 0.72, 0.78)
	if here and id != "tallow" and Dynasty.learn(c.d, "hero:" + id) and not Prefs.v.calm: face.turn_up()
	return Parts.tile(face, func():
		if not here: c.play.explain(Words.titled(id), [Words.hero(id).unlock])
		elif choose and not on:
			c.d.hero = id
			c.changed()
		else: c.play.explain_hero(id, func(to: String): c.d.hero = to; c.changed()))


func _ask(c: Castle, title: String, words: String, yes: String, act: Callable, color := Look.GOLD) -> void:
	c.pop.page(true, false, 0.72, false)
	c.pop.head(title, 80, color)
	c.pop.say(words, 40)
	c.pop.row([Look.button("Not now", c.pop.close), Look.button(yes, func(): c.pop.close(); act.call())])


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
	var erase := Look.button("Erase everything", func(): _ask(c, "Erase everything?", "Your level, cards, Sparks, Shards, research and deeds are deleted for good.", "Erase", func(): c.close(); c.play.erase(), Look.CORAL))
	erase.add_theme_color_override("font_color", Look.CORAL)
	var first: bool = c.d.sieges == 0.0 and not Dynasty.LESSONS.all(func(l): return Dynasty.learned(c.d, l))
	var tutorial := Look.button("Skip tutorial", func(): c.pop.close(); c.play.skip_lessons(); c.renew(); c.refresh()) if first else Look.button("Replay tutorial", func(): c.close(); c.play.replay_lessons())
	c.pop.row([tutorial, Look.button("Credits", _credits.bind(c))])
	c.pop.row([Look.button("Privacy", OS.shell_open.bind(PAGES + "privacy.md")), Look.button("Support", OS.shell_open.bind(PAGES + "support.md"))])
	c.pop.act(erase)


## The licenses of the engine, of what is inside it, and of the fonts ask to be shown with the game.
func _credits(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Credits")
	c.pop.say("Rekindle's code is open source under the MIT license. Its art, music, story and name are reserved.", 36)
	var texts := [["Godot Engine", Engine.get_license_text()]]
	for f in [["Grenze Gotisch, a font", "grenze-gotisch"], ["Grenze, a font (changed as Rekindle Text)", "grenze"]]: texts.append([f[0], FileAccess.get_file_as_string("res://ui/fonts/OFL-%s.txt" % f[1])])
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


func _titles(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Title")
	for t in [""] + c.d.titles:
		c.pop.row([Look.button(t if t else "No title", func(): c.d.title = t; c.pop.close(); c.changed())])


# ---------------- reincarnation ----------------
func _rebirth(c: Castle) -> void:
	var d := c.d
	if d.lineOffer == null:
		d.lineOffer = Dynasty.offer_lines(d, J.u32(J.xor(J.now(), d.meta.rebirths * 2654435761.0)))
		c.play.save()
	var b: Dictionary = Dynasty.rebirth_boost(d)
	c.pop.page()
	c.pop.head("Reincarnate")
	c.pop.say("Start again from level 0 and keep these for good:", 38)
	c.pop.totals([[Look.short(b.dmg) + "×", "damage", "damage"], ["%.1f×" % b.hp, "health", "health"], ["%.1f×" % b.xp, "XP", "xp"]])
	c.pop.say("[b]Resets:[/b] your level, skills, income while away, castle order and this siege. Your level cap rises to %s.\n[b]Keeps:[/b] cards, ranks, Shards, Sparks, research, mutations and the Chronicle." % J.s(b.cap), 34, Look.DIM, Callable(), false)
	c.pop.head("Choose a mutation", 60)
	for name in d.lineOffer:
		var line: Dictionary = J.find(Dynasty.BLOODLINES, func(x): return x.name == name)
		c.pop.offer(null, name, "", Words.icons(line.boon, 35) + ("  [color=#f0785a]%s[/color]" % Words.icons(line.cost, 35) if line.get("cost") else ""), [], func(): c.close(); c.play.reborn(name))
	c.pop.act(Look.button("No mutation", func(): c.close(); c.play.reborn(null)))
