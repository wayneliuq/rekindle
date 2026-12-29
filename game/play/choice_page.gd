class_name ChoicePage
## A card that asks: choose one of its effects, two cards to fuse (FusePage), or which of two buildings stays. It is played, and paid for,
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


static func _sign(mode: Dictionary) -> String:
	return "cards" if mode.get("draw") else "damage" if mode.get("green") else "soak"


# ---------------- a building on a building ----------------
## Does the player choose which building stays? Not when it is the same card, and not when the new one could not stand here.
static func asks_which(s: Dictionary, name: String, pad: float) -> bool:
	return Fx.target_kind(name) in ["slot", "back"] and Board.stands(s, pad) != null and not CardPlay.levels_up(s, name, pad) and Lane.fits(s, name, pad)


## The one that stays gets a level more and keeps the equips; the other card goes to the used ones.
static func which(play: Control, uid: float, pad: int) -> void:
	var s: Dictionary = play.s
	var on: Dictionary = Board.stands(s, pad)
	var name: String = s.hand[play._index(uid)].name
	play.field.picked = pad
	play.sheet.page(true, false, 0.45)
	play.sheet.head("Which one stays?")
	for keep in [true, false]:
		var n: String = on.card.name if keep else name
		var line := "Stays, now level %s" % J.s(on.lvl + 1.0) if keep else "Takes over, at level %s" % J.s(on.lvl + 1.0)
		var its := Show.after(s, name, pad, keep)
		var bb := Words.rules(Words.now_text(s, n), 35)
		play.sheet.offer(Art.card(n), n, line, bb, Words.chips(its, n, pad), _put.bind(play, uid, pad, keep), play.keyword)


static func _put(play: Control, uid: float, pad: int, keep: bool) -> void:
	play.sheet.close()
	var i: int = play._index(uid)
	if i >= 0 and play.drag.put(i, pad, { "keep": keep }):
		Prefs.buzz(15)
		play.save()
	play.refresh()
