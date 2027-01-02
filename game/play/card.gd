class_name CardFace
extends Control
## One card. Small in the hand (picture, cost, name, numbers), or whole with its rules text.

const SMALL := Vector2(250, 345)
const WORDS := Rect2(160, 976, 652, 220)  ## where a whole card's rules text may lie
const SCROLLS := Vector2(548, 158)  ## the room between the scrolls in the corners below, and how far down they begin
const WHOLE := Vector2(972, 1332)  ## the frame picture's own size; everything on a whole card is placed on it

const RANKS := 3

var data := {}  ## name, rune, rank (stones), cost, look (cheap, dear, hot or ""), chips, poor, wait, mark, ghost (it Fades), seconds to "rest" or to "recast"
var _sig := ""
var _foil: Foil
var _flames: Flames
static var _picture := RegEx.create_from_string("\\[img[^\\]]*\\][^\\[]*\\[/img\\]")
static var _tag := RegEx.create_from_string("\\[[^\\]]*\\]")


## `key` is the card's name, with its rune if it has one (see runes.gd).
static func small(s: Dictionary, key: String, cost: String, chips: Array, width := 250.0, imbued := false) -> CardFace:
	var name := Runes.card_of(key)
	var c := new()
	c.set_width(width)
	c.show_card({ "name": name, "rank": Words.stones(s, name), "cost": cost, "chips": chips, "imbued": imbued, "rune": Runes.rune_of(key),
		"ghost": Gifts.is_gift(name) })
	return c


func set_width(w: float) -> void:
	size = SMALL * w / SMALL.x
	custom_minimum_size = size
	pivot_offset = size * Vector2(0.5, 0.9)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what in [NOTIFICATION_RESIZED, NOTIFICATION_ENTER_TREE] and _foil:  # no word of a new size reaches a card outside the tree
		_foil.fit(size)
		if data.get("ghost"): material.set_shader_parameter("width", size.x)


## Redraws only when something on the card changed.
func show_card(next: Dictionary) -> void:
	var sig := str(next)
	if sig == _sig: return
	_sig = sig
	if data.get("name") != next.name or data.get("ghost", false) != next.get("ghost", false):
		if _foil: _foil.queue_free()
		_foil = Ghost.around(size) if next.get("ghost") else Foil.of(next.name, size, Rect2(0.032, 0.032, 0.936, 0.84))
		material = Ghost.skin(size.x) if next.get("ghost") else null
		if material: material.set_shader_parameter("signed_", Cards.CARD[next.name].get("element", "Neutral") != "Neutral")
		if _foil: add_child(_foil)
	data = next
	if _foil: _foil.under(faded(), 0.68 if next.get("wait") or next.get("rest") or next.get("recast") else 9.0)
	if next.get("ghost"): material.set_shader_parameter("dim", 0.55 if faded() else 1.0)
	var hot: bool = next.get("look") == "hot" or next.chips.any(func(c): return c.get("up") == "hot")
	if hot and _flames == null:
		_flames = Flames.new()
		add_child(_flames)
	if _flames: _flames.visible = hot
	queue_redraw()


## Dark: there is not enough mana for it, or it was played and still waits.
func faded() -> bool:
	return data.get("poor", false) or data.get("rest", 0.0) > 0.0


## How far the card has burnt away, from 0 (whole) to 1 (gone). One that Fades goes up in mist instead.
func burn(part: float) -> void:
	if _foil: _foil.visible = part <= 0.0
	if _flames: _flames.modulate.a = 1.0 if part <= 0.0 else 0.0
	if data.get("ghost"):
		material.set_shader_parameter("gone", part)
		return
	if part <= 0.0:
		material = null
		return
	if material == null:
		material = ShaderMaterial.new()
		material.shader = preload("res://play/burn.gdshader")
	material.set_shader_parameter("burnt", part)
	material.set_shader_parameter("room", size)


func _draw() -> void:
	var u := size.x / SMALL.x
	var card: Dictionary = Cards.CARD.get(data.name, {})
	var kind: String = card.get("type", "Spell")
	var edge: Color = Look.TYPE_COLOR.get(kind, Look.BRONZE)
	var shade := Color(0.5, 0.52, 0.58) if faded() else Color.WHITE
	if data.get("imbued"): draw_style_box(Look.flat(Look.GOLD, Color.TRANSPARENT, 0, int(23 * u)), Rect2(Vector2.ZERO, size).grow(5 * u))
	if data.get("red"): for i in 3: draw_style_box(Look.flat(Color(1.0, 0.45 - 0.1 * i, 0.15, 0.35), Color.TRANSPARENT, 0, int((20 + 4 * i) * u)),
		Rect2(Vector2.ZERO, size).grow((4 + 4 * i) * u))
	if data.get("mark"): draw_style_box(Look.flat(data.mark, Color.TRANSPARENT, 0, int(26 * u)), Rect2(Vector2.ZERO, size).grow(9 * u))
	var rim := edge.darkened(0.6) if Foil.tier(data.name) > Foil.METAL else edge  # a foil has its own colours there; the bar under the picture keeps the type's
	RankEdge.under(self, Rect2(Vector2.ZERO, size), u, data.get("rank", 0))
	draw_style_box(Look.flat(Look.INK, rim * shade, int(5 * u), int(18 * u)), Rect2(Vector2.ZERO, size))
	draw_texture_rect(Art.card(data.name), Rect2(Vector2(8, 8) * u, Vector2(234, 210) * u), false, shade)
	draw_rect(Rect2(Vector2(5, 216) * u, Vector2(240, 5) * u), edge * shade)
	var rest: float = maxf(data.get("rest", 0.0), data.get("recast", 0.0))
	if rest > 0.0: Hud.border(self, Rect2(Vector2.ZERO, size).grow(4 * u), 1.0 - rest / Num.N.roundS, Look.GOLD, 10 * u, 22 * u, true)
	if _flames: _flames.clear(shade)
	_name(Rect2(Vector2(10, 222) * u, Vector2(230, 70) * u), u, shade)
	_chips(Vector2(12, 314) * u, u, shade)
	RankEdge.over(self, Rect2(Vector2.ZERO, size), u, data.get("rank", 0), shade)
	# the cost gem and the element, cut from the card frame, both where a card stays in sight when others lie on it
	var look: String = data.get("look", "")
	Art.gem(self, Vector2(29, 30) * u, 100 * u, shade * (Raised.GEM if look == "hot" else Color.WHITE))
	if look == "hot": _flames.gem(Vector2(29, 30) * u, 100 * u)
	var element: String = Runes.TURNS.get(data.get("rune", ""), card.get("element", "Neutral"))
	if element != "Neutral": Art.element_sign(self, element, Vector2(29, 100) * u, 56 * u, shade)
	if data.get("rune"): RuneStone.draw(self, data.rune, Vector2(32, 153) * u, 72 * u, shade)
	if look == "hot": _center(Look.bold, data.cost, Vector2(29, 28) * u, int(50 * u), Raised.COST, int(14 * u))
	_center(Look.bold, data.cost, Vector2(29, 28) * u, int(50 * u), cost_color(look))
	if data.get("rank"): ranks(self, Vector2(46, 196) * u, u, data.rank, shade)
	if data.get("ghost") and data.get("wait"):  # no plate: it would be the one firm thing on the picture
		_center(Look.bold, data.wait, Vector2(190, 194) * u, int(28 * u), Look.INK, int(12 * u))
		_center(Look.bold, data.wait, Vector2(190, 194) * u, int(28 * u), Look.PAPER * shade)
	elif data.get("wait"):
		draw_style_box(Look.flat(Color(0.04, 0.08, 0.12, 0.82), Color.TRANSPARENT, 0, int(10 * u)), Rect2(Vector2(12, 134) * u, Vector2(226, 40) * u))
		_center(Look.text, data.wait, Vector2(125, 154) * u, int(26 * u), Look.PAPER)
	elif rest > 0.0:  # at the left edge, which stays in sight when other cards lie on this one
		draw_style_box(Look.flat(Color(0.04, 0.08, 0.12, 0.82), Color.TRANSPARENT, 0, int(10 * u)), Rect2(Vector2(12, 134) * u, Vector2(76, 40) * u))
		_center(Look.bold, "%ds" % ceili(rest), Vector2(50, 154) * u, int(30 * u), Look.GOLD)
	if data.get("crow"): FieldPowers.crow(self, Vector2(128, 120) * u, 58 * u, -1.0)


## The rank as on a hero's card: stones in settings, on a dark plate because they lie on the picture.
static func ranks(c: CanvasItem, middle: Vector2, u: float, n: int, shade := Color.WHITE) -> void:
	var plate := Vector2(23 * RANKS + 7, 32) * u
	c.draw_style_box(Look.flat(Color(0.04, 0.03, 0.07, 0.82), Color.TRANSPARENT, 0, int(12 * u)), Rect2(middle - plate * 0.5, plate))
	HeroCard.stones(c, middle, 24 * u, 23 * u, n, RANKS, shade)


static func cost_color(look: String) -> Color:
	return { "cheap": Color("07564a"), "dear": Raised.COST, "hot": Raised.HOT }.get(look, Color("2a1706"))


func _name(r: Rect2, u: float, shade: Color) -> void:
	var fs := int(30 * u)
	var words: String = ("Imbued " if data.get("imbued") else "") + data.name
	var lines := PackedStringArray([words])
	if Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x:
		var best := INF
		for i in words.length():  # split where the two lines come out most even
			if words[i] == " " and absf(i - words.length() * 0.5) < best:
				best = absf(i - words.length() * 0.5)
				lines = PackedStringArray([words.left(i), words.substr(i + 1)])
	for i in lines.size():
		var middle := r.position.y + r.size.y * (i + 0.5) / lines.size()
		_left(lines[i], Vector2(r.position.x + 4 * u, middle), fs, Look.PAPER * shade, r.size.x)


func _chips(at: Vector2, u: float, shade: Color) -> void:
	var fs := int(27 * u)
	var list: Array = data.chips
	var w := -5.0 * u
	for c in list: w += 34 * u + Look.bold.get_string_size(c.t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14 * u
	var fit := minf(1.0, 234 * u / maxf(1.0, w))
	var x := at.x
	for c in list:
		var tw := Look.bold.get_string_size(c.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * fit)).x
		var r := Rect2(x, at.y - 19 * u, 34 * u * fit + tw + 8 * u * fit, 38 * u)
		var up: String = c.get("up", "")
		draw_style_box(Look.flat((Raised.EMBER if up == "hot" else c.c) * shade, Color.TRANSPARENT, 0, int(8 * u)), r)
		if up == "hot": _flames.chip(r)
		draw_texture_rect(Art.icon(c.icon), Rect2(x + 3 * u * fit, at.y - 14 * u * fit, 28 * u * fit, 28 * u * fit), false, shade)
		draw_string(Look.bold, Vector2(x + 33 * u * fit, at.y + 10 * u * fit), c.t, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs * fit),
			{ "hot": Raised.HOT, "up": Raised.COLOR }.get(up, Color.WHITE) * shade)
		x += r.size.x + 5 * u * fit


## Names and numbers start at the left edge, the part of a card that stays in sight when others lie on top of it.
func _left(words: String, at: Vector2, fs: int, color: Color, most: float) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > most: fs = int(fs * most / w)
	draw_string(Look.bold, at + Vector2(0, fs * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


func _center(font: Font, words: String, at: Vector2, fs: int, color: Color, rim := 0) -> void:
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if rim: draw_string_outline(font, at + Vector2(-w * 0.5, fs * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, rim, color)
	draw_string(font, at + Vector2(-w * 0.5, fs * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## Copies of one card as a small pile: at most five edges, and how many there are when that is more than one.
static func pile(s: Dictionary, key: String, cost: String, chips: Array, n: int, press: Callable, width := 176.0, imbued := false) -> Button:
	var b := Button.new()
	b.flat = true
	b.focus_mode = FOCUS_NONE
	b.mouse_filter = MOUSE_FILTER_PASS
	b.pressed.connect(press)
	var seen := mini(n, 5)
	for k in seen:
		var c := small(s, key, cost, chips, width, imbued)
		c.position = Vector2(14.0 * k, 22.0 + 6.0 * (seen - 1 - k))
		b.add_child(c)
	var wide := width + 14.0 * (seen - 1)
	b.custom_minimum_size = Vector2(wide, width * SMALL.y / SMALL.x + 22.0 + 6.0 * (seen - 1))
	if n > 1:
		var count := Look.label("×%d" % n, 40, Look.INK, Look.bold)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		count.add_theme_stylebox_override("normal", Look.box(Look.GOLD, Color.TRANSPARENT, 0, 24))
		count.size = Vector2(76, 50)
		count.position = Vector2(wide - 54.0, 0)
		b.add_child(count)
	return b


## The whole card in its frame. `tapped` gets a tapped keyword.
static func whole(s: Dictionary, name: String, cost: String, width: float, tapped: Callable, own := {}) -> Control:
	var u := width / WHOLE.x
	var card: Dictionary = Cards.CARD.get(name, {})
	var root := Control.new()
	root.custom_minimum_size = WHOLE * u
	root.mouse_filter = MOUSE_FILTER_IGNORE
	var ghost: bool = own.get("fade", false) or Gifts.is_gift(name)
	var deep := Depth.has(Art.art_name(name)) and not ghost
	if deep: root.add_child(Depth.back(Art.art_name(name), u))
	else:
		var pic := Look.picture(Art.card(name), Vector2(752, 676) * u, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		pic.position = Vector2(110, 110) * u
		if ghost: pic.material = Ghost.skin(width, true, pic.position)
		root.add_child(pic)
	var frame := Look.picture(Art.frame(Cards.look(name)), WHOLE * u, TextureRect.STRETCH_SCALE)
	if ghost: frame.material = Ghost.skin(width, true)
	root.add_child(frame)
	var foil := Ghost.around(WHOLE * u, true) if ghost \
		else Foil.of(name, WHOLE * u, Rect2(110.0 / WHOLE.x, 110.0 / WHOLE.x, 752.0 / WHOLE.x, 676.0 / WHOLE.x), true)
	if foil: root.add_child(foil)
	if deep: root.add_child(Depth.front(Art.art_name(name), u))
	var put := func(l: Label, r: Rect2) -> void:
		Look.fit(l, r.size.x * u)
		l.position = r.position * u
		l.size = r.size * u
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		root.add_child(l)
	if Words.stones(s, name): root.add_child(_rank_marks(Words.stones(s, name), u))
	var price := Look.label(cost, int(118 * u), cost_color(own.get("look", "")), Look.bold)
	if own.get("look") == "hot": _hot(root, price, u)
	put.call(price, Rect2(30, 60, 200, 140))
	put.call(Look.label(("Imbued " if own.get("imb") else "") + name, int(68 * u), Look.PAPER, Look.title), Rect2(125, 797, 722, 94))
	var line := Words.type_line(s, name, own)
	var color: Color = Look.TYPE_COLOR.get(card.get("type"), Look.BRONZE)
	if tapped.is_valid() and (Words.meaning(card.get("type", "")) or card.get("epic")):  # Epic, a Trap or a Monument explains itself
		var words := line.trim_prefix("Epic ")
		if Words.meaning(card.type): words = "[url=%s]%s[/url]" % [card.type, words]
		if card.get("epic"): words = "[url=Epic][color=#ffd27a]Epic[/color][/url] " + words
		var means := "" if own.get("fade") else Words.epic_line(name)  # a free copy makes no copy
		if means: words += "[url=Epic][color=#ffd27a]: [font_size=%d]%s[/font_size][/color][/url]" % [int(means_size(line, means) * u), means]
		var kind := Look.rich("[center][b]%s[/b][/center]" % words, int(36 * u), color, tapped)
		kind.position = Vector2(110, 926) * u
		kind.size = Vector2(752, 52) * u
		root.add_child(kind)
	else: put.call(Look.label(line, int(36 * u), color, Look.bold), Rect2(140, 928, 692, 48))
	var text := Words.now_text(s, name, -1.0, own)
	var rune: String = own.get("rune", "")
	if rune: text += "\n" + RuneStone.line(rune)
	var fit := words_fit(text, u)
	var rules := Look.rich(("%s" if two_blocks(text) else "[center]%s[/center]") % Words.rules(text, fit.size), fit.size, Look.PAPER, tapped)
	rules.position = fit.box.position * u
	rules.size = fit.box.size * u
	root.add_child(rules)
	if rune: root.add_child(_stone(rune, u))
	return root


## Flames around a price that was raised.
static func _hot(root: Control, price: Label, u: float) -> void:
	price.add_theme_constant_override("outline_size", int(30 * u))
	price.add_theme_color_override("font_outline_color", Raised.COST)
	var flames := Flames.new()
	root.add_child(flames)
	flames.clear()
	flames.gem(Vector2(130, 138) * u, 292 * u, true)


## The stone of a rune in the corner of a whole card, with the sign of the element it gives the card.
static func _stone(rune: String, u: float) -> Control:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		if Runes.TURNS.has(rune): Art.element_sign(c, Runes.TURNS[rune], Vector2(842, 129) * u, 190 * u)
		RuneStone.draw(c, rune, Vector2(828, 300 if Runes.TURNS.has(rune) else 282) * u, 200 * u))
	return c


## The border and the stones of its rank, `n` of them, over a whole card.
static func _rank_marks(n: int, u: float) -> Control:
	var row := Control.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.draw.connect(func(): RankEdge.over(row, Rect2(Vector2(28, 28) * u, (WHOLE - Vector2(56, 56)) * u), u * 2.6, n, Color.WHITE, 8.0))
	row.draw.connect(func(): if n > 1: Art.gem(row, Vector2(130, 138) * u, 292 * u))  # the cost stays in front
	row.draw.connect(func(): HeroCard.stones(row, Vector2(486, 1242) * u, 58 * u, 70 * u, n, RANKS))
	return row


## The largest letters at which a rules text stays inside the card, and the box it goes in. Two blocks start at the left, one is centred.
## Lines that come down to the scrolls in the corners have to fit between them. "over" means that no letters were small enough.
static func words_fit(text: String, u: float) -> Dictionary:
	var plain := _picture.sub(Words.rules(text, 40), "WW", true)
	plain = _tag.sub(plain, "", true).replace(RankText.ENEMIES, RankText.ENEMIES + "n")  # its letters are bold
	var side := (WORDS.size.x - SCROLLS.x) / 2.0
	var between := WORDS.grow_individual(-side, 0, -side, 0)
	for fs in range(48, 23, -1):
		for box in [WORDS, between.grow_side(SIDE_RIGHT, side), between] if two_blocks(text) else [WORDS]:
			var p := TextParagraph.new()
			p.width = box.size.x * u
			p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND
			p.add_string(plain, Look.text, int(fs * u))
			var high := 0.0
			var fits := true
			for i in p.get_line_count():
				high += p.get_line_size(i).y
				if high > SCROLLS.y * u and (p.get_line_size(i).x > SCROLLS.x * u or box == WORDS and two_blocks(text)): fits = false
			if not fits or high > box.size.y * u: continue
			var at: Rect2 = box
			at.position.y += maxf(0.0, SCROLLS.y * u - high) * 0.4 / u
			return { "size": int(fs * u), "box": at }
	return { "size": int(24 * u), "box": between, "over": true }


## How large what Epic means is written behind the type: smaller than the type, and as small as the line needs.
static func means_size(type: String, means: String) -> float:
	var wide := func(text: String, size: int) -> float: return Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	return minf(30.0, 30.0 * (735.0 - wide.call(type + ": ", 36)) / wide.call(means, 30))


static func two_blocks(text: String) -> bool:
	return text.contains("\n")


## The numbers of a card side by side, for a page.
static func numbers(chips: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 34)
	for c in chips:
		var one := HBoxContainer.new()
		one.add_child(Look.icon(c.icon, 46))
		one.add_child(Look.label(c.t, 44, Raised.COLOR if c.get("up") else Look.PAPER, Look.bold))
		h.add_child(one)
	return h


## One card's page: the whole cards of `among` to slide through, then the numbers and ranks of the one in front. `cost` gives the cost
## of the card at a place, `named` its name, `go` opens the page of another place.
static func page(sheet: Sheet, s: Dictionary, among: Array, at: int, named: Callable, cost: Callable, tapped: Callable, go: Callable,
		own := Callable()) -> void:
	sheet.cards(among, at, func(i: int) -> Control: return whole(s, named.call(i), cost.call(i), CardFan.WIDE, tapped, own.call(i) if own else {}), go)
	var card: Dictionary = own.call(at) if own else {}
	var name: String = named.call(at)
	var v := _plate(sheet)
	v.add_child(numbers(Words.chips(s, name, -1.0, card)))
	for l in Imbue.lines(s, card):
		var says := Look.rich(Words.rules(l[1], 36), 36, Look.GOLD, tapped)
		v.add_child(Parts.line([Look.icon(l[0], 40), Parts.grow(says)]))
	for r in [2.0, 3.0]:
		var line := Words.rank_line(s, name, r)
		if line: v.add_child(Look.rich("[b]Rank %d[/b]  %s" % [r, Words.icons(line, 34)], 34, Look.PAPER if Words.rank_of(s, name) >= r else Look.DIM))


## A dark plate on a card's page, and the column in it.
static func _plate(sheet: Sheet) -> VBoxContainer:
	var more := PanelContainer.new()
	more.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.96), Color.TRANSPARENT, 0, 24, 28))
	more.mouse_filter = MOUSE_FILTER_IGNORE
	more.size_flags_horizontal = SIZE_SHRINK_CENTER
	more.custom_minimum_size.x = 1000.0
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	more.add_child(v)
	sheet.add(more)
	return v


## What a building can become: its two forms and its two bargains, the price in red. The last thing on a card's page, below its buttons.
static func evolutions(sheet: Sheet, s: Dictionary, name: String, tapped: Callable) -> void:
	var of := Evo.grown(name)
	if not of: return
	var v := _plate(sheet)
	for step in [[Evo.at, Evo.FORMS[of]], [Deals.at, DealList.OF[of]]]:
		var title := Look.label("Level %d on the map: choose one" % step[0], 38, Look.GOLD, Look.bold)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		v.add_child(title)
		for x in step[1]:
			var becomes: String = Evo.deal_name(of, x) if x.has("but") else x.name
			var price := " [color=#%s]%s[/color]" % [Look.CORAL.to_html(false), Words.rules(Words.told(s, becomes, x.but), 34)] if x.has("but") else ""
			v.add_child(Look.rich("[b]%s[/b]  %s" % [x.name, Words.rules(Words.told(s, becomes, x.say), 34) + price], 34, Look.PAPER, tapped))
