class_name ChoicePage
## A card that asks: choose one of its effects, or two cards to fuse. It is played, and paid for, only once that is settled.
## `play` is play.gd; `play._ask` holds the card, where it was dropped, and the cards tapped so far.

static func show(play: Control) -> void:
	var i: int = play._index(play._ask.uid)
	if i < 0:
		play.sheet.close()
		return
	var c: Dictionary = play.s.hand[i]
	var ask: Dictionary = play._ask
	play.sheet.page(true, false, 0.5)
	play._ask = ask
	play.sheet.head(c.name)
	var fx: Dictionary = Siege.fx_of(play.s, c.name)
	if fx.get("choose"): _effects(play, c, fx)
	elif Siege.castable(play.s, c): _pair(play, c, fx)
	else: play.sheet.say(CardDrag.why_not(play.s, c) if Siege.once_used(play.s, c.name) else "You don't have two cards to fuse.", 40)


static func _effects(play: Control, c: Dictionary, fx: Dictionary) -> void:
	for m in fx.choose.size():
		var mode: Dictionary = fx.choose[m]
		var r = Siege.try_pick(play.s, c.uid, { "mode": float(m) })
		var got = J.at(J.g(r, "got"), 0.0) if mode.get("seek") else null
		var text := "Take [b]%s[/b] from your deck." % got.name if got else "Your deck has none left."
		if mode.get("dmg"):
			text = "%s damage to each. %d %s Soaked now." % [Look.short(r.dmg), int(r.hits),
				"is" if r.hits == 1.0 else "are"] if r and r.hits else "No enemy is Soaked right now."
		play.sheet.offer(Art.card(got.name) if got else Art.icon("soak"), "Hit every Soaked enemy" if mode.get("dmg") else mode.label, "", text, [],
			play._play_ask.bind({ "mode": float(m) }), Callable(), r == null)


static func _pair(play: Control, c: Dictionary, fx: Dictionary) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var parts: Array = play._ask.parts
	var open: Array = Siege.fuse_options(s, c, J.at(parts, 0.0))
	play.field.focus = open.filter(func(p): return p.has("pad")).map(func(p): return int(p.pad))
	sheet.say("Tap two cards to fuse. Cards on the map can be fused too.", 38, Look.DIM)
	var grid := HFlowContainer.new()
	grid.alignment = FlowContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 30)
	for p in parts + open.filter(func(p): return not p in parts): grid.add_child(_part(play, p))
	sheet.add(grid)
	if parts.size() < 2:
		sheet.act(Look.button("Pick the best pair", func():
			var best = Siege.auto_parts(s, c, fx)
			if best: play._ask.parts = best.map(func(x): return x.at)
			show(play)))
		return
	var fuse := play._play_ask.bind({ "parts": parts }) as Callable
	var r = Siege.try_pick(s, c.uid, { "parts": parts })
	var made = J.find(J.nn(J.g(r, "got"), []), func(x): return Cards.CARD.has(x.name) and Cards.CARD[x.name].get("fused"))
	if made: sheet.offer(Art.card(made.name), made.name, Cards.CARD[made.name].type, Words.rules(Words.now_text(s, made.name), 35),
		[{ "icon": "mana", "t": J.s(made.cost) }], fuse, play.keyword)
	sheet.add(Look.button("Fuse", fuse, true))


## One card that can be fused, in the hand or on the map. A tap takes it or lets it go.
static func _part(play: Control, p: Dictionary) -> CardFace:
	var s: Dictionary = play.s
	var parts: Array = play._ask.parts
	var card: Dictionary = s.hand[p.hand] if p.has("hand") else J.nn(s.slots[p.pad], s.back[p.pad]).card
	var face := CardFace.small(card.name, Hand.cost(s, card), Words.chips(s, card.name), 230)
	if p in parts: face.show_card(J.mix([face.data, { "mark": Look.SEA }]))
	if p.has("pad"): face.show_card(J.mix([face.data, { "wait": "On the map" }]))
	face.mouse_filter = Control.MOUSE_FILTER_PASS
	face.gui_input.connect(func(ev):
		if not Look.let_go(ev): return
		if p in parts: parts.erase(p)
		else: play._ask.parts = parts.slice(0, 1) + [p]
		show.call_deferred(play))
	return face
