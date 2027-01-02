class_name Field
extends Control
## The battlefield: draws the siege and turns touches into places on the map. It never changes the siege itself.
## The world is drawn in art units (the turrets' part of the map is 260 x 353 of them); text and bars are drawn on top in screen pixels, so they stay sharp.
## This file has the map, its places and the order of drawing. What stands or happens on it is in its parts, the field_*.gd files.

signal boss_fell(at: Vector2)  ## where on the screen
signal slid  ## the map moved under the finger (_closes)

const MAP := Vector2(260, 353)
const LAND := Rect2(-73, -195, 406, 548)  ## the whole picture, with the wilds above and ground on both sides
const SEEN := Rect2(-48.5, -163, 357, 516)  ## as much of it as is always on the screen: the wilds are the top third
const TILT := deg_to_rad(50.0)  ## the camera looks down at this angle
const FPS := 24.0
const WALL := 306.0  ## how far down the maps their walls begin
const CROWD := 14.0  ## how far before the wall enemies begin to spread out along it
const CALL := 86.0  ## where on the road the siege is called: so much of it is still to walk there
const AIM := Color("8fe0ff")
const HELD := 0.75  ## how much nearer the pad under a held card counts, so that the card does not flicker between two
const OFTEN := 1.0 / 31.0  ## seconds between two times that what stands on the map is drawn; in between it only moves on (passes)
const CLOSE_S := 0.2  ## seconds the map takes to come closer, and to go back
const FLICK := 0.5  ## seconds; a drag shorter than this is aimed at the map as it was before it came closer
const HEDGE := 44  ## the picture of Hedge Laying in which it is full-grown

var s: Dictionary:
	set(v):
		s = v
		for part in [foes, shots, pads, hero, effects, bursts, wall, epics, bosses, bosses.others]: part.s = v
var close := 0.0  ## how far the map has come closer, 0 to 1 (_closes)
var _dragged := 0.0  ## seconds since a card for a pad was taken
var left := 0.0  ## where the turrets' part starts, in screen pixels
var top := 0.0
var _room := Vector2.ZERO  ## what place() was told
var k := 1.0  ## screen pixels per art unit
var sill := INF  ## the signs of buildings stay above this
var aim: Dictionary = {}  ## the card being dragged: name, pad, at (screen pixels)
var pad_aim := {}  ## the pad card being dragged: kind, site (-1 for none), ok (it can be paid), at (screen pixels), only (the other places are hidden)
var picked := -1  ## a tapped pad shows its reach
var loose := Vector2.INF  ## where an Equip was let go that finds its own turret
var focus: Array = []  ## pads a Fuse card can take
var running := true
var hush := false  ## a banner is being read: the map says nothing itself
var chosen := false  ## the hero is selected
var now := 0.0  ## battle time
var pace := 1.0  ## how many times faster than the clock on the wall the battle runs
var covered := false  ## a page lies over the map: it stands still
var drift := Vector2.ZERO  ## how fast that walks which is drawn now, in art units a second
var _dt := 0.0  ## battle time and seconds since all was drawn
var _real := 0.0
var _tide := 0.0  ## the clock of the sea

var foes := FieldFoes.new(self)
var shots := FieldShots.new(self)
var pads := FieldPads.new(self)
var hero := FieldHero.new(self)
var effects := FieldEffects.new(self)
var bursts := FieldBursts.new(self)
var wall := FieldWall.new(self)
var epics := FieldEpics.new(self)
var bosses := FieldBosses.new(self)

var under := Node2D.new()  ## what lies flat on the ground
var units := Node2D.new()  ## what stands on it, the furthest first
var air := Node2D.new()
var drops := Drops.new()
var over := Control.new()  ## words and bars, in screen pixels
var _world := Node2D.new()
var _ground := Sprite2D.new()
var _sea: ShaderMaterial  ## moves the water of realm 1's map
var _high: Image  ## how high the ground is at each point of the map
var _hedge := Vector2(-1, 0)  ## your hedge, and since when it grows
static var _light: GradientTexture2D


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	_ground.centered = false
	_sea = ShaderMaterial.new()
	_sea.shader = load("res://play/sea.gdshader")
	_sea.set_shader_parameter("mask", Art.tex("mask.webp"))
	_sea.set_shader_parameter("noise", Art.tex("noise.png"))
	for n in [_ground, bosses.sea, under, units, bosses.mist, air, epics.shine, drops]: _world.add_child(n)
	over.mouse_filter = MOUSE_FILTER_IGNORE
	over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(over)
	var hide := ShaderMaterial.new()
	hide.shader = load("res://play/ground.gdshader")
	under.material = hide
	units.material = hide
	over.material = ShaderMaterial.new()
	over.material.shader = load("res://play/drift.gdshader")
	under.draw.connect(_draw_floor)
	units.draw.connect(_draw_units)
	air.draw.connect(_draw_air)
	over.draw.connect(_draw_over)


## Fits the map above `foot`. It fills the width, unless the screen is too short for that. Its top lies under the signs at the top of the
## screen; come closer, it keeps `head` free above it.
func place(head: float, foot: float) -> void:
	_room = Vector2(head, foot)
	var wide := get_parent_control().size.x
	var part := smoothstep(0.0, 1.0, close)
	var seen := Rect2(SEEN.position.lerp(Vector2.ZERO, part), SEEN.size.lerp(MAP, part))
	var high := seen.size.y + 0.7  # so much of it must be above the dock
	k = minf(wide / seen.size.x, (foot - head * part) / high)
	left = (wide - seen.size.x * k) * 0.5 - seen.position.x * k
	top = foot - 0.7 * k - MAP.y * k
	sill = foot - ComingRow.HIGH - 24.0
	_world.scale = Vector2.ONE * k
	FieldFoes.more = lerpf(FieldFoes.FAR, 1.0, part)


## The whole map is drawn small, too small to hit the right one of two places for a building. While a card that goes onto a pad, or a
## pad itself, is dragged, the turrets' part comes closer and fills the screen.
func _closes(real: float) -> void:
	var to := _nearer()
	_dragged = _dragged + real if to else 0.0
	if close == to: return
	close = to if Prefs.v.calm else move_toward(close, to, real / CLOSE_S)
	place(_room.x, _room.y)
	slid.emit()


func _nearer() -> float:
	return 1.0 if pad_aim or aim and Fx.target_kind(aim.name, aim.get("card", {})) != "none" else 0.0


## A finger that flicks a card onto the map aims at what it saw when it took the card. Call it before looking where such a card fell;
## true if the map went back to that.
func flicked() -> bool:
	if close == 0.0 or _dragged > FLICK: return false
	close = 0.0
	place(_room.x, _room.y)
	return true


func start(siege: Dictionary) -> void:
	s = siege
	close = 0.0
	place(_room.x, _room.y)
	_ground.texture = Art.tex("realm%d/map.webp" % (int(s.realm) + 1))
	_ground.position = LAND.position
	_ground.scale = LAND.size / _ground.texture.get_size()
	for m in [_sea, units.material, bosses.sea.material, bosses.mist.material]:
		m.set_shader_parameter("from", LAND.position)
		m.set_shader_parameter("land", LAND.size)
	for n in [bosses.sea, bosses.mist]:
		n.position = LAND.position
		n.size = LAND.size
	_ground.material = _sea if s.realm == 0.0 else null
	Art.hero_soon(s.heroId)
	Art.forget_foes(s.realm)
	var high := Art.tex("realm%d/height.png" % (int(s.realm) + 1))
	_high = high.get_image()
	units.material.set_shader_parameter("height", high)
	units.material.set_shader_parameter("ends", Vector2(Road.HEIGHT[0], Road.HEIGHT[1]))
	loose = Vector2.INF
	_dt = 0.0
	_real = OFTEN
	for part in [foes, shots, pads, hero, effects, bursts, wall, epics, bosses, bosses.others]: part.start()


# ---------------- places ----------------
func px(at: Vector2) -> Vector2:
	return at * k + Vector2(left, top)


func pad_art(i: int) -> Vector2:
	var on = J.nn(s.slots[i], s.back[i])
	if on != null and on.get("at") != null: return pads.strolls.get(on.uid, Road.art(on.at))  # it walks (Walkers)
	return site_art(int(s.padIds[i]))


func site_art(site: int) -> Vector2:
	var its: Dictionary = RealmMap.map_of(s.realm).sites[site]
	return Road.art(its.pt)


func by_wall(at: Vector2, id := 0) -> Vector2:
	var past := at.y - WALL + CROWD
	if past <= 0.0: return at
	return Vector2(at.x, minf(at.y, WALL)) + Vector2(((id * 7) % 5 - 2) * 4.0, -((id * 3) % 5) * 5.0) * minf(1.0, past / CROWD)


func on_hero(at: Vector2) -> bool:
	return Heroes.here(s) and Rect2(px(hero.place()) - Vector2(75, 190), Vector2(150, 230)).has_point(at)


## Where on a road a finger points: on the road itself, or at a turret or Trap beside it.
func way_near(at: Vector2) -> Dictionary:
	var pad := pad_near(at)
	if pad >= 0: at = pad_px(pad)
	var best := {}
	var far := 130.0 if pad >= 0 else 75.0
	for path in RealmMap.map_of(s.realm).paths.size():
		for l in range(2, int(RealmMap.top(RealmMap.map_of(s.realm), path)) + 1):
			var d := px(Road.of(s.realm).at(path, l)).distance_to(at)
			if d < far - (0.0 if path == int(Heroes.way(s)) else 1.0):
				far = d
				best = { "path": float(path), "at": float(l) }
	return best


## A place in the rules as the map shows it.
func placed(p: Dictionary) -> Vector2:
	return Road.art(p)


func pad_px(i: int) -> Vector2:
	return px(pad_art(i))


## A touch as a place on the rules' map, or null when it is off the map.
func spot(at: Vector2) -> Variant:
	var a := (at - Vector2(left, top)) / k
	if a.y > MAP.y - 8.0 or not LAND.has_point(a): return null
	return { "x": (a.x / 260.0 - 0.045) / 0.91, "y": 100.0 * (1.0 - (a.y - 10.6667) / 368.6667) }


## The pad nearest to the finger that takes this card, or -1. The one it is over (`held`) lets go later than others catch it.
func target(at: Vector2, c: Dictionary, held := {}) -> Dictionary:
	var name: String = c.name
	var kind := Fx.target_kind(name, c)
	var out := { "pad": -1 }
	var best := 46.0 * k * 0.72
	for i in s.slots.size():
		if not (Board.equip_fits(s, name, i, c) if kind == "turret" else kind != "none" and Lane.fits(s, name, i)): continue
		var d := pad_px(i).distance_to(at) * (HELD if held and held.pad == i else 1.0)
		if d < best:
			best = d
			out.pad = i
	return out


## The place for a pad nearest to the finger, or -1. `was`: the one it was over last, which lets go late.
func free_site(at: Vector2, was := -1.0, sites := Pads.open(s)) -> float:
	var best := 60.0 * k
	var out := -1.0
	for site in sites:
		var d := px(site_art(int(site))).distance_to(at) * (HELD if was == site else 1.0)
		if d < best:
			best = d
			out = site
	return out


func pad_near(at: Vector2) -> int:
	var best := 40.0 * k * 0.7
	var out := -1
	for i in s.slots.size():
		var d := (pad_px(i) - Vector2(0, 10 * k)).distance_to(at)
		if d < best:
			best = d
			out = i
	return out


## Where the player taps to call the siege: on the road, near where enemies come from.
func call_px() -> Vector2:
	return px(Road.of(s.realm).at(0, CALL))


func on_call(at: Vector2) -> bool:
	return not s.begun and Rect2(call_px() - Vector2(130, 100), Vector2(260 + 250, 200)).has_point(at)


## The rules settle a blow at once; here it takes its time. What came of a blow that is still on its way ("by", Hurt.lands) goes
## along with it and happens when it gets there. Who was killed stands and walks until everything on its way to them has landed.
func eat(ev: Dictionary) -> void:
	var m = foes.seen.get(ev.get("id"))
	if ev.e == "kill" and m:
		m.kill = ev
		return
	var x := shots.carrier(ev)
	if x.is_empty(): return effects.happen(ev)
	if ev.e == "hit" and m: m.owed += ev.get("all", ev.dmg)
	x.cargo.append(ev)


func boss_falls(at: Vector2) -> void:
	boss_fell.emit(px(at))


## A radius in the rules' units as an ellipse on the map.
func reach(r: float) -> Vector2:
	return Vector2(r * 260.0 * 0.91 / 60.0, r * 3.6867)


## One picture. What flies moves in each of them. What stands or walks is worked out and drawn 30 times a second, which is most of the work;
## in between the walkers only go on the way they went. While the battle holds and nothing happens, the map is left as it is.
## `dt` is battle time (0 while the battle holds), `real` is the clock on the wall.
func passes(dt: float, real: float) -> void:
	if s.is_empty(): return
	_closes(real)
	_dt += dt
	_real += real
	if covered and not is_visible_in_tree(): return
	var often := OFTEN
	if not running and not lively(): often = 0.5 if covered else 0.1
	if _real >= often or dt + real > 0.0 and _jumps():
		dt = _dt if often > OFTEN else dt
		real = _real if often > OFTEN else real
		return _all(_dt, dt, real)
	if often > OFTEN: return
	_moves(dt, real)
	air.queue_redraw()
	_since(_dt)


## Everything at once.
func tick(dt: float, real: float) -> void:
	if s.is_empty(): return
	_dt = dt
	_real = real
	_all(dt, dt, real)


## `whole` is the battle time since what walks was last worked out, `dt` and `real` the time since the last picture.
func _all(whole: float, dt: float, real: float) -> void:
	if dt > 0.0: pace = dt / maxf(real, 0.001)
	now += dt
	foes.tick(whole)
	if whole > 0.0: pads.aim(whole)
	hero.tick(whole)
	_moves(dt, real, false)
	bosses.tick(whole)
	pads.count(whole)
	if not covered:
		_tide += _real
		if s.realm == 0.0: _sea.set_shader_parameter("t", _tide)
	for n in [under, units, air, over]: n.queue_redraw()
	_dt = 0.0
	_real = 0.0
	_since(0.0)


## What flies, falls or fades.
func _moves(dt: float, real: float, clock := true) -> void:
	if clock: now += dt
	_world.position = effects.quake(real) + Vector2(left, top)
	pads.settle(real)
	shots.tick(dt, real)
	foes.fall()
	effects.tick(dt, real)
	bursts.tick(real)
	wall.tick(real)
	epics.tick(real)
	drops.tick(dt if running else real)


func _since(dt: float) -> void:
	units.material.set_shader_parameter("since", dt)
	over.material.set_shader_parameter("since", dt)
	over.material.set_shader_parameter("k", k)


## Something is seen that a 30th of a second is too long for: it is thrown, lands, swaps places or follows the finger.
func _jumps() -> bool:
	return not aim.is_empty() or not pad_aim.is_empty() or close != _nearer() or not pads.fresh.is_empty() or not pads.moves.is_empty() \
		or not epics.list.is_empty() \
		or not bosses.flying.is_empty() or foes.seen.values().any(func(m): return not m.push.is_empty())


## Does anything happen that also goes on while the battle holds?
func lively() -> bool:
	return not effects.marks.is_empty() or not bursts.list.is_empty() or drops.any() or effects.shakes() or wall.falls() or _jumps() \
		or shots.list.any(func(x): return x.has("real") and x.real)


## Is anything on its way over the map?
func moving() -> bool:
	return lively() or running and (not foes.seen.is_empty() or not shots.list.is_empty() or hero.moves())


# ---------------- directions ----------------
## The direction along `v` on the map in eighths of a full turn, clockwise from down the screen, for the rows of a turret's sheet: those
## are even steps on the screen.
static func facing(v: Vector2) -> float:
	return fposmod(atan2(-v.x, v.y) / (PI / 4.0), 8.0)


## The same for heroes, whose rows are even steps on the ground.
static func toward(v: Vector2) -> float:
	return fposmod(-angle(v) / (PI / 4.0), 8.0)


## Where a shot leaves, from the foot: `sheet` has one place for each of its rows, measured upwards.
static func muzzle(sheet: Dictionary, turn: float) -> Vector2:
	var n: int = sheet.muzzle.size()
	var at: Array = sheet.muzzle[roundi(turn * n / 8.0) % n]
	return Vector2(at[0], -at[1])


## The direction along `v` on the ground: 0 is down the screen, minus is left.
static func angle(v: Vector2) -> float:
	return atan2(v.x, v.y / sin(TILT))


## Light around a point, soft towards its edge.
func glow(at: Vector2, r: float, color: Color, on: CanvasItem = air) -> void:
	if _light == null:
		_light = GradientTexture2D.new()
		_light.gradient = Gradient.new()
		_light.gradient.set_color(0, Color.WHITE)
		_light.gradient.set_color(1, Color(1, 1, 1, 0))
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
	on.draw_texture_rect(_light, Rect2(at - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), false, color)


func oval(c: CanvasItem, at: Vector2, r: Vector2, color: Color, width := 0.0, dashed := false) -> void:
	if c == units: color = goes(color, Vector2(drift.x, drift.y * r.x / r.y))
	c.draw_set_transform(at, 0.0, Vector2(1.0, r.y / r.x))
	if width <= 0.0: c.draw_circle(Vector2.ZERO, r.x, color)
	elif dashed:
		var n := maxi(12, int(r.x * 0.9))
		for i in n: c.draw_arc(Vector2.ZERO, r.x, TAU * i / n, TAU * (i + 0.6) / n, 4, color, width, true)
	else: c.draw_arc(Vector2.ZERO, r.x, 0, TAU, 48, color, width, true)
	c.draw_set_transform(Vector2.ZERO)


## A colour that also tells ground.gdshader and drift.gdshader how fast it goes.
func goes(color: Color, by := drift) -> Color:
	if by == Vector2.ZERO: return color
	return Color(color.r, color.g + 8.0 * _step(by.y), color.b + 8.0 * _step(by.x), color.a)


static func _step(v: float) -> float:
	return clampf(roundf(v * 2.0), -511.0, 511.0) + 512.0


## What asks for the player's eye glows and fades by this, from 0.1 to 1.
static func beat() -> float:
	return 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)


func _draw_floor() -> void:
	if px(LAND.position).x > 0.0:  # a short screen: the map's sides fade into the dark
		for edge in [LAND.position.x, LAND.end.x]:
			var inner: float = edge + (14.0 if edge == LAND.position.x else -14.0)
			var clear := Color(Look.INK, 0.0)
			var from := LAND.position.y
			under.draw_polygon(PackedVector2Array([Vector2(edge, from), Vector2(inner, from), Vector2(inner, MAP.y), Vector2(edge, MAP.y)]),
				PackedColorArray([Look.INK, clear, clear, Look.INK]))
	if s.is_empty(): return
	epics.darken()
	var kind := Fx.target_kind(aim.name, aim.get("card", {})) if aim else "none"
	var light := beat()
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: continue
		var at := pad_art(i)
		var its := Pads.kind(s, i)
		var fits: bool = kind == "slot" or (kind == "back" and Lane.fits(s, aim.name, i))
		if fits: oval(under, at, Vector2(18, 12), Color(PadCard.LIGHT[its], 0.22 + 0.2 * light))
		PadCard.glyph(under, its, at, 13.5, Color(PadCard.LIGHT[its], 1.0 if fits else 0.8))
	# flat Traps lie on the road; a working Trap or Monument tints the ground it reaches
	for i in s.back.size():
		if (s.slots[i] != null or s.back[i] != null) and Pads.kind(s, i) != "plain":  # what the ground gives still shows around a building
			oval(under, pad_art(i), Vector2(16.5, 11.2), Color(PadCard.LIGHT[Pads.kind(s, i)], 0.75), 0.9)
		var b = s.back[i]
		if b == null or s.slots[i] != null: continue
		var name := Art.art_name(b.card.name)
		var at := pad_art(i)
		if Art.prop(name).get("flat"): pads.trap(under, name, i, at)
	for p in s.patches: _patch(p)
	for m in effects.marks:
		if m.kind == "spell" and m.piece.get("flat"): effects.cast(under, m)
	if picked >= 0:
		if s.slots[picked] != null or s.back[picked] != null: _range(pad_art(picked), Reach.circle_at(s, picked))
	if aim and aim.pad >= 0:
		_range(pad_art(aim.pad), aimed(func(): return Reach.circle_of(s, aim.name)) * (Pads.HIGH if Pads.kind(s, aim.pad) == "high" else 1.0))
	if pad_aim: _draw_sites()
	if not s.begun and not s.over: _draw_call()
	pads.draw_signs()
	bosses.draw_marks()
	if chosen: hero.draw_ways()
	if Gifts.safe(s): for p in Lane.turrets(s): oval(under, pad_art(p[1]), Vector2(31, 20), Color(Look.GOLD, 0.3 + 0.3 * light))
	for i in focus: oval(under, pad_art(i), Vector2(20, 13), Color(AIM, 0.3 + 0.3 * light))


## Every place a pad can go: gold on the road, white beside it. The nearest one wears the pad.
func _draw_sites() -> void:
	var sites: Array = RealmMap.map_of(s.realm).sites
	for site in pad_aim.get("sites", Pads.open(s)):
		var i := int(site)
		if i == int(pad_aim.site) or pad_aim.has("only"): continue
		oval(under, site_art(i), Vector2(6.4, 4.4), Color(Look.INK, 0.35))
		oval(under, site_art(i), Vector2(6.4, 4.4), Color(Color("ffd873") if sites[i].on else Color.WHITE, 0.8), 1.0)
	if pad_aim.site < 0: return
	var at := site_art(int(pad_aim.site))
	var color: Color = PadCard.LIGHT[pad_aim.kind] if pad_aim.ok else Look.CORAL
	oval(under, at, Vector2(20, 13.6), Color(color, 0.28))
	oval(under, at, Vector2(20, 13.6), color, 1.6)
	PadCard.glyph(under, pad_aim.kind, at, 13.5, color)


## The glowing place on the road that calls the siege.
func _draw_call() -> void:
	var at := Road.of(s.realm).at(0, CALL)
	var light := 0.5 if Prefs.v.calm else beat()
	var ready: bool = s.pads.free == 0.0 and not aim and not pad_aim
	glow(at, 30.0, Color("ff8a3c", (0.75 + 0.25 * light) if ready else 0.5), under)
	for r in [17.0, 13.0]:
		var big: float = r + (2.4 * light if ready else 0.0)
		oval(under, at, Vector2(big, big * 0.7), Color("ffd9b8"), 1.2)
	for y in [-3.4, 1.4]:
		under.draw_polyline(PackedVector2Array([at + Vector2(-4.4, y), at + Vector2(0, y + 3.2), at + Vector2(4.4, y)]), Color("ffd9b8"), 1.6, true)


func _range(at: Vector2, r: float) -> void:
	if r <= 0.0: return
	oval(under, at, reach(r), Color(Look.GOLD, 0.10))
	oval(under, at, reach(r), Color(Look.GOLD, 0.85), 0.8, true)


## Thorns that grew where a Seeded enemy died: tufts over a circle of road, more of them as they grow.
func _patch(p: Dictionary) -> void:
	var piece := Art.prop("mark:patch")
	var r := reach(Num.N.patchR)
	var n := mini(16, 7 + int(p.grow) * 2)
	var tufts := []
	for i in n:
		var at := Road.art(p) + Vector2.from_angle(i * 2.399963 + fmod(absf(p.uid), 7.0)) * r * 0.88 * sqrt((i + 0.5) / n)
		if _off_road(at) < 17.0: tufts.append([at, i])
	tufts.sort_custom(func(a, b): return a[0].y < b[0].y)
	for t in tufts: stand(under, piece, (int(now * FPS) + t[1] * 5) % int(piece.frames), t[0], 0.8)


## How high the ground is where something stands, in art units: the lowest place under its feet.
func ground(at: Vector2) -> float:
	var low := 1.0
	for off in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 3), Vector2(0, -3)]:
		var p: Vector2 = ((at + off - LAND.position) / LAND.size * Vector2(_high.get_size())).clamp(Vector2.ZERO, Vector2(_high.get_size() - Vector2i.ONE))
		low = minf(low, _high.get_pixel(int(p.x), int(p.y)).r)
	return lerpf(Road.HEIGHT[0], Road.HEIGHT[1], low)


## Draws a picture with its foot on `at`, without the parts that something on the map stands in front of: a road's near bank, a rock, a
## tree, the wall. Everything on the map is drawn with this. What lies flat (on `under`) is hidden only by what rises above it.
func stand(c: CanvasItem, piece: Dictionary, i: int, at: Vector2, k_ := 1.0, tint := Color.WHITE, thrown := Vector2.ZERO) -> void:
	if c != air:  # ground.gdshader takes where the foot is and how high out of the tint again
		tint.r += 8.0 * (1.0 + (0.0 if c == under else roundf(at.y)))
		tint.g += 8.0 * roundf((ground(at) + 50.0) * 4.0)
		if drift != Vector2.ZERO and c == units:
			tint.b += 8.0 * _step(drift.x)
			tint.a += 8.0 * _step(drift.y)
	Art.draw_on(c, piece, i, at, k_, tint, thrown)


func _draw_units() -> void:
	if s.is_empty(): return
	var all: Array = []
	for i in s.slots.size():
		var at := pads.where(i)
		if s.slots[i] != null and bosses.flying.has(i): continue
		if s.slots[i] != null: all.append([at.y + 4.0, pads.draw.bind(i, at)])
		elif s.back[i] != null and Fx.trap_on(s.back[i]): all.append([at.y + 2.0, pads.draw_fort.bind(i, at)])
	for e in foes.standing():
		var m = foes.seen.get(e.id)
		if m and not foes.hidden(m): all.append([m.at.y, foes.draw.bind(e, m)])
	all.append_array(_on_the_road())
	for r in s.get("undead", []): all.append([foes.grave(r).y, foes.draw_risen.bind(r)])
	for m in effects.marks: if m.get("low"): all.append([m.at.y, effects.cast.bind(units, m)])  # where a shot lands: behind what stands in front of it
	if s.hero.get("clock"):
		var at := hero.clock_place()
		all.append([at.y, hero.draw_clock.bind(at)])
	if (Heroes.here(s) and not hero.flies()) or s.hero.get("fell"):
		var at: Vector2 = hero.state.at if hero.state.at != Vector2.INF else hero.place()
		all.append([maxf(at.y, hero.state.before), hero.draw.bind(at)])
	all.sort_custom(func(a, b): return a[0] < b[0])
	for a in all: a[1].call()


## Hedges, fuses and fires: how far down each one is, and what draws it.
func _on_the_road() -> Array:
	var all := []
	if s.ownHedge:
		if _hedge.x != s.ownHedge.uid: _hedge = Vector2(s.ownHedge.uid, now)
		var piece := Art.prop("spell:Hedge Laying")
		for on in range(RealmMap.map_of(s.realm).paths.size()).map(_run.bind(s.ownHedge.y)):
			all.append([on[0].y, stand.bind(units, piece, mini(HEDGE, int((now - _hedge.y) * FPS)), on[0], 0.6)])
	else: _hedge.x = -1.0
	for b in s.blocks:  # Falling Masonry
		var block: Dictionary = Art.prop("Stone Wall").clips
		for path in b.ys:
			var on := _run(int(path), b.ys[path])
			all.append([on[0].y, stand.bind(units, block["i" + on[1]], 0, on[0], 0.8, Color(1, 1, 1) if b.hp > b.max * 0.4 else Color(0.75, 0.72, 0.7))])
	for h in s.hedges:  # the Hayward's: large, before the turret that stands there, and never cut off by a bridge
		var clips: Dictionary = Art.prop("Thorn Hedge").clips
		for on in across(h.y): all.append([on[0].y + 9.0, Art.draw_on.bind(units, clips["i" + on[1]], int(now * FPS) % 24, on[0] + Vector2(0, 7), 1.5,
			Color(1.7, 1.9, 1.4))])
	for h in HeroFights.hedges(s):
		var at := Road.of(s.realm).at(int(h.path), h.at)
		var by := Road.of(s.realm).at(int(h.path), h.at - 1.0, 0.0) - Road.of(s.realm).at(int(h.path), h.at + 1.0, 0.0)
		all.append([at.y, stand.bind(units, Art.prop("Thorn Hedge").clips["i" + bend(by)], int(now * FPS) % 24, at, minf(1.15, 0.7 + 0.05 * h.grow))])
	var fuse := Art.prop("spell:Long Fuse")
	for c in s.hero.get("charges", []):
		var at := Road.of(s.realm).at(int(c.path), c.at)
		all.append([at.y, stand.bind(units, fuse, (int(now * 6.0) + int(c.at)) % 3, at, 0.55)])
	for x in s.matches:
		var at := placed(x)
		all.append([at.y, stand.bind(units, fuse, int(now * 6.0) % 3, at)])
	var fire := Art.prop("spell:Burn Line")
	for flame in s.fires:
		for on in across(flame.y): all.append([on[0].y, stand.bind(units, fire, int(now * FPS) % int(fire.frames), on[0])])
	return all


## How far a point is from the middle of the nearest road.
func _off_road(at: Vector2) -> float:
	var best := INF
	for path in RealmMap.map_of(s.realm).paths:
		for i in path.size() - 1: best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Road.art(path[i]), Road.art(path[i + 1]))))
	return best


## Which way the road runs at a building place: "" towards you, "1" to the left, "2" to the right.
func way(site: int) -> String:
	var stops: Array = RealmMap.pad_stops(RealmMap.map_of(s.realm))[site]
	return _run(int(stops[0].path), stops[0].at)[1] if stops else ""


## Where a road is with this much of it left, and which way it runs there.
func _run(path: int, far: float) -> Array:
	var road := Road.of(s.realm)
	return [road.at(path, far), bend(road.at(path, maxf(0.0, far - 2.0)) - road.at(path, far + 2.0))]


static func bend(run: Vector2) -> String:
	run = run.normalized()
	return "2" if run.x > 0.45 else "1" if run.x < -0.45 else ""


## Where a line across the map at height `y` of the rules meets each road, and which way the road runs there.
func across(y: float) -> Array:
	var out := []
	for path in RealmMap.map_of(s.realm).paths:
		for i in path.size() - 1:
			if path[i].y < y or path[i + 1].y >= y: continue
			var x: float = lerpf(path[i].x, path[i + 1].x, (path[i].y - y) / (path[i].y - path[i + 1].y))
			out.append([placed({ "x": x, "y": y }), bend(Road.art(path[i + 1]) - Road.art(path[i]))])
	return out


## Something with no picture of its own on the map: its card's picture on a bronze disc.
func token(name: String, at: Vector2) -> void:
	oval(units, at, Vector2(15, 10), Look.INK)
	units.draw_texture_rect(Art.card(name), Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), false)
	units.draw_rect(Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), Look.BRONZE, false, 1.0)


## The column of a sheet at a frame of its motion: `frames` says when each one begins.
static func column(sheet: Dictionary, frame: float) -> int:
	frame = fmod(frame, sheet.length)
	var c := 0
	while c + 1 < sheet.frames.size() and frame >= sheet.frames[c + 1]: c += 1
	return c


func _draw_air() -> void:
	if s.is_empty(): return
	hero.draw_wisp()
	effects.draw_rains()
	bosses.draw()
	shots.draw()
	wall.draw()
	bursts.draw()
	epics.draw()
	effects.draw()
	if aim and Fx.target_kind(aim.name, aim.get("card", {})) == "none": _draw_aim()


## A number of the very card that is being dragged.
func aimed(what: Callable) -> Variant:
	return Imbue.read(aim.get("card", {}), what)


func _draw_aim() -> void:
	var at = spot(aim.at)
	if at == null: return
	var hit: Array = []
	var kind: String = aimed(func(): return Aim.spell_aim(s, aim.name))
	match kind:
		"area":
			var r: float = aimed(func(): return Aim.aim_radius(s, aim.name))
			oval(air, placed(at), reach(r), Color(AIM, 0.14))
			oval(air, placed(at), reach(r), AIM, 0.9, true)
			hit = Lane.in_area(s, at, r)
		"enemy":
			var e = Lane.enemy_at(s, at)
			if e: hit = [e]
		_:
			var pad := Aim.building(s, aim.name, at)
			if pad >= 0.0: oval(air, pad_art(int(pad)), Vector2(23, 15), AIM, 1.6, true)
			else: air.draw_rect(SEEN.grow_individual(-2, -2, -2, -21), Color(AIM, 0.55), false, 1.6)
	aim.count = hit.size() if kind != "map" else mini(1, Lane.live(s).size()) if Runes.has(aim.get("card", {}), "Sagitta") else Lane.live(s).size()
	for e in hit:
		var m = foes.seen.get(e.id)
		if m: oval(air, m.at, Vector2(12, 7.4), AIM, 1.0)


## Bars, numbers and words, in screen pixels.
func _draw_over() -> void:
	if s.is_empty(): return
	foes.draw_over()
	for i in s.slots.size(): pads.draw_over(i)
	for i in Omens.marked(s): pads.swaps(pad_px(i) - Vector2(0, bob()))
	for i in pads.ups(): if aim.pad != i: arrow(pad_px(i) - Vector2(0, bob()), Look.GREEN)
	if Heroes.here(s) and not hero.flies() and s.hero.hp < s.hero.max:
		var high := 36.0 * (Omens.TALL if Omens.on(s, "star") else 1.0)
		bar(px(hero.place() - Vector2(0, high)), 84.0, 11.0, s.hero.hp / s.hero.max, Look.GOLD)
	if pad_aim.has("only"): for i in focus: _bin(pad_px(i) - Vector2(0, bob()))
	effects.draw_words()
	if not s.begun and not s.over: _call_words()
	if pad_aim and pad_aim.site >= 0:
		var its: Dictionary = RealmMap.map_of(s.realm).sites[int(pad_aim.site)]
		var at := px(site_art(int(pad_aim.site)))
		var words: String = Pads.KIND[pad_aim.kind].name + (", on the road" if its.on else "")
		var wide := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x * 0.5 + 24.0
		var y := at.y + (-100.0 if at.y > top + 260.0 else 130.0)
		text(Vector2(clampf(at.x, wide, size.x - wide), y), words, 46, Color("fff0b8") if pad_aim.ok else Look.CORAL)
	if aim and aim.get("count", -1) >= 0 and Fx.target_kind(aim.name, aim.get("card", {})) == "none" and spot(aim.at) != null:
		var chip: Array = Words.chips(s, aim.name, -1.0, aim.get("card", {})).filter(func(c): return c.icon == "spell")
		if chip: text(aim.at + Vector2(0, -190), "%s × %d" % [chip[0].t, aim.count], 52, AIM if aim.count else Look.DIM)


## The sign over a building that can be taken down to pay for a pad.
func _bin(at: Vector2) -> void:
	over.draw_circle(at, 34.0, Look.INK, true, -1, true)
	over.draw_arc(at, 34.0, 0, TAU, 40, Look.GOLD, 4.0, true)
	over.draw_texture_rect(Art.icon("trash"), Rect2(at - Vector2(23, 23), Vector2(46, 46)), false)


## What the player can do before the siege, and where it begins.
func _call_words() -> void:
	if aim or pad_aim: return
	if s.pads.free > 0.0 and not hush:
		var mid := Vector2(size.x * 0.5, top + 256.0 * k)  # over the gate, where no pad goes
		text(mid, "Place %s" % Parts.plural(s.pads.free, "free pad"), 76, Color("fff0b8"))
		text(mid + Vector2(0, 60), "Drag the white card onto the map", 46, Look.PAPER)
	var at := call_px()
	var words := "Tap to begin"
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	var side := 1.0 if at.x + 110.0 + w < size.x - 30.0 else -1.0
	var box := Rect2(at.x + 100.0 if side > 0.0 else at.x - 140.0 - w, at.y - 38.0, w + 40.0, 76)
	over.draw_style_box(Look.flat(Color(Look.INK, 0.86), Color.TRANSPARENT, 0, 20), box)
	over.draw_string(Look.bold, box.position + Vector2(20, 54), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46, Color("ffd9b8"))


func bob() -> float:
	return 47 * k + (0.0 if Prefs.v.calm else 9.0 * sin(Time.get_ticks_msec() * 0.006))


## An arrow up: green over what a card levels up, gold over what can evolve.
func arrow(at: Vector2, color: Color) -> void:
	over.draw_circle(at, 37, Look.INK, true, -1.0, true)
	over.draw_circle(at, 32, color, true, -1.0, true)
	for y in [-4.0, 11.0]: over.draw_polyline(PackedVector2Array([at + Vector2(-14, y), at + Vector2(0, y - 13), at + Vector2(14, y)]), Look.INK, 7.0, true)


func bar(at: Vector2, w: float, h: float, part: float, color: Color) -> void:
	var r := Rect2(at - Vector2(w * 0.5, 0), Vector2(w, h))
	var back := Color(0.02, 0.05, 0.08, 0.85)
	color = goes(color)
	over.draw_rect(r.grow(2.5), goes(back))
	r.size.x *= clampf(part, 0.0, 1.0)
	over.draw_rect(r, color)


## Icons with numbers, on one dark strip.
## Gives where the strip begins.
func row(at: Vector2, parts: Array) -> float:
	var w := 14.0
	for p in parts: w += 36.0 + Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0
	var from := at.x - w * 0.5
	var x := from
	over.draw_style_box(Look.flat(Color(0.04, 0.08, 0.12, 0.78), Color.TRANSPARENT, 0, 12), Rect2(x, at.y - 21, w, 42))
	x += 9.0
	for p in parts:
		over.draw_texture_rect(Art.icon(p[0]), Rect2(x, at.y - 16, 32, 32), false)
		x += 36.0
		over.draw_string(Look.bold, Vector2(x, at.y + 11), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, p[2] if p.size() > 2 else Look.PAPER)
		x += Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0
	return from


func text(at: Vector2, words: String, size_: int, color: Color) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var p := Vector2(clampf(at.x - w * 0.5, 16.0, size.x - w - 16.0), at.y)
	over.draw_string_outline(Look.bold, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 10, Color(0.02, 0.05, 0.08, color.a))
	over.draw_string(Look.bold, p, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)
