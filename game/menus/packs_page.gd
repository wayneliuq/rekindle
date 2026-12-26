class_name PacksPage
extends RefCounted
## Card packs and today's offer, paid with Sparks, which are only ever earned by playing. One tap buys; a tap on its cards
## shows every card a pack can hold with its chance per draw.

const COLOR := { "rising-tide": Color("6fe0c4"), "firebreak": Color("ff9a4a"), "long-furrow": Color("a8c66c"), "deep-seam": Color("a9d3f2") }
const RARITY := { "Rare": Color("f1c56c"), "Uncommon": Color("9db4ff"), "Common": Color("cfd8dc") }

var part := ""  ## the open pack
var _drawn := []  ## what was just drawn
var _count := 0
var _from_shelf := false  ## bought without looking inside, so Done goes back to the shelf
var _flip := false  ## the drawn cards still have to turn over
var _left: Label


func enter(_c: Castle) -> void:
	_drawn = []


func tick(c: Castle) -> void:
	if is_instance_valid(_left): _left.text = _next_offer()
	if part == "" and Meta.day_key(J.now()) != J.g(c.d.meta.offer, "day"): c.refresh()


func build(c: Castle, box: VBoxContainer) -> void:
	if part == "": _shelf(c, box)
	elif Meta.for_sale().any(func(h): return h.id == part): _hero(c, box)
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
	var shelf := Parts.line([], 20)
	for t in packs:
		var pool: Array = Meta.theme_pool(t.id, m.realms)
		var found := pool.filter(func(x): return _have(c, x.name) > 0.0).size()
		var b := PanelContainer.new()
		b.add_theme_stylebox_override("panel", Look.box(Color(COLOR[t.id].darkened(0.78), 0.96), Color.TRANSPARENT, 0, 28, 20))
		var v := Parts.column(14)
		v.add_child(_best(c, pool, t.id))
		var name := Look.label(t.name, 50, COLOR[t.id], Look.title)
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.custom_minimum_size.y = 150
		var count := Look.label("%d/%d" % [found, pool.size()], 36, Look.DIM, Look.bold)
		for l in [name, count]:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
		for buy in _prices(c, t.id): v.add_child(buy)
		b.add_child(v)
		shelf.add_child(Parts.grow(b))
	box.add_child(shelf)
	if UnlockPage.shows(c.d):
		var more := Parts.line([], 20)
		for t in Meta.THEMES: if t.realm > Dynasty.FREE_REALMS: more.add_child(Parts.grow(UnlockPage.lock(t.name, c.play, COLOR[t.id])))
		box.add_child(more)
	if Dynasty.hero_arrived(c.d): _company(c, box)
	_left = Look.label(_next_offer(), 34, Look.DIM)
	box.add_child(Parts.line([Parts.grow(Look.label("Today's offer", 56, Look.GOLD, Look.title)), Parts.middle(Look.icon("timer", 38)), Parts.middle(_left)], 10))
	var offer: Dictionary = Meta.refresh_offer(m, J.now())
	var grid := Parts.grid()
	for i in offer.cards.size():
		var o: Dictionary = offer.cards[i]
		var own := _have(c, o.name)
		var v := Parts.column(8)
		var have := Parts.line([Look.label("New", 32, Look.GOLD, Look.bold) if not own else Parts.dots(own)])
		have.custom_minimum_size.y = 42
		v.add_child(have)
		var buy := Look.deal(["Bought"] if o.sold else [J.loc(o.price), "@embers"], func(): _buy(c, i), not o.sold, 36)
		buy.custom_minimum_size.y = 92
		v.add_child(Look.off(buy, o.sold or c.d.embers < o.price))
		grid.add_child(Parts.tile(_face(c, o.name), c.show_card.bind(o.name, offer.cards.map(func(y): return y.name)), v))
	box.add_child(grid)


# ---------------- heroes ----------------
## Who can be hired: a tap on the hero shows everything that is sold with them.
func _company(c: Castle, box: VBoxContainer) -> void:
	box.add_child(Parts.title("Heroes"))
	var grid := Parts.grid()
	for h in Meta.for_sale(): grid.add_child(Parts.tile(HeroCard.small(h.id, Heroes.rank_at(h.id, c.play.hero_deeds(h.id))), func(): c.go("packs:" + h.id), _hire(c, h.id, 36)))
	box.add_child(grid)


func _hire(c: Castle, id: String, size: int) -> Button:
	var m: Dictionary = c.d.meta
	var price := Meta.hero_price(m, id)
	if not price: return Look.off(Look.deal(["Complete"], func(): pass, false, size))
	var joined := Meta.has_hero(m, id)
	if Meta.hero_waits(m, id):
		var shut := UnlockPage.lock("Full game" if size > 36 else "", c.play)
		shut.custom_minimum_size.y = 92 if size == 36 else 130
		return shut
	var words := [("Buy  " if not joined else "+8 cards  ") if size > 36 else "", J.loc(price), "@embers"].filter(func(w): return w != "")
	var hire := func():
		if not c.pay(price): return
		Meta.buy_hero(m, id)
		Prefs.buzz(25)
		Sound.play("rare")
		c.changed()
	# without the full game only one can join, so that choice is asked about once more
	var b := Look.deal(words, hire if joined or Dynasty.full else func():
		c.pop.page(true, false, 0.72, false)
		c.pop.head("Choose %s?" % Words.hero(id).name, 80)
		c.pop.say("One of these heroes can join you in the free game, for good. The full game opens all of them.", 40)
		c.pop.row([Look.button("Not now", c.pop.close), Look.button("Choose", func(): c.pop.close(); hire.call())]), true, size)
	b.custom_minimum_size.y = 92 if size == 36 else 130
	return Look.off(b, c.d.embers < price)


## One hero and the 8 cards that come along. All of it is on the page, and nothing is left to chance.
func _hero(c: Castle, box: VBoxContainer) -> void:
	var h := Words.hero(part)
	var id := part
	c.bar.add_child(_title(c, h.pack, "", func(): c.go("packs:")))
	var words := Parts.column(14)
	var name := Look.label(h.name + ", " + h.tag, 46, Look.GOLD, Look.title)
	Look.fit(name, 660)
	words.add_child(name)
	for k in ["Attack", "Trait", "Moves", "Mana"]: words.add_child(Look.rich("[b]%s[/b]  %s" % [k, Words.rules(h.kit[k], 34)], 34, Look.PAPER, c.play.keyword))
	var face := HeroCard.small(id, Heroes.rank_at(id, c.play.hero_deeds(id)), 330.0)
	box.add_child(Parts.plate(Parts.line([Parts.tile(face, func(): c.play.explain_hero(id, [id])), Parts.grow(words)], 28)))
	var list := Cards.of_hero(id)
	var names := list.map(func(x): return x.name)
	var grid := Parts.grid()
	for x in list: grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name, names), Parts.dots(_have(c, x.name))))
	box.add_child(grid)
	var foot := Parts.column(14)
	if not Meta.has_hero(c.d.meta, id): foot.add_child(Parts.note("[center]%s joins you, with 1 of each card. More copies cost %s Sparks a set.[/center]" % [h.name, J.loc(Meta.SET_PRICE)]))
	foot.add_child(_hire(c, id, 44))
	c.foot.add_child(foot)


## A pack's Rare cards, three in a fan, the ones still missing first. A tap looks inside the pack, as the label on them says.
func _best(c: Castle, pool: Array, id: String) -> Control:
	var rare := pool.filter(func(x): return x.rarity == "Rare")
	rare.sort_custom(func(a, b): return [_have(c, a.name), not not a.get("shared"), a.name] < [_have(c, b.name), not not b.get("shared"), b.name])
	var names := rare.map(func(x): return x.name)
	var room := Look.fill(Button.new())
	room.flat = true
	room.focus_mode = Control.FOCUS_NONE
	for look in ["normal", "hover", "pressed"]: room.add_theme_stylebox_override(look, StyleBoxEmpty.new())
	room.custom_minimum_size.y = 312
	room.pressed.connect(func(): c.go("packs:" + id))
	for i in [2, 1, 0]:
		if i >= names.size(): continue
		var f := _face(c, names[i])
		f.set_width(180)
		f.pivot_offset = f.size * Vector2(0.5, 1.0)
		var aside: float = [0.0, -1.0, 1.0][i]
		f.rotation = aside * 0.14
		room.add_child(f)
		room.resized.connect(func(): f.position = Vector2(room.size.x * 0.5 - f.size.x * 0.5 + aside * 36.0, 40.0 + absf(aside) * 8.0))
		if i: f.modulate = Color.WHITE.darkened(0.22)
	var words := PanelContainer.new()
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := Look.box(Color(Look.INK, 0.94), Color(COLOR[id], 0.8), 2, 24, 0)
	box.content_margin_left = 22
	box.content_margin_right = 22
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	words.add_theme_stylebox_override("panel", box)
	words.add_child(Look.label("Look inside", 30, Look.PAPER, Look.bold))
	room.add_child(words)
	room.resized.connect(func(): words.position = Vector2((room.size.x - words.get_combined_minimum_size().x) * 0.5, room.size.y - 44.0))
	return room


static func _next_offer() -> String:
	var t := Time.get_time_dict_from_system()
	return Parts.clock((86400 - t.hour * 3600 - t.minute * 60 - t.second) * 1000.0)


func _face(c: Castle, name: String) -> CardFace:
	return CardFace.small(name, J.s(Cards.ranked_cost(name, Meta.rank_of(c.d.meta, name))), Words.chips(c.next, name))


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
	c.bar.add_child(_title(c, t.name, "%d/%d" % [found, pool.size()], func(): c.go("packs:")))

	# the chance of each kind, for every card in the pack
	var chance := Parts.line([], 40)
	chance.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in [["fresh", Look.GOLD, "new card"], ["copy", Look.PAPER, "another copy"], ["shards", Look.PAPER, "Shards"]]: chance.add_child(Parts.line([Look.label(_pct(odds[k[0]]), 38, k[1], Look.bold), Look.label(k[2], 36, Look.DIM)], 10))
	c.bar.add_child(chance)

	for r in ["Rare", "Uncommon", "Common"]:
		var list := pool.filter(func(x): return x.rarity == r and _have(c, x.name) < Num.N.maxCopies)
		if not list: continue
		list.sort_custom(func(a, b): return [_have(c, a.name), a.name] < [_have(c, b.name), b.name])
		var h := Parts.title(r, _pct(J.find(Meta.ODDS, func(o): return o[0] == r)[1]))
		h.get_child(0).add_theme_color_override("font_color", RARITY[r])
		box.add_child(h)
		var grid := Parts.grid()
		for x in list:
			var own := _have(c, x.name)
			grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name, list.map(func(y): return y.name)), Parts.line([Parts.grow(Look.label(_pct(odds.per[x.name], 1), 34, Look.PAPER, Look.bold)), Parts.dots(own) if own else Look.label("New", 34, Look.GOLD, Look.bold)])))
		box.add_child(grid)

	var three := pool.filter(func(x): return _have(c, x.name) >= Num.N.maxCopies)
	if three:
		box.add_child(Parts.title("Complete"))
		var grid := Parts.grid()
		for x in three: grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name, three.map(func(y): return y.name)), Parts.line([Parts.grow(Look.label(_pct(odds.per[x.name], 1), 34, Look.PAPER, Look.bold)), Look.icon("shards", 34), Look.label("+" + J.s(Meta.shards_for(m, x.name)), 34)], 6)))
		box.add_child(grid)

	# what a pack holds, and the buttons that buy it
	var left: float = 1.0 if m.rarePacks and not m.freePack else Meta.pity_rare(m) - J.nn(m.dry.get(part), 0.0)
	var foot := Parts.column(14)
	foot.add_child(Parts.note("[center]%s cards%s. %s.[/center]" % [J.s(Meta.PACK_SIZE), "" if Meta.theme_complete(m, part) else ", at least 1 new", "Rare within %s packs" % J.s(left) if left > 1.0 else "This one has a Rare"]))
	var row := Parts.line([])
	for buy in _prices(c, part): row.add_child(Parts.grow(buy))
	for b in row.get_children(): b.custom_minimum_size.y = 130
	foot.add_child(row)
	c.foot.add_child(foot)


## The buttons that buy a pack at one tap: one pack, and ten once they can be paid for, so nobody feels they should save up.
func _prices(c: Castle, id: String) -> Array:
	var m: Dictionary = c.d.meta
	if Meta.free_packs(m):
		var free := [_price(["Free pack"], _open.bind(c, 1, id))]
		var many := minf(Meta.PACK_BUNDLE, m.wonPacks)
		if many > 1.0 and not m.freePack: free.append(_price(["%s×  Free" % J.s(many)], _open.bind(c, int(many), id)))
		return free
	var one := Meta.pack_price(m)
	var ten := Meta.pack_price(m, Meta.PACK_BUNDLE)
	var out := [Look.off(_price(["Buy  ", J.loc(one), "@embers"], _open.bind(c, 1, id)), c.d.embers < one)]
	if c.d.embers >= ten: out.append(_price(["%s×  " % J.s(Meta.PACK_BUNDLE), J.loc(ten), "@embers"], _open.bind(c, int(Meta.PACK_BUNDLE), id)))
	return out


static func _price(words: Array, press: Callable) -> Button:
	var b := Look.deal(words, press, true)
	b.custom_minimum_size.y = 104
	return b


func _title(c: Castle, words: String, right: String, back: Callable) -> Control:
	var b := Look.fill(Look.button("‹", back))
	b.custom_minimum_size = Vector2(110, 100)
	var l := Look.label(words, 66, COLOR.get(part, Look.GOLD), Look.title)
	return Parts.line([b, Parts.grow(l), Parts.middle(Look.label(right, 36, Look.DIM))], 24)


func _open(c: Castle, n: int, id: String) -> void:
	var m: Dictionary = c.d.meta
	var first: bool = m.freePack
	var paid: bool = not first and not m.wonPacks
	if first: n = 1
	elif m.wonPacks: m.wonPacks -= n
	elif not c.pay(Meta.pack_price(m, float(n))): return
	m.freePack = false
	_drawn = []
	_from_shelf = part == ""
	part = id
	for i in n:
		if m.rarePacks and not first and not paid:  # a pack from an Omen holds a sure Rare
			m.rarePacks -= 1.0
			m.dry[part] = Meta.pity_rare(m)
		_drawn += Meta.open_pack(m, part, J.u32(J.xor(J.now(), m.packs * 2654435761.0)), first)
	_count = n
	_flip = true
	c.changed()
	c._scroll.set_deferred("scroll_vertical", 0)


# ---------------- what was drawn ----------------
func _opened(c: Castle, box: VBoxContainer) -> void:
	var t: Dictionary = J.find(Meta.THEMES, func(x): return x.id == part)
	var back := func() -> void: c.go("packs:" if _from_shelf else "packs:" + part)
	var name := Look.label("%d packs opened" % _count if _count > 1 else t.name, 66, COLOR.get(part, Look.GOLD), Look.title)
	c.bar.add_child(name)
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
			var under := Parts.line([Parts.middle(Look.label(Cards.CARD[x.name].rarity, 38, RARITY[Cards.CARD[x.name].rarity], Look.bold))], 16)
			under.alignment = BoxContainer.ALIGNMENT_CENTER
			if not x.result is String: under.add_child(Parts.pill(["+" + J.s(x.result), "@shards"], false))
			elif x.result == "new": under.add_child(Parts.pill(["New"]))
			under.custom_minimum_size.y = 54
			var tile := Parts.tile(face, c.show_card.bind(x.name, _drawn.map(func(y): return y.name)), under)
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
			box.add_child(Parts.title("New" if fresh else "Another copy", str(names.size())))
			var grid := Parts.grid()
			for n in names:
				var face := _face(c, n)
				var under := Parts.line([Parts.grow(Look.label("New" if fresh else "+%d" % got[n].n, 34, Look.GOLD if fresh else Look.SEA, Look.bold)), Parts.dots(_have(c, n))])
				grid.add_child(Parts.tile(face, c.show_card.bind(n, names), under))
				if _flip: _turn(c, face, under, delay)
				delay += 0.05
			box.add_child(grid)
	if shards and _count > 1: box.add_child(Parts.plate(Parts.line([Look.icon("shards", 60), Look.label("+%s Shards" % J.loc(shards), 46, Look.PAPER, Look.bold)])))
	_flip = false
	var done := Look.deal(["Done"], back, true, 46)
	done.custom_minimum_size = Vector2(480, 130)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.foot.add_child(done)


## Turns a card over: its back narrows, then the card opens.
func _turn(c: Castle, face: CardFace, under: Control, delay: float) -> void:
	var back := SpoilFace.back(face.size.x)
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
