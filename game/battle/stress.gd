extends Control
## Battle test: can this phone draw a full fight in the new art, smoothly and without running out of memory?
## 8 turrets, 30 enemies, 24 drawn frames a second, everything else at the screen's own rate. Every turret and each of the
## 9 enemy kinds loads its own copy of the art, because the real game will hold that many different pictures.
## Buttons switch the look (A, B, C) and the crowd. The numbers at the top say if it holds up.

const MAP := Vector2(260, 353)  ## art units
const U := 10.0  ## art units per modelling unit
const TILT := deg_to_rad(50.0)  ## the camera looks down at this angle
const LOOKS := ["A", "B", "C"]
const TURRETS := 8
const ENEMY_KINDS := 9
const FPS_ART := 24.0
## Height and size of the turret's barrel in each look, to know where shots leave from.
const BARREL := { "A": Vector2(4.54, 1.0), "B": Vector2(3.94, 1.22), "C": Vector2(3.94, 1.22) }
const HEADINGS := [0.0, 0.58, 1.16, -0.58, -1.16]  ## the directions each enemy sheet has, one per 2 rows

var look := "B"
var crowd := 30
var now := 0.0
var foes: Array[Dictionary] = []
var towers: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var turret_art: Array[Texture2D] = []
var enemy_art: Array[Texture2D] = []
var frame_ms: PackedFloat32Array = []
var slow := 0  ## frames that took longer than 1/50 s since the look was picked
var frames := 0

@onready var world: Node2D = $World
@onready var ground: Sprite2D = $World/Map
@onready var units: Node2D = $World/Units
@onready var drops: Drops = $World/Drops
@onready var info: Label = $Info


func _ready() -> void:
	RealmMap.boot()
	units.draw.connect(_draw_units)
	resized.connect(_fit)
	_fit()
	for l in LOOKS: _button(l, func(): show_look(l))
	for n in [30, 60, 120]: _button("%d enemies" % n, func(): crowd = n; foes.clear(); _reset())
	var pads: Array = RealmMap.map_of(0.0).sites
	for i in TURRETS: towers.append({ "at": _screen(pads[[0, 1, 2, 3, 9, 11, 12, 13][i]].pt), "fired": -9.0, "cool": i * 0.13, "aim": null, "phase": i * 5 })
	show_look(look)


func _fit() -> void:
	world.scale = Vector2.ONE * size.x / MAP.x
	world.position = Vector2(0, maxf(0.0, size.y * 0.07))


func _button(text: String, press: Callable) -> void:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size.y = 130
	b.add_theme_font_size_override("font_size", 40)
	b.pressed.connect(press)
	$Buttons.add_child(b)


## Everything the look changes comes from art/battle/<look>_*.webp, so a new look is four files and a line in BARREL.
func show_look(l: String) -> void:
	look = l
	turret_art.clear()
	enemy_art.clear()
	ground.texture = load("res://art/battle/%s_map.webp" % l)
	ground.scale = MAP / ground.texture.get_size()
	ground.material.set_shader_parameter("mask", load("res://art/battle/%s_mask.webp" % l))
	ground.material.set_shader_parameter("look", LOOKS.find(l))
	turret_art = _copies("res://art/battle/%s_turret.webp" % l, TURRETS)
	enemy_art = _copies("res://art/battle/%s_enemy.webp" % l, ENEMY_KINDS)
	drops.colors = { "A": [Color(0.52, 0.74, 0.74), Color(0.72, 0.82, 0.80)], "B": [Color(0.25, 0.78, 0.84), Color(0.80, 0.97, 0.96)], "C": [Color(0.18, 0.66, 0.74), Color(0.62, 0.95, 0.90)] }[l]
	_reset()


func _copies(path: String, n: int) -> Array[Texture2D]:
	var first: Texture2D = load(path)
	var out: Array[Texture2D] = [first]
	var image := first.get_image()
	while out.size() < n: out.append(ImageTexture.create_from_image(image))
	return out


func _reset() -> void:
	frame_ms.clear()
	slow = 0
	frames = -30  # loading makes the first frames slow; they say nothing about the fight


## Rules space (x 0..1, y 0..100 from the walls) to art units.
func _screen(p: Dictionary) -> Vector2:
	return Vector2(260.0 * (0.045 + p.x * 0.91), 10.6667 + 368.6667 * (1.0 - p.y / 100.0))


func _process(dt: float) -> void:
	now += dt
	_measure(dt)
	var path: Array = RealmMap.map_of(0.0).paths[0]
	while foes.size() < crowd: foes.append({ "left": 100.0 - foes.size() * 90.0 / crowd, "speed": randf_range(2.6, 3.4), "side": randf_range(-2.6, 2.6), "kind": foes.size() % ENEMY_KINDS, "phase": randf(), "flash": 0.0, "at": Vector2.ZERO, "row": 0, "heading": 0.0 })
	for f in foes:
		f.left -= f.speed * dt
		if f.left < 9.0: f.left = 100.0  # through the gate, and back to the start
		f.flash = maxf(0.0, f.flash - dt * 5.0)
		var at := _screen(RealmMap.point_at(path, f.left, f.side, 60.0))
		var step := at - _screen(RealmMap.point_at(path, f.left + 0.5, f.side, 60.0))
		f.at = at
		f.heading = lerp_angle(f.heading, atan2(step.x, step.y / sin(TILT)), 0.12)
		var best := 9.0
		for i in HEADINGS.size():
			var off := absf(HEADINGS[i] - f.heading)
			if off < best:
				best = off
				f.row = i
	for t in towers: _tower(t, dt)
	for s in shots:
		s.t += dt
		var k: float = minf(1.0, s.t / 0.3)
		var to: Vector2 = s.foe.at - Vector2(0, 9)
		var bend: Vector2 = s.from + Vector2(-minf(30.0, s.from.distance_to(to) * 0.5), 15)
		var p: Vector2 = s.from.bezier_interpolate(bend, bend, to, k)
		for i in 6: drops.add(p + Vector2(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6)), (to - bend).normalized() * randf_range(40, 110), randf_range(0.12, 0.3), randf_range(1, 2.3), 0, 0.0, 90.0, 2.6)
		if k >= 1.0:
			drops.splash(to)
			s.foe.flash = 1.0
	shots = shots.filter(func(s): return s.t < 0.3)
	units.queue_redraw()


func _tower(t: Dictionary, dt: float) -> void:
	t.cool -= dt
	if t.aim != null and now - t.fired >= 5.0 / FPS_ART:
		var muzzle := _muzzle(t.at)
		drops.jet(muzzle, 2.62)
		shots.append({ "from": muzzle, "foe": t.aim, "t": 0.0 })
		t.aim = null
	if t.cool > 0.0: return
	for f in foes:
		if f.at.distance_to(t.at) < 92.0 and f.at.x < t.at.x:
			t.aim = f
			t.fired = now
			t.cool = 1.05
			return
	t.cool = 0.2


func _muzzle(at: Vector2) -> Vector2:
	var b: Vector2 = BARREL[look]
	var r := 2.35 * b.y
	return at + U * Vector2(r * cos(-2.5), -(r * sin(-2.5) * sin(TILT) + (b.x + 0.29) * cos(TILT)))


## Everything that stands on the map, drawn from the back to the front.
func _draw_units() -> void:
	var all: Array = []
	for f in foes: all.append([f.at.y, f, null])
	for i in towers.size(): all.append([towers[i].at.y + 4.0, null, i])
	all.sort_custom(func(a, b): return a[0] < b[0])
	for a in all:
		if a[1] != null: _draw_foe(a[1])
		else: _draw_tower(a[2])


func _cell(tex: Texture2D, i: int, cols: int, rows: int) -> Rect2:
	var s := tex.get_size() / Vector2(cols, rows)
	return Rect2(Vector2(i % cols, i / cols) * s, s)


func _draw_tower(i: int) -> void:
	var t := towers[i]
	var since: float = (now - t.fired) * FPS_ART
	var frame: int = 24 + int(since) if since < 24.0 else (int(now * FPS_ART) + t.phase) % 24
	var at: Vector2 = t.at + U * Vector2(0.95 - 4.1, -(4.1 + 2.3 * cos(TILT)))
	units.draw_texture_rect_region(turret_art[i], Rect2(at, Vector2(82, 82)), _cell(turret_art[i], frame, 8, 6))


func _draw_foe(f: Dictionary) -> void:
	var tex := enemy_art[f.kind]
	var frame: int = f.row * 24 + int((now * 0.85 + f.phase) * FPS_ART) % 24
	var at: Vector2 = f.at + U * Vector2(0.12 - 1.85, -(1.95 + 1.28 * cos(TILT)))
	var glow: float = 1.0 + f.flash * 0.8
	units.draw_texture_rect_region(tex, Rect2(at, Vector2(37, 39)), _cell(tex, frame, 12, 10), Color(glow, glow, glow, clampf(minf((100.0 - f.left) / 5.0, (f.left - 9.0) / 5.0), 0.0, 1.0)))


func _measure(dt: float) -> void:
	frames += 1
	if frames <= 0: return
	frame_ms.append(dt * 1000.0)
	if frame_ms.size() > 300: frame_ms.remove_at(0)
	if dt > 0.02: slow += 1
	if frames % 15: return
	var sorted := Array(frame_ms)
	sorted.sort()
	var mean: float = sorted.reduce(func(a, b): return a + b) / sorted.size()
	var mb := 1048576.0
	info.text = "Look %s   %.0f fps   slowest 1%%: %.0f ms   late frames: %d of %d\nArt in memory: %.0f MB   whole app: %.0f MB   drops: %d   running %d:%02d" % [look, 1000.0 / mean, sorted[int(sorted.size() * 0.99)], slow, frames,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / mb, OS.get_static_memory_usage() / mb, drops.count(), int(now) / 60, int(now) % 60]
