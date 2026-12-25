class_name RealmMap

## The path is this wide in map units (the field is 60 wide); pads sit in it and walls fill it.
static var PATH_WIDTH: float
static var lens: Dictionary
## Sites: the old 6 pads, the old 3 locked pads (all on the path), then the off-path ones; `start` = the 6 open at siege start
##  (4 on the path, 2 beside it). Every other site is hidden until a pad unlock lets the player pick it.
static var DEFS: Array
static var MAPS: Array
## Where each pad stands across each path: for every path that runs through the pad, how much of it is left to walk there.
##  A wall on that pad blocks the path at that point (a pad on a shared stretch blocks both roads).
static var stop_memo: Dictionary

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	PATH_WIDTH = 11.0
	lens = {}
	DEFS = [{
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
		"offAt": [{ "path": 0.0, "at": 18.0, "side": 24.0 }, { "path": 0.0, "at": 25.0, "side": -16.0 }, { "path": 0.0, "at": 34.0, "side": -10.0 }, { "path": 0.0, "at": 61.0, "side": 10.0 }, { "path": 0.0, "at": 88.0, "side": 16.0 }, { "path": 0.0, "at": 83.0, "side": -11.0 }, { "path": 0.0, "at": 43.0, "side": 9.0 }],
		"start": [0.0, 1.0, 2.0, 3.0, 11.0, 13.0],
	}]
	MAPS = DEFS.map(func(d):
		var pads: Array = d.padAt.map(func(p): return point_at(d.paths[p.path], p.at, 0.0, 60.0))
		var locked: Array = d.lockedAt.map(func(p): return point_at(d.paths[p.path], p.at, 0.0, 60.0))
		var off: Array = d.offAt.map(func(p): return point_at(d.paths[p.path], p.at, p.side, 60.0))
		return J.mix([d, { "pads": pads, "locked": locked, "sites": J.cat([pads.map(func(pt): return { "pt": pt, "on": true }), locked.map(func(pt): return { "pt": pt, "on": true }), off.map(func(pt): return { "pt": pt, "on": false })]) }])
	)
	stop_memo = {}


# Realm maps (towers redesign): each realm has its own enemy path(s) and build sites: 6 open at
# the start, more that pad unlocks (skills, bloodlines) let the player pick (on- and off-path sites). Map space: x 0..1 across the field, y 0..100 from the
# walls (0) to the top (100). An enemy's `y` stays "path left to walk, 0..100", so everything that thinks in
# "distance to the walls" still works; its place on the map comes from its path.
# export type Pt = { x: number; y: number };

# A pad sits on the path: `at` is how much of path `path` is still to walk there (0..100).
# type PadSpec = { path: number; at: number };

# A build site: on the path (towers or forts; enemies walk up against it) or off the path, beside it
#  (towers only; melee enemies can't reach it, ranged ones still shoot it).
# type Site = { pt: Pt; on: boolean };

# type MapDef = { name: string; paths: Pt[][]; padAt: PadSpec[]; lockedAt: PadSpec[]; offAt: (PadSpec & { side: number })[]; start: number[];
#   pads: Pt[]; locked: Pt[]; sites: Site[] };

static func map_of(realm: float) -> Dictionary:
	return J.at(MAPS, realm) if J.at(MAPS, realm) != null else MAPS[0.0]


static func segs(path: Array, wide: float) -> Array:
	var c = lens.get(J.oid(path))
	if c != null:
		return c
	c = [0.0]
	var i: float = 1.0
	while i < path.size():
		c.append((c[(i - 1.0)] + J.hypot(((path[i].x - path[(i - 1.0)].x) * wide), (path[i].y - path[(i - 1.0)].y))))
		i += 1.0
	J.put(lens, J.oid(path), c)
	return c


## The point on a path with `left` (0..100) of it still to walk, plus a small sideways offset.
static func point_at(path: Array, left: float, side: float, wide: float) -> Dictionary:
	var c: Array = segs(path, wide)
	var total: float = c[(c.size() - 1.0)]
	var d: float = maxf(0.0, minf(1.0, (1.0 - (left / 100.0)))) * total
	var i: float = 1.0
	while (i < (c.size() - 1.0)) and (c[i] < d):
		i += 1.0
	var a = path[(i - 1.0)]
	var b = path[i]
	var k: float = (d - c[(i - 1.0)]) / float(maxf(1e-9, (c[i] - c[(i - 1.0)])))
	var x: float = a.x + ((b.x - a.x) * k)
	var y: float = a.y + ((b.y - a.y) * k)
	# sideways: perpendicular to the segment
	var dx: float = (b.x - a.x) * wide
	var dy: float = b.y - a.y
	var l_: float = J.orr(J.hypot(dx, dy), 1.0)
	return { "x": (x + ((((-dy) / float(l_)) * side) / float(wide))), "y": (y + ((dx / float(l_)) * side)) }


## Distance in map units (x scaled to the field's width).
static func gap(a: Dictionary, b: Dictionary, wide: float) -> float:
	return J.hypot(((a.x - b.x) * wide), (a.y - b.y))


static func pad_stops(m: Dictionary, wide = null) -> Array:
	if wide == null: wide = 60.0
	var c = stop_memo.get(J.oid(m))
	if c != null:
		return c
	c = m.sites.map(func(p0_):
		var p = p0_.get("pt")
		return J.flat(J.mapi(m.paths, func(path, k: float):
			var best: float = 1000000000.0
			var at: float = 0.0
			var l: float = 0.0
			while l <= 100.0:
				var d: float = gap(point_at(path, l, 0.0, wide), p, wide)
				if d < best:
					best = d
					at = l
				l += 0.25
			return [{ "path": k, "at": at }] if (best <= (PATH_WIDTH / 2.0)) else []
		))
	)
	J.put(stop_memo, J.oid(m), c)
	return c


