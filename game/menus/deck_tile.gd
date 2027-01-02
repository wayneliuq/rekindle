class_name DeckTile
extends Control
## A card as it lies on the table: its picture, its cost and how many copies. Opened up, it has its name too. The same tile without a
## card is an empty place with the hero, and with a hero's id it is their portrait.

const BAND := 82.0  ## the height of the name

var id := ""
var rank := 0
var copies := 1
var named := false
var hero := false
var kind := ""  ## what an empty place takes: spell or equip
var cost := ""
var over := false:  ## a card is held over this one
	set(v):
		if over != v:
			over = v
			queue_redraw()
var chosen := false  ## the card whose partners are shown


static func of(name: String, rank_: int, cost_: String, n: int, room: Vector2) -> DeckTile:
	var t := new()
	t.id = name
	t.rank = rank_
	t.cost = cost_
	t.copies = n
	t.custom_minimum_size = room
	return t


static func face(hero_: String, room: Vector2) -> DeckTile:
	var t := of(hero_, 0, "", 1, room)
	t.hero = true
	return t


static func empty(kind_: String, room: Vector2) -> DeckTile:
	var t := of("", 0, "", 1, room)
	t.kind = kind_
	return t


## The largest part of a picture with the shape of `room`; `high` is where in the picture that part sits, 0 = top.
static func part(pic: Texture2D, room: Vector2, high := 0.5) -> Rect2:
	var all := pic.get_size()
	var k := minf(all.x / room.x, all.y / room.y)
	return Rect2((all - room * k) * Vector2(0.5, high), room * k)


func _draw() -> void:
	var all := Rect2(Vector2.ZERO, size)
	if kind:
		draw_style_box(Look.flat(Color(Look.INK, 0.45), Color(Look.HERO, 0.8), 3, 16), all)
		var t := Art.icon(kind)
		var w := minf(66.0, size.x * 0.56)
		draw_texture_rect(t, Rect2((size - Vector2(w, w)) * 0.5, Vector2(w, w)), false, Color(1, 1, 1, 0.55))
		return
	var edge: Color = Look.HERO if hero else Look.TYPE_COLOR.get(J.g(Cards.CARD.get(Runes.card_of(id)), "type"), Look.BRONZE)
	if over or chosen: draw_style_box(Look.flat(Look.GOLD, Color.TRANSPARENT, 0, 22), all.grow(9))
	draw_style_box(Look.flat(Look.INK, edge, 5, 16), all)
	var inside := Vector2(size.x - 12.0, size.y - 12.0 - (BAND if named else 0.0))
	var pic := HeroCard.portrait(id) if hero else Art.card(Runes.card_of(id)) if id else null
	if pic: draw_texture_rect_region(pic, Rect2(Vector2(6, 6), inside), part(pic, inside, 0.12 if hero else 0.5))
	if hero: return
	var small := minf(1.0, minf(size.x, size.y) / 130.0)
	RankEdge.over(self, all, small * 0.62, rank, Color.WHITE, 24.0)
	Art.gem(self, Vector2(22, 25) * small, 82 * small)
	_words(cost, Vector2(22, 24) * small, 42 * small, Color("2a1706"))
	if Runes.rune_of(id): RuneStone.draw(self, Runes.rune_of(id), Vector2(size.x - 34 * small, 34 * small), 78 * small)
	if rank: CardFace.ranks(self, Vector2(8 + 42 * small, size.y - 28 * small - (BAND if named else 0.0)), small, rank)
	if copies > 1:
		var words := "×%d" % copies
		var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(38 * small)).x + 22 * small
		var r := Rect2(size.x - w - 7, size.y - 53 * small - (BAND if named else 0.0), w, 46 * small)
		draw_style_box(Look.flat(Look.GOLD, Color.TRANSPARENT, 0, int(18 * small)), r)
		_words(words, r.get_center(), 38 * small, Color("1a1006"))
	if named: _name(Rect2(14, size.y - BAND - 4, size.x - 24, BAND))
	if over:
		var r := Rect2(0, size.y - 50, size.x, 50)
		draw_style_box(Look.flat(Look.GOLD, Color.TRANSPARENT, 0, 14), r)
		_words("Swap", r.get_center(), 38, Color("1a1006"))


func _words(words: String, middle: Vector2, fs: float, color: Color) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs)).x
	draw_string(Look.bold, middle + Vector2(-w * 0.5, fs * 0.33), words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(fs), color)


func _name(r: Rect2) -> void:
	var fs := 34
	var called := Runes.card_of(id)
	var lines := [called]
	if Look.bold.get_string_size(called, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x and called.contains(" "):
		var best := INF
		for i in called.length(): if called[i] == " " and absf(i - called.length() * 0.5) < best:
			best = absf(i - called.length() * 0.5)
			lines = [called.left(i), called.substr(i + 1)]
	for l in lines: fs = mini(fs, int(34.0 * r.size.x / Look.bold.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x))
	for i in lines.size():
		var y := r.position.y + r.size.y * (i + 0.5) / lines.size() + fs * 0.33
		draw_string(Look.bold, Vector2(r.position.x, y), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.PAPER)
