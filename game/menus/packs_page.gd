class_name PacksPage
extends RefCounted
## Card packs and today's offer, paid with Sparks, which are only ever earned by playing. An open pack shows every card in it with
## its chance per draw before anything is bought.

const COLOR := { "rising-tide": Color("6fe0c4"), "firebreak": Color("ff9a4a"), "long-furrow": Color("a8c66c") }
const RARITY := { "Rare": Color("f1c56c"), "Uncommon": Color("9db4ff"), "Common": Color("cfd8dc") }

var part := ""  ## the open pack
var _full := false  ## cards you have three of are shown too
var _drawn := []  ## what was just drawn
var _count := 0
var _flip := false  ## the drawn cards still have to turn over
var _left: Label


func enter(_c: Castle) -> void:
	_full = false
	_drawn = []


func tick(c: Castle) -> void:
	if is_instance_valid(_left): _left.text = _next_offer()
	if part == "" and Meta.day_key(J.now()) != J.g(c.d.meta.offer, "day"): c.refresh()


func build(c: Castle, box: VBoxContainer) -> void:
	if part == "": _shelf(c, box)
	elif _drawn: _opened(c, box)
	else: _pack(c, box)


static func _have(c: Castle, name: String) -> float:
	return J.nn(c.d.meta.owned.get(name), 0.0)


static func _pct(x: float, digits := 0) -> String:
	return ("%." + str(digits) + "f%%") % (x * 100.0)


# ---------------- the shelf ----------------
func _shelf(c: Castle, box: VBoxContainer) -> void:
	var m: Dictionary = c.d.meta
	var packs: Array = Meta.themes_for(m)
	packs.reverse()
	for t in packs:
		var pool: Array = Meta.theme_pool(t.id, m.realms)
		var found := pool.filter(func(x): return _have(c, x.name) > 0.0).size()
		var b := Look.button("", func(): c.go("packs:" + t.id))
		b.custom_minimum_size.y = 430
		for state in ["normal", "hover"]: b.add_theme_stylebox_override(state, Look.box(Color(COLOR[t.id].darkened(0.78), 0.96), COLOR[t.id], 4, 28, 30))
		var back := _back(300)
		back.rotation = -0.06
		back.position = Vector2(40, 24)
		b.add_child(back)
		var v := Parts.column(12)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 390
		v.offset_right = -40
		v.add_child(Look.label(t.blurb, 34, Look.DIM))
		v.add_child(Look.label(t.name, 84, COLOR[t.id], Look.title))
		v.add_child(Parts.bar(float(found) / pool.size(), COLOR[t.id]))
		v.add_child(Look.label("%d of %d cards owned" % [found, pool.size()], 34, Look.DIM))
		v.add_child(Look.label("Free", 46, Look.GOLD, Look.bold) if m.freePack else Parts.line([Look.icon("embers", 46), Look.label(J.loc(Meta.pack_price(m)), 46, Look.PAPER, Look.bold)], 10))
		b.add_child(v)
		box.add_child(b)
	_left = Look.label(_next_offer(), 34, Look.DIM)
	_left.size_flags_vertical = Control.SIZE_SHRINK_END
	box.add_child(Parts.line([Look.label("Today's offer", 56, Look.GOLD, Look.title), _left]))
	var offer: Dictionary = Meta.refresh_offer(m, J.now())
	var grid := Parts.grid()
	for i in offer.cards.size():
		var o: Dictionary = offer.cards[i]
		var own := _have(c, o.name)
		var v := Parts.column(8)
		var have := Parts.line([Look.label("new", 32, Look.GOLD, Look.bold) if not own else Parts.dots(own)])
		have.custom_minimum_size.y = 42
		v.add_child(have)
		var buy := Look.deal(["Bought"] if o.sold else [J.loc(o.price), "@embers"], func(): _buy(c, i), not o.sold, 36)
		buy.custom_minimum_size.y = 92
		v.add_child(Look.off(buy, o.sold or c.d.embers < o.price))
		grid.add_child(Parts.tile(_face(c, o.name), c.show_card.bind(o.name), v))
	box.add_child(grid)
	box.add_child(Parts.note("Each pack has %s cards. When you get more than %s copies of a card, the extra copies melt into Shards, which rank cards up." % [J.s(Meta.PACK_SIZE), J.s(Num.N.maxCopies)]))


static func _next_offer() -> String:
	var t := Time.get_time_dict_from_system()
	return "new cards in " + Parts.clock((86400 - t.hour * 3600 - t.minute * 60 - t.second) * 1000.0)


func _face(c: Castle, name: String) -> CardFace:
	return CardFace.small(name, J.s(Cards.ranked_cost(name, Meta.rank_of(c.d.meta, name))), Words.chips(c.next, name))


func _back(width: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.tex("ui/card-back.webp")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = CardFace.SMALL * width / CardFace.SMALL.x
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _buy(c: Castle, i: int) -> void:
	var o: Dictionary = c.d.meta.offer.cards[i]
	if o.sold or not c.pay(o.price): return
	o.sold = true
	Meta.add_card(c.d.meta, o.name)
	Prefs.buzz(20)
	Sound.play("coins")
	c.changed()


# ---------------- one pack ----------------
func _pack(c: Castle, box: VBoxContainer) -> void:
	var m: Dictionary = c.d.meta
	var t: Dictionary = J.find(Meta.THEMES, func(x): return x.id == part)
	var pool: Array = Meta.theme_pool(part, m.realms)
	var odds: Dictionary = Meta.draw_odds(m, part)
	var found := pool.filter(func(x): return _have(c, x.name) > 0.0).size()
	c.bar.add_child(_title(c, t.name, "%d of %d owned" % [found, pool.size()], func(): c.go("packs:")))

	var chance := Parts.column(14)
	chance.add_child(Look.label("Each draw gives you", 36, Look.DIM))
	var stack := Parts.line([], 4)
	var words := Parts.line([], 34)
	for k in [["fresh", Look.GOLD, "new card"], ["copy", Look.SEA, "another copy"], ["shards", Color("8b9aa6"), "Shards"]]:
		if odds[k[0]] > 0.0:
			var p := Panel.new()
			p.custom_minimum_size.y = 30
			p.size_flags_stretch_ratio = odds[k[0]]
			p.add_theme_stylebox_override("panel", Look.box(k[1], Color.TRANSPARENT, 0, 6))
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			stack.add_child(Parts.grow(p))
		words.add_child(Parts.line([Look.label(_pct(odds[k[0]]), 38, k[1], Look.bold), Look.label(k[2], 36)], 10))
	chance.add_child(stack)
	chance.add_child(words)
	box.add_child(Parts.plate(chance))

	var three := pool.filter(func(x): return _have(c, x.name) >= Num.N.maxCopies)
	if three:
		box.add_child(Look.button("Hide the cards you have %s of" % J.s(Num.N.maxCopies) if _full else "Show the %s you have %s of" % [Parts.plural(three.size(), "card"), J.s(Num.N.maxCopies)], func(): _full = not _full; c.refresh()))
		if _full:
			box.add_child(Parts.title("Three copies", "drawing these gives Shards"))
			var grid := Parts.grid()
			for x in three: grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name), Parts.line([Parts.grow(Look.label(_pct(odds.per[x.name], 1), 34, Look.PAPER, Look.bold)), Look.icon("shards", 34), Look.label("+" + J.s(Meta.shards_for(m, x.name)), 34)], 6)))
			box.add_child(grid)
	for r in ["Rare", "Uncommon", "Common"]:
		var list := pool.filter(func(x): return x.rarity == r and _have(c, x.name) < Num.N.maxCopies)
		if not list: continue
		list.sort_custom(func(a, b): return [_have(c, a.name), a.name] < [_have(c, b.name), b.name])
		var h := Parts.title(r, "%s of draws" % _pct(J.find(Meta.ODDS, func(o): return o[0] == r)[1]))
		h.get_child(0).add_theme_color_override("font_color", RARITY[r])
		box.add_child(h)
		var grid := Parts.grid()
		for x in list:
			var own := _have(c, x.name)
			grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name), Parts.line([Parts.grow(Look.label(_pct(odds.per[x.name], 1), 34, Look.PAPER, Look.bold)), Parts.dots(own) if own else Look.label("new", 34, Look.GOLD, Look.bold)])))
		box.add_child(grid)

	# what a pack holds, and the buttons that buy it
	var left: float = Meta.pity_rare(m) - J.nn(m.dry.get(part), 0.0)
	var foot := Parts.column(14)
	foot.add_child(Parts.note("%s draws per pack%s. %s" % [J.s(Meta.PACK_SIZE), "" if Meta.theme_complete(m, part) else ", with at least one card you don't own", "A Rare is guaranteed within %s packs." % J.s(left) if left > 1.0 else "The next pack has a Rare."]))
	var row := Parts.line([])
	if m.freePack: row.add_child(Parts.grow(Look.deal(["Open your free pack"], func(): _open(c, 1), true, 46)))
	else:
		var one := Meta.pack_price(m)
		var ten := Meta.pack_price(m, Meta.PACK_BUNDLE)
		var b := Look.deal(["1 pack  ", J.loc(one), "@embers"], func(): _open(c, 1), true)
		row.add_child(Parts.grow(Look.off(b, c.d.embers < one)))
		# ten packs show only once they can be paid for, so nobody feels they should save up
		if c.d.embers >= ten: row.add_child(Parts.grow(Look.deal(["%s packs  " % J.s(Meta.PACK_BUNDLE), J.loc(ten), "@embers"], func(): _open(c, int(Meta.PACK_BUNDLE)), true)))
	for b in row.get_children(): b.custom_minimum_size.y = 130
	foot.add_child(row)
	c.foot.add_child(Parts.plate(foot))


func _title(c: Castle, words: String, right: String, back: Callable) -> Control:
	var b := Look.button("‹", back)
	b.custom_minimum_size = Vector2(110, 100)
	var l := Look.label(words, 66, COLOR.get(part, Look.GOLD), Look.title)
	return Parts.line([b, Parts.grow(l), Parts.middle(Look.label(right, 36, Look.DIM))], 24)


func _open(c: Castle, n: int) -> void:
	var m: Dictionary = c.d.meta
	var first: bool = m.freePack
	if first: n = 1
	elif not c.pay(Meta.pack_price(m, float(n))): return
	m.freePack = false
	_drawn = []
	for i in n: _drawn += Meta.open_pack(m, part, J.u32(J.xor(J.now(), m.packs * 2654435761.0)), first)
	_count = n
	_flip = true
	c.changed()
	c._scroll.set_deferred("scroll_vertical", 0)


# ---------------- what was drawn ----------------
func _opened(c: Castle, box: VBoxContainer) -> void:
	var t: Dictionary = J.find(Meta.THEMES, func(x): return x.id == part)
	var back := func() -> void: _drawn = []; c.refresh()
	c.bar.add_child(_title(c, "%d packs opened" % _count if _count > 1 else t.name, "", back))
	var got := {}
	var shards := 0.0
	for x in _drawn:
		if x.result is float or x.result is int: shards += x.result
		elif _count > 1:
			if not got.has(x.name): got[x.name] = { "n": 0, "fresh": false }
			got[x.name].n += 1
			got[x.name].fresh = got[x.name].fresh or x.result == "new"
	if Prefs.v.calm: _flip = false
	var delay := 0.15
	if _count == 1:
		# one pack: its cards large, two by two
		var grid := Parts.grid(2)
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", 70)
		for x in _drawn:
			var face := _face(c, x.name)
			face.set_width(400)
			var what := Look.label("New card" if x.result is String and x.result == "new" else "Another copy" if x.result is String else "+%s Shards" % J.s(x.result), 40, Look.GOLD if x.result is String and x.result == "new" else Look.PAPER, Look.bold)
			what.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var rarity := Look.label(Cards.CARD[x.name].rarity, 34, RARITY[Cards.CARD[x.name].rarity])
			rarity.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var under := Parts.column(2)
			under.add_child(what)
			under.add_child(rarity)
			var tile := Parts.tile(face, c.show_card.bind(x.name), under)
			grid.add_child(tile)
			if _flip: _turn(c, face, under, delay)
			delay += 0.28
		box.add_child(grid)
	else:
		for fresh in [true, false]:
			var names := got.keys().filter(func(n): return got[n].fresh == fresh)
			if not names: continue
			var order := ["Rare", "Uncommon", "Common"]
			names.sort_custom(func(a, b): return [order.find(Cards.CARD[a].rarity), a] < [order.find(Cards.CARD[b].rarity), b])
			box.add_child(Parts.title("New" if fresh else "Another copy", Parts.plural(names.size(), "card")))
			var grid := Parts.grid()
			for n in names:
				var face := _face(c, n)
				var under := Parts.line([Parts.grow(Look.label("new" if fresh else "+%d" % got[n].n, 34, Look.GOLD if fresh else Look.SEA, Look.bold)), Parts.dots(_have(c, n))])
				grid.add_child(Parts.tile(face, c.show_card.bind(n), under))
				if _flip: _turn(c, face, under, delay)
				delay += 0.05
			box.add_child(grid)
	if shards and _count > 1: box.add_child(Parts.plate(Parts.line([Look.icon("shards", 60), Look.label("+%s Shards" % J.loc(shards), 46, Look.PAPER, Look.bold), Look.label("from fourth copies", 34, Look.DIM)])))
	_flip = false
	var row := [Parts.grow(Look.button("Back to the pack", back))]
	if Castle.tab_open(c.d, "deck"): row.append(Parts.grow(Look.deal(["Edit deck"], func(): c.go("deck"), true)))
	c.foot.add_child(Parts.line(row))


## Turns a card over: its back narrows, then the card opens.
func _turn(c: Castle, face: CardFace, under: Control, delay: float) -> void:
	var back := _back(face.size.x)
	back.pivot_offset = back.size * 0.5
	face.get_parent().add_child(back)
	face.pivot_offset = face.size * 0.5
	face.scale.x = 0.0
	under.modulate.a = 0.0
	var tw := c.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(back, "scale:x", 0.0, 0.13).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(Prefs.buzz.bind(8))
	tw.tween_callback(Sound.play.bind("rare" if Cards.CARD[face.data.name].rarity == "Rare" else "flip"))
	tw.tween_property(face, "scale:x", 1.0, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(under, "modulate:a", 1.0, 0.12)
