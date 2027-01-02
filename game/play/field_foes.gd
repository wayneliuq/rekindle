class_name FieldFoes
extends FieldPart
## The enemies as the map shows them: they walk, turn, slide back and fall. Who was killed stands until the shot is there.

const SMALL := 0.74  ## how much of their drawn size the enemies are on the road, so that two or three fit side by side; bosses keep theirs
const WIDE := 1.25  ## the lanes of small enemies reach further to the road's edges
const TURN := 2.6  ## how fast an enemy turns, in radians per second
const BACK := 0.2  ## further back than this in one step: something pushed it
const DASH := 3.0  ## the same forwards
const FLASHES := 0.34  ## seconds between two flashes of one enemy, however often it is hit
const FLINCH := 0.12  ## the same for leaning away from a blow
const MARKS := 70  ## with more rings, puffs and numbers on the map than this, no more numbers

var seen := {}  ## enemy id -> where it is drawn, its heading, its flash and the damage number collecting on it
var _boss_art = null  ## the bosses whose pictures are loaded


func start() -> void:
	seen.clear()


func tick(dt: float) -> void:
	_bosses()
	var here := {}
	for e in Lane.alive(s): here[e.id] = _move(e, dt)
	for id in seen:  # killed, but the shot is still on its way
		var m: Dictionary = seen[id]
		if not m.has("kill") or here.has(id): continue
		if not m.push and not m.get("hits", false): m.y = maxf(minf(m.y, 1.0), m.y - m.v * dt)
		var at := place_of(m.e, m.y)
		var from: Vector2 = m.at
		m.at = m.at.lerp(at, 1.0 - exp(-dt * 14.0))
		if dt > 0.0: m.way = (m.at - from) / dt
		_stride(m.e, m, at, dt)
		_calms(m, dt)
		here[id] = m
	seen = here


## A blow lands: a flash, and its damage joins the number that is collecting.
func hurt(ev: Dictionary) -> void:
	var m = seen.get(ev.get("id"))
	if m == null: return
	if m.lit > FLASHES:
		m.lit = 0.0
		m.flash = 1.0
	if m.struck > FLINCH: m.struck = 0.0
	m.sum += ev.dmg
	m.crit = m.crit or J.t(ev.get("crit"))
	if m.sum_t <= 0.0: m.sum_t = 0.45


## Who was killed falls once nothing is on its way to them any more.
func fall() -> void:
	for id in seen.keys():
		var m: Dictionary = seen[id]
		if not m.has("kill") or f.shots.list.any(func(x): return FieldShots.bound(x, id)): continue
		_tell_sum(m.e, m, true)
		f.effects.happen(m.kill)
		seen.erase(id)


func _move(e: Dictionary, dt: float) -> Dictionary:
	var m = seen.get(e.id)
	if m and dt > 0.0 and not m.push: m.v = lerpf(m.v, clampf((m.now - e.y) / dt, 0.0, 30.0), minf(1.0, dt * 6.0))
	var y := _slide(e, m, dt) if m else float(e.y)
	var at := place_of(e, y)
	if m == null:
		Art.warm(Art.foe(e, s.realm))  # all its directions, before the first bend
		m = { "y": y, "now": y, "push": {}, "at": at, "way": Vector2.ZERO, "heading": 0.0, "step": randf() * 24.0, "still": 0.0,
			"flash": 0.0, "owed": 0.0, "v": 0.0, "on": {}, "held": {}, "from": _parent(e), "sum": 0.0, "sum_t": 0.0, "crit": false, "was": at,
			"lit": 9.0, "struck": 9.0 }
	m.e = e
	var move: Vector2 = (at - m.was) * (-1.0 if Omens.cold(s) else 1.0)
	m.was = m.was.lerp(at, minf(1.0, dt * 6.0))
	m.tall = Art.foe(e, s.realm).tall * scale_of(e)
	var from: Vector2 = m.at
	m.at = m.at.lerp(at, 1.0 - exp(-dt * 14.0))
	if dt > 0.0: m.way = (m.at - from) / dt if not m.push else Vector2.ZERO
	if not m.push: _turn(e, m, move, dt)
	_stride(e, m, at, dt)
	_calms(m, dt)
	if m.sum_t > 0.0:
		m.sum_t -= dt
		if m.sum_t <= 0.0: _tell_sum(e, m)
	_states(e, m)
	return m


## It looks at what it hits (the hero in the way, a turret, or the wall), else where it walks.
func _turn(e: Dictionary, m: Dictionary, move: Vector2, dt: float) -> void:
	var to := 0.0
	if m.get("hits", false):
		var pad = e.get("tgt")
		if e.blocked and Heroes.here(s): to = Field.angle(f.hero.place() - m.at)
		elif pad != null and not e.blocked and s.slots[pad] != null: to = Field.angle(f.pad_art(int(pad)) - m.at)
	elif m.at.y > Field.WALL - 6.0: to = 0.0  # it finds its place before the wall
	elif move.length() > 0.15: to = Field.angle(move)
	else: return
	var off: float = clampf(to, -1.3, 1.3) - m.heading  # they have no pictures from behind
	m.heading += clampf(off * (1.0 - exp(-dt * 8.0)), -dt * TURN, dt * TURN)


## Where an enemy stands: in its lane of the road. At the back of the wall they stop and spread out a little along it.
func place_of(e: Dictionary, y: float = e.y) -> Vector2:
	var id := 0 if Lane.big(e) else int(e.id)
	return f.by_wall(Road.of(s.realm).at(int(J.nn(e.get("path"), 0.0)), y, 0.0 if Lane.big(e) else lane(e.x)), id)


## An enemy's place across the road, from its place in the rules: -1 and 1 are the lines a big one could still walk on.
static func lane(x: float) -> float:
	return (x - 0.5) * 2.5 * WIDE


## How big an enemy is drawn. A boss stands out over the turrets it walks by.
const LARGE := 1.25
const FAR := 1.3  ## a map with wilds is drawn small, and ordinary enemies on it so much larger, so that their kinds can still be told apart
static var more := 1.0  ## this, as far away as the map is now (Field.place)
static func scale_of(e: Dictionary) -> float:
	return LARGE * (1.0 - e.get("small", 0.0)) if Lane.big(e) else SMALL * more * (1.4 if e.get("elite") else 1.0) * e.get("size", 1.0)


## Where something happened: at the enemy it is about, else at its place in the rules (where two roads meet, that place alone
## doesn't say on which of them it is).
func spot_of(p: Dictionary) -> Vector2:
	var m = seen.get(p.get("id"))
	return m.at if m else f.by_wall(f.placed(p))


## Someone the rules have counted dead still stands on the map, because the shot isn't there yet.
func dying() -> bool:
	return seen.values().any(func(m): return m.has("kill"))


## Whether an enemy is still in the wilds above the map's old top (RealmMap.use).
func wild(e: Dictionary) -> bool:
	return e.y > 100.0


## An enemy's health as the map shows it: without the blows that are still on their way.
func health(e: Dictionary) -> float:
	var m = seen.get(e.id)
	var part: float = (e.hp + (m.owed if m else 0.0)) / e.max
	return 1.0 if part > 0.9999 else maxf(0.0, part)  # sums of large numbers are a hair off


## Every enemy that stands on the map.
func standing() -> Array:
	return Lane.alive(s) + seen.values().filter(func(m): return m.has("kill")).map(func(m): return m.e)


## The damage that came in over a moment, as one number.
func _tell_sum(e: Dictionary, m: Dictionary, last := false) -> void:
	if Prefs.v.numbers and m.sum >= maxf(1.0, e.max * 0.02) and f.effects.marks.size() < MARKS:
		f.effects.marks.append({ "kind": "num", "at": m.at + Vector2(randf_range(-5, 5), -36), "text": Look.short(m.sum),
			"c": Look.GOLD if m.crit else Look.PAPER, "t": 0.0, "life": 0.7, "last": last })
	m.sum = 0.0
	m.crit = false


## What an enemy has on it, as it is drawn. The rules put it there when the shot leaves; it shows when the shot is there.
func _states(e: Dictionary, m: Dictionary) -> void:
	var now := { "ice": Frost.frozen(s, e), "beaten": e.get("down") != null, "lies": Omens.down(s, e) }
	for st in Words.STATUS: now[st] = e.st.has(st) and Hurt.stacks(s, e, st) > 0.0
	for st in now:
		if now[st] and not m.on.get(st, false):
			if f.shots.lands_later(m.held.get_or_add(st, f.shots.coming(e.id)), e.id):
				now[st] = false
				continue
		m.held.erase(st)
	m.on = now


## The one a piece broke off: until that one falls, the piece isn't seen.
func _parent(e: Dictionary) -> float:
	if e.get("shard"):
		for id in seen: if seen[id].has("kill") and seen[id].e.get("shatter") and absf(seen[id].e.y - e.y) < 12.0: return id
	return -1.0


func hidden(m: Dictionary) -> bool:
	return m.from >= 0.0 and seen.has(m.from)


## Its legs move as far as the ground it covers; standing still, it attacks.
func _stride(e: Dictionary, m: Dictionary, at: Vector2, dt: float) -> void:
	var piece := Art.foe(e, s.realm)
	if m.push:  # off its feet
		m.last = at
		return
	if dt <= 0.0 or not piece.has("clips"): return
	var by: Vector2 = at - m.get("last", at)
	m.last = at
	var went := Vector2(by.x, by.y / sin(Field.TILT)).length()
	m.still = 0.0 if went > 0.0 else m.still + dt
	var stunned := Hurt.stacks(s, e, "stun") > 0.0 or Frost.frozen(s, e) or e.get("down") != null
	var hits: bool = not stunned and (m.still > 0.2 or e.get("shotT", 0.0) > s.t)
	if hits != m.get("hits", false): m.step = 0.0
	m.hits = hits
	if hits: m.step += dt * Field.FPS
	elif not stunned: m.step += minf(went / (piece.pace * scale_of(e)), dt * 2.0) * Field.FPS


## How far an enemy has come, as it is drawn. It walks where the rules have it, but whatever moves it further than it walks (Undertow,
## a dash) is shown as a motion along the road: thrown back with a hop, never set down somewhere else.
func _slide(e: Dictionary, m: Dictionary, dt: float) -> float:
	var by: float = e.y - m.now
	m.now = float(e.y)
	if (by > BACK and not Omens.cold(s)) or by < -maxf(DASH, dt * Num.N.enemySpeed * 4.0):
		var far := absf(e.y - m.y)
		m.push = { "from": m.y, "t": 0.0, "life": clampf(0.32 + far * 0.022, 0.36, 0.85), "far": far, "back": e.y > m.y, "at": m.at,
			"side": 1.0 if int(e.id) % 2 else -1.0, "by": f.shots.coming(e.id) if by > 0.0 else 0.0 }
	if m.push:
		if m.push.by:  # what throws it back isn't there yet
			if f.shots.lands_later(m.push.by, e.id): return m.y
			m.push.by = 0.0
		m.push.t += dt
		var t: float = m.push.t / m.push.life
		if t >= 1.0:
			m.push = {}
			_splash_at(m.at, 5)
		else:
			m.y = lerpf(m.push.from, e.y, 1.0 - pow(1.0 - t, 2.6))
			if dt > 0.0 and m.push.back: _splash_at(m.at, Drops.many(120.0, dt))
			return m.y
	m.y = float(e.y)
	return m.y


## Water thrown up around the feet of an enemy that slides.
func _splash_at(at: Vector2, n: int) -> void:
	for i in n: f.drops.drop(at + Drops.about(6, 2), Vector2(randf_range(-26, 26), randf_range(-58, -22)),
		randf_range(0.25, 0.45), randf_range(0.7, 1.5), 240.0, 2.0)


## Boss pictures load a little before the boss comes and go when it is gone.
func _bosses() -> void:
	var keep := []
	for m in seen.values(): if m.has("kill") and Lane.big(m.e): keep.append(Lane.big(m.e))
	if Waves.boss_next(s) or Omens.strolls(s): keep.append(Lane.boss_at(s.realm, s.bossAt).name)
	for e in s.enemies:
		if Lane.big(e) and not e.dead: keep.append(Lane.big(e))
	for name in keep.duplicate(): keep.append_array([name + " II", name + " III"])
	if keep == _boss_art: return
	_boss_art = keep
	Art.forget_bosses(keep)
	for name in keep: Art.warm(Art.man.foes.get(name, {}))


func draw(e: Dictionary, m: Dictionary) -> void:
	f.drift = m.way
	_draw(e, m)
	f.drift = Vector2.ZERO


func _draw(e: Dictionary, m: Dictionary) -> void:
	var deep := Lane.under(s, e) and not Omens.away(s, e)
	var piece: Dictionary = Art.man.foes["Burrow"] if deep and e.get("down") == null else Art.foe(e, s.realm)
	var frame := int(f.now * 6.0 + e.id) % int(piece.frames)
	var tall: float = piece.tall
	if piece.has("clips"):
		var want := Art.clip_toward(piece, "h" if m.get("hits", false) else "w", rad_to_deg(m.heading), m.get("clip", ""))
		m.clip = want
		var clip := {}
		for c in [want, "w0", "w1", "w2", "h"]:  # until the right one is loaded, any that is
			if Art.tex_soon(piece.clips[c].file):
				clip = piece.clips[c]
				break
		if clip.is_empty(): return
		frame = int(fmod(m.step, 24.0) * clip.get("frames", 24.0) / 24.0)
		piece = clip
	else: f.oval(f.units, m.at, Vector2(piece.tall * 0.42, piece.tall * 0.2) * scale_of(e), Color(0, 0, 0, 0.35))
	var big := scale_of(e)
	var tint := Color.WHITE
	if m.on.soak: tint = Color(0.72, 0.92, 1.12)
	if m.on.chill: tint = Color(0.78, 0.92, 1.18)
	if e.get("elite"): tint = Color(1.25, 1.02, 0.7)
	var ice: bool = m.on.ice
	if ice: tint = Color(0.62, 0.86, 1.25)
	var plain := tint
	tint = tint * (1.0 + m.flash * FieldEffects.bright(1.0 if Lane.big(e) else 2.4))
	tint.a = clampf((Lane.top(s, e) - e.y) / 4.0, 0.0, 1.0)
	m.look = { "piece": piece, "frame": frame, "k": big, "tint": Color(plain, tint.a) }
	if e.get("elite"): f.oval(f.units, m.at, Vector2(13, 8), Color(Look.GOLD, 0.22))
	if m.on.drag: f.oval(f.units, m.at, Vector2(9, 5.4) * big, Color(0.5, 0.95, 0.92, 0.55), 0.9)
	var on: Dictionary = m.on
	var size: float = clampf(tall / 22.0, 1.2, 3.0) if Lane.big(e) else big * 0.6 if e.get("shard") else big
	if not deep and on.thorns and on.soak and on.stun: mark("mire", m.at, size)  # it stands in the mud
	if e.get("rope"): _rope(e, m)
	if on.beaten:  # beaten, until the others pull him up
		f.oval(f.units, m.at, Vector2(12, 7) * big, Color(0, 0, 0, 0.35))
		f.stand(f.units, piece, 0, m.at, big, tint.darkened(0.35), Vector2(1.45, 2.0))
		return
	if m.push and not m.push.by and not deep:
		var t: float = m.push.t / m.push.life
		var heavy := 0.35 if Lane.big(e) else 1.0
		var hop: float = sin(PI * minf(1.0, t * 1.25)) * clampf(3.0 + m.push.far * 0.3, 4.0, 9.0) * heavy if t < 0.8 else 0.0
		var lean: float = (clampf((m.at.x - m.push.at.x) * 0.05, -0.5, 0.5) + 0.22 * m.push.side) * (1.0 - t) * heavy * (1.0 if m.push.back else 0.4)
		f.oval(f.units, m.at, Vector2(9, 5) * big, Color(0, 0, 0, 0.35))
		f.stand(f.units, piece, frame, m.at, big, tint, Vector2(lean, hop))
	elif on.lies:  # on its back, and up again at the end
		var lies := clampf((e.downUntil - s.t) * 4.0, 0.0, 1.0) * clampf((s.t - e.downUntil + Omens.LIE) * 6.0, 0.0, 1.0)
		f.stand(f.units, piece, frame, m.at, big, tint.lerp(Color(0.5, 0.55, 0.65, tint.a), lies), Vector2(1.45 * lies * (1.0 if int(e.id) % 2 else -1.0), 0.0))
	else: f.stand(f.units, piece, frame, m.at, big, tint, Vector2.ZERO if deep else Vector2(_flinch(e, m), 0.0))
	if deep or e.get("gone") or on.lies: return
	_draw_states(e, m, tall / 24.0 * big, size)


## A flash and a lean fade on the clock on the wall.
func _calms(m: Dictionary, dt: float) -> void:
	var real := dt / f.pace
	m.flash = maxf(0.0, m.flash - real * 8.0)
	m.lit += real
	m.struck += real


## How far an enemy leans away from the last blow: back at once, then upright again with a small swing. Bosses hardly move.
func _flinch(e: Dictionary, m: Dictionary) -> float:
	if Prefs.v.calm or m.struck > 0.5: return 0.0
	var side: float = clampf(m.get("blow", Vector2.ZERO).x * 2.0, -1.0, 1.0)
	return side * (0.07 if Lane.big(e) else 0.3) * exp(-m.struck * 9.0) * cos(m.struck * 20.0)


## What is on an enemy, around it. `size` is how large that is; ice covers all of it.
func _draw_states(e: Dictionary, m: Dictionary, whole: float, size: float) -> void:
	var on: Dictionary = m.on
	if on.ice:
		mark("ice", m.at, whole)
		return
	if on.chill: mark("chill", m.at, size)
	if on.scorch: mark("scorch", m.at, size)
	var blaze := size * (0.8 + 0.2 * Fire.heat(s, e))  # a fire that has built is up to 1.8 times as tall
	if on.thorns and on.burn: mark("briarfire", m.at, blaze)
	elif on.burn: mark("burn", m.at, blaze)
	elif on.thorns: mark("thorns", m.at, size)
	if on.cinder: mark("cinder", m.at, size)
	if on.seeded: mark("seeded", m.at, size)


## The rope between three miners: from each to the next one on it.
func _rope(e: Dictionary, m: Dictionary) -> void:
	var next = null
	for x in Lane.alive(s): if x.get("rope") == e.rope and x.id > e.id and seen.has(x.id) and (next == null or x.id < next.id): next = x
	if next == null: return
	var a: Vector2 = m.at - Vector2(0, 7)
	var b: Vector2 = seen[next.id].at - Vector2(0, 7)
	var line := PackedVector2Array()
	for i in 9: line.append(a.lerp(b, i / 8.0) + Vector2(0, sin(PI * i / 8.0) * 5.0))
	f.units.draw_polyline(line, Color(0.10, 0.07, 0.05, 0.8), 1.7, true)
	f.units.draw_polyline(line, Color(0.72, 0.58, 0.38), 0.9, true)


## What a status looks like on an enemy.
func mark(name: String, at: Vector2, size: float) -> void:
	var piece := Art.prop("mark:" + name)
	f.stand(f.units, piece, int(f.now * Field.FPS + at.x) % int(piece.frames), at, size)


## One of the Restless Dead: a pale one of its kind, that fades as its time runs out.
func grave(r: Dictionary) -> Vector2:
	return Road.of(s.realm).at(int(r.path), r.y, lane(r.x))


func draw_risen(r: Dictionary) -> void:
	var piece: Dictionary = Art.foe(r.like, s.realm)
	var step := int(f.now * 24.0 + r.id * 5.0)
	if piece.has("clips"):
		piece = piece.clips["w0"]
		if not Art.tex_soon(piece.file): return
	var frame := int(step % 24 * piece.get("frames", 24.0) / 24.0)
	f.stand(f.units, piece, frame, grave(r), scale_of(r.like), Color(0.65, 1.5, 1.6, 0.8 * clampf(r.until - s.t, 0.0, 1.0)))


## Health bars and the signs of what is on them, in screen pixels. A boss has its bar at its feet as long as it is in the wilds.
func draw_over() -> void:
	for e in standing():
		var m = seen.get(e.id)
		if m and Lane.big(e) and wild(e) and not hidden(m): f.bar(f.px(m.at + Vector2(0, 7)), 190.0, 13.0, health(e), Look.CORAL)
		if m == null or hidden(m) or Lane.big(e) or Lane.under(s, e) and (m.on.lies or not Omens.down(s, e)): continue
		f.drift = m.way
		var tall: float = Art.foe(e, s.realm).tall * scale_of(e)
		var at := f.px(m.at - Vector2(0, tall + 3.0))
		var wide := 92.0 if e.get("elite") else 62.0
		if health(e) < 1.0: f.bar(at, wide, 9.0, health(e), Look.GOLD if e.get("elite") else Look.CORAL)
		var pips := []
		for st in Words.STATUS:
			if m.on.get(st): pips.append(st)
		if pips:
			var goes := f.goes(Color.WHITE)
			for i in pips.size():
				var box := Rect2(at + Vector2((i - pips.size() * 0.5) * 30.0, -38), Vector2(28, 28))
				f.over.draw_texture_rect(Art.icon(pips[i]), box, false, goes)
	f.drift = Vector2.ZERO
