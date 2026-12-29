class_name CloseCall
extends TextureRect
## The last chance: an enemy is about to walk through the gate, so the battle goes slowly and the gate glows red.
## Enemies come all the time, so this has limits: each enemy slows the battle once, for LASTS seconds at most, and then
## ordinary enemies have to let it rest for a while. Elites and bosses never have to wait for that.

const SLOW := 0.25  ## how fast the battle goes meanwhile
const NEAR := 1.5  ## it begins when an enemy will be through in this many seconds of battle
const LASTS := 4.0  ## seconds, on the clock on the wall
const REST := 12.0
const RED := Color("ff3a22")

var left := 0.0  ## seconds it still lasts
var rest := 0.0
var _seen := {}  ## the enemies that had theirs


func _init() -> void:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(RED, 0.75))
	g.gradient.set_color(1, Color(RED, 0.0))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 1.0)
	g.fill_to = Vector2(0.5, 0.0)
	texture = g
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mouse_filter = MOUSE_FILTER_IGNORE
	modulate.a = 0.0


func start() -> void:
	left = 0.0
	rest = 0.0
	_seen.clear()


func slows() -> bool:
	return left > 0.0


## Runs on the clock on the wall, while the battle isn't held.
func tick(s: Dictionary, real: float) -> void:
	left = maxf(0.0, left - real)
	rest = maxf(0.0, rest - real)
	var close := at_gate(s)
	if close.is_empty(): left = 0.0
	for e in close:
		if _seen.has(e.id) or (rest > 0.0 and not _great(e)): continue
		if left <= 0.0:
			Prefs.buzz(30)
			if _great(e): Sound.play("riser")
		_seen[e.id] = true
		left = LASTS
		rest = LASTS + REST


func glow(real: float) -> void:
	modulate.a = move_toward(modulate.a, 1.0 if slows() else 0.0, real * 4.0)


## The enemies that will be through the gate in a moment, at the pace they walk now.
static func at_gate(s: Dictionary) -> Array:
	return Lane.alive(s).filter(func(e): return not e.get("stroll") and e.get("v", 0.0) > 0.0 and e.y / e.v <= NEAR)


static func _great(e: Dictionary) -> bool:
	return J.t(e.get("boss")) or J.t(e.get("elite"))
