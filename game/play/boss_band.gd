class_name BossBand
extends Control
## The warning that a boss is on its way: claws rip the screen, jaws open, and a face lights up in the dark with the boss's name, when it
## comes and what it can do. It lasts as long as an epic card's band (Summon) and slows the battle as much, but looks nothing like it.
## A boss that comes back has a shorter one. Elites have none.
##
## The faces are art/summon/boss-<name>.webp (tools/make_bosses.py draws them), the powers "signs" in data/foes.json.

const FULL := 1.9  ## seconds on the clock on the wall
const SHORT := 1.2
const RIPS := 0.16  ## the claws are through,
const OPENS := 0.36  ## and the jaws open
const CLOSES := 0.12
const MIDDLE := -0.27  ## how high its middle is, from the screen's middle in screen widths
const BLOOD := Color("ff4a35")

var summon: Summon  ## an epic card's band goes first
var t := -1.0  ## seconds since it began; below 0 when there is none
var _life := FULL
var _name := ""
var _when := ""
var _its := {}
var _next := []  ## the boss that waits for an epic card's band to end
var _seen := {}  ## the bosses that have been announced in this siege
var _dark := ColorRect.new()
var _words := Control.new()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_dark.material = ShaderMaterial.new()
	_dark.material.shader = preload("res://play/boss_band.gdshader")
	_words.draw.connect(_draw_words)
	for n in [_dark, _words]:
		n.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(n)
	_drop()


func _ready() -> void:
	for n in [_dark, _words]: n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func start() -> void:
	_drop()
	_seen.clear()
	_next.clear()


## Has this boss been announced?
func told(name_: String) -> bool:
	return _seen.has(name_)


## `left` is in how many seconds it comes; 0 when it comes now. An epic card and an open page go first.
func begin(name_: String, left: float) -> void:
	_next.assign([name_, left])



func _begins(name_: String, left: float) -> void:
	_drop()
	_next.clear()
	_name = name_
	_its = Words.boss(name_)
	_life = SHORT if _seen.has(name_) else FULL
	_seen[name_] = true
	_when = "%s coming%s" % ["are" if name_ == "The Gleaners" else "is", " in %d seconds" % roundi(left) if left > 0.0 else ""]
	t = 0.0
	_give("face", Art.tex(_file()))
	_give("tall", size.y / size.x)
	_give("middle", MIDDLE)
	if left > 0.0: Sound.play("boss")
	Prefs.buzz(60, 0.8)
	tick(0.0)


func slows() -> bool:
	return t >= 0.0 and t < _life - CLOSES


## Runs on the clock on the wall. `covered`: is a page open?
func tick(real: float, covered := false) -> void:
	if _next and summon.t < 0.0 and not covered: _begins(_next[0], _next[1])
	if t < 0.0: return
	if summon.t >= 0.0: return _drop()
	t += real
	if t >= _life: return _drop()
	var on := clampf((t - RIPS) / (OPENS - RIPS), 0.0, 1.0)
	var open := on * on * (1.0 + 0.12 * sin(on * PI)) * (1.0 - pow(smoothstep(_life - CLOSES, _life - 0.02, t), 2.0))
	var calm: bool = Prefs.v.calm
	_dark.modulate.a = open if calm else 1.0
	_give("t", 1.0 if calm else t)
	_give("open", 1.0 if calm else open)
	_give("claws", 0.0 if calm else minf(1.0, t / RIPS))
	_give("claws_left", 0.0 if calm else 1.0 - smoothstep(RIPS, RIPS + 0.22, t))
	_give("awake", 1.0 if calm else smoothstep(0.34, 0.42, t) * (1.0 + 1.4 * exp(-maxf(0.0, t - 0.42) * 7.0)))
	_words.queue_redraw()


## A tap ends it early, and still does what a tap there does.
func _input(ev: InputEvent) -> void:
	if t > OPENS and slows() and Look.let_go(ev): t = _life - CLOSES


func _drop() -> void:
	t = -1.0
	_dark.modulate.a = 1.0
	for k in ["open", "claws", "claws_left"]: _give(k, 0.0)
	if _name: Art.let_go(_file())
	_words.queue_redraw()


func _file() -> String:
	return "summon/boss-%s.webp" % Art.slug(_name)


func _give(k: String, v: Variant) -> void:
	_dark.material.set_shader_parameter(k, v)


# ---------------- the words ----------------
func _draw_words() -> void:
	if t < 0.0: return
	var out := 1.0 - smoothstep(_life - CLOSES - 0.05, _life - CLOSES + 0.03, t)
	var w := size.x
	var y := size.y * 0.5 + w * MIDDLE
	var title := _name.to_upper()
	var big := minf(0.135 * w, 0.135 * w * w * 0.88 / _wide(Look.title, title, 0.135 * w))
	var hit := 1.0 if Prefs.v.calm else clampf((t - 0.40) / 0.07, 0.0, 1.0)
	var jolt := Vector2.ZERO if Prefs.v.calm else Vector2(randf_range(-1, 1), randf_range(-1, 1)) * 0.012 * w * exp(-maxf(0.0, t - 0.47) * 14.0) * hit
	_line(Look.title, title, Vector2(w * 0.5, y + 0.118 * w) + jolt, big, Color(BLOOD.lightened(0.75 * exp(-maxf(0.0, t - 0.47) * 6.0)), hit * out))
	_line(Look.bold, _when, Vector2(w * 0.5, y + 0.170 * w), 0.047 * w, Color(Look.PAPER, _comes(0.55) * out))
	_signs(y + 0.192 * w, out)


## What it can do, on plates of iron that flash up one after the other.
func _signs(y: float, out: float) -> void:
	var w := size.x
	var signs: Array = _its.signs
	var big := 0.040 * w
	var gap := 0.020 * w
	var wide := signs.map(func(x): return _wide(Look.bold, x, big) + 0.045 * w)
	var all: float = wide.reduce(func(a, b): return a + b, 0.0) + gap * (signs.size() - 1)
	var fit := minf(1.0, w * 0.94 / all)
	_words.draw_set_transform(Vector2(w * 0.5, y), 0.0, Vector2.ONE * fit)
	var x := -all * 0.5
	for i in signs.size():
		var at := 0.66 + 0.11 * i
		var seen := _comes(at) * out
		var flash := 0.0 if Prefs.v.calm else exp(-maxf(0.0, t - at) * 8.0)
		var box := Rect2(x, 0, wide[i], 0.066 * w)
		var cut := 0.014 * w
		var plate := PackedVector2Array([box.position + Vector2(cut, 0), Vector2(box.end.x, 0), Vector2(box.end.x, box.end.y - cut),
			Vector2(box.end.x - cut, box.end.y), Vector2(x, box.end.y), Vector2(x, cut)])
		if seen > 0.0:
			_words.draw_colored_polygon(plate, Color(Color("3a0b0c").lerp(Color(1, 0.8, 0.65), flash * 0.8), 0.92 * seen))
			plate.append(plate[0])
			_words.draw_polyline(plate, Color(BLOOD, seen), 2.5, true)
			_words.draw_string(Look.bold, Vector2(x + 0.0225 * w, 0.047 * w), signs[i], HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), Color(Look.PAPER, seen))
		x += wide[i] + gap
	_words.draw_set_transform(Vector2.ZERO)


func _comes(at: float) -> float:
	return 1.0 if Prefs.v.calm else smoothstep(at, at + 0.06, t)


func _line(font: Font, text: String, foot: Vector2, big: float, c: Color) -> void:
	var from := foot - Vector2(_wide(font, text, big) * 0.5, 0)
	_words.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(big * 0.2), Color(0.03, 0.0, 0.01, 0.85 * c.a))
	_words.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), c)


static func _wide(font: Font, text: String, big: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x
