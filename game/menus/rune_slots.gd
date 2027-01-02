class_name RuneSlots
## On a card's page: a slot for each copy of a card of rank 3, and below the loose runes that fit. A tap on a slot shows that copy, a tap
## on a rune puts it in at once. It is free and can be swapped at any time, so nothing asks.

const SLOT := 150.0


static func plate(c: Castle, key: String, among: Array) -> Control:
	var m: Dictionary = c.d.meta
	var name := Runes.card_of(key)
	var v := Parts.column(20)
	if Meta.rank_of(m, name) < Runes.RANK:
		v.add_child(Parts.note("At rank 3 each copy of this card has a slot for a rune.", 36))
		return _framed(v)
	var row := Parts.line([], 18)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var chosen := false
	for k in [name] + Runebook.on_card(m, name):
		for i in int(Runebook.copies(m, k)):
			row.add_child(_slot(Runes.rune_of(k), k == key and not chosen, c.show_card.bind(k, _with(among, key, k))))
			if k == key: chosen = true
	v.add_child(row)
	var fit := Runes.all().filter(func(r): return Runebook.can_put(m, key, r.name))
	fit.reverse()  # the strongest first
	if fit:
		var tray := HFlowContainer.new()
		tray.alignment = FlowContainer.ALIGNMENT_CENTER
		for side in ["h_separation", "v_separation"]: tray.add_theme_constant_override(side, 10)
		for r in fit: tray.add_child(RuneStone.button(r.name, 124.0, int(Runebook.loose(m, r.name)), _put.bind(c, key, r.name, among)))
		v.add_child(tray)
	else: v.add_child(Parts.note("[center]You have no loose rune that fits this card.[/center]", 36))
	var acts := Parts.line([], 24)
	acts.alignment = BoxContainer.ALIGNMENT_CENTER
	if Runes.rune_of(key): acts.add_child(Look.deal(["Take off"], _put.bind(c, key, "", among), false, 40))
	acts.add_child(Look.deal(["Make runes"], func():
		c.pop.close()
		c.go("lab:runes"), false, 40))
	v.add_child(acts)
	return _framed(v)


static func _framed(v: Control) -> Control:
	var p := Parts.plate(v, Color.TRANSPARENT, Color(Look.PANEL, 0.96))
	p.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.custom_minimum_size.x = 1000.0
	return p


static func _put(c: Castle, key: String, id: String, among: Array) -> void:
	var now := Runebook.put(c.d, key, id)
	if not now: return
	Prefs.buzz(18)
	Sound.play("lift")
	c.pages.deck.history.clear()  # a step back would bring a card that is no more
	c.changed()
	var still := Runebook.copies(c.d.meta, key) > 0.0
	c.show_card(now, _with(among, key, now) if still else among.map(func(k): return now if k == key else k))


## The cards a swipe goes through, with this one behind the other.
static func _with(among: Array, key: String, now: String) -> Array:
	if among.has(now) or not among.has(key): return among
	var out := among.duplicate()
	out.insert(out.find(key) + 1, now)
	return out


## A hole with a rim of metal, or the stone in it.
static func _slot(id: String, on: bool, press: Callable) -> Button:
	if id: return RuneStone.button(id, SLOT, 1, press, on)
	var b := Parts.bare(press)
	b.custom_minimum_size = Vector2(SLOT, SLOT)
	b.draw.connect(func():
		var m := b.size * 0.5
		if on: b.draw_style_box(Look.flat(Color(Look.GOLD, 0.16), Look.GOLD, 4, 30), Rect2(Vector2.ZERO, b.size))
		b.draw_circle(m, 56.0, Color("6e5a3c"), true, -1, true)
		b.draw_arc(m, 54.0, PI * 0.95, PI * 1.75, 32, Color("c9a974"), 4.0, true)
		b.draw_circle(m, 47.0, Color("0d1319"), true, -1, true)
		b.draw_arc(m, 45.0, -PI * 0.05, PI * 0.75, 32, Color("3d4954"), 4.0, true))
	return b
