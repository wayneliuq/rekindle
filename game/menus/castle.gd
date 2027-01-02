class_name Castle
extends Control
## The menus: a full screen over the battle with tabs at the bottom. Each tab is a page in its own file; this file owns which one is
## open and what the pages share. A tab shows once the first hours reach it, so nothing locked is ever on screen.

signal left  ## back to what is underneath

const TABS := [["home", "Castle", "house"], ["deck", "Deck", "cards"], ["packs", "Packs", "spoils"], ["lab", "Laboratory", "research"],
	["book", "Chronicle", "chronicle"]]

var play: Control  ## play.gd: the running game, for what reaches past the menus (saving, the next castle, lines on screen)
var d: Dictionary
var next: Dictionary:  ## a siege as the next castle would start it, so cards show the numbers they will have
	get:
		if next.is_empty(): next = play.new_siege()
		return next
var tab := "home"
var pages := {}
var pop := Sheet.new()
var gains := Gains.new()  ## what was claimed, on its way to where it is kept
var bar := VBoxContainer.new()  ## stays at the top of a page
var foot := VBoxContainer.new()  ## stays at the bottom of a page
var _page := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _cross_button: Button
var _top := HBoxContainer.new()
var _tabs := HBoxContainer.new()
var _tabbar: PanelContainer
var _all := VBoxContainer.new()
var _view := TextureRect.new()
var earned := Hall.new()  ## what stands and hangs in the hall
var _tick := 0.0
var _touched := false  ## a finger is down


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
	gains.castle = self
	add_child(gains)
	add_child(pop)


# ---------------- opening and moving about ----------------
## `at_once`: nothing of the battle shines through any more, only the page itself comes up.
func open(where := "home", at_once := false) -> void:
	visible = true
	var comes: CanvasItem = self
	if at_once: comes = _all
	comes.modulate.a = 0.0
	create_tween().tween_property(comes, "modulate:a", 1.0, 0.3 if at_once else 0.14)
	renew()
	go(where)


func close() -> void:
	pop.close()
	gains.done()
	HeroPage.shut(self)
	PackOpening.shut(self)
	pages[tab].leave()
	visible = false
	play.home = false
	play.prepare()
	left.emit()


## Away from a page: to where the player came from, the battle or the castle page after a siege.
func back() -> void:
	if play.home: go("home")
	else: close()


## Goes to a tab, or to a part of one ("lab:research").
func go(where: String) -> void:
	HeroPage.shut(self)
	PackOpening.shut(self)
	pages[tab].leave()
	var was := _place(tab)
	tab = where.get_slice(":", 0)
	if tab == "home": play.prepare()
	if where.contains(":"): pages[tab].part = where.get_slice(":", 1)
	pages[tab].enter(self)
	refresh(0)
	if _place(tab) != was and not Prefs.v.calm: _slide(signf(_place(tab) - was))


func _place(id: String) -> int:
	return TABS.map(func(t): return t[0]).find(id)


## The new page comes in from the side its tab is on.
func _slide(side: float) -> void:
	_scroll.modulate.a = 0.0
	var t := create_tween().set_parallel()
	t.tween_property(_scroll, "modulate:a", 1.0, 0.14)
	t.tween_property(_scroll, "position:x", 0.0, 0.18).from(90.0 * side).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)


## Draws the open page again. It stays where it was scrolled to unless `at` says otherwise.
func refresh(at := _scroll.scroll_vertical) -> void:
	for n in [_page, bar, foot]: Look.clear(n)
	_view.modulate = Color.WHITE if tab == "home" else Color(0.16, 0.19, 0.24)
	_head()
	_view.texture = Art.hall(play.s.realm)
	earned.fill(d, play.s.realm)
	pages[tab].build(self, _page)
	_draw_tabs()
	bar.visible = bar.get_child_count() > 0
	foot.visible = foot.get_child_count() > 0
	await get_tree().process_frame
	_scroll.scroll_vertical = at


## After anything that changes cards, skills or research: save, count deeds, and work out the numbers again. Skills, research and
## ranks work at once in the siege being fought; a changed deck comes with the next castle.
func changed(at := _scroll.scroll_vertical) -> void:
	Deeds.check_deeds(d)
	Missions.check(d, null if play.ended else play.s)
	play.study()
	if tab == "home": play.prepare()
	play.save()
	renew()
	if not pages[tab].update(self):
		refresh(at)
		return
	_head()
	_draw_tabs()


## The numbers of the next castle may have changed. They are worked out again when something shows them.
func renew() -> void:
	next = {}


# ---------------- what is open, and what waits there ----------------
static func tab_open(dy: Dictionary, id: String) -> bool:
	match id:
		"deck": return Dynasty.learned(dy, "deck") or Dynasty.learned(dy, "ranks")
		"packs": return Dynasty.learned(dy, "shop")
		"lab": return ["skills", "research", "runes"].any(func(p): return part_open(dy, p))
		"book": return Unlocks.is_open(dy, "chronicle")
	return true


static func part_open(dy: Dictionary, id: String) -> bool:
	if id == "runes": return Dynasty.learned(dy, "ranks") and Runebook.is_open(dy.meta)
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
		"book": return Parts.DOT if Deeds.waiting(dy) or Missions.waiting(dy) else ""
		"home": return Parts.DOT if Dynasty.can_reincarnate(dy) else ""
	return ""


static func part_waits(dy: Dictionary, id: String) -> String:
	if not part_open(dy, id) or id == "runes": return ""
	if id == "skills": return Parts.DOT if Meta.points_free(dy.meta, dy.level) > 0.0 else ""
	return "Free" if Meta.first_project_free(dy.meta) else ""


static func anything_waits(dy: Dictionary) -> bool:
	return TABS.any(func(t): return waits(dy, t[0]) != "")


# ---------------- the frame around every page ----------------
func _head() -> void:
	Look.clear(_top)
	if pages[tab].head(self, _top):
		_top.add_child(_cross())
		return
	if tab == "home": _top.add_child(Parts.middle(Look.gear(pages.home.settings.bind(self))))
	var name_: String = "" if tab == "home" else TABS.filter(func(t): return t[0] == tab)[0][1]
	var l := Look.label(name_, 84, Look.GOLD, Look.title)
	l.clip_text = true
	_top.add_child(Parts.grow(l))
	for w in [["embers", "sparks"], ["shards", "shards"]]:
		if w[1] == "shards" and not d.meta.shards and not Dynasty.learned(d, "shop"): continue
		var b := Look.deal(["@" + w[0], in_purse(w[0])], play.explain_wallet.bind(w[1]))
		gains.purse[w[0]] = [b, b.get_child(0).get_child(1)]
		Look.fill(b)
		b.custom_minimum_size.y = 92
		_top.add_child(Parts.middle(b))
	if tab == "home": return  # its own button leads back
	_top.add_child(_cross())


## What the purse says there is. What still flies there comes later.
func in_purse(what: String) -> String:
	return Look.short(floorf(gains.counted(what, d.embers if what == "embers" else d.meta.shards)))


## Where the open page begins, under what stays at the top.
func top_y() -> float:
	return _all.offset_top


func _cross() -> Control:
	var x := Look.fill(Look.deal(["@close"], back))
	x.custom_minimum_size = Vector2(100, 92)
	_cross_button = x
	return Parts.middle(x)


## The button of a tab, or null while that tab is not there.
func tab_button(id: String) -> Control:
	var open_ := TABS.filter(func(t): return tab_open(d, t[0]))
	var i := open_.map(func(t): return t[0]).find(id)
	return _tabs.get_child(i) if open_.size() > 1 and i >= 0 and i < _tabs.get_child_count() else null


func _draw_tabs() -> void:
	Look.clear(_tabs)
	var there := TABS.filter(func(t): return tab_open(d, t[0]))
	_tabbar.visible = there.size() > 1
	for t in there:
		var b := Look.button("", go.bind(t[0]))
		b.custom_minimum_size.y = 140
		var v := Parts.column(4)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		var i := Look.icon(t[2], 62)
		i.size_flags_horizontal = SIZE_SHRINK_CENTER
		v.add_child(i)
		var l := Look.label(t[1], 30, Look.GOLD if t[0] == tab else Look.PAPER, Look.bold)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		Parts.inside(b, v)
		Look.fill(b, Color(Parts.ON, 0.6) if t[0] == tab else Color.TRANSPARENT, 18)
		var w := waits(d, t[0])
		if w: Parts.badge(b, w)
		_tabs.add_child(Parts.grow(b))


func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT: _touched = ev.pressed


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]: _touched = false  # a call can swallow the end of a touch


func _process(dt: float) -> void:
	if not visible: return
	_tick += dt
	if _tick < 0.25 or _touched: return  # a button is never swapped under a finger
	_tick = 0.0
	pages[tab].tick(self)


# ---------------- one card, whole ----------------
## A card with its ranks, its runes, how many are in the deck, and Rank up. `key` is the card as a deck names it, and `among` are those a
## swipe goes through.
func show_card(key: String, among := []) -> void:
	var m: Dictionary = d.meta
	var name := Runes.card_of(key)
	var rank := Meta.rank_of(m, name)
	var own := Meta.owned(m, name)
	var box := pop.page(true, true, 0.86)
	var all := J.once(among) if among.has(key) else [key]
	var cost_of := func(at: int) -> String: return Runes.printed(all[at], Meta.rank_of(m, Runes.card_of(all[at])))
	CardFace.page(pop, next, all, all.find(key), func(at: int) -> String: return Runes.card_of(all[at]), cost_of, play.keyword,
		func(to: int): show_card(all[to], all), func(at: int) -> Dictionary: return Runes.seen(all[at]))
	if not own:
		pop.say("You don't own this card yet.", 38, Look.DIM)
	else:
		if part_open(d, "runes") and Runes.takes(name): box.add_child(RuneSlots.plate(self, key, all))
		if tab_open(d, "deck"):
			var again := func(): refresh(); show_card(key, among)
			var rows := [pages.deck.counter(self, key, again)]
			if Dynasty.hero_arrived(d) and Heroes.fits(key): rows.append(pages.deck.hero_counter(self, name, again))
			var with: Array = pages.deck.partners(self, name)
			if with: rows.append(Look.deal(["Goes with this", str(with.size())], func():
				pop.close()
				pages.deck.show_partners(name)
				go("deck")))
			for r in rows:
				r.size_flags_horizontal = SIZE_SHRINK_CENTER
				box.add_child(r)
		var cost = Meta.rank_cost(name, rank + 1.0)
		if cost:
			var words := ["Rank %s for" % J.s(rank + 1.0), J.s(cost.shards), "@shards", J.loc(cost.embers), "@embers"]
			var up := Look.deal(words, _rank_up.bind(key, among), true)
			if m.shards < cost.shards or d.embers < cost.embers:
				pop.act(Look.off(up))
				var have := Parts.line([Look.label("You have " + J.loc(floorf(m.shards)), 34, Look.DIM), Look.icon("shards", 36),
					Look.label(J.loc(floorf(d.embers)), 34, Look.DIM), Look.icon("embers", 36)], 10)
				have.alignment = BoxContainer.ALIGNMENT_CENTER
				box.add_child(have)
			else: pop.act(up)
	CardFace.evolutions(pop, next, name, play.keyword)


func _rank_up(key: String, among: Array) -> void:
	if not Meta.rank_up(d, Runes.card_of(key)): return
	Prefs.buzz(25)
	Sound.play("learn")
	changed()
	show_card(key, among)
