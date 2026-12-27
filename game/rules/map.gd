class_name RealmMap
# Each realm has its own road(s) and build sites: 6 open at the start, more that pad unlocks let the player pick. Map space:
# x 0..1 across the field, y 0..100 from the walls (0) to the top (100). An enemy's `y` is the path left to walk, 0..100;
# its place on the map comes from its path. A site is named by a path and how much of it is still to walk there.
# A site on the path holds towers or forts, one beside it towers only: melee enemies can't reach that, ranged ones still shoot it.

const PATH_WIDTH := 11.0  ## of the field's 60; pads sit in the path and walls fill it
## The build sites of each road: "padAt" and "lockedAt" lie on the path, "offAt" beside it. "start" are the 6 open at first, the
## others show when a pad unlock lets the player pick one.
const DEFS := [{
	"name": "S-bend",
	"paths": [[{ "x": 0.22, "y": 100.0 }, { "x": 0.22, "y": 76.0 }, { "x": 0.78, "y": 64.0 }, { "x": 0.78, "y": 44.0 }, { "x": 0.22, "y": 32.0 }, { "x": 0.22, "y": 14.0 }, { "x": 0.5, "y": 0.0 }]],
	"padAt": [{ "path": 0.0, "at": 60.0 }, { "path": 0.0, "at": 40.0 }, { "path": 0.0, "at": 80.0 }, { "path": 0.0, "at": 24.0 }, { "path": 0.0, "at": 50.0 }, { "path": 0.0, "at": 16.0 }],
	"lockedAt": [{ "path": 0.0, "at": 70.0 }, { "path": 0.0, "at": 32.0 }, { "path": 0.0, "at": 90.0 }],
	"offAt": [{ "path": 0.0, "at": 10.0, "side": 15.0 }, { "path": 0.0, "at": 28.0, "side": -15.0 }, { "path": 0.0, "at": 40.0, "side": -15.0 }, { "path": 0.0, "at": 46.0, "side": 15.0 }, { "path": 0.0, "at": 64.0, "side": 15.0 }, { "path": 0.0, "at": 76.0, "side": 15.0 }, { "path": 0.0, "at": 82.0, "side": -15.0 }],
	"start": [0.0, 1.0, 2.0, 3.0, 10.0, 12.0],
}, {
	"name": "Split canyon",
	"paths": [[{ "x": 0.5, "y": 100.0 }, { "x": 0.5, "y": 84.0 }, { "x": 0.25, "y": 66.0 }, { "x": 0.25, "y": 36.0 }, { "x": 0.5, "y": 18.0 }, { "x": 0.5, "y": 0.0 }], [{ "x": 0.5, "y": 100.0 }, { "x": 0.5, "y": 84.0 }, { "x": 0.75, "y": 66.0 }, { "x": 0.75, "y": 36.0 }, { "x": 0.5, "y": 18.0 }, { "x": 0.5, "y": 0.0 }]],
	"padAt": [{ "path": 0.0, "at": 55.0 }, { "path": 1.0, "at": 55.0 }, { "path": 0.0, "at": 92.0 }, { "path": 0.0, "at": 35.0 }, { "path": 1.0, "at": 35.0 }, { "path": 0.0, "at": 16.0 }],
	"lockedAt": [{ "path": 0.0, "at": 72.0 }, { "path": 1.0, "at": 72.0 }, { "path": 0.0, "at": 13.0 }],
	"offAt": [{ "path": 0.0, "at": 10.0, "side": -15.0 }, { "path": 0.0, "at": 10.0, "side": 15.0 }, { "path": 0.0, "at": 34.0, "side": -15.0 }, { "path": 0.0, "at": 34.0, "side": 15.0 }, { "path": 0.0, "at": 58.0, "side": 15.0 }, { "path": 0.0, "at": 70.0, "side": -15.0 }, { "path": 0.0, "at": 82.0, "side": -15.0 }, { "path": 0.0, "at": 88.0, "side": 15.0 }, { "path": 1.0, "at": 34.0, "side": 15.0 }],
	"start": [0.0, 1.0, 2.0, 3.0, 11.0, 17.0],
}, {
	"name": "Holloway",
	"paths": [[{ "x": 0.72, "y": 100.0 }, { "x": 0.72, "y": 86.0 }, { "x": 0.3, "y": 72.0 }, { "x": 0.3, "y": 56.0 }, { "x": 0.68, "y": 44.0 }, { "x": 0.68, "y": 26.0 }, { "x": 0.36, "y": 14.0 }, { "x": 0.5, "y": 0.0 }]],
	"padAt": [{ "path": 0.0, "at": 62.0 }, { "path": 0.0, "at": 44.0 }, { "path": 0.0, "at": 82.0 }, { "path": 0.0, "at": 26.0 }, { "path": 0.0, "at": 52.0 }, { "path": 0.0, "at": 14.0 }],
	"lockedAt": [{ "path": 0.0, "at": 72.0 }, { "path": 0.0, "at": 34.0 }, { "path": 0.0, "at": 92.0 }],
	"offAt": [{ "path": 0.0, "at": 8.0, "side": 15.0 }, { "path": 0.0, "at": 22.0, "side": -15.0 }, { "path": 0.0, "at": 38.0, "side": 15.0 }, { "path": 0.0, "at": 48.0, "side": -15.0 }, { "path": 0.0, "at": 60.0, "side": 15.0 }, { "path": 0.0, "at": 74.0, "side": -15.0 }, { "path": 0.0, "at": 86.0, "side": 15.0 }],
	"start": [0.0, 1.0, 2.0, 3.0, 11.0, 13.0],
}, {
	# switchbacks down a hillside: most places beside the road reach two stretches of it
	"name": "Switchback",
	"paths": [[{ "x": 0.8, "y": 100.0 }, { "x": 0.8, "y": 88.0 }, { "x": 0.2, "y": 76.0 }, { "x": 0.2, "y": 64.0 }, { "x": 0.8, "y": 52.0 }, { "x": 0.8, "y": 40.0 }, { "x": 0.22, "y": 28.0 }, { "x": 0.22, "y": 14.0 }, { "x": 0.5, "y": 0.0 }]],
	"padAt": [{ "path": 0.0, "at": 60.0 }, { "path": 0.0, "at": 38.0 }, { "path": 0.0, "at": 80.0 }, { "path": 0.0, "at": 22.0 }, { "path": 0.0, "at": 50.0 }, { "path": 0.0, "at": 14.0 }],
	"lockedAt": [{ "path": 0.0, "at": 70.0 }, { "path": 0.0, "at": 30.0 }, { "path": 0.0, "at": 90.0 }],
	"offAt": [{ "path": 0.0, "at": 35.0, "side": 10.0 }, { "path": 0.0, "at": 25.0, "side": -16.0 }, { "path": 0.0, "at": 34.0, "side": -10.0 }, { "path": 0.0, "at": 61.0, "side": 10.0 }, { "path": 0.0, "at": 88.0, "side": 16.0 }, { "path": 0.0, "at": 83.0, "side": -11.0 }, { "path": 0.0, "at": 43.0, "side": 9.0 }],
	"start": [0.0, 1.0, 2.0, 3.0, 11.0, 13.0],
}]
static var MAPS := []
static var _lens := []  ## each path with the length walked at each of its corners
static var _stops := {}

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	for d in DEFS:
		var on: Callable = func(p): return { "pt": point_at(d.paths[p.path], p.at, p.get("side", 0.0), 60.0), "on": not p.has("side") }
		MAPS.append(d.merged({ "sites": (d.padAt + d.lockedAt + d.offAt).map(on) }))


static func map_of(realm: float) -> Dictionary:
	return MAPS[realm] if realm < MAPS.size() else MAPS[0]


## How far along a path each of its corners lies.
static func segs(path: Array, wide: float) -> Array:
	for known in _lens: if is_same(known[0], path): return known[1]
	var out := [0.0]
	for i in range(1, path.size()):
		out.append(out[i - 1] + J.hypot((path[i].x - path[i - 1].x) * wide, path[i].y - path[i - 1].y))
	_lens.append([path, out])
	return out


## The point on a path with `left` (0..100) of it still to walk, plus a small sideways offset.
static func point_at(path: Array, left: float, side: float, wide: float) -> Dictionary:
	var corners := segs(path, wide)
	var d: float = maxf(0.0, minf(1.0, 1.0 - left / 100.0)) * corners[-1]
	var i := 1
	while i < corners.size() - 1 and corners[i] < d:
		i += 1
	var a: Dictionary = path[i - 1]
	var b: Dictionary = path[i]
	var k: float = (d - corners[i - 1]) / maxf(1e-9, corners[i] - corners[i - 1])
	var x: float = a.x + (b.x - a.x) * k
	var y: float = a.y + (b.y - a.y) * k
	var dx: float = (b.x - a.x) * wide
	var dy: float = b.y - a.y
	var long := J.hypot(dx, dy)
	if long == 0.0: long = 1.0
	return { "x": x + -dy / long * side / wide, "y": y + dx / long * side }


## Distance in map units (x scaled to the field's width).
static func gap(a: Dictionary, b: Dictionary, wide: float) -> float:
	return J.hypot((a.x - b.x) * wide, a.y - b.y)


## Where each site stands across the paths: for every path that runs through it, how much of that is left to walk there.
static func pad_stops(m: Dictionary, wide := 60.0) -> Array:
	if not _stops.has(m.name): _stops[m.name] = m.sites.map(func(site): return _stops_at(m, site.pt, wide))
	return _stops[m.name]


static func _stops_at(m: Dictionary, p: Dictionary, wide: float) -> Array:
	var out := []
	for path in m.paths.size():
		var best := 1e9
		var at := 0.0
		for quarter in 401:
			var d := gap(point_at(m.paths[path], quarter * 0.25, 0.0, wide), p, wide)
			if d < best:
				best = d
				at = quarter * 0.25
		if best <= PATH_WIDTH / 2.0: out.append({ "path": float(path), "at": at })
	return out


