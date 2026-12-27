class_name HeroCard
extends Control
## A hero as a card: no cost and no rules text, but a tall portrait and five settings, with a stone in each for every rank reached.
## Heroes who have not come yet lie face down, and the back of a hero card is not the back of the others.

const RANKS := 5
const NAMED := 290.0  ## a card at least this wide has room for the hero's title under the name

var id := ""
var rank := 1
var mark := Color.TRANSPARENT
var down := false:
	set(v):
		down = v
		if _foil: _foil.visible = not v
var _foil: Foil


static func small(id_: String, rank_: int, width := 250.0, down_ := false) -> HeroCard:
	var c := HeroCard.new()
	c.id = id_
	c.rank = rank_
	c.down = down_
	c.size = CardFace.SMALL * width / CardFace.SMALL.x
	c.custom_minimum_size = c.size
	c.pivot_offset = c.size * 0.5
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var high := c._high()
	c._foil = Foil.hero(id_, c.size, Rect2(8.0 / 250.0, 8.0 / 250.0, 234.0 / 250.0, high / 250.0), Vector2(1.0, c._shown(portrait(id_), high) / portrait(id_).get_height()))
	if c._foil:
		c._foil.visible = not down_
		c.add_child(c._foil)
	return c


## Turns the card over once it is on the screen: the back narrows, then the hero opens.
func turn_up() -> void:
	down = true
	await ready
	var tw := create_tween()
	tw.tween_interval(0.5)
	tw.tween_property(self, "scale:x", 0.0, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		down = false
		queue_redraw()
		Prefs.buzz(8)
		Sound.play("rare"))
	tw.tween_property(self, "scale:x", 1.0, 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


static func portrait(id_: String) -> Texture2D:
	var own := Art.tex("cards/hero-%s.webp" % id_)
	return own if own else Art.tex("cards/hero-tallow.webp")


func _notification(what: int) -> void:
	if what in [NOTIFICATION_RESIZED, NOTIFICATION_ENTER_TREE] and _foil: _foil.fit(size)


## The height of the picture on a card 250 wide.
func _high() -> float:
	return 226.0 if size.x >= NAMED else 246.0


## How much of the portrait fits in, from the top.
func _shown(pic: Texture2D, high: float) -> float:
	return pic.get_width() * high / 234.0


func _draw() -> void:
	var u := size.x / CardFace.SMALL.x
	var all := Rect2(Vector2.ZERO, size)
	if mark.a: draw_style_box(Look.flat(mark, Color.TRANSPARENT, 0, int(26 * u)), all.grow(9 * u))
	if down:
		draw_texture_rect(Art.tex("ui/hero-back.webp"), all.grow_individual(4 * u, 6 * u, 4 * u, 6 * u), false)
		return
	draw_style_box(Look.flat(Look.HERO_DARK, Look.HERO, int(5 * u), int(18 * u)), all)
	var titled := size.x >= NAMED
	var high := _high()
	var pic := portrait(id)
	var part := Vector2(pic.get_width(), _shown(pic, high))
	draw_texture_rect_region(pic, Rect2(Vector2(8, 8) * u, Vector2(234, high) * u), Rect2(Vector2.ZERO, part))
	draw_rect(Rect2(Vector2(5, high + 6) * u, Vector2(240, 5) * u), Look.HERO)
	var h := Words.hero(id)
	_center(Look.title, h.name, Vector2(125, high + 30) * u, 42 * u, Look.PAPER)
	if titled: _center(Look.text, h.tag, Vector2(125, high + 66) * u, 21.5 * u, Look.HERO_PALE)
	stones(self, Vector2(125, 325) * u, 27 * u, 40 * u, rank)


func _center(font: Font, words: String, at: Vector2, fs: float, color: Color) -> void:
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
	draw_string(font, at + Vector2(-w * 0.5, fs * 0.33), words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs), color)


## Five settings in a row, the first `n` with a stone.
static func stones(c: CanvasItem, middle: Vector2, high: float, step: float, n: int) -> void:
	for i in RANKS:
		var at := middle + Vector2((i - (RANKS - 1) * 0.5) * step, 0)
		if i < n:
			Art.gem(c, at, high * 1.22)
			continue
		var p := PackedVector2Array()
		for q in [Vector2(0, -0.44), Vector2(0.34, 0), Vector2(0, 0.44), Vector2(-0.34, 0), Vector2(0, -0.44)]: p.append(at + q * high)
		c.draw_colored_polygon(p.slice(0, 4), Color("0d0713"))
		c.draw_polyline(p, Color(Look.BRONZE, 0.75), maxf(1.5, high * 0.07), true)


## The whole card in its frame.
static func whole(id_: String, rank_: int, width: float) -> Control:
	var u := width / CardFace.WHOLE.x
	var h := Words.hero(id_)
	var root := Control.new()
	root.custom_minimum_size = CardFace.WHOLE * u
	root.mouse_filter = MOUSE_FILTER_IGNORE
	for it in [[portrait(id_), Rect2(108, 108, 756, 840)], [Art.tex("ui/hero-front.webp"), Rect2(Vector2.ZERO, CardFace.WHOLE)]]:
		var t := TextureRect.new()
		t.texture = it[0]
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.position = it[1].position * u
		t.size = it[1].size * u
		t.clip_contents = true
		t.mouse_filter = MOUSE_FILTER_IGNORE
		root.add_child(t)
	var w := CardFace.WHOLE.x
	var foil := Foil.hero(id_, CardFace.WHOLE * u, Rect2(108.0 / w, 108.0 / w, 756.0 / w, 840.0 / w), Vector2.ONE, true)
	if foil: root.add_child(foil)
	for it in [[h.name, 88, Look.PAPER, Look.title, Rect2(110, 926, 752, 96)], [h.tag, 42, Look.HERO_PALE, Look.bold, Rect2(110, 1030, 752, 54)]]:
		var l := Look.label(it[0], int(it[1] * u), it[2], it[3])
		l.position = it[4].position * u
		l.size = it[4].size * u
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		root.add_child(l)
	var row := Control.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.draw.connect(func(): stones(row, Vector2(486, 1168) * u, 84 * u, 100.8 * u, rank_))
	root.add_child(row)
	return root


## A hero's page: the whole cards of `among` to slide through, then what the one in front does.
static func page(sheet: Sheet, among: Array, at: int, deeds: Callable, tapped: Callable, go: Callable) -> void:
	sheet.page(true, true, 0.86)
	sheet.cards(among, at, func(i: int) -> Control: return whole(among[i], Heroes.rank_at(among[i], deeds.call(among[i])), CardFan.WIDE), go)
	var h := Words.hero(among[at])
	var done: float = deeds.call(h.id)
	var r := Heroes.rank_at(h.id, done)
	var v := Parts.column(16)
	var next := Look.label(Heroes.next_words(h.id, done), 36, Look.DIM)
	next.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(Parts.line([Parts.pill(["Rank %d" % r]), Parts.grow(next)]))
	for p in h.skills:
		v.add_child(Look.rich("[b]%s[/b]  %s%s" % [p.name, Words.rules(p.text, 34), "" if r >= p.rank else "  [b]Rank %s[/b]" % J.s(p.rank)], 34, Look.PAPER if r >= p.rank else Look.DIM, tapped))
	for k in h.kit: v.add_child(Look.rich("[b]%s[/b]  %s" % [k, Words.rules(h.kit[k], 34)], 34, Look.DIM, tapped))
	var box := Parts.plate(v, Color.TRANSPARENT, Color(Look.PANEL, 0.96))
	box.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.custom_minimum_size.x = 1000.0
	sheet.add(box)
