class_name HeroPage
extends Control
## A hero on the whole screen: the picture, four numbers, how far the next rank is, the ranks and how the hero fights, folded up.
## The heroes at the bottom lead to each other's pages. One button takes this hero into the open deck, one leads to what the hero sells.

const COUNTS := { "brask": "b", "vesper": "p:s" }  ## heroes whose rank counts the same thing as a daily mission

var c: Castle
var id := ""
var fold := -1  ## the rank that is open, 0 = how the hero fights, -1 = none
var _strip: ScrollContainer
var _known := {}  ## the numbers of each hero that was looked at
var _from: Dictionary  ## the siege they go with


static func open(castle: Castle, hero: String) -> void:
	shut(castle)
	var p := new()
	p.name = "HeroPage"
	p.c = castle
	castle.add_child(p)
	castle.move_child(p, castle.pop.get_index())
	p.show_hero(hero)


static func shut(castle: Castle) -> void:
	var p := castle.get_node_or_null("HeroPage")
	if p == null: return
	castle.remove_child(p)
	p.queue_free()  # not at once: the button that shuts the page may be on it


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func leave() -> void:
	visible = false
	c.refresh()
	queue_free()


func show_hero(hero: String) -> void:
	var r := c.pages.deck.rank(c, hero) as int
	if hero != id: fold = mini(r + 1, HeroCard.RANKS) if _here(hero) else 1
	id = hero
	_build(r)


func _here(hero: String) -> bool:
	return Dynasty.heroes_open(c.d).has(hero)


## Health, damage and the rest as they are now in a castle. They only change with the castle's own numbers, and folding a rank open
## builds the page again.
func _numbers() -> Dictionary:
	if not is_same(_from, c.next):
		_from = c.next
		_known = {}
	if not _known.has(id): _known[id] = _count()
	return _known[id]


func _count() -> Dictionary:
	var s: Dictionary = c.play.new_siege("", id)
	return { "health": Look.short(s.hero.max), "damage": Look.short(Heroes.attack(s)), "every": Heroes.every(id), "mana": Heroes.MANA[id] }


func _build(r: int) -> void:
	var slid := _strip.scroll_horizontal if _strip and is_instance_valid(_strip) else -1
	Look.clear(self)
	var h := Words.hero(id)
	var here := _here(id)
	var ground := ColorRect.new()
	ground.color = Look.INK
	add_child(ground)
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var high := clampf(size.y * 0.42, 700.0, 1150.0)
	add_child(_picture(Vector2(size.x, high), here))
	var all := Parts.column(22)
	add_child(all)
	all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	all.offset_left = Look.EDGE
	all.offset_right = -Look.EDGE
	all.offset_top = high - 200.0
	all.offset_bottom = -56
	var who := Parts.column(0)
	who.add_child(Look.label(h.name, 104, Look.PAPER, Look.title))
	who.add_child(Parts.line([Look.label(h.tag, 42, Look.HERO_PALE, Look.bold)] + ([Parts.pill(["Rank %d" % r])] if here else []), 24))
	all.add_child(who)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 16
	all.add_child(scroll)
	var box := Parts.column(22)
	box.mouse_filter = MOUSE_FILTER_PASS
	scroll.add_child(box)
	box.add_child(_stats())
	if here: box.add_child(_task(h, r))
	else: box.add_child(Look.rich("[center]%s[/center]" % ("" if h.get("pack") else h.unlock), 38, Look.DIM))
	var folds := Parts.column(10)
	for k in h.skills: _row(folds, int(k.rank), k.name, int(k.rank) <= r and here, func() -> Array:
		return [Words.rules(k.text, 36) + ("  [b]+1 spell and +1 equip[/b]" if k.rank > maxf(1.0, r) else "")], r)
	_row(folds, 0, "How %s fights" % h.name, true, func() -> Array:
		return h.kit.keys().map(func(k): return "[b]%s[/b]  %s" % [k, Words.rules(h.kit[k], 36)]), r)
	box.add_child(folds)
	all.add_child(_others(slid))
	var acts := [_act(h, here), HeroShop.door(c, id, 46) if here and Castle.tab_open(c.d, "packs") else null].filter(func(b): return b != null)
	for b in acts: b.custom_minimum_size.x = maxf(480.0, b.custom_minimum_size.x)
	var row := Parts.line(acts)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if acts: all.add_child(row)
	add_child(_back())


## The hero, fading into the page.
func _picture(room: Vector2, here: bool) -> Control:
	var pic := Control.new()
	pic.size = room
	pic.draw.connect(func():
		var t := HeroCard.portrait(id)
		pic.draw_texture_rect_region(t, Rect2(Vector2.ZERO, room), DeckTile.part(t, room, 0.1), Color.WHITE if here else Color(0.62, 0.62, 0.7))
		var clear := Color(Look.INK, 0.0)
		pic.draw_polygon([Vector2(0, room.y * 0.5), Vector2(room.x, room.y * 0.5), room, Vector2(0, room.y)], [clear, clear, Look.INK, Look.INK]))
	pic.mouse_filter = MOUSE_FILTER_IGNORE
	return pic


func _stats() -> Control:
	var n := _numbers()
	var stats := Parts.line([], 12)
	var list := [["health", n.health, "Health"], ["mana", "1 in %ss" % J.s(n.mana), "Mana"]]
	if n.damage != "0": list = [list[0], ["damage", n.damage, "Damage"], ["timer", "%ss" % J.s(n.every), "Per attack"], list[1]]
	for x in list:
		var v := Parts.column(0)
		var top := Parts.line([Look.icon(x[0], 46), Look.label(x[1], 46, Look.PAPER, Look.bold)], 8)
		top.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(top)
		var l := Look.label(x[2], 32, Look.DIM)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		stats.add_child(Parts.grow(v))
	return Parts.plate(stats)


func _back() -> Button:
	var back := Look.fill(Look.button("", leave), Color(Look.INK, 0.72), 30)
	back.name = "Back"
	back.position = Vector2(Look.EDGE, 120)
	back.size = Vector2(110, 110)
	back.draw.connect(func(): back.draw_polyline([Vector2(64, 32), Vector2(41, 55), Vector2(64, 78)], Look.PAPER, 8.0, true))
	return back


## What brings the next rank, and a daily mission that counts the same thing.
func _task(h: Dictionary, r: int) -> Control:
	var v := Parts.column(10)
	var done: float = c.play.hero_deeds(id)
	var steps: Array = Heroes.RANKS[id]
	var line := func(words: String, far: String, share: float, color: Color) -> void:
		v.add_child(Parts.line([Parts.grow(Look.fit(Look.label(words, 40, Look.PAPER, Look.bold), 700.0)), Look.label(far, 38, Look.DIM)]))
		v.add_child(Parts.bar(share, color))
	var low := func(words: String) -> String: return words.left(1).to_lower() + words.substr(1)
	if r < steps.size():
		var share: float = (done - steps[r - 1]) / (steps[r] - steps[r - 1])
		line.call("Rank %d: %s" % [r + 1, low.call(h.deed)], "%s / %s" % [Look.short(done), Look.short(steps[r])], share, Look.GOLD)
	else: v.add_child(Look.label("Highest rank", 40, Look.GOLD, Look.bold))
	if COUNTS.has(id) and Missions.is_open(c.d):
		var s = null if c.play.ended else c.play.s
		for m in c.d.missions.daily:
			if m == null or m.done >= 0.0 or Missions.MISSION[m.id].get("key") != COUNTS[id]: continue
			var x: Dictionary = Missions.MISSION[m.id]
			var have := Missions.have(c.d, m, s)
			line.call("Today: " + low.call(Missions.text(m)), "%s / %s" % [Look.short(have), Look.short(x.n)], have / x.n, Look.SEA)
	return Parts.plate(v)


func _row(box: VBoxContainer, key: int, words: String, bright: bool, inside: Callable, r: int) -> void:
	var on := fold == key
	var b := Look.fill(Look.button("", func():
		fold = -1 if on else key
		_build(r)), Color(Look.PANEL, 0.94), 20)
	b.custom_minimum_size.y = 96
	var color := Look.PAPER if bright else Look.DIM
	var l := Parts.line([], 20)
	if key: l.add_child(Look.label(str(key), 42, Look.GOLD if bright else Look.DIM, Look.bold))
	l.add_child(Parts.grow(Look.label(words, 42, color, Look.bold)))
	l.add_child(Look.label("−" if on else "+", 48, Look.DIM, Look.bold))
	box.add_child(Parts.inside(b, l, 28))
	if not on: return
	for t in inside.call():
		var m := MarginContainer.new()
		m.mouse_filter = MOUSE_FILTER_IGNORE
		for side in ["left", "right"]: m.add_theme_constant_override("margin_" + side, 28)
		m.add_child(Look.rich(t, 36, Look.PAPER if bright else Look.DIM, c.play.keyword))
		box.add_child(m)


## All heroes: who joined first, then who can come. One a realm brings lies face down until then, and turns over once.
func _others(slid: int) -> Control:
	_strip = Parts.strip(264)
	var row := Parts.line([], 18)
	var here := Dynasty.heroes_open(c.d)
	var rest: Array = J.data("heroes.json").map(func(h): return h.id).filter(func(x): return not here.has(x))
	for x in here + rest:
		var joined: bool = here.has(x)
		var sold: bool = Words.hero(x).get("pack") != null
		var face := HeroCard.small(x, c.pages.deck.rank(c, x), 176.0, not joined and not sold)
		if x == id: face.mark = Look.GOLD
		elif not joined and sold: face.modulate = Color(0.6, 0.6, 0.68)
		if joined and x != "tallow" and Dynasty.learn(c.d, "hero:" + x) and not Prefs.v.calm: face.turn_up()
		row.add_child(Parts.tile(face, show_hero.bind(x)))
	var m := MarginContainer.new()
	m.mouse_filter = MOUSE_FILTER_PASS
	for side in ["left", "right", "top", "bottom"]: m.add_theme_constant_override("margin_" + side, 10)
	m.add_child(row)
	_strip.add_child(m)
	_to.call_deferred(slid, (here + rest).find(id))
	return _strip


func _to(slid: int, i: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(_strip): _strip.scroll_horizontal = slid if slid >= 0 else maxi(0, i * 194 - 400)


func _act(h: Dictionary, here: bool) -> Button:
	if here:
		if Decks.open(c.d).hero == id: return null
		return Look.deal(["Take " + h.name], func():
			c.pages.deck.did(c, func(): Decks.open(c.d).hero = id)
			leave()
			c.pages.deck.say("%s joins %s" % [h.name, Decks.open(c.d).name], c.pages.deck.undo), true, 46)
	if h.get("pack") and Meta.hero_waits(c.d.meta, id): return UnlockPage.lock("Full game", c.play)
	if h.get("pack") and Castle.tab_open(c.d, "packs"): return Look.deal([J.loc(Meta.HERO_PRICE), "@embers"], c.go.bind("packs:" + id), true, 46)
	return null
