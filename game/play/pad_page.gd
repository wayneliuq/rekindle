class_name PadPage
## The pages of a building on the map: what it does, the cards on it, and the form it takes at level 5. `play` is play.gd.

static func show(play: Control, i: int) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	play.field.picked = i
	var on: Dictionary = J.nn(s.slots[i], s.back[i])
	var imbued = Imbue.on(on)
	var name: String = on.card.name
	sheet.page(true, false, 0.35)
	sheet.head(("Imbued " if imbued != null else "") + name + (", level " + J.s(on.lvl) if on.lvl > 1.0 else ""), 72)
	sheet.corner("trash", play.take_down.bind(i))
	var facts := _facts(s, i, on)
	if facts: sheet.totals(facts)
	sheet.say(Words.rules(Words.now_text(s, name, i, J.nn(imbued, {})), 40), 40, Look.PAPER, play.keyword)
	for ill in TurretStatus.of(s, i):
		var its: Dictionary = TurretStatus.ALL[ill.id]
		sheet.say("[b]%s%s.[/b] %s" % [its.word, ", %ds" % ceili(ill.left) if ill.left >= 0.0 else "", its.say], 36, Look.CORAL)
	var firm := Epic.firm_for(s, on)
	var held := Gifts.safe(s) and s.slots[i] != null
	if held: sheet.say("This turret takes no damage for %ds." % ceili(s.sp.safeUntil - s.t), 36, Look.GOLD)
	elif firm: sheet.say("Can't be destroyed for %s." % Words.time(Flow.secs(firm)), 36, Look.GOLD)
	var ground := Pads.kind(s, i)
	if ground != "plain": sheet.say("[b]%s.[/b] %s" % [Pads.KIND[ground].name, Pads.KIND[ground].say], 36, PadCard.LIGHT[ground])
	if imbued != null: SkipPage.powers(sheet, s, imbued, play.keyword)
	sheet.add(_cards(play, on))
	if Evo.ready(on): sheet.act(Look.button("Evolve", evolve.bind(play, i), true))
	else:
		if Evo.can(on): sheet.act(Look.button("Evolve", evolve.bind(play, i)))
		sheet.say(_level_up(s, i, on), 34, Look.DIM)


## What the next card of the same name does here.
static func _level_up(s: Dictionary, i: int, on: Dictionary) -> String:
	var again := LevelUps.card_of(on)
	var up: Dictionary = Imbue.read(Show.ready(s, { "name": again }), func(): return LevelUps.change(s, i, again))
	return "Another %s for level %s: %s." % [again, J.s(up.level), ", ".join(up.lines.map(func(x): return "%s %s → [b]%s[/b]" % x))]


static func _facts(s: Dictionary, i: int, on: Dictionary) -> Array:
	if s.slots[i] != null:
		var n = Show.pad_numbers(s, i)
		var does := "damage at max speed" if n.fastest else "damage/second"
		return [[LevelUps.big(n.dps), does, "damage"], [J.s(roundf(n.reach / Num.N.rangeUnit)), "range", "range"],
			["%s / %s" % [Look.short(on.hp), Look.short(on.max)], "health", "health"]] + (
				[[Look.short(Shields.of(on)), "Shield", "health"]] if Shields.of(on) else [])
	return []


## The cards that lie on this building, one pile for each name. A tap shows the card whole, and closing that comes back here.
static func _cards(play: Control, on: Dictionary) -> HFlowContainer:
	var cards := []  # one of each kind, and how many
	var count := []
	for c in J.cat([[on.card], on.copies, J.nn(on.get("equips"), J.arr(on.get("gear")))]):
		var one := J.mix([{ "name": J.orr(c.get("sprout"), c.name) }, { "imb": c.imb, "fpow": c.fpow } if c.get("imb") else {},
			{ "rune": c.rune } if c.get("rune") else {}])
		if cards.has(one): count[cards.find(one)] += 1
		else:
			cards.append(one)
			count.append(1)
	var piles := HFlowContainer.new()
	piles.alignment = FlowContainer.ALIGNMENT_CENTER
	piles.add_theme_constant_override("h_separation", 48)
	piles.add_theme_constant_override("v_separation", 16)
	piles.mouse_filter = Control.MOUSE_FILTER_PASS
	for i in cards.size():
		var c: Dictionary = cards[i]
		piles.add_child(CardFace.pile(play.s, Runes.key(c.name, c.get("rune", "")), J.s(Cards.CARD[c.name].cost), Words.chips(play.s, c.name, -1.0, c),
			count[i],
			card.bind(play, cards, i), 176.0, c.has("imb")))
	return piles


## One card whole, over the page that is open. `cards` are names, or cards where a card may be imbued.
static func card(play: Control, cards: Array, at: int) -> void:
	var one := func(i: int) -> Dictionary: return cards[i] if cards[i] is Dictionary else { "name": cards[i] }
	var named := func(i: int) -> String: return one.call(i).name
	play.tip.page(true, true, 0.8)
	CardFace.page(play.tip, play.s, cards, at, named, func(i: int) -> String: return J.s(Cards.CARD[named.call(i)].cost), play.keyword,
		func(to: int): card(play, cards, to), one)
	CardFace.evolutions(play.tip, play.s, named.call(at), play.keyword)


## A building at level 5 takes one of two forms. "Later" leaves the choice on the map, under a gold arrow; "Don't evolve" ends the asking.
static func evolve(play: Control, i: int) -> void:
	var s: Dictionary = play.s
	var on = J.nn(s.slots[i], s.back[i])
	if not Evo.can(on): return
	var name: String = on.card.name
	var sheet: Sheet = play.sheet
	play.field.picked = i
	sheet.page(false, false, 0.45)
	sheet.head("%s evolves" % name if Evo.stage(on) == 1 else name)
	var forms := Evo.choices(on)
	var told := func(k: int, what: String) -> String: return Words.told(s, forms[k].name, forms[k][what])
	if Evo.stage(on) == 2: sheet.say("Choose a bargain: far stronger, at a price.", 36, Look.DIM)
	for k in 2:
		var chips = Evo.as_form(s, i, k, func(): return Words.chips(s, forms[k].name, i))
		sheet.offer(Art.card(name), forms[k].title, "", Words.rules(told.call(k, "say"), 35) + ("\n[color=#%s]%s[/color]" % [Look.CORAL.to_html(false),
			Words.rules(told.call(k, "but"), 35)] if forms[k].has("but") else ""), chips, play._evolve.bind(i, k), play.keyword)
	sheet.row([Look.button("Later", sheet.close), Look.button("Don't evolve", play._stay.bind(i))])
