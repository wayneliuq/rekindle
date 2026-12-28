class_name CardMoves
extends Control
## Cards on their way to the draw deck, the discard pile or the hand, and those that burn away (CardBurn).
## Nobody tells it that a card moved: it looks at where every card of the siege is and was,
## so whatever rule puts a card there, the card is seen flying there.

const FLY := 0.36  ## seconds from where a card was to its counter
const NEXT := 0.035  ## seconds between two cards that leave together
const TINY := 46.0  ## how wide a card is when it arrives
const BACKS := 8  ## a whole pile that moves shows at most this many cards
const MOST := 24  ## cards in the air at once; more would only be a blur

var hud: Hud
var hand: Hand
var field: Field
var _was := {}  ## uid -> hand, deck, pile, spent, hero or pad:<number>
var _mixed = null  ## the wave of the last reshuffle
var _from := {}  ## uid -> where on the screen a card was just put down
var _air: Array[Dictionary] = []
var _fires: Array[CardBurn] = []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Another siege: its cards are simply where they are.
func start(s: Dictionary) -> void:
	for f in _air: f.node.queue_free()
	for f in _fires: f.queue_free()
	_air.clear()
	_fires.clear()
	_from.clear()
	_was = places(s)
	_mixed = s.get("shuffleWave")
	_count()


## The player put this card down here, so it leaves from here and not from the hand.
func put_down(uid: float, at: Vector2) -> void:
	_from[uid] = at


static func places(s: Dictionary) -> Dictionary:
	var out := {}
	for i in s.slots.size():
		for on in [s.slots[i], s.back[i]]:
			if on == null: continue
			for c in [on.card] + J.arr(on.get("copies")) + J.arr(on.get("equips")) + J.arr(on.get("gear")): out[c.uid] = "pad:%d" % i
	if s.hero.get("coat"): out[s.hero.coat.uid] = "hero"
	for at in [["hand", s.hand], ["deck", s.deck], ["pile", s.discard], ["spent", s.ash]]:
		for c in at[1]: out[c.uid] = at[0]
	return out


## Sends off the cards that left, from where they still lie in the hand; then the hand shows `faces`.
func deal(s: Dictionary, faces: Array) -> void:
	look(s)
	hand.set_cards(faces)


## Sends off every card that came to the deck or the pile, or was spent, since the last look.
func look(s: Dictionary) -> void:
	var now := places(s)
	var mixed: bool = s.get("shuffleWave") != _mixed
	var ways := {}  # [from, to] -> uids
	var back := []  # what the reshuffle brought back
	for uid in now:
		var to: String = now[uid]
		var from: String = _was.get(uid, "new")
		if mixed and from == "pile":
			if to != "pile": back.append(uid)
		elif mixed and from != "new" and from != "deck" and from != to and to != "pile":  # it was discarded and reshuffled between two looks
			ways.get_or_add([from, "pile"], []).append(uid)
			back.append(uid)
		elif from != to and to in ["deck", "pile", "spent"]: ways.get_or_add([from, to], []).append(uid)
	_mixed = s.get("shuffleWave")
	var names := {}
	for c in s.hand + s.deck + s.discard + s.ash: names[c.uid] = c.name
	var wait := 0.0
	for way in ways:
		if way[0] in ["deck", "pile"] and ways[way].size() > 1:
			_send_pile(way[0], way[1], ways[way].size(), 0.0)
			continue
		for uid in ways[way].filter(func(id): return id in names):  # some went on to a turret at once
			_send(uid, names[uid], way[0], way[1], wait, 0 if back.has(uid) else 1)
			wait += NEXT
	var next := wait + FLY * 2.0 if back else 0.0  # drawn cards come after the reshuffle
	for uid in now:
		var from: String = _was.get(uid, "new")
		if now[uid] != "hand" or from == "hand": continue
		hand.dealt[uid] = { "at": _spot.bind(uid, "deck" if from == "new" or mixed and from == "pile" else from), "wait": next }
		next += NEXT
	_was = now
	if back: _send_pile("pile", "deck", back.filter(func(uid): return now[uid] == "deck").size(), wait + FLY if wait else 0.0)
	_from.clear()
	_count()


## One card, from where it is seen: it shrinks at once, then whips into its counter.
func _send(uid: float, name: String, from: String, to: String, wait: float, many: int) -> void:
	var c := CardFace.new()
	c.set_width(250.0)
	c.pivot_offset = c.size * 0.5
	c.show_card({ "name": name, "cost": J.s(Cards.CARD[name].cost), "chips": [] })
	var at := _spot(uid, from)
	var big := 0.6
	var turn := 0.0
	var face := hand.face(uid)
	if _from.has(uid): pass
	elif from == "hand" and face:
		big = face.scale.x
		turn = face.rotation
		c.show_card(face.data)
	elif from in ["deck", "pile"]: big = TINY / 250.0
	if to == "spent": return _burn(c, at, big, turn, wait * 3.0)
	_launch(c, at, big, turn, to, wait, many)


func _burn(c: CardFace, at: Vector2, big: float, turn: float, wait: float) -> void:
	if Prefs.v.calm:
		c.free()
		hud.glow("spent")
		return
	c.rotation = turn
	_fires.append(CardBurn.of(c, at, big, hud.counter.bind("spent"), wait))
	add_child(_fires[-1])
	Sound.play("ember")


## Where on the screen a card at this place is seen.
func _spot(uid: float, from: String) -> Vector2:
	if _from.has(uid): return _from[uid]
	if from in ["deck", "pile"]: return hud.counter(from)
	if from == "hero": return field.px(field.hero.place())
	if from.begins_with("pad:"): return field.pad_px(int(from.substr(4))) - Vector2(0, 60)
	if from == "hand":
		var face := hand.face(uid)
		return face.get_global_transform() * (face.size * 0.5) if face else hand.get_global_rect().get_center()
	return Vector2(size.x * 0.5, field.top + 700.0)


## Many cards from one counter to the other: a quick stream of card backs.
func _send_pile(from: String, to: String, many: int, wait: float) -> void:
	Sound.play("flip")
	var n := clampi(many, 1, BACKS)
	for i in n:
		var c := Panel.new()
		c.size = Vector2(TINY, TINY * 1.38)
		c.pivot_offset = c.size * 0.5
		c.mouse_filter = MOUSE_FILTER_IGNORE
		c.add_theme_stylebox_override("panel", Look.box(Look.SLATE, Look.GOLD, 4, 8))
		_launch(c, hud.counter(from), 1.0, 0.0, to, wait + i * NEXT, floori(many * (i + 1.0) / n) - floori(many * float(i) / n))


func _launch(node: Control, at: Vector2, big: float, turn: float, to: String, wait: float, many: int) -> void:
	if Prefs.v.calm or _air.size() >= MOST or not hud.zone(to).has_area():
		node.free()
		hud.glow(to)
		return
	add_child(node)
	var f := { "node": node, "from": at, "big": big, "turn": turn, "to": to, "t": -wait, "many": many }
	_air.append(f)
	_put(f)


## Runs in real time: a card flies also while the battle is held for discarding.
func _process(dt: float) -> void:
	for f in _fires.duplicate():
		if not f.tick(dt): continue
		_fires.erase(f)
		f.queue_free()
		hud.glow("spent")
		_count()
	if _air.is_empty(): return
	for f in _air:
		f.t += dt
		_put(f)
		if f.t < FLY: continue
		f.node.queue_free()
		hud.glow(f.to)
	_air = _air.filter(func(f): return f.t < FLY)
	_count()
	queue_redraw()


func _put(f: Dictionary) -> void:
	var t := clampf(f.t / FLY, 0.0, 1.0)
	var c: Control = f.node
	c.visible = f.t >= 0.0 or f.big > 0.7  # a card of the hand waits in sight; the others only come out when they leave
	var small := lerpf(f.big, TINY / c.size.x, 1.0 - pow(1.0 - t, 3.0))
	var at := _path(f, t)
	c.scale = Vector2(small, small)
	c.rotation = lerpf(f.turn, clampf((hud.counter(f.to).x - f.from.x) / 900.0, -0.6, 0.6), minf(1.0, t * 2.0))
	c.position = at - c.pivot_offset


## Up in an arc and down into the counter, slow at first and ever faster.
func _path(f: Dictionary, t: float) -> Vector2:
	var to: Vector2 = hud.counter(f.to)
	var over := Vector2(lerpf(f.from.x, to.x, 0.4), minf(f.from.y, to.y) - 120.0)
	var e := pow(clampf(t, 0.0, 1.0), 1.8)
	return f.from.lerp(over, e).lerp(over.lerp(to, e), e)


## A streak behind each card, so that the eye can follow it.
func _draw() -> void:
	for f in _air:
		if f.t <= 0.0: continue
		var t: float = f.t / FLY
		for i in 5:
			var glow := Color(Look.GOLD, 0.55 * (1.0 - i / 5.0) * minf(1.0, t * 2.0))
			draw_line(_path(f, t - i * 0.035), _path(f, t - (i + 1) * 0.035), glow, 14.0 - i * 2.4, true)


## The counters count a card once it has arrived.
func _count() -> void:
	hud.coming = { "deck": 0, "pile": 0, "spent": _fires.size() }
	for f in _air: hud.coming[f.to] += f.many
