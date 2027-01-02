class_name Road
## The roads as the maps show them. The rules' paths (data/maps.json) follow the middle of the drawn roads; here they get their width, so
## enemies walk beside each other and keep off the walls. A new map needs its height picture too.

## How high the darkest and the lightest point of each map's height.png are, in art units. Grass is about 0, a road about -14.
const HEIGHT := [[-31.0, 81.0], [-31.0, 41.0], [-31.0, 51.0], [-31.0, 54.0]]
const WILDS := [-32.0, 76.0]  ## the same for the maps with wilds
const ROOM := 7.5  ## from the middle of a road to the edge of what can be walked on, in art units
const TILT := sin(deg_to_rad(50.0))  ## the ground is this much shorter from top to bottom
const STEPS := 400  ## for the part of the road that has turrets

static var _known := {}

var _at: Array = []  ## per path: the middle of the road, from where it begins to the gate
var _out: Array = []  ## per path: from the middle to the edge, to the right of someone walking
var _tops: Array = []  ## per path: how much of it is left where it begins


static func of(realm: float) -> Road:
	var name: String = RealmMap.map_of(realm).name
	if not _known.has(name): _known[name] = new(realm)
	return _known[name]


## A point of the rules in art units.
static func art(p: Dictionary) -> Vector2:
	return Vector2(260.0 * (0.045 + p.x * 0.91), 10.6667 + 368.6667 * (1.0 - p.y / 100.0))


func _init(realm: float) -> void:
	var m := RealmMap.map_of(realm)
	for path in m.paths:
		var top := RealmMap.top(m, _tops.size())
		var steps := int(STEPS * top / 100.0)
		_tops.append(top)
		var middle := PackedVector2Array()
		for i in steps + 1: middle.append(art(RealmMap.point_at(path, top - i * top / steps, 0.0, 60.0)))
		var side := PackedVector2Array()
		for i in steps + 1:
			var run := middle[mini(i + 4, steps)] - middle[maxi(i - 4, 0)]
			run = Vector2(run.x, run.y / TILT).normalized()
			side.append(Vector2(-run.y, run.x * TILT) * ROOM)
		_at.append(middle)
		_out.append(side)


## Where someone is with this much of a path left to walk; `lane` is -1 at one edge of the road and 1 at the other.
func at(path: int, left: float, lane := 0.0) -> Vector2:
	var steps: int = _at[path].size() - 1
	var t := clampf(1.0 - left / _tops[path], 0.0, 1.0) * steps
	var i := mini(int(t), steps - 1)
	return _at[path][i].lerp(_at[path][i + 1], t - i) + _out[path][i].lerp(_out[path][i + 1], t - i) * lane
