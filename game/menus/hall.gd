class_name Hall
extends Control
## What the player's progress puts into the hall behind the menus: manuscripts that pile up with finished research, an open book while
## research can start, and trophies on the wall. A tap on one leads to where it was earned.

const PILES := [1.0, 5.0, 15.0, 40.0, 100.0]  ## finished research for each height of the manuscripts
## How many finished deeds of a kind give its trophy.
const TROPHY := { "Siege": 5.0, "Board": 5.0, "Cards": 5.0, "Elements": 5.0, "Foes": 5.0, "Kindling": 5.0, "Secret": 1.0 }

static var _places := {}

var _shown := []
var _realm := ""


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func fill(d: Dictionary, realm: float) -> void:
	_realm = "realm%d" % (int(realm) + 1)
	_shown = names(d, realm)
	queue_redraw()


## The pictures that the hall of this realm shows now.
static func names(d: Dictionary, realm: float) -> Array:
	var out := []
	var done: float = d.meta.research.values().reduce(func(a, b): return a + b, 0.0)
	var high := PILES.filter(func(n): return done >= n).size()
	if high: out.append_array(places().manuscripts[high - 1])
	if HomePage.can_research(d): out.append("papers")
	for g in TROPHY:
		if finished(d, g) >= TROPHY[g]: out.append("trophy-" + g.to_lower())
	if d.bosses.has(Lane.REALM_BOSS[int(realm)]): out.append("trophy-boss")
	return out


static func finished(d: Dictionary, group: String) -> float:
	return Deeds.DEEDS.filter(func(x): return x.group == group).reduce(func(sum, x): return sum + Deeds.tier_done(d, x.id), 0.0)


static func places() -> Dictionary:
	if not _places: _places = JSON.parse_string(FileAccess.get_file_as_string("res://art/hall.json"))
	return _places


## Where a picture lies on the screen. The hall covers the screen from its middle, so the pictures on it do too.
func place(name: String) -> Rect2:
	var p = places().get(_realm, {}).get(name)
	if p == null: return Rect2()
	var hall := Art.hall(float(_realm.trim_prefix("realm")) - 1.0).get_size()
	var k := maxf(size.x / hall.x, size.y / hall.y)
	var wide := hall.x * k
	return Rect2((size - hall * k) * 0.5 + Vector2(p[0], p[1]) * wide, Vector2(p[2], p[3]) * wide)


func _draw() -> void:
	for n in _shown:
		var r := place(n)
		if r.size.x > 0.0: draw_texture_rect(Art.tex("%s/hall/%s.webp" % [_realm, n]), r, false)


## The menu page that belongs to what is at this point of the screen, or "".
func leads(at: Vector2) -> String:
	for n in _shown:
		if place(n).has_point(at - global_position): return "book" if n.begins_with("trophy") else "lab:research"
	return ""
