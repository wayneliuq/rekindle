class_name CounterPage
## What the counters around the map say when they are tapped. `play` is play.gd.

static func show(play: Control, what: String) -> void:
	var s: Dictionary = play.s
	match what:
		"level": _level(play)
		"sparks": play.explain("%s Sparks" % Look.short(play.d.embers + s.embers), [
			"You get Sparks from enemies you kill. They buy card packs, ranks and research.",
			"You also earn %.1f Sparks a minute, even with the game closed." % Dynasty.passive_rate(play.d).embers])
		"mana": play.explain("%s / %s mana" % [J.s(s.mana), J.s(s.manaMax)], ["You spend mana to play cards. The number on a card is its cost.",
			("%s: %s." % [Omens.NAME.payday, Omens.next(s)] if Omens.on(s, "payday")
				else "A crystal fills every %s seconds." % J.s(snappedf(Flow.crystal_s(s), 0.1)))
				+ " Discarding a card gives +%s." % J.s(CardPlay.salvage_mana(s)),
			"When all your crystals are full, you gain Affinity instead. There is room for one more about every 3 minutes, up to %s." % J.s(Num.N.manaCap)])
		"health": play.explain("%s / %s health" % [Look.short(s.fort.hp), Look.short(s.fort.max)], ["Your fortress. The siege ends when its health reaches 0."]
			+ (["[b]+%s[/b] Shield takes damage first." % Look.short(s.fort.shield)] if s.fort.shield > 0.0 else []))
		"danger": play.explain("Danger %s" % J.s(maxf(1.0, s.danger)), [
			"How strong enemies are. Danger rises with the enemies you beat, not with time. A boss comes every 10 Danger.",
			RealmPage.goal(play) + "." if RealmPage.goal(play) else "The siege goes on for as long as your fortress stands.",
			"%s at Danger %s." % [Lane.boss_at(s.realm, s.bossAt).name, J.s(s.bossAt)],
			"On the right is what is special about the enemies that come next. Orange means a Trap on the map or in your hand is strong against that.",
			"An enemy that gets through the gate takes %d%% of its health, a boss %d%%." % [roundi(Num.N.leak * 100.0), roundi(Num.N.leakBoss * 100.0)],
			"Your highest Danger: %s." % J.s(play.d.bestCleared)])
		"aff": _affinity(play)
		"dare": play.explain("Dare", ["Makes the next group of enemies elite. Beat them all to choose a spoil.",
			"You can Dare again after %s more." % Parts.plural(maxf(1.0, s.sp.dareNext - s.band), "group")])
		"omen":
			var next: String = Omens.next(s)
			play.explain(Omens.NAME[s.omen], [Omens.SAY[s.omen], Omens.ALWAYS] + ([next + "."] if next else []))
			if s.om.has("from"): play.tip.add(OmenPage.marks(play.d, s.omen, s.om.from, OmenPage.prize_page.bind(play)))
		"relics": _relics(play)
		"deck": PilePage.show(play, "deck")
		"spent": list(play, "Spent", s.ash, false, "Out of this siege. They are back for the next one.")
		"sight": list(play, "Next cards", Piles.peek(s, Hud.SIGHT), true)
		"fresh": _fresh(play)


static func _level(play: Control) -> void:
	var d: Dictionary = play.d
	var p: Dictionary = Dynasty.level_preview(d, d.xp + (0.0 if play.ended else play.s.xp))
	var away: Dictionary = Dynasty.passive_rate(d)
	var lines := ["Each level makes your turrets, Traps and spells stronger."]
	if p.gain: lines.append("[b]+%s[/b] earned so far, added when you start your next castle." % J.s(p.gain))
	lines.append("This is the highest level until you reincarnate." if p.capped else "%s / %s XP to the next level." % [Look.short(p.into), Look.short(p.need)])
	if away.embers > 0.0: lines.append("While you're away you earn %.1f XP and %.1f Sparks a minute, for up to %s hours." % [away.xp, away.embers,
		J.s(Meta.away_cap_h(d.meta))])
	play.explain("Level " + J.s(d.level), lines)


static func _affinity(play: Control) -> void:
	var s: Dictionary = play.s
	var every := Mana.perk_every(s)
	var el: String = s.affEl if s.affEl else "Water"
	var perk: Dictionary = Words.PERKS.get(el, Words.PERKS.Water)
	var lines := ["Every %s %s Affinity: [b]%s[/b], %s." % [J.s(every), el, perk.name, perk.what],
		"The next %s comes in %s more." % [perk.name, J.s(every - fmod(Frost.earned(s), every))],
		"Spells deal +%d%% damage. Playing a card of another element resets the bonus to 0." % roundi(s.aff * Num.N.affDmg * 100.0)]
	if Frost.can_hold(s):
		if el == "Water": lines.append("Every %s Affinity you spend: %s." % [J.s(Frost.SNAP_EVERY), Words.SNAP.what])
		lines.append("[b]Holding on.[/b] Nothing spends your Affinity. Tap your Affinity again to let cards spend." if s.get("hold")
			else "[b]Cards may spend your Affinity.[/b] Tap your Affinity again to hold on.")
	play.explain("%s Affinity %s" % [el, J.s(s.aff)], lines)


static func _relics(play: Control) -> void:
	play.tip.page()
	play.tip.head("Relics", 72)
	for ids in Imbue.listed(play.s):
		var face: Variant = null
		if ids.size() == 1: face = Art.spoil("relic", ids[0])
		else: face = SkipPage.together(ids, 150.0)
		play.tip.beside(face, "[b]%s[/b]\n%s" % [Imbue.relic_name(ids), "\n".join(ids.map(func(id): return Words.relic(id)))], 38)


static func flask(play: Control, at: int) -> void:
	var f: Dictionary = Spoils.FLASK[play.s.sp.flasks[at]]
	play.tip.page()
	play.tip.pic(Art.spoil("flask", f.id), 260)
	play.tip.head(f.name, 72)
	play.tip.say(Words.rules(f.text, 40), 40)
	play.tip.act(Look.button("Use", func():
		Spoils.use_flask(play.s, float(at))
		play.tip.close()
		play.save()))


## Fresh Orders: what the power does, and the button to use it.
static func _fresh(play: Control) -> void:
	play.explain("Fresh Orders", [Meta.SKILL["Fresh Orders"].text])
	if Hud.fresh_ready(play.s): play.tip.act(Look.button("Use", func():
		CardPlay.fresh_orders(play.s)
		play.tip.close()
		play.save()
		play.refresh()))
	elif play.s.freshWave == play.s.wave: play.tip.say("Ready again in %ds" % maxi(1, int(Flow.secs_to(play.s, play.s.wave + 1.0))), 36, Look.DIM)


## Cards as a list to read and compare. A tap opens the card. `as_dealt` keeps their order, one line for each card.
static func list(play: Control, title: String, cards: Array, as_dealt := false, note := "") -> void:
	var s: Dictionary = play.s
	play.sheet.page()
	play.sheet.head("%s (%d)" % [title, cards.size()] if not as_dealt else title, 76)
	if note: play.sheet.say(note, 38, Look.DIM)
	var many := {}
	for c in cards: many[c.name] = many.get(c.name, 0) + 1
	var names: Array = cards.map(func(c): return c.name) if as_dealt else Look.in_order(many.keys())
	for n in names:
		var chips := [{ "icon": "mana", "t": J.s(Cards.CARD[n].cost) }] + Words.chips(s, n)
		play.sheet.offer(Art.card(n), n + (" ×%d" % many[n] if many[n] > 1 and not as_dealt else ""), Words.type_line(s, n),
			Words.icons(Words.now_text(s, n), 35), chips, play._show_card.bind(n, -1.0, names), play.keyword, false, Words.spoiled(s, n))


## What the purse of a castle page holds.
static func wallet(play: Control, what: String) -> void:
	if what == "shards":
		play.explain("%s Shards" % J.loc(floorf(play.d.meta.shards)), ["Shards rank your cards up.",
			"You get them from deeds and weekly missions, and from any copy of a card past the third."])
		return
	var lines := ["Sparks buy card packs, ranks and research. You earn them by killing enemies, from missions and while you're away."]
	if not play.ended and play.s.embers >= 1.0: lines.append("[b]+%s[/b] more when this siege ends." % Look.short(floorf(play.s.embers)))
	play.explain("%s Sparks" % J.loc(floorf(play.d.embers)), lines)


## A power on the panel of the hero who is selected: a skill of the hero, or a card of the hero's kit.
static func power(play: Control, name: String) -> void:
	for p in Words.hero(play.s.heroId).skills:
		if p.name != name: continue
		play.tip.page()
		play.tip.head(p.name, 72)
		play.tip.say(Words.rules(p.text, 40), 40, Look.PAPER, play.keyword)
		if Heroes.rank(play.s) < p.rank: play.tip.say("Opens at rank %s" % J.s(p.rank), 36, Look.DIM)
	var with := Heroes.carried(play.s)
	if with.has(name): PadPage.card(play, with, with.find(name))
