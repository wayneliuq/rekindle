class_name PacksPage
extends CastlePage
## Card packs, heroes and today's offer, paid with Sparks, which are only ever earned by playing. One tap buys; a tap on its cards
## shows every card a pack can hold with its chance per draw. `part` is the pack or the hero that is open.

const COLOR := { "rising-tide": Color("6fe0c4"), "firebreak": Color("ff9a4a"), "long-furrow": Color("a8c66c"), "deep-seam": Color("a9d3f2") }
const RARITY := { "Rare": Color("f1c56c"), "Uncommon": Color("9db4ff"), "Common": Color("cfd8dc") }

const ONE := "One of these heroes can join you in the free game, for good."

var _drawn := []  ## what was just drawn
var _count := 0
var _from_shelf := false  ## bought without looking inside, so Done goes back to the shelf
var _left: Label


func enter(_c: Castle) -> void:
	_drawn = []


func tick(c: Castle) -> void:
	if is_instance_valid(_left): _left.text = _next_offer()
	if part == "" and J.day(J.now()) != J.g(c.d.meta.offer, "day"): c.refresh()


func build(c: Castle, box: VBoxContainer) -> void:
	if part == "": _shelf(c, box)
	elif Dynasty.heroes_open(c.d).has(part): HeroShop.build(c, box, part)
	elif Meta.for_sale().any(func(h): return h.id == part): _hero(c, box)
	elif _drawn: _opened(c, box)
	else: _pack(c, box)


static func _have(c: Castle, name: String) -> float:
	return Meta.owned(c.d.meta, name)


static func _pct(x: float, digits := 0) -> String:
	return ("%." + str(digits) + "f%%") % (x * 100.0)


# ---------------- the shelf ----------------
func _shelf(c: Castle, box: VBoxContainer) -> void:
	var m: Dictionary = c.d.meta
	var packs: Array = Meta.themes_for(m)
	packs.reverse()
	var shelf := Parts.line([], 20)
	for t in packs: shelf.add_child(Parts.grow(_wrapper(c, t)))
	box.add_child(shelf)
	if UnlockPage.shows(c.d):
		var more := Parts.line([], 20)
		for t in Meta.THEMES: if t.realm > Dynasty.FREE_REALMS: more.add_child(Parts.grow(UnlockPage.lock(t.name, c.play, COLOR[t.id])))
		box.add_child(more)
	if Dynasty.hero_arrived(c.d): _company(c, box)
	_today(c, box)


## One pack on the shelf: its best cards, how many of them are owned, and the prices.
func _wrapper(c: Castle, t: Dictionary) -> Control:
	var pool: Array = Meta.theme_pool(t.id, c.d.meta.realms)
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
	return b


func _today(c: Castle, box: VBoxContainer) -> void:
	_left = Look.label(_next_offer(), 34, Look.DIM)
	var title := Look.label("Today's offer", 56, Look.GOLD, Look.title)
	box.add_child(Parts.line([Parts.grow(title), Parts.middle(Look.icon("timer", 38)), Parts.middle(_left)], 10))
	var offer: Dictionary = Meta.refresh_offer(c.d.meta, J.now())
	var grid := Parts.grid()
	for i in offer.cards.size():
		var o: Dictionary = offer.cards[i]
		var own := _have(c, o.name)
		var v := Parts.column(8)
		var have := Parts.line([_owned(own, 32)])
		have.custom_minimum_size.y = 42
		v.add_child(have)
		var buy := Look.deal(["Bought"] if o.sold else [J.loc(o.price), "@embers"], func(): _buy(c, i), not o.sold, 36)
		buy.custom_minimum_size.y = 92
		v.add_child(Look.off(buy, o.sold or c.d.embers < o.price))
		grid.add_child(Parts.tile(_face(c, o.name), c.show_card.bind(o.name, offer.cards.map(func(y): return y.name)), v))
	box.add_child(grid)


# ---------------- heroes ----------------
## First the heroes who are with you, each with a shop, then who can be hired: a tap on those shows everything that comes along.
func _company(c: Castle, box: VBoxContainer) -> void:
	box.add_child(Parts.title("Heroes", "" if Dynasty.full or not _chooses(c) else ONE))
	var grid := Parts.grid()
	var here := Dynasty.heroes_open(c.d)
	for id in here + Meta.for_sale().map(func(h): return h.id).filter(func(x): return not here.has(x)):
		var face := HeroCard.small(id, Heroes.rank_at(id, c.play.hero_deeds(id)))
		grid.add_child(Parts.tile(face, c.go.bind("packs:" + id), HeroShop.door(c, id, 36) if here.has(id) else _hire(c, id, 36)))
	box.add_child(grid)


## Is the one hero of the free game still to be chosen?
static func _chooses(c: Castle) -> bool:
	return not Dynasty.full and Meta.for_sale().any(func(h): return not Meta.has_hero(c.d.meta, h.id) and not Meta.hero_waits(c.d.meta, h.id))


func _hire(c: Castle, id: String, size: int) -> Button:
	var m: Dictionary = c.d.meta
	if Meta.hero_waits(m, id):
		var shut := UnlockPage.lock("Full game" if size > 36 else "", c.play)
		shut.custom_minimum_size.y = 92 if size == 36 else 130
		return shut
	var words := ["Buy  " if size > 36 else "", J.loc(Meta.HERO_PRICE), "@embers"].filter(func(w): return w != "")
	var hire := func():
		if not Meta.hire(c.d, id): return
		Prefs.buzz(25)
		Sound.play("rare")
		c.changed()
	# without the full game only one can join, so that choice takes two taps
	var b := Look.deal(words, hire, true, size) if Dynasty.full else Parts.twice(words, hire, true, size)
	b.custom_minimum_size.y = 92 if size == 36 else 130
	return Look.off(b, c.d.embers < Meta.HERO_PRICE)


## A hero who can be hired and the cards that come along. All of it is on the page, and nothing is left to chance.
func _hero(c: Castle, box: VBoxContainer) -> void:
	var h := Words.hero(part)
	var id := part
	c.bar.add_child(_title(h.pack, "", func(): c.go("packs:")))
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
	box.add_child(Parts.title("%s brings 1 of each" % h.name))
	box.add_child(grid)
	var also := Meta.stock(c.d.meta, id).map(func(x): return x.name)
	if also:
		box.add_child(Parts.title("Also in %s's shop" % h.name))
		var more := Parts.grid()
		for n in also: more.add_child(Parts.tile(_face(c, n), c.show_card.bind(n, also), Parts.dots(_have(c, n))))
		box.add_child(more)
	var foot := Parts.column(14)
	var joins := "%s joins you and opens a shop that sells cards for Shards." % h.name
	if _chooses(c): joins += " " + ONE
	foot.add_child(Parts.note("[center]%s[/center]" % joins))
	foot.add_child(_hire(c, id, 44))
	c.foot.add_child(foot)


## A pack's Rare cards, three in a fan, the ones still missing first. A tap looks inside the pack, as the label on them says.
func _best(c: Castle, pool: Array, id: String) -> Control:
	var rare := pool.filter(func(x): return x.rarity == "Rare")
	rare.sort_custom(func(a, b): return [_have(c, a.name), not not a.get("shared"), a.name] < [_have(c, b.name), not not b.get("shared"), b.name])
	var names := rare.map(func(x): return x.name)
	var room := Parts.bare(c.go.bind("packs:" + id))
	room.custom_minimum_size.y = 312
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
	return CardFace.small(c.next, name, J.s(Cards.ranked_cost(name, Meta.rank_of(c.d.meta, name))), Words.chips(c.next, name))


func _buy(c: Castle, i: int) -> void:
	if not Meta.buy_offer(c.d, i): return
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
	c.bar.add_child(_title(t.name, "%d/%d" % [found, pool.size()], func(): c.go("packs:")))

	# the chance of each kind, for every card in the pack
	var chance := Parts.line([], 40)
	chance.alignment = BoxContainer.ALIGNMENT_CENTER
	for k in [["fresh", Look.GOLD, "new card"], ["copy", Look.PAPER, "another copy"], ["shards", Look.PAPER, "Shards"]]:
		chance.add_child(Parts.line([Look.label(_pct(odds[k[0]]), 38, k[1], Look.bold), Look.label(k[2], 36, Look.DIM)], 10))
	c.bar.add_child(chance)

	for r in ["Rare", "Uncommon", "Common"]:
		var list := pool.filter(func(x): return x.rarity == r and _have(c, x.name) < Num.N.maxCopies)
		if not list: continue
		list.sort_custom(func(a, b): return [_have(c, a.name), a.name] < [_have(c, b.name), b.name])
		var h := Parts.title(_rares(r, list), _pct(J.find(Meta.ODDS, func(o): return o[0] == r)[1]))
		h.get_child(0).add_theme_color_override("font_color", RARITY[r])
		box.add_child(h)
		var grid := Parts.grid()
		for x in list:
			var under := Parts.line([_odds(odds, x.name), _owned(_have(c, x.name), 34)])
			grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name, list.map(func(y): return y.name)), under))
		box.add_child(grid)

	var three := pool.filter(func(x): return _have(c, x.name) >= Num.N.maxCopies)
	if three:
		box.add_child(Parts.title("Complete"))
		var grid := Parts.grid()
		for x in three:
			var under := Parts.line([_odds(odds, x.name), Look.icon("shards", 34), Look.label("+" + J.s(Meta.shards_for(m, x.name)), 34)], 6)
			grid.add_child(Parts.tile(_face(c, x.name), c.show_card.bind(x.name, three.map(func(y): return y.name)), under))
		box.add_child(grid)

	# what a pack holds, and the buttons that buy it
	var left: float = 1.0 if m.rarePacks and not m.freePack else Meta.pity_rare(m) - J.nn(m.dry.get(part), 0.0)
	var foot := Parts.column(14)
	var fresh := "" if Meta.theme_complete(m, part) else ", at least 1 new"
	var rare := "Rare within %s packs" % J.s(left) if left > 1.0 else "This one has a Rare"
	foot.add_child(Parts.note("[center]%s cards%s. %s.[/center]" % [J.s(Meta.PACK_SIZE), fresh, rare]))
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


## The chance of a card in a pack.
func _odds(odds: Dictionary, name: String) -> Control: return Parts.grow(Look.label(_pct(odds.per[name], 1), 34, Look.PAPER, Look.bold))


## How many copies you have; "New" for none.
func _owned(n: float, size: int) -> Control:
	if n: return Parts.dots(n)
	return Look.label("New", size, Look.GOLD, Look.bold)


func _title(words: String, right: String, back: Callable) -> Control:
	var b := Look.fill(Look.button("‹", back))
	b.custom_minimum_size = Vector2(110, 100)
	var l := Look.label(words, 66, COLOR.get(part, Look.GOLD), Look.title)
	return Parts.line([b, Parts.grow(l), Parts.middle(Look.label(right, 36, Look.DIM))], 24)


func _open(c: Castle, n: int, id: String) -> void:
	var drawn := Meta.open_packs(c.d, id, n, J.now())
	if not drawn: return
	_drawn = drawn
	_count = int(drawn.size() / Meta.PACK_SIZE)
	_from_shelf = part == ""
	part = id
	c.changed(0)
	if Prefs.v.calm: Sound.play("rare" if _drawn.any(func(x): return Cards.CARD[x.name].rarity == "Rare") else "flip")
	else: PackOpening.open(c, part, COLOR[part], _drawn)


# ---------------- what was drawn ----------------
func _opened(c: Castle, box: VBoxContainer) -> void:
	var t: Dictionary = J.find(Meta.THEMES, func(x): return x.id == part)
	var back := func() -> void: c.go("packs:" if _from_shelf else "packs:" + part)
	var name := Look.label("%d packs opened" % _count if _count > 1 else t.name, 66, COLOR.get(part, Look.GOLD), Look.title)
	c.bar.add_child(name)
	var haul := PackHaul.new(_drawn)
	if haul.fresh:
		_heading(box, "New", _kept(haul.fresh))
		# new cards are large, as long as they don't make a long page
		box.add_child(_shown(c, haul.fresh, 2 if haul.fresh.size() <= 4 else 3 if haul.fresh.size() <= 9 else 4, true))
	if haul.copies:
		_heading(box, "More copies", _kept(haul.copies))
		box.add_child(_shown(c, haul.copies, 6, false))
	if haul.melted:
		_heading(box, "Turned into Shards", _drawn.size() - _kept(haul.fresh) - _kept(haul.copies))
		var stack := Parts.bare(c.show_card.bind(haul.melted[0], haul.melted))
		var its := _melt(c, haul, 200.0)
		stack.custom_minimum_size = its.get_combined_minimum_size()
		stack.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(its)
		box.add_child(stack)
	var done := Look.deal(["Done"], back, true, 46)
	done.custom_minimum_size = Vector2(480, 130)
	done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	c.foot.add_child(done)


## The heading over cards of one rarity: epic cards are among the Rares, and come as often as those.
static func _rares(rarity: String, among: Array) -> String:
	return "Rare and Epic" if among.any(func(x): return Epic.is_epic(x.name)) else rarity


static func _kept(list: Array) -> int:
	return list.reduce(func(sum, x): return sum + x.n, 0)


static func _heading(box: VBoxContainer, words: String, n: int) -> void:
	box.add_child(Parts.title(words, str(n)))


## The cards of one group. New ones say how rare they are; the others stand close together and say how many copies came.
func _shown(c: Castle, list: Array, columns: int, new: bool) -> GridContainer:
	var grid := Parts.grid(columns)
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var gap := 24.0 if new else 10.0
	grid.add_theme_constant_override("h_separation", int(gap))
	if not new: grid.add_theme_constant_override("v_separation", 14)
	var width := minf(400.0, (c.size.x - 2.0 * Look.EDGE - gap * (columns - 1)) / columns)
	var names := list.map(func(x): return x.name)
	for x in list:
		var face := _face(c, x.name)
		face.set_width(width)
		var under := Parts.line([], 6)
		if new: under.add_child(Look.label(Words.rarity(x.name), 38 if width > 300.0 else 32, RARITY[x.rarity], Look.bold))
		else: under.add_child(Look.label("+%d" % x.n, 32, Look.SEA, Look.bold))
		under.add_child(Parts.grow(Control.new()))
		under.add_child(Parts.dots(_have(c, x.name)))
		grid.add_child(Parts.tile(face, c.show_card.bind(x.name, names), under))
	return grid


## Everything that turned into Shards: one stack with its finest card on top, and the Shards it gave.
func _melt(c: Castle, haul: PackHaul, width: float) -> VBoxContainer:
	const STEP := Vector2(16, 7)
	var pile := Control.new()
	pile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pile.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var some := haul.melted.slice(0, 5)
	for i in range(some.size() - 1, -1, -1):
		var face := _face(c, some[i])
		face.set_width(width)
		face.position = STEP * i
		face.modulate = Color.WHITE.darkened(0.12 * i)
		pile.add_child(face)
	pile.custom_minimum_size = CardFace.SMALL * width / CardFace.SMALL.x + STEP * (some.size() - 1)
	var gain := Parts.pill(["+" + J.s(haul.shards), "@shards"])
	gain.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var v := Parts.column(16)
	v.add_child(pile)
	v.add_child(gain)
	return v
