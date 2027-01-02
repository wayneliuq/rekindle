class_name PadCard
extends Control
## The next pad, a white card beside the hand that is always ready. Drag it onto the map and it takes the place nearest to the finger;
## tap it to see all pad cards. `play` is play.gd.

const CARD := Vector2(232, 318)
const AT := Vector2(40, 14)  ## the card in this control
const MOVE := 14.0  ## so far a finger goes before it drags
const TURN := 0.5  ## seconds in which the next card turns up
## What each kind of pad is drawn in: on the white card, and on the map.
const INK := { "plain": Color("8a6a2c"), "found": Color("a4532c"), "high": Color("6d6038"), "spring": Color("1f7480"), "kiln": Color("b3401c"),
	"root": Color("4c6a22"), "vein": Color("28629a") }
const LIGHT := { "plain": Look.GOLD, "found": Color("ff9d6b"), "high": Color("fff0c0"), "spring": Color("6fe6ee"), "kiln": Color("ff8048"),
	"root": Color("b4dc6c"), "vein": Color("86bcff") }
## What pays for a pad, when crystals don't: the icon on the card.
const PAYS := { "cards": "cards", "building": "turret" }

var play: Control:
	set(v):
		play = v
		play.field.slid.connect(func(): if out: _move(_at))  # the map moved under the finger
var held := false  ## a finger is on it
var out := false  ## and drags it
var _from := Vector2.ZERO
var _at := Vector2.ZERO
var _kind := ""
var _drawn := 0.0  ## seconds since it was last looked at
var _shows := []  ## what is on it
var _turned := 9.0  ## seconds since this card turned up


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP


func on() -> bool:
	return out


func _process(dt: float) -> void:
	if not is_visible_in_tree() or not play.s: return
	_turned += dt
	var now := Pads.ready(play.s) + str(play.s.pads.unused.size())
	if now != _kind:
		if _kind: _turned = 0.0
		_kind = now
	_drawn += dt
	var glows: bool = play.s.pads.free > 0.0 and not play.held() and not Prefs.v.calm and _drawn > Field.OFTEN
	if not out and _turned > TURN + 0.1 and not glows and _drawn < 0.1: return
	var shows := [now, play.s.pads.free, Pads.room(play.s), Pads.payable(play.s), Pads.price(play.s), play.s.affEl]
	if out or glows or _turned <= TURN + 0.1 or shows != _shows: queue_redraw()
	_shows = shows
	_drawn = 0.0


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			held = not play.covered() and play.ended.is_empty()
			_from = ev.position
		elif held:
			var was := out
			var at: Vector2 = get_global_transform() * ev.position
			var site: float = play.field.free_site(at, -1.0) if was and play.field.flicked() else play.field.pad_aim.get("site", -1.0)
			cancel()
			if ev.canceled: pass
			elif was: _drop(at, site)
			elif Rect2(Vector2.ZERO, size).has_point(ev.position):
				Sound.play("tap")
				PilePage.show(play, "pads")
		accept_event()
	elif ev is InputEventMouseMotion and held:
		if not out and ev.position.distance_to(_from) > MOVE: _pull()
		if out: _move(get_global_transform() * ev.position)
		accept_event()


func _pull() -> void:
	if not Pads.room(play.s):
		held = false
		Sound.play("no")
		play.flash("No room for more pads", "This map holds %s." % J.s(Pads.most(play.s)), Look.CORAL)
		return
	out = true
	play.field.picked = -1
	Sound.play("lift")


func _move(at: Vector2) -> void:
	_at = at
	var ok := Pads.payable(play.s)
	var was: float = play.field.pad_aim.get("site", -1.0)
	var site: float = play.field.free_site(at, was) if at.y < play.hud.dock_y() else -1.0
	if site >= 0.0 and site != was: Prefs.buzz(6, 0.3)
	play.field.pad_aim = { "kind": Pads.ready(play.s), "site": site, "ok": ok, "at": at }


func cancel() -> void:
	held = false
	out = false
	_shows = []
	play.field.pad_aim = {}


func _drop(at: Vector2, site: float) -> void:
	if at.y >= play.hud.dock_y() or play.covered(): return
	if not Pads.payable(play.s):
		Sound.play("no")
		play.flash("You can't pay for this pad yet", short_of(play.s), Look.CORAL)
		return
	if site < 0.0:
		play.flash("Drop the pad on one of the rings", "", Look.CORAL)
		return
	if Pads.price(play.s).what in PAYS: play.toll.ask(site)
	else: play.put_pad(site)


## What the next pad costs, in words.
static func price_words(s: Dictionary) -> String:
	var p := Pads.price(s)
	match p.what:
		"mana": return "Costs %s" % Parts.plural(p.n, "crystal")
		"cards": return "Costs %s from your hand" % Parts.plural(p.n, "card")
		"building": return "Costs a building" + (" of level %s or more" % J.s(p.n) if p.n > 1.0 else "")
		"affinity": return "Costs %s Affinity" % J.s(p.n)
	return "Free, and so are the next %s" % J.s(s.pads.free - 1.0) if s.pads.free > 2.0 else "Free, and so is the next one" if s.pads.free > 1.0 else "Free"


static func short_of(s: Dictionary) -> String:
	if Pads.price(s).what == "building" and range(s.slots.size()).filter(func(i): return Board.stands(s, i) != null).size() < 2:
		return "Your last building can't pay for a pad."
	return price_words(s) + "."


# ---------------- drawing ----------------
func _draw() -> void:
	var s: Dictionary = play.s
	if s.is_empty(): return
	var r := Rect2(AT, CARD)
	var x := AT.x + CARD.x + 26.0
	draw_line(Vector2(x, 8), Vector2(x, CARD.y + 50.0), Look.SLATE, 3.0)
	for j in range(mini(2, s.pads.unused.size() - 1), 0, -1):
		draw_texture_rect(Art.tex("ui/pad-back.webp"), Rect2(r.position + Vector2(8, -7) * j, r.size), false, Color(0.86, 0.86, 0.86))
	var over_map: bool = out and _at.y < play.hud.dock_y()
	if out: draw_style_box(Look.flat(Color(Look.INK, 0.35), Look.SLATE, 3, 18), r)
	var ok: bool = Pads.room(s) and Pads.payable(s)
	if out and not over_map: r.position = get_global_transform().affine_inverse() * _at - CARD * Vector2(0.5, 0.6)
	if not over_map:
		if s.pads.free > 0.0 and not out:
			var beat := 1.0 if Prefs.v.calm else 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)
			for i in 4: draw_style_box(Look.flat(Color("fff0b8", 0.16 * beat), Color.TRANSPARENT, 0, 20 + i * 6), r.grow(4.0 + i * 6.0))
		var t := _turned / TURN
		if t < 1.0 and not Prefs.v.calm:
			var turn := cos(t * PI)
			draw_set_transform(r.get_center() - Vector2(0, 50.0 * sin(t * PI)), 0.0, Vector2(maxf(0.04, absf(turn)), 1.0))
			var here := Rect2(-CARD * 0.5, CARD)
			if turn > 0.0: draw_texture_rect(Art.tex("ui/pad-back.webp"), here, false)
			else: paint(self, s, Pads.ready(s), here, ok)
			draw_set_transform(Vector2.ZERO)
		else: paint(self, s, Pads.ready(s), r, ok)
	Hud.pill(self, Vector2(AT.x + CARD.x * 0.5, AT.y + CARD.y + 34.0), "%d unused" % s.pads.unused.size())


## One pad card: its glyph as the picture, what the next pad costs, its name and what it gives.
static func paint(c: CanvasItem, s: Dictionary, kind: String, r: Rect2, ok := true) -> void:
	var u := r.size.x / 232.0
	var k: Dictionary = Pads.KIND[kind]
	var ink: Color = INK[kind]
	c.draw_rect(Rect2(r.position + Vector2(20, 22) * u, Vector2(192, 172) * u), Color("ece7d8"))
	glyph(c, kind, r.position + Vector2(116, 108) * u, 52.0 * u, ink, 1.0)
	c.draw_texture_rect(Art.tex("ui/pad-front.webp"), r, false)
	var p := Pads.price(s)
	var gem := r.position + Vector2(31.5, 31) * u
	if p.what == "free": _middle(c, "Free", gem, int(19 * u), Color("2a1a04"), 46.0 * u)
	if p.what == "mana": _middle(c, J.s(p.n), gem, int(40 * u), Color("2a1a04"), 46.0 * u)
	if p.what in ["cards", "building", "affinity"]: _tag(c, s, p, r, u)
	c.draw_arc(r.position + Vector2(201, 31) * u, 11.0 * u, 0, TAU, 28, ink, 3.5 * u, true)
	_middle(c, k.name, r.position + Vector2(116, 201) * u, int(27 * u), Color("2b2a24"), 176.0 * u)
	var words: PackedStringArray = k.gives.split("\n")
	for i in words.size(): _middle(c, words[i], r.position + Vector2(116, 258 + (i - (words.size() - 1) * 0.5) * 29.0) * u, int(26 * u), ink, 166.0 * u)
	if not ok: c.draw_style_box(Look.flat(Color(Look.INK, 0.5), Color.TRANSPARENT, 0, int(12 * u)), r.grow(-4.0 * u))


## What is not paid in crystals has a dark tag over the crystal: what to pay with, and how much.
static func _tag(c: CanvasItem, s: Dictionary, p: Dictionary, r: Rect2, u: float) -> void:
	var at := Rect2(r.position + Vector2(-8, -8) * u, Vector2(118, 66) * u)
	c.draw_style_box(Look.flat(Look.INK, Look.GOLD, maxi(1, int(3 * u)), int(18 * u)), at)
	var sign_ := at.position + Vector2(36, 33) * u
	if p.what == "affinity": Art.element_sign(c, s.affEl if s.affEl else "Water", sign_, 46.0 * u)
	else: c.draw_texture_rect(Art.icon(PAYS[p.what]), Rect2(sign_ - Vector2(23, 23) * u, Vector2(46, 46) * u), false)
	_middle(c, J.s(p.n), at.position + Vector2(84, 33) * u, int(42 * u), Look.GOLD, 48.0 * u)


static func _middle(c: CanvasItem, words: String, at: Vector2, fs: int, color: Color, most: float) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	if w > most:
		fs = int(fs * most / w)
		w = Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(Look.bold, at + Vector2(-w * 0.5, fs * 0.35), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)


## The sign of a kind of pad, the same on its card and on the ground: two rings with rays, and what it is in the middle. `flat` is how
## high it is for its width.
static func glyph(c: CanvasItem, kind: String, at: Vector2, r: float, color: Color, flat := 0.68) -> void:
	c.draw_set_transform(at, 0.0, Vector2(1.0, flat))
	c.draw_arc(Vector2.ZERO, r, 0, TAU, 48, color, r * 0.065, true)
	c.draw_arc(Vector2.ZERO, r * 0.84, 0, TAU, 48, color, r * 0.035, true)
	for i in 8:
		var ray := Vector2.from_angle(i * PI / 4 - PI / 2)
		c.draw_line(ray * r * 1.04, ray * r * (1.26 if i % 2 == 0 else 1.14), color, r * 0.07, true)
	for line in SIGN[kind]: c.draw_polyline(PackedVector2Array(line.map(func(p): return Vector2(p[0], p[1]) * r)), color, r * 0.1, true)
	c.draw_set_transform(Vector2.ZERO)


## The lines of each sign, for a ring of size 1.
const SIGN := {
	"plain": [[[0, -0.45], [0.45, 0], [0, 0.45], [-0.45, 0], [0, -0.45], [0.2, -0.25]]],
	"found": [[[-0.5, 0.1], [0.5, 0.1], [0.5, 0.42], [-0.5, 0.42], [-0.5, 0.08]], [[-0.34, 0.1], [-0.34, -0.24], [0.34, -0.24], [0.34, 0.1]],
		[[0, -0.24], [0, -0.56]]],
	"high": [[[-0.6, 0.38], [0, -0.52], [0.6, 0.38]], [[-0.27, 0.38], [0, -0.04], [0.27, 0.38]]],
	"spring": [[[0, -0.56], [0.14, -0.26], [0.34, 0], [0.41, 0.2], [0.36, 0.4], [0.2, 0.55], [0, 0.6], [-0.2, 0.55], [-0.36, 0.4], [-0.41, 0.2],
		[-0.34, 0], [-0.14, -0.26], [0, -0.56], [0.07, -0.41]]],
	"kiln": [[[-0.05, -0.6], [0.16, -0.3], [0.38, -0.02], [0.42, 0.24], [0.28, 0.46], [0, 0.54], [-0.28, 0.46], [-0.42, 0.22], [-0.34, -0.06],
		[-0.16, 0.08], [-0.12, -0.24], [-0.05, -0.6], [0.03, -0.48]], [[0, 0.5], [-0.12, 0.3], [0, 0.1], [0.12, 0.3], [0, 0.5]]],
	"root": [[[0, 0.55], [0, -0.1]], [[0, 0], [-0.16, -0.32], [-0.5, -0.4], [-0.38, -0.1], [0, 0]], [[0, -0.12], [0.12, -0.44], [0.46, -0.56],
		[0.38, -0.24], [0, -0.1]], [[0, 0.28], [-0.32, 0.5]], [[0, 0.28], [0.32, 0.5]]],
	"vein": [[[-0.55, -0.22], [-0.36, -0.38], [-0.18, -0.22], [0, -0.06], [0.18, -0.22], [0.36, -0.38], [0.55, -0.22]],
		[[-0.55, 0.22], [-0.36, 0.06], [-0.18, 0.22], [0, 0.38], [0.18, 0.22], [0.36, 0.06], [0.55, 0.22]]] }
