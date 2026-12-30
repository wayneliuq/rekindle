extends SceneTree
## film.gd -- cards|layers : cards of the game turned in the hand, before and after
var mode := "cards"
var t := 0.0
var pairs := []
var hold: Control
var s := {}
const LEN := 4.0
const LEAD := 0.0
# top of the window in the square picture, how much larger the front is, where it stands (0 = floats), may it rise over the frame
const LAY := {"The World Root": [0.0, 1.03, 0.9, false], "The Warwolf": [0.07, 1.04, 0.95, true], "Grand Muster": [0.09, 1.05, 0.88, true],
	"Abyssal Harpoon": [0.13, 1.04, 0.0, true], "Moonwheel": [0.08, 1.04, 0.86, true], "Caldera": [0.03, 1.03, 0.75, false]}
const LEAN := "shader_type canvas_item; uniform vec2 move; uniform float base; uniform vec2 from; uniform float u; varying vec2 at; void vertex(){ VERTEX += base > 0.0 ? move * (base - UV.y) / base * 1.3 : move; at = VERTEX / u + from; } void fragment(){ vec2 g = abs(at - vec2(128.0, 137.0)) / vec2(126.0, 152.0); float d = min((g.x + g.y - 1.0) * 90.0, length(at - vec2(848.0, 128.0)) - 102.0); COLOR.a *= smoothstep(-1.0, 1.0, d); }"

func _initialize() -> void:
	mode = OS.get_cmdline_user_args()[0]
	_go.call_deferred()

func _go() -> void:
	J.boot()
	Words.boot()
	s = siege()
	Prefs.v.calm = false
	Prefs.v.saver = false
	hold = Control.new()
	hold.theme = Look.theme()
	root.add_child(hold)
	var bg := ColorRect.new()
	bg.color = Color("171026")
	bg.size = Vector2(1200, 920)
	hold.add_child(bg)
	Foil._names = JSON.parse_string(FileAccess.get_file_as_string(Art.ROOT + "foil.json"))
	if mode == "cards":
		for n in [LAY.keys()[int(OS.get_cmdline_user_args()[1])]]:
			var a := make(n)
			swap(n)
			pairs.append([a, make(n, true), n])
		label("Now", 300); label("New", 900)
	else:
		swap("The Drowned King")
		pairs.append([make("The Drowned King"), make("The Drowned King", true), ""])
		label("One picture", 300); label("Two layers", 900)
	for i in pairs.size(): for k in 2:
		var c: CardTurn = pairs[i][k]
		c.position = Vector2(300 + 600 * k, 490)
		c.yaw = 0.0
		c.visible = i == 0
		hold.add_child(c)
	set_meta("on", true)

func label(w: String, x: float) -> void:
	var l := Look.label(w, 44, Look.PAPER, Look.title)
	l.position = Vector2(x - 250, 14)
	l.size = Vector2(500, 60)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hold.add_child(l)

func swap(n: String) -> void:
	var g := Art.slug(n)
	var home := Cards.REALMS.find(Cards.CARD[n].collection) + 1
	Art._kept["realm%d/cards/%s.webp" % [home, g]] = load("res://art/realm%d/cards/new-%s.webp" % [home, g])
	Foil._names[Foil._names.find(g)] = "-"
	Foil._names[Foil._names.find("new-" + g)] = g

const W := 540.0
var movers := []
func make(n: String, layers := false) -> CardTurn:
	var front := CardFace.whole(s, n, J.s(Cards.CARD[n].cost), W, Callable())
	var u := W / 972.0
	if layers:
		var pic: Control = front.get_child(0)
		var foil_at := 0
		for i in front.get_child_count(): if front.get_child(i) is Foil: foil_at = i
		var g := Art.slug(n)
		var y: float = LAY[n][0]
		var k: float = LAY[n][1]
		var base: float = LAY[n][2]
		var back := clip(front, 0, Rect2(110, 110, 752, 676), u)
		pic.visible = false
		var sq := Rect2(-30, -27 - y * 812, 812, 812)
		movers.append([add(back, "res://art/layers/%s-back.png" % g, sq.grow(24), u), (sq.position - Vector2(24, 24)) * u, -40.0 * u, null])
		var up := 98.0 if LAY[n][3] else 0.0
		var stand := clip(front, foil_at + 2, Rect2(110, 110 - up, 752, 676 + up), u)
		var at := sq.position + Vector2(0, up) + Vector2(812 * 0.5, 812 * (base if base > 0.0 else 0.5)) * (1.0 - k)
		var p := add(stand, "res://art/layers/%s-front.png" % g, Rect2(at, sq.size * k), u)
		var m := ShaderMaterial.new()
		m.shader = Shader.new()
		m.shader.code = LEAN
		m.set_shader_parameter("base", base)
		m.set_shader_parameter("u", u)
		m.set_shader_parameter("from", at + Vector2(110, 110 - up))
		p.material = m
		movers.append([p, at * u, 62.0 * u, m])
	return CardTurn.new(front, Art.frame(Cards.look(n)), Color.WHITE)

func clip(front: Control, at: int, r: Rect2, u: float) -> Control:
	var c := Control.new()
	c.clip_contents = true
	c.position = r.position * u
	c.size = r.size * u
	front.add_child(c)
	front.move_child(c, at)
	return c

func add(to: Control, file: String, r: Rect2, u: float) -> TextureRect:
	var p := TextureRect.new()
	p.texture = load(file)
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.position = r.position * u
	p.size = r.size * u
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	to.add_child(p)
	return p

func _process(dt: float) -> bool:
	if not has_meta("on"): return false
	t += dt
	var i := int(t / LEN)
	if mode != "cards": i = 0 if t < 6.0 else 9
	if i >= pairs.size(): return true
	var x := fmod(t, LEN) / LEN if mode == "cards" else t / 6.0
	var turns := 1.0 if mode == "cards" else 2.0
	var lean := Vector2(sin(x * TAU * turns), sin(x * TAU * turns * 0.5 + (0.0 if mode == "cards" else 0.6)) * 0.6)
	Foil.hand = lean * 0.7
	Foil.tick(dt)
	for k in pairs.size(): for c in 2:
		pairs[k][c].visible = k == i
		pairs[k][c].yaw = -lean.x * 0.42
		pairs[k][c].pitch = lean.y * 0.22
	for m in movers:
		var by: Vector2 = Vector2(-lean.x * 0.42, -lean.y * 0.22) * m[2]
		if m[3]: m[3].set_shader_parameter("move", by)
		else: m[0].position = m[1] + by
	return false

func siege(more := {}) -> Dictionary:
	return Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "deck": J.copy(Cards.STARTER_DECK), "hero": false, "autoplay": false,
		"realm": 0.0,
		"spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) }, more]))


