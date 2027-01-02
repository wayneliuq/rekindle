class_name FieldPads
extends FieldPart
## The buildings: how they aim, shoot and stand, and what is written on them.

const GLIDE := 0.9  ## seconds in which two turrets swap places
const FALL := 0.1  ## seconds in which a new building falls onto its pad, from this HIGH
const HIGH := 24.0
const SETTLE := 0.5
const KICK := 0.2  ## seconds in which a gun jumps back from its shot

var turns := {}  ## per turret that aims: the way it faces (row of its sheet) and where it is turning to
var kicks := {}  ## turret uid -> how its last shot threw it back, and when
var fired := {}  ## turret uid -> when it last fired
var traps := {}  ## Trap id -> whether it was active, its timer, when it last worked
var fresh := {}  ## pad -> seconds since something was placed there, and whether it fell from the finger
var strolls := {}  ## uid -> where a building that walks is drawn
var moves := {}  ## pad -> where its turret comes from, and since when
var ills := {}  ## pad -> what is wrong with its turret (TurretStatus), and since when it shows
var _ills_in := 0.0
var _nums := {}  ## pad -> the turret's damage number
var _nums_at := -9.0


func start() -> void:
	for x in [turns, kicks, fired, traps, moves, fresh, ills]: x.clear()
	_nums_at = -9.0


## Works out the damage numbers again, now and then: they are costly.
func count(dt: float) -> void:
	if f.now - _nums_at <= 0.6 and _nums.size() == s.slots.size() - s.slots.count(null) and (dt > 0.0 or _nums_at >= 0.0): return
	_nums_at = f.now
	_nums.clear()
	for i in s.slots.size():
		if s.slots[i] != null: _nums[i] = Look.short(Turrets.tower_dps(s, i))


## The turret on this pad fires at a place. Gives where the shot leaves it.
func fire(i: int, name: String, to: Vector2) -> Vector2:
	var t: Dictionary = s.slots[i]
	var piece := Art.turret(name)
	if f.now - fired.get(t.uid, -9.0) > piece.get("fire", 24.0) / 57.0: fired[t.uid] = f.now  # a long motion is not cut short as often
	var sheet = piece.get("turn")
	if not sheet: return f.pad_art(i) + Arms.muzzle(name, piece)
	var row := Field.facing(to - f.pad_art(i))  # it shoots the way it faces
	turns[t.uid] = { "row": row, "want": row }
	fired[t.uid] = minf(fired[t.uid], f.now - sheet.frames[sheet.shot] / Field.FPS)  # the shot leaves now, so the wind-up is over
	return f.pad_art(i) + Field.muzzle(sheet, row)


func recoil(t: Dictionary, by: Vector2) -> void:
	if Art.turret(t.card.name).has("turn"): kicks[t.uid] = { "t": f.now, "by": by }


## A turret or Trap was placed; if it stands there now for the first time, it `falls` onto its pad.
func landed(pad: int, falls := false) -> void:
	if not Prefs.v.calm: fresh[pad] = { "t": 0.0, "falls": falls }
	var at := f.pad_art(pad)
	f.effects.ring(at, Vector2(26, 17), 0.45, Look.GOLD)
	for i in 14:
		var a := randf() * TAU
		f.drops.cloud(at + Vector2(cos(a) * 14, sin(a) * 8), Vector2(cos(a) * 26, sin(a) * 14 - 8), randf_range(0.35, 0.7), randf_range(4, 8), 10.0)
	_nums_at = -9.0


## A Trap jumps when it springs.
func jump(pad: int) -> void:
	if not Prefs.v.calm: fresh[pad] = { "t": 0.0, "falls": false }


## Runs on the clock on the wall: a building also comes to rest while the battle holds.
func settle(real: float) -> void:
	_look_ill(real)
	for pad in fresh.keys():
		fresh[pad].t += real
		if fresh[pad].t > SETTLE: fresh.erase(pad)


## Looks after the turrets a few times a second: what is wrong with each.
func _look_ill(real: float) -> void:
	for pad in ills: for x in ills[pad]: x.t += real
	_ills_in -= real
	if _ills_in > 0.0: return
	_ills_in = 0.12
	for i in s.slots.size():
		var was: Array = ills.get(i, [])
		var now: Array = TurretStatus.of(s, i)
		for x in now:
			var old = J.find(was, func(o): return o.id == x.id)
			x.t = old.t if old != null else 0.0
		ills[i] = now


## 0 to 1 and back, for what blinks. With less motion it stays halfway.
static func blink() -> float:
	return 0.6 if Prefs.v.calm else 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.0075)


## The colour of a turret: it blinks in that of the worst thing that is wrong with it.
func _tint(i: int) -> Color:
	var c := dim(i)
	return c * Color.WHITE.lerp(TurretStatus.ALL[ills[i][0].id].color, 0.25 + 0.65 * blink()) if ills.get(i) else c


## The signs of what is wrong, over the turret: each pops up, blinks, and its rim runs down with the time it has left.
func _signs(i: int) -> void:
	var all: Array = ills.get(i, [])
	for k in all.size():
		var its: Dictionary = TurretStatus.ALL[all[k].id]
		var pop := 1.0 if Prefs.v.calm else 1.0 + 0.7 * exp(-9.0 * all[k].t) * cos(14.0 * all[k].t)
		var at := f.pad_px(i) + Vector2((k - (all.size() - 1) * 0.5) * 82.0, -46.0 * f.k)
		var r := 36.0 * pop
		var rim: Color = Look.CORAL if its.get("stops") or all[k].id == "aimed" else its.color
		f.over.draw_circle(at, r + 4.0, Look.INK, true, -1.0, true)
		f.over.draw_circle(at, r - 3.0, Look.SLATE.lerp(its.color, 0.25), true, -1.0, true)
		f.over.draw_arc(at, r, 0, TAU, 40, Color(rim, 0.35), 6, true)
		var full: float = maxf(all[k].left + all[k].t, 0.1)
		var part := clampf(all[k].left / full, 0.0, 1.0) if all[k].left >= 0.0 else 1.0
		f.over.draw_arc(at, r, -PI / 2, -PI / 2 + TAU * part, 40, Color(rim, 0.55 + 0.45 * blink()), 6, true)
		f.over.draw_texture_rect(Art.icon(its.icon), Rect2(at - Vector2.ONE * 24.0 * pop, Vector2.ONE * 48.0 * pop), false, Color(1, 1, 1, 0.7 + 0.3 * blink()))


## How a building that was just placed falls, gives and springs back, around its foot.
func _bounce(i: int, at: Vector2) -> Transform2D:
	var its = fresh.get(i)
	if its == null: return Transform2D.IDENTITY
	var t: float = its.t
	if its.falls:
		if t < FALL: return Transform2D(0.0, Vector2(0, -HIGH * (1.0 - pow(t / FALL, 2.0))))
		t -= FALL
	var give := 0.2 * exp(-11.0 * t) * cos(28.0 * t)
	return Transform2D(0.0, Vector2(1.0 + give * 0.6, 1.0 - give), 0.0, Vector2(-at.x * give * 0.6, at.y * give))


## Turrets with something that aims keep it on the enemy they will shoot next, and turn there step by step.
func aim(dt: float) -> void:
	_stroll(dt)
	var foes := Lane.live(s)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or not Art.turret(t.card.name).has("turn"): continue
		var turn: Dictionary = turns.get_or_add(t.uid, { "row": 0.0, "want": 0.0 })
		var me: Dictionary = Lane.pad_at(s, i)
		var reach := Reach.reach_t(s, t)
		var first = null
		for e in foes:
			if (first == null or e.y < first.y) and RealmMap.gap(Lane.ep(s, e), me, Num.N.laneWidth) <= reach: first = e
		if first != null: turn.want = Field.facing(f.foes.place_of(first) - f.pad_art(i))
		var by := fposmod(turn.want - turn.row + 4.0, 8.0) - 4.0
		turn.row = fposmod(turn.row + clampf(by * (1.0 - exp(-dt * 16.0)), -dt * 14.0, dt * 14.0), 8.0)


## Buildings that walk glide between two steps of the rules.
func _stroll(dt: float) -> void:
	for on in s.slots + s.back:
		if on == null or on.get("at") == null: continue
		var to := Road.art(on.at)
		strolls[on.uid] = strolls.get(on.uid, to).lerp(to, 1.0 - exp(-dt * 10.0))


## The column of a turning sheet at a frame of its shot: `frames` says when each one begins. At rest it is the first.
static func _column(piece: Dictionary, frame: float) -> int:
	if frame >= piece.fire: return 0
	var sheet: Dictionary = piece.turn
	var c := 0
	while c + 1 < sheet.frames.size() and frame >= sheet.frames[c + 1]: c += 1
	return c


## The frame of a turning sheet, for a direction in eighths of a full turn. At rest there may be pictures halfway between two rows, after all others.
static func turned(piece: Dictionary, row: float, column: int) -> int:
	var rows := int(piece.rows)
	if column == 0 and piece.turn.get("between"):
		var half := roundi(row * rows / 4.0) % (rows * 2)
		var whole := floori(half / 2.0)
		return whole * int(piece.cols) if half % 2 == 0 else rows * int(piece.cols) + whole
	return roundi(row * rows / 8.0) % rows * int(piece.cols) + column


func draw(i: int, at: Vector2) -> void:
	f.units.draw_set_transform_matrix(_bounce(i, at))
	_draw_building(i, at)
	f.units.draw_set_transform_matrix(Transform2D.IDENTITY)
	if s.slots[i].get("snowed", -1.0) > s.t: f.foes.mark("snow", at, 1.0)  # The Drift buried it


func _draw_building(i: int, at: Vector2) -> void:
	var t: Dictionary = s.slots[i]
	var piece := Art.turret(t.card.name)
	if piece.is_empty(): return f.token(t.card.name, at)
	var since: float = (f.now - fired.get(t.uid, -9.0)) * Field.FPS
	var frame := 0
	if piece.has("turn"):
		var kick: Dictionary = kicks.get(t.uid, {})
		if kick and f.now - kick.t < KICK: at += kick.by * (1.0 - (f.now - kick.t) / KICK)
		frame = turned(piece, turns.get(t.uid, { "row": 0.0 }).row, _column(piece, since))
	elif piece.has("clips"):
		for c in piece.clips.values(): Art.tex_soon(c.file)
		piece = piece.clips["a" if since < 24.0 else "i"]
		frame = int(since if since < 24.0 else f.now * Field.FPS + t.uid * 5.0) % 24
	else: frame = int(piece.idle) + int(since) if since < piece.fire else (int(f.now * Field.FPS) + int(t.uid) * 5) % int(piece.idle)
	f.stand(f.units, piece, frame, at, 1.0, _tint(i))


## A turret that stands on no pad (a boss took it), in the air: small, large or going under.
func picture(t: Dictionary, at: Vector2, k: float, tint: Color) -> void:
	var piece := Art.turret(t.card.name)
	if piece.is_empty():
		f.air.draw_texture_rect(Art.card(t.card.name), Rect2(at + Vector2(-13, -26) * k, Vector2(26, 23.4) * k), false, tint)
		return
	if piece.has("clips") and not piece.has("turn"):
		piece = piece.clips["i"]
		if not Art.tex_soon(piece.file): return
	Art.draw_on(f.air, piece, 0, at, k, tint)


## Where a turret is drawn: on its pad, or on the way there while two swap places.
func where(i: int) -> Vector2:
	var at := f.pad_art(i)
	var m = moves.get(i)
	if m == null: return at
	var t: float = (f.now - m.t) / GLIDE
	if t >= 1.0:
		moves.erase(i)
		return at
	var from := f.pad_art(m.from)
	return from.lerp(at, smoothstep(0.0, 1.0, t)) - Vector2(0, 14.0 * sin(PI * t))


## The twin that the turret under your finger will bring.
func ghost(name: String, at: Vector2) -> void:
	var piece := Art.turret(name)
	f.oval(f.units, at, Vector2(20, 13), Color(Look.GOLD, 0.9), 1.2, true)
	if piece.is_empty(): f.token(name, at)
	else: f.stand(f.units, piece if piece.has("turn") or not piece.has("clips") else piece.clips["i"], 0, at, 1.0, Color(1, 1, 1, 0.55))


func dim(pad: int) -> Color:
	var lit := f.focus if f.focus else ups()
	return Color(0.45, 0.45, 0.5) if lit and not lit.has(pad) else Color.WHITE


## The pads where the card being dragged levels up what stands there.
func ups() -> Array:
	if not f.aim: return []
	return range(s.slots.size()).filter(func(i): return CardPlay.levels_up(s, f.aim.name, i))


func draw_fort(i: int, at: Vector2) -> void:
	var name := Art.art_name(s.back[i].card.name)
	var piece := Art.prop(name)
	f.units.draw_set_transform_matrix(_bounce(i, at))
	if piece.is_empty(): f.token(name, at)
	elif not piece.get("flat"): trap(f.units, name, i, at)
	f.units.draw_set_transform_matrix(Transform2D.IDENTITY)


## A Trap or Monument: it works when its timer runs out, and stands still in between. Walls turn with the road.
func trap(c: CanvasItem, name: String, i: int, at: Vector2) -> void:
	var b: Dictionary = s.back[i]
	var clips: Dictionary = Art.prop(name).clips
	var on := Fx.trap_on(b)
	var m: Dictionary = traps.get_or_add(b.uid, { "on": on, "t": b.get("t", 0.0), "at": -9.0 })
	if on and (not m.on or b.get("t", 0.0) < m.t and not Cards.bursts(Fx.of(s, b.card.name))): m.at = f.now  # a Burst tells itself
	m.on = on
	m.t = b.get("t", 0.0)
	var way := f.way(int(s.padIds[i])) if clips.has("i1") else ""
	var since: float = (f.now - m.at) * Field.FPS
	var works := on and since < 24.0
	for clip in ["i" + way, "a" + way]: Art.tex_soon(clips[clip].file)
	f.stand(c, clips[("a" if works else "i") + way], int(since if works else f.now * Field.FPS + b.uid * 5.0) % 24, at, 1.0, dim(i))


## A level's number. An evolved building's is gold and has wings.
func _level(at: Vector2, words: String, evolved: bool) -> void:
	if not evolved:
		f.over.draw_circle(at, 26, Look.INK, true, -1.0, true)
		f.over.draw_arc(at, 26, 0, TAU, 32, Look.GOLD, 4, true)
		f.text(at + Vector2(0, 13), words, 36, Look.GOLD)
		return
	for side in [-1.0, 1.0]:
		f.over.draw_colored_polygon(PackedVector2Array([Vector2(20, -20), Vector2(50, -26), Vector2(38, 0), Vector2(50, 22),
			Vector2(20, 20)].map(func(p): return at + p * Vector2(side, 1.0))), Look.GOLD)
	f.over.draw_circle(at, 34, Look.INK, true, -1.0, true)
	f.over.draw_circle(at, 30, Look.GOLD, true, -1.0, true)
	f.over.draw_string(Look.bold, at + Vector2(-Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x * 0.5, 13), words,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Look.INK)


## Two arrows, over turrets that are about to swap places.
func swaps(at: Vector2) -> void:
	f.over.draw_circle(at, 37, Look.INK, true, -1.0, true)
	f.over.draw_circle(at, 32, Field.AIM, true, -1.0, true)
	for side in [-1.0, 1.0]:
		var tip := at + Vector2(19.0 * side, 8.0 * side)
		f.over.draw_line(tip - Vector2(36.0 * side, 0), tip, Look.INK, 6.0, true)
		f.over.draw_polyline(PackedVector2Array([tip + Vector2(-10.0 * side, -9), tip, tip + Vector2(-10.0 * side, 9)]), Look.INK, 6.0, true)


func draw_over(i: int) -> void:
	var t = s.slots[i]
	var b = s.back[i]
	var on = J.nn(t, b)
	if on == null or moves.has(i): return
	var parts := []
	var ill = J.find(ills.get(i, []), func(x): return TurretStatus.ALL[x.id].get("stops")) if t else null
	if ill != null: parts = [[TurretStatus.ALL[ill.id].icon, "%ds" % ceili(ill.left) if ill.left >= 0.0 else TurretStatus.ALL[ill.id].word]]
	elif t: parts = [["damage", _nums.get(i, ""), Look.GOLD if Omens.toy(s) == i else Look.PAPER]]
	var gear: Array = t.equips if t else J.arr(b.get("gear"))
	if gear: parts.append(["equip", str(gear.size())])
	var at := f.pad_px(i) + Vector2(0, 13 * f.k)
	at.y = minf(at.y, f.sill)  # over the tiles on the castle wall
	_ring(Vector2(f.row(at, parts) - 22.0 if parts else at.x, at.y), Coming.ring(s, i))
	if on.lvl > 1.0:
		_level(f.pad_px(i) + Vector2(-15 * f.k, -4 * f.k), J.s(on.lvl), Evo.is_form(on.card.name))
	if not f.aim and Evo.ready(on): f.arrow(f.pad_px(i) - Vector2(0, f.bob()), Look.GOLD)
	if t: _signs(i)
	var guard: float = Shields.of(t) if t else 0.0
	if t and (t.hp < t.max or guard): f.bar(f.pad_px(i) + Vector2(0, 6.6 * f.k), 110.0, 11.0, t.hp / t.max, Look.GREEN if t.hp > t.max * 0.35 else Look.CORAL)
	if guard: f.bar(f.pad_px(i) + Vector2(0, 6.6 * f.k - 11.0), 110.0, 8.0, guard / Shields.most(s, t), Look.SHIELD)
	if f.aim and f.aim.pad == i: _hint(i, on)


## A clock of a few seconds, beside the sign: full when what it counts comes, or waits for an enemy.
func _ring(at: Vector2, part: float) -> void:
	if part < 0.0: return
	f.over.draw_circle(at, 18, Color(0.04, 0.08, 0.12, 0.78), true, -1.0, true)
	if part >= 1.0: f.over.draw_circle(at, 7, Look.GOLD, true, -1.0, true)
	f.over.draw_arc(at, 12, 0, TAU, 28, Look.SLATE, 5, true)
	if part > 0.02: f.over.draw_arc(at, 12, -PI / 2, -PI / 2 + TAU * part, 28, Look.GOLD, 5, true)


## A building does what its tile on the castle wall counted down to.
func woke(i: int) -> void:
	if i >= s.slots.size(): return
	f.effects.flash(f.pad_art(i), 20.0, 0.6, Color(Look.GOLD, 0.7))
	if not Prefs.v.calm: f.effects.ring(f.pad_art(i), Vector2(25, 16), 0.5, Look.GOLD)


## What the card being dragged would do here.
func _hint(i: int, on: Dictionary) -> void:
	var p = f.aimed(func(): return Show.drop_preview(s, i, f.aim.name))
	if p == null: return
	var same: bool = p.nowIn == p.afterIn
	var does := "Attach" if Fx.target_kind(f.aim.name, f.aim.get("card", {})) == "turret" else "Replaces level %s" % J.s(on.lvl)
	if p.replace: pass
	elif Evo.same(on, f.aim.name): return _level_up(i, on)
	var y := f.pad_px(i) - Vector2(0, 58 * f.k)
	f.text(y, does, 40, Look.CORAL if p.replace else Look.GOLD)
	if same: f.text(y + Vector2(0, 46), "%s → %s" % [Look.short(p.now), Look.short(p.after)], 44, Look.GREEN if p.after >= p.now else Look.CORAL)


## The same numbers as on the building's page, the first two of them.
func _level_up(i: int, on: Dictionary) -> void:
	var up: Dictionary = f.aimed(func(): return LevelUps.change(s, i, f.aim.name))
	var lines: Array = up.lines.slice(0, 1 if on.has("equips") else 2)
	var at := f.pad_px(i) - Vector2(0, 58 * f.k + 80 * (lines.size() - 1))
	f.text(at, "Evolve" if Evo.ready(J.mix([on, { "lvl": up.level }])) else "Level %s" % J.s(up.level), 40, Look.GOLD)
	for line in lines:
		f.text(at + Vector2(0, 46), "%s → %s" % [line[1], line[2]], 44, Look.GREEN)
		f.text(at + Vector2(0, 78), line[0], 30, Look.GREEN)
		at.y += 80


## Rings on the ground around the buildings something is about to happen to, or that the card being dragged is for.
func draw_signs() -> void:
	var beat := Field.beat()
	for i in Omens.marked(s): f.oval(f.under, f.pad_art(i), Vector2(23, 15), Color(Field.AIM, 0.6 + 0.4 * beat), 1.6, true)
	var toy := Omens.toy(s)
	if toy >= 0: f.oval(f.under, f.pad_art(toy), Vector2(22, 14.5), Color(Look.GOLD, 0.28))
	if f.picked >= 0 and s.slots[f.picked] != null and Omens.other(s, s.slots[f.picked]) >= 0: f.oval(f.under, f.pad_art(Omens.other(s, s.slots[f.picked])),
		Vector2(22, 14.5), Color(Look.GOLD, 0.85), 1.2, true)
	if f.aim and Omens.on(s, "smith") and Fx.target_kind(f.aim.name) == "turret":
		for i in Omens.anvils(s, f.aim.name): f.oval(f.under, f.pad_art(i), Vector2(23, 15), Color(Look.GOLD, 0.35 + 0.4 * beat), 1.4, true)
	for i in s.back.size(): if RuneActs.waits(s, i):  # a tap bursts it
		f.oval(f.under, f.pad_art(i), Vector2(23, 15), Color(Look.GOLD, 0.15 + 0.25 * beat))
		f.oval(f.under, f.pad_art(i), Vector2(23, 15), Color(Look.GOLD, 0.95), 1.4, true)
	for i in ups():
		f.oval(f.under, f.pad_art(i), Vector2(24, 16), Color(Look.GREEN, 0.25 + 0.2 * beat))
		f.oval(f.under, f.pad_art(i), Vector2(24, 16), Color(Look.GREEN, 0.95), 1.3, true)
