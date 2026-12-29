class_name PilePage
## All your cards, or all pad cards, unused and used, with the button that shuffles them; and what pays for a pad. `play` is play.gd.

static func show(play: Control, what: String) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var pads := what == "pads"
	sheet.page()
	sheet.head("Pad cards" if pads else "Your deck", 76)
	if pads: sheet.say("Next pad: [b]%s[/b]. %s." % [Pads.KIND[Pads.ready(s)].say.trim_suffix("."), PadCard.price_words(s)], 40)
	var ok: bool = s.mana >= Pads.SHUFFLE and (pads or s.hand.size() > 0)
	sheet.act(Look.off(Look.deal(["Shuffle for a new pad card" if pads else "Shuffle for a new hand", " " + J.s(Pads.SHUFFLE), "@mana"],
		_shuffle.bind(play, pads), true, 46), not ok))
	if not ok: sheet.say("You need %s crystals to shuffle." % J.s(Pads.SHUFFLE), 36, Look.DIM)
	var piles := [["Unused", s.pads.unused, "None"], ["Used", s.pads.used, "None yet"]] if pads \
		else [["Unused", s.deck, "None"], ["In your hand", s.hand, "None"], ["Used", s.discard, "None yet"]]
	for p in piles:
		sheet.add(_title(p[0], p[1].size()))
		if p[1].is_empty(): sheet.say(p[2], 38, Look.DIM)
		elif pads: sheet.add(_pads(s, p[1]))
		else: sheet.add(_cards(play, p[1]))
	sheet.say("Used %s come back when none are left. A shuffle puts all of them back in." % ("pads" if pads else "cards"), 36, Look.DIM)

static func _shuffle(play: Control, pads: bool) -> void:
	if not (Pads.shuffle(play.s) if pads else Piles.reshuffle(play.s)): return
	Sound.play("flip")
	play.sheet.close()
	play.save()
	play.refresh()


static func _title(words: String, n: int) -> Control:
	var many := Look.label(str(n), 44, Look.GOLD, Look.bold)
	return Parts.line([Parts.grow(Look.label(words, 44, Look.PAPER, Look.bold)), many])


static func _flow() -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 20)
	f.add_theme_constant_override("v_separation", 14)
	f.mouse_filter = Control.MOUSE_FILTER_PASS
	return f


static func _pads(s: Dictionary, kinds: Array) -> Control:
	var f := _flow()
	for k in Pads.KIND:
		if not kinds.has(k): continue
		var c := Control.new()
		c.custom_minimum_size = PadCard.CARD
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		c.draw.connect(func(): PadCard.paint(c, s, k, Rect2(Vector2.ZERO, PadCard.CARD)))
		f.add_child(c)
	return f


static func _cards(play: Control, cards: Array) -> Control:
	var s: Dictionary = play.s
	var f := _flow()
	var many := {}
	for c in cards: many[c.name] = many.get(c.name, 0) + 1
	var names := Look.in_order(many.keys())
	for n in names: f.add_child(CardFace.pile(n, J.s(Cards.CARD[n].cost), Words.chips(s, n), many[n], play._show_card.bind(n, -1.0, names), 176.0))
	return f


# ---------------- what pays for a pad ----------------
## The player picks the cards, or the building, that pay for the pad on this place.
static func pay(play: Control, site: float, chosen := []) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var p := Pads.price(s)
	sheet.page(true, false, 0.5)
	if p.what == "cards":
		sheet.head("Discard %s for this pad" % Parts.plural(p.n, "card"))
		var f := _flow()
		f.alignment = FlowContainer.ALIGNMENT_CENTER
		for its in Hand.faces(s):
			var card := CardFace.small(its.name, its.cost, its.chips, 200.0, its.imbued)
			if its.uid in chosen: card.show_card(its.merged({ "mark": Look.GOLD }))
			f.add_child(Parts.tile(card, _choose.bind(play, site, chosen, its.uid)))
		sheet.add(f)
		return
	sheet.head("Take down a building for this pad")
	for i in s.slots.size():
		var on = Board.stands(s, i)
		if on == null or on.lvl < p.n: continue
		sheet.offer(Art.card(on.card.name), on.card.name, "Level %s" % J.s(on.lvl), "", Words.chips(s, on.card.name, i),
			_done.bind(play, site, { "pad": float(i) }))


static func _choose(play: Control, site: float, chosen: Array, uid: float) -> void:
	var on := chosen.filter(func(u): return u != uid) if uid in chosen else chosen + [uid]
	if on.size() >= int(Pads.price(play.s).n): _done(play, site, { "cards": on })
	else: pay(play, site, on)


static func _done(play: Control, site: float, with: Dictionary) -> void:
	play.sheet.close()
	play.put_pad(site, with)
