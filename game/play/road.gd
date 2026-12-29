class_name Road
## The roads as the maps show them. The rules' paths (data/maps.json) follow the middle of the drawn roads; here they get their width, so
## enemies walk beside each other and keep off the walls. A new map needs its height picture too.

## How high the darkest and the lightest point of each map's height.png are, in art units. Grass is about 0, a road about -14.
const HEIGHT := [[-31.0, 81.0], [-31.0, 41.0], [-31.0, 51.0], [-31.0, 54.0]]
const ROOM := 7.5  ## from the middle of a road to the edge of what can be walked on, in art units
const TILT := sin(deg_to_rad(50.0))  ## the ground is this much shorter from top to bottom
const STEPS := 400

static var _known := {}

var _at: Array = []  ## per path: the middle of the road, by how much of the path is left (STEPS + 1 points)
var _out: Array = []  ## per path: from the middle to the edge, to the right of someone walking


static func of(realm: float) -> Road:
	if not _known.has(realm): _known[realm] = new(realm)
	return _known[realm]


## A point of the rules in art units.
static func art(p: Dictionary) -> Vector2:
	return Vector2(260.0 * (0.045 + p.x * 0.91), 10.6667 + 368.6667 * (1.0 - p.y / 100.0))


func _init(realm: float) -> void:
	for path in RealmMap.map_of(realm).paths:
		var middle := PackedVector2Array()
		for i in STEPS + 1: middle.append(art(RealmMap.point_at(path, 100.0 - i * 100.0 / STEPS, 0.0, 60.0)))
		var side := PackedVector2Array()
		for i in STEPS + 1:
			var run := middle[mini(i + 4, STEPS)] - middle[maxi(i - 4, 0)]
			run = Vector2(run.x, run.y / TILT).normalized()
			side.append(Vector2(-run.y, run.x * TILT) * ROOM)
		_at.append(middle)
		_out.append(side)


## Where someone is with this much of a path left to walk; `lane` is -1 at one edge of the road and 1 at the other.
func at(path: int, left: float, lane := 0.0) -> Vector2:
	var t := clampf(1.0 - left / 100.0, 0.0, 1.0) * STEPS
	var i := mini(int(t), STEPS - 1)
	return _at[path][i].lerp(_at[path][i + 1], t - i) + _out[path][i].lerp(_out[path][i + 1], t - i) * lane
