class_name HomePage
extends RefCounted
## The castle: where you are, what waits for you, and the way back to the battle.

var part := ""


func enter(_c: Castle) -> void: pass


func tick(_c: Castle) -> void: pass


func build(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var play := c.play
	var over: bool = not play.ended.is_empty()
	var where := Look.label(Dynasty.castle_name(d), 150, Look.PAPER, Look.title)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	where.add_theme_constant_override("outline_size", 22)
	where.add_theme_color_override("font_outline_color", Color(Look.INK, 0.85))
	box.add_child(where)
	var who := Look.label("%s%s · Year %s" % [d.house, " " + d.title if d.title else "", J.s(d.year)], 38, Look.PAPER, Look.bold)
	who.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(who)
	var gap := Control.new()
	gap.custom_minimum_size.y = 0.0 if over else maxf(20.0, c.size.y * 0.16 - 160.0)
	box.add_child(gap)

	if over:
		_next(c, box)
		_spend(c, box)
		_level(c, box)
		c.foot.add_child(Look.button("Rekindle", func(): c.close(); play.next_castle(), true))
	else:
		_level(c, box)
		_waiting(c, box)
		box.add_child(Look.button("Back to the battle", c.close, true))
		var move := _row("Move on", "End this siege, keep its XP and Sparks, and choose the next realm." if d.meta.realms > 1.0 else "End this siege and take its XP and Sparks to your next castle.", func(): _ask(c, "Move on?", "The siege of %s ends now. You keep the XP and Sparks it earned." % Dynasty.castle_name(d), "Move on", func(): c.close(); play.finish_siege()))
		box.add_child(move)
	if not Dynasty.LESSONS.all(func(l): return Dynasty.learned(d, l)):
		box.add_child(_row("Skip tutorial", "Unlock every feature now.", func(): play.skip_lessons(); c.renew(); c.refresh()))
	if d.titles: box.add_child(_row("Title", "Shown under your castle's name (current: %s)." % (d.title if d.title else "none"), func(): _titles(c)))
	box.add_child(_row("Settings", "Sound, music, vibration, motion, battery.", func(): settings(c)))
	box.add_child(Parts.plate(Parts.note("Early version. Realms 2 and 3, most enemies, the bosses, Traps and some card pictures are stand-ins.", 30)))


func _level(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var now: Dictionary = Dynasty.level_preview(d, d.xp + (0.0 if c.play.ended else c.play.s.xp))
	var v := Parts.column(16)
	var top := Parts.line([Look.icon("xp", 54), Look.label("Level " + J.s(d.level), 54, Look.PAPER, Look.bold)])
	if now.gain: top.add_child(Look.label("+%s at your next castle" % J.s(now.gain), 36, Look.GREEN, Look.bold))
	v.add_child(top)
	v.add_child(Parts.bar(1.0 if now.capped else now.into / now.need))
	v.add_child(Parts.note("You've reached the level cap (%s)." % J.s(Meta.level_cap(d.meta)) if now.capped else "%s / %s XP to the next level" % [Look.short(now.into), Look.short(now.need)]))
	var rate: Dictionary = Dynasty.passive_rate(d)
	var facts := Parts.line([], 40)
	for f in [["call-wave", "Best wave " + J.s(d.best)], ["house", Parts.plural(d.sieges, "castle") + " fallen"]]: facts.add_child(Parts.line([Look.icon(f[0], 42), Look.label(f[1], 36)], 10))
	v.add_child(facts)
	if rate.embers > 0.0: v.add_child(Parts.note("While you're away: +%s Sparks and +%s XP a minute, for up to %s hours." % [_per(rate.embers), _per(rate.xp), J.s(Meta.away_cap_h(d.meta))]))
	box.add_child(Parts.plate(v))


## At the top of the screen when a castle falls: the way to everything that can be changed before the next one.
static func prepare_button(d: Dictionary, press: Callable) -> Button:
	var b := Look.button("", press)
	b.custom_minimum_size.y = 170
	for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.BRONZE, 0.4), Look.GOLD, 4, 22, 26))
	var v := Parts.column(4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var can := ["realm", "hero"] if d.meta.realms > 1.0 else []
	for t in [["deck", "deck"], ["packs", "packs"], ["lab", "upgrades"]]:
		if Castle.tab_open(d, t[0]): can.append(t[1])
	var words := ", ".join(can)
	for l in [Look.label("Prepare your next castle", 50, Look.PAPER, Look.bold), Look.label(words.left(1).to_upper() + words.substr(1), 34, Look.PAPER)]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	b.add_child(v)
	var n := waiting(d).size()
	if n: Parts.badge(b, str(n))
	return b


## What was earned and where to spend it, with what waits there.
func _spend(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var m: Dictionary = d.meta
	var rows := []
	var ready: int = m.owned.keys().filter(func(name): return _can_rank(d, name)).size()
	if Castle.tab_open(d, "deck"): rows.append(["Deck", "Choose your 30 cards. " + ("%s can rank up." % Parts.plural(float(ready), "card") if ready else "Rank up cards with Shards."), "deck", ""])
	if Castle.tab_open(d, "packs"): rows.append(["Packs", "Your next pack is free." if m.freePack else "%s Sparks each (you have %s)." % [J.loc(Meta.pack_price(m)), J.loc(floorf(d.embers))], "packs", Castle.waits(d, "packs")])
	if Castle.part_open(d, "skills"): rows.append(["Skills", "%s to spend." % Parts.plural(Meta.points_free(m, d.level), "skill point"), "lab:skills", Castle.part_waits(d, "skills")])
	if Castle.part_open(d, "research"): rows.append(["Research", "Your first project is free." if Meta.first_project_free(m) else "Lasting upgrades for Sparks.", "lab:research", Castle.part_waits(d, "research")])
	if Castle.tab_open(d, "book") and d.claim: rows.append(["Deeds", "%s to claim." % Parts.plural(d.claim.size(), "deed"), "book:deeds", str(d.claim.size())])
	if Dynasty.can_reincarnate(d): rows.append(["Reincarnate", "You've reached the level cap (%s)." % J.s(Meta.level_cap(m)), "rebirth", "!"])
	for r in rows:
		var b := _row(r[0], r[1], func(): _rebirth(c) if r[2] == "rebirth" else c.go(r[2]))
		if r[3]: Parts.badge(b, r[3])
		box.add_child(b)


static func _can_rank(d: Dictionary, name: String) -> bool:
	var cost = Meta.rank_cost(name, Meta.rank_of(d.meta, name) + 1.0)
	return cost != null and d.meta.shards >= cost.shards and d.embers >= cost.embers


## The realm and the hero for the next castle.
func _next(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var v := Parts.column(16)
	v.add_child(Look.label("Your next castle", 44, Look.PAPER, Look.bold))
	if d.meta.realms > 1.0: _realms(c, v)
	if Dynasty.heroes_open(d).size() > 1:
		for id in Dynasty.heroes_open(d):  # one to a row: name and title need the width
			v.add_child(Parts.choices([[id, Words.titled(id), "", ""]], d.hero, func(h: String):
				d.hero = h
				c.changed()))
	else: v.add_child(Look.label(Words.titled(d.hero), 38, Look.GOLD, Look.bold))
	v.add_child(Parts.note(Words.hero(d.hero).role + ". " + Words.hero(d.hero).kit.Attack, 34))
	if Dynasty.heroes_open(d).size() == 1: v.add_child(Parts.note("%s joins when you beat Drownmother." % Words.titled("brask"), 32))
	box.add_child(Parts.plate(v))


func _realms(c: Castle, v: VBoxContainer) -> void:
	var d := c.d
	var realms := range(int(d.meta.realms)).map(func(r): return [str(r), Words.realm(r).name, "", ""])
	v.add_child(Parts.choices(realms, J.s(d.realm), func(r: String):
		if d.realm != r.to_float(): d.castleIx = 0.0
		d.realm = r.to_float()
		c.changed()))
	var info := Words.realm(d.realm)
	v.add_child(Parts.note(info.tag + ". " + ("Enemies here resist %s, bosses most of all." % info.resist.get_slice(" ", 0) if info.resist else "Enemies here resist nothing."), 34))


static func _per(n: float) -> String:
	return "%.1f" % n if n < 10.0 else Look.short(n)


## Everything worth a visit, as buttons that go there.
func _waiting(c: Castle, box: VBoxContainer) -> void:
	for w in waiting(c.d):
		var b := Look.deal(["@" + w[0], w[1]], func(): _rebirth(c) if w[2] == "rebirth" else c.go(w[2]), true, 42)
		box.add_child(b)


## [icon, words, where it leads], also used when a castle falls.
static func waiting(d: Dictionary) -> Array:
	var m: Dictionary = d.meta
	var out := []
	if Castle.waits(d, "packs"): out.append(["spoils", "Open your free pack", "packs"])
	var points := Castle.part_waits(d, "skills")
	if points: out.append(["skills", "Spend %s" % Parts.plural(float(points), "skill point"), "lab:skills"])
	if Castle.part_waits(d, "research"): out.append(["research", "Start your first project, free", "lab:research"])
	if Castle.tab_open(d, "book") and d.claim: out.append(["chronicle", "Claim %s" % Parts.plural(d.claim.size(), "deed"), "book:deeds"])
	if Dynasty.can_reincarnate(d): out.append(["rewind", "Reincarnate (level cap %s reached)" % J.s(Meta.level_cap(m)), "rebirth"])
	return out


func _row(name: String, what: String, press: Callable) -> Button:
	var b := Look.button("", press)
	b.custom_minimum_size.y = 140
	var v := Parts.column(2)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 30
	v.offset_right = -20
	v.add_child(Look.label(name, 42, Look.PAPER, Look.bold))
	b.add_child(v)
	if not what: return b
	var l := Look.label(what, 32, Look.DIM)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(l)
	return b


func _ask(c: Castle, title: String, words: String, yes: String, act: Callable, color := Look.GOLD) -> void:
	c.pop.page()
	c.pop.head(title, 80, color)
	c.pop.say(words, 40)
	c.pop.row([Look.button("Not now", c.pop.close), Look.button(yes, func(): c.pop.close(); act.call())])


func settings(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Settings")
	var box := c.pop._box
	var turn := func(key: String, to: Variant) -> void:
		Prefs.put(key, to)
		settings(c)
	for key in ["music", "sound"]:
		box.add_child(Look.label(key.capitalize(), 42, Look.PAPER, Look.bold))
		box.add_child(Parts.choices(range(4).map(func(i): return [str(i), Prefs.LEVELS[i], "", ""]), J.s(Prefs.v[key]), func(i: String): turn.call(key, i.to_float())))
	for it in [["buzz", "Vibration", "When you play a card, call a wave or meet a boss."], ["numbers", "Damage numbers", "Show the damage of each hit on the map."], ["calm", "Reduce motion", "No screen shake and no card flips."], ["saver", "Battery saver", "Draws 30 frames a second."]]:
		box.add_child(Parts.switch_(it[1], it[2], Prefs.v[it[0]], func(): turn.call(it[0], not Prefs.v[it[0]])))
	box.add_child(_row("Credits and licenses", "What Rekindle is made with.", func(): _credits(c)))
	box.add_child(_row("Erase everything", "Delete your save and start from nothing.", func(): _ask(c, "Erase everything?", "Your level, cards, Sparks, Shards, research and deeds are deleted for good.", "Erase", func(): c.close(); c.play.erase(), Look.CORAL)))
	c.pop.row([Look.button("Close", c.pop.close)])


## The licenses of the engine, of what is inside it, and of the fonts ask to be shown with the game.
func _credits(c: Castle) -> void:
	c.pop.page()
	c.pop.head("Credits")
	c.pop.say("Rekindle's code is open source under the MIT license. Its art, music, story and name are reserved.", 36)
	var texts := [["Godot Engine", Engine.get_license_text()]]
	for f in [["Grenze Gotisch, a font", "grenze-gotisch"], ["Rubik, a font", "rubik"]]: texts.append([f[0], FileAccess.get_file_as_string("res://ui/fonts/OFL-%s.txt" % f[1])])
	var parts := ""
	for it in Engine.get_copyright_info():
		parts += it.name + "\n"
		for p in it.parts: parts += "  © " + "\n  © ".join(p.copyright) + "\n  License: " + p.license + "\n"
	texts.append(["Inside Godot", parts])
	var all := Engine.get_license_info()
	texts.append(["Licenses inside Godot", "\n\n\n".join(all.keys().map(func(name): return name + "\n\n" + all[name].strip_edges()))])
	for t in texts:
		c.pop._box.add_child(_row(t[0], "", func():
			c.pop.page()
			c.pop.head(t[0], 60)
			c.pop.say(t[1].strip_edges().replace("[", "[lb]"), 28, Look.DIM, Callable(), false)
			c.pop.row([Look.button("Back", func(): _credits(c))])))
	c.pop.row([Look.button("Back", func(): settings(c))])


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
	c.pop.say("You've reached level %s, the level cap. Reincarnate to start again from level 0 with these bonuses, which you keep for good." % J.s(d.level), 38)
	c.pop.totals([[Look.short(b.dmg) + "×", "damage", "damage"], ["%.1f×" % b.hp, "fortress and hero health", "health"], ["%.1f×" % b.xp, "XP", "xp"]])
	c.pop.say("[b]Resets:[/b] your level, skills, income while away, castle order and this siege. Your level cap rises to %s.\n[b]Keeps:[/b] cards, ranks, Shards, Sparks, research, mutations and the Chronicle." % J.s(b.cap), 34, Look.DIM, Callable(), false)
	c.pop.head("Choose a mutation", 60)
	c.pop.say("You keep it for good.", 34, Look.DIM)
	for name in d.lineOffer:
		var line: Dictionary = J.find(Dynasty.BLOODLINES, func(x): return x.name == name)
		c.pop.offer(null, name, "", Words.icons(line.boon, 35) + ("  [color=#f0785a]%s[/color]" % line.cost if line.get("cost") else ""), [], func(): c.close(); c.play.reborn(name))
	c.pop.offer(null, "No mutation", "", "Reincarnate without a mutation.", [], func(): c.close(); c.play.reborn(null))
	c.pop.row([Look.button("Not yet", c.pop.close)])
