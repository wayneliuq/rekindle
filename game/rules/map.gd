class_name RealmMap
# Each realm has its own road(s) and its own places for pads (data/maps.json). Map space: x 0..1 across the field, y 0..100 from
# the bottom (0) to the top (100). The roads follow the middle of those on the maps, so a range covers what it seems to cover. An
# enemy's `y` is the path left to walk, 0..100; its place on the map comes from its path.
# Pads stand on a grid: places on the road ("on", named by a path and how much of it is still to walk there) follow its middle in even
# steps, those beside it ("off") make a square grid. A place on the road takes turrets and Traps, one beside it turrets and Monuments:
# melee enemies can't reach that, ranged ones still shoot it.
# "old" is where the pads were while they had fixed places: saves name them by their number.

const PATH_WIDTH := 11.0  ## of the field's 60; pads sit in the path and walls fill it
static var MAPS := []
static var _lens := []  ## each path with the length walked at each of its corners, and how much of it lies before the turrets' part
static var _short := {}  ## realm -> its map without wilds, while it has some (use)
static var _stops := {}

static var _ready := false
## Fills the tables above. J.boot() calls each file once, in order.
static func boot() -> void:
	if _ready: return
	_ready = true
	for d in J.data("maps.json"):
		var sites: Array = d.on.map(func(p): return { "pt": point_at(d.paths[p.path], p.at, 0.0, 60.0), "on": true, "at": p.at })
		sites.append_array(d.off.map(func(p): return { "pt": p, "on": false, "at": _beside(d.paths, p) }))
		MAPS.append({ "name": d.name, "paths": d.paths, "sites": sites, "old": d.old })


## How much of the road is left where it passes closest to a place beside it.
static func _beside(paths: Array, p: Dictionary) -> float:
	var best := 0.0
	var least := INF
	for path in paths:
		for left in 101:
			var d := gap(point_at(path, left, 0.0, 60.0), p, 60.0)
			if d < least:
				least = d
				best = left
	return best


## For testers: this realm with a longer road, through ground above the map that has no places for pads (data/wilds.json). `kind` is the
## shape of it: straight, winding or two; "" is the map without. The turrets' part keeps its paths, and its 100 steps: more than 100
## left to walk is a place in the wilds.
static func use(realm: float, kind: String) -> void:
	var r := int(realm)
	if MAPS[r].get("wilds", "") == kind: return
	if not _short.has(r): _short[r] = MAPS[r]
	MAPS[r] = _short[r]
	if kind == "": return
	for d in J.data("wilds.json"):
		if d.realm != realm: continue
		var mains: Array = MAPS[r].paths  # each goes on into the one with its number, or all into the only one
		var paths: Array = range(d.roads[kind].size()).map(func(i): return d.roads[kind][i] + mains[mini(i, mains.size() - 1)])
		for i in paths.size():
			segs(paths[i], 60.0)
			_lens[-1][2] = _lens[-1][1][d.roads[kind][i].size()]
		MAPS[r] = J.mix([MAPS[r], { "name": MAPS[r].name + " " + kind, "wilds": kind, "paths": paths, "tops": paths.map(_top) }])


static func _top(path: Array) -> float:
	var known := _measured(path, 60.0)
	return 100.0 * known[1][-1] / (known[1][-1] - known[2])


## Where enemies come in: how much of this path is left to walk there. 100 without wilds.
static func top(m: Dictionary, path: float) -> float:
	return m.tops[int(path)] if m.has("tops") else 100.0


static func map_of(realm: float) -> Dictionary:
	return MAPS[realm] if realm < MAPS.size() else MAPS[0]


## How far along a path each of its corners lies.
static func segs(path: Array, wide: float) -> Array:
	return _measured(path, wide)[1]


static func _measured(path: Array, wide: float) -> Array:
	for known in _lens: if is_same(known[0], path): return known
	var out := [0.0]
	for i in range(1, path.size()):
		out.append(out[i - 1] + J.hypot((path[i].x - path[i - 1].x) * wide, path[i].y - path[i - 1].y))
	_lens.append([path, out, 0.0])
	return _lens[-1]


## The point on a path with `left` (0..100, more in the wilds) of it still to walk, plus a small sideways offset.
static func point_at(path: Array, left: float, side: float, wide: float) -> Dictionary:
	var known := _measured(path, wide)
	var corners: Array = known[1]
	var before: float = known[2]
	var d: float = clampf(before + (1.0 - left / 100.0) * (corners[-1] - before), 0.0, corners[-1])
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
		if best <= PATH_WIDTH / 3.0: out.append({ "path": float(path), "at": at })
	return out


## The place of this map closest to a point, on the road or beside it as asked, that `taken` doesn't have; -1 without one.
static func closest(realm: float, p: Dictionary, on: bool, taken: Array) -> float:
	var sites: Array = map_of(realm).sites
	var best := -1.0
	var least := INF
	for i in sites.size():
		if sites[i].on != on or taken.has(float(i)): continue
		var d := gap(sites[i].pt, p, 60.0)
		if d < least:
			least = d
			best = i
	return best
