class_name CardMoves
extends Control
## Cards on their way to the draw deck, the discard pile or the hand, and those that burn away (CardBurn).
## Nobody tells it that a card moved: it looks at where every card of the siege is and was,
## so whatever rule puts a card there, the card is seen flying there.

const FLY := 0.36  ## seconds from where a card was to its counter
const NEXT := 0.035  ## seconds between two cards that leave together
const TINY := 46.0  ## how wide a card is when it arrives
const BACKS := 8  ## a whole pile that moves shows at most this many cards
const BIG := 480.0  ## how wide the card is that comes by itself, above the map
const MOST := 24  ## cards in the air at once; more would only be a blur

var hud: Hud
var hand: Hand
var field: Field
var _was := {}  ## uid -> hand, deck, pile, spent, hero or pad:<number>
var _lay := {}  ## uid of a card in a pile -> the pad where its stand-in was seen
var _mixed = null  ## the round of the last reshuffle
var _from := {}  ## uid -> where on the screen a card was just put down
var _air: Array[Dictionary] = []
var _fires: Array[CardBurn] = []
var _drew := {}  ## the card that just came by itself: uid, for how many seconds it is shown, and what draws it


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


## Another siege: its cards are simply where they are.
func start(s: Dictionary) -> void:
	for f in _air: f.node.queue_free()
	for f in _fires: f.queue_free()
	_air.clear()
	_fires.clear()
	_from.clear()
	_done_drawing()
	_was = places(s)
	_lay = _stand_ins(s)
	_mixed = s.get("shuffleWave")
	_count()


## A card that came with the clock is seen by all: it leaves the deck, turns over large above the map and drops into the hand.
func show_draw(uid: float, long: float) -> void:
	_done_drawing()
	_drew = { "uid": uid, "long": long, "t": -1.0 }


## The player put this card down here, so it leaves from here and not from the hand.
func put_down(uid: float, at: Vector2) -> void:
	_from[uid] = at


static func places(s: Dictionary) -> Dictionary:
	var out := {}
	for i in s.slots.size():
		for on in [s.slots[i], s.back[i]]:
			if on == null: continue
			for c in [on.card] + J.arr(on.get("copies")) + J.arr(on.get("equips")) + J.arr(on.get("gear")): out[c.uid] = "pad:%d" % i
	for e in s.enemies:  # what a boss carries off
		if e.has("loot"): out[e.loot.uid] = "foe:%d" % e.id
		for x in e.get("belly", []): for c in [x.t.card] + x.t.copies + x.t.equips: out[c.uid] = "foe:%d" % e.id
	if s.hero.get("coat"): out[s.hero.coat.uid] = "hero"
	for at in [["hand", s.hand], ["deck", s.deck], ["pile", s.discard], ["spent", s.ash]]:
		for c in at[1]: out[c.uid] = at[0]
	return out


## The cards that something on the map stands in for, and where that is.
static func _stand_ins(s: Dictionary) -> Dictionary:
	var out := {}
	for i in s.slots.size():
		for on in [s.slots[i], s.back[i]]:
			if on == null: continue
			for c in [on.card] + J.arr(on.get("equips")) + J.arr(on.get("gear")): if c.get("of") != null: out[c.of] = "pad:%d" % i
	return out


## Where the cards are that were just built with or put on something: their stand-ins are new on a pad, so they leave from there.
func _built(s: Dictionary, now: Dictionary) -> Dictionary:
	var out := {}
	for i in s.slots.size():
		for on in [s.slots[i], s.back[i]]:
			if on == null: continue
			for c in [on.card] + J.arr(on.get("copies")) + J.arr(on.get("equips")) + J.arr(on.get("gear")):
				if c.get("of") != null and not _was.has(c.uid) and now.get(c.of) == "pile": out[c.of] = _spot(c.uid, "pad:%d" % i)
	return out


## Sends off the cards that left, from where they still lie in the hand; then the hand shows `faces`.
func deal(s: Dictionary, faces: Array) -> void:
	look(s)
	hand.set_cards(faces)


## Sends off every card that came to the deck or the pile, or was spent, since the last look.
func look(s: Dictionary) -> void:
	var now := places(s)
	var mixed: bool = s.get("shuffleWave") != _mixed
	_from.merge(_built(s, now))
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
		elif from != to and (to in ["deck", "pile", "spent"] or from == "hand" and to.begins_with("foe:")): ways.get_or_add([from, to], []).append(uid)
	_mixed = s.get("shuffleWave")
	var names := {}
	for c in s.hand + s.deck + s.discard + s.ash + Bosses.carried(s): names[c.uid] = c.name
	var wait := 0.0
	for way in ways:
		if way[0] in ["deck", "pile"] and ways[way].size() > 1:
			_send_pile(way[0], way[1], ways[way].size(), 0.0)
			continue
		for uid in ways[way].filter(func(id): return id in names):  # some went on to a turret at once
			_send(s, uid, names[uid], way[0], way[1], wait, 0 if back.has(uid) else 1)
			wait += NEXT
	var lay := _stand_ins(s)
	var next := wait + FLY * 2.0 if back else 0.0  # drawn cards come after the reshuffle
	for uid in now:
		var from: String = _was.get(uid, "new")
		if now[uid] != "hand" or from == "hand": continue
		if _lay.has(uid) and not lay.has(uid): from = _lay[uid]  # what stood on the map for it is gone: it comes back from there
		if uid == _drew.get("uid") and not Prefs.v.calm:
			_drew.t = 0.0
			_drew.face = CardFace.small(s, names[uid], J.s(Cards.CARD[names[uid]].cost), Words.chips(s, names[uid]), BIG)
			_drew.face.pivot_offset = _drew.face.size * 0.5
			_drew.face.visible = false
			add_child(_drew.face)
			hand.dealt[uid] = { "at": Callable(), "wait": _drew.long, "there": true }
			Sound.play("flip")
			hud.glow("deck")
			continue
		hand.dealt[uid] = { "at": _spot.bind(uid, "deck" if from == "new" or mixed and from == "pile" else from), "wait": next }
		next += NEXT
	_was = now
	_lay = lay
	if back: _send_pile("pile", "deck", back.filter(func(uid): return now[uid] == "deck").size(), wait + FLY if wait else 0.0)
	_from.clear()
	_count()


## One card, from where it is seen: it shrinks at once, then whips into its counter.
func _send(s: Dictionary, uid: float, name: String, from: String, to: String, wait: float, many: int) -> void:
	var c := CardFace.new()
	c.set_width(250.0)
	c.pivot_offset = c.size * 0.5
	c.show_card({ "name": name, "rank": Words.stones(s, name), "cost": J.s(Cards.CARD[name].cost), "chips": [], "ghost": Gifts.is_gift(name) })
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
	if from.begins_with("foe:"): return field.px(field.bosses.last.get(int(from.substr(4)), Vector2(130, 170)))
	if from == "hand":
		var face := hand.face(uid)
		return face.get_global_transform() * (face.size * 0.5) if face else hand.get_global_rect().get_center()
	return Vector2(size.x * 0.5, field.top + 700.0)


## Many cards from one counter to the other: a quick stream of card backs. The used cards lie at the deck, so its shuffle only shows there.
func _send_pile(from: String, to: String, many: int, wait: float) -> void:
	if to != "spent" and from != "spent":
		Sound.play("flip")
		return hud.glow("deck")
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
	if Prefs.v.calm or _air.size() >= MOST or to == "spent" and not hud.zone(to).has_area():
		node.free()
		_glow(to)
		return
	add_child(node)
	var f := { "node": node, "from": at, "big": big, "turn": turn, "to": to, "t": -wait, "many": many }
	_air.append(f)
	_put(f)


func flying() -> bool:
	return not _air.is_empty() or not _fires.is_empty() or not _drew.is_empty()


## Runs in real time: a card flies also while the battle is held.
func _process(dt: float) -> void:
	for f in _fires.duplicate():
		if not f.tick(dt): continue
		_fires.erase(f)
		f.queue_free()
		hud.glow("spent")
		_count()
	_draw_tick(dt)
	if _air.is_empty(): return
	for f in _air:
		f.t += dt
		_put(f)
		if f.t < FLY: continue
		f.node.queue_free()
		_glow(f.to)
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
	c.rotation = lerpf(f.turn, clampf((_goal(f.to).x - f.from.x) / 900.0, -0.6, 0.6), minf(1.0, t * 2.0))
	c.position = at - c.pivot_offset


## Where a card flies to: a counter, or the boss who snatched it.
func _goal(to: String) -> Vector2:
	return _spot(-1.0, to) if to.begins_with("foe:") else hud.counter(to)


func _glow(to: String) -> void:
	if not to.begins_with("foe:"): hud.glow("deck" if to == "pile" else to)


## Up in an arc and down into the counter, slow at first and ever faster.
func _path(f: Dictionary, t: float) -> Vector2:
	var to := _goal(f.to)
	var over := Vector2(lerpf(f.from.x, to.x, 0.4), minf(f.from.y, to.y) - 120.0)
	var e := pow(clampf(t, 0.0, 1.0), 1.8)
	return f.from.lerp(over, e).lerp(over.lerp(to, e), e)


func _done_drawing() -> void:
	if _drew.has("face"): _drew.face.queue_free()
	_drew = {}
	queue_redraw()


## Where the card that came is on its way, and how wide: up from the deck in an arc, a rest above the map, then down.
func _draw_way(u: float) -> Array:
	var from := hud.deck_at().get_center()
	var top := Vector2(size.x * 0.5, hud.dock_y() - 420.0)
	if u < 0.72:
		var e := smoothstep(0.0, 1.0, minf(1.0, u / 0.38))
		return [from.lerp(top, e) - Vector2(0, sin(e * PI) * 200.0), lerpf(92.0, BIG, e), e]
	var e := pow((u - 0.72) / 0.28, 4.0)
	return [top.lerp(hand.slot(_drew.uid), e), lerpf(BIG, CardFace.SMALL.x, e), 1.0]


func _draw_tick(dt: float) -> void:
	if _drew.get("t", -1.0) < 0.0: return
	_drew.t += dt
	var u: float = _drew.t / _drew.long
	queue_redraw()
	if u >= 1.0: return _done_drawing()
	var way := _draw_way(u)
	var face: CardFace = _drew.face
	var turn := cos(way[2] * PI) if u < 0.72 else -1.0
	face.visible = turn <= 0.0
	face.scale = Vector2(maxf(0.03, absf(turn)), 1.0) * way[1] / BIG
	face.position = way[0] - face.pivot_offset
	face.rotation = 0.0


## The back of the card while it rises, light behind it, and what it is.
func _draw_drawing() -> void:
	if _drew.get("t", -1.0) < 0.0: return
	var u: float = _drew.t / _drew.long
	var way := _draw_way(u)
	if u < 0.45: for j in range(1, 6):
		var then := _draw_way(maxf(0.0, u - j * 0.03))
		draw_circle(then[0], then[1] * 0.3, Color("ffe9a8", 0.13), true, -1, true)
	if u > 0.3 and u < 0.85:
		var q := sin((u - 0.3) / 0.55 * PI)
		for j in 12:
			var ray := Vector2.from_angle(j * TAU / 12.0 + _drew.t * 0.5)
			var side := ray.orthogonal() * 34.0
			var end: Vector2 = way[0] + ray * way[1] * 1.15
			draw_colored_polygon(PackedVector2Array([way[0], end - side, end + side]), Color("ffe9a8", 0.32 * q))
		var words := "New card"
		var w := Look.title.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x
		var at := Vector2((size.x - w) * 0.5, hud.dock_y() - 420.0 - BIG * 0.76)
		draw_string_outline(Look.title, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, 18, Color(Look.INK, 0.8 * q))
		draw_string(Look.title, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color("fff0b8", q))
	var turn := cos(way[2] * PI) if u < 0.72 else -1.0
	if turn <= 0.0: return
	var wide := Vector2(way[1] * maxf(0.03, turn), way[1] * 1.38)
	draw_set_transform(way[0], (1.0 - way[2]) * 0.5)
	draw_texture_rect(Art.tex("ui/card-back.webp"), Rect2(-wide * 0.5, wide), false)
	draw_set_transform(Vector2.ZERO)


## A streak behind each card, so that the eye can follow it.
func _draw() -> void:
	_draw_drawing()
	for f in _air:
		if f.t <= 0.0: continue
		var t: float = f.t / FLY
		for i in 5:
			var glow := Color(Look.GOLD, 0.55 * (1.0 - i / 5.0) * minf(1.0, t * 2.0))
			draw_line(_path(f, t - i * 0.035), _path(f, t - (i + 1) * 0.035), glow, 14.0 - i * 2.4, true)


## The counters count a card once it has arrived.
func _count() -> void:
	hud.coming = { "deck": 0, "pile": 0, "spent": _fires.size() }
	for f in _air: if hud.coming.has(f.to): hud.coming[f.to] += f.many  # what a boss snatches has no counter
