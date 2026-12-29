class_name BossBand
extends Control
## The warning that a boss is on its way: claws rip the screen, jaws open, and a face lights up in the dark with the boss's name and when
## it comes. Then its powers slam in one at a time, each with the time to read it, so its length follows from the words. The enemies are
## seen to slow down as it opens, and to pick up again as it shuts. It looks nothing like an epic card's band (Summon).
## A boss that was ever beaten has a fast band without its powers, and the battle goes on under it. Elites have none.
##
## The faces are art/summon/boss-<name>.webp (tools/make_bosses.py draws them), the powers "signs" in data/foes.json.

const FULL := { "rips": 0.32, "opens": 0.80, "name": 0.85, "when": 1.15, "signs": 2.1, "closes": 0.35, "half": 0.32 }  ## seconds, on the clock on the wall
const FAST := { "rips": 0.14, "opens": 0.34, "name": 0.32, "when": 0.42, "life": 1.7, "closes": 0.2, "half": 0.2 }
const LOOK := 0.3  ## it takes this long to see that there is a new power,
const WORD := 0.25  ## and this long to read each of its words
const REST := 0.7  ## all of them stay for this long at the end
const SLAM := 0.14
const SLOW := 0.12  ## how fast the battle goes meanwhile
const MIDDLE := -0.27  ## how high its middle is, from the screen's middle in screen widths
const BLOOD := Color("ff4a35")

var summon: Summon  ## an epic card's band goes first
var t := -1.0  ## seconds since it began; below 0 when there is none
var fast := false
var _at := FULL
var _life := 0.0
var _signs := []  ## each power: "say", "at", "until"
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


## How long some words need to be read.
static func reads(text: String) -> float:
	return LOOK + WORD * text.split(" ").size()


## `left` is in how many seconds it comes; 0 when it comes now. `beaten`: was it ever, in any siege? An epic card and an
## open page go first.
func begin(name_: String, left: float, beaten: bool) -> void:
	_next.assign([name_, left, beaten])


func _begins(name_: String, left: float, beaten: bool) -> void:
	_drop()
	_next.clear()
	_name = name_
	_its = Words.boss(name_)
	fast = beaten
	_at = FAST if fast else FULL
	_plan()
	_seen[name_] = true
	_when = "%s coming%s" % ["are" if name_ == "The Gleaners" else "is", " in %d seconds" % roundi(left) if left > 0.0 else ""]
	t = 0.0
	_give("face", Art.tex(_file()))
	_give("tall", size.y / size.x)
	_give("middle", MIDDLE)
	_give("half_", _at.half)
	_give("opened", _at.opens)
	_give("large", 0.5 if fast else 0.72)
	_give("height", -0.12 if fast else -0.165)
	if left > 0.0: Sound.play("boss")
	Prefs.buzz(60, 0.8)
	tick(0.0)


## When each power comes, and when all is over.
func _plan() -> void:
	_signs.clear()
	_life = _at.get("life", 0.0)
	if fast: return
	var at: float = _at.signs
	for say in _its.signs:
		_signs.append({ "say": say, "at": at, "until": at + reads(say) })
		at += reads(say)
	_life = at + REST + _at.closes


func slows() -> bool:
	return t >= 0.0 and not fast and t < _life - _at.closes


## How fast the battle goes, when it would go at `rate`.
func pace(rate: float) -> float:
	if t < 0.0 or fast: return rate
	var slow := smoothstep(0.0, _at.opens, t) * (1.0 - smoothstep(_life - _at.closes, _life, t))
	return lerpf(rate, minf(rate, 1.0) * SLOW, slow)


## Runs on the clock on the wall. `covered`: is a page open?
func tick(real: float, covered := false) -> void:
	if _next and summon.t < 0.0 and not covered: _begins(_next[0], _next[1], _next[2])
	if t < 0.0: return
	if summon.t >= 0.0: return _drop()
	for x in _signs: if t < x.at + SLAM and t + real >= x.at + SLAM: _lands()
	t += real
	if t >= _life: return _drop()
	var on := clampf((t - _at.rips) / (_at.opens - _at.rips), 0.0, 1.0)
	var open := on * on * (1.0 + 0.12 * sin(on * PI)) * (1.0 - pow(smoothstep(_life - _at.closes, _life - 0.02, t), 2.0))
	var calm: bool = Prefs.v.calm
	_dark.modulate.a = open if calm else 1.0
	_give("t", 1.0 if calm else t)
	_give("open", 1.0 if calm else open)
	_give("claws", 0.0 if calm else minf(1.0, t / _at.rips))
	_give("claws_left", 0.0 if calm else 1.0 - smoothstep(_at.rips, _at.rips + 0.45, t))
	var glow := smoothstep(_at.opens - 0.15, _at.opens + 0.1, t) * (1.0 + 0.9 * exp(-maxf(0.0, t - _at.opens - 0.1) * 3.0))
	for x in _signs: if t > x.at + SLAM: glow += 0.8 * exp(-(t - x.at - SLAM) * 5.0)
	_give("awake", 1.0 if calm else glow)
	_words.queue_redraw()


func _lands() -> void:
	Sound.play("equip")
	Prefs.buzz(25)


## A tap ends it early, and still does what a tap there does.
func _input(ev: InputEvent) -> void:
	if t > _at.opens and t < _life - _at.closes and Look.let_go(ev): t = _life - _at.closes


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
	var out := 1.0 - smoothstep(_life - _at.closes - 0.05, _life - _at.closes + 0.1, t)
	var w := size.x
	var y := size.y * 0.5 + w * MIDDLE
	var title := _name.to_upper()
	var big := minf(0.135 * w, 0.135 * w * w * 0.88 / _wide(Look.title, title, 0.135 * w)) * (0.85 if fast else 1.0)
	if fast: y -= 0.05 * w
	var hit := 1.0 if Prefs.v.calm else smoothstep(_at.name, _at.name + 0.2, t)
	_line(Look.title, title, Vector2(w * 0.5, y + 0.118 * w), big, Color(BLOOD.lightened(0.75 * exp(-maxf(0.0, t - _at.name) * 2.5)), hit * out))
	_line(Look.bold, _when, Vector2(w * 0.5, y + 0.170 * w), 0.047 * w, Color(Look.PAPER, _comes(_at.when) * out))
	if not fast: _plates(y + 0.192 * w, out)


## What it can do, on plates of iron that slam in one after the other. The newest is large and bright until it has been read.
func _plates(y: float, out: float) -> void:
	var w := size.x
	var big := 0.040 * w
	var gap := 0.022 * w
	var wide := _signs.map(func(x): return _wide(Look.bold, x.say, big) + 0.045 * w)
	var all: float = wide.reduce(func(a, b): return a + b, 0.0) + gap * (_signs.size() - 1)
	var fit := minf(1.0, w * 0.92 / all)
	var x := -all * 0.5
	for i in _signs.size():
		_plate(_signs[i], Vector2(w * 0.5 + (x + wide[i] * 0.5) * fit, y + 0.033 * w), Vector2(wide[i], 0.066 * w), fit, out)
		x += wide[i] + gap


func _plate(its: Dictionary, at: Vector2, box: Vector2, fit: float, out: float) -> void:
	var calm: bool = Prefs.v.calm
	var in_ := 1.0 if calm else clampf((t - its.at) / SLAM, 0.0, 1.0)
	if in_ == 0.0: return
	var new := 0.0 if calm else 1.0 - smoothstep(its.until - 0.1, its.until + 0.1, t)
	var flash := 0.0 if calm else exp(-maxf(0.0, t - its.at - SLAM) * 8.0) * in_
	var c := Color(1, 1, 1, in_ * out)
	_words.draw_set_transform(at, 0.0, Vector2.ONE * fit * (1.0 + 0.16 * new + 1.6 * (1.0 - in_ * in_)))
	var a := box * 0.5
	var cut := box.y * 0.2
	var plate := PackedVector2Array([Vector2(cut - a.x, -a.y), Vector2(a.x, -a.y), Vector2(a.x, a.y - cut), Vector2(a.x - cut, a.y), Vector2(-a.x, a.y),
		Vector2(-a.x, cut - a.y)])
	_words.draw_colored_polygon(plate, Color("3a0b0c").lerp(Color("c42a1c"), new).lerp(Color(1, 0.85, 0.7), flash * 0.8) * c)
	plate.append(plate[0])
	_words.draw_polyline(plate, BLOOD.lerp(Look.PAPER, new * 0.6) * c, 2.5, true)
	var ink := Look.PAPER.lerp(Color("2a0606"), smoothstep(0.25, 0.6, flash))  # dark while the plate is bright
	var foot := Vector2(0.34 * box.y - a.x, box.y * 0.21)
	_words.draw_string(Look.bold, foot, its.say, HORIZONTAL_ALIGNMENT_LEFT, -1, int(box.y * 0.606), ink * c)
	_words.draw_set_transform(Vector2.ZERO)


func _comes(at: float) -> float:
	return 1.0 if Prefs.v.calm else smoothstep(at, at + 0.2, t)


func _line(font: Font, text: String, foot: Vector2, big: float, c: Color) -> void:
	var from := foot - Vector2(_wide(font, text, big) * 0.5, 0)
	_words.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), int(big * 0.2), Color(0.03, 0.0, 0.01, 0.85 * c.a))
	_words.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big), c)


static func _wide(font: Font, text: String, big: float) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(big)).x
