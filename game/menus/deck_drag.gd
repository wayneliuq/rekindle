class_name DeckDrag
extends Control
## The fingers on the deck page. Every card listens the same way: a tap opens the card, two move all copies, holding shows partners, and
## a drag takes the card along. This lies over the castle with the card that is held; the page makes a new one each time it is built.

const HOLD := 0.43
const TWICE := 0.25  ## seconds in which a second tap makes a double tap

var _page: DeckPage
var _press := {}  ## the finger that is down: { name, from, at, time, how }, and `i`, `plus` for a card of the hand
var _tapped := {}  ## a tap that may still become a double tap: { name, from, time }
var _ghost: CardFace  ## the card that is held


func _init(page: DeckPage) -> void:
	_page = page
	mouse_filter = MOUSE_FILTER_IGNORE


## A finger on a card of the table or beside the hero.
func on_tile(ev: InputEvent, t: DeckTile, from: String) -> void:
	if _is_press(ev): _press = { "name": t.id, "from": from, "at": t.get_global_transform() * ev.position, "time": 0.0, "how": "" }
	else: _follow(ev, t)


func on_hand(ev: InputEvent) -> void:
	var hand := _page.hand
	if _is_press(ev):
		var i := hand.under(ev.position)
		var name_: String = _page.seen[i] if i >= 0 else ""
		hand.speed = 0.0
		_press = { "name": name_, "from": "hand", "at": hand.get_global_transform() * ev.position, "time": 0.0, "how": "",
			"plus": i >= 0 and _page.left(name_) > 0 and hand.on_plus(i, ev.position) }
	elif ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if ev.pressed: hand.slide(120.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else -120.0)
	else: _follow(ev, hand)


static func _is_press(ev: InputEvent) -> bool:
	return ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and ev.pressed


func _follow(ev: InputEvent, on: Control) -> void:
	if _press.is_empty() or not ev is InputEventMouse: return
	var p: Vector2 = on.get_global_transform() * ev.position
	if ev is InputEventMouseMotion: _move(ev, p)
	elif ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed: _release(p)


func _move(ev: InputEventMouseMotion, p: Vector2) -> void:
	if _press.how == "":
		var go: Vector2 = p - _press.at
		if go.length() < 26.0: return
		_press.how = _way(go)
		if _press.how == "drag": _lift(_press.name)
	match _press.how:
		"slide":
			_page.hand.slide(ev.relative.y if _page.grid else ev.relative.x)
			_page.hand.speed = 0.0
			_press.speed = ev.velocity.y if _page.grid else ev.velocity.x
			_press.moved = Time.get_ticks_msec()
		"drag": _carry(p)


## What a finger that goes this way does: slide the hand, drag the card, or none.
func _way(go: Vector2) -> String:
	if _press.from != "hand": return "drag"
	if _page.grid or absf(go.x) > absf(go.y) * 1.1 or not _press.name: return "slide"
	return "none" if go.y > 0.0 or _page.left(_press.name) < 1 else "drag"


func _release(p: Vector2) -> void:
	var was := _press
	var to := _target(p) if was.how == "drag" else {}
	_press = {}
	match was.how:
		"slide": if Time.get_ticks_msec() - was.moved < 60: _page.hand.speed = clampf(was.speed, -6000.0, 6000.0)
		"drag":
			_let_go()
			_page.drop(was.name, was.from, to)
		"": _tap(was)


func _tap(was: Dictionary) -> void:
	if not was.name: return
	if was.get("plus"): _page.add(was.name)
	elif was.from == "deck" and _page.too_small(): _page.open_table()
	elif _tapped and _tapped.name == was.name and _tapped.from == was.from and was.from != "kit":
		_tapped = {}
		if was.from == "hand": _page.add_all(was.name)
		else: _page.take_all(was.name)
	else: _tapped = { "name": was.name, "from": was.from, "time": TWICE }


## Holding, and a tap that stays a single one.
func _process(dt: float) -> void:
	if _press and _press.how == "" and _press.name:
		_press.time += dt
		if _press.time > HOLD:
			_press.how = "none"
			_page.mates(_press.name)
	if _tapped:
		_tapped.time -= dt
		if _tapped.time <= 0.0:
			var was := _tapped
			_tapped = {}
			_page.look_at(was.name, was.from)


func _lift(n: String) -> void:
	_ghost = _page.face(n, 300.0)
	_ghost.rotation = deg_to_rad(-4)
	add_child(_ghost)
	move_to_front()
	Sound.play("lift")
	Prefs.buzz(8)


func _carry(p: Vector2) -> void:
	_ghost.position = get_global_transform().affine_inverse() * p - _ghost.size * Vector2(0.5, 0.8)
	_page.light(_target(p))


func _let_go() -> void:
	_ghost.queue_free()
	_ghost = null
	_page.light({})


## Where the held card would go if it were let go here: { to: deck, kit, hand or swap, tile: the card to swap with }.
func _target(p: Vector2) -> Dictionary:
	var n: String = _press.name
	var from: String = _press.from
	if _page.kit_box.visible and _page.kit_box.get_global_rect().grow(10).has_point(p):
		return { "to": "kit" } if from != "kit" and _page.has_room(n) else {}
	if _page.felt.visible and _page.felt.get_global_rect().has_point(p):
		if from == "deck": return {}
		if from == "hand":
			for t in _page.tiles.get_children():
				if t is DeckTile and t.id != n and t.get_global_rect().grow(10).has_point(p): return { "to": "swap", "tile": t }
		return { "to": "deck" }
	return { "to": "hand" } if from != "hand" and p.y > _page.felt.get_global_rect().end.y else {}
