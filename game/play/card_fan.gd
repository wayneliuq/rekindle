class_name CardFan
extends Control
## Whole cards side by side: one in front, the others behind it to both sides. A finger slides through all of them.

signal settled(at: int)  ## another card came to rest in front

const WIDE := 820.0  ## the front card
const OVER := 130.0  ## free space over the cards, for a cost that burns; the page starts that much higher
const STEP := 330.0  ## how far a finger goes for one card
const SEEN := 3  ## cards kept ready on each side
const KEPT := 14  ## cards kept once they were made

var many := 0
var shown := 0  ## the card the rest of the page is about
var _make := Callable()  ## gives the whole card at a place
var _cards := {}
var _at := 0.0  ## what is in front, between two cards while it slides
var _to := 0.0
var _held := false
var _speed := 0.0  ## cards a second under the finger
var _began := 0  ## the front card when the finger came
var _went := 0.0  ## how many cards it slid since the last frame
var _rest := 0.0  ## how long another card has been in front
var _count := Look.label("", 36, Look.DIM, Look.bold)


static func of(count: int, at: int, make: Callable) -> CardFan:
	var f := new()
	f.many = count
	f.shown = at
	f._at = at
	f._to = at
	f._make = make
	return f


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	custom_minimum_size.y = roundf(CardFace.WHOLE.y * WIDE / CardFace.WHOLE.x) + 56.0 + OVER
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	add_child(_count)
	resized.connect(_lay)


func _ready() -> void:
	for i in _near(): _card(i)
	_lay()


## The card in front looks different now (a new rank): it is made again.
func renew(make: Callable) -> void:
	_make = make
	if _cards.has(shown):
		_cards[shown].get_parent().remove_child(_cards[shown])
		_cards[shown].queue_free()
		_cards.erase(shown)
	_card(shown)
	_lay()


func front() -> int:
	return clampi(roundi(_at), 0, many - 1)


func grab() -> void:
	_held = true
	_began = front()
	_speed = 0.0
	_went = 0.0


## The finger went `px` to the side. Past the first and the last card it pulls against a spring.
func pull(px: float) -> void:
	var by := -px / STEP
	if (_at < 0.0 and by < 0.0) or (_at > many - 1.0 and by > 0.0): by *= 0.3
	_at = clampf(_at + by, -0.6, many - 0.4)
	_to = _at
	_went += by


## The finger is gone: a slow slide rests on the nearest card, a flick runs on over several.
func drop() -> void:
	_held = false
	var on := _at + clampf(_speed * 0.16, -9.0, 9.0)
	if absf(_speed) > 1.2 and roundi(on) == _began: on = _began + signf(_speed)
	bring(roundi(on))


func bring(i: int) -> void:
	_to = clampi(i, 0, many - 1)
	if Prefs.v.calm: _at = _to


## The card at a point of the screen, the front one first, or -1.
func card_at(p: Vector2) -> int:
	var order := _cards.keys()
	order.sort_custom(func(a, b): return absf(a - _at) < absf(b - _at))
	for i in order:
		if _cards[i].visible and Rect2(Vector2.ZERO, _cards[i].size).has_point(_cards[i].get_global_transform().affine_inverse() * p): return i
	return -1


func _process(dt: float) -> void:
	if _held:
		_speed = lerpf(_speed, _went / maxf(dt, 0.004), 1.0 - exp(-dt / 0.05))  # a finger that stops before it lifts throws nothing
		_went = 0.0
	elif _at != _to:
		_at = lerpf(_at, _to, 1.0 - exp(-dt / 0.085))
		if absf(_at - _to) < 0.003: _at = _to
	var calm := absf(_speed) < 0.6 if _held else absf(_to - _at) < 0.12
	_rest = _rest + dt if calm and front() != shown else 0.0
	for i in _near():
		if not _cards.has(i):
			_card(i)
			break  # one a frame, so that a fast flick stays smooth
	_lay()
	if _rest > 0.05:
		_rest = 0.0
		shown = front()
		settled.emit(shown)


## The places around the front card, nearest first.
func _near() -> Array:
	var c := front()
	var out := [c]
	for d in range(1, SEEN + 1):
		for i in [c + d, c - d]:
			if i >= 0 and i < many: out.append(i)
	return out


func _card(i: int) -> void:
	if _cards.size() >= KEPT:
		var far: int = _cards.keys().reduce(func(a, b): return a if absf(a - _at) > absf(b - _at) else b)
		_cards[far].queue_free()
		_cards.erase(far)
	var c: Control = _make.call(i)
	c.size = c.custom_minimum_size
	c.pivot_offset = c.size * 0.5
	add_child(c)
	_cards[i] = c


func _lay() -> void:
	_count.text = "%d / %d" % [front() + 1, many] if many > 1 else ""
	var order := _cards.keys()
	order.sort_custom(func(a, b): return absf(a - _at) > absf(b - _at))
	for n in order.size():
		var i: int = order[n]
		var c: Control = _cards[i]
		if c.get_index() != n: move_child(c, n)
		var d := i - _at
		var far := absf(d)
		c.visible = far < SEEN + 0.5
		var s := 1.0 - 0.17 * minf(far, 1.0) - 0.06 * maxf(far - 1.0, 0.0)
		c.scale = Vector2(s, s)
		c.rotation = signf(d) * minf(far, 3.0) * 0.022
		var aside := STEP * minf(far, 1.0) + 74.0 * maxf(far - 1.0, 0.0)
		c.position = Vector2(size.x * 0.5 + signf(d) * aside, OVER + c.size.y * 0.5 + 10.0 * minf(far, 3.0)) - c.size * 0.5
		c.modulate = Color.WHITE.darkened(clampf(far * 0.38, 0.0, 0.62))
