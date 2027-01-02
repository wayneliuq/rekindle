class_name Hud
extends Control
## Everything around the map. What you only read sits at the top; what you use all the time (health, Danger, crystals, Affinity, your
## deck, the speeds) sits together around the hand. Every counter can be tapped and says what it is.

signal tapped(what: String)
signal missed(at: Vector2)  ## a tap on the map

const DOCK := 836.0  ## height of the part below the map
const HAND := 304.0  ## from its top to the hand
const SPEEDS := [0.0, 0.25, 0.5, 1.0, 2.0, 4.0]  ## 0 is a pause
const SPEED_WORDS := ["Pause", "¼", "½", "1×", "2×", "4×"]
const SIGHT := 3.0  ## cards of the deck that Second Sight shows

var s: Dictionary
var d: Dictionary
var field: Field
var view := {}  ## what play.gd adds: speed, over, place, waits, swap (a card that could go back is under the finger)
var _zones: Array = []
var coming := { "deck": 0, "pile": 0, "spent": 0 }  ## cards still flying to these counters (card_moves.gd)
var _held := ""
var _xp := {}  ## Dynasty.level_preview with what this siege has earned
var _goals := []  ## how far each daily mission is, from 0 to 1
var _next := []  ## the next enemies, in words
var _lit := {}  ## counters that just changed, for a short glow
var _was := {}
var _time := 0.0
var _drawn := 0.0  ## seconds since it was last drawn
var row := ComingRow.new(self)  ## what is coming, on the castle wall
var _pale := 0.0  ## the share of the wall's health still drawn pale after a hit
var _stay := 0.0
const BARS: Array[Color] = [Color("ff6a4d"), Color("f0a83c"), Color("58b7a6")]  ## a boss's last health bar, the one before, the first
var _boss := 0.0  ## how far the boss's bar has filled since the boss came
var _gems: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]  ## how full each mana gem looks, from 0 to 1; above 1 it pops
var _motes: Array[Dictionary] = []  ## Sparks and spoils on their way to their counters
var _done := 0.0  ## the way to the next Danger as drawn; it glides to where it belongs
var _filled := [0.0, 0.0]  ## how many crystals there were a moment ago, and when the last one filled


func dock_y() -> float:
	return size.y - DOCK


func glow(what: String) -> void:
	_lit[what] = 1.0


## Everything here that takes some working out: ten times a second is enough for it.
func refresh() -> void:
	for key in ["mana", "aff"]:
		if _was.get(key, s[key]) < s[key]: glow(key)
		_was[key] = s[key]
	_xp = Dynasty.level_preview(d, d.xp + (0.0 if view.over else s.xp))
	_goals = d.missions.daily.map(func(m): return Missions.have(d, m, s) / Missions.MISSION[m.id].n if m else 0.0) if Missions.is_open(d) else []
	_next = _coming_next()
	row.look(s)
	queue_redraw()


## Something flies, pops or fades here.
func moves() -> bool:
	return is_visible_in_tree() and (not _motes.is_empty() or _pops() or row.moves() or not _lit.is_empty())


## A gem that fills or goes, for a blink.
func _pops() -> bool:
	return _gems.any(func(n): return n > 0.0 and n < 1.0) or _filled[1] > 0.0 and _time - _filled[1] < 0.6


func _process(dt: float) -> void:
	_time += dt
	if s.is_empty() or not is_visible_in_tree(): return
	for key in _lit.keys():
		_lit[key] -= dt * 2.0
		if _lit[key] <= 0.0: _lit.erase(key)
	row.tick(dt)
	_glides(dt)
	var part := Waves.big_part(s)
	_done = part if part < _done - 0.5 else lerpf(_done, part, minf(1.0, dt * 8.0))
	_drawn += dt
	if _drawn < Field.OFTEN and not moves() or not field.running and not moves(): return  # the bars creep: 30 pictures a second are enough
	_drawn = 0.0
	queue_redraw()


## What catches up with the numbers: the pale health, the boss's bar, the gems and what flies to a counter.
func _glides(dt: float) -> void:
	var part := clampf(s.fort.hp / s.fort.max, 0.0, 1.0)
	_stay = _stay - dt if _pale > part else 0.35  # the health lost stays for a moment, then drains
	if _pale <= part: _pale = part
	elif _stay <= 0.0: _pale = move_toward(_pale, part, dt * maxf(0.25, (_pale - part) * 5.0))
	_boss = minf(1.0, _boss + dt * 1.6) if field.foes.standing().any(func(e): return Lane.big(e) and not field.foes.wild(e)) else 0.0
	var next := 0.0
	for i in 10:
		var want := 1.0 if i < floorf(s.mana) else 0.0
		if _gems[i] < want:
			next += 1.0
			if next == 1.0: _gems[i] = minf(1.0, _gems[i] + dt * 16.0)  # one after the other
		elif _gems[i] > want: _gems[i] = maxf(0.0, _gems[i] - dt * 6.0)
	if s.mana > _filled[0]: _filled[1] = _time
	_filled[0] = s.mana
	for m in _motes:
		m.t += dt
		if m.t >= m.life: glow(m.to)
	_motes = _motes.filter(func(m): return m.t < m.life)


## Sparks, or XP, fly from a place on the screen to their counter.
func sparks(from: Vector2, many: int, to := "sparks") -> void:
	if Prefs.v.calm: return glow(to)
	for i in many: _motes.append({ "tex": Art.icon("xp" if to == "level" else "embers"), "from": from + Drops.about(70, 50), "to": to, "big": 44.0,
		"t": -0.04 * i, "life": 0.5 })


## A relic flies from a place on the screen to where the player finds it from now on.
func gift(tex: Texture2D, from: Vector2, what: String) -> void:
	if not Prefs.v.calm: _motes.append({ "tex": tex, "from": from, "to": what, "big": 170.0, "t": 0.0, "life": 0.45 })


func _draw_motes() -> void:
	for m in _motes:
		if m.t < 0.0: continue
		var goal := zone("relics" if m.to == "heir" else m.to)
		if not goal.has_area(): continue
		var e := pow(m.t / m.life, 1.8)
		var at: Vector2 = m.from.lerp(goal.get_center(), e) + Vector2(0, -160.0 * sin(PI * e))
		var big: float = lerpf(m.big, 40.0, e)
		_pic(m.tex, at - Vector2(big, big) * 0.5, big)


func zone(what: String) -> Rect2:
	for z in _zones:
		if z[1] == what: return z[0]
	return Rect2()


## The middle of the deck, where used cards go too, or of the sign of the spent ones.
func counter(what: String) -> Vector2:
	return zone(what).position + Vector2(30, 40) if what == "spent" else deck_at().get_center()


## Your deck, at the right above the hand.
func deck_at() -> Rect2:
	return Rect2(size.x - Look.EDGE - 100.0, dock_y() + 92.0, 92, 126)


func _gui_input(ev: InputEvent) -> void:
	if not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT): return
	var hit := ""
	for z in _zones:
		if z[0].has_point(ev.position): hit = z[1]
	if ev.pressed: _held = hit if hit else "-"
	else:
		if ev.canceled: pass
		elif hit and hit == _held: tapped.emit(hit)
		elif not hit and _held == "-" and ev.position.y < dock_y(): missed.emit(ev.position)
		_held = ""
	queue_redraw()
	accept_event()


func _put(r: Rect2, what: String) -> void:
	_zones.append([r, what])


func _t(at: Vector2, words: String, fs: int, color := Look.PAPER, font: Font = null, align := 0) -> float:
	if font == null: font = Look.bold
	var w := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, at - Vector2(w * align * 0.5, 0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
	return w


func _i(name: String, at: Vector2, n: float, tint := Color.WHITE) -> void:
	_pic(Art.icon(name), at, n, tint)


func _pic(t: Texture2D, at: Vector2, n: float, tint := Color.WHITE) -> void:
	draw_texture_rect(t, Rect2(at, Vector2(n, n)), false, tint)


func _fade(r: Rect2, a: Color, b: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x, 0), r.end, r.position + Vector2(0, r.size.y)]), PackedColorArray([a, a, b, b]))


func _draw() -> void:
	if s.is_empty(): return
	_zones.clear()
	_top()
	_side()
	row.draw()
	_dock()
	_draw_motes()


# ---------------- the top: read only ----------------
func _top() -> void:
	_fade(Rect2(0, 0, size.x, 150), Color(Look.INK, 0.85), Color(Look.INK, 0.7))  # the wilds can be seen behind the signs
	_fade(Rect2(0, 150, size.x, 170), Color(Look.INK, 0.7), Color(Look.INK, 0.0))
	var y := 200.0
	var x := size.x - 130.0
	for i in 3: draw_line(Vector2(x + 24, y - 34 + i * 22), Vector2(x + 66, y - 34 + i * 22), Look.PAPER, 5)
	_put(Rect2(x - 10, y - 70, 130, 120), "menu")
	if view.waits: draw_circle(Vector2(x + 86, y - 52), 17, Color("e0573c"), true, -1, true)
	_missions(Vector2(Look.EDGE, y + 38))
	x -= 24.0
	var live := 0.0 if view.over else 1.0  # once the castle falls, its gains are already in the dynasty
	var level := J.s(d.level) + (" +" + J.s(_xp.gain) if _xp.gain else "")
	for c in [["sparks", "embers", Look.short(d.embers + s.embers * live)], ["level", "level", level]]:
		var w := 60.0 + Look.bold.get_string_size(c[2], HORIZONTAL_ALIGNMENT_LEFT, -1, 42).x
		x -= w
		var hit: float = _lit.get(c[0], 0.0)
		_i(c[1], Vector2(x, y - 34) - Vector2(10, 10) * hit, 46 + 20 * hit, Color.WHITE * (1.0 + 0.5 * hit))
		_t(Vector2(x + 52, y + 4), c[2], 42)
		if c[0] == "level":
			draw_rect(Rect2(x, y + 20, w - 10, 7), Color(Look.SLATE, 0.9))
			draw_rect(Rect2(x, y + 20, (w - 10) * (1.0 if _xp.capped else clampf(_xp.into / _xp.need, 0, 1)), 7), Look.GREEN)
		_put(Rect2(x - 12, y - 66, w + 20, 116), c[0])
		x -= 26.0
	var fs := 58
	while Look.title.get_string_size(view.place[0], HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > x - Look.EDGE: fs -= 2
	_t(Vector2(Look.EDGE, y + 6), view.place[0], fs, Look.PAPER, Look.title)
	# a living boss has its health across the top, once it is past the wilds: up there this would hide it
	for e in field.foes.standing():
		if Lane.big(e) and not field.foes.wild(e):
			_foe_bar(e)
			break


## The health of a boss. One with acts has a bar for each: under the one that empties lies the next, and gems tell how many are left.
func _foe_bar(e: Dictionary) -> void:
	var r := Rect2(170, 300, size.x - 340, 26)
	var n := Bosses.bars(e)
	var left: float = field.foes.health(e) * n
	var on := clampi(ceili(left - 0.0001), 1, n)  # bars left, with this one
	var fill := func(part: float, color: Color) -> void:
		draw_style_box(Look.flat(color, Color.TRANSPARENT, 0, 11), Rect2(r.position, Vector2(maxf(20.0, r.size.x * part), r.size.y)))
	_t(Vector2(size.x * 0.5, 288), Lane.big(e), 50, Look.CORAL if e.get("boss") else Look.GOLD, Look.title, 1)
	draw_style_box(Look.flat(Color(Look.INK, 0.9), Look.BRONZE, 3, 13), r.grow(5))
	if on > 1: fill.call(1.0, BARS[on - 2].darkened(0.35))
	fill.call(minf(left - on + 1.0, smoothstep(0.0, 1.0, _boss)), BARS[on - 1])
	if n < 2: return
	for i in n:
		var at := Vector2(size.x * 0.5 + (i - (n - 1) * 0.5) * 40.0, r.end.y + 26.0)
		var gem := func(k: float) -> PackedVector2Array: return PackedVector2Array([
			at + Vector2(-k, 0), at + Vector2(0, -k), at + Vector2(k, 0), at + Vector2(0, k)])
		draw_colored_polygon(gem.call(15.0), Look.BRONZE)
		draw_colored_polygon(gem.call(11.0), BARS[i] if i < on else Look.INK)


## How far the three daily missions are. Green = done.
func _missions(at: Vector2) -> void:
	if _goals.is_empty(): return
	for i in 3:
		var m = d.missions.daily[i]
		var r := Rect2(at + Vector2(i * 62, 0), Vector2(52, 14))
		draw_style_box(Look.flat(Color(Look.INK, 0.8), Color(Look.BRONZE, 0.8 if m else 0.3), 2, 7), r)
		if not m: continue
		var part: float = _goals[i]
		if part > 0.0: draw_style_box(Look.flat(Look.GREEN if m.done >= 0.0 else Look.GOLD, Color.TRANSPARENT, 0, 5),
			Rect2(r.position + Vector2(3, 3), Vector2(maxf(10.0, 46.0 * part), 8)))
	_put(Rect2(at - Vector2(10, 24), Vector2(210, 66)), "missions")


## Autoplay, over the sea where nothing happens. The Omen and powers to use sit on the other side.
func _side() -> void:
	var on := Rect2(size.x - 118.0, 640.0, 94, 94)
	draw_style_box(Look.flat(Color(Look.INK, 0.72), Look.GOLD if d.autoplay else Color.TRANSPARENT, 4 if d.autoplay else 0, 47), on)
	_t(on.get_center() + Vector2(0, 12), "Auto", 30, Look.GOLD if d.autoplay else Look.PAPER, null, 1)
	_put(on.grow(8), "auto")
	if s.sp.cfg and s.sp.cfg.get("dare"): _dare(Rect2(size.x - 150.0, 760.0, 126, 116))
	var y := 640.0
	if s.get("omen"):
		_omen(Rect2(24, y, 86, 68))
		y += 90.0
	if s.sk.get("Fresh Orders"):
		var ready := fresh_ready(s)
		var r := Rect2(24, y, 104, 94)
		draw_style_box(Look.flat(Look.INK, Look.GOLD if ready else Look.SLATE, 3, 14), r.grow(3))
		var shade := Color(1, 1, 1, 1.0 if ready else 0.35)
		_i("rewind", r.position + Vector2(8, 3), 88, shade)
		_i("cards", r.position + Vector2(33, 28), 38, shade)
		_put(r.grow(8), "fresh")
		y += 116.0
	if s.lines.has("Second Sight") and s.deck:
		var next := Piles.peek(s, SIGHT)
		_tile(y, next[0].name, Look.GOLD, "cards", str(next.size()), "sight")
		y += 116.0


## The Omen: its sign, or the last 10 seconds to what it does next, what its next mark wins, a bar that fills until then, and a dot for
## each mark, green once it is won. A tap tells the damage that is left.
func _omen(r: Rect2) -> void:
	var n := Omens.count(s).trim_suffix("s")
	var soon := n != "" and n.to_int() in range(1, 11)
	var won := Prizes.marks(d, s.omen)
	var all := Prizes.MARKS.size()
	draw_style_box(Look.flat(Look.INK, Look.GOLD, 4 if soon else 3, 14), r.grow(3))
	var x := 3.0 if won < all else 24.0
	if soon: _t(r.position + Vector2(x + 19.0, 34), n, 38, Look.GOLD, null, 1)
	else: _i("omen-" + s.omen, r.position + Vector2(x, 1), 38)
	if won < all: _prize(Prizes.MARKS[won], r.position + Vector2(45, 1))
	var bar := Rect2(r.position + Vector2(3, 42), Vector2(r.size.x - 6, 11))
	var part := Prizes.part(d, s)
	draw_style_box(Look.flat(Look.SLATE, Color.TRANSPARENT, 0, 5), bar)
	if part > 0.0: draw_style_box(Look.flat(Look.GREEN if won == all else Look.GOLD, Color.TRANSPARENT, 0, 5),
		Rect2(bar.position, Vector2(maxf(10.0, bar.size.x * part), bar.size.y)))
	for i in all:
		draw_circle(Vector2(r.get_center().x + (i - (all - 1) * 0.5) * 16.0, r.end.y - 7.0), 4.5,
			Look.GREEN if i < won else Look.GOLD if i == won else Look.SLATE, true, -1, true)
	_put(r.grow(10), "omen")


## The sign of what a mark wins, as OmenPage.prize has it.
func _prize(m: Dictionary, at: Vector2) -> void:
	if m.get("relic"): _pic(Art.relic("signet"), at, 38)
	else: _i("spoils" if m.get("pack") else "shards", at, 38)
	if m.get("rare"): draw_circle(at + Vector2(33, 6), 6.0, Look.GOLD, true, -1, true)


## A card's picture with a number in its corner.
func _tile(y: float, card: String, rim: Color, icon: String, n: String, what: String) -> void:
	var r := Rect2(24, y, 104, 94)
	draw_style_box(Look.flat(Look.INK, rim, 3, 14), r.grow(3))
	draw_texture_rect(Art.card(card), r, false)
	draw_style_box(Look.flat(Color(Look.INK, 0.85), Color.TRANSPARENT, 0, 10), Rect2(r.position + Vector2(26, 56), Vector2(78, 38)))
	_i(icon, r.position + Vector2(30, 60), 30)
	_t(r.position + Vector2(66, 87), n, 32)
	_put(r.grow(8), what)


## Fresh Orders can be used once every 20 seconds, with cards in the hand.
static func fresh_ready(siege: Dictionary) -> bool:
	return siege.freshWave != siege.wave and not siege.over and not siege.hand.is_empty()


# ---------------- the dock: what you use all the time ----------------
func _dock() -> void:
	var y := dock_y()
	_fade(Rect2(0, y - 30, size.x, 30), Color(Look.INK, 0.0), Color(Look.INK, 0.9))
	_fade(Rect2(0, y, size.x, size.y - y), Color("16222f"), Color("0a1119"))
	draw_rect(Rect2(0, y, size.x, 4), Look.BRONZE)
	_put(Rect2(0, y, size.x, size.y - y), "")
	# health
	var r := Rect2(Look.EDGE + 58, y + 26, size.x - Look.EDGE * 2 - 58, 46)
	var low: bool = s.fort.hp < s.fort.max / 3.0 and s.fort.hp > 0.0 and not Prefs.v.calm
	var beat := pow(maxf(0.0, sin(_time * 5.0)), 6.0) if low else 0.0  # under a third it beats like a heart
	_i("health", Vector2(Look.EDGE, y + 24) - Vector2(8, 8) * beat, 50 + 16 * beat)
	draw_style_box(Look.flat(Color("0a1016"), Color(Look.BRONZE, 0.8), 3, 14), r.grow(4))
	var part := clampf(s.fort.hp / s.fort.max, 0.0, 1.0)
	if _pale > part: draw_style_box(Look.flat(Color(Look.PAPER, 0.75), Color.TRANSPARENT, 0, 11),
		Rect2(r.position, Vector2(maxf(24.0, r.size.x * _pale), r.size.y)))
	if part > 0.0: draw_style_box(Look.flat(Color("4fae78") if part > 0.35 else Look.CORAL, Color.TRANSPARENT, 0, 11),
		Rect2(r.position, Vector2(maxf(24.0, r.size.x * part), r.size.y)))
	_t(r.get_center() + Vector2(0, 13), "%s / %s lives" % [J.s(s.fort.hp), J.s(s.fort.max)], 36, Color.WHITE, null, 1)
	_put(Rect2(0, y + 10, size.x, 76), "health")
	var right := deck_at().position.x - 36.0
	_next_big(y + 86, right)
	_mana(Vector2(Look.EDGE + 4.0, y + 166))
	_deck(deck_at())
	_speeds(size.y - 136.0)


## The speeds, each a button; the one in use is gold.
func _speeds(y: float) -> void:
	var w := (size.x - Look.EDGE * 2.0 + 14.0) / SPEEDS.size()
	for i in SPEEDS.size():
		var r := Rect2(Look.EDGE + i * w, y, w - 14.0, 78)
		var on: bool = view.speed == SPEEDS[i]
		var fill := Look.GOLD if on else Look.SLATE
		if _held == "speed:%d" % i: fill = fill.darkened(0.18)
		draw_style_box(Look.flat(fill, Color.TRANSPARENT, 0, 20), r)
		_t(r.get_center() + Vector2(0, 14), SPEED_WORDS[i], 40, Color("2a1a08") if on else Look.PAPER, null, 1)
		_put(r.grow_individual(7, 10, 7, 20), "speed:%d" % i)


## Your deck as a small stack, with a ring that fills until the next card comes. A card dropped on it goes back for a new one.
func _deck(r: Rect2) -> void:
	var back := Art.tex("ui/card-back.webp")
	var hit: float = _lit.get("deck", 0.0)
	var c := r.get_center()
	for i in mini(3, ceili((s.deck.size() - coming.deck) / 6.0)):
		var by := Vector2(-6, -5) * (2.0 - i) + Vector2(0, -10.0 * hit)
		draw_texture_rect(back, Rect2(r.position + by, r.size), false, Color(1, 1, 1).darkened(0.3 - 0.15 * i).lightened(0.3 * hit))
	if not s.deck: draw_style_box(Look.flat(Color(Look.INK, 0.6), Look.SLATE, 3, 10), r)
	draw_arc(c, 60, 0, TAU, 48, Color(Look.INK, 0.75), 11, true)
	if s.card > 0.01: draw_arc(c, 60, -PI / 2, -PI / 2 + TAU * minf(1.0, s.card), 48, Look.GOLD, 8, true)
	if view.get("swap"):
		draw_circle(c, 76.0 + 6.0 * sin(_time * 7.0), Color(Field.AIM, 0.35), true, -1, true)
		_t(Vector2(c.x, r.end.y + 40), "Swap", 34, Field.AIM, null, 1)
	else:
		var left := pill(self, Vector2(minf(c.x, size.x - Look.EDGE - 70.0), r.end.y + 32), "%d unused" % maxi(0, s.deck.size() - coming.deck))
		var over := Piles.over(s)
		var why := "Hand full, discard %d to draw" % over
		if over: _t(Vector2(left - 16.0 - Look.bold.get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x, r.end.y + 42), why, 30, Look.DIM)
	_put(r.grow_individual(30, 14, 40, 62), "deck")


## A few words on a small dark plate, their middle at `at`. Returns where the plate begins.
static func pill(c: CanvasItem, at: Vector2, words: String) -> float:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	c.draw_style_box(Look.flat(Look.SLATE, Color.TRANSPARENT, 0, 21), Rect2(at - Vector2(w * 0.5 + 16.0, 21), Vector2(w + 32.0, 42)))
	c.draw_string(Look.bold, at + Vector2(-w * 0.5, 10), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Look.PAPER)
	return at.x - w * 0.5 - 16.0


## What is special about the enemies that come next: the words, and their colour. Orange means one of your Traps is strong against it.
func _coming_next() -> Array:
	var have := {}
	for f in s.back:
		if f != null: have[Fx.sign_of(s, f.card.name)] = true
	for c in s.hand: have[Fx.sign_of(s, c.name)] = true
	var out := []
	for n in int(Num.N.previewWaves):
		var p: Dictionary = Show.preview_wave(s, n)
		var bits := []
		if p.get("giants"): bits.append(["Giants", false])
		for sign_ in ["swift", "armour", "ranged", "crowd"]:
			if J.t(p[sign_]): bits.append(["Mice" if sign_ == "crowd" and Omens.on(s, "giants") else Words.SIGNS[sign_], have.has(sign_)])
		if bits.is_empty(): continue
		var color := Look.PAPER
		if bits.any(func(b): return b[1]): color = Color("ffa24a")
		out.append([", ".join(bits.map(func(b): return b[0])), color])
	return out


## The one countdown: to the next elite or boss, on a plate that fills until then. While one is here it says whom to beat. Then what is
## special about the enemies that come next.
func _next_big(y: float, right: float) -> void:
	var here = Waves.big_one(s)
	var boss: bool = here.get("boss") != null if here != null else Waves.boss_next(s)
	var who: String = Lane.boss_at(s.realm, s.bossAt).name if boss else "Elite"
	var words := "Beat %s" % (who if boss else "the elite") if here != null else "%s in %ds" % [who, int(Waves.big_in(s) if s.begun else Num.N.bigS)]
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x + 84.0
	var r := Rect2(Look.EDGE, y, w, 58)
	var near: bool = here != null or s.begun and Waves.big_in(s) <= 10.0
	var ink := Look.CORAL if boss else Look.GOLD
	draw_style_box(Look.flat(Color("3a2027") if boss else Color("33291a"), ink if near else Color(ink, 0.45), 3, 18), r)
	if _done > 0.02: draw_style_box(Look.flat(Color(ink, 0.42), Color.TRANSPARENT, 0, 15), Rect2(r.position + Vector2(4, 4),
		Vector2(maxf(30.0, (w - 8.0) * _done), 50)))
	_i("boss", r.position + Vector2(12, 6), 46)
	_t(r.position + Vector2(64, 43), words, 38)
	var x := r.end.x + 14.0
	if s.haste >= 1.5:  # nothing threatens the castle, so the siege's clock runs faster
		var fast := "Time %d×" % roundi(s.haste)
		var wide := Look.bold.get_string_size(fast, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x + 28.0
		draw_style_box(Look.flat(Color(Look.SLATE, 0.6), Look.GOLD, 3, 14), Rect2(x, y + 2, wide, 54))
		_t(Vector2(x + 14, y + 41), fast, 32, Look.GOLD)
		r.size.x += wide + 14.0
		x += wide + 12.0
	for next in _next:
		var long := Look.text.get_string_size(next[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 28.0
		if x + long > right: break
		draw_style_box(Look.flat(Color(Look.SLATE, 0.6), Color.TRANSPARENT, 0, 14), Rect2(x, y + 2, long, 54))
		_t(Vector2(x + 14, y + 40), next[0], 30, next[1], Look.text)
		x += long + 12.0
	_put(Rect2(0, y - 10, r.end.x + 7.0, 74), "next")
	_put(Rect2(r.end.x + 7.0, y - 10, right - r.end.x - 7.0, 74), "signs")


## The Dare makes the next enemies harder, so its button stands beside the road. Coral while on, faded until the next one.
func _dare(r: Rect2) -> void:
	var on: bool = s.sp.dareOn
	var can: bool = on or Spoils.can_dare(s)
	var fill := Color("c8553c") if on else Color(Look.INK, 0.72)
	if not can: fill = Color(Look.INK, 0.5)
	elif _held == "dare": fill = fill.darkened(0.18)
	draw_style_box(Look.flat(fill, Look.GOLD if on else Color.TRANSPARENT, 4 if on else 0, 22), r)
	_i("dare", r.get_center() - Vector2(26, 46), 52, Color(1, 1, 1, 1.0 if can else 0.35))
	_t(r.get_center() + Vector2(0, 42), "Dared" if on else "Dare", 32, Color(Look.PAPER, 1.0 if can else 0.4), null, 1)
	_put(r.grow(8), "dare")


## One gem of mana: it pops as it fills and flies apart as it goes. `need` is what the card under the finger costs.
func _gem(i: int, at: Vector2, alone: bool, need: float, lit: float) -> void:
	var full: bool = i < floorf(s.mana) and (alone or _gems[i] > 0.0)
	var pop: float = 0.0 if alone else sin(PI * _gems[i])
	var tint := (Color.WHITE * (1.0 + lit * 0.7)) if full else Color(0.28, 0.32, 0.4, 0.8)
	if not full and i < need: tint = Color(Look.CORAL, 0.75 + 0.25 * sin(_time * 9.0))
	Art.gem(self, at, 74.0 * (1.0 + 0.35 * pop), tint)
	if pop > 0.0 and not full: Art.gem(self, at, 74.0 * (1.0 + 0.5 * (1.0 - _gems[i])), Color(1, 1, 1, _gems[i]))
	if alone or s.still: return
	if i == int(s.mana) and s.begun and i < int(s.manaMax) and not Omens.on(s, "payday"): _filling(at, clampf(s.crystal, 0.0, 1.0))
	var since: float = _time - _filled[1]
	if i == int(s.mana) - 1 and since < 0.6: _bling(at, since / 0.6)


## The crystal that fills now: light rises in it, and towards the end a wide border shrinks down to meet it.
func _filling(at: Vector2, part: float) -> void:
	Art.gem(self, at, 74.0, Color(1.0, 0.82, 0.5, 0.95), part)
	if part < 0.45: return
	var near := (part - 0.45) / 0.55
	_diamond(at, 38.0 + (0.0 if Prefs.v.calm else 54.0) * pow(1.0 - near, 1.3), Color("ffe9a8", near * 0.9), 3.0 + 3.5 * near)


## The moment it is full: a ring and four sparks.
func _bling(at: Vector2, t: float) -> void:
	if Prefs.v.calm: return
	_diamond(at, 38.0 + 60.0 * t, Color("fff6d8", 1.0 - t), 7.0)
	for i in 4: draw_circle(at + Vector2.from_angle(PI / 4 + i * PI / 2) * (40.0 + 84.0 * t), 5.0, Color("fff6d8", 1.0 - t), true, -1, true)


func _diamond(at: Vector2, r: float, color: Color, wide: float) -> void:
	var line := [Vector2(0, -1), Vector2(0.85, 0), Vector2(0, 1), Vector2(-0.85, 0), Vector2(0, -1), Vector2(0.85, 0)]
	draw_polyline(PackedVector2Array(line.map(func(p): return at + p * r)), color, wide, true)


## The mana that comes in the next 10 seconds stands in the crystals it will fill, each with its seconds. With one crystal for all, and for
## a payday that is still far off, it stands after the number instead. Returns where the mana ends.
func _mana_ahead(at: Vector2, step: float, alone: bool, x: float) -> float:
	var room := floorf(s.manaMax) - floorf(s.mana)  # what finds no room becomes Affinity
	var i := int(s.mana)
	for next in Coming.mana(s):
		var secs := str(maxi(1, ceili(next.left)))
		if alone or next.left > Coming.SOON:
			var plus := "+%s" % J.s(next.n)
			var wide := Look.bold.get_string_size(plus, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x + 62.0
			if room <= 0.0 and next.left <= Coming.SOON or x + wide > deck_at().position.x - 40.0: break
			_t(Vector2(x, at.y + 40), plus, 34)
			_ahead(Vector2(x + wide - 28.0, at.y + 26), 60.0, next.left, secs)
			x += wide + 12.0
			room -= next.n
			continue
		for k in int(minf(next.n, room)):
			_ahead(at + Vector2(i * step + 28, 26), 74.0, next.left, secs)
			i += 1
		room -= minf(next.n, room)
	return x


## A crystal that is still to come, brighter the sooner it does.
func _ahead(at: Vector2, big: float, left: float, secs: String) -> void:
	Art.gem(self, at, big, Color(1.0, 0.82, 0.5, lerpf(0.5, 0.3, clampf(left / Coming.SOON, 0.0, 1.0))))
	draw_string_outline(Look.bold, at + Vector2(-Look.bold.get_string_size(secs, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x * 0.5, 11), secs,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 9, Color(Look.INK, 0.85))
	_t(at + Vector2(0, 11), secs, 32, Look.PAPER, null, 1)


## Mana as crystals, then the Affinity ring and what else can be tapped.
func _mana(at: Vector2) -> void:
	var many := int(maxf(s.mana, s.manaMax))
	var need := 0.0  # what the card under the finger costs, if that is too much
	if field.aim and not Piles.can_afford(s, field.aim.card): need = Piles.cost_of(s, field.aim.card)
	many = maxi(many, mini(int(need), 10))
	var step := minf(76.0, 640.0 / many)
	var lit: float = _lit.get("mana", 0.0)
	if many > 10:  # a head start's mana: a number says it better
		many = 1
		step = 62.0
	for i in many:
		_gem(i, at + Vector2(i * step + 28, 26), many == 1, need, lit)
	var words := at + Vector2(many * step + 12, 42)
	words.x += _t(words, "%s/%s" % [J.s(floorf(s.mana)), J.s(s.manaMax)], 42, Look.GOLD if s.mana >= 1.0 else Look.DIM)
	_put(Rect2(0, at.y - 16, _mana_ahead(at, step, many == 1, words.x + 20.0), 84), "mana")
	var x := at.x
	var y := at.y + 74
	if s.affEl or s.aff > 0.0:
		var every := Mana.perk_every(s)
		var part := fmod(Frost.earned(s), every) / every
		var c := Vector2(x + 34, y + 32)
		var perk: Dictionary = Words.PERKS.get(s.affEl, Words.PERKS.Water)
		var blue: Color = perk.color.lerp(Color.WHITE, _lit.get("aff", 0.0))
		draw_arc(c, 31, 0, TAU, 40, Color(Look.SLATE, 1.0), 8, true)
		if part > 0.0: draw_arc(c, 31, -PI / 2, -PI / 2 + TAU * part, 40, blue, 8, true)
		if part >= 0.8: draw_arc(c, 39, 0, TAU, 40, Color(blue, 0.35 + 0.3 * sin(_time * 5.0)), 4, true)
		Art.element_sign(self, s.affEl if s.affEl else "Water", c, 50)
		if s.get("hold"):  # held: nothing spends it
			draw_arc(c, 39, 0, TAU, 40, Look.GOLD, 5, true)
		_t(Vector2(x + 76, y + 46), J.s(s.aff), 40, Look.GOLD if s.get("hold") else blue)
		_put(Rect2(x - 20, y - 8, 160, 84), "aff")
		x += 160
	for c in [["spent", "spent", s.ash.size()]]:
		if c[0] == "spent" and c[2] <= coming.spent:  # nothing is spent yet, or the first one is still burning
			if c[2]: _put(Rect2(x - 8, y - 8, 72, 84), "spent")
			continue
		var hit: float = _lit.get(c[0], 0.0)  # a card just arrived
		var big := 44.0 * (1.0 + 0.4 * hit)
		_i(c[1], Vector2(x + 22, y + 32) - Vector2(big, big) * 0.5, big, Color.WHITE * (1.0 + 0.6 * hit))
		var w := _t(Vector2(x + 50, y + 46), str(maxi(0, c[2] - coming[c[0]])), 38, Look.DIM)
		_put(Rect2(x - 8, y - 8, w + 72, 84), c[0])
		x += w + 82
	var relics: Array = s.sp.heirs
	if relics:
		_pic(Art.relic(relics[-1]), Vector2(x - 6, y + 2), 60)  # the newest one
		_t(Vector2(x + 58, y + 46), str(relics.size()), 36)
		_put(Rect2(x - 8, y - 8, 96, 84), "relics")
		x += 96
	if s.sp.picks:
		draw_style_box(Look.flat(Color(Look.GOLD, 0.25 + 0.15 * sin(_time * 4.0)), Look.GOLD, 3, 16), Rect2(x - 6, y - 2, 68, 68))
		_i("spoils", Vector2(x, y + 4), 56)
		_put(Rect2(x - 8, y - 8, 76, 84), "bonus")


## The border of a tile on the wall fills clockwise from the top. That of a card that waits starts at the bottom of its left side, the one
## that stays in sight when other cards lie on it.
static func border(on: CanvasItem, r: Rect2, part: float, color: Color, wide: float, corner: float, card := false) -> void:
	var in_ := r.grow(-wide * 0.5)
	var round_ := corner - wide * 0.5
	var line := PackedVector2Array([Vector2(in_.get_center().x, in_.position.y)])
	var corners := [Vector2(in_.end.x - round_, in_.position.y + round_), in_.end - Vector2(round_, round_),
		Vector2(in_.position.x + round_, in_.end.y - round_), in_.position + Vector2(round_, round_)]
	for i in 4:
		for k in 9: line.append(corners[i] + Vector2.from_angle(-PI / 2 + PI / 2 * (i + k / 8.0)) * round_)
	if card: line = line.slice(19) + line.slice(0, 19)
	line.append(line[0])
	on.draw_polyline(line, Look.SLATE if card else Look.INK, wide, true)
	var long := 0.0
	for i in line.size() - 1: long += line[i].distance_to(line[i + 1])
	var left := long * part
	if left < 1.0: return
	var done := PackedVector2Array([line[0]])
	for i in line.size() - 1:
		var step := line[i].distance_to(line[i + 1])
		if step < 0.01: continue
		done.append(line[i].lerp(line[i + 1], minf(1.0, left / step)))
		left -= step
		if left <= 0.0: break
	on.draw_polyline(done, color, wide, true)
