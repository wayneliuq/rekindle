class_name RuneAltar
extends Control
## The round stone table on which runes merge: the rune in the middle, and around it what it is made of. What the player has shines and
## has a line of light to the middle. Nothing moves until something was made.

const WIDE := 500.0
const FAR := 178.0  ## from the middle to a part
const FLY := 0.34  ## seconds until the parts are in the middle
const FLASH := 0.5

var id := ""
var _parts := []  ## [rune, is it there], in a ring
var _came := []  ## what flies to the middle
var _t := 9.0


static func of(m: Dictionary, rune: String, came: Array, look: Callable) -> RuneAltar:
	var a := new()
	a.id = rune
	a.custom_minimum_size = Vector2(WIDE, WIDE)
	a.mouse_filter = MOUSE_FILTER_IGNORE
	a.size_flags_vertical = SIZE_SHRINK_CENTER
	a._came = came
	a._parts = ring(m, rune)
	for i in a._parts.size():
		var p: Array = a._parts[i]
		var b := RuneStone.button(p[0], 132.0, 1 if p[1] else 0, look.bind(p[0]))
		b.position = a._spot(i, a._parts.size()) - Vector2(66, 66)
		a.add_child(b)
	if came and not Prefs.v.calm: a._t = 0.0
	return a


## What lies around a rune, and for each part whether the player has it or can merge it first. Around a rune of level 1 lie the runes that
## a trade would take.
static func ring(m: Dictionary, rune: String) -> Array:
	var out := []
	if not Runes.of(rune).has("of"):
		var bill := Runebook.trade_bill(m, rune)
		for x in bill: for i in int(bill[x]): out.append([x, true])
		return out
	var left: Dictionary = m.runes.duplicate()
	for x in Runes.of(rune).of:
		var took := { "uses": {}, "lacks": {} }
		Runebook.take(left, x, took)
		out.append([x, not took.lacks])
	return out


func _spot(i: int, n: int) -> Vector2:
	return Vector2(WIDE, WIDE) * 0.5 + Vector2.from_angle(-PI * 0.5 + TAU * (i + (0.5 if n == 2 or n == 4 else 0.0)) / n) * FAR


func _process(dt: float) -> void:
	if _t > FLY + FLASH:
		for b in get_children(): b.modulate.a = 1.0
		return set_process(false)
	_t += dt
	for b in get_children(): b.modulate.a = clampf((_t - FLY) / FLASH, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var m := Vector2(WIDE, WIDE) * 0.5
	_slab(m)
	var n := _parts.size()
	var still := clampf((_t - FLY) / FLASH, 0.0, 1.0)
	for i in n:
		if not _parts[i][1]: continue
		var to := _spot(i, n)
		var color := RuneStone.glow(_parts[i][0])
		for w in [20.0, 11.0, 4.0]: draw_line(m.lerp(to, 0.3), m.lerp(to, 0.72), Color(color, (0.16 if w > 4.0 else 0.9) * still), w, true)
		RuneStone.shine(self, to, 138.0, color, still)
	var all: bool = n > 0 and _parts.all(func(p): return p[1]) or n == 0
	var wide := 196.0
	if _t < FLY:
		for i in _came.size(): if _came[i]:
			var k := ease(_t / FLY, 2.2)
			RuneStone.draw(self, _came[i], _spot(i, _came.size()).lerp(m, k), lerpf(124.0, 60.0, k))
		if not _came[0]: wide *= ease(_t / FLY, 0.4)  # a random one comes up by itself
		else: return
	elif _t < FLY + FLASH:
		var k := (_t - FLY) / FLASH
		draw_circle(m, lerpf(70.0, 250.0, ease(k, 0.35)), Color(1.0, 0.86, 0.5, 0.5 * (1.0 - k)), true, -1, true)
		draw_arc(m, lerpf(60.0, 236.0, ease(k, 0.3)), 0.0, TAU, 48, Color(1.0, 0.95, 0.8, 1.0 - k), 7.0, true)
		wide *= 1.0 + 0.3 * (1.0 - ease(k, 0.3))
	if all: RuneStone.shine(self, m, wide, RuneStone.glow(id))
	RuneStone.draw(self, id, m, wide, Color.WHITE if all else Color(0.62, 0.66, 0.74))


## A round slab with a cut ring, lit from above on the left like the stones.
func _slab(m: Vector2) -> void:
	draw_circle(m + Vector2(4, 9), 243.0, Color(0, 0, 0, 0.45), true, -1, true)
	draw_circle(m, 242.0, Color("46525f"), true, -1, true)
	draw_arc(m, 239.0, PI * 0.95, PI * 1.75, 40, Color("8a98a6", 0.75), 5.0, true)
	draw_arc(m, 239.0, -PI * 0.05, PI * 0.75, 40, Color("141b22", 0.9), 6.0, true)
	draw_circle(m, 231.0, Color("2a343f"), true, -1, true)
	for r in [224.0, 128.0]:
		draw_arc(m + Vector2(1.5, 2), r, 0.0, TAU, 72, Color("5b6875", 0.5), 4.0, true)
		draw_arc(m, r, 0.0, TAU, 72, Color("10161c"), 5.0, true)
	for i in 32:
		var way := Vector2.from_angle(TAU * i / 32.0)
		draw_line(m + way * 206.0, m + way * (219.0 if i % 4 else 198.0), Color("10161c", 0.9), 4.0, true)
	draw_circle(m, 116.0, Color("1a222b"), true, -1, true)
	draw_arc(m, 114.0, PI * 0.95, PI * 1.75, 40, Color("0b0f14"), 6.0, true)
	draw_arc(m, 114.0, -PI * 0.05, PI * 0.75, 40, Color("55626f", 0.7), 4.0, true)
