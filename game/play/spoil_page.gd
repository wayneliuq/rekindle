class_name SpoilPage
## The pages of a spoil: what is on offer, and which card to remove. `play` is play.gd.

static func show(play: Control) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	var p: Dictionary = s.sp.picks[0]
	sheet.page(false)
	sheet.head(p.label)
	if Dynasty.learn(play.d, "spoils"): sheet.say("Take one to keep until this castle falls.", 40)
	for i in p.offers.size():
		var o: Dictionary = p.offers[i]
		var it := _words(s, o)
		_slam(sheet.offer(SpoilFace.of(s, o), it.name, it.get("kind", ""), it.text, it.get("chips", []), play._take.bind(i), play.keyword, false, [it.pill]), i)
	var shards := int(Spoils.worth(p))
	sheet.row([Look.button("Later", sheet.close), Look.deal(["Skip for +%d" % shards, "@shards"] if shards else ["Skip"], play._take.bind(-1))])


## An offer drops onto the page, one after another, and the page's light answers each.
static func _slam(b: Button, i: int) -> void:
	if Prefs.v.calm: return
	b.modulate = Color(1, 1, 1, 0)
	b.item_rect_changed.connect(func() -> void: b.pivot_offset = b.size * 0.5)
	var t := b.create_tween()
	t.tween_interval(0.12 + 0.16 * i)
	t.tween_callback(func() -> void:
		b.scale = Vector2.ONE * 1.5
		b.z_index = 1)
	t.tween_property(b, "modulate", Color.WHITE, 0.08)
	t.parallel().tween_property(b, "scale", Vector2.ONE, 0.17).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_callback(func() -> void:
		b.z_index = 0
		b.modulate = Color(1.7, 1.55, 1.25)
		Sound.play("build"))
	t.tween_property(b, "modulate", Color.WHITE, 0.3)
	t.parallel().tween_property(b, "scale", Vector2.ONE * 0.97, 0.05)
	t.tween_property(b, "scale", Vector2.ONE, 0.12)


static func _words(s: Dictionary, o: Dictionary) -> Dictionary:
	match o.t:
		"card": return { "pill": "Borrowed", "name": o.name, "kind": Words.type_line(s, o.name), "text": Words.rules(Words.now_text(s, o.name), 35) }
		"temper": return { "pill": "Tempered", "name": o.name, "kind": "All your copies, 1.5× stronger", "text": Words.rules(Words.now_text(s, o.name), 35),
			"chips": Words.tempers(s, o.name) }
		"burn": return { "pill": "Remove", "name": o.name if o.name else "A card you choose",
			"text": "Take one copy out, so you draw your best cards more often." }
		"heir": return { "pill": "Relic", "name": Spoils.HEIR[o.id].name, "text": Words.relic(o.id, 35) }
	return { "pill": "One-time", "name": o.name, "kind": Words.type_line(s, o.name), "text": Words.rules(Words.now_text(s, o.name), 35) }


## Every card of this siege, by where it is. The one tapped leaves at once.
static func remove(play: Control, offer: int) -> void:
	var s: Dictionary = play.s
	var sheet: Sheet = play.sheet
	sheet.page(true, false, 0.72, false)
	sheet.head("Remove a card", 76)
	for p in Spoils.places(s):
		if p[1].is_empty(): continue
		sheet.add(Look.label("%s (%d)" % [p[0], p[1].size()], 40, Look.GOLD, Look.bold))
		var many := {}
		for c in p[1]: many.get_or_add(c.name, []).append(c.uid)
		for n in Look.in_order(many.keys()):
			var title: String = n + (" ×%d" % many[n].size() if many[n].size() > 1 else "")
			sheet.offer(SpoilFace.of(s, { "t": "card", "name": n }), title, Words.type_line(s, n), "", [], play._take.bind(offer, { "uid": many[n][0] }))
	sheet.act(Look.button("Back", play._show_bonus))
