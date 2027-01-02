class_name Walkers
## Bargains that leave their pad: the building goes where its bargain sends it, and the pad stays its own. Where it is now is "at", a place
## on the map like that of a pad, which Lane.pad_at() gives for its pad.

const PACE := 9.0  ## map units a second
const ENDS := [12.0, 78.0]  ## how much of the road is left where one that goes up and down turns around


static func walk(s: Dictionary, on: Dictionary, pad: int, how: String, dt: float) -> void:
	if not on.has("at"):
		on.at = Lane.pad_at(s, pad).duplicate()
		on.trail = { "path": 0.0, "left": Lane.stop_of(s, pad), "way": -1.0 }
	var to = _road(s, on, dt) if how == "road" else _prey(s, on, how)
	if to != null: _step(on, to, PACE * dt)


## Up the road and down again.
static func _road(s: Dictionary, on: Dictionary, dt: float) -> Dictionary:
	var trail: Dictionary = on.trail
	var goal := Heroes.point(s, trail.path, trail.left)
	if RealmMap.gap(on.at, goal, Num.N.laneWidth) > 3.0: return goal  # it gets back to the road first
	trail.left += trail.way * PACE * dt
	if trail.left <= ENDS[0]: trail.way = 1.0
	elif trail.left >= ENDS[1]: trail.way = -1.0
	return Heroes.point(s, trail.path, trail.left)


## The place of the enemy it goes for, or null when nobody is there.
static func _prey(s: Dictionary, on: Dictionary, how: String) -> Variant:
	var foes := Lane.live(s).filter(func(e): return e.y < Lane.top(s, e) - 8.0)
	if not foes: return null
	match how:
		"front": return Lane.ep(s, J.sort(foes, func(a, b): return a.y - b.y)[0])
		"crowd": return Lane.ep(s, Frost.crowded(s, foes))
	var ice := foes.filter(func(e): return Frost.frozen(s, e))
	var close := func(a, b): return RealmMap.gap(Lane.ep(s, a), on.at, Num.N.laneWidth) - RealmMap.gap(Lane.ep(s, b), on.at, Num.N.laneWidth)
	return Lane.ep(s, J.sort(ice if ice else foes, close)[0])


static func _step(on: Dictionary, to: Dictionary, far: float) -> void:
	var gap := RealmMap.gap(on.at, to, Num.N.laneWidth)
	var part := 1.0 if gap <= far else far / gap
	on.at = { "x": lerpf(on.at.x, to.x, part), "y": lerpf(on.at.y, to.y, part) }
