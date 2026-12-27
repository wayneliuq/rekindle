class_name Castle
extends Control
## The menus: a full screen over the battle with tabs at the bottom. Each tab is a page in its own file; this file owns which one is
## open and what the pages share. A tab shows once the first hours reach it, so nothing locked is ever on screen.

signal left  ## back to what is underneath

const TABS := [["home", "Castle", "house"], ["deck", "Deck", "cards"], ["packs", "Packs", "spoils"], ["lab", "Laboratory", "research"], ["book", "Chronicle", "chronicle"]]

var play: Control  ## play.gd: the running game, for what reaches past the menus (saving, the next castle, lines on screen)
var d: Dictionary
var next: Dictionary  ## a siege as the next castle would start it, so cards show the numbers they will have
var tab := "home"
var pages := {}
var pop := Sheet.new()
var bar := VBoxContainer.new()  ## stays at the top of a page
var foot := VBoxContainer.new()  ## stays at the bottom of a page
var _page := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _top := HBoxContainer.new()
var _tabs := HBoxContainer.new()
var _tabbar: PanelContainer
var _all := VBoxContainer.new()
var _view := TextureRect.new()
var earned := Hall.new()  ## what stands and hangs in the hall
var _tick := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	pages = { "home": HomePage.new(), "deck": DeckPage.new(), "packs": PacksPage.new(), "lab": LabPage.new(), "book": BookPage.new() }
	var ground := ColorRect.new()
	ground.color = Look.INK
	ground.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(ground)
	# the hall inside the castle's walls
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_view.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_view.modulate = Color(0.24, 0.28, 0.34)
	_view.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_view)
	_view.add_child(earned)
	add_child(_all)
	_all.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_all.offset_left = Look.EDGE
	_all.offset_right = -Look.EDGE
	_all.offset_top = 120
	_all.offset_bottom = -56
	_all.add_theme_constant_override("separation", 22)
	_tabbar = Parts.plate(_tabs)
	_tabbar.get_theme_stylebox("panel").set_content_margin_all(8)
	for n in [_top, bar, _scroll, foot, _tabbar]: _all.add_child(n)
	for n in [bar, foot]: n.add_theme_constant_override("separation", 16)
	_top.add_theme_constant_override("separation", 20)
	_tabs.add_theme_constant_override("separation", 12)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 16
	_scroll.add_child(_page)
	_page.size_flags_horizontal = SIZE_EXPAND_FILL
	_page.size_flags_vertical = SIZE_EXPAND_FILL
	_page.mouse_filter = MOUSE_FILTER_PASS
	_page.add_theme_constant_override("separation", 26)
	add_child(pop)


# ---------------- opening and moving about ----------------
func open(where := "home") -> void:
	visible = true
	_view.texture = Art.hall(play.s.realm)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.14)
	renew()
	go(where)


func close() -> void:
	pop.close()
	HeroPage.shut(self)
	PackOpening.shut(self)
	visible = false
	left.emit()


## Goes to a tab, or to a part of one ("lab:research").
func go(where: String) -> void:
	HeroPage.shut(self)
	PackOpening.shut(self)
	pages.deck._hush()
	tab = where.get_slice(":", 0)
	if where.contains(":"): pages[tab].part = where.get_slice(":", 1)
	pages[tab].enter(self)
	refresh()
	_scroll.scroll_vertical = 0


## Draws the open page again and stays where it was scrolled to.
func refresh() -> void:
	var at := _scroll.scroll_vertical
	for n in [_page, bar, foot]: Look.clear(n)
	_view.modulate = Color.WHITE if tab == "home" else Color(0.16, 0.19, 0.24)
	_head()
	earned.fill(d, play.s.realm)
	pages[tab].build(self, _page)
	_draw_tabs()
	bar.visible = bar.get_child_count() > 0
	foot.visible = foot.get_child_count() > 0
	await get_tree().process_frame
	_scroll.scroll_vertical = at


## After anything that changes cards, skills or research: save, count deeds, and work out the numbers again. Skills, research and
## ranks work at once in the siege being fought; a changed deck comes with the next castle.
func changed() -> void:
	Deeds.check_deeds(d)
	Missions.check(d, null if play.ended else play.s)
	play.study()
	play.save()
	renew()
	refresh()


func renew() -> void:
	next = play.new_siege()


func scroll_to(n: Control) -> void:
	await get_tree().process_frame
	_scroll.ensure_control_visible(n)


func pay(sparks: float) -> bool:
	if d.embers + 1e-9 < sparks: return false
	d.embers -= sparks
	return true


# ---------------- what is open, and what waits there ----------------
static func tab_open(dy: Dictionary, id: String) -> bool:
	match id:
		"deck": return Dynasty.learned(dy, "deck") or Dynasty.learned(dy, "ranks")
		"packs": return Dynasty.learned(dy, "shop")
		"lab": return part_open(dy, "skills") or part_open(dy, "research")
		"book": return Unlocks.is_open(dy, "chronicle")
	return true


static func part_open(dy: Dictionary, id: String) -> bool:
	return Dynasty.learned(dy, id)


## What waits behind a tab, as Parts.badge() takes it.
static func waits(dy: Dictionary, id: String) -> String:
	if not tab_open(dy, id): return ""
	var m: Dictionary = dy.meta
	match id:
		"packs": return "Free" if Meta.free_packs(m) else ""
		"deck": return Parts.DOT if DeckPage.met(dy) else ""
		"lab":
			return Parts.DOT if part_waits(dy, "skills") or part_waits(dy, "research") else ""
		"book": return Parts.DOT if dy.claim or Missions.waiting(dy) else ""
		"home": return Parts.DOT if Dynasty.can_reincarnate(dy) else ""
	return ""


static func part_waits(dy: Dictionary, id: String) -> String:
	if not part_open(dy, id): return ""
	if id == "skills": return Parts.DOT if Meta.points_free(dy.meta, dy.level) > 0.0 else ""
	return "Free" if Meta.first_project_free(dy.meta) else ""


static func anything_waits(dy: Dictionary) -> bool:
	return TABS.any(func(t): return waits(dy, t[0]) != "")


# ---------------- the frame around every page ----------------
func _head() -> void:
	Look.clear(_top)
	if pages[tab].has_method("head"):  # a page with a line of its own at the top
		pages[tab].head(self, _top)
		_top.add_child(_cross())
		return
	if tab == "home": _top.add_child(Parts.middle(Look.gear(pages.home.settings.bind(self))))
	var name_: String = "" if tab == "home" else TABS.filter(func(t): return t[0] == tab)[0][1]
	var l := Look.label(name_, 84, Look.GOLD, Look.title)
	l.clip_text = true
	_top.add_child(Parts.grow(l))
	for w in [["embers", d.embers, "sparks"], ["shards", d.meta.shards, "shards"]]:
		if w[2] == "shards" and not d.meta.shards and not Dynasty.learned(d, "shop"): continue
		var b := Look.deal(["@" + w[0], Look.short(floorf(w[1]))], play.explain_wallet.bind(w[2]))
		Look.fill(b)
		b.custom_minimum_size.y = 92
		_top.add_child(Parts.middle(b))
	if tab == "home": return  # its own button leads back
	_top.add_child(_cross())


func _cross() -> Control:
	var x := Look.fill(Look.deal(["@close"], close))
	x.custom_minimum_size = Vector2(100, 92)
	return Parts.middle(x)


## The button of a tab, or null while that tab is not there.
func tab_button(id: String) -> Control:
	var open_ := TABS.filter(func(t): return tab_open(d, t[0]))
	var i := open_.map(func(t): return t[0]).find(id)
	return _tabs.get_child(i) if open_.size() > 1 and i >= 0 and i < _tabs.get_child_count() else null


func _draw_tabs() -> void:
	Look.clear(_tabs)
	var open := TABS.filter(func(t): return tab_open(d, t[0]))
	_tabbar.visible = open.size() > 1
	for t in open:
		var b := Look.button("", go.bind(t[0]))
		b.custom_minimum_size.y = 140
		var v := Parts.column(4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		var i := Look.icon(t[2], 62)
		i.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(i)
		var l := Look.label(t[1], 30, Look.GOLD if t[0] == tab else Look.PAPER, Look.bold)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		b.add_child(v)
		Look.fill(b, Color(Parts.ON, 0.6) if t[0] == tab else Color.TRANSPARENT, 18)
		var w := waits(d, t[0])
		if w: Parts.badge(b, w)
		_tabs.add_child(Parts.grow(b))


func _process(dt: float) -> void:
	if not visible: return
	if pages[tab].has_method("frame"): pages[tab].frame(dt)
	_tick += dt
	if _tick < 0.25: return
	_tick = 0.0
	pages[tab].tick(self)


# ---------------- one card, whole ----------------
## A card with its ranks, how many are in the deck, and Rank up.
## One card whole. `among` are the names a swipe goes through.
func show_card(name: String, among := []) -> void:
	var m: Dictionary = d.meta
	var rank := Meta.rank_of(m, name)
	var own: float = J.nn(m.owned.get(name), 0.0)
	var box := pop.page(true, true, 0.86)
	var all := J.once(among) if among.has(name) else [name]
	var cost_of := func(at: int) -> String: return J.s(Cards.ranked_cost(all[at], Meta.rank_of(m, all[at])))
	CardFace.page(pop, next, all, all.find(name), func(at: int) -> String: return all[at], cost_of, play.keyword, func(to: int): show_card(all[to], all))
	if not own:
		pop.say("You don't own this card yet.", 38, Look.DIM)
	else:
		if tab_open(d, "deck"):
			var again := func(): refresh(); show_card(name, among)
			var rows := [pages.deck.counter(self, name, again)]
			if Dynasty.hero_arrived(d) and Heroes.fits(name): rows.append(pages.deck.hero_counter(self, name, again))
			var with: Array = pages.deck.partners(self, name)
			if with: rows.append(Look.deal(["Goes with this", str(with.size())], func():
				pop.close()
				pages.deck.mate = name
				go("deck")))
			for r in rows:
				r.size_flags_horizontal = SIZE_SHRINK_CENTER
				box.add_child(r)
		var cost = Meta.rank_cost(name, rank + 1.0)
		if cost:
			var up := Look.deal(["Rank %s for" % J.s(rank + 1.0), J.s(cost.shards), "@shards", J.loc(cost.embers), "@embers"], func(): _rank_up(name, among), true)
			if m.shards < cost.shards or d.embers < cost.embers:
				pop.act(Look.off(up))
				var have := Parts.line([Look.label("You have " + J.loc(floorf(m.shards)), 34, Look.DIM), Look.icon("shards", 36), Look.label(J.loc(floorf(d.embers)), 34, Look.DIM), Look.icon("embers", 36)], 10)
				have.alignment = BoxContainer.ALIGNMENT_CENTER
				box.add_child(have)
			else: pop.act(up)


func _rank_up(name: String, among: Array) -> void:
	var m: Dictionary = d.meta
	var to := Meta.rank_of(m, name) + 1.0
	var cost = Meta.rank_cost(name, to)
	if cost == null or m.shards < cost.shards or not pay(cost.embers): return
	m.shards -= cost.shards
	m.ranks[name] = to
	Prefs.buzz(25)
	Sound.play("learn")
	changed()
	show_card(name, among)
