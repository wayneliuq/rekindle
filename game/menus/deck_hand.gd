class_name DeckHand
extends Control
## The cards that aren't in the deck, as a hand at the bottom of the page: slide sideways to look through them. Opened up, they lie four
## to a row and slide up and down. Only cards in sight exist, so a big collection costs nothing.

signal slid  ## another card is at the front

const EDGE := 14.0
const PLUS := 132.0  ## the corner of a card that a finger may hit to add one

var names: Array = []
var grid := false
var at := 0.0  ## how far the hand was slid
var speed := 0.0
var face := Callable()  ## makes the face of a card
var count := Callable()  ## copies left of a card
var fresh := ""  ## the card that hops
var _cards := {}
var _size := Vector2.ZERO


class Card extends Control:
	var name_ := ""
	var face: CardFace
	var marks := Control.new()
	var left := 1

	func _init(n: String, f: CardFace) -> void:
		name_ = n
		face = f
		size = f.size
		mouse_filter = MOUSE_FILTER_IGNORE
		pivot_offset = size * Vector2(0.5, 1.0)
		add_child(f)
		marks.size = size
		marks.mouse_filter = MOUSE_FILTER_IGNORE
		marks.draw.connect(_mark)
		add_child(marks)

	func show_left(n: int) -> void:
		left = n
		face.modulate = Color.WHITE if n else Color(0.36, 0.38, 0.44)
		marks.queue_redraw()

	func _mark() -> void:
		if left < 1: return
		var k := size.x / 290.0
		var r := Rect2(size.x - 74 * k, -14 * k, 82 * k, 82 * k)
		marks.draw_style_box(Look.box(Look.INK, Color.TRANSPARENT, 0, int(26 * k)), r.grow(6 * k))
		marks.draw_style_box(Look.box(Look.GOLD, Color.TRANSPARENT, 0, int(24 * k)), r)
		for v in [Vector2(20, 0), Vector2(0, 20)]: marks.draw_line(r.get_center() - v * k, r.get_center() + v * k, Color("1a1006"), 8 * k)
		if left < 2: return
		var words := "×%d" % left
		var fs := int(40 * k)
		var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 24 * k
		var p := Rect2(12 * k, 196 * k, w, 48 * k)
		marks.draw_style_box(Look.box(Look.GOLD, Color.TRANSPARENT, 0, int(18 * k)), p)
		marks.draw_string(Look.bold, Vector2(p.position.x + 12 * k, p.get_center().y + fs * 0.33), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1a1006"))


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	size_flags_horizontal = SIZE_EXPAND_FILL


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED: place()


func show_cards(list: Array, open: bool) -> void:
	if open != grid:
		Look.clear(self)
		_cards = {}
	names = list
	grid = open
	for n in _cards.keys(): if not list.has(n): _drop(n)
	for n in _cards: _cards[n].show_left(count.call(n))
	place()


func _drop(n: String) -> void:
	_cards[n].queue_free()
	_cards.erase(n)


## The size of a card, and how far the next one is.
func card_size() -> Vector2:
	var w := (size.x - 4 * 22.0 - 10.0) / 4.0 if grid else minf(290.0, (size.y - 56.0) / 1.38)
	return Vector2(w, w * 1.38)


func _step() -> float:
	return card_size().y + 34.0 if grid else card_size().x - 14.0


func far() -> float:
	if grid: return maxf(0.0, ceilf(names.size() / 4.0) * _step() + 30.0 - size.y)
	return maxf(0.0, names.size() * _step() + EDGE * 2.0 + 24.0 - size.x)


func spot(i: int) -> Vector2:
	var s := card_size()
	if grid: return Vector2(6.0 + (i % 4) * (s.x + 22.0), 26.0 + floorf(i / 4.0) * _step() - at)
	return Vector2(EDGE + i * _step() - at, 34.0)


func place() -> void:
	if size.x < 10.0 or size.y < 80.0: return
	at = clampf(at, 0.0, far())
	var s := card_size()
	if _size != s:
		for n in _cards.keys(): _drop(n)
		_size = s
	var made := false
	for i in names.size():
		var n: String = names[i]
		var p := spot(i)
		var seen := p.x > -s.x - 30.0 and p.x < size.x + 30.0 and p.y > -s.y - 30.0 and p.y < size.y + 30.0
		if not seen:
			if _cards.has(n): _cards[n].visible = false
			continue
		if not _cards.has(n):
			var c := Card.new(n, face.call(n, s.x))
			_cards[n] = c
			add_child(c)
			c.show_left(count.call(n))
			made = true
		var c: Card = _cards[n]
		c.visible = true
		var bend := 0.0 if grid else (p.x + s.x * 0.5 - size.x * 0.5) / (size.x * 0.5)
		c.position = p + Vector2(0, bend * bend * 20.0)
		c.rotation = deg_to_rad(bend * 2.6)
	if made: for n in names: if _cards.has(n): move_child(_cards[n], -1)  # each card lies on the one before
	if fresh and _cards.has(fresh) and not Prefs.v.calm:
		var c: Card = _cards[fresh]
		c.scale = Vector2(0.86, 0.86)
		create_tween().tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	fresh = ""


## The place in `names` of the card under a point of the hand, or -1.
func under(p: Vector2) -> int:
	var s := card_size()
	for i in range(names.size() - 1, -1, -1):
		var o := spot(i)
		if Rect2(o - Vector2(0, 16), s + Vector2(0, 36)).has_point(p): return i
	return -1


func on_plus(i: int, p: Vector2) -> bool:
	var s := card_size()
	var o := spot(i)
	return Rect2(o.x + s.x - PLUS + 26.0, o.y - 40.0, PLUS, PLUS).has_point(p)


func card(n: String) -> Control:
	return _cards.get(n)


func slide(by: float) -> void:
	at = clampf(at - by, 0.0, far())
	place()
	slid.emit()


## The first card in full sight.
func front() -> int:
	if grid: return mini(names.size() - 1, 4 * roundi(at / _step()))
	return mini(names.size() - 1, ceili((at - EDGE - card_size().x * 0.4) / _step()) if at > EDGE else 0)


func to(i: int) -> void:
	speed = 0.0
	at = clampf(floorf(i / 4.0) * _step() if grid else i * _step(), 0.0, far())
	place()
	slid.emit()


func _process(dt: float) -> void:
	if absf(speed) < 30.0: return
	slide(speed * dt)
	speed *= exp(-dt * 4.2)
	if at <= 0.0 or at >= far(): speed = 0.0
