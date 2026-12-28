class_name FieldHero
extends FieldPart
## The hero on the map: on the road, as a light, and what belongs to them (Wren's falcon, Odile's clockwork).

const KEEP := Vector2(129.5, 342)  ## in the gateway: here a hero heals, as a light
const HIT_FOR := 0.45  ## seconds a hero stands still to hit
const BREATH := 3.2  ## seconds a hero at rest takes to breathe in and out
const DEEP := 0.018  ## and how much taller they get with it
const LOOKS_ON := 2.0  ## seconds a hero still looks to where the last enemy within reach was
const WIND_UP := 3.0  ## pictures of a hero's blow that are seen before it hits

## Where the hero is drawn, how far their legs and their turn are, when they last hit whom and saw an enemy within reach, and how much at
## rest they are.
var state := { "at": Vector2.INF, "hit": -9.0, "foe": -1.0, "walk": 0.0, "step": 0.0, "clip": "w0", "row": 4.0, "want": 4.0,
	"saw": -9.0, "calm": 0.0, "before": -INF, "fell": -9.0 }
var wisp := { "home": false, "from": KEEP, "t": 1.0, "life": 1.0 }  ## the light a worn-out hero turns into, on its way to the fortress or back
var _clock := { "hit": -9.0, "row": 0.0 }  ## Odile's clockwork


func start() -> void:
	state.at = Vector2.INF
	wisp = { "home": false, "from": KEEP, "t": 1.0, "life": 1.0 }


## The hero turns to an enemy and hits: -1 is none in particular.
func hits(foe := -1.0) -> void:
	state.hit = f.now
	state.foe = foe


## Where the hero is: on the same road as the enemies, and around the turrets that stand on it.
func place() -> Vector2:
	var road := Road.of(s.realm)
	var path := int(Heroes.way(s))
	var left := Heroes.at(s)
	var side := 1.4 if road.at(path, left, 1.0).y >= road.at(path, left, -1.0).y else -1.4
	return f.by_wall(road.at(path, left, _past().x * side))


## How far off the middle of the road the hero walks, from 0 to 1, to get past a turret; and the turret's place in the drawing order,
## which the hero comes after, so as not to be hidden by it.
func _past() -> Vector2:
	var path := int(Heroes.way(s))
	var left := Heroes.at(s)
	var out := Vector2(0.0, -INF)
	for i in s.slots.size():
		if s.slots[i] == null: continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]]:
			if stop.path != path or not RealmMap.map_of(s.realm).sites[s.padIds[i]].on: continue
			out.x = maxf(out.x, 1.0 - smoothstep(Heroes.STEP + 2.0, Heroes.STEP + 10.0, absf(stop.at - left)))
			if out.x > 0.5: out.y = maxf(out.y, f.pad_art(i).y + 4.1)
	return out


## The place the hero was sent to lights up.
func sent() -> void:
	f.effects.ring(_order_at(), Vector2(16, 10), 0.6, Look.GOLD)


func _order_at() -> Vector2:
	return Road.of(s.realm).at(int(s.hero.order.path), s.hero.order.at)


## The road a selected hero can walk, where they were sent, and the turret they moor.
func draw_ways() -> void:
	var beat := 0.5 + 0.5 * sin(f.now * 5.0)
	for path in RealmMap.map_of(s.realm).paths.size():
		for l in range(4, int(Heroes.LIMIT) + 1, 2): f.oval(f.under, Road.of(s.realm).at(path, l), Vector2(2.4, 1.6),
			Color(Look.GOLD, 0.55 + 0.35 * sin(f.now * 4.0 - l * 0.5)))
	if Heroes.here(s): f.oval(f.under, place(), Vector2(15, 9.5), Color(Look.GOLD, 0.95), 1.4)
	if s.hero.get("order"): f.oval(f.under, _order_at(), Vector2(8, 5), Color(Look.GOLD, 0.6 + 0.4 * beat), 1.6)
	var moor := HeroFights.moored(s)
	if moor >= 0: f.oval(f.under, f.pad_art(moor), Vector2(22, 14.5), Color(Field.AIM, 0.6 + 0.4 * beat), 1.4, true)


## Odile's clockwork shoots.
func clock_fires(ev: Dictionary, to: Vector2) -> void:
	if not s.hero.get("clock"): return
	_clock = { "hit": f.now, "row": Field.toward(to - clock_place()) }
	var from := clock_place() - Vector2(0, 17)
	Sound.play("arrow")
	f.shots.launch(ev, { "kind": "bolt", "from": from, "to": to, "life": FieldShots.flight_time(from, to, Arms.SHOT.bolt.pace), "pace": Arms.SHOT.bolt.pace })
	f.effects.flash(from, 5.5, 0.18, Look.GOLD)


## Odile sets it down on the road, a step nearer to the gate, where the turret and Odile don't hide it.
func clock_place() -> Vector2:
	return Road.of(s.realm).at(int(s.hero.clock.path), maxf(0.0, s.hero.clock.at - 5.0))


## Where Wren's falcon sits, and how long it flies to a place.
func glove() -> Vector2:
	return (state.at if state.at != Vector2.INF else place()) - Vector2(0, 26)


func flight(to: Vector2) -> float:
	return clampf(glove().distance_to(to) / Arms.SHOT.falcon.pace, 0.16, 0.5)


func tick(dt: float) -> void:
	_glide(dt)
	if Heroes.here(s): _walk(dt)
	elif not s.hero.get("fell"): state.at = Vector2.INF


## A worn-out hero turns into a light that flies to the fortress, and later back.
func _glide(dt: float) -> void:
	wisp.t = minf(wisp.life, wisp.t + dt)
	var away: bool = not Heroes.healing(s).is_empty()
	if away != wisp.home:
		var from: Vector2 = KEEP if not away or state.at == Vector2.INF else state.at - Vector2(0, 14)
		wisp = { "home": away, "from": from, "t": 0.0, "life": clampf(from.distance_to(KEEP if away else place()) / 170.0, 0.45, 1.5) }
		f.effects.flash(from if away else KEEP, 15.0, 0.35, Look.GOLD)
		f.effects.ring(from if away else KEEP, Vector2(20, 13), 0.5, Look.GOLD)


## Where the hero looks, and which motion they are in: at the enemy they hit, else where they walk, else at an enemy
## within reach, else up the road.
func _walk(dt: float) -> void:
	var to := place()
	state.before = _past().y
	if state.at == Vector2.INF or state.at.distance_to(to) > 60.0: state.at = to
	var was: Vector2 = state.at
	state.at = was.lerp(to, 1.0 - exp(-dt * 14.0))
	if dt <= 0.0: return
	var by: Vector2 = state.at - was
	var pace: float = by.length() / dt
	state.walk = move_toward(state.walk, 1.0 if pace > 3.0 else 0.0, dt * 8.0)
	var piece := figure(s.heroId)
	state.step += Vector2(by.x, by.y / sin(Field.TILT)).length() / piece.get("turn", {}).get("w", {}).get("v", piece.pace) * Field.FPS
	var fast := 14.0
	var look := Vector2.ZERO
	if f.now - state.hit < HIT_FOR and f.foes.seen.has(state.foe): look = _to_foe()
	elif pace > 3.0: look = by
	elif state.walk <= 0.0:
		if _in_reach(): look = _to_foe()
		elif f.now - state.saw > LOOKS_ON:
			look = _up_the_road()
			fast = 6.0
	if look != Vector2.ZERO: state.want = Field.toward(look)
	var off := fposmod(state.want - state.row + 4.0, 8.0) - 4.0
	state.row = fposmod(state.row + clampf(off * (1.0 - exp(-dt * fast)), -dt * fast, dt * fast), 8.0)
	state.calm = move_toward(state.calm, 1.0 if state.walk <= 0.0 and f.now - state.hit > 1.0 else 0.0, dt * 2.0)
	if pace > 3.0: state.clip = "w0" if absf(by.x) < absf(by.y) * 0.75 else "w1" if by.x < 0.0 else "w2"


func flies() -> bool:
	return wisp.t < wisp.life


## Where the light is, a share of its flight on: in an arc, slower at both ends.
func _wisp_at(part: float) -> Vector2:
	var to: Vector2 = KEEP if wisp.home else place() - Vector2(0, 14)
	return wisp.from.lerp(to, smoothstep(0.0, 1.0, part)) - Vector2(0, sin(part * PI) * (10.0 + wisp.from.distance_to(to) * 0.16))


func draw_wisp() -> void:
	if not s.hero.on or not (wisp.home or flies()): return
	var part: float = wisp.t / wisp.life
	if flies():
		for i in range(9, 0, -1): f.glow(_wisp_at(maxf(0.0, part - i * 0.028)), 8.5 - i * 0.7, Color(Look.GOLD, 0.42 - i * 0.04))
	var at := _wisp_at(part) + (Vector2.ZERO if flies() or Prefs.v.calm else Vector2(sin(f.now * 1.3) * 2.2, sin(f.now * 2.1) * 1.6))
	var beat := 1.0 + 0.1 * sin(f.now * 3.0)
	f.glow(at, 17.0 * beat, Color(Look.GOLD, 0.5))
	f.glow(at, 8.0 * beat, Color(1.0, 0.9, 0.62, 0.95))
	f.glow(at, 4.2, Color.WHITE)
	f.glow(at, 3.0, Color.WHITE)


## Over the gate: how far the hero is with healing, and when they are back.
func draw_healing() -> void:
	var how := Heroes.healing(s)
	if not how or flies(): return
	f.bar(f.px(KEEP - Vector2(0, 17)), 168.0, 17.0, how.part, Look.GOLD)
	f.text(f.px(KEEP - Vector2(0, 19.5)), how.left, 38, Look.PAPER)


func _to_foe() -> Vector2:
	state.saw = f.now
	return f.foes.seen[state.foe].at - state.at


## Is there an enemy the hero can hit? They keep their eye (`state.foe`) on the one they have until it is gone, then on the closest.
func _in_reach() -> bool:
	var far := Heroes.reach(s, Heroes.gear(s))
	var near := Lane.live(s).filter(func(e): return f.foes.seen.has(e.id) and Lane.near(s, e, far))
	if near.is_empty(): return false
	if not near.any(func(e): return e.id == state.foe):
		var gap := func(e: Dictionary) -> float: return f.foes.seen[e.id].at.distance_squared_to(state.at)
		state.foe = near.reduce(func(a, b): return b if gap.call(b) < gap.call(a) else a).id
	return true


## Along the road, to where the enemies come from.
func _up_the_road() -> Vector2:
	var road := Road.of(s.realm)
	return road.at(int(Heroes.way(s)), Heroes.at(s) + 4.0) - road.at(int(Heroes.way(s)), Heroes.at(s))


static func figure(id: String) -> Dictionary:
	var own := Art.prop("hero:" + id)
	return own if own else Art.prop("hero:tallow")


func draw(at: Vector2) -> void:
	var big := Omens.TALL if Omens.on(s, "star") else 1.0
	f.oval(f.units, at, Vector2(22, 13) * big, Color(1.0, 0.8, 0.42, 0.13))
	var since: float = f.now - state.hit
	var piece := figure(s.heroId)
	if s.hero.get("fell"):  # Pell, until they get up
		var d = piece.get("turn", {}).get("d")
		if not d: return
		var last := mini(int(d.cols) - 1, Field.column(d, minf(d.length - 1.0, (f.now - state.fell) * Field.FPS)))
		f.stand(f.units, d, roundi(state.row * d.rows / 8.0) % int(d.rows) * int(d.cols) + last, at, big)
		return
	var strikes: bool = since < HIT_FOR or (since < 1.0 and state.walk <= 0.0)
	var motion := "h" if strikes else "w" if state.walk > 0.0 else "i"
	var frame: float = since * Field.FPS if strikes else state.step if motion == "w" else f.now / BREATH * 24.0  # the pictures at rest are one breath
	var sheet = piece.get("turn", {}).get(motion)
	if sheet and strikes: frame += maxf(0.0, sheet.frames[sheet.shot] - WIND_UP)  # the last of the swing; then it hits
	_breathe(at)
	if sheet: f.stand(f.units, sheet, roundi(state.row * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + Field.column(sheet, frame), at, big)
	else: f.stand(f.units, piece.clips[state.clip if motion == "w" else motion], int(frame) % 24, at, big)
	f.units.draw_set_transform(Vector2.ZERO)


## A hero at rest breathes: what is drawn next grows and shrinks a little from the foot up.
func _breathe(at: Vector2) -> void:
	if Prefs.v.calm: return
	var air: float = state.calm * DEEP * sin(f.now / BREATH * TAU)
	var size := Vector2(1.0 - air * 0.4, 1.0 + air)
	f.units.draw_set_transform(at * (Vector2.ONE - size), 0.0, size)


## In flight, seen from the side it flies to.
func draw_falcon(at: Vector2, dir: Vector2) -> void:
	var sheet = Art.prop("hero:bird").get("turn", {}).get("w")
	if not sheet: return
	f.oval(f.air, at + Vector2(0, 26), Vector2(6, 3.4), Color(0, 0, 0, 0.22))
	Art.draw_on(f.air, sheet, roundi(Field.toward(dir) * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + int(f.now * 26.0) % int(sheet.cols), at)


## Odile's clockwork: at the enemy it shot last, and at rest it ticks.
func draw_clock(at: Vector2) -> void:
	var turn: Dictionary = Art.prop("hero:clockwork").get("turn", {})
	if not turn: return
	var since: float = f.now - _clock.hit
	var sheet: Dictionary = turn.h if since < 0.5 else turn.i
	f.stand(f.units, sheet, roundi(_clock.row * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + Field.column(sheet,
		since * Field.FPS if since < 0.5 else f.now * Field.FPS), at)
