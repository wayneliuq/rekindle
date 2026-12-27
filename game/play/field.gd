class_name Field
extends Control
## The battlefield: draws the siege and turns touches into places on the map. It never changes the siege itself.
## The world is drawn in art units (the map is 260 x 353 of them); text and bars are drawn on top in screen pixels, so they stay sharp.

const MAP := Vector2(260, 353)
const SHOWN := 353.7  ## how much of its height must be above the dock
const TILT := deg_to_rad(50.0)  ## the camera looks down at this angle
const FPS := 24.0
const SMALL := 0.74  ## how much of their drawn size the enemies are on the road, so that two or three fit side by side; bosses keep theirs
const WIDE := 1.25  ## the lanes of small enemies reach further to the road's edges
const WALL := 306.0  ## how far down the maps their walls begin
const CROWD := 14.0  ## how far before the wall enemies begin to spread out along it
const MOVED := [{ 13.0: Vector2(178, 92) }, { 5.0: Vector2(103, 283), 8.0: Vector2(157, 283), 9.0: Vector2(71, 318), 10.0: Vector2(189, 318) }, {}, {}]  ## building places that would be inside something on the map: they stand before it, or on top of the wall
const TURN := 2.6  ## how fast an enemy turns, in radians per second
const KEEP := Vector2(129.5, 342)  ## in the gateway: here a hero heals, as a light
const HIT_FOR := 0.45  ## seconds a hero stands still to hit
const GLIDE := 0.9  ## seconds in which two turrets swap places
const GOLD := Color("f1c56c")
const AIM := Color("8fe0ff")
## Where shots leave a turret, from its foot. Turrets that are not listed fire from a bit above their middle.
const MUZZLE := { "Spray Tower": Vector2(-19, -33), "Water Cannon": Vector2(-12, -26), "Archer Loft": Vector2(-8, -30), "Trebuchet": Vector2(0, -52), "The Warwolf": Vector2(0, -52), "The Great Fountain": Vector2(0, -36), "Reef Turret": Vector2(0, -34),
	"Brazier Tower": Vector2(0, -27), "Furnace Mortar": Vector2(-5, -18), "Sunspire": Vector2(0, -34), "Bellows": Vector2(0, -17), "Scorchbolt": Vector2(-20, -9), "Pyre Engine": Vector2(-20, -5),
	"Sun Colossus": Vector2(-18, -35), "Glass Obelisk": Vector2(0, -27), "Arbalest Nest": Vector2(-21, -27), "Siege Mortar": Vector2(-8, -14),
	"Bramble Post": Vector2(0, -28), "Thornback": Vector2(0, -14), "Stone Sling": Vector2(-11, -24), "Harrow Engine": Vector2(-19, -6), "Elder Hedge": Vector2(0, -20), "Rootwork Mortar": Vector2(-6, -16),
	"Windmill Battery": Vector2(-10, -18), "Thistle Spitter": Vector2(-8, -22), "Warden Oak": Vector2(-5, -28),
	"Assay Tower": Vector2(-10, -21), "Winding Engine": Vector2(7, -18), "Donkey Engine": Vector2(7, -10) }
const LAUNCH := { "Spray Tower": "water", "Water Cannon": "water", "The Great Fountain": "water", "Reef Turret": "water", "Lock Keeper": "water", "Tide Bell": "ring", "Furnace Mortar": "slag", "Sun Colossus": "slag", "Glass Obelisk": "glass", "Siege Mortar": "bomb",
	"Scythe Wheel": "blade", "Rootwork Mortar": "acorn", "Warden Oak": "acorn", "Thistle Spitter": "seed",
	"Rime Sprayer": "ice", "Snow Mortar": "snow", "Pick Thrower": "pick", "Assay Tower": "ice", "Winding Engine": "harpoon", "Frost Lance": "ice", "Blast Crew": "bomb", "Motherlode": "ice", "Donkey Engine": "stone" }  ## a ring and a blade have no shot to see
const BACK := 0.2  ## further back than this in one step: something pushed it
const DASH := 3.0  ## the same forwards
const ELEMENT := { "Water": AIM, "Fire": Color("ff9a4a"), "Earth": Color("a8c66c"), "Frost": Color("bfe4ff") }
const SHOT := { "bolt": "shot:arrow", "harpoon": "shot:harpoon", "stone": "shot:boulder", "water": "shot:water", "ember": "shot:fire", "slag": "shot:slag", "bomb": "shot:bomb", "glass": "shot:glass", "thorn": "shot:thorn", "acorn": "shot:acorn", "seed": "shot:seed", "ice": "shot:ice", "snow": "shot:snow", "pick": "shot:pick" }
const BULK := { "bolt": 1.45, "harpoon": 1.2, "stone": 1.25, "water": 1.55, "slag": 1.3, "bomb": 1.5, "glass": 1.35, "acorn": 1.5, "seed": 1.5, "thorn": 1.25, "ember": 1.25, "ice": 1.3, "snow": 1.6, "pick": 1.4 }  ## how much larger than its picture a shot is, so that a phone shows it
const FLASK := { "soak": AIM, "burn": Color("ff7a3a"), "thorns": Color("a8dc6c"), "drag": Color("b9a2e8"), "chill": Color("bfe4ff") }  ## the colour of what is in Linnet's flask
const THROWS := { "dace": "glass" }  ## what a hero throws, where that isn't slag
const HUE := { "water": AIM, "ring": AIM, "ember": Color("ff9a4a"), "slag": Color("ff9a4a"), "bomb": Color("ffc27a"), "glass": Color("ffd9a0"), "thorn": Color("c4e07c"), "acorn": Color("c4e07c"), "seed": Color("c4e07c"), "ice": Color("bfe4ff"), "snow": Color("e2f0fc"), "pick": Color("bfe4ff") }
## How fast each kind of shot flies, in art units a second: part of how a turret feels. The enemy is hit, and dies, when it gets there.
const PACE := { "bolt": 460.0, "harpoon": 380.0, "thorn": 420.0, "glass": 400.0, "ice": 430.0, "water": 330.0, "ember": 300.0, "slag": 270.0, "pick": 260.0, "seed": 280.0, "acorn": 270.0, "stone": 260.0, "bomb": 250.0, "snow": 250.0, "ring": 170.0, "blade": 260.0,
	"card": 260.0, "flask": 230.0, "falcon": 420.0 }
## Turrets whose shots are faster or slower than others of their kind.
const OWN_PACE := { "Ballista": 560.0, "Leviathan Ballista": 520.0, "Scorchbolt": 560.0, "Frost Lance": 560.0, "Spray Tower": 400.0, "Sun Colossus": 230.0, "Motherlode": 340.0 }
const FLIGHT := Vector2(0.07, 0.5)  ## no shot is quicker or slower than this, in seconds
## The picture of a spell in which it comes down on the enemies; the others are there in the 4th.
const LANDS := { "Tidal Volley": 10, "Firebolt": 8, "Snowball": 10, "Flare Rocket": 9, "Ember Count": 8, "Glass Volley": 8, "Rain of Arrows": 8, "Rockfall": 10, "Landslide": 8, "Avalanche": 7, "Thornburst": 7, "Scatter Seed": 12, "Briar Torch": 6, "Breaker": 7, "Slow Match": 0 }
const SPRUNG := 5  ## the picture of a Trap in which it strikes
const WIND_UP := 3.0  ## pictures of a hero's blow that are seen before it hits
const KICK := 0.2  ## seconds in which a gun jumps back from its shot
const HIT := { "water": "hit:water", "stone": "hit:stone", "ember": "hit:fire", "slag": "hit:fire", "bomb": "hit:fire", "glass": "hit:glass", "thorn": "hit:thorn", "acorn": "hit:thorn", "seed": "hit:seed", "ice": "hit:ice", "snow": "hit:snow", "pick": "hit:stone" }
const HEDGE := 44  ## the picture of Hedge Laying in which it is full-grown
const KEG := 23.0  ## the picture of Slow Match in which its keg goes off

var s: Dictionary
var left := 0.0
var top := 0.0  ## where the map starts, in screen pixels
var k := 1.0  ## screen pixels per art unit
var aim: Dictionary = {}  ## the card being dragged: name, pad, site, at (screen pixels)
var picked := -1  ## a tapped pad shows its reach
var loose := Vector2.INF  ## where an Equip was let go that finds its own turret
var focus: Array = []  ## pads a Fuse card can take
var running := true
var chosen := false  ## the hero is selected
var _wisp := { "home": false, "from": KEEP, "t": 1.0, "life": 1.0 }  ## the light a worn-out hero turns into, on its way to the fortress or back
var _clock := { "hit": -9.0, "row": 0.0 }  ## Odile's clockwork

var _turns := {}  ## per turret that aims: the way it faces (row of its sheet) and where it is turning to
var _seen := {}  ## enemy id -> where it is drawn, its heading, its flash and the damage number collecting on it
static var _light: GradientTexture2D
var _kicks := {}  ## turret uid -> how its last shot threw it back, and when
var _towers := {}  ## turret uid -> when it last fired
var _shots: Array[Dictionary] = []
var _traps := {}  ## Trap id -> whether it was active, its timer, when it last worked
var _boss_art = null  ## the bosses whose pictures are loaded
var _marks: Array[Dictionary] = []  ## rings, words and puffs that fade
var _nums := {}  ## pad -> the turret's damage number
var _nums_at := -9.0
var _now := 0.0
var _hero := { "at": Vector2.INF, "hit": -9.0, "foe": -1.0, "walk": 0.0, "step": 0.0, "clip": "w0", "row": 0.0, "want": 0.0, "before": -INF, "fell": -9.0 }
var _shake := 0.0
var _moves := {}  ## pad -> where its turret comes from, and since when
var _hedge := Vector2(-1, 0)  ## your hedge, and since when it grows
var _kegs: Array = []  ## where Slow Matches wait

var _high: Image  ## how high the ground is at each point of the map
var _world := Node2D.new()
var _ground := Sprite2D.new()
var _sea: ShaderMaterial  ## moves the water of realm 1's map
var _floor := Node2D.new()
var _units := Node2D.new()
var _air := Node2D.new()
var _drops := Drops.new()
var _over := Control.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	_ground.centered = false
	_ground.material = ShaderMaterial.new()
	_ground.material.shader = load("res://play/sea.gdshader")
	_ground.material.set_shader_parameter("mask", Art.tex("mask.webp"))
	_sea = _ground.material
	for n in [_ground, _floor, _units, _air, _drops]: _world.add_child(n)
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_over)
	var hide := ShaderMaterial.new()
	hide.shader = load("res://play/ground.gdshader")
	_floor.material = hide
	_units.material = hide
	_floor.draw.connect(_draw_floor)
	_units.draw.connect(_draw_units)
	_air.draw.connect(_draw_air)
	_over.draw.connect(_draw_over)


## Fits the map between `head` (the least room above it) and `foot`. It fills the width, unless the screen is too short for that.
func place(head: float, foot: float, room: float) -> void:
	var wide := get_parent_control().size.x
	k = minf(wide / MAP.x, (foot - head) / SHOWN)
	left = (wide - MAP.x * k) * 0.5
	top = minf(room, foot - SHOWN * k)


func start(siege: Dictionary) -> void:
	s = siege
	_ground.texture = Art.tex("realm%d/map.webp" % (int(s.realm) + 1))
	_ground.scale = MAP / _ground.texture.get_size()
	_ground.material = _sea if s.realm == 0.0 else null
	Art.hero_soon(s.heroId)
	_hero.at = Vector2.INF
	_wisp = { "home": false, "from": KEEP, "t": 1.0, "life": 1.0 }
	Art.forget_foes(s.realm)
	var high := Art.tex("realm%d/height.png" % (int(s.realm) + 1))
	_high = high.get_image()
	var ends: Array = Road.HEIGHT[int(s.realm)]
	_units.material.set_shader_parameter("height", high)
	_units.material.set_shader_parameter("ends", Vector2(ends[0], ends[1]))
	_kegs = s.matches.duplicate()
	_seen.clear()
	_turns.clear()
	_traps.clear()
	_towers.clear()
	_kicks.clear()
	_moves.clear()
	_shots.clear()
	_marks.clear()
	loose = Vector2.INF
	_nums_at = -9.0


# ---------------- places ----------------
func px(at: Vector2) -> Vector2:
	return at * k + Vector2(left, top)


func pad_art(i: int) -> Vector2:
	return site_art(s.padIds[i])


func site_art(site: Variant) -> Vector2:
	var place: Dictionary = RealmMap.map_of(s.realm).sites[site]
	return MOVED[int(s.realm)].get(float(site), _road(place.pt) if place.on else Road.art(place.pt))


## Where an enemy stands: in its lane of the road. At the back of the wall they stop and spread out a little along it.
func _foe_at(e: Dictionary, y: float = e.y) -> Vector2:
	var id := 0 if Siege.big(e) else int(e.id)
	return _by_wall(Road.of(s.realm).at(int(J.nn(e.get("path"), 0.0)), y, 0.0 if Siege.big(e) else _lane(e.x)), id)


## An enemy's place across the road, from its place in the rules: -1 and 1 are the lines a big one could still walk on.
static func _lane(x: float) -> float:
	return (x - 0.5) * 2.5 * WIDE


## How big an enemy is drawn.
static func _size(e: Dictionary) -> float:
	return 1.0 if Siege.big(e) else SMALL * (1.4 if e.get("elite") else 1.0) * e.get("size", 1.0)


## Where something happened: at the enemy it is about, else at its place in the rules (where two roads meet, that place alone
## doesn't say on which of them it is).
func _spot_at(p: Dictionary) -> Vector2:
	var m = _seen.get(p.get("id"))
	return m.at if m else _by_wall(_road(p))


func _by_wall(at: Vector2, id := 0) -> Vector2:
	var past := at.y - WALL + CROWD
	if past <= 0.0: return at
	return Vector2(at.x, minf(at.y, WALL)) + Vector2(((id * 7) % 5 - 2) * 4.0, -((id * 3) % 5) * 5.0) * minf(1.0, past / CROWD)


func _hero_at() -> Vector2:
	return _by_wall(_hero_way())


## The hero walks the same road as the enemies, and around the turrets that stand on it.
func _hero_way() -> Vector2:
	var road := Road.of(s.realm)
	var path := int(Heroes.way(s))
	var left := Heroes.at(s)
	var lane := 0.0
	_hero.before = -INF
	for i in s.slots.size():
		if s.slots[i] == null: continue
		for stop in RealmMap.pad_stops(RealmMap.map_of(s.realm))[s.padIds[i]]:
			if stop.path != path or not RealmMap.map_of(s.realm).sites[s.padIds[i]].on: continue
			lane = maxf(lane, 1.0 - smoothstep(Heroes.STEP + 2.0, Heroes.STEP + 10.0, absf(stop.at - left)))
			if lane > 0.5: _hero.before = maxf(_hero.before, pad_art(i).y + 4.1)  # on the near side, so not hidden by it
	return road.at(path, left, lane * (1.4 if road.at(path, left, 1.0).y >= road.at(path, left, -1.0).y else -1.4))


func on_hero(at: Vector2) -> bool:
	if Heroes.healing(s): return Rect2(px(KEEP) - Vector2(95, 130), Vector2(190, 190)).has_point(at)
	return Heroes.here(s) and Rect2(px(_hero_at()) - Vector2(75, 190), Vector2(150, 230)).has_point(at)


## Where on a road a finger points: on the road itself, or at a turret or Trap beside it.
func way_near(at: Vector2) -> Dictionary:
	var pad := pad_near(at)
	if pad >= 0: at = pad_px(pad)
	var best := {}
	var far := 130.0 if pad >= 0 else 75.0
	for path in RealmMap.map_of(s.realm).paths.size():
		for l in range(2, 101):
			var d := px(Road.of(s.realm).at(path, l)).distance_to(at)
			if d < far - (0.0 if path == int(Heroes.way(s)) else 1.0):
				far = d
				best = { "path": float(path), "at": float(l) }
	return best


## The place the hero was sent to lights up.
func sent() -> void:
	_marks.append({ "kind": "ring", "at": _order_at(), "r": Vector2(16, 10), "t": 0.0, "life": 0.6, "c": GOLD })


func _order_at() -> Vector2:
	return Road.of(s.realm).at(int(s.hero.order.path), s.hero.order.at)


## The road a selected hero can walk, where they were sent, and the turret they moor.
func _draw_ways() -> void:
	var beat := 0.5 + 0.5 * sin(_now * 5.0)
	for path in RealmMap.map_of(s.realm).paths.size():
		for l in range(4, int(Heroes.LIMIT) + 1, 2): _oval(_floor, Road.of(s.realm).at(path, l), Vector2(2.4, 1.6), Color(GOLD, 0.55 + 0.35 * sin(_now * 4.0 - l * 0.5)))
	if Heroes.here(s): _oval(_floor, _hero_at(), Vector2(15, 9.5), Color(GOLD, 0.95), 1.4)
	if s.hero.get("order"): _oval(_floor, _order_at(), Vector2(8, 5), Color(GOLD, 0.6 + 0.4 * beat), 1.6)
	var moor := Heroes.moored(s)
	if moor >= 0: _oval(_floor, pad_art(moor), Vector2(22, 14.5), Color(AIM, 0.6 + 0.4 * beat), 1.4, true)


## A place in the rules as the map shows it.
func _road(p: Dictionary) -> Vector2:
	return Road.of(s.realm).put(Road.art(p))


func pad_px(i: int) -> Vector2:
	return px(pad_art(i))


## A touch as a place on the rules' map, or null when it is off the map.
func spot(at: Vector2) -> Variant:
	var a := (at - Vector2(left, top)) / k
	if a.y < 0.0 or a.y > MAP.y - 8.0 or a.x < 0.0 or a.x > MAP.x: return null
	return { "x": (a.x / 260.0 - 0.045) / 0.91, "y": 100.0 * (1.0 - (a.y - 10.6667) / 368.6667) }


## The pad or hidden site a card would land on, near a touch.
func target(at: Vector2, name: String) -> Dictionary:
	var kind := Siege.target_kind(name)
	var out := { "pad": -1, "site": -1 }
	var best := 46.0 * k * 0.72
	for i in s.slots.size():
		if kind == "turret" and not Siege.equip_fits(s, name, i): continue
		if kind == "back" and not Siege.fits(s, name, i): continue
		var d := pad_px(i).distance_to(at)
		if d < best:
			best = d
			out = { "pad": i, "site": -1 }
	if kind == "slot" or kind == "back":
		for site in Siege.candidates(s):
			var st: Dictionary = RealmMap.map_of(s.realm).sites[site]
			if kind == "back" and st.on == Siege.is_monument(s, name): continue
			var d := px(site_art(site)).distance_to(at)
			if d < best:
				best = d
				out = { "pad": -1, "site": int(site) }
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


func site_near(at: Vector2) -> int:
	for site in Siege.candidates(s):
		if px(site_art(site)).distance_to(at) < 28.0 * k: return int(site)
	return -1


# ---------------- what happened ----------------
## The rules settle a blow at once; here it takes its time. What came of a blow that is still on its way ("by", Siege.lands) goes
## along with it and happens when it gets there. Who was killed stands and walks until everything on its way to them has landed.
func eat(ev: Dictionary) -> void:
	var m = _seen.get(ev.get("id"))
	if ev.e == "kill" and m:
		m.kill = ev
		return
	var x := _carrier(ev)
	if x.is_empty(): return _happen(ev)
	if ev.e == "hit" and m: m.owed += ev.get("all", ev.dmg)
	x.cargo.append(ev)


## The blow on its way that this came of. A shot that goes on to more enemies gets one more stop, or a twin, for each.
func _carrier(ev: Dictionary) -> Dictionary:
	if not ev.get("by"): return {}
	var id: float = ev.get("id", -1.0)
	var lead := {}
	for x in _shots:
		if x.get("landed"): continue
		if x.get("n") == ev.by:
			if x.id == id: return x
			if not x.get("twin"): lead = x
		elif x.has("cargo") and x.cargo.any(func(c): return c.get("n") == ev.by): return x  # that blow starts when this one lands
	if lead.is_empty() or id < 0.0 or ev.e == "shard" or not _seen.has(id): return lead
	match lead.get("way", "one"):
		"line":
			for stop in lead.stops: if stop.id == id: return stop
			lead.stops.append({ "id": id, "cargo": [] })
			return lead.stops[-1]
		"many":
			var to: Vector2 = _seen[id].at - Vector2(0, 8)
			var twin: Dictionary = lead.duplicate()
			twin.merge({ "id": id, "to": to, "t": 0.0, "cargo": [], "stops": [], "twin": true, "life": _flight_time(lead.from, to, lead.pace) }, true)
			_shots.append(twin)
			return twin
	return lead


## Is this blow still on its way to this enemy?
static func _bound(x: Dictionary, id: float) -> bool:
	return x.has("cargo") and not x.get("landed") and (x.id == id or x.get("ids", []).has(id) or x.cargo.any(func(c): return c.get("id") == id) or x.stops.any(func(stop): return stop.id == id))


## Someone the rules have counted dead still stands on the map, because the shot isn't there yet.
func dying() -> bool:
	return _seen.values().any(func(m): return m.has("kill"))


## An enemy's health as the map shows it: without the blows that are still on their way.
func health(e: Dictionary) -> float:
	var m = _seen.get(e.id)
	var part: float = (e.hp + (m.owed if m else 0.0)) / e.max
	return 1.0 if part > 0.9999 else maxf(0.0, part)  # sums of large numbers are a hair off


## Every enemy that stands on the map.
func standing() -> Array:
	return Siege.alive(s) + _seen.values().filter(func(m): return m.has("kill")).map(func(m): return m.e)


## A blow with nothing that flies: a spell coming down, a Trap springing, a hero's swing.
func _strike(ev: Dictionary, life: float) -> void:
	if ev.has("n"): _shots.append({ "kind": "blow", "n": ev.n, "id": ev.get("id", -1.0), "ids": ev.get("ids", []), "cargo": [], "stops": [], "from": Vector2.ZERO, "to": Vector2.ZERO, "t": 0.0, "life": life, "big": false, "lob": false })


static func _flight_time(from: Vector2, to: Vector2, pace: float) -> float:
	return clampf(from.distance_to(to) / pace, FLIGHT.x, FLIGHT.y)


## Every shot carries what it does, and may have more enemies to go to.
func _launch(ev: Dictionary, x: Dictionary) -> void:
	_shots.append(J.mix([{ "n": ev.get("n", -1.0), "id": ev.get("id", -1.0), "way": ev.get("way", "one"), "cargo": [], "stops": [], "t": 0.0, "big": J.t(ev.get("big")), "lob": false, "r": Vector2.ZERO }, x]))


## The blow with this number is there: what it did is seen now, but for what waits for a blow that starts here.
func _deliver(cargo: Array, n: float) -> void:
	for ev in cargo:
		var m = _seen.get(ev.get("id"))
		if ev.e == "hit" and m: m.owed -= ev.get("all", ev.dmg)
		if ev.by == n: ev.erase("by")
		eat(ev)


func _happen(ev: Dictionary) -> void:
	match ev.e:
		"shot": _shoot(ev, 0.0)
		"cast": _strike(ev, LANDS.get(ev.name, 4) / FPS)
		"burst":
			_strike(ev, SPRUNG / FPS)
			var f = s.back[ev.pad]
			if f != null: _traps.get_or_add(f.uid, { "on": true, "t": 0.0, "at": -9.0 }).at = _now
		"lob": _shoot(ev, ev.flight)
		"eshot":
			var to := _road({ "x": ev.x2, "y": maxf(ev.y2, 1.0) })
			_shots.append({ "kind": ["harpoon", "slag", "stone", "bomb"][int(s.realm)], "from": _spot_at(ev) - Vector2(0, 12), "to": to - Vector2(0, 10), "t": 0.0, "life": 0.28, "id": -1.0, "lob": false, "big": false })
		"hit":
			var m = _seen.get(ev.get("id"))
			if m:
				m.flash = 1.0
				m.sum += ev.dmg
				m.crit = m.crit or J.t(ev.get("crit"))
				if m.sum_t <= 0.0: m.sum_t = 0.45
		"kill":
			if not ev.boss: Sound.play("kill")
			var at := _spot_at(ev)
			for i in (26 if ev.boss else 7):
				var a := randf() * TAU
				_drops.add(at + Vector2(cos(a) * 3, -randf_range(2, 14)), Vector2(cos(a) * 22, sin(a) * 9 - 14), randf_range(0.4, 0.9), randf_range(3, 7) * (2.0 if ev.boss else 1.0), 1, 10.0)
			if ev.boss: shake(1.0)
		"spell":
			if Siege.target_kind(ev.name) == "none" and Siege.spell_aim(ev.name) == "map": _everywhere(ev.name)
		"aim":
			var at := _road(ev)
			var r := _reach(ev.r)
			var here := func(x): return x.x == ev.x and x.y == ev.y
			var name: String = ev.get("name", "")
			var waits: bool = name == "Burn Line" or s.matches.any(here)  # these stay on the road: _draw_units shows them
			if not waits and _kegs.any(here): name = "Slow Match"
			_kegs = s.matches.duplicate()
			_marks.append({ "kind": "ring", "at": at, "r": r, "t": 0.0, "life": 0.6, "c": ELEMENT.get(_element(name), AIM) })
			if waits: return
			_burst(name, at, r)
			shake(0.35)
		"swell": _marks.append({ "kind": "swell", "t": 0.0, "life": 1.1 })
		"lost":
			var at := pad_art(ev.pad)
			for i in 24: _drops.add(at + Vector2(randf_range(-12, 12), randf_range(-24, 4)), Vector2(randf_range(-30, 30), randf_range(-40, 0)), randf_range(0.5, 1.1), randf_range(5, 11), 1, 12.0)
			word(at, ev.name + " is destroyed", Look.CORAL)
			shake(0.7)
		"evolve":
			_marks.append({ "kind": "ring", "at": pad_art(ev.pad), "r": Vector2(28, 18), "t": 0.0, "life": 0.8, "c": GOLD })
			for i in 24: _drops.add(pad_art(ev.pad) + Vector2(randf_range(-10, 10), randf_range(-20, 2)), Vector2(randf_range(-18, 18), randf_range(-50, -15)), randf_range(0.6, 1.1), randf_range(4, 8), 1, 12.0)
			word(pad_art(ev.pad), ev.name, GOLD)
		"hero":
			if ev.what == "sweep":
				_hero.hit = _now
				_hero.foe = ev.get("id", -1.0)
				_strike(ev, WIND_UP / FPS)
				if s.heroId == "vesper": _marks.append({ "kind": "ring", "at": _hero_at(), "r": _reach(Heroes.TOLL), "t": 0.0, "life": 0.9, "c": Color(GOLD, 0.55) })
			elif ev.what == "cast":
				_marks.append({ "kind": "ring", "at": _hero_at(), "r": Vector2(22, 14), "t": 0.0, "life": 0.6, "c": GOLD })
				word(_hero_at() - Vector2(0, 18), ev.name, GOLD)
			elif ev.what in ["lay", "ice"]:
				_hero.hit = _now
				_hero.foe = ev.get("id", -1.0)
			elif ev.what == "falls":
				_hero.fell = _now
				_puff(_hero_at(), 12)
				word(_hero_at() - Vector2(0, 14), "%s falls" % Words.hero(s.heroId).name, Look.CORAL)
			elif ev.what == "up":
				_marks.append({ "kind": "ring", "at": _hero_at(), "r": Vector2(26, 17), "t": 0.0, "life": 0.5, "c": GOLD })
				_puff(_hero_at(), 10)
			elif ev.what == "mend":
				_hero.hit = _now
				_puff(pad_art(ev.slot), 5)
		"falcon":
			_hero.hit = _now
			_hero.foe = ev.id
			var to := _spot_at(ev) - Vector2(0, 8)
			_launch(ev, { "kind": "falcon", "from": _glove(), "to": to, "life": _flight(to), "arc": 16.0 })
		"ice": if _seen.has(ev.id): _snow(_seen[ev.id].at, 12)
		"thaw": if _seen.has(ev.id): _snow(_seen[ev.id].at - Vector2(0, 8), 8)
		"shatter":  # Halla's
			_hero.hit = _now
			_snow(_spot_at(ev) - Vector2(0, 8), 34)
			shake(0.2)
		"icebreak":
			_marks.append({ "kind": "ring", "at": _road(ev), "r": _reach(ev.r), "t": 0.0, "life": 0.5, "c": ELEMENT.Frost })
			_snow(_road(ev) - Vector2(0, 8), 26)
			Sound.play("frost-spell")
			shake(0.12)
		"fell": _puff(_road(ev), 14)
		"winch": if _seen.has(ev.id): _marks.append({ "kind": "rope", "at": pad_art(int(ev.slot)) - Vector2(0, 20), "id": ev.id, "t": 0.0, "life": 0.7 })
		"blast" when ev.has("r"):  # a Powder Store
			var piece := Art.prop("spell:Slow Match")
			_marks.append({ "kind": "spell", "piece": piece, "at": _road(ev), "t": KEG / float(piece.fps), "life": piece.frames / float(piece.fps), "k": _fit(piece, _reach(ev.r)) })
			Sound.play("fire-spell")
			shake(0.3)
		"blast":  # one of Garrow's charges
			var piece := Art.prop("spell:Slow Match")
			_marks.append({ "kind": "spell", "piece": piece, "at": _road(ev), "t": KEG / float(piece.fps), "life": piece.frames / float(piece.fps), "k": _fit(piece, _reach(Heroes.BLAST)) })
			Sound.play("fire-spell")
			shake(0.15)
		"hedge":  # one of Nye's breaks
			for i in 22: _drops.add(_road(ev) + Vector2(randf_range(-16, 16), randf_range(-12, 2)), Vector2(randf_range(-26, 26), randf_range(-36, 0)), randf_range(0.5, 1.0), randf_range(4, 9), 1, 12.0)
			shake(0.3)
		"shard": _launch(ev, { "kind": "glass", "from": _spot_at({ "x": ev.x, "y": ev.y }) - Vector2(0, 8), "to": _spot_at({ "x": ev.x2, "y": ev.y2, "id": ev.id }) - Vector2(0, 8), "life": 0.25, "arc": 8.0 })
		"flare":
			_drops.paint = 1
			for i in 6: _drops.add(_spot_at(ev) - Vector2(randf_range(-5, 5), 6), Vector2(randf_range(-12, 12), randf_range(-60, -30)), randf_range(0.3, 0.6), randf_range(2, 4), 0, 0.0)
			_drops.paint = 0
		"steam":
			for i in 8: _drops.add(_spot_at(ev) - Vector2(0, 8), Vector2(randf_range(-20, 20), randf_range(-40, -10)), 0.8, randf_range(5, 9), 1, 12.0)
		"swap":
			_moves[int(ev.a)] = { "from": int(ev.b), "t": _now }
			_moves[int(ev.b)] = { "from": int(ev.a), "t": _now }
			for i in [ev.a, ev.b]: _puff(pad_art(i), 10)
		"twin": landed(int(ev.pad))
		"smith":
			var to := pad_art(int(ev.pad))
			var from: Vector2 = (loose - Vector2(left, top)) / k if loose != Vector2.INF else to - Vector2(0, 60)
			_shots.append({ "kind": "card", "what": ev.name, "from": from, "to": to - Vector2(0, 12), "t": 0.0, "life": 0.45, "big": true, "lob": false, "arc": 30.0, "id": -1.0, "r": Vector2.ZERO })
			landed(int(ev.pad))
		"down": _puff(_spot_at(ev), 4)
		"strolled": word(Vector2(130, 250), "%s will be back" % ev.name, GOLD)
		"skip": word(Vector2(130, 70), "Waves %s to %s skipped" % [J.s(ev.from), J.s(ev.to - 1.0)], GOLD)


## Chips of ice and a breath of snow.
func _snow(at: Vector2, n: int) -> void:
	_drops.paint = 3
	for i in n:
		var a := randf() * TAU
		_drops.add(at + Vector2(randf_range(-6, 6), randf_range(-10, 4)), Vector2(cos(a) * 46, sin(a) * 26 - 30), randf_range(0.3, 0.6), randf_range(0.8, 2.0), 0, 0.0, 220.0, 1.6)
	for i in ceili(n / 4.0): _drops.add(at + Vector2(randf_range(-8, 8), randf_range(-4, 4)), Vector2(randf_range(-14, 14), randf_range(-12, -2)), randf_range(0.5, 0.9), randf_range(5, 9), 1, 10.0)
	_drops.paint = 0


func _puff(at: Vector2, n: int) -> void:
	for i in n: _drops.add(at + Vector2(randf_range(-9, 9), randf_range(-4, 2)), Vector2(randf_range(-22, 22), randf_range(-14, -2)), randf_range(0.4, 0.8), randf_range(4, 8), 1, 10.0)


## A turret or Trap was placed.
func landed(pad: int) -> void:
	var at := pad_art(pad)
	_marks.append({ "kind": "ring", "at": at, "r": Vector2(26, 17), "t": 0.0, "life": 0.45, "c": GOLD })
	for i in 14:
		var a := randf() * TAU
		_drops.add(at + Vector2(cos(a) * 14, sin(a) * 8), Vector2(cos(a) * 26, sin(a) * 14 - 8), randf_range(0.35, 0.7), randf_range(4, 8), 1, 10.0)
	_nums_at = -9.0


func word(at: Vector2, text: String, color: Color) -> void:
	_marks.append({ "kind": "word", "at": at, "text": text, "c": color, "t": 0.0, "life": 1.7 })


## How strong a flash is drawn: Reduce motion leaves a quarter of it.
static func _bright(n: float) -> float:
	return n * 0.25 if Prefs.v.calm else n


func shake(n: float) -> void:
	if Prefs.v.calm: return
	_shake = maxf(_shake, n)


func _shoot(ev: Dictionary, flight: float) -> void:
	var lob := flight > 0.0
	# a lob comes down on the ground where the rules say; a straight shot follows the enemy it is for, at the height of its chest
	var to := _landing(ev) if lob else _spot_at(ev) - Vector2(0, 8)
	if ev.slot == -2.0: return _clock_fires(ev, to)
	if ev.slot < 0.0:
		_hero.hit = _now
		_hero.foe = ev.get("id", -1.0)
		var hand := _hero_at() - Vector2(0, 16)
		var sheet = figure(s.heroId).get("turn", {}).get("h")
		if sheet and sheet.get("muzzle") and _hero.at != Vector2.INF:
			hand = _hero.at + _muzzle(sheet, toward(to - _hero.at))
		var what: String = "card" if ev.get("card") else "flask" if ev.get("flask") else THROWS.get(s.heroId, "slag")
		_launch(ev, { "kind": what, "what": ev.get("card", ev.get("flask", "")), "from": hand, "to": to, "life": _flight_time(hand, to, PACE[what]), "pace": PACE[what], "arc": 14.0 })
		return
	var t = J.at(s.slots, ev.slot)
	if t == null: return
	var name := Art.art_name(t.card.name)
	var element := _element(name)
	var piece := Art.turret(name)
	if _now - _towers.get(t.uid, -9.0) > piece.get("fire", 24.0) / 57.0: _towers[t.uid] = _now  # a long motion is not cut short as often
	var sheet = piece.get("turn")
	var from: Vector2 = pad_art(ev.slot) + MUZZLE.get(name, Vector2(-5, -(piece.get("ay", 150.0) / 4.8) * 0.62))
	if sheet:  # it shoots the way it faces
		var row := facing(to - pad_art(ev.slot))
		_turns[t.uid] = { "row": row, "want": row }
		from = pad_art(ev.slot) + _muzzle(sheet, row)
		_towers[t.uid] = minf(_towers[t.uid], _now - sheet.frames[sheet.shot] / FPS)  # the shot leaves now, so the wind-up is over
	var kind: String = LAUNCH.get(name, "ember" if element == "Fire" else "stone" if flight > 0.0 else "thorn" if element == "Earth" else "bolt")
	var pace: float = OWN_PACE.get(name, PACE[kind])
	var around: bool = kind in ["ring", "blade"]
	var life := maxf(0.05, ev.get("at", s.t + flight) - s.t) if lob else _reach(Siege.reach_t(s, t)).x / pace if around else _flight_time(from, to, pace)
	Sound.play({ "bolt": "arrow", "ring": "water", "slag": "ember", "bomb": "stone", "glass": "arrow", "blade": "arrow", "acorn": "stone", "seed": "thorn", "ice": "arrow", "snow": "stone", "pick": "arrow" }.get(kind, kind))
	var shot := { "kind": kind, "from": from, "to": to, "life": life, "pace": pace, "lob": lob }
	if lob: shot.r = _reach(ev.r)
	if ev.has("at"): shot.at = ev.at
	if around: shot.merge({ "way": "around", "from": pad_art(ev.slot), "r": _reach(Siege.reach_t(s, t)) }, true)
	_launch(ev, shot)
	var hue: Color = HUE.get(kind, Look.PAPER)
	if around: _marks.append({ "kind": "ring", "grows": true, "at": pad_art(ev.slot), "r": shot.r, "t": 0.0, "life": life, "c": hue })  # it hits all around it
	else: _marks.append({ "kind": "flash", "at": from, "t": 0.0, "life": 0.18, "c": hue, "r": 9.0 if lob or ev.get("big") else 5.5 })
	if sheet: _kicks[t.uid] = { "t": _now, "by": (from - to).normalized() * Vector2(1.0, sin(TILT)) * (4.0 if lob or ev.get("big") else 2.4) }
	if kind == "water":
		var turn := (to - from).angle()
		for i in 7: _drops.add(from, Vector2.from_angle(turn + randf_range(-0.4, 0.4)) * randf_range(50, 170), randf_range(0.15, 0.32), randf_range(0.7, 1.5), 0, 0.0, 200.0, 2.3)


## Odile's clockwork shoots.
func _clock_fires(ev: Dictionary, to: Vector2) -> void:
	if not s.hero.get("clock"): return
	_clock = { "hit": _now, "row": toward(to - _clock_at()) }
	var from := _clock_at() - Vector2(0, 17)
	Sound.play("arrow")
	_launch(ev, { "kind": "bolt", "from": from, "to": to, "life": _flight_time(from, to, PACE.bolt), "pace": PACE.bolt })
	_marks.append({ "kind": "flash", "at": from, "t": 0.0, "life": 0.18, "c": GOLD, "r": 5.5 })


## Odile sets it down on the road, a step nearer to the gate, where the turret and Odile don't hide it.
func _clock_at() -> Vector2:
	return Road.of(s.realm).at(int(s.hero.clock.path), maxf(0.0, s.hero.clock.at - 5.0))


## Where Wren's falcon sits, and how long it flies to a place.
func _glove() -> Vector2:
	return (_hero.at if _hero.at != Vector2.INF else _hero_at()) - Vector2(0, 26)


func _flight(to: Vector2) -> float:
	return clampf(_glove().distance_to(to) / PACE.falcon, 0.16, 0.5)


## Where a lob comes down: in the lane of the enemy it was meant for, as far along the road as the rules say.
func _landing(ev: Dictionary) -> Vector2:
	return _by_wall(Road.of(s.realm).at(int(ev.path), ev.left, _lane(ev.side)))


static func _element(name: String) -> String:
	return Cards.look(name)


## A spell's hit on a circle of ground.
func _burst(name: String, at: Vector2, r: Vector2) -> void:
	var element := _element(name)
	Sound.play({ "Water": "water-spell", "Fire": "fire-spell", "Earth": "earth-spell", "Frost": "frost-spell" }.get(element, "spell"))
	var piece := Art.prop("spell:" + name)
	if piece.has("fps"):
		if not s.rains.any(func(x): return x.name == name):
			_marks.append({ "kind": "spell", "piece": piece, "at": at, "t": KEG / float(piece.fps) if name == "Slow Match" else 0.0, "life": piece.frames / float(piece.fps), "k": _fit(piece, r) })
		return
	if piece: _marks.append({ "kind": "spell", "piece": piece, "at": at, "t": 0.0, "life": piece.frames * 0.11 })
	_drops.paint = Drops.PAINTS.get(element, 0)
	for i in (90 if not piece else 34):
		var p := at + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * r
		_drops.add(p + Vector2(0, -2), Vector2(randf_range(-12, 12), randf_range(-190, -70)), randf_range(0.4, 0.8), randf_range(0.9, 2.2), 0, 0.0, 360.0, 2.6)
	for i in 14:
		var p := at + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * r
		_drops.add(p, Vector2(0, -12), randf_range(0.5, 0.9), randf_range(6, 12), 1, 14.0)
	_drops.paint = 0


## A spell's picture is as wide as the circle it hits.
func _fit(piece: Dictionary, r: Vector2) -> float:
	return r.x * 2.0 / piece.wide if r else 1.0


## A spell on the whole map shows at the front of each group of enemies, four at most.
func _everywhere(name: String) -> void:
	if name == "Hedge Laying" or not Art.prop("spell:" + name): return  # the hedge itself grows in _draw_units
	var spots: Array[Vector2] = []
	var all := Siege.live(s)
	all.sort_custom(func(a, b): return a.y < b.y)
	for e in all:
		var at := _foe_at(e)
		if spots.size() < 4 and spots.all(func(q): return q.distance_to(at) > 48.0): spots.append(at)
	for at in spots: _burst(name, at, Vector2.ZERO)


## A radius in the rules' units as an ellipse on the map.
func _reach(r: float) -> Vector2:
	return Vector2(r * 260.0 * 0.91 / 60.0, r * 3.6867)


# ---------------- every frame ----------------
## `dt` is battle time (0 while the battle holds), `real` is the clock on the wall.
func tick(dt: float, real: float) -> void:
	if s.is_empty(): return
	_now += dt
	_shake = maxf(0.0, _shake - real * 2.2)
	_world.scale = Vector2.ONE * k
	_world.position = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * _shake * 14.0 + Vector2(left, top)
	_bosses()
	var here := {}
	for e in Siege.alive(s):
		var m = _seen.get(e.id)
		if m and dt > 0.0 and not m.push: m.v = lerpf(m.v, clampf((m.now - e.y) / dt, 0.0, 30.0), minf(1.0, dt * 6.0))
		var y := _slide(e, m, dt) if m else float(e.y)
		var at := _foe_at(e, y)
		if m == null: Art.warm(Art.foe(e, s.realm))  # all its directions, before the first bend
		if m == null: m = { "y": y, "now": y, "push": {}, "at": at, "heading": 0.0, "step": randf() * 24.0, "still": 0.0, "flash": 0.0, "owed": 0.0, "v": 0.0, "on": {}, "held": {}, "from": _parent(e), "sum": 0.0, "sum_t": 0.0, "crit": false, "was": at }
		m.e = e
		var move: Vector2 = (at - m.was) * (-1.0 if Omens.cold(s) else 1.0)
		m.was = m.was.lerp(at, minf(1.0, dt * 6.0))
		m.tall = Art.foe(e, s.realm).tall * _size(e)
		m.at = m.at.lerp(at, 1.0 - exp(-dt * 14.0))
		if not m.push:
			var toward = null
			if m.get("hits", false):  # it looks at what it hits: the hero in the way, a turret, or the wall
				var pad = e.get("tgt")
				toward = _angle(_hero_at() - m.at) if e.blocked and Heroes.here(s) else _angle(pad_art(int(pad)) - m.at) if pad != null and not e.blocked and s.slots[pad] != null else 0.0
			elif m.at.y > WALL - 6.0: toward = 0.0  # it finds its place before the wall
			elif move.length() > 0.15: toward = _angle(move)
			if toward != null:
				var off: float = clampf(toward, -1.3, 1.3) - m.heading  # they have no pictures from behind
				m.heading += clampf(off * (1.0 - exp(-dt * 8.0)), -dt * TURN, dt * TURN)
		_stride(e, m, at, dt)
		m.flash = maxf(0.0, m.flash - dt * 5.0)
		if m.sum_t > 0.0:
			m.sum_t -= dt
			if m.sum_t <= 0.0: _tell_sum(e, m)
		_states(e, m)
		here[e.id] = m
	for id in _seen:  # killed, but the shot is still on its way
		var m: Dictionary = _seen[id]
		if not m.has("kill") or here.has(id): continue
		if not m.push and not m.get("hits", false): m.y = maxf(minf(m.y, 1.0), m.y - m.v * dt)
		var at := _foe_at(m.e, m.y)
		m.at = m.at.lerp(at, 1.0 - exp(-dt * 14.0))
		_stride(m.e, m, at, dt)
		m.flash = maxf(0.0, m.flash - dt * 5.0)
		here[id] = m
	_seen = here
	if dt > 0.0: _aim_turrets(dt)
	_turn_hero(dt)
	for shot in _shots.duplicate(): _fly(shot, dt)
	_shots = _shots.filter(func(x): return x.t < x.life or x.has("cargo") and not x.get("landed"))
	for id in _seen.keys():
		var m: Dictionary = _seen[id]
		if not m.has("kill") or _shots.any(func(x): return _bound(x, id)): continue
		_happen(m.kill)
		_seen.erase(id)
	for m in _marks: m.t += dt if running else real
	_marks = _marks.filter(func(m): return m.t < m.life)
	for r in s.rains:
		var at = r.get("at")
		var c := _road(at) if at is Dictionary else Vector2(130, 170)
		var reach := _reach(J.nn(r.get("r"), 40.0))
		if Art.prop("spell:" + r.name).has("fps"): continue  # drawn in _draw_air
		for i in (6 if dt > 0.0 else 0):
			var p := c + Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0) * reach
			_drops.add(p + Vector2(14, -70), Vector2(-52, 260), 0.27, randf_range(0.9, 1.4), 0, 0.0, 0.0, 5.0)
	if _now - _nums_at > 0.6 or _nums.size() != s.slots.size() - s.slots.count(null) or dt == 0.0 and _nums_at < 0.0:
		_nums_at = _now
		_nums.clear()
		for i in s.slots.size():
			if s.slots[i] != null: _nums[i] = Look.short(Siege.tower_dps(s, i))
	if dt > 0.0:
		for l in s.lasting:  # a spell that lasts leaves something in the air
			_drops.paint = Drops.PAINTS.get(_element(l.name), 0)
			var p := Vector2(randf() * MAP.x, randf() * MAP.y * 0.92)
			if _drops.paint == 1: _drops.add(p, Vector2(randf_range(-6, 6), randf_range(-34, -14)), randf_range(0.7, 1.4), randf_range(0.6, 1.2))
			elif _drops.paint == 3: _drops.add(p, Vector2(randf_range(-16, -4), randf_range(14, 30)), randf_range(1.2, 2.2), randf_range(0.6, 1.3))
			elif _drops.paint == 2: _drops.add(p, Vector2(randf_range(8, 20), randf_range(4, 14)), randf_range(0.8, 1.6), randf_range(0.7, 1.3))
			else: _drops.add(p, Vector2(-22, 150), 0.3, randf_range(0.6, 1.0), 0, 0.0, 0.0, 4.0)
		_drops.paint = 0
	for n in [_floor, _units, _air, _over]: n.queue_redraw()


## The damage that came in over a moment, as one number.
func _tell_sum(e: Dictionary, m: Dictionary) -> void:
	if Prefs.v.numbers and m.sum >= maxf(1.0, e.max * 0.02): _marks.append({ "kind": "num", "at": m.at + Vector2(randf_range(-5, 5), -36), "text": Look.short(m.sum), "c": GOLD if m.crit else Look.PAPER, "t": 0.0, "life": 0.8 })
	m.sum = 0.0
	m.crit = false


## The number of the newest blow on its way to this enemy, or 0.
func _coming(id: float) -> float:
	for i in range(_shots.size() - 1, -1, -1): if _bound(_shots[i], id): return _shots[i].n
	return 0.0


func _lands_later(n: float, id: float) -> bool:
	return n != 0.0 and _shots.any(func(x): return x.get("n") == n and _bound(x, id))


## What an enemy has on it, as it is drawn. The rules put it there when the shot leaves; it shows when the shot is there.
func _states(e: Dictionary, m: Dictionary) -> void:
	var now := { "ice": Frost.frozen(s, e), "beaten": e.get("down") != null, "lies": Omens.down(s, e) }
	for st in Words.STATUS: now[st] = e.st.has(st) and Siege.stacks(s, e, st) > 0.0
	for st in now:
		if now[st] and not m.on.get(st, false):
			if _lands_later(m.held.get_or_add(st, _coming(e.id)), e.id):
				now[st] = false
				continue
		m.held.erase(st)
	m.on = now


## The one a piece broke off: until that one falls, the piece isn't seen.
func _parent(e: Dictionary) -> float:
	if e.get("shard"):
		for id in _seen: if _seen[id].has("kill") and _seen[id].e.get("shatter") and absf(_seen[id].e.y - e.y) < 12.0: return id
	return -1.0


func _hidden(m: Dictionary) -> bool:
	return m.from >= 0.0 and _seen.has(m.from)


## Turrets with something that aims keep it on the enemy they will shoot next, and turn there step by step.
func _aim_turrets(dt: float) -> void:
	var foes := Siege.live(s)
	for i in s.slots.size():
		var t = s.slots[i]
		if t == null or not Art.turret(t.card.name).has("turn"): continue
		var turn: Dictionary = _turns.get_or_add(t.uid, { "row": 0.0, "want": 0.0 })
		var me: Dictionary = Siege.pad_at(s, i)
		var reach := Siege.reach_t(s, t)
		var first = null
		for e in foes:
			if (first == null or e.y < first.y) and RealmMap.gap(Siege.ep(s, e), me, Num.N.laneWidth) <= reach: first = e
		if first != null: turn.want = facing(_foe_at(first) - pad_art(i))
		var by := fposmod(turn.want - turn.row + 4.0, 8.0) - 4.0
		turn.row = fposmod(turn.row + clampf(by * (1.0 - exp(-dt * 16.0)), -dt * 14.0, dt * 14.0), 8.0)


## The column of a turning sheet at a frame of its shot: `frames` says when each one begins. At rest it is the first.
static func _column(piece: Dictionary, frame: float) -> int:
	if frame >= piece.fire: return 0
	var sheet: Dictionary = piece.turn
	var c := 0
	while c + 1 < sheet.frames.size() and frame >= sheet.frames[c + 1]: c += 1
	return c


## The frame of a turning sheet, for a direction in eighths of a full turn. At rest there may be pictures halfway between two rows, after all others.
static func _turned(piece: Dictionary, row: float, column: int) -> int:
	var rows := int(piece.rows)
	if column == 0 and piece.turn.get("between"):
		var half := roundi(row * rows / 4.0) % (rows * 2)
		return half / 2 * int(piece.cols) if half % 2 == 0 else rows * int(piece.cols) + half / 2
	return roundi(row * rows / 8.0) % rows * int(piece.cols) + column


## The direction along `v` on the map in eighths of a full turn, clockwise from down the screen, for the rows of a turret's sheet: those are even steps on the screen.
static func facing(v: Vector2) -> float:
	return fposmod(atan2(-v.x, v.y) / (PI / 4.0), 8.0)


## The same for heroes, whose rows are even steps on the ground.
static func toward(v: Vector2) -> float:
	return fposmod(-_angle(v) / (PI / 4.0), 8.0)


## Where a shot leaves, from the foot: `sheet` has one place for each of its rows, measured upwards.
static func _muzzle(sheet: Dictionary, row: float) -> Vector2:
	var n: int = sheet.muzzle.size()
	var at: Array = sheet.muzzle[roundi(row * n / 8.0) % n]
	return Vector2(at[0], -at[1])


## The direction along `v` on the ground: 0 is down the screen, minus is left.
static func _angle(v: Vector2) -> float:
	return atan2(v.x, v.y / sin(TILT))


## Its legs move as far as the ground it covers; standing still, it attacks.
func _stride(e: Dictionary, m: Dictionary, at: Vector2, dt: float) -> void:
	var piece := Art.foe(e, s.realm)
	if m.push:  # off its feet
		m.last = at
		return
	if dt <= 0.0 or not piece.has("clips"): return
	var by: Vector2 = at - m.get("last", at)
	m.last = at
	var went := Vector2(by.x, by.y / sin(TILT)).length()
	m.still = 0.0 if went > 0.0 else m.still + dt
	var stunned := Siege.stacks(s, e, "stun") > 0.0 or Frost.frozen(s, e) or e.get("down") != null
	var hits: bool = not stunned and (m.still > 0.2 or e.get("shotT", 0.0) > s.t)
	if hits != m.get("hits", false): m.step = 0.0
	m.hits = hits
	if hits: m.step += dt * FPS
	elif not stunned: m.step += minf(went / (piece.pace * _size(e)), dt * 2.0) * FPS


## How far an enemy has come, as it is drawn. It walks where the rules have it, but whatever moves it further than it walks (Undertow,
## a dash) is shown as a motion along the road: thrown back with a hop, never set down somewhere else.
func _slide(e: Dictionary, m: Dictionary, dt: float) -> float:
	var by: float = e.y - m.now
	m.now = float(e.y)
	if (by > BACK and not Omens.cold(s)) or by < -maxf(DASH, dt * Num.N.enemySpeed * 4.0):
		var far := absf(e.y - m.y)
		m.push = { "from": m.y, "t": 0.0, "life": clampf(0.32 + far * 0.022, 0.36, 0.85), "far": far, "back": e.y > m.y, "at": m.at, "side": 1.0 if int(e.id) % 2 else -1.0, "by": _coming(e.id) if by > 0.0 else 0.0 }
	if m.push:
		if m.push.by:  # what throws it back isn't there yet
			if _lands_later(m.push.by, e.id): return m.y
			m.push.by = 0.0
		m.push.t += dt
		var t: float = m.push.t / m.push.life
		if t >= 1.0:
			m.push = {}
			_splash_at(m.at, 5)
		else:
			m.y = lerpf(m.push.from, e.y, 1.0 - pow(1.0 - t, 2.6))
			if dt > 0.0 and m.push.back: _splash_at(m.at, 2)
			return m.y
	m.y = float(e.y)
	return m.y


## Water thrown up around the feet of an enemy that slides.
func _splash_at(at: Vector2, n: int) -> void:
	for i in n: _drops.add(at + Vector2(randf_range(-6, 6), randf_range(-2, 2)), Vector2(randf_range(-26, 26), randf_range(-58, -22)), randf_range(0.25, 0.45), randf_range(0.7, 1.5), 0, 0.0, 240.0, 2.0)


## Boss pictures load two waves ahead and go when the boss is gone.
func _bosses() -> void:
	var keep := []
	for m in _seen.values(): if m.has("kill") and Siege.big(m.e): keep.append(Siege.big(m.e))
	var w: float = ceilf(s.wave / 10.0) * 10.0
	if w > 0.0 and w - s.wave <= 2.0: keep.append(Siege.boss_at(s.realm, w).name)
	for e in s.enemies:
		if Siege.big(e) and not e.dead: keep.append(Siege.big(e))
	for p in J.arr(s.get("plans")): if Omens.strolls(s, p.w) and p.w - s.wave <= 2.0: keep.append(Siege.boss_at(s.realm, p.w + Omens.EARLY).name)
	for name in keep.duplicate(): keep.append_array([name + " II", name + " III"])
	if keep == _boss_art: return
	_boss_art = keep
	Art.forget_bosses(keep)
	for name in keep: Art.warm(Art.man.foes.get(name, {}))


func _fly(x: Dictionary, dt: float) -> void:
	x.t += dt
	if x.has("at"): x.t = maxf(x.life, x.t) if s.t >= x.at else minf(x.t, x.life - 0.001)  # a lob is there when the rules say so
	if x.kind == "blow":
		if x.t >= x.life: _land(x)
		return
	if x.get("way") == "around": return _spread(x)
	var m = _seen.get(x.id)
	if m: x.to = m.at - Vector2(0, m.get("tall", 20.0) * 0.45)
	x.p = _path(x, minf(1.0, x.t / x.life))
	if x.kind == "water" and dt > 0.0 and not x.get("twin"):
		var dir: Vector2 = (_path(x, minf(1.0, x.t / x.life + 0.05)) - x.p).normalized()
		for i in (7 if x.get("big") else 4): _drops.add(x.p + Vector2(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6)), dir * randf_range(30, 90), randf_range(0.1, 0.26), randf_range(1.0, 2.4 if x.get("big") else 1.8), 0, 0.0, 60.0, 2.6)
	if x.kind in ["ember", "slag"] and dt > 0.0:
		_drops.paint = 1
		for i in 2: _drops.add(x.p + Vector2(randf_range(-1, 1), randf_range(-1, 1)), Vector2(randf_range(-10, 10), randf_range(-18, 4)), randf_range(0.15, 0.35), randf_range(0.8, 1.7))
		_drops.paint = 0
	if x.t < x.life: return
	_shows_hit(x)
	if x.has("cargo"): _land(x)


## The shot is there: it does what it does, and goes on if there is more in its way.
func _land(x: Dictionary) -> void:
	var cargo: Array = x.cargo
	if x.stops:
		var stop: Dictionary = x.stops.pop_front()
		var m = _seen.get(stop.id)
		var to: Vector2 = m.at - Vector2(0, m.get("tall", 20.0) * 0.45) if m else x.to
		x.merge({ "id": stop.id, "cargo": stop.cargo, "from": x.to, "to": to, "t": 0.0, "life": maxf(0.02, x.to.distance_to(to) / x.pace), "arc": 0.0 }, true)
	else: x.landed = true
	_deliver(cargo, x.n)


## A ring or a blade runs outwards, and hits each enemy when it gets to them.
func _spread(x: Dictionary) -> void:
	var now := []
	var later := []
	for ev in x.cargo:
		var m = _seen.get(ev.get("id"))
		(now if x.t >= x.life or m and ((m.at - x.from) / x.r).length() <= x.t / x.life else later).append(ev)
	x.cargo = later
	if x.t >= x.life: x.landed = true
	x.id = -1.0  # it is on its way to those in its cargo only
	_deliver(now, x.n)


## What a shot looks like where it hits.
func _shows_hit(x: Dictionary) -> void:
	var hit := Art.prop(HIT.get(x.kind, ""))
	if x.lob: return _splash(x, hit)
	if x.kind == "falcon":
		_marks.append({ "kind": "falcon", "at": x.to, "t": 0.0, "life": _flight(x.to) * 1.5 })
		for i in 6: _drops.add(x.to, Vector2(randf_range(-22, 22), randf_range(-30, 6)), randf_range(0.3, 0.6), randf_range(1.2, 2.4), 1, 8.0)
	if x.kind == "flask": _shatter(x)
	if hit: _marks.append({ "kind": "spell", "piece": hit, "at": x.to + Vector2(0, 6), "t": 0.0, "life": hit.frames / 24.0, "low": true, "k": 1.4 if x.get("big") else 1.0 })
	match x.kind:
		"ember", "thorn", "acorn":
			if not x.big: return
			_drops.paint = 1 if x.kind == "ember" else 2
			for i in 18:
				var a := randf() * TAU
				_drops.add(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(8, 45), sin(a) * 16 - randf_range(15, 70)), randf_range(0.2, 0.45), randf_range(0.7, 1.6), 0, 0.0, 200.0, 1.8)
			_drops.paint = 0
		"water":
			for i in (22 if x.big else 8):
				var a := randf() * TAU
				_drops.add(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(10, 60), sin(a) * 20 - randf_range(25, 100)), randf_range(0.25, 0.5), randf_range(0.6, 1.5), 0, 0.0, 330.0, 2.0)
		"stone", "slag", "bomb":
			for i in 12:
				var a := randf() * TAU
				_drops.add(x.to + Vector2(0, 6), Vector2(cos(a) * 26, sin(a) * 12 - 14), randf_range(0.3, 0.6), randf_range(3, 7), 1, 12.0)


## Linnet's flask breaks.
func _shatter(x: Dictionary) -> void:
	_marks.append({ "kind": "ring", "at": x.to + Vector2(0, 6), "r": _reach(Landless.FLASK), "t": 0.0, "life": 0.5, "c": FLASK[x.what] })
	_drops.paint = { "burn": 1, "thorns": 2 }.get(x.what, 0)
	for i in 22:
		var a := randf() * TAU
		_drops.add(x.to + Vector2(0, 3), Vector2(cos(a) * randf_range(10, 55), sin(a) * 18 - randf_range(20, 80)), randf_range(0.25, 0.5), randf_range(0.7, 1.7), 0, 0.0, 260.0, 1.9)
	_drops.paint = 0


## A lob comes down: everything it shows fills the circle in which it hits, no more and no less.
func _splash(x: Dictionary, hit: Dictionary) -> void:
	Sound.play("crash")
	var r: Vector2 = x.r
	var color: Color = Look.PAPER
	_drops.paint = 0
	if x.kind in ["ember", "slag", "bomb"]:
		_drops.paint = 1
		color = ELEMENT.Fire
	elif x.kind in ["thorn", "acorn", "seed"]:
		_drops.paint = 2
		color = ELEMENT.Earth
	elif x.kind == "water": color = ELEMENT.Water
	elif x.kind in ["snow", "ice"]: color = ELEMENT.Frost
	_marks.append({ "kind": "ring", "at": x.to, "r": r, "t": 0.0, "life": 0.4, "c": color })
	if hit: _marks.append({ "kind": "spell", "piece": hit, "at": x.to, "t": 0.0, "life": hit.frames / 24.0, "low": true, "k": r.x * 1.3 / hit.wide })
	var solid: bool = x.kind in ["stone", "slag", "bomb"]
	for i in int(r.x * (0.7 if solid else 1.1)):
		var a := randf() * TAU
		var out := Vector2(cos(a), sin(a)) * sqrt(randf())
		if solid: _drops.add(x.to + out * r * 0.8, out * r * 0.5 - Vector2(0, 12), randf_range(0.3, 0.6), randf_range(3, 7), 1, 12.0)
		else: _drops.add(x.to + out * r * 0.35, out * r * 2.2 - Vector2(0, randf_range(30, 95)), randf_range(0.28, 0.45), randf_range(0.7, 1.7), 0, 0.0, 330.0, 2.0)
	_drops.paint = 0


static func shot_size(x: Dictionary) -> float:
	return BULK.get(x.kind, 1.0) * (1.3 if x.get("big") else 1.0)


func _path(x: Dictionary, t: float) -> Vector2:
	var p: Vector2 = x.from.lerp(x.to, t)
	if x.get("arc"): p.y -= sin(t * PI) * x.arc
	if x.get("lob"): p.y -= sin(t * PI) * (22.0 + x.from.distance_to(x.to) * 0.28)
	return p


# ---------------- drawing ----------------
## Light around a point, soft towards its edge.
func _glow(at: Vector2, r: float, color: Color) -> void:
	if _light == null:
		_light = GradientTexture2D.new()
		_light.gradient = Gradient.new()
		_light.gradient.set_color(0, Color.WHITE)
		_light.gradient.set_color(1, Color(1, 1, 1, 0))
		_light.fill = GradientTexture2D.FILL_RADIAL
		_light.fill_from = Vector2(0.5, 0.5)
		_light.fill_to = Vector2(1.0, 0.5)
	_air.draw_texture_rect(_light, Rect2(at - Vector2(r, r) * 1.3, Vector2(r, r) * 2.6), false, color)


func _oval(c: CanvasItem, at: Vector2, r: Vector2, color: Color, width := 0.0, dashed := false) -> void:
	c.draw_set_transform(at, 0.0, Vector2(1.0, r.y / r.x))
	if width <= 0.0: c.draw_circle(Vector2.ZERO, r.x, color)
	elif dashed:
		var n := maxi(12, int(r.x * 0.9))
		for i in n: c.draw_arc(Vector2.ZERO, r.x, TAU * i / n, TAU * (i + 0.6) / n, 4, color, width, true)
	else: c.draw_arc(Vector2.ZERO, r.x, 0, TAU, 48, color, width, true)
	c.draw_set_transform(Vector2.ZERO)


func _glyph(at: Vector2, light: float) -> void:
	var c := Color(GOLD, light)
	for r in [14.0, 11.4]: _oval(_floor, at, Vector2(r, r * 0.68), c, 0.7)
	_floor.draw_polyline(PackedVector2Array([at + Vector2(-4, 0), at + Vector2(0, -2.7), at + Vector2(4, 0), at + Vector2(0, 2.7), at + Vector2(-4, 0)]), c, 0.7, true)


func _draw_floor() -> void:
	if left > 0.0:  # a short screen: the map's sides fade into the dark
		for edge in [0.0, MAP.x]:
			var inner := absf(edge - 14.0)
			var clear := Color(Look.INK, 0.0)
			_floor.draw_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(inner, 0), Vector2(inner, MAP.y), Vector2(edge, MAP.y)]), PackedColorArray([Look.INK, clear, clear, Look.INK]))
	if s.is_empty(): return
	var kind := Siege.target_kind(aim.name) if aim else "none"
	var beat := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.005)
	var painted: Array = RealmMap.map_of(s.realm).start
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: continue
		var at := pad_art(i)
		var fits: bool = kind == "slot" or (kind == "back" and Siege.fits(s, aim.name, i))
		if fits:
			_oval(_floor, at, Vector2(18, 12), Color(GOLD, 0.22 + 0.2 * beat))
			_glyph(at, 1.0)
		elif s.realm > 0.0 or not painted.has(s.padIds[i]): _glyph(at, 0.65)  # realm 1's map has its first pads painted on
	for site in Siege.candidates(s):
		var at := site_art(site)
		_glyph(at, 0.25 + 0.35 * beat)
		_floor.draw_line(at - Vector2(3, 0), at + Vector2(3, 0), Color(GOLD, 0.9), 1.2, true)
		_floor.draw_line(at - Vector2(0, 3), at + Vector2(0, 3), Color(GOLD, 0.9), 1.2, true)
	# flat Traps lie on the road; a working Trap or Monument tints the ground it reaches
	for i in s.back.size():
		var f = s.back[i]
		if f == null or s.slots[i] != null: continue
		var name := Art.art_name(f.card.name)
		var at := pad_art(i)
		if not Siege.trap_on(f): _trap(_floor, "Face-down", i, at)
		elif Art.prop(name).get("flat"): _trap(_floor, name, i, at)
	for p in s.patches: _patch(p)
	for m in _marks:
		if m.kind == "spell" and m.piece.get("flat"): _cast(_floor, m)
	if picked >= 0:
		var on = J.nn(J.at(s.slots, picked), J.at(s.back, picked))
		if on: _range(pad_art(picked), Siege.trap_reach_of(s, on) if s.slots[picked] == null and not Siege.is_monument(s, on.card.name) else Siege.circle_of(s, on.card.name))
	if aim and (aim.pad >= 0 or aim.site >= 0):
		_range(pad_art(aim.pad) if aim.pad >= 0 else site_art(aim.site), _aimed(func(): return Siege.circle_of(s, aim.name)))
	for i in Omens.marked(s): _oval(_floor, pad_art(i), Vector2(23, 15), Color(AIM, 0.6 + 0.4 * beat), 1.6, true)
	var toy := Omens.toy(s)
	if toy >= 0: _oval(_floor, pad_art(toy), Vector2(22, 14.5), Color(GOLD, 0.28))
	if picked >= 0 and s.slots[picked] != null and Omens.other(s, s.slots[picked]) >= 0: _oval(_floor, pad_art(Omens.other(s, s.slots[picked])), Vector2(22, 14.5), Color(GOLD, 0.85), 1.2, true)
	if aim and Omens.on(s, "smith") and kind == "turret":
		for i in Omens.anvils(s, aim.name): _oval(_floor, pad_art(i), Vector2(23, 15), Color(GOLD, 0.35 + 0.4 * beat), 1.4, true)
	for i in ups():
		_oval(_floor, pad_art(i), Vector2(24, 16), Color(Look.GREEN, 0.25 + 0.2 * beat))
		_oval(_floor, pad_art(i), Vector2(24, 16), Color(Look.GREEN, 0.95), 1.3, true)
	if chosen: _draw_ways()
	for i in focus: _oval(_floor, pad_art(i), Vector2(20, 13), Color(AIM, 0.3 + 0.3 * beat))


func _range(at: Vector2, r: float) -> void:
	if r <= 0.0: return
	_oval(_floor, at, _reach(r), Color(GOLD, 0.10))
	_oval(_floor, at, _reach(r), Color(GOLD, 0.85), 0.8, true)


## Thorns that grew where a Seeded enemy died: tufts over a circle of road, more of them each wave.
func _patch(p: Dictionary) -> void:
	var piece := Art.prop("mark:patch")
	var r := _reach(Num.N.patchR)
	var n := mini(16, 7 + int(p.grow) * 2)
	var tufts := []
	for i in n:
		var at := Road.art(p) + Vector2.from_angle(i * 2.399963 + fmod(absf(p.uid), 7.0)) * r * 0.88 * sqrt((i + 0.5) / n)
		if _off_road(at) < 17.0: tufts.append([Road.of(s.realm).put(at), i])
	tufts.sort_custom(func(a, b): return a[0].y < b[0].y)
	for t in tufts: _stand(_floor, piece, (int(_now * FPS) + t[1] * 5) % int(piece.frames), t[0], 0.8)


## How high the ground is where something stands, in art units: the lowest place under its feet.
func ground(at: Vector2) -> float:
	var low := 1.0
	for off in [Vector2.ZERO, Vector2(4, 0), Vector2(-4, 0), Vector2(0, 3), Vector2(0, -3)]:
		var p: Vector2 = ((at + off) / MAP * Vector2(_high.get_size())).clamp(Vector2.ZERO, Vector2(_high.get_size() - Vector2i.ONE))
		low = minf(low, _high.get_pixel(int(p.x), int(p.y)).r)
	var ends: Array = Road.HEIGHT[int(s.realm)]
	return lerpf(ends[0], ends[1], low)


## Draws a picture with its foot on `at`, without the parts that something on the map stands in front of: a road's near bank, a rock, a
## tree, the wall. Everything on the map is drawn with this. What lies flat (on _floor) is hidden only by what rises above it.
func _stand(c: CanvasItem, piece: Dictionary, i: int, at: Vector2, k_ := 1.0, tint := Color.WHITE, thrown := Vector2.ZERO) -> void:
	if c != _air:  # ground.gdshader takes where the foot is and how high out of the tint again
		tint.r += 8.0 * (1.0 + (0.0 if c == _floor else roundf(at.y)))
		tint.g += 8.0 * roundf((ground(at) + 50.0) * 4.0)
	Art.draw_on(c, piece, i, at, k_, tint, thrown)


func _draw_units() -> void:
	if s.is_empty(): return
	var all: Array = []
	var twin := Omens.twin_spot(s, aim.name, aim.pad, aim.site) if aim else -1
	if twin >= 0: all.append([pad_art(twin).y + 4.0, _ghost.bind(aim.name, pad_art(twin))])
	for i in s.slots.size():
		var at := _where(i)
		if s.slots[i] != null: all.append([at.y + 4.0, _draw_turret.bind(i, at)])
		elif s.back[i] != null and Siege.trap_on(s.back[i]): all.append([at.y + 2.0, _draw_fort.bind(i, at)])
	for e in standing():
		var m = _seen.get(e.id)
		if m and not _hidden(m): all.append([m.at.y, _draw_foe.bind(e, m)])
	if s.ownHedge:
		if _hedge.x != s.ownHedge.uid: _hedge = Vector2(s.ownHedge.uid, _now)
		var piece := Art.prop("spell:Hedge Laying")
		for way in range(RealmMap.map_of(s.realm).paths.size()).map(_run.bind(s.ownHedge.y)):
			all.append([way[0].y, _stand.bind(_units, piece, mini(HEDGE, int((_now - _hedge.y) * FPS)), way[0], 0.6)])
	else: _hedge.x = -1.0
	if s.hedge:  # the Hayward's
		var clips: Dictionary = Art.prop("Thorn Hedge").clips
		for way in _across(s.hedge.y): all.append([way[0].y, _stand.bind(_units, clips["i" + way[1]], int(_now * FPS) % 24, way[0])])
	for h in Heroes.hedges(s):
		var at := Road.of(s.realm).at(int(h.path), h.at)
		var by := Road.of(s.realm).at(int(h.path), h.at - 1.0, 0.0) - Road.of(s.realm).at(int(h.path), h.at + 1.0, 0.0)
		all.append([at.y, _stand.bind(_units, Art.prop("Thorn Hedge").clips["i" + _turn(by)], int(_now * FPS) % 24, at, minf(1.15, 0.7 + 0.05 * h.grow))])
	var fuse := Art.prop("spell:Slow Match")
	for c in s.hero.get("charges", []):
		var at := Road.of(s.realm).at(int(c.path), c.at)
		all.append([at.y, _stand.bind(_units, fuse, (int(_now * 6.0) + int(c.at)) % 3, at, 0.55)])
	for x in s.matches:
		var at := _road(x)
		all.append([at.y, _stand.bind(_units, fuse, int(_now * 6.0) % 3, at)])
	var fire := Art.prop("spell:Burn Line")
	for f in s.fires:
		for way in _across(f.y): all.append([way[0].y, _stand.bind(_units, fire, int(_now * FPS) % int(fire.frames), way[0])])
	for m in _marks: if m.get("low"): all.append([m.at.y, _cast.bind(_units, m)])  # where a shot lands: behind what stands in front of it
	if s.hero.get("clock"):
		var at := _clock_at()
		all.append([at.y, _draw_clock.bind(at)])
	if (Heroes.here(s) and not _flies()) or s.hero.get("fell"):
		var at: Vector2 = _hero.at if _hero.at != Vector2.INF else _hero_at()
		all.append([maxf(at.y, _hero.before), _draw_hero.bind(at)])
	all.sort_custom(func(a, b): return a[0] < b[0])
	for a in all: a[1].call()


func _draw_turret(i: int, at: Vector2) -> void:
	_draw_building(i, at)
	if s.slots[i].get("snowed", -1.0) > s.t: _mark("snow", at, 1.0)  # The Drift buried it


func _draw_building(i: int, at: Vector2) -> void:
	var t: Dictionary = s.slots[i]
	var piece := Art.turret(t.card.name)
	if piece.is_empty():
		_token(t.card.name, at)
		return
	if piece.has("turn"):
		var turned: float = (_now - _towers.get(t.uid, -9.0)) * FPS
		var kick: Dictionary = _kicks.get(t.uid, {})
		if kick and _now - kick.t < KICK: at += kick.by * (1.0 - (_now - kick.t) / KICK)
		_stand(_units, piece, _turned(piece, _turns.get(t.uid, { "row": 0.0 }).row, _column(piece, turned)), at, 1.0, _dim(i))
		return
	if piece.has("clips"):
		for c in piece.clips.values(): Art.tex_soon(c.file)
		var fired: float = (_now - _towers.get(t.uid, -9.0)) * FPS
		_stand(_units, piece.clips["a" if fired < 24.0 else "i"], int(fired if fired < 24.0 else _now * FPS + t.uid * 5.0) % 24, at, 1.0, _dim(i))
		return
	var since: float = (_now - _towers.get(t.uid, -9.0)) * FPS
	var frame: int = int(piece.idle) + int(since) if since < piece.fire else (int(_now * FPS) + int(t.uid) * 5) % int(piece.idle)
	_stand(_units, piece, frame, at, 1.0, _dim(i))


## Where a turret is drawn: on its pad, or on the way there while two swap places.
func _where(i: int) -> Vector2:
	var at := pad_art(i)
	var m = _moves.get(i)
	if m == null: return at
	var t: float = (_now - m.t) / GLIDE
	if t >= 1.0:
		_moves.erase(i)
		return at
	var from := pad_art(m.from)
	return from.lerp(at, smoothstep(0.0, 1.0, t)) - Vector2(0, 14.0 * sin(PI * t))


## The twin that the turret under your finger will bring.
func _ghost(name: String, at: Vector2) -> void:
	var piece := Art.turret(name)
	_oval(_units, at, Vector2(20, 13), Color(GOLD, 0.9), 1.2, true)
	if piece.is_empty(): _token(name, at)
	else: _stand(_units, piece if piece.has("turn") or not piece.has("clips") else piece.clips["i"], 0, at, 1.0, Color(1, 1, 1, 0.55))


func _dim(pad: int) -> Color:
	var lit := focus if focus else ups()
	return Color(0.45, 0.45, 0.5) if lit and not lit.has(pad) else Color.WHITE


## The pads where the card being dragged levels up what stands there.
func ups() -> Array:
	if not aim: return []
	return range(s.slots.size()).filter(func(i): return Siege.levels_up(s, aim.name, i))


func _draw_fort(i: int, at: Vector2) -> void:
	var name := Art.art_name(s.back[i].card.name)
	var piece := Art.prop(name)
	if piece.is_empty(): _token(name, at)
	elif not piece.get("flat"): _trap(_units, name, i, at)


## A Trap or Monument: it works when its timer runs out, and stands still in between. Walls turn with the road.
func _trap(c: CanvasItem, name: String, i: int, at: Vector2) -> void:
	var f: Dictionary = s.back[i]
	var clips: Dictionary = Art.prop(name).clips
	var on := Siege.trap_on(f)
	var m: Dictionary = _traps.get_or_add(f.uid, { "on": on, "t": f.get("t", 0.0), "at": -9.0 })
	if on and (not m.on or f.get("t", 0.0) < m.t and not Siege.bursts(Siege.fx_of(s, f.card.name))): m.at = _now  # a Burst tells itself
	m.on = on
	m.t = f.get("t", 0.0)
	var way := _way(int(s.padIds[i])) if clips.has("i1") else ""
	var since: float = (_now - m.at) * FPS
	var works := on and since < 24.0
	for clip in ["i" + way, "a" + way]: Art.tex_soon(clips[clip].file)
	_stand(c, clips[("a" if works else "i") + way], int(since if works else _now * FPS + f.uid * 5.0) % 24, at, 1.0, _dim(i))


## How far a point is from the middle of the nearest road.
func _off_road(at: Vector2) -> float:
	var best := INF
	for path in RealmMap.map_of(s.realm).paths:
		for i in path.size() - 1: best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Road.art(path[i]), Road.art(path[i + 1]))))
	return best


## Which way the road runs at a building place: "" towards you, "1" to the left, "2" to the right.
func _way(site: int) -> String:
	var stops: Array = RealmMap.pad_stops(RealmMap.map_of(s.realm))[site]
	return _run(int(stops[0].path), stops[0].at)[1] if stops else ""


## Where a road is with this much of it left, and which way it runs there.
func _run(path: int, left: float) -> Array:
	var road := Road.of(s.realm)
	return [road.at(path, left), _turn(road.at(path, maxf(0.0, left - 2.0)) - road.at(path, left + 2.0))]


static func _turn(run: Vector2) -> String:
	run = run.normalized()
	return "2" if run.x > 0.45 else "1" if run.x < -0.45 else ""


## Where a line across the map at height `y` of the rules meets each road, and which way the road runs there.
func _across(y: float) -> Array:
	var out := []
	for path in RealmMap.map_of(s.realm).paths:
		for i in path.size() - 1:
			if path[i].y < y or path[i + 1].y >= y: continue
			var x: float = lerpf(path[i].x, path[i + 1].x, (path[i].y - y) / (path[i].y - path[i + 1].y))
			out.append([_road({ "x": x, "y": y }), _turn(Road.art(path[i + 1]) - Road.art(path[i]))])
	return out


## Something with no picture of its own on the map: its card's picture on a bronze disc.
func _token(name: String, at: Vector2) -> void:
	_oval(_units, at, Vector2(15, 10), Look.INK)
	var t := Art.card(name)
	if t: _units.draw_texture_rect(t, Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), false)
	_units.draw_rect(Rect2(at + Vector2(-13, -26), Vector2(26, 23.4)), Look.BRONZE, false, 1.0)


func _draw_foe(e: Dictionary, m: Dictionary) -> void:
	var deep := Siege.under(s, e) and not Omens.away(s, e)
	var piece: Dictionary = Art.man.foes["Burrow"] if deep and e.get("down") == null else Art.foe(e, s.realm)
	var frame := int(_now * 6.0 + e.id) % int(piece.frames)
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
	else: _oval(_units, m.at, Vector2(piece.tall * 0.42, piece.tall * 0.2) * _size(e), Color(0, 0, 0, 0.35))
	var big := _size(e)
	var tint := Color.WHITE
	if m.on.soak: tint = Color(0.72, 0.92, 1.12)
	if m.on.chill: tint = Color(0.78, 0.92, 1.18)
	if e.get("elite"): tint = Color(1.25, 1.02, 0.7)
	var ice: bool = m.on.ice
	if ice: tint = Color(0.62, 0.86, 1.25)
	tint = tint * (1.0 + m.flash * _bright(0.8))
	tint.a = clampf((100.0 - e.y) / 4.0, 0.0, 1.0)
	if e.get("elite"): _oval(_units, m.at, Vector2(13, 8), Color(GOLD, 0.22))
	if m.on.drag: _oval(_units, m.at, Vector2(9, 5.4) * big, Color(0.5, 0.95, 0.92, 0.55), 0.9)
	var on: Dictionary = m.on
	var size: float = clampf(tall / 22.0, 1.2, 3.0) if Siege.big(e) else big * 0.6 if e.get("shard") else big
	if not deep and on.thorns and on.soak and on.stun: _mark("mire", m.at, size)  # it stands in the mud
	if e.get("rope"): _rope(e, m)
	if on.beaten:  # beaten, until the others pull him up
		_oval(_units, m.at, Vector2(12, 7) * big, Color(0, 0, 0, 0.35))
		_stand(_units, piece, 0, m.at, big, tint.darkened(0.35), Vector2(1.45, 2.0))
		return
	if m.push and not m.push.by and not deep:
		var t: float = m.push.t / m.push.life
		var heavy := 0.35 if Siege.big(e) else 1.0
		var hop: float = sin(PI * minf(1.0, t * 1.25)) * clampf(3.0 + m.push.far * 0.3, 4.0, 9.0) * heavy if t < 0.8 else 0.0
		var lean: float = (clampf((m.at.x - m.push.at.x) * 0.05, -0.5, 0.5) + 0.22 * m.push.side) * (1.0 - t) * heavy * (1.0 if m.push.back else 0.4)
		_oval(_units, m.at, Vector2(9, 5) * big, Color(0, 0, 0, 0.35))
		_stand(_units, piece, frame, m.at, big, tint, Vector2(lean, hop))
	elif on.lies:  # on its back, and up again at the end
		var lies := clampf((e.downUntil - s.t) * 4.0, 0.0, 1.0) * clampf((s.t - e.downUntil + Omens.LIE) * 6.0, 0.0, 1.0)
		_stand(_units, piece, frame, m.at, big, tint.lerp(Color(0.5, 0.55, 0.65, tint.a), lies), Vector2(1.45 * lies * (1.0 if int(e.id) % 2 else -1.0), 0.0))
	else: _stand(_units, piece, frame, m.at, big, tint)
	if deep or e.get("gone") or on.lies: return
	if ice:
		_mark("ice", m.at, tall / 24.0 * big)
		return
	if on.chill: _mark("chill", m.at, size)
	if on.scorch: _mark("scorch", m.at, size)
	var blaze := size * (0.8 + 0.2 * Fire.heat(s, e))  # a fire that has built is up to 1.8 times as tall
	if on.thorns and on.burn: _mark("briarfire", m.at, blaze)
	elif on.burn: _mark("burn", m.at, blaze)
	elif on.thorns: _mark("thorns", m.at, size)
	if on.cinder: _mark("cinder", m.at, size)
	if on.seeded: _mark("seeded", m.at, size)


## The rope between three miners: from each to the next one on it.
func _rope(e: Dictionary, m: Dictionary) -> void:
	var next = null
	for x in Siege.alive(s): if x.get("rope") == e.rope and x.id > e.id and _seen.has(x.id) and (next == null or x.id < next.id): next = x
	if next == null: return
	var a: Vector2 = m.at - Vector2(0, 7)
	var b: Vector2 = _seen[next.id].at - Vector2(0, 7)
	var line := PackedVector2Array()
	for i in 9: line.append(a.lerp(b, i / 8.0) + Vector2(0, sin(PI * i / 8.0) * 5.0))
	_units.draw_polyline(line, Color(0.10, 0.07, 0.05, 0.8), 1.7, true)
	_units.draw_polyline(line, Color(0.72, 0.58, 0.38), 0.9, true)


## What a status looks like on an enemy.
func _mark(name: String, at: Vector2, size: float) -> void:
	var piece := Art.prop("mark:" + name)
	_stand(_units, piece, int(_now * FPS + at.x) % int(piece.frames), at, size)


## Where the hero looks, and which motion they are in: at the enemy they hit, else where they walk, else at the next enemy.
func _turn_hero(dt: float) -> void:
	_wisp.t = minf(_wisp.life, _wisp.t + dt)
	var away: bool = not Heroes.healing(s).is_empty()
	if away != _wisp.home:
		var from: Vector2 = KEEP if not away or _hero.at == Vector2.INF else _hero.at - Vector2(0, 14)
		_wisp = { "home": away, "from": from, "t": 0.0, "life": clampf(from.distance_to(KEEP if away else _hero_at()) / 170.0, 0.45, 1.5) }
		_turns_to_light(from if away else KEEP)
	if not Heroes.here(s):
		if not s.hero.get("fell"): _hero.at = Vector2.INF
		return
	var to := _hero_at()
	if _hero.at == Vector2.INF or _hero.at.distance_to(to) > 60.0: _hero.at = to
	var was: Vector2 = _hero.at
	_hero.at = was.lerp(to, 1.0 - exp(-dt * 14.0))
	if dt <= 0.0: return
	var by: Vector2 = _hero.at - was
	var pace: float = by.length() / dt
	_hero.walk = move_toward(_hero.walk, 1.0 if pace > 3.0 else 0.0, dt * 8.0)
	var piece := figure(s.heroId)
	_hero.step += Vector2(by.x, by.y / sin(TILT)).length() / piece.get("turn", {}).get("w", {}).get("v", piece.pace) * FPS
	var foe = null
	if _now - _hero.hit < HIT_FOR and _seen.has(_hero.foe): foe = _seen[_hero.foe].at
	elif _hero.walk <= 0.0: foe = _next_foe()
	var look: Vector2 = foe - _hero.at if foe != null else by if pace > 3.0 else Vector2.ZERO
	if look != Vector2.ZERO: _hero.want = toward(look)
	elif _hero.walk <= 0.0: _hero.want = 0.0
	var off := fposmod(_hero.want - _hero.row + 4.0, 8.0) - 4.0
	_hero.row = fposmod(_hero.row + clampf(off * (1.0 - exp(-dt * 14.0)), -dt * 14.0, dt * 14.0), 8.0)
	if pace > 3.0: _hero.clip = "w0" if absf(by.x) < absf(by.y) * 0.75 else "w1" if by.x < 0.0 else "w2"


func _turns_to_light(at: Vector2) -> void:
	_marks.append({ "kind": "flash", "at": at, "t": 0.0, "life": 0.35, "c": GOLD, "r": 15.0 })
	_marks.append({ "kind": "ring", "at": at, "r": Vector2(20, 13), "t": 0.0, "life": 0.5, "c": GOLD })


func _flies() -> bool:
	return _wisp.t < _wisp.life


## Where the light is, a share of its flight on: in an arc, slower at both ends.
func _wisp_at(part: float) -> Vector2:
	var to: Vector2 = KEEP if _wisp.home else _hero_at() - Vector2(0, 14)
	return _wisp.from.lerp(to, smoothstep(0.0, 1.0, part)) - Vector2(0, sin(part * PI) * (10.0 + _wisp.from.distance_to(to) * 0.16))


func _draw_wisp() -> void:
	if not s.hero.on or not (_wisp.home or _flies()): return
	var part: float = _wisp.t / _wisp.life
	if _flies():
		for i in range(9, 0, -1): _glow(_wisp_at(maxf(0.0, part - i * 0.028)), 8.5 - i * 0.7, Color(GOLD, 0.42 - i * 0.04))
	var at := _wisp_at(part) + (Vector2.ZERO if _flies() or Prefs.v.calm else Vector2(sin(_now * 1.3) * 2.2, sin(_now * 2.1) * 1.6))
	var beat := 1.0 + 0.1 * sin(_now * 3.0)
	_glow(at, 17.0 * beat, Color(GOLD, 0.5))
	_glow(at, 8.0 * beat, Color(1.0, 0.9, 0.62, 0.95))
	_glow(at, 4.2, Color.WHITE)
	_glow(at, 3.0, Color.WHITE)


## Over the gate: how far the hero is with healing, and when they are back.
func _draw_healing() -> void:
	var how := Heroes.healing(s)
	if not how or _flies(): return
	_bar(px(KEEP - Vector2(0, 17)), 168.0, 17.0, how.part, Look.GOLD)
	_text(px(KEEP - Vector2(0, 19.5)), how.left, 38, Look.PAPER)


## Where the enemy closest to the hero is.
func _next_foe() -> Variant:
	var best = null
	for e in Siege.live(s):
		var m = _seen.get(e.id)
		if m and (best == null or m.at.distance_to(_hero.at) < best.distance_to(_hero.at)): best = m.at
	return best


static func figure(id: String) -> Dictionary:
	var own := Art.prop("hero:" + id)
	return own if own else Art.prop("hero:tallow")


func _draw_hero(at: Vector2) -> void:
	var big := Omens.TALL if Omens.on(s, "star") else 1.0
	_oval(_units, at, Vector2(22, 13) * big, Color(1.0, 0.8, 0.42, 0.13))
	var since: float = _now - _hero.hit
	var piece := figure(s.heroId)
	if s.hero.get("fell"):  # Pell, until they get up
		var d = piece.get("turn", {}).get("d")
		if d: _stand(_units, d, roundi(_hero.row * d.rows / 8.0) % int(d.rows) * int(d.cols) + mini(int(d.cols) - 1, _when(d, minf(d.length - 1.0, (_now - _hero.fell) * FPS))), at, big)
		return
	var hits: bool = since < HIT_FOR or (since < 1.0 and _hero.walk <= 0.0)
	var motion := "h" if hits else "w" if _hero.walk > 0.0 else "i"
	var frame: float = since * FPS if hits else _hero.step if motion == "w" else _now * FPS
	var sheet = piece.get("turn", {}).get(motion)
	if sheet and hits: frame += maxf(0.0, sheet.frames[sheet.shot] - WIND_UP)  # the last of the swing; then it hits
	if sheet: return _stand(_units, sheet, roundi(_hero.row * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + _when(sheet, frame), at, big)
	_stand(_units, piece.clips[_hero.clip if motion == "w" else motion], int(frame) % 24, at, big)


## The column of a sheet at a frame of its motion: `frames` says when each one begins.
static func _when(sheet: Dictionary, frame: float) -> int:
	frame = fmod(frame, sheet.length)
	var c := 0
	while c + 1 < sheet.frames.size() and frame >= sheet.frames[c + 1]: c += 1
	return c


func _cast(c: CanvasItem, m: Dictionary) -> void:
	_stand(c, m.piece, mini(int(m.piece.frames) - 1, int(m.t / m.life * m.piece.frames)), m.at, m.get("k", 1.0), Color(1, 1, 1, 0.85 * minf(1.0, 3.0 * (1.0 - m.t / m.life)) if m.get("low") else 1.0))


func _draw_air() -> void:
	if s.is_empty(): return
	_draw_wisp()
	for r in s.rains:
		var piece := Art.prop("spell:" + r.name)
		if piece.has("fps"): Art.draw_on(_air, piece, int(_now * FPS) % int(piece.frames), _road(r.at) if r.get("at") is Dictionary else Vector2(130, 170), _fit(piece, _reach(r.r)) if r.get("r") else 1.5)
	for x in _shots:
		if not x.has("p") or x.kind == "blow" or x.get("way") == "around": continue
		var dir: Vector2 = (_path(x, minf(1.0, x.t / x.life + 0.04)) - _path(x, x.t / x.life)).normalized()
		if x.kind in ["card", "flask", "falcon"]:
			_draw_thrown(x, dir)
			continue
		var size_ := shot_size(x)
		var hue: Color = HUE.get(x.kind, Look.PAPER)
		if x.lob: _oval(_air, x.from.lerp(x.to, minf(1.0, x.t / x.life)), Vector2(6, 3.6) * size_, Color(0, 0, 0, 0.28))  # its shadow runs along the ground
		else: _air.draw_line(_path(x, maxf(0.0, x.t / x.life - 0.22)), x.p, Color(hue, 0.45), 1.3 * size_)
		_glow(x.p, 8.0 * size_, Color(hue, 0.5 if x.kind in HUE else 0.22))
		var spin := int(_now * 26.0) if x.kind == "pick" else 0  # a thrown pick turns over and over
		Art.draw_on(_air, Art.prop(SHOT.get(x.kind, "")), posmod(spin + roundi(atan2(-dir.y / sin(TILT), dir.x) / PI * 8.0), 16), x.p, size_, Color(0.78, 1.12, 1.2) if x.kind == "water" else Color.WHITE)
	for m in _marks:
		var t: float = m.t / m.life
		if m.kind == "ring": _oval(_air, m.at, m.r * (t if m.get("grows") else 0.55 + 0.45 * sqrt(t)), Color(m.get("c", AIM), 0.95 - 0.5 * t if m.get("grows") else 0.9 * (1.0 - t)), 1.6)
		elif m.kind == "flash":
			_glow(m.at, m.r * (1.2 + t), Color(m.c, _bright(0.9) * (1.0 - t)))
			_glow(m.at, m.r * 0.6, Color(1, 1, 1, _bright(1.0) * (1.0 - t)))
		elif m.kind == "spell" and not m.piece.get("flat") and not m.get("low"): _cast(_air, m)
		elif m.kind == "rope": if _seen.has(m.id): _air.draw_line(m.at, _seen[m.id].at - Vector2(0, 8), Color(0.62, 0.5, 0.34, 1.0 - t * t), 1.2, true)
		elif m.kind == "falcon": _draw_falcon(m.at.lerp(_glove(), t) - Vector2(0, sin(t * PI) * 22.0), _glove() - m.at)
		elif m.kind == "swell":
			var y := 353.0 * (1.0 - t)
			_air.draw_rect(Rect2(0, y, 260, 40), Color(0.44, 0.88, 0.77, 0.30 * (1.0 - t)))
			_air.draw_line(Vector2(0, y), Vector2(260, y), Color(0.85, 1.0, 0.97, 0.7 * (1.0 - t)), 1.5)
	if aim and Siege.target_kind(aim.name) == "none": _draw_aim()


## What a hero throws that is no shot of a turret: a discarded card, a flask, the falcon.
func _draw_thrown(x: Dictionary, dir: Vector2) -> void:
	match x.kind:
		"falcon": _draw_falcon(x.p, dir)
		"flask":
			var c: Color = FLASK[x.what]
			_glow(x.p, 13.0, Color(c, 0.55))
			_air.draw_circle(x.p, 3.6, c.darkened(0.25))
			_air.draw_circle(x.p + Vector2(-1.1, -1.2), 1.3, Color(1, 1, 1, 0.75))
			_air.draw_line(x.p, x.p + Vector2.from_angle(x.t * 16.0) * 6.4, c.lightened(0.45), 2.0)
		"card":
			_glow(x.p, 12.0, Color(GOLD, 0.45))
			_air.draw_set_transform(x.p, x.t * 15.0, Vector2.ONE * (1.3 if x.big else 1.0))
			_air.draw_rect(Rect2(-4.6, -6.4, 9.2, 12.8), Look.GOLD)
			_air.draw_texture_rect(Art.card(x.what), Rect2(-3.8, -5.6, 7.6, 11.2), false)
			_air.draw_set_transform(Vector2.ZERO)


## In flight, seen from the side it flies to.
func _draw_falcon(at: Vector2, dir: Vector2) -> void:
	var sheet = Art.prop("hero:bird").get("turn", {}).get("w")
	if not sheet: return
	_oval(_air, at + Vector2(0, 26), Vector2(6, 3.4), Color(0, 0, 0, 0.22))
	Art.draw_on(_air, sheet, roundi(toward(dir) * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + int(_now * 26.0) % int(sheet.cols), at)


## Odile's clockwork: at the enemy it shot last, and at rest it ticks.
func _draw_clock(at: Vector2) -> void:
	var turn: Dictionary = Art.prop("hero:clockwork").get("turn", {})
	if not turn: return
	var since: float = _now - _clock.hit
	var sheet: Dictionary = turn.h if since < 0.5 else turn.i
	_stand(_units, sheet, roundi(_clock.row * sheet.rows / 8.0) % int(sheet.rows) * int(sheet.cols) + _when(sheet, since * FPS if since < 0.5 else _now * FPS), at)


## A number of the very card that is being dragged.
func _aimed(what: Callable) -> Variant:
	return Imbue.read(aim.get("card", {}), what)


func _draw_aim() -> void:
	var at = spot(aim.at)
	if at == null: return
	var hit: Array = []
	match Siege.spell_aim(aim.name):
		"area":
			var r: float = _aimed(func(): return Siege.aim_radius(s, aim.name))
			_oval(_air, _road(at), _reach(r), Color(AIM, 0.14))
			_oval(_air, _road(at), _reach(r), AIM, 0.9, true)
			hit = Siege.in_area(s, at, r)
		"enemy":
			var e = Siege.enemy_at(s, at)
			if e: hit = [e]
		_: _air.draw_rect(Rect2(2, 2, 256, 330), Color(AIM, 0.55), false, 1.6)
	aim.count = hit.size() if Siege.spell_aim(aim.name) != "map" else Siege.live(s).size()
	for e in hit:
		var m = _seen.get(e.id)
		if m: _oval(_air, m.at, Vector2(12, 7.4), AIM, 1.0)


## Bars, numbers and words, in screen pixels.
func _draw_over() -> void:
	if s.is_empty(): return
	for e in standing():
		var m = _seen.get(e.id)
		if m == null or _hidden(m) or Siege.big(e) or Siege.under(s, e) and (m.on.lies or not Omens.down(s, e)): continue
		var tall: float = Art.foe(e, s.realm).tall * _size(e)
		var at := px(m.at - Vector2(0, tall + 3.0))
		var wide := 92.0 if e.get("elite") else 62.0
		if health(e) < 1.0: _bar(at, wide, 9.0, health(e), Look.GOLD if e.get("elite") else Look.CORAL)
		var pips := []
		for st in Words.STATUS:
			if m.on.get(st): pips.append(st)
		for i in pips.size(): _over.draw_texture_rect(Art.icon(pips[i]), Rect2(at + Vector2((i - pips.size() * 0.5) * 30.0, -38), Vector2(28, 28)), false)
	for i in s.slots.size(): _draw_pad(i)
	for i in Omens.marked(s): _swaps(pad_px(i) - Vector2(0, _bob()))
	for i in ups(): if aim.pad != i: _arrow(pad_px(i) - Vector2(0, _bob()), Look.GREEN)
	_draw_healing()
	if Heroes.here(s) and not _flies() and s.hero.hp < s.hero.max: _bar(px(_hero_at() - Vector2(0, 36.0 * (Omens.TALL if Omens.on(s, "star") else 1.0))), 84.0, 11.0, s.hero.hp / s.hero.max, Look.GOLD)
	for m in _marks:
		if m.kind != "num" and m.kind != "word": continue
		var t: float = m.t / m.life
		var big: bool = m.kind == "word"
		_text(px(m.at) - Vector2(0, 60.0 * t), m.text, 44 if big else 34, Color(m.c, 1.0 - t * t))
	if aim and aim.get("count", -1) >= 0 and Siege.target_kind(aim.name) == "none" and spot(aim.at) != null:
		var chip: Array = Words.chips(s, aim.name, -1.0, aim.get("card", {})).filter(func(c): return c.icon == "spell")
		if chip: _text(aim.at + Vector2(0, -190), "%s × %d" % [chip[0].t, aim.count], 52, AIM if aim.count else Look.DIM)


func _bob() -> float:
	return 47 * k + (0.0 if Prefs.v.calm else 9.0 * sin(Time.get_ticks_msec() * 0.006))


## A level's number. An evolved building's is gold and has wings.
func _level(at: Vector2, words: String, evolved: bool) -> void:
	if not evolved:
		_over.draw_circle(at, 26, Look.INK, true, -1.0, true)
		_over.draw_arc(at, 26, 0, TAU, 32, Look.GOLD, 4, true)
		_text(at + Vector2(0, 13), words, 36, Look.GOLD)
		return
	for side in [-1.0, 1.0]:
		_over.draw_colored_polygon(PackedVector2Array([Vector2(20, -20), Vector2(50, -26), Vector2(38, 0), Vector2(50, 22), Vector2(20, 20)].map(func(p): return at + p * Vector2(side, 1.0))), Look.GOLD)
	_over.draw_circle(at, 34, Look.INK, true, -1.0, true)
	_over.draw_circle(at, 30, Look.GOLD, true, -1.0, true)
	_over.draw_string(Look.bold, at + Vector2(-Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x * 0.5, 13), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Look.INK)


## An arrow up: green over what a card levels up, gold over what can evolve.
func _arrow(at: Vector2, color: Color) -> void:
	_over.draw_circle(at, 37, Look.INK, true, -1.0, true)
	_over.draw_circle(at, 32, color, true, -1.0, true)
	for y in [-4.0, 11.0]: _over.draw_polyline(PackedVector2Array([at + Vector2(-14, y), at + Vector2(0, y - 13), at + Vector2(14, y)]), Look.INK, 7.0, true)


## Two arrows, over turrets that swap places with the next wave.
func _swaps(at: Vector2) -> void:
	_over.draw_circle(at, 37, Look.INK, true, -1.0, true)
	_over.draw_circle(at, 32, AIM, true, -1.0, true)
	for side in [-1.0, 1.0]:
		var tip := at + Vector2(19.0 * side, 8.0 * side)
		_over.draw_line(tip - Vector2(36.0 * side, 0), tip, Look.INK, 6.0, true)
		_over.draw_polyline(PackedVector2Array([tip + Vector2(-10.0 * side, -9), tip, tip + Vector2(-10.0 * side, 9)]), Look.INK, 6.0, true)


func _draw_pad(i: int) -> void:
	var t = s.slots[i]
	var f = s.back[i]
	var on = J.nn(t, f)
	if on == null: return
	var at := pad_px(i) + Vector2(0, 13 * k)
	var parts := []
	if _moves.has(i): return
	if t and t.get("restUntil", 0.0) > s.t: parts = [["asleep", "%ds" % ceili(t.restUntil - s.t)]]
	elif t: parts = [["damage", _nums.get(i, ""), GOLD if Omens.toy(s) == i else Look.PAPER]]
	elif Siege.trap_on(f): parts = [["timer", Words.waves(f.left)]]
	else: parts = [["asleep", J.s(Siege.waves_to_go(s, f))], ["timer", Words.waves(f.left)]]
	var gear: Array = t.equips if t else J.arr(f.get("gear"))
	if gear: parts.append(["equip", str(gear.size())])
	_row(at, parts)
	if on.lvl > 1.0:
		_level(pad_px(i) + Vector2(-15 * k, -4 * k), J.s(on.lvl), Evo.is_form(on.card.name))
	if not aim and Evo.ready(on): _arrow(pad_px(i) - Vector2(0, _bob()), Look.GOLD)
	if t and t.hp < t.max: _bar(pad_px(i) + Vector2(0, 6.6 * k), 110.0, 11.0, t.hp / t.max, Look.GREEN if t.hp > t.max * 0.35 else Look.CORAL)
	if aim and aim.pad == i:
		var p = _aimed(func(): return Siege.drop_preview(s, i, aim.name))
		if p == null: return
		var same: bool = p.nowIn == p.afterIn
		var text := "Replaces %s" % on.card.name if p.replace else (("Evolve" if on.lvl + 1.0 >= Evo.at and Evo.forms(on.card.name) else "Level up") if Evo.same(on, aim.name) else "Attach")
		var y := pad_px(i) - Vector2(0, 58 * k)
		_text(y, text, 40, Look.GOLD)
		if same: _text(y + Vector2(0, 46), "%s → %s" % [Look.short(p.now), Look.short(p.after)], 44, Look.GREEN if p.after >= p.now else Look.CORAL)


func _bar(at: Vector2, w: float, h: float, part: float, color: Color) -> void:
	var r := Rect2(at - Vector2(w * 0.5, 0), Vector2(w, h))
	_over.draw_rect(r.grow(2.5), Color(0.02, 0.05, 0.08, 0.85))
	r.size.x *= clampf(part, 0.0, 1.0)
	_over.draw_rect(r, color)


## Icons with numbers, on one dark strip.
func _row(at: Vector2, parts: Array) -> void:
	var w := 14.0
	for p in parts: w += 36.0 + Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0
	var x := at.x - w * 0.5
	_over.draw_style_box(_strip(), Rect2(x, at.y - 21, w, 42))
	x += 9.0
	for p in parts:
		_over.draw_texture_rect(Art.icon(p[0]), Rect2(x, at.y - 16, 32, 32), false)
		x += 36.0
		_over.draw_string(Look.bold, Vector2(x, at.y + 11), p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, p[2] if p.size() > 2 else Look.PAPER)
		x += Look.bold.get_string_size(p[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 12.0


static var _strip_box: StyleBoxFlat
static func _strip() -> StyleBoxFlat:
	if _strip_box == null: _strip_box = Look.box(Color(0.04, 0.08, 0.12, 0.78), Color.TRANSPARENT, 0, 12)
	return _strip_box


func _text(at: Vector2, text: String, size_: int, color: Color) -> void:
	var w := Look.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_).x
	var p := Vector2(clampf(at.x - w * 0.5, 16.0, size.x - w - 16.0), at.y)
	_over.draw_string_outline(Look.bold, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, 10, Color(0.02, 0.05, 0.08, color.a))
	_over.draw_string(Look.bold, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_, color)
