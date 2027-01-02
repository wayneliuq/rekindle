class_name Hand
extends Control
## The fan of cards. Slide sideways to look through it, pull a card up to play it, tap one to read it.

signal tapped(uid: float)
signal pulled(uid: float, at: Vector2)
signal dragged(at: Vector2)
signal dropped(at: Vector2)

const SLIDE := 24.0
const PULL := 36.0

var cards: Array = []  ## uid + what CardFace shows, in order
var front := -1.0  ## the card held up
var out := -1.0  ## the card pulled out of the hand
var lifted := -1.0  ## a card held up for the player to take
var chosen: Array[float] = []  ## cards that are about to pay for a pad (toll.gd): they stand up, on gold
var dealt := {}  ## uid -> { at, wait }: where a new card comes from, and after how many seconds (card_moves.gd)
var deck := Callable()  ## the deck on the screen; a new card comes from there if nothing else is known
var _faces := {}
var _from := Vector2.ZERO
var _mode := ""  ## "", down, slide, drag
var _stirs := false


## The cards of the hand in their order, as set_cards() takes them.
static func faces(s: Dictionary) -> Array:
	var at := {}
	for c in s.hand: at[c.uid] = Look.order(c.name, Piles.printed_cost(s, c)) + [c.uid]
	var list: Array = s.hand.duplicate()
	list.sort_custom(func(a, b): return at[a.uid] < at[b.uid])
	return list.map(shown.bind(s))


static func shown(c: Dictionary, s: Dictionary) -> Dictionary:
	var chips := Words.chips(s, c.name, -1.0, Show.ready(s, c))
	return { "uid": c.uid, "name": c.name, "rank": Words.stones(s, c.name), "cost": cost(s, c), "look": cost_look(s, c), "chips": chips,
		"imbued": c.has("imb"), "rune": c.get("rune", ""), "poor": not Piles.can_afford(s, c),
		"rest": snappedf(Fx.rests(s, c.name), 0.1), "recast": snappedf(again(s, c), 0.1),
		"wait": waits(s, c),
		"crow": c.get("crow", false), "ghost": Piles.fades(c), "red": c.has("hotTo") }


## The line across a card that has one: how long it stays, or what it costs besides ◆.
static func waits(s: Dictionary, c: Dictionary) -> String:
	if c.has("hotTo"): return "Lost in %ds" % maxi(0, ceili(c.hotTo - s.t))
	if Piles.fades(c): return "Fades"
	return "%s Affinity" % J.s(ceilf(Runes.faith(s, c))) if Runes.has(c, "Devotus") else ""


## The seconds until a card casts itself again.
static func again(s: Dictionary, c: Dictionary) -> float:
	match c.get("rune", ""):
		"Horologium": return maxf(0.0, Runes.HOURS - (Runes.here(s, c) if c.has("inAt") else 0.0))
		"Custos": return maxf(0.0, s.runeAt.get("Custos", 0.0) - s.t)
	return Fx.recasts(s, c.name)


static func cost(s: Dictionary, c: Dictionary) -> String:
	return "X" if Fx.is_x(c) else J.s(Piles.cost_of(s, c))


## How the cost is drawn: cheap, dear, or hot when a Stoke raised it.
static func cost_look(s: Dictionary, c: Dictionary) -> String:
	if Fx.is_x(c): return ""
	if c.get("fade"): return "cheap"
	var now := Piles.cost_of(s, c)
	var was: float = Piles.printed_cost(s, c)
	if now > was: return "hot" if Raised.hot(Show.ready(s, c)) else "dear"
	return "cheap" if now < was else ""


func set_cards(list: Array) -> void:
	cards = list
	var here := {}
	for i in list.size():
		var c: Dictionary = list[i]
		var f: CardFace = _faces.get(c.uid)
		if f == null:
			f = CardFace.new()
			f.set_width(250)
			f.visible = false
			f.set_meta("deal", dealt.get(c.uid, { "at": func(): return deck.call().get_center(), "wait": 0.0 }).duplicate())
			add_child(f)
		f.show_card(c.merged({ "mark": Look.GOLD }) if c.uid in chosen else c)
		here[c.uid] = f
	for uid in _faces:
		if not here.has(uid): _faces[uid].queue_free()
	_faces = here
	dealt.clear()
	if not here.has(front): front = -1.0
	if not here.has(out): out = -1.0


func _spot(i: int) -> Dictionary:
	var n := cards.size()
	var w := CardFace.SMALL.x
	var gap := minf(w * 0.94, (size.x - 40.0 - w) / maxf(1.0, n - 1.0))
	var off := i - (n - 1) * 0.5
	var bend := 1.0 / maxf(3.0, n * 0.5)
	return { "x": size.x * 0.5 + off * gap - w * 0.5, "y": 6.0 + off * off * 9.0 * bend * minf(1.0, 8.0 / n), "turn": deg_to_rad(off * 5.4 * bend) }


## Is a card on its way to its place?
func moves() -> bool:
	return _stirs and is_visible_in_tree()


func _process(dt: float) -> void:
	_stirs = false
	var ease_ := 1.0 - exp(-dt * 14.0)
	var held := cards.find_custom(func(c): return c.uid == front)
	for i in cards.size():
		var f: CardFace = _faces[cards[i].uid]
		var to := _spot(i)
		if not f.visible and not _deal(f, to, dt): continue
		var up: bool = cards[i].uid == front or (cards[i].uid == lifted and front < 0.0)
		var at := Vector2(_held_x(to.x) if cards[i].uid == lifted else to.x, to.y - (90.0 if up else 56.0 if cards[i].uid in chosen else 0.0))
		if held >= 0 and absi(i - held) == 1: at.x += 26.0 * (i - held)  # the cards beside a held one make room
		var turn: float = 0.0 if up else to.turn
		var big := Vector2.ONE * (1.22 if up else 1.0)
		f.modulate.a = move_toward(f.modulate.a, 0.0 if cards[i].uid == out else 1.0, dt * 10.0)
		if f.z_index != (20 if up else i): f.z_index = 20 if up else i  # the engine draws the screen again even for the same value
		if f.position.distance_to(at) < 0.1 and f.get_meta("v", Vector2.ZERO).length() < 2.0 and f.scale.distance_to(big) < 0.001 \
			and absf(f.rotation - turn) < 0.0005:  # it lies still, and nothing has to be drawn again for it
			if f.get_meta("lies", false): continue
			f.position = at
			f.scale = big
			f.rotation = turn
			f.set_meta("v", Vector2.ZERO)
			f.set_meta("lies", true)
			continue
		f.set_meta("lies", false)
		_stirs = true
		_spring(f, at, dt, ease_)
		f.rotation = lerp_angle(f.rotation, turn, ease_)
		f.scale = f.scale.lerp(big, ease_)


## The card goes past its place a little and settles.
func _spring(f: CardFace, to: Vector2, dt: float, ease_: float) -> void:
	if Prefs.v.calm:
		f.position = f.position.lerp(to, ease_)
		return
	var v: Vector2 = f.get_meta("v", Vector2.ZERO)
	var steps := ceili(dt * 120.0)
	for i in steps:
		v += ((to - f.position) * 330.0 - v * 26.0) * dt / steps
		f.position += v * dt / steps
	f.set_meta("v", v)


## A new card waits for its turn, then comes out small. True once it is out.
func _deal(f: CardFace, to: Dictionary, dt: float) -> bool:
	var deal: Dictionary = f.get_meta("deal")
	deal.wait -= dt
	if deal.wait > 0.0: return false
	f.visible = true
	if Prefs.v.calm or deal.has("there"): f.position = Vector2(to.x, to.y)
	else:
		f.scale = Vector2.ONE * CardMoves.TINY / f.size.x
		f.position = get_global_transform().affine_inverse() * deal.at.call() - f.pivot_offset
	return true


## A card held up is bigger, so at the hand's ends it moves in to stay whole.
func _held_x(x: float) -> float:
	var more := CardFace.SMALL.x * 0.11 + 24.0
	return clampf(x, more, size.x - CardFace.SMALL.x - more)


## The card as it lies in the hand, or null.
func face(uid: float) -> CardFace:
	return _faces.get(uid)


## The middle of a card's place in the hand, on the screen.
func slot(uid: float) -> Vector2:
	for i in cards.size(): if cards[i].uid == uid: return global_position + Vector2(_spot(i).x, _spot(i).y) + CardFace.SMALL * 0.5
	return global_position + size * 0.5


## Where a card held up is on screen.
func rect(uid: float) -> Rect2:
	for i in cards.size():
		if cards[i].uid != uid: continue
		var f: CardFace = _faces[uid]
		var big := f.size * 1.22
		return Rect2(global_position + Vector2(_held_x(_spot(i).x), _spot(i).y - 90.0) + f.pivot_offset * (1.0 - 1.22), big)
	return Rect2()


func _at(x: float) -> float:
	if cards.is_empty(): return -1.0
	var best := 0
	for i in cards.size():
		if _spot(i).x <= x: best = i  # cards overlap to the left, so the last one that starts before the finger is the one seen
	return cards[best].uid


## The card at this place on the screen, or -1.
func card_at(at: Vector2) -> float:
	return _at(at.x - global_position.x) if Rect2(global_position, size).has_point(at) else -1.0


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_from = ev.position
			_mode = "down"
			front = _at(ev.position.x)
		else:
			var was := _mode
			_mode = ""
			if was == "drag": dropped.emit(get_global_transform() * (Vector2.ZERO if ev.canceled else ev.position))  # taken back: it falls into the hand
			elif was == "down" and front >= 0.0 and not ev.canceled: tapped.emit(front)
			front = -1.0
			out = -1.0
		accept_event()
	elif ev is InputEventMouseMotion and _mode:
		var go: Vector2 = ev.position - _from
		if _mode == "drag": dragged.emit(get_global_transform() * ev.position)
		elif -go.y > PULL and (-go.y > absf(go.x) * 0.85 or ev.position.y < -10.0): _pull(ev.position)
		elif _mode == "slide" or absf(go.x) > SLIDE:
			_mode = "slide"
			front = _at(ev.position.x)
			_from.y = maxf(_from.y, ev.position.y)
			if ev.position.y < -10.0: _pull(ev.position)
		accept_event()


func _pull(at: Vector2) -> void:
	if front < 0.0: return
	_mode = "drag"
	out = front
	front = -1.0
	pulled.emit(out, get_global_transform() * at)


## A card that was not played flies back from where it was let go: `wide` is how wide it was there.
func back(uid: float, at: Vector2, wide: float) -> void:
	var f := face(uid)
	if f == null or Prefs.v.calm: return
	f.scale = Vector2.ONE * wide / f.size.x
	f.position = get_global_transform().affine_inverse() * at - f.pivot_offset
	f.modulate.a = 1.0
	f.set_meta("v", Vector2.ZERO)


## The drag was called off from outside (the card cannot be played now).
func cancel() -> void:
	_mode = ""
	front = -1.0
	out = -1.0
