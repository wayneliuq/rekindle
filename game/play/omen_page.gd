class_name OmenPage
## Before a siege: the relic you won, if one waits, then the Omens to choose from. `play` is play.gd.

static func show(play: Control) -> void:
	if Prizes.relic_offer(play.d): _relic(play)
	else:
		play.d.omens.picks = []  # every relic is won already
		_choose(play, play.s.omen)


# ---------------- which Omen ----------------
static func _choose(play: Control, on: String) -> void:
	var d: Dictionary = play.d
	var at: int = play.sheet.scrolled()
	var ids := Prizes.offer(d, play._deck(), Dynasty.hero_arrived(d))
	var box: VBoxContainer = play.sheet.page(play.preparing)
	play.sheet.head("Choose an Omen", 80)
	play.sheet.say(Omens.ALWAYS, 38, Look.DIM)
	for id in ids:
		var far := so_far(d, id) if d.omens.marks.has(id) else ""
		var b: Button = play.sheet.offer(null, Omens.NAME[id], far, Omens.says(play.castle.next, id), [], _choose.bind(play, id))
		var h: HBoxContainer = b.get_child(0).get_child(0)
		h.add_child(Look.icon("omen-" + id, 130))
		h.move_child(h.get_child(-1), 0)
		if id == on: for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.GOLD, 0.14), Look.GOLD, 5, 22))
	if UnlockPage.shows(d): box.add_child(more(play))
	box.add_child(marks(d, on, prize_page.bind(play)))
	if d.omens.relics:
		box.add_child(Parts.title("Your relics", "%d/%d" % [d.omens.carry.size(), Prizes.CARRY] if d.omens.relics.size() > Prizes.CARRY else ""))
		box.add_child(_relics(play, on))
	var go := Look.button("Choose" if play.preparing else "Begin", play.begin.bind(on), true)
	play.sheet.row([Look.button("Change deck", play.change_deck), Look.button("No Omen", play.begin.bind(""))])
	play.sheet.act(Look.off(go, on == ""))
	play.sheet.scroll_to(at)


## The way to the Omens of the full game.
static func more(play: Control) -> Control:
	var b := UnlockPage.lock("%d more Omens" % (Omens.ORDER.size() - Dynasty.FREE_OMENS.size()), play)
	b.name = "MoreOmens"
	return b


static func so_far(d: Dictionary, id: String) -> String:
	return "%d/%d marks" % [Prizes.marks(d, id), Prizes.MARKS.size()]


## What a mark lies on: green once it is won, with a gold edge when it is the next one.
static func mark_box(won: bool, next: bool) -> StyleBoxFlat:
	return Look.box(Color(Look.GREEN, 0.18) if won else Color(Look.INK, 0.6), Look.GOLD if next else Color.TRANSPARENT, 4 if next else 0, 18)


## The five marks of an Omen: the damage to deal in one siege and what that wins. Those that are won glow, and the next one has a gold edge.
static func marks(d: Dictionary, id: String, tapped: Callable) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	for i in Prizes.MARKS.size():
		var won := i < Prizes.marks(d, id)
		var b := Look.button("", tapped.bind(i))
		for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, mark_box(won, id != "" and i == Prizes.marks(d, id)))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 168
		var v := Parts.column(6)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var top := Parts.line([Look.label("Won", 36, Look.GREEN, Look.bold)] if won
			else [Look.icon("damage", 30), Look.label(Look.short(Prizes.needs(d, i)), 36, Look.PAPER, Look.bold)], 8)
		var low := Parts.line(prize(Prizes.prize(d, i), 1.0, won), 6)
		for l in [top, low]:
			l.alignment = BoxContainer.ALIGNMENT_CENTER
			v.add_child(l)
		low.modulate.a = 0.45 if won else 1.0
		b.add_child(v)
		h.add_child(b)
	return h


## The sign of what a mark wins, `k` times the usual size. One that is `won` has no amount: it grows, and was another one then.
static func prize(m: Dictionary, k := 1.0, won := false) -> Array:
	if m.get("relic"):
		var t := Look.icon("spoils", 76 * k)
		t.texture = Art.relic("signet")
		return [t]
	if m.get("pack"): return [_packs(1.0 if won else m.pack, k)] + ([Look.label("Rare", roundi(34 * k), Look.GOLD, Look.bold)] if m.get("rare") else [])
	if won: return [Look.icon("shards", 44 * k)]
	return [Look.icon("shards", 44 * k), Look.label(J.s(m.shards), roundi(38 * k), Look.PAPER, Look.bold)]


## A pack, with how many there are in its corner.
static func _packs(n: float, k: float) -> Control:
	var t := Look.icon("spoils", 62 * k)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if n > 1.0:
		var l := Look.label("×" + J.s(n), roundi(34 * k), Look.PAPER, Look.bold)
		l.add_theme_constant_override("outline_size", 10)
		l.add_theme_color_override("font_outline_color", Look.INK)
		l.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		l.grow_vertical = Control.GROW_DIRECTION_BEGIN
		t.add_child(l)
	return t


## What a mark wins, in words.
static func prize_page(i: int, play: Control) -> void:
	var m := Prizes.prize(play.d, i)
	play.explain(title(m), [words(m), "Deal %s damage in one siege to win this." % Look.short(Prizes.needs(play.d, i)),
		"Each mark pays once until you reincarnate. Each finished Omen adds %d%% to the Shards and packs of all others. " % roundi(Prizes.MORE * 100.0)
			+ "Their marks then need %s× as much damage." % J.s(Prizes.HARDER)])


## How far the next mark of the Omen being fought is.
static func left(d: Dictionary, s: Dictionary) -> String:
	return "%s damage to the next mark" % Look.short(Prizes.to_next(d, s))


static func title(m: Dictionary) -> String:
	return "A relic" if m.get("relic") else _packs_won(m) if m.get("pack") else "%s Shards" % J.s(m.shards)


static func _packs_won(m: Dictionary) -> String:
	if m.pack > 1.0: return "%s packs, one with a Rare" % J.s(m.pack) if m.get("rare") else "%s free packs" % J.s(m.pack)
	return "A pack with a Rare" if m.get("rare") else "A free pack"


static func words(m: Dictionary) -> String:
	if m.get("relic"): return "After the siege you choose 1 of 3 relics. The relic comes along into every siege until you reincarnate."
	if m.get("pack"): return ("Open the packs" if m.pack > 1.0 else "Open the pack") + " in Packs, for any set you like." \
		+ (" At least one card is a Rare." if m.get("rare") else "")
	return "Your heroes sell cards for Shards, and Shards rank your cards up."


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
		t.texture = Art.relic(id)
		t.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 10)
		if not along: t.modulate.a = 0.55
		b.add_child(t)
		f.add_child(b)
	return f


static func _look(play: Control, id: String, on: String) -> void:
	var d: Dictionary = play.d
	var h: Dictionary = Spoils.HEIR[id]
	play.explain(h.name, [])
	play.tip.say(Words.relic(id, 38, false), 38)
	if d.omens.relics.size() <= Prizes.CARRY: return
	if d.omens.carry.has(id): play.tip.say("This relic comes along into the next siege.", 38, Look.DIM)
	else:
		play.tip.say("If you take this relic, %s stays at home." % Spoils.HEIR[d.omens.carry[0]].name, 38, Look.DIM)
		play.tip.act(Look.button("Take along", func(): Prizes.swap(d, id); play.tip.close(); _choose(play, on)))


static func _relic(play: Control) -> void:
	play.sheet.page(play.preparing)
	play.sheet.head("Choose a relic", 80)
	play.sheet.say("The relic comes along into every siege until you reincarnate.", 38, Look.DIM)
	for id in Prizes.relic_offer(play.d):
		var h: Dictionary = Spoils.HEIR[id]
		play.sheet.offer(Art.relic(id), h.name, "", Words.relic(id, 38, false), [], func(): Prizes.take_relic(play.d, id); play.save(); show(play))
