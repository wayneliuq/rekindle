class_name Gains
extends Control
## What the player claims flies from the finger to where it is kept: Sparks and Shards to the purse at the top, which counts them as they
## arrive, a perk or a title to its place. So nothing has to open to say what came.

const FLY := 0.6  ## seconds from the finger to the purse
const NEXT := 0.05  ## seconds between two that leave together
const OPENS := 0.4  ## seconds the castle has to open before what a siege brought leaves
const STAY := 1.4  ## seconds for which the purse says how much came
const EACH := { "embers": 50.0, "shards": 2.0 }  ## one picture flies for so many

var castle: Castle
var purse := {}  ## "embers" and "shards" -> [the button at the top, its number]
var _late := { "embers": 0.0, "shards": 0.0 }  ## what is still flying, and not counted at the top yet
var _air: Array[Dictionary] = []
var _came := {}  ## "embers" or "shards" -> [how much came, seconds left to say so]


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE


## Sends off what was just paid out: "embers", "shards", and "more", a list of [words, a function that finds the piece of the screen where
## they are kept]. They start at the finger, or where "from" says once the page is there.
func send(got: Dictionary) -> void:
	var from: Callable = got.get("from", _finger)
	var wait := OPENS if got.has("from") else 0.0
	for what in EACH:
		var n: float = got.get(what, 0.0)
		if not n: continue
		_late[what] += n
		if Prefs.v.calm:
			_land(what, n)
			continue
		var many := clampi(ceili(n / EACH[what]), 3, 8)
		for i in many: _air.append({ "t": -NEXT * i - wait, "what": what, "n": n if i == many - 1 else 0.0, "from": from, "off": Drops.about(60, 40) })
	var more: Array = got.get("more", [])
	if Prefs.v.calm: return
	for i in more.size(): _air.append({ "t": -0.25 * i - wait, "words": more[i][0], "to": more[i][1], "from": from })


func busy() -> bool:
	return not _air.is_empty()


## What the purse shows of what there is.
func counted(what: String, all: float) -> float:
	return all - _late[what]


## The menus close: everything has arrived.
func done() -> void:
	_air.clear()
	_came.clear()
	for what in _late: _late[what] = 0.0
	queue_redraw()


func _finger() -> Vector2:
	return Sheet.touched


func _place(at: Vector2) -> Vector2:
	return at if at != Vector2.INF else size * 0.5


func _land(what: String, n: float) -> void:
	_late[what] -= n
	_came[what] = [(_came[what][0] if _came.has(what) else 0.0) + n, STAY]
	if purse.has(what) and is_instance_valid(purse[what][1]): purse[what][1].text = castle.in_purse(what)


func _process(dt: float) -> void:
	if _air.is_empty() and _came.is_empty(): return
	Frames.wake()
	for x in _air:
		x.t += dt
		if x.from is Callable and x.t >= 0.0: x.from = _place(x.from.call()) + x.get("off", Vector2.ZERO)
		if x.t < FLY: continue
		if x.get("n"): _land(x.what, x.n)
		_answer(_goal(x))
	_air = _air.filter(func(x): return x.t < FLY)
	for what in _came.keys():
		_came[what][1] -= dt
		if _came[what][1] <= 0.0: _came.erase(what)
	queue_redraw()


## The piece of the screen this one flies to, or null when it isn't there.
func _goal(x: Dictionary) -> Control:
	var to = x.to.call() if x.has("to") else purse.get(x.what, [null])[0]
	return to if is_instance_valid(to) and to.is_visible_in_tree() else null


## What something arrived at lights up for a moment.
func _answer(to: Control) -> void:
	if to == null: return
	to.modulate = Color(1.5, 1.4, 1.15)
	to.create_tween().tween_property(to, "modulate", Color.WHITE, 0.25)


func _draw() -> void:
	for x in _air:
		if x.from is Callable: continue
		var part: float = x.t / FLY
		var e := pow(part, 1.8)
		var goal := _goal(x)
		var to: Vector2 = goal.get_global_rect().get_center() if goal else x.from - Vector2(0, 300)
		to = to.clamp(Vector2(0, castle.top_y()), size)  # its place may be scrolled out of sight
		var at: Vector2 = x.from.lerp(to, e) - Vector2(0, 140.0 * sin(PI * part))
		var pale := minf(1.0, (1.0 - part) * 16.0)
		if x.has("words"): _pill(x.words, at, pale)
		else:
			var big := lerpf(84.0, 50.0, e)
			draw_texture_rect(Art.icon(x.what), Rect2(at - Vector2(big, big) * 0.5, Vector2(big, big)), false, Color(1, 1, 1, pale))
	for what in _came:
		if not purse.has(what) or not is_instance_valid(purse[what][0]): continue
		var r: Rect2 = purse[what][0].get_global_rect()
		_pill("+" + J.loc(_came[what][0]), Vector2(r.get_center().x, r.end.y + 34.0), minf(1.0, _came[what][1] * 4.0))


func _pill(words: String, at: Vector2, pale: float) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 40).x
	var x := clampf(at.x - w * 0.5, 40.0, size.x - w - 40.0)
	draw_style_box(Look.flat(Color(Look.INK, 0.9 * pale), Color(Look.GOLD, pale), 3, 32), Rect2(x - 24.0, at.y - 32.0, w + 48.0, 64))
	draw_string(Look.bold, Vector2(x, at.y + 14.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color(Look.GOLD, pale))
