class_name Road
## The roads as the maps show them. The rules measure their own straight-edged paths; everything drawn on a road goes through here,
## so enemies walk in its middle, turn in curves and keep off its walls. A new map only needs its line in WAY and
## its height picture.

## For each realm, for each of its paths in the rules: points along the middle of the road on the picture (art units) and the room beside it.
## The last one is where enemies stop before the wall: they are there when nothing of their path is left, not sooner, because only then
## do they hurt the fortress.
const WAY := [
	[[[66, 6, 8], [66, 101, 8], [197, 141, 8], [196, 213, 8], [66, 254, 8], [66, 306, 7]]],
	[[[130, 6, 8], [130, 68, 7], [72, 125, 8], [72, 251, 8], [130, 306, 7]],
		[[130, 6, 8], [130, 68, 7], [188, 125, 8], [188, 251, 8], [130, 306, 7]]],
	[[[183, 6, 8], [183, 58, 8], [85, 104, 8], [85, 163, 8], [116, 178, 7], [178, 207, 7], [175, 276, 8], [129, 301, 7], [129, 306, 7]]],
	[[[201, 6, 8], [201, 55, 8], [59, 98, 8], [59, 144, 8], [201, 187, 8], [201, 232, 8], [66, 276, 8], [66, 306, 7]]],
]
## How high the darkest and the lightest point of each map's height.png are, in art units. Grass is about 0, a road about -14.
const HEIGHT := [[-31.0, 81.0], [-31.0, 41.0], [-31.0, 51.0], [-31.0, 51.0]]
const BEND := 20.0  ## how far before a corner a turn begins
const TILT := sin(deg_to_rad(50.0))  ## the ground is this much shorter from top to bottom
const STEPS := 400
const LAST := 40.0  ## the rules' paths go on under the wall; what is left of a path below this is spread over the road that can be seen
const NEAR := 21.0  ## what is this close to a path of the rules lies on its road; from FAR on it doesn't
const FAR := 34.0

static var _known := {}

var _lines: Array = []  ## per path: the rules' corners in art units, and how much of the path is left at each
var _at: Array = []  ## per path: the middle of the road, by how much of the path is left (STEPS + 1 points)
var _out: Array = []  ## per path: from the middle to the edge of what can be walked on, to the right of someone walking


static func of(realm: float) -> Road:
	if not _known.has(realm): _known[realm] = Road.new(realm)
	return _known[realm]


## A point of the rules in art units.
static func art(p: Dictionary) -> Vector2:
	return Vector2(260.0 * (0.045 + p.x * 0.91), 10.6667 + 368.6667 * (1.0 - p.y / 100.0))


func _init(realm: float) -> void:
	var paths: Array = RealmMap.map_of(realm).paths
	for i in paths.size():
		var far: Array = RealmMap.segs(paths[i], 60.0)
		var line := []
		for j in paths[i].size(): line.append([art(paths[i][j]), 100.0 * (1.0 - far[j] / far[-1])])
		_lines.append(line)
		_lay(line, WAY[int(realm)][i])


func _lay(line: Array, way: Array) -> void:
	var stop: float = way[-1][1]
	# how much of the path is left at each point of the way: at the place on the rules' path nearest to it, and at the end where that path is as low
	var points := []
	for i in way.size():
		var p := Vector2(way[i][0], way[i][1])
		var left: float = _nearest(line, p)[1]
		if i == way.size() - 1:
			for j in line.size() - 1:
				if line[j][0].y <= stop and line[j + 1][0].y > stop: left = remap(stop, line[j][0].y, line[j + 1][0].y, line[j][1], line[j + 1][1])
		if points: left = minf(left, points[-1].z - 0.5)
		points.append(Vector4(p.x, p.y, left, way[i][2]))
	var under: float = points[-1].z
	for i in points.size(): if points[i].z < LAST: points[i].z = (points[i].z - under) * LAST / (LAST - under)
	# the way with its corners rounded
	var fine: Array[Vector4] = [points[0]]
	for i in range(1, points.size() - 1):
		var a: Vector4 = points[i]
		var before := _toward(a, points[i - 1])
		var after := _toward(a, points[i + 1])
		for t in 13: fine.append(before.lerp(a, t / 12.0).lerp(a.lerp(after, t / 12.0), t / 12.0))
	fine.append(points[-1])
	var middle := PackedVector2Array()
	var side := PackedVector2Array()
	var room := PackedFloat32Array()
	var j := 0
	for i in STEPS + 1:
		var left := 100.0 - i * 100.0 / STEPS
		while j < fine.size() - 2 and fine[j + 1].z > left: j += 1
		var p := fine[j].lerp(fine[j + 1], clampf(inverse_lerp(fine[j].z, fine[j + 1].z, left), 0.0, 1.0))
		middle.append(Vector2(p.x, p.y))
		room.append(p.w)
	for i in STEPS + 1:
		var run := middle[mini(i + 4, STEPS)] - middle[maxi(i - 4, 0)]
		run = Vector2(run.x, run.y / TILT).normalized()
		if run == Vector2.ZERO: side.append(side[-1])
		else: side.append(Vector2(-run.y, run.x * TILT) * room[i])
	_at.append(middle)
	_out.append(side)


static func _toward(a: Vector4, b: Vector4) -> Vector4:
	return a.lerp(b, minf(0.5, BEND / Vector2(a.x, a.y).distance_to(Vector2(b.x, b.y))))


## Where someone is with this much of a path left to walk; `lane` is -1 at one edge of the road and 1 at the other.
func at(path: int, left: float, lane := 0.0) -> Vector2:
	var t := clampf(1.0 - left / 100.0, 0.0, 1.0) * STEPS
	var i := mini(int(t), STEPS - 1)
	return _at[path][i].lerp(_at[path][i + 1], t - i) + _out[path][i].lerp(_out[path][i + 1], t - i) * lane


## Where a point of the rules is on the picture: on the road if it lies on a path, moved less and less beside it.
func put(p: Vector2) -> Vector2:
	var best := [INF]
	for i in _lines.size():
		var x := _nearest(_lines[i], p)
		if x[0] < best[0] - 0.01: best = x + [i]
	if best[0] >= FAR: return p
	var off: Vector2 = p - best[2]
	var to: Vector2 = at(best[3], best[1])
	return p.lerp(to + off * 0.5, clampf(inverse_lerp(FAR, NEAR, best[0]), 0.0, 1.0))


## The nearest place on a path of the rules: how far away it is, how much of the path is left there, and the place.
static func _nearest(line: Array, p: Vector2) -> Array:
	var best := [INF, 100.0, p]
	for j in line.size() - 1:
		var a: Vector2 = line[j][0]
		var b: Vector2 = line[j + 1][0]
		var on := Geometry2D.get_closest_point_to_segment(p, a, b)
		var off := on.distance_to(p)
		if off < best[0]: best = [off, lerpf(line[j][1], line[j + 1][1], a.distance_to(on) / maxf(0.001, a.distance_to(b))), on]
	return best
