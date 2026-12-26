class_name OmenPage
## Before a siege: the relic you won, if one waits, then the Omens to choose from. `play` is play.gd.

static func show(play: Control) -> void:
	if Prizes.relic_offer(play.d): _relic(play)
	else:
		play.d.omens.picks = []  # every relic is won already
		_choose(play, "")


# ---------------- which Omen ----------------
static func _choose(play: Control, on: String) -> void:
	var d: Dictionary = play.d
	var at: float = play.sheet._scroll.scroll_vertical if play.sheet.visible else 0.0
	var ids := Prizes.offer(d, play._deck(), Dynasty.hero_arrived(d))
	var box: VBoxContainer = play.sheet.page(false)
	play.sheet.head("Choose an Omen", 80)
	play.sheet.say(Omens.ALWAYS, 38, Look.DIM)
	for id in ids:
		var b: Button = play.sheet.offer(null, Omens.NAME[id], "Not finished yet" if d.omens.marks.has(id) and not Prizes.finished(d, id) else "", Omens.SAY[id], [], _choose.bind(play, id))
		var h: HBoxContainer = b.get_child(0).get_child(0)
		h.add_child(Look.icon("omen-" + id, 130))
		h.move_child(h.get_child(-1), 0)
		if id == on: for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.GOLD, 0.14), Look.GOLD, 5, 22))
	if UnlockPage.shows(d):
		var more := UnlockPage.lock("%d more Omens" % (Omens.ORDER.size() - Dynasty.FREE_OMENS.size()), play)
		more.name = "MoreOmens"
		box.add_child(more)
	box.add_child(marks(d, on, Dynasty.ahead_wave(d), prize_page.bind(play)))
	if d.omens.relics:
		box.add_child(Parts.title("Your relics", "%d/%d" % [d.omens.carry.size(), Prizes.CARRY] if d.omens.relics.size() > Prizes.CARRY else ""))
		box.add_child(_relics(play, on))
	var go := Look.button("Begin", play.begin.bind(on), true)
	play.sheet.row([Look.button("Change deck", play.castle.open.bind("deck")), Look.button("No Omen", play.begin.bind(""))])
	play.sheet.act(Look.off(go, on == ""))
	play.sheet._scroll.set_deferred("scroll_vertical", at)


## The five marks of an Omen: the wave to clear and what it wins. Those that are won glow.
static func marks(d: Dictionary, id: String, from: float, tapped: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for i in Prizes.MARKS.size():
		var won := i < Prizes.marks(d, id)
		var b := Look.fill(Look.button("", tapped.bind(i)), Color(Look.GREEN, 0.18) if won else Color(Look.INK, 0.6), 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 168
		var v := Parts.column(6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var top := Parts.line([Look.icon("call-wave", 28), Look.label(J.s(Prizes.wave(i, from)), 38, Look.GREEN if won else Look.PAPER, Look.bold)], 8)
		var low := Parts.line(_prize(Prizes.MARKS[i]), 6)
		for l in [top, low]:
			l.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_child(l)
		low.modulate.a = 0.45 if won else 1.0
		b.add_child(v)
		h.add_child(b)
	return h


static func _prize(m: Dictionary) -> Array:
	if m.get("relic"):
		var t := Look.icon("spoils", 76)
		t.texture = Art.spoil("relic", "signet")
		return [t]
	if m.get("pack"): return [Look.icon("spoils", 62)] + ([Look.label("Rare", 34, Look.GOLD, Look.bold)] if m.get("rare") else [])
	return [Look.icon("shards", 44), Look.label(J.s(m.shards), 38, Look.PAPER, Look.bold)]


## What a mark wins, in words.
static func prize_page(i: int, play: Control) -> void:
	var m: Dictionary = Prizes.MARKS[i]
	play.explain(title(m), [words(m), "Each mark pays once until you reincarnate."])


static func title(m: Dictionary) -> String:
	return "A relic" if m.get("relic") else "A pack with a Rare" if m.get("rare") else "A free pack" if m.get("pack") else "%s Shards" % J.s(m.shards)


static func words(m: Dictionary) -> String:
	if m.get("relic"): return "After the siege you choose 1 of 3 relics. The relic comes along into every siege until you reincarnate."
	if m.get("pack"): return "Open the pack in Packs, for any set you like." + (" At least one card is a Rare." if m.get("rare") else "")
	return "Shards rank your cards up."


# ---------------- relics ----------------
static func _relics(play: Control, on: String) -> HFlowContainer:
	var d: Dictionary = play.d
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 14)
	f.add_theme_constant_override("v_separation", 14)
	for id in d.omens.relics:
		var along: bool = d.omens.carry.has(id)
		var b := Look.button("", _look.bind(play, id, on))
		b.custom_minimum_size = Vector2(150, 150)
		b.add_theme_stylebox_override("normal", Look.box(Color(Look.INK, 0.6), Look.GOLD if along else Color.TRANSPARENT, 5 if along else 0, 18))
		var t := Look.icon("spoils", 130)
		t.texture = Art.spoil("relic", id)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		if not along: t.modulate.a = 0.55
		b.add_child(t)
		f.add_child(b)
	return f


static func _look(play: Control, id: String, on: String) -> void:
	var d: Dictionary = play.d
	var h: Dictionary = Spoils.HEIR[id]
	play.tip.page()
	play.tip.pic(Art.spoil("relic", id), 260)
	play.tip.head(h.name, 72)
	play.tip.say(_text(h), 40)
	if d.omens.relics.size() <= Prizes.CARRY: return
	if d.omens.carry.has(id): play.tip.say("Comes along into the next siege.", 38, Look.DIM)
	else:
		play.tip.say("%s stays at home then." % Spoils.HEIR[d.omens.carry[0]].name, 38, Look.DIM)
		play.tip.act(Look.button("Take along", func(): Prizes.swap(d, id); play.tip.close(); _choose(play, on)))


static func _text(h: Dictionary) -> String:
	return Words.icons(h.text, 38) + (" [color=#f0785a]%s[/color]" % h.down if h.get("down") else "")


static func _relic(play: Control) -> void:
	play.sheet.page(false)
	play.sheet.head("Choose a relic", 80)
	play.sheet.say("The relic comes along into every siege until you reincarnate.", 38, Look.DIM)
	for id in Prizes.relic_offer(play.d):
		var h: Dictionary = Spoils.HEIR[id]
		play.sheet.offer(Art.spoil("relic", id), h.name, "", _text(h), [], func(): Prizes.take_relic(play.d, id); play.save(); OmenPage.show(play))
