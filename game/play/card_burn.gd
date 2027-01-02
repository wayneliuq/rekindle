class_name CardBurn
extends Control
## A card that is spent: it burns away where it was let go, and what is left of it flies to the sign of the spent cards as an ember.
## One that Fades comes apart in mist, and its sparks and its ember are pale.

const SMOULDER := 0.2  ## how far a card with one use has burnt while it is dragged over the map
const BURN := 0.65  ## seconds
const EMBER := 0.36
const ALL := BURN + EMBER - 0.1  ## the ember leaves just before the last of the card is gone
const WIDE := 225.0

var card: CardFace
var from: Vector2
var big: float  ## the card's scale at first
var to: Callable  ## where the ember flies
var t := 0.0  ## below 0 it still waits
var _sparks: Array[Dictionary] = []


static func of(face: CardFace, at: Vector2, scale_: float, sign_: Callable, wait: float) -> CardBurn:
	var b := new()
	b.mouse_filter = MOUSE_FILTER_IGNORE
	b.card = face
	b.from = at
	b.big = scale_
	b.to = sign_
	b.t = -wait
	face.pivot_offset = face.size * 0.5
	face.position = at - face.pivot_offset
	face.show_behind_parent = true  # the sparks fly in front of it
	b.add_child(face)
	b.tick(0.0)
	return b


## True once the ember has arrived.
func tick(dt: float) -> bool:
	t += dt
	var part := clampf(t / BURN, 0.0, 1.0)
	card.visible = part < 1.0
	card.scale = Vector2.ONE * lerpf(big, maxf(big, WIDE / card.size.x), smoothstep(0.0, 0.4, part))
	card.rotation *= 0.8
	var burnt := lerpf(SMOULDER, 1.0, part)
	card.burn(burnt)
	if t > 0.0 and part < 0.95: for i in ceili(dt * 150.0): _spark(burnt)
	for one in _sparks:
		one.t += dt
		one.at += one.go * dt
	_sparks = _sparks.filter(func(one): return one.t < one.life)
	queue_redraw()
	return t >= ALL


## A spark off the burning edge.
func _spark(burnt: float) -> void:
	if _sparks.size() > 90: return
	var x := randf()
	var y := 1.0 - clampf((burnt * 1.55 - 0.28 - (1.0 - x) * 0.18) / 0.75, 0.0, 1.0)
	_sparks.append({ "at": from + (Vector2(x, y) - Vector2(0.5, 0.5)) * card.size * card.scale, "go": Vector2(randf_range(-60, 60), randf_range(-360, -130)),
		"t": 0.0, "life": randf_range(0.3, 0.7), "r": randf_range(2.0, 5.5) })


func _draw() -> void:
	var cold: bool = card.data.get("ghost", false)
	for one in _sparks:
		var k: float = 1.0 - one.t / one.life
		draw_circle(one.at, one.r * (0.4 + k) * 2.4, Color(Color(0.5, 0.75, 1.0) if cold else Color(1.0, 0.45, 0.1), 0.22 * k), true, -1, true)
		draw_circle(one.at, one.r * (0.4 + k), Color(0.7 + 0.2 * k, 0.9, 1.0, k) if cold else Color(1.0, 0.6 + 0.3 * k, 0.25 + 0.4 * k, k), true, -1, true)
	var fly := (t - (ALL - EMBER)) / EMBER
	if fly <= 0.0: return
	var top := from - Vector2(0, card.size.y * 0.35)
	var end: Vector2 = to.call()
	var over := Vector2(end.x, minf(top.y + 60.0, end.y))
	var tail := Vector2.INF
	for i in range(9, -1, -1):  # a streak behind it, so that the eye can follow
		var e := pow(clampf(fly - i * 0.03, 0.0, 1.0), 1.7)
		var here := top.lerp(over, e).lerp(over.lerp(end, e), e)
		var glow := Color(0.62, 0.86, 1.0) if cold else Color(1.0, 0.72 - i * 0.04, 0.3)
		if tail != Vector2.INF: draw_line(tail, here, Color(glow, 0.8 - i * 0.08), 26.0 - i * 2.6, true)
		tail = here
	draw_circle(tail, 19.0, Color(0.86, 0.96, 1.0) if cold else Color(1.0, 0.86, 0.5), true, -1, true)
