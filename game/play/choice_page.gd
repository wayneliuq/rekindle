class_name ChoicePage
## A card that asks: choose one of its effects, a card of your deck, or two cards to fuse (FusePage). It is played, and paid for,
## only once that is settled.
## `play` is play.gd; `play._ask` holds the card, where it was dropped, and the two cards picked so far.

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
	var fx: Dictionary = Fx.of(play.s, c.name)
	if fx.get("choose"): _effects(play, c, fx)
	elif Spells.digs(play.s, c, fx): _finds(play, fx if fx.get("dig") else { "dig": RuneActs.LOOKS })
	elif Spells.castable(play.s, c): FusePage.show(play, c, fx)
	else: play.sheet.say(CardDrag.why_not(play.s, c) if Fx.once_used(play.s, c.name) else "You don't have two cards to fuse.", 40)


static func _effects(play: Control, c: Dictionary, fx: Dictionary) -> void:
	for m in fx.choose.size():
		var mode: Dictionary = fx.choose[m]
		var r = Show.try_pick(play.s, c.uid, { "mode": float(m) })
		var got = J.at(J.g(r, "got"), 0.0) if mode.get("seek") else null
		var text := "Take [b]%s[/b] from your deck." % got.name if got else "Your deck has none left."
		if mode.get("dmg"):
			text = "%s damage to each. %d %s Soaked now." % [Look.short(r.dmg), int(r.hits),
				"is" if r.hits == 1.0 else "are"] if r and r.hits else "No enemy is Soaked right now."
		if mode.get("draw") or mode.get("green"): text = ""  # the label says everything
		play.sheet.offer(Art.card(got.name) if got else Art.icon(_sign(mode)), "Hit every Soaked enemy" if mode.get("dmg") else mode.label, "", text, [],
			play._play_ask.bind({ "mode": float(m) }), Callable(), r == null)


## Pearl Diver: the cards on top of the deck.
static func _finds(play: Control, fx: Dictionary) -> void:
	for d in Spells.dug(play.s, fx):
		var text := Words.now_text(play.s, d.name, -1.0, d) + ("\n" + RuneStone.line(d.rune) if d.get("rune") else "")
		play.sheet.offer(Art.card(d.name), d.name, "", Words.rules(text, 35), [], play._play_ask.bind({ "dig": d.uid }))


static func _sign(mode: Dictionary) -> String:
	return "cards" if mode.get("draw") else "damage" if mode.get("green") else "soak"
