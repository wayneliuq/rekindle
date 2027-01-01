class_name OmenList
## How far each Omen is toward its five marks, outside a siege: a row on the castle page for the last one, and a part of the Chronicle
## with all of them.

## The Omen of the siege being fought, or "".
static func fought(c: Castle) -> String:
	return "" if c.play.ended else c.play.s.omen


## The last Omen and the prizes of its marks: won, next, still to come. A tap leads to all Omens. Null before the first Omen.
static func row(c: Castle) -> Button:
	var id: String = c.d.omens.last
	if not id or not Castle.tab_open(c.d, "book"): return null
	var b := Look.fill(Look.button("", c.go.bind("book:omens")), Color(Look.PANEL, 0.94), 24)
	b.name = "OmenRow"
	b.custom_minimum_size.y = 128
	var h := Parts.line([Look.icon("omen-" + id, 84), Parts.grow(Look.fit(Look.label(Omens.NAME[id], 44, Look.PAPER, Look.bold), 330.0))], 20)
	var chips := Parts.line([], 10)
	for i in Prizes.MARKS.size(): chips.add_child(_chip(c, id, i))
	h.add_child(Parts.middle(chips))
	Parts.inside(b, h, 22, 18)
	return b


static func _chip(c: Castle, id: String, i: int) -> Control:
	var at := Prizes.marks(c.d, id)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", OmenPage.mark_box(i < at, i == at))
	p.custom_minimum_size = Vector2(116, 88)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var prize := Parts.line(OmenPage.prize(Prizes.MARKS[i], 0.72), 4)
	prize.alignment = BoxContainer.ALIGNMENT_CENTER
	prize.modulate.a = 0.45 if i < at else 1.0
	p.add_child(prize)
	if i == at and fought(c) == id:
		var bar := Parts.bar(Prizes.part(c.d, c.play.s), Look.GOLD, 10.0)
		bar.size_flags_vertical = Control.SIZE_SHRINK_END
		p.add_child(bar)
	return p


## All Omens: those met in this life with their marks, then the ones not chosen yet.
static func build(c: Castle, box: VBoxContainer) -> void:
	var met := Prizes.met(c.d)
	for id in met: box.add_child(_omen(c, id))
	var rest := Omens.ORDER.filter(func(id): return not met.has(id) and Prizes.is_open(id))
	if rest:
		box.add_child(Parts.title("Not chosen yet"))
		var g := Parts.pairs()
		for id in rest:
			var b := Look.fill(Look.button("", _explain.bind(c, id)), Color(Look.PANEL, 0.94), 24)
			b.custom_minimum_size.y = 128
			var words := Look.fit(Look.label(Omens.NAME[id], 42, Look.PAPER, Look.bold), 340.0)
			Parts.inside(b, Parts.line([Look.icon("omen-" + id, 84), Parts.grow(words)], 20), 22, 18)
			g.add_child(Parts.grow(b))
		box.add_child(g)
	if UnlockPage.shows(c.d): box.add_child(OmenPage.more(c.play))


static func _omen(c: Castle, id: String) -> Control:
	var on := fought(c) == id
	var v := Parts.column(18)
	var head := Look.fill(Look.button("", _explain.bind(c, id)))
	head.custom_minimum_size.y = 100
	var far := Look.label(OmenPage.so_far(c.d, id), 38, Look.GREEN if Prizes.finished(c.d, id) else Look.DIM, Look.bold)
	Parts.inside(head, Parts.line([Look.icon("omen-" + id, 92), Parts.grow(Look.label(Omens.NAME[id], 46, Look.PAPER, Look.bold)), far], 22), 0, 0)
	v.add_child(head)
	v.add_child(OmenPage.marks(c.d, id, c.play.s.lived0 if on else 0.0, OmenPage.prize_page.bind(c.play)))
	if on and not Prizes.finished(c.d, id):
		var left := Look.label("%s to the next mark" % Flow.clock(ceilf(Prizes.to_next(c.d, c.play.s))), 36, Look.GOLD, Look.bold)
		v.add_child(Parts.line([Parts.middle(Parts.bar(Prizes.part(c.d, c.play.s), Look.GOLD)), left], 24))
	return Parts.plate(v)


static func _explain(c: Castle, id: String) -> void:
	c.play.explain(Omens.NAME[id], [Omens.says(c.next, id), Omens.ALWAYS])
