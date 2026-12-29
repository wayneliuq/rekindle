class_name Summon
extends Control
## The moment in which an epic card is summoned: the battle nearly stands still, and a wide band opens across it. In the band a sky
## moves, a black shape stands against its light, and a line of words lands. The battle stays in view around it, and so does the place
## the card was played on. Again in the same siege, the band is narrower and quick, and the battle keeps its speed. What a card shows
## and says is its line in FieldEpics.LANDINGS.
##
## Its shape is art/summon/<card>.webp (tools/make_summons.py draws them). A painting named art/summon/<card>-sky.webp takes the
## place of the moving sky.

const FULL := 1.55  ## seconds on the clock on the wall
const QUICK := 0.75
const LINE := 0.10  ## a line of light runs across the screen,
const OPENS := 0.30  ## and by then the band has opened from there
const CLOSES := 0.18
const SLOW := 0.08  ## how fast the battle goes meanwhile
const LIGHT := Vector2(0.0, -0.32)  ## where a sky's light is unless a card says otherwise: from the picture's middle, in screen widths
const HALF := 0.33  ## half the band's height, in screen widths,
const NARROW := 0.20  ## and of the quick one
const PLACES := [-0.56, 0.02]  ## where its middle can be: over the upper or the lower half of the map
const SLANT := 0.1
## The skies in the shader's order, each with its darkest colour, its own and its light.
const SKIES := {
	"deep": [Color("03101d"), Color("0f5f7e"), Color("8feaff")], "blaze": [Color("260806"), Color("b0440e"), Color("ffc75c")],
	"storm": [Color("060a15"), Color("2d4669"), Color("bcd8ff")], "fire": [Color("150303"), Color("bf2a08"), Color("ffb03c")],
	"wood": [Color("06110b"), Color("2c6638"), Color("e4f08c")], "frost": [Color("0a1a35"), Color("4f8bbf"), Color("e8f8ff")],
	"forge": [Color("130a06"), Color("7c3b15"), Color("ffc068")], "night": [Color("040516"), Color("232d6b"), Color("dfe7ff")] }

signal skipped(secs: float)  ## a tap cut it short by so much

var t := -1.0  ## seconds since it began; below 0 when there is none
var quick := false
var _sky := ColorRect.new()
var _words := Control.new()
var _its := {}
var _middle := 0.0
var _name := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_sky.mouse_filter = MOUSE_FILTER_IGNORE
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_sky.material = ShaderMaterial.new()
	_sky.material.shader = preload("res://play/summon.gdshader")
	_words.draw.connect(_draw_words)
	for n in [_sky, _words]: add_child(n)
	_give("open", 0.0)  # drawn once with nothing to see, so that the phone has it ready when it is needed
	_give("drawn", 0.0)


func _ready() -> void:
	for n in [_sky, _words]: n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


## How long before the card lands on the map.
static func ahead(quick_: bool) -> float:
	return 0.0 if quick_ else FULL - CLOSES


## `at` is where the card was played, on the screen.
func begin(name_: String, at: Vector2, quick_: bool) -> void:
	_drop()
	_name = name_
	_its = FieldEpics.LANDINGS[name_]
	quick = quick_
	t = 0.0
	var pad := (at.y - size.y * 0.5) / size.x
	var clear := (NARROW if quick else HALF) + 0.10  # the card's own place stays in view
	_middle = minf(PLACES[0], pad - clear) if pad > (PLACES[0] + PLACES[1]) * 0.5 else maxf(PLACES[1], pad + clear)
	var art := "summon/%s-sky.webp" % Art.slug(name_)
	var painted := ResourceLoader.exists(Art.ROOT + art)
	var look: Array = SKIES[_its.sky]
	var its := { "sky": SKIES.keys().find(_its.sky), "low": look[0], "mid": look[1], "lit": look[2],
		"sun": _its.get("sun", LIGHT),
		"tall": size.y / size.x, "shape": Art.tex(_file()), "has_painting": painted, "middle": _middle, "slant": SLANT,
		"half_": NARROW if quick else HALF, "dim": 0.22 if quick else 0.5, "large": _its.get("large", 0.85),
		"height": _its.get("height", -0.30), "out_": 0.0 if _its.has("roof") else 0.10 }
	if painted: its.painted = Art.tex(art)
	for k in its: _give(k, its[k])
	tick(0.0)


## The battle nearly stands still.
func slows() -> bool:
	return t >= 0.0 and not quick and t < FULL - CLOSES


## Runs on the clock on the wall.
func tick(real: float) -> void:
	if t < 0.0: return
	t += real
	var life := QUICK if quick else FULL
	if t >= life: return _drop()
	var on := clampf((t - LINE) / (OPENS - LINE), 0.0, 1.0)
	var open := (1.0 + 0.10 * sin(on * PI)) * smoothstep(0.0, 1.0, on) * (1.0 - smoothstep(life - CLOSES, life - 0.04, t))
	if Prefs.v.calm:  # it fades in and stands still
		_sky.modulate.a = minf(1.0, open)
		_give("open", 1.0)
		_give("drawn", 1.0)
		_give("t", 0.9)
	else:
		_sky.modulate.a = 1.0 - smoothstep(life - 0.05, life, t)
		_give("open", open)
		_give("drawn", minf(1.0, t / LINE))
		_give("t", t * (1.6 if quick else 1.0))
		_give("rise", 0.12 * pow(1.0 - minf(1.0, t / 0.7), 3.0))
	_words.queue_redraw()


## A tap ends the long one early, and does what it always does.
func _input(ev: InputEvent) -> void:
	if t < OPENS or not slows() or not Look.let_go(ev): return
	var left := FULL - CLOSES - t
	t += left
	skipped.emit(left)


func _drop() -> void:
	if t < 0.0: return
	t = -1.0
	_give("open", 0.0)
	_give("drawn", 0.0)
	Art.let_go(_file())
	Art.let_go(_file("-sky"))
	_words.queue_redraw()


func _file(more := "") -> String:
	return "summon/%s%s.webp" % [Art.slug(_name), more]


func _give(k: String, v: Variant) -> void:
	_sky.material.set_shader_parameter(k, v)


# ---------------- the words ----------------
## From the middle of the band, along its slant.
func _along() -> Transform2D:
	return Transform2D(-atan(SLANT), Vector2(size.x * 0.5, size.y * 0.5 + size.x * _middle))


## One word after the other comes down on the screen, large, and settles.
func _draw_words() -> void:
	if t < 0.0: return
	var out := 1.0 - smoothstep(QUICK - CLOSES, QUICK - 0.06, t) if quick else 1.0 - smoothstep(FULL - CLOSES, FULL - 0.08, t)
	var lit: Color = SKIES[_its.sky][2]
	var rows := _rows()
	var high := (76.0 if quick else 116.0) * size.x / 1080.0
	# they stand along the band's slant
	_words.draw_set_transform_matrix(_along())
	var y := size.x * ((NARROW if quick else HALF) - 0.045) - high * 0.98 * (rows.size() - 1)
	if not quick: _line(_name.to_upper(), y - high * 1.02, high * 0.27, Color(lit, out * smoothstep(0.2, 0.45, t)))
	var n := 0
	for row in rows:
		var big := high * minf(1.0, size.x * 0.88 / _wide(" ".join(row), high))
		var x := -_wide(" ".join(row), big) * 0.5
		for word in row:
			var wide := _wide(word, big)
			var come := 1.0 if Prefs.v.calm else clampf((t - (0.06 if quick else 0.24) - n * (0.03 if quick else 0.07)) / 0.16, 0.0, 1.0)
			_word(word, Vector2(x + wide * 0.5, y), big, wide, come, out, lit)
			x += _wide(word + " ", big)
			n += 1
		y += big * 0.98


func _word(word: String, at: Vector2, big: float, wide: float, come: float, out: float, lit: Color) -> void:
	if come <= 0.0: return
	var grown := 1.0 + 1.1 * pow(1.0 - come, 2.0)
	var from := Vector2(-wide * 0.5, 0)
	var seen := come * out
	_words.draw_set_transform_matrix(_along() * Transform2D(0.0, Vector2.ONE * grown, 0.0, at))
	_words.draw_string_outline(Look.title, from, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(big * 0.34), Color(lit, 0.10 * seen))
	_words.draw_string_outline(Look.title, from + Vector2(0, big * 0.03), word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(big * 0.17),
		Color(0.01, 0.01, 0.03, 0.8 * seen))
	_words.draw_string(Look.title, from, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), Color(Color.WHITE.lerp(lit, 0.22 * come), seen))
	_words.draw_set_transform_matrix(_along())


## The card's name, small, between two fine lines.
func _line(text: String, y: float, big: float, c: Color) -> void:
	var gap := big * 0.22
	var wide := 0.0
	for l in text: wide += Look.bold.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x + gap
	var x := -wide * 0.5
	for side in [-1.0, 1.0]:
		var near: float = side * (wide * 0.5 + big * 0.5)
		_words.draw_line(Vector2(near, y - big * 0.34), Vector2(near + side * size.x * 0.11, y - big * 0.34), Color(c, c.a * 0.6), 2.0)
	for l in text:
		_words.draw_string_outline(Look.bold, Vector2(x, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(big * 0.4), Color(0.01, 0.01, 0.03, 0.75 * c.a))
		_words.draw_string(Look.bold, Vector2(x, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), c)
		x += Look.bold.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x + gap


## The words in two rows of about the same length; short ones and the quick strip have one.
func _rows() -> Array:
	var words: PackedStringArray = _its.say.split(" ")
	if quick and _its.say.length() < 22 or words.size() < 3: return [Array(words)]
	var best := 1
	var least := INF
	for i in range(1, words.size()):
		var gap := absf(" ".join(words.slice(0, i)).length() - " ".join(words.slice(i)).length() + 0.5)
		if gap < least:
			least = gap
			best = i
	return [Array(words.slice(0, best)), Array(words.slice(best))]


static func _wide(text: String, big: float) -> float:
	return Look.title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x
