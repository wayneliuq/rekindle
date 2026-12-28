class_name Hud
extends Control
## Everything around the map. What you only read sits at the top; what you use each turn (health, coming waves, mana, Affinity, the
## call button) sits together above the hand. Every counter can be tapped and says what it is.

signal tapped(what: String)
signal missed(at: Vector2)  ## a tap on the map

const DOCK := 790.0  ## height of the part below the map
const SIGHT := 3.0  ## cards of the deck that Second Sight shows

var s: Dictionary
var d: Dictionary
var field: Field
var view := {}  ## what play.gd adds: speed, paused, over, place, waits, call (kind, big, pulse, early)
var _zones: Array = []
var coming := { "deck": 0, "pile": 0, "spent": 0 }  ## cards still flying to these counters (card_moves.gd)
var _held := ""
var _xp := {}  ## Dynasty.level_preview with what this siege has earned
var _goals := []  ## how far each daily mission is, from 0 to 1
var _next := []  ## the next waves, in words
var _lit := {}  ## counters that just changed, for a short glow
var _was := {}
var _time := 0.0
var row := ComingRow.new(self)  ## what is coming, on the castle wall
var _pale := 0.0  ## the share of the wall's health still drawn pale after a hit
var _stay := 0.0
var _boss := 0.0  ## how far the boss's bar has filled since the boss came
var _gems: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]  ## how full each mana gem looks, from 0 to 1; above 1 it pops
var _motes: Array[Dictionary] = []  ## Sparks and spoils on their way to their counters
var _done := 0.0  ## the wave's progress as drawn; it glides to where it belongs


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
	_next = _next_waves()
	row.look(s)
	queue_redraw()


func _process(dt: float) -> void:
	_time += dt
	if s.is_empty() or not is_visible_in_tree(): return
	for key in _lit: _lit[key] = maxf(0.0, _lit[key] - dt * 2.0)
	row.tick(dt)
	_glides(dt)
	_done = lerpf(_done, Lane.road_done(s), minf(1.0, dt * 8.0))
	queue_redraw()


## What catches up with the numbers: the pale health, the boss's bar, the gems and what flies to a counter.
func _glides(dt: float) -> void:
	var part := clampf(s.fort.hp / s.fort.max, 0.0, 1.0)
	_stay = _stay - dt if _pale > part else 0.35  # the health lost stays for a moment, then drains
	if _pale <= part: _pale = part
	elif _stay <= 0.0: _pale = move_toward(_pale, part, dt * maxf(0.25, (_pale - part) * 5.0))
	_boss = minf(1.0, _boss + dt * 1.6) if field.foes.standing().any(func(e): return Lane.big(e)) else 0.0
	var next := 0.0
	for i in 10:
		var want := 1.0 if i < s.mana else 0.0
		if _gems[i] < want:
			next += 1.0
			if next == 1.0: _gems[i] = minf(1.0, _gems[i] + dt * 16.0)  # one after the other
		elif _gems[i] > want: _gems[i] = maxf(0.0, _gems[i] - dt * 6.0)
	for m in _motes:
		m.t += dt
		if m.t >= m.life: glow(m.to)
	_motes = _motes.filter(func(m): return m.t < m.life)


## Sparks fly from a place on the screen to their counter.
func sparks(from: Vector2, many: int) -> void:
	if Prefs.v.calm: return glow("sparks")
	for i in many: _motes.append({ "tex": Art.icon("embers"), "from": from + Drops.about(70, 50), "to": "sparks", "big": 44.0,
		"t": -0.04 * i, "life": 0.5 })


## A flask or relic flies from a place on the screen to where the player finds it from now on.
func gift(tex: Texture2D, from: Vector2, what: String) -> void:
	if not Prefs.v.calm: _motes.append({ "tex": tex, "from": from, "to": what, "big": 170.0, "t": 0.0, "life": 0.45 })


func _draw_motes() -> void:
	for m in _motes:
		if m.t < 0.0: continue
		var goal := zone("relics" if m.to == "heir" else "flask:%d" % (s.sp.flasks.size() - 1) if m.to == "flask" else m.to)
		if not goal.has_area(): continue
		var e := pow(m.t / m.life, 1.8)
		var at: Vector2 = m.from.lerp(goal.get_center(), e) + Vector2(0, -160.0 * sin(PI * e))
		var big: float = lerpf(m.big, 40.0, e)
		_pic(m.tex, at - Vector2(big, big) * 0.5, big)


func zone(what: String) -> Rect2:
	for z in _zones:
		if z[1] == what: return z[0]
	return Rect2()


## The middle of the deck's or the discard pile's sign.
func counter(what: String) -> Vector2:
	return zone(what).position + Vector2(30, 40)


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
	_fade(Rect2(0, 0, size.x, 176), Look.INK, Look.INK)
	_fade(Rect2(0, 176, size.x, 230), Look.INK, Color(Look.INK, 0.0))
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
	# a living boss has its health across the top
	for e in field.foes.standing():
		if Lane.big(e):
			var r := Rect2(170, 300, size.x - 340, 26)
			_t(Vector2(size.x * 0.5, 288), Lane.big(e), 50, Look.CORAL if e.get("boss") else Look.GOLD, Look.title, 1)
			draw_style_box(Look.flat(Color(Look.INK, 0.9), Look.BRONZE, 3, 13), r.grow(5))
			draw_style_box(Look.flat(Look.CORAL, Color.TRANSPARENT, 0, 11), Rect2(r.position,
				Vector2(maxf(20.0, r.size.x * minf(field.foes.health(e), smoothstep(0.0, 1.0, _boss))), r.size.y)))
			break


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


## Speed, autoplay and pause, over the sea where nothing happens. The Omen and powers to use sit on the other side.
func _side() -> void:
	var x := size.x - 118.0
	var y := 640.0
	for b in [["speed", "×" + str(view.speed), view.speed > 1], ["auto", "Auto", d.autoplay], ["pause", "", view.paused]]:
		var r := Rect2(x, y, 94, 94)
		draw_style_box(Look.flat(Color(Look.INK, 0.72), Look.GOLD if b[2] else Color.TRANSPARENT, 4 if b[2] else 0, 47), r)
		var c := Look.GOLD if b[2] else Look.PAPER
		if b[0] != "pause": _t(r.get_center() + Vector2(0, 12), b[1], 38 if b[0] == "speed" else 30, c, null, 1)
		elif view.paused: draw_colored_polygon(PackedVector2Array([r.get_center() + Vector2(-12, -20), r.get_center() + Vector2(22, 0),
			r.get_center() + Vector2(-12, 20)]), c)
		else:
			for i in 2: draw_rect(Rect2(r.get_center() + Vector2(-16 + i * 20, -18), Vector2(11, 36)), c)
		_put(r.grow(8), b[0])
		y += 116.0
	y = 640.0
	if s.get("omen"):
		var r := Rect2(24, y, 104, 94)
		var n := Omens.count(s)
		draw_style_box(Look.flat(Look.INK, Look.GOLD, 4 if n in ["1", "0s"] else 3, 14), r.grow(3))
		_i("omen-" + s.omen, r.position + Vector2(20 if n == "" else 4, 14), 64)
		if n: _t(r.position + Vector2(82, 60), n.trim_suffix("s"), 40, Look.GOLD if n in ["1", "0s"] else Look.PAPER, null, 1)
		_put(r.grow(8), "omen")
		y += 116.0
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


## A card's picture with a number in its corner.
func _tile(y: float, card: String, rim: Color, icon: String, n: String, what: String) -> void:
	var r := Rect2(24, y, 104, 94)
	draw_style_box(Look.flat(Look.INK, rim, 3, 14), r.grow(3))
	draw_texture_rect(Art.card(card), r, false)
	draw_style_box(Look.flat(Color(Look.INK, 0.85), Color.TRANSPARENT, 0, 10), Rect2(r.position + Vector2(26, 56), Vector2(78, 38)))
	_i(icon, r.position + Vector2(30, 60), 30)
	_t(r.position + Vector2(66, 87), n, 32)
	_put(r.grow(8), what)


## Fresh Orders can be used once a wave, with cards in the hand.
static func fresh_ready(siege: Dictionary) -> bool:
	return siege.freshWave != siege.wave and not siege.over and not siege.hand.is_empty()


# ---------------- the dock: what you use each turn ----------------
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
	if s.fort.shield > 0.0: draw_style_box(Look.flat(Color(0.56, 0.72, 1.0, 0.65), Color.TRANSPARENT, 0, 11),
		Rect2(r.position, Vector2(maxf(24.0, r.size.x * minf(1.0, s.fort.shield / s.fort.max)), 14)))
	_t(r.get_center() + Vector2(0, 13), "%s / %s" % [Look.short(s.fort.hp), Look.short(s.fort.max)], 36, Color.WHITE, null, 1)
	_put(Rect2(0, y + 10, size.x, 76), "health")
	var right := size.x - Look.EDGE
	if s.sp.cfg and s.sp.cfg.get("dare"): right -= 236.0 + 16.0
	_waves(y + 104, right)
	if right < size.x - Look.EDGE: _dare(Rect2(right + 16, y + 88, 236, 86))
	_mana(Vector2(Look.EDGE, y + 186))
	_call(Rect2(size.x - Look.EDGE - 470, y + 190, 470, 142))


## What is special about each of the next waves: its number, the words, and their colour. Orange means one of your Traps is strong
## against it.
func _next_waves() -> Array:
	var have := {}
	for f in s.back:
		if f != null: have[Fx.sign_of(s, f.card.name)] = true
	for c in s.hand: have[Fx.sign_of(s, c.name)] = true
	var out := []
	for n in int(Num.N.previewWaves):
		var p: Dictionary = Show.preview_wave(s, n)
		var bits := []
		if p.boss: bits.append([p.boss if n == 0 else "Boss", have.has("elite"), true])
		if p.get("stroll"): bits.append([p.stroll + " strolls past" if n == 0 else "Stroll", false, false])
		if p.get("giants"): bits.append(["Giants" + (" " + J.s(p.mobs) if n == 0 else ""), false, false])
		for sign_ in ["elite", "swift", "armour", "ranged", "crowd"]:
			var v = p[sign_]
			if sign_ == "crowd" and v and Omens.on(s, "giants"): bits.append(["Mice" + (" " + J.s(p.mobs) if n == 0 else ""), have.has(sign_), false])
			elif J.t(v):
				var many := " " + J.s(p.mobs if v is bool else v) if n == 0 and sign_ != "elite" else ""
				bits.append([Words.SIGNS[sign_] + many, have.has(sign_), false])
		if bits.is_empty(): continue
		var words: String = ", ".join(bits.map(func(b): return b[0]))
		var color := Look.PAPER if n == 0 else Look.DIM
		if bits.any(func(b): return b[1]): color = Color("ffa24a")
		elif p.boss: color = Look.CORAL
		out.append([J.s(p.w), words, color, n == 0])
	return out


func _waves(y: float, right: float) -> void:
	var x := Look.EDGE
	for wave in _next:
		var lead: String = wave[0]
		var words: String = wave[1]
		var now: bool = wave[3]
		var w := 44.0
		for part in [[Look.bold, lead], [Look.text, words]]: w += part[0].get_string_size(part[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		if x + w > right: break
		draw_style_box(Look.flat(Color(Look.SLATE, 0.75 if now else 0.4), Color.TRANSPARENT, 0, 14), Rect2(x, y, w, 54))
		var lw := _t(Vector2(x + 14, y + 38), lead, 30, Look.GOLD if now else Look.DIM)
		_t(Vector2(x + 28 + lw, y + 38), words, 30, wave[2], Look.text)
		x += w + 12
	_put(Rect2(0, y - 16, right, 82), "next")


## The Dare makes the next wave harder, so its button ends the row of the next waves. Coral while on, faded until the next one.
func _dare(r: Rect2) -> void:
	var on: bool = s.sp.dareOn
	var can: bool = on or Spoils.can_dare(s)
	var fill := Color("c8553c") if on else Look.SLATE
	if not can: fill = Color(Look.SLATE, 0.35)
	elif _held == "dare": fill = fill.darkened(0.18)
	draw_style_box(Look.flat(fill, Look.GOLD if on else Color.TRANSPARENT, 4 if on else 0, 22), r)
	var words := "Dared" if on else "Dare"
	var wide := 58.0 + Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x
	var at := r.get_center() - Vector2(wide * 0.5, 0)
	_i("dare", at + Vector2(0, -24), 48, Color(1, 1, 1, 1.0 if can else 0.35))
	_t(at + Vector2(58, 15), words, 44, Color(Look.PAPER, 1.0 if can else 0.4))
	_put(r.grow_individual(8, 2, Look.EDGE, 12), "dare")


## One gem of mana: it pops as it fills and flies apart as it goes. `need` is what the card under the finger costs.
func _gem(i: int, at: Vector2, alone: bool, need: float, lit: float) -> void:
	var full: bool = i < s.mana and (alone or _gems[i] > 0.0)
	var pop: float = 0.0 if alone else sin(PI * _gems[i])
	var tint := (Color.WHITE * (1.0 + lit * 0.7)) if full else Color(0.28, 0.32, 0.4, 0.8)
	if not full and i < need: tint = Color(Look.CORAL, 0.75 + 0.25 * sin(_time * 9.0))
	Art.gem(self, at, 74.0 * (1.0 + 0.35 * pop), tint)
	if pop > 0.0 and not full: Art.gem(self, at, 74.0 * (1.0 + 0.5 * (1.0 - _gems[i])), Color(1, 1, 1, _gems[i]))


## Mana as gems, then the Affinity ring, the deck and what else can be tapped.
func _mana(at: Vector2) -> void:
	var many := int(maxf(s.mana, s.manaMax))
	var need := 0.0  # what the card under the finger costs, if that is too much
	if field.aim and not Piles.can_afford(s, field.aim.card): need = Piles.cost_of(s, field.aim.card)
	many = maxi(many, mini(int(need), 10))
	var step := minf(62.0, 340.0 / many)
	var lit: float = _lit.get("mana", 0.0)
	if many > 10:  # a head start's mana: a number says it better
		many = 1
		step = 62.0
	for i in many:
		_gem(i, at + Vector2(i * step + 28, 26), many == 1, need, lit)
	var words := "%s/%s" % [J.s(s.mana), J.s(s.manaMax)] if s.mana <= 10.0 else J.s(s.mana)
	_t(at + Vector2(many * step + 12, 42), words, 42, Look.GOLD if s.mana >= 1.0 else Look.DIM)
	_put(Rect2(0, at.y - 16, at.x + many * step + 110, 84), "mana")
	var x := at.x
	var y := at.y + 76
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
	for c in [["deck", "cards", s.deck.size()], ["pile", "rewind", s.discard.size()], ["spent", "spent", s.ash.size()]]:
		if c[0] == "spent" and c[2] <= coming.spent:  # nothing is spent yet, or the first one is still burning
			if c[2]: _put(Rect2(x - 8, y - 8, 72, 84), "spent")
			continue
		var hit: float = _lit.get(c[0], 0.0)  # a card just arrived
		var big := 44.0 * (1.0 + 0.4 * hit)
		_i(c[1], Vector2(x + 22, y + 32) - Vector2(big, big) * 0.5, big, (Color(0.7, 0.75, 0.8) if c[0] == "pile" else Color.WHITE) * (1.0 + 0.6 * hit))
		var w := _t(Vector2(x + 50, y + 46), str(maxi(0, c[2] - coming[c[0]])), 38, Look.PAPER if c[0] == "deck" else Look.DIM)
		_put(Rect2(x - 8, y - 8, w + 72, 84), c[0])
		x += w + 82
	for i in s.sp.flasks.size():
		_pic(Art.spoil("flask", s.sp.flasks[i]), Vector2(x, y + 2), 60)
		_put(Rect2(x - 8, y - 8, 72, 84), "flask:%d" % i)
		x += 74
	var relics := Imbue.listed(s)
	if relics:
		_pic(Art.spoil("relic", relics[-1][0]), Vector2(x - 6, y + 2), 60)  # the newest one
		_t(Vector2(x + 58, y + 46), str(relics.size()), 36)
		_put(Rect2(x - 8, y - 8, 96, 84), "relics")
		x += 96
	if s.sp.picks:
		draw_style_box(Look.flat(Color(Look.GOLD, 0.25 + 0.15 * sin(_time * 4.0)), Look.GOLD, 3, 16), Rect2(x - 6, y - 2, 68, 68))
		_i("spoils", Vector2(x, y + 4), 56)
		_put(Rect2(x - 8, y - 8, 76, 84), "bonus")


func _call(r: Rect2) -> void:
	var c: Dictionary = view.call
	var off: bool = c.kind == "off"
	var pressed := _held == "call"
	var box := Look.gold_box(0.82 if pressed else 1.0)
	if c.kind == "boss" or c.kind == "discard": box.bg_color = Color("c8553c") * (Color(0.82, 0.82, 0.82) if pressed else Color.WHITE)
	if c.early:  # enemies are still on the road: calling now is allowed, but this wave isn't done
		box = Look.box(Color("28647c") * (Color(0.82, 0.82, 0.82) if pressed else Color.WHITE), Look.SEA, 4, 26)
	if off:
		box = Look.box(Look.PANEL, Color(Look.BRONZE, 0.4), 4, 26)
	elif c.pulse: box.shadow_size = int(20 + 14 * sin(_time * 4.0))
	draw_style_box(box, r)
	if s.wave > 0.0 and not view.over and not Lane.field_clear(s): border(r, _done, Look.SEA, 12.0, 26.0)
	var ink := Look.DIM if off else (Look.PAPER if c.kind != "go" or c.early else Color("2a1a08"))
	var fs := 68
	while Look.title.get_string_size(c.big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 50: fs -= 2
	_t(r.get_center() + Vector2(0, fs * 0.34), c.big, fs, ink, Look.title, 1)
	if not off or c.get("soon"): _put(r, "call")


## The border of the call button fills clockwise from the top as the waves on the road are beaten, that of a tile on the wall with time.
func border(r: Rect2, part: float, color: Color, wide: float, corner: float) -> void:
	var in_ := r.grow(-wide * 0.5)
	var round_ := corner - wide * 0.5
	var line := PackedVector2Array([Vector2(in_.get_center().x, in_.position.y)])
	var corners := [Vector2(in_.end.x - round_, in_.position.y + round_), in_.end - Vector2(round_, round_),
		Vector2(in_.position.x + round_, in_.end.y - round_), in_.position + Vector2(round_, round_)]
	for i in 4:
		for k in 9: line.append(corners[i] + Vector2.from_angle(-PI / 2 + PI / 2 * (i + k / 8.0)) * round_)
	line.append(line[0])
	draw_polyline(line, Look.INK, wide, true)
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
	draw_polyline(done, color, wide, true)
