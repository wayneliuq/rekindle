class_name SkipPage
## The pages of a castle that may skip waves: where to start, which relics become one, which card is imbued. `play` is play.gd.

const STEPS := [[5.0, "1 power"], [15.0, "Fuse 2"], [35.0, "2 powers"], [60.0, "Fuse 3"], [80.0, "3 powers"]]


# ---------------- where to start ----------------
static func start(play: Control) -> void:
	var s: Dictionary = play.s
	var to: float = s.aheadTo
	var sheet: Sheet = play.sheet
	sheet.page(false)
	sheet.head("Where do you start?")
	sheet.say("Skip to wave %s and get" % J.s(to), 40)
	var many := Imbue.relics(s, to)
	var gets := [["up to %s×" % J.s(Imbue.strength(to)), "a card", "temper"]] if Imbue.is_open(s) else []
	if many: gets.push_front([str(many), "relic" if many == 1 else "relics to fuse", "spoils"])
	sheet.totals(gets + [[J.s(Siege.ahead_mana(to)), "mana", "mana"], [J.s(Siege.ahead_draws(to)), "new cards", "cards"]])
	if gets: sheet.add(_steps(to))
	sheet.row([Look.button("Wave 1", play._start_at.bind(1.0)), Look.button("Skip to wave %s" % J.s(to), play._start_at.bind(to), true)])


## What a longer skip adds, as stops on a line.
static func _steps(wave: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, 150)
	c.draw.connect(func():
		var x := func(i: float) -> float: return 80.0 + (c.size.x - 160.0) * i / (STEPS.size() - 1.0)
		var to := STEPS.size() - 1.0
		for i in STEPS.size() - 1: if wave < STEPS[i + 1][0]:
			to = i + (wave - STEPS[i][0]) / (STEPS[i + 1][0] - STEPS[i][0])
			break
		c.draw_line(Vector2(x.call(0.0), 40), Vector2(x.call(STEPS.size() - 1.0), 40), Look.SLATE, 12)
		c.draw_line(Vector2(x.call(0.0), 40), Vector2(x.call(to), 40), Look.GOLD, 12)
		for i in STEPS.size():
			var on: bool = wave >= STEPS[i][0]
			c.draw_circle(Vector2(x.call(i), 40), 24.0, Look.GOLD if on else Look.SLATE, true, -1, true)
			for l in [[J.s(STEPS[i][0]), 42, Look.PAPER if on else Look.DIM, 106.0, Look.bold], [STEPS[i][1], 32, Look.GOLD if on else Look.DIM, 146.0, Look.text]]:
				var wide: float = l[4].get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1]).x
				c.draw_string(l[4], Vector2(x.call(i) - wide * 0.5, l[3]), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2]))
	return c


## The next thing to choose after a skip.
static func show(play: Control) -> void:
	var w := Imbue.waiting(play.s)
	if not w: return
	if w.relics: _relics(play, w.relics.slice(0, w.take))
	else: _card(play, 0, _first(w, 0))


# ---------------- relics ----------------
static func _relics(play: Control, on: Array) -> void:
	var w := Imbue.waiting(play.s)
	var sheet: Sheet = play.sheet
	sheet.page(false)
	sheet.head("Choose a relic" if w.take == 1 else "Fuse %s relics" % ["", "", "two", "three"][int(w.take)])
	sheet.say("This siege only.", 40, Look.DIM)
	var h := _row(sheet, 14)
	for id in w.relics:
		h.add_child(_pick(Sheet._picture(Art.spoil("relic", id), Vector2(170, 170)), Vector2(190, 190), id in on, func(): _relics(play, _with(on, id, w.take))))
	var v := Parts.column(18)
	sheet.add(Parts.plate(v, Color.TRANSPARENT, Color(Look.SLATE, 0.55)))
	v.add_child(together(on, 330.0))
	var name_ := Look.label(Imbue.relic_name(on), 72, Look.GOLD, Look.title)
	name_.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_)
	for id in on: v.add_child(Look.rich("[center]%s[/center]" % says(id), 38, Look.PAPER, play.keyword))
	sheet.act(Look.button("Take" if w.take == 1 else "Fuse", func():
		Imbue.fuse(play.s, on)
		_done(play), true))


## Taps go round: with enough chosen, a new one takes the place of the oldest.
static func _with(on: Array, id: Variant, most: int) -> Array:
	if id in on: return on
	return (on + [id]).slice(-most)


static func says(id: String) -> String:
	var h: Dictionary = Spoils.HEIR[id]
	return Words.rules(h.text, 38) + (" [color=#f0785a]%s[/color]" % h.down if h.get("down") else "")


## Relics as one: their pictures in one glow.
static func together(ids: Array, n: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(n, n * (1.05 if ids.size() > 1 else 0.95))
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var m := c.size * 0.5
		if ids.size() > 1: for i in 12: c.draw_circle(m, n * (0.52 - i * 0.03), Color(1.0, 0.72, 0.3, 0.035), true, -1, true)
		var at: Array = [[Vector2.ZERO], [Vector2(0.17, 0.04), Vector2(-0.2, -0.05)], [Vector2(0, -0.17), Vector2(0.27, 0.12), Vector2(-0.27, 0.12)]][ids.size() - 1]
		var w: float = n * [0.95, 0.8, 0.64][ids.size() - 1]
		for i in ids.size(): c.draw_texture_rect(Art.spoil("relic", ids[ids.size() - 1 - i]), Rect2(m + at[i] * n - Vector2(w, w) * 0.5, Vector2(w, w)), false))
	return c


# ---------------- the card ----------------
static func _first(w: Dictionary, at: int) -> Array:
	return w.cards[at].powers.slice(0, w.pick)


static func _card(play: Control, at: int, got: Array) -> void:
	var s: Dictionary = play.s
	var w := Imbue.waiting(s)
	var sheet: Sheet = play.sheet
	var name: String = w.cards[at].name
	var many: int = mini(w.pick, w.cards[at].powers.size())
	var up: float = sheet._scroll.scroll_vertical if sheet.visible else 0.0
	sheet.page(false)
	sheet.head("Imbue a card")
	sheet.say("This siege only.", 40, Look.DIM)
	var h := _row(sheet, 34)
	for k in w.cards.size():
		var n: String = w.cards[k].name
		h.add_child(_pick(CardFace.small(n, J.s(Cards.ranked_cost(n, Siege.rank_in(s, n))), Words.chips(s, n), 230), Vector2(250, 337), k == at, func(): _card(play, k, _first(w, k))))
	sheet.say("Choose [b]%d[/b] %s" % [many, "power" if many == 1 else "powers"], 42, Look.GOLD)
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 20)
	g.add_theme_constant_override("v_separation", 20)
	for id in w.cards[at].powers: g.add_child(_power(play, id, id in got, func(): _card(play, at, _with(got, id, many))))
	sheet.add(g)
	var c := Imbue.made(s, name, got)
	h = HBoxContainer.new()
	h.add_theme_constant_override("separation", 34)
	sheet.add(Parts.plate(h, Color.TRANSPARENT, Color(Look.SLATE, 0.55)))
	var face := CardFace.small(name, _cost(s, c), Words.chips(s, name, -1.0, c), 250, true)
	h.add_child(_pick(face, Vector2(262, 357), false, func():
		play.tip.page(true, true, 0.8)
		CardFace.page(play.tip, s, [name], 0, func(_i): return name, func(_i): return _cost(s, c), play.keyword, Callable(), func(_i): return c)))
	var v := Parts.column(16)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	var name_ := Look.label("Imbued " + name, 58, Look.GOLD, Look.title)
	name_.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(name_)
	var was := Words.chips(s, name)
	var now := Words.chips(s, name, -1.0, c)
	var changed := []
	for x in now:
		var old = J.find(was, func(y): return y.icon == x.icon)
		if old != null and old.t != x.t and x.icon in ["damage", "spell", "range", "health", "cards"]: changed.append(Parts.line([Look.icon(x.icon, 46), Look.label("%s → %s" % [old.t, x.t], 44, Look.PAPER, Look.bold)], 12))
	if changed: v.add_child(Parts.line(changed.slice(0, 2), 30))
	v.add_child(Look.rich(J.orr(Imbue.always(s, c), "Starts in your hand."), 38))
	var go := Look.button("Imbue", func():
		Imbue.imbue(s, at, got)
		_done(play), true)
	if Imbue.can_refresh(s):
		var again := Look.button("Refresh", func():
			Imbue.refresh(s)
			play.save()
			_card(play, 0, _first(w, 0)))
		Parts.badge(again, "1 left")
		sheet.row([again, go])
	else: sheet.act(go)
	sheet._scroll.set_deferred("scroll_vertical", up)


static func _cost(s: Dictionary, c: Dictionary) -> String:
	return "X" if Siege.is_x(c) else J.s(Siege.cost_of(s, c))


static func _done(play: Control) -> void:
	play.sheet.close()
	play.save()
	play.refresh()
	show(play)


## What an imbued card does, on a page about it.
static func powers(sheet: Sheet, s: Dictionary, c: Dictionary, tapped: Callable) -> void:
	for l in Imbue.lines(s, c):
		sheet.add(Parts.line([Look.icon(l[0], 44), Parts.grow(Look.rich(Words.rules(l[1], 38), 38, Look.GOLD, tapped))]))


# ---------------- pieces ----------------
static func _row(sheet: Sheet, gap: int) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", gap)
	h.mouse_filter = Control.MOUSE_FILTER_PASS
	sheet.add(h)
	return h


## A picture to tap, in a gold ring when chosen.
static func _pick(f: Control, room: Vector2, on: bool, press: Callable) -> Button:
	var b := _tile(on, press)
	b.custom_minimum_size = room
	if not on: for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	f.size = f.custom_minimum_size
	f.position = (room - f.size) * 0.5
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(f)
	return b


static func _tile(on: bool, press: Callable) -> Button:
	var b := Look.button("", press)
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	for state in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(state, Look.box(Color(Look.GOLD, 0.2) if on else Color(Look.SLATE, 0.9), Look.GOLD if on else Color.TRANSPARENT, 5 if on else 0, 24, 24))
	return b


## One power. A tap on its keyword explains, and chooses nothing.
static func _power(play: Control, id: String, on: bool, press: Callable) -> Button:
	var word := [-1]
	var b := _tile(on, func(): if word[0] != Engine.get_process_frames(): press.call())
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 24)
	h.add_theme_constant_override("separation", 22)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Look.icon(Imbue.POWER[id][1], 72))
	var l := Look.rich("[b]%s[/b]" % Words.rules(Imbue.POWER[id][2], 38), 38, Look.PAPER, play.keyword)
	l.meta_clicked.connect(func(_w): word[0] = Engine.get_process_frames())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(l)
	b.add_child(h)
	var fit := func() -> void: b.custom_minimum_size.y = maxf(130.0, h.get_combined_minimum_size().y + 48.0)
	h.minimum_size_changed.connect(fit)
	b.ready.connect(fit)
	return b
