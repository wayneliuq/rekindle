class_name PackOpening
extends Control
## Opening packs, over the whole screen. You tear the wrapper yourself. Common and Uncommon cards go by quickly, and every Rare waits
## for your tap and gets a moment of its own. The cards are yours and saved before this starts, so Skip, a call or a closed app
## loses nothing. A tap while something moves hurries it along. With Reduce motion it is never shown: see PacksPage._open().

signal _went

const WIDE := 780.0  ## the card of the moment
const ORDER := ["Rare", "Uncommon", "Common"]
const LIGHT := { "Rare": Color("ffc55c"), "Uncommon": Color("9fbcff"), "Common": Color("8fb0bd") }
const RUSH := 3.0  ## how much faster it goes after a tap

var c: Castle
var phase := ""  ## what a touch does now: tear, wait, or (empty) hurry
var _cards: Array = []  ## what was drawn, sorted by rarity: { name, rarity, result, pack, at, w, tile, face, back }
var _theme: Dictionary
var _tint: Color
var _world := Control.new()
var _stage := ColorRect.new()
var _table := Control.new()  ## the small cards
var _front := Control.new()  ## the large ones
var _bags := Control.new()
var _sparks := Sparks.new()
var _words := Control.new()
var _hint: Label
var _said: Control  ## the words around the card of the moment
var _packs: Array = []  ## { bag, at, turn, done }
var _tear := 0.0
var _ticks := 0
var _rush := 1.0
var _owed := 0.0  ## a wait ends with a frame, a little late: the next one is that much shorter
var _moving: Array[Tween] = []
var _shake := 0.0
var _tremble := 0.0
var _afloat := 0.0  ## seconds the large card has been waiting to be read
var _now: CardTurn  ## the card of the moment
var _held := false
var _from := Vector2.ZERO
var _last := Vector2.ZERO
var _swept := 0.0
var _lean := Vector2.ZERO
var _picked := Vector2(-1, -1)  ## where the last tap was
var _clock := 0.0
var _next_ember := 0.0
var _calm := 0.0  ## seconds without a touch while one is wanted


static func open(castle: Castle, id: String, tint: Color, drawn: Array) -> void:
	shut(castle)
	var o := new()
	o.name = "PackOpening"
	o.c = castle
	o._theme = J.find(Meta.THEMES, func(t): return t.id == id)
	o._tint = tint
	o._cards = sorted(drawn)
	castle.add_child(o)
	o._run()


static func shut(castle: Castle) -> void:
	var o := castle.get_node_or_null("PackOpening")
	if o == null: return
	o.name = "Shut"
	o.phase = "over"
	o.visible = false
	o.queue_free()  # not at once: this can be called in the middle of the frame its own _wait() goes on in


## The drawn cards by rarity, the finest first; new ones before copies.
static func sorted(drawn: Array) -> Array:
	var out := []
	for i in drawn.size():
		var x: Dictionary = drawn[i]
		out.append({ "name": x.name, "rarity": Cards.CARD[x.name].rarity, "result": x.result, "pack": int(i / Meta.PACK_SIZE), "nth": i })
	var key := func(x) -> Array: return [ORDER.find(x.rarity), -Foil.tier(x.name), 0 if x.result is String and x.result == "new" else 1, x.name, x.nth]
	out.sort_custom(func(a, b): return key.call(a) < key.call(b))
	return out


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	for n in [_world, _words]: add_child(n)
	for n in [_stage, _table, _front, _bags, _sparks]: _world.add_child(n)
	for n in [_world, _words, _stage, _table, _front, _bags, _sparks]:
		n.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		n.mouse_filter = MOUSE_FILTER_IGNORE
	# larger than the screen, so nothing shows at the edge when it shakes
	for side in [[SIDE_LEFT, -60.0], [SIDE_TOP, -60.0], [SIDE_RIGHT, 60.0], [SIDE_BOTTOM, 60.0]]: _stage.set_offset(side[0], side[1])
	_stage.material = ShaderMaterial.new()
	_stage.material.shader = preload("res://menus/opening/stage.gdshader")
	_shade("size", size + Vector2(120, 120))
	_shade("tint", Vector3(_tint.r, _tint.g, _tint.b))
	_shade("mist", 0.0)
	_light(size * 0.5)
	_hint = Look.label("", 44, Look.PAPER, Look.bold)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.size = Vector2(size.x, 60)
	_hint.position = Vector2(0, size.y - 250.0)
	_hint.modulate.a = 0.0
	_words.add_child(_hint)
	var skip := Look.button("Skip", _finish)
	Look.fill(skip, Color(Look.SLATE, 0.55))
	skip.mouse_filter = MOUSE_FILTER_STOP
	skip.size = Vector2(170, 92)
	skip.position = Vector2(size.x - Look.EDGE - 170.0, 120)
	_words.add_child(skip)


# ---------------- the whole of it ----------------
func _run() -> void:
	modulate.a = 0.0
	_tw().tween_property(self, "modulate:a", 1.0, 0.16)
	_ease("mist", 0.0, 1.0, 0.6)
	_lay()
	await _arrive()
	await _cue("Swipe to open", "tear")
	await _burst_open()
	if _packs.size() > 1: await _deal()
	else: await _stack()
	await _wait(0.45)
	_finish()


func _finish() -> void:
	if phase == "over": return
	phase = "over"
	for t in _moving: if t and t.is_valid(): t.kill()
	Sound.play("claim")
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.22)
	t.tween_callback(queue_free)
	mouse_filter = MOUSE_FILTER_IGNORE


## Where every small card ends up: a row of Rares, then the Uncommons, then the Commons. One pack is one row under the large card.
func _lay() -> void:
	var many: int = int(_cards.size() / Meta.PACK_SIZE)
	var room := minf(size.x, 1300.0) - 2.0 * Look.EDGE
	var rows := []  # [cards, width of a card, gap between two, how many fill the row: a last row that is not full starts at the left]
	if many == 1: rows.append([_cards, minf(230.0, (room - 16.0 * (_cards.size() - 1)) / _cards.size()), 16.0, _cards.size()])
	else:
		var rare := _cards.filter(func(x): return x.rarity == "Rare")
		var rest := _cards.filter(func(x): return x.rarity != "Rare")
		if rare: rows.append([rare, minf(210.0, (room - 16.0 * (rare.size() - 1)) / rare.size()), 16.0, rare.size()])
		var columns := 7
		for i in range(0, rest.size(), columns): rows.append([rest.slice(i, i + columns), (room - 12.0 * (columns - 1)) / columns, 12.0, columns])
	var ratio := CardFace.SMALL.y / CardFace.SMALL.x
	var tall := -16.0
	for r in rows: tall += r[1] * ratio + 16.0
	if many > 1: tall += 50.0
	var y := (size.y - tall) * 0.5 if many > 1 else minf(size.y - tall - 290.0, size.y * 0.5 + 640.0)
	for r in rows:
		var w: float = r[1]
		var x: float = (size.x - (r[3] * w + (r[3] - 1) * r[2])) * 0.5
		for card in r[0]:
			card.w = w
			card.at = Vector2(x + w * 0.5, y + w * ratio * 0.5)
			x += w + r[2]
			_tile(card)
		y += w * ratio + 16.0 + (50.0 if many > 1 and r[0][0].rarity == "Rare" else 0.0)


## A small card, face down. Its middle is its place.
func _tile(card: Dictionary) -> void:
	var tile := Control.new()
	tile.mouse_filter = MOUSE_FILTER_IGNORE
	tile.visible = false
	card.face = c.pages.packs._face(c, card.name)
	card.face.set_width(card.w)
	card.back = SpoilFace.back(card.w)
	if card.rarity == "Rare":
		card.halo = Panel.new()
		var box := Look.box(Color.TRANSPARENT, Color.TRANSPARENT, 0, 20)
		box.bg_color = LIGHT.Rare
		box.shadow_color = Color(LIGHT.Rare, 0.42)
		box.shadow_size = 46
		card.halo.add_theme_stylebox_override("panel", box)
		card.halo.mouse_filter = MOUSE_FILTER_IGNORE
		card.halo.size = card.back.size - Vector2(14, 14)
		card.halo.position = -card.halo.size * 0.5
		card.halo.modulate.a = 0.0
		tile.add_child(card.halo)
	for f in [card.face, card.back]:
		f.position = -f.size * 0.5
		f.pivot_offset = f.size * 0.5
		tile.add_child(f)
	card.face.visible = false
	card.tile = tile
	_table.add_child(tile)


# ---------------- the packs ----------------
func _arrive() -> void:
	var n := int(_cards.size() / Meta.PACK_SIZE)
	var mid := size * Vector2(0.5, 0.47)
	for i in n:
		var bag := PackBag.new(_theme, _tint, 760.0 if n == 1 else 400.0, i * 3.7).face(_theme.id)
		var off := i - (n - 1) * 0.5
		var its := { "bag": bag, "at": mid + Vector2(off * 80.0, off * off * 7.0), "turn": off * 0.052, "done": false, "land": 0.0, "power": 1.0 }
		var inside := _cards.filter(func(x): return x.pack == i).map(func(x): return x.rarity)
		bag.light = LIGHT[inside.reduce(func(a, b): return a if ORDER.find(a) < ORDER.find(b) else b)]
		_bags.add_child(bag)
		bag.put(Vector2(mid.x, -bag.size.y))
		_packs.append(its)
	Sound.play("whoosh")
	for i in n:
		var its: Dictionary = _packs[i]
		its.bag.rotation = its.turn + (0.5 if i % 2 else -0.5)
		var t := _tw().set_parallel()
		t.tween_property(its.bag, "position", its.at - its.bag.size * 0.5, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		t.tween_property(its.bag, "rotation", its.turn, 0.42)
		t.chain().tween_callback(_landed.bind(its))
		if n > 1: await _wait(0.055)
	await _wait(0.50)


func _landed(its: Dictionary) -> void:
	its.land = 1.0
	var one := _packs.size() == 1
	Sound.play("pack")
	Prefs.buzz(22 if one else 10)
	_shake = maxf(_shake, 14.0 if one else 6.0)
	var foot: Vector2 = its.at + Vector2(0, its.bag.size.y * 0.4)
	_sparks.burst(foot, 26 if one else 5, _tint, 900.0, Vector2(its.bag.size.x, 60))
	if one: _sparks.ring(its.at, Color(_tint, 0.5), 760.0, 0.6)


## The finger has torn this much of it, from 0 to 1. Ten packs are torn by one swipe, one after the other.
func _tear_to(to: float) -> void:
	if phase != "tear": return
	to = clampf(to, _tear, 1.0)
	if to == _tear: return
	if _tear == 0.0: _say_hint("")
	_tear = to
	var n := _packs.size()
	if n == 1:
		_packs[0].bag.tear = to
		if int(to * 9.0) > _ticks:
			_ticks = int(to * 9.0)
			Prefs.buzz(6)
			if _ticks % 3 == 1: Sound.play("rip")
			var b: PackBag = _packs[0].bag
			_sparks.burst(b.position + Vector2(b.size.x * to, b.size.y * PackBag.LINE), 5, b.light, 700.0)
	else:
		for i in n:
			if to >= (i + 1.0) / n - 0.001 and not _packs[i].done: _rip(_packs[i])
	if to >= 1.0:
		phase = ""
		_went.emit()


## One of ten: torn, and its cards are already on their way out.
func _rip(its: Dictionary) -> void:
	its.done = true
	Prefs.buzz(12)
	Sound.play("rip")
	var bag: PackBag = its.bag
	var t := _tw()
	t.tween_property(bag, "tear", 1.0, 0.13)
	t.tween_callback(func(): bag.rip(_tw()))
	var mouth: Vector2 = its.at + Vector2(0, -bag.size.y * 0.36).rotated(its.turn)
	_sparks.burst(mouth, 9, bag.light, 1100.0)
	var mine := _cards.filter(func(x): return x.pack == _packs.find(its))
	for j in mine.size():
		var tile: Control = mine[j].tile
		tile.position = its.at
		tile.rotation = its.turn
		tile.scale = Vector2.ONE * 220.0 / mine[j].w
		var up: Vector2 = its.at + Vector2((j - 1.5) * 46.0, -bag.size.y * 0.5 - randf_range(120, 420)).rotated(its.turn)
		var fly := _tw().set_parallel()
		fly.tween_callback(tile.show).set_delay(0.08)
		fly.tween_property(tile, "position", up, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC).set_delay(0.08 + j * 0.02)
		fly.tween_property(tile, "rotation", its.turn + randf_range(-0.5, 0.5), 0.42).set_delay(0.08)


## The packs are open: light comes out, the wrappers drop away.
func _burst_open() -> void:
	var one := _packs.size() == 1
	_rush = 1.0
	if one:
		var b: PackBag = _packs[0].bag
		b.rip(_tw())
		Sound.play("open")
		Prefs.buzz(35)
		_shake = 16.0
		_sparks.burst(b.position + b.size * Vector2(0.5, PackBag.LINE), 60, b.light, 1700.0, Vector2(b.size.x, 40))
		_sparks.glow(b.position + b.size * Vector2(0.5, PackBag.LINE), Color(b.light, 0.7), 760.0, 0.9)
		await _wait(0.32)
	else:
		await _wait(0.30)
		Sound.play("open")
		Prefs.buzz(35)
		_shake = 12.0
	for its in _packs:
		its.done = true
		its.land = 0.0
		var t := _tw().set_parallel()
		t.tween_property(its.bag, "position:y", size.y + 300.0, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BACK if one else Tween.TRANS_QUAD)
		t.tween_property(its.bag, "rotation", its.turn * 3.0 + (0.25 if one else 0.0), 0.55)
		t.tween_method(func(x): its.power = x, 1.0, 0.0, 0.45)
		t.chain().tween_callback(its.bag.hide)


# ---------------- ten packs: the table ----------------
func _deal() -> void:
	# all cards gather in one pile
	var pile := size * Vector2(0.5, 0.0) + Vector2(0, size.y - 420.0)
	Sound.play("whoosh")
	for i in _cards.size():
		var tile: Control = _cards[i].tile
		var t := _tw().set_parallel()
		var move := t.tween_property(tile, "position", pile + Vector2(randf_range(-5, 5), -i * 1.6), 0.38)
		move.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC).set_delay(i * 0.004)
		t.tween_property(tile, "rotation", randf_range(-0.05, 0.05), 0.38)
	await _wait(0.60)
	# from the pile to the table, the common ones first
	var order := _cards.duplicate()
	order.reverse()
	for card in order:
		var rare: bool = card.rarity == "Rare"
		_table.move_child(card.tile, -1)
		_send(card, not rare)
		await _wait({ "Common": 0.042, "Uncommon": 0.085, "Rare": 0.20 }[card.rarity])
	await _wait(0.35)
	# every Rare in its own time: the one you tap, or the next
	var left := _cards.filter(func(x): return x.rarity == "Rare")
	while left:
		for x in _cards: if x.rarity != "Rare": _tw().tween_property(x.tile, "modulate", Color(0.5, 0.52, 0.58), 0.3)
		await _cue("Tap a Rare" if left.size() > 1 else "Tap the Rare")
		var card: Dictionary = left[-1]
		for x in left: if Rect2(x.at - x.face.size * 0.5, x.face.size).grow(8).has_point(_picked): card = x
		left.erase(card)
		await _out(card)
		await _cue("", "wait", true)
		_home(card)
		await _wait(0.18)
	for x in _cards: _tw().tween_property(x.tile, "modulate", Color.WHITE, 0.25)
	await _wait(0.35)


## A small card flies to its place, and turns over on the way.
func _send(card: Dictionary, turn: bool) -> void:
	var tile: Control = card.tile
	var time := 0.30 if turn else 0.36
	var t := _tw().set_parallel()
	t.tween_property(tile, "position", card.at, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(tile, "scale", Vector2.ONE, time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	t.tween_property(tile, "rotation", 0.0, time)
	if not turn:
		t.chain().tween_callback(func():
			Sound.play("pack")
			Prefs.buzz(20)
			_shake = maxf(_shake, 7.0)
			_sparks.ring(card.at, Color(LIGHT.Rare, 0.7), 330.0, 0.5)
			_sparks.burst(card.at, 14, LIGHT.Rare, 800.0, card.face.size)
			card.waits = true)
		return
	card.face.scale.x = 0.0
	var f := _tw()
	f.tween_property(card.back, "scale:x", 0.0, time * 0.45).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
	f.tween_callback(func():
		card.back.visible = false
		_shown(card)
		Sound.play("flip")
		if card.rarity == "Uncommon":
			Prefs.buzz(8)
			_sparks.burst(card.at, 5, LIGHT.Uncommon, 500.0, card.face.size))
	f.tween_property(card.face, "scale:x", 1.0, time * 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The front of a small card, with a gold edge if it is new.
func _shown(card: Dictionary) -> void:
	card.face.visible = true
	if _new(card):
		var its: Dictionary = card.face.data.duplicate()
		its.mark = Look.GOLD
		card.face.show_card(its)


static func _new(card: Dictionary) -> bool:
	return card.result is String and card.result == "new"


# ---------------- one pack: a stack in your hands ----------------
func _stack() -> void:
	var mid := _middle()
	var order := _cards.duplicate()
	order.reverse()
	for card in order:
		card.large = _large(card)
		card.large.position = size * Vector2(0.5, 0.47)
		card.large.scale = Vector2.ONE * 0.62
	for i in range(order.size() - 1, -1, -1): _front.move_child(order[i].large, -1)
	Sound.play("whoosh")
	for i in order.size():
		var t := _tw().set_parallel()
		t.tween_property(order[i].large, "position", mid + Vector2(0, i * 13.0), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		t.tween_property(order[i].large, "scale", Vector2.ONE * (1.0 - i * 0.012), 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await _wait(0.5)
	for i in order.size():
		var card: Dictionary = order[i]
		if i == 0: await _cue("Tap to turn")
		for k in range(i, order.size()): _tw().tween_property(order[k].large, "position", mid + Vector2(0, (k - i) * 13.0), 0.2)
		if card.rarity == "Rare": await _moment(card)
		else: await _turn(card)
		await _cue("", "wait", true)
		_home(card)
		await _wait(0.12)


## A Common or an Uncommon turns over.
func _turn(card: Dictionary) -> void:
	_now = card.large
	var t := _tw()
	t.tween_property(_now, "yaw", 0.0, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await _wait(0.08)
	Sound.play("flip")
	Prefs.buzz(12)
	if card.rarity == "Uncommon":
		Sound.play("glint")
		_sparks.burst(_middle(), 26, LIGHT.Uncommon, 1100.0, Vector2(WIDE, WIDE * 1.3))
	await _wait(0.16)
	_tell(card)
	await _wait(0.10)


# ---------------- the card of the moment ----------------
func _middle() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 - (180.0 if _packs.size() == 1 else 60.0))


func _large(card: Dictionary) -> CardTurn:
	var cost := J.s(Cards.ranked_cost(card.name, Meta.rank_of(c.d.meta, card.name)))
	var t := CardTurn.new(CardFace.whole(c.next, card.name, cost, WIDE, Callable()), Art.frame(Cards.look(card.name)), LIGHT[card.rarity])
	_front.add_child(t)
	return t


## A Rare leaves the table and comes to the middle.
func _out(card: Dictionary) -> void:
	card.large = _large(card)
	card.large.position = card.at
	card.large.scale = Vector2.ONE * card.w / WIDE
	card.waits = false
	card.tile.visible = false
	Sound.play("whoosh")
	var t := _tw().set_parallel()
	t.tween_property(_table, "modulate", Color(0.6, 0.62, 0.7, 0.10), 0.3)
	t.tween_property(card.large, "position", _middle(), 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(card.large, "scale", Vector2.ONE * 0.92, 0.34).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	await _wait(0.30)
	await _moment(card)


## A Rare: the light gathers behind its back, it spins, and it lands face up in a burst. The costliest ones take a breath longer and
## shine in every colour.
func _moment(card: Dictionary) -> void:
	_now = card.large
	var grand := Foil.tier(card.name) == Foil.SUNBURST
	var mid := _middle()
	var gold: Color = LIGHT.Rare
	var charge := 1.05 if grand else 0.72
	_light(mid)
	_shade("prism", 1.0 if grand else 0.25)
	_ease("rays", 0.0, 0.55, charge)
	Sound.play("riser-long" if grand else "riser")
	_sparks.gather(mid, 70 if grand else 42, gold, 900.0, charge)
	_say_hint("")
	var t := _tw().set_parallel()
	t.tween_property(_now, "heat", 1.0, charge).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(self, "_tremble", 1.0, charge).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_now, "scale", Vector2.ONE * 0.86, charge).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	for i in 5:
		Prefs.buzz(6 + 3 * i)
		await _wait(charge * [0.30, 0.25, 0.19, 0.15, 0.11][i])
	t.kill()  # or its last step would set the card trembling again, and nothing would stop it
	_tremble = 0.0
	# the turn
	var spin := _tw().set_parallel()
	spin.tween_property(_now, "yaw", -2.0 * PI, 0.62).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	var pop := _tw()
	pop.tween_property(_now, "scale", Vector2.ONE * 1.14, 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	pop.tween_property(_now, "scale", Vector2.ONE, 0.42).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	await _wait(0.13)
	Sound.play("rare-grand" if grand else "rare-turn")
	Prefs.buzz(70 if grand else 45)
	_shake = 30.0 if grand else 20.0
	_sparks.glow(mid, Color(gold, 0.85), 1250.0 if grand else 1000.0, 0.95)
	_sparks.ring(mid, Color(gold, 0.95), 1000.0, 0.75)
	if grand: _sparks.ring(mid, Color(0.75, 0.9, 1.0, 0.8), 1250.0, 0.9, 0.12)
	if grand: for i in 6: _sparks.burst(mid, 18, Color.from_hsv(i / 6.0, 0.45, 1.0), 2300.0, Vector2(WIDE, WIDE * 1.3) * 0.7)
	else: _sparks.burst(mid, 90, gold, 2100.0, Vector2(WIDE, WIDE * 1.3) * 0.7)
	_ease("rays", 0.55, 1.0 if grand else 0.8, 0.3)
	await _wait(0.32)
	_now.yaw = fposmod(_now.yaw, TAU) if _rush == 1.0 else 0.0
	_tell(card)
	await _wait(0.30)


## The words around the large card: how rare it is, and what it brought.
func _tell(card: Dictionary) -> void:
	if _said: _said.queue_free()
	_said = Control.new()
	_said.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_said.mouse_filter = MOUSE_FILTER_IGNORE
	_words.add_child(_said)
	var rare: bool = card.rarity == "Rare"
	var top := _middle().y - WIDE * CardFace.WHOLE.y / CardFace.WHOLE.x * 0.5
	var l := Look.label(Words.rarity(card.name), 150 if rare else 72, PacksPage.RARITY[card.rarity], Look.title)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
	l.add_theme_constant_override("shadow_outline_size", 26)
	l.size = Vector2(size.x, 190)
	l.position = Vector2(0, top - (190.0 if rare else 160.0))
	l.pivot_offset = l.size * 0.5
	_said.add_child(l)
	var under := Parts.line([], 20)
	if card.result is float or card.result is int: under.add_child(Parts.pill(["+" + J.s(card.result), "@shards"], false))
	else:
		if _new(card): under.add_child(Parts.pill(["New"]))
		under.add_child(Parts.dots(PacksPage._have(c, card.name)))
	under.alignment = BoxContainer.ALIGNMENT_CENTER
	under.size = Vector2(size.x, 60)
	under.position = Vector2(0, 2.0 * _middle().y - top + 24.0)
	_said.add_child(under)
	l.scale = Vector2.ONE * (1.7 if rare else 1.15)
	_said.modulate.a = 0.0
	var t := _tw().set_parallel()
	t.tween_property(_said, "modulate:a", 1.0, 0.14)
	t.tween_property(l, "scale", Vector2.ONE, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


## The large card goes to its place on the table.
func _home(card: Dictionary) -> void:
	var big: CardTurn = card.large
	_now = null
	if _said:
		var gone := _said
		_said = null
		var g := _tw()
		g.tween_property(gone, "modulate:a", 0.0, 0.1)
		g.tween_callback(gone.queue_free)
	var rays: float = _stage.material.get_shader_parameter("rays") if _stage.material.get_shader_parameter("rays") else 0.0
	if rays: _ease("rays", rays, 0.0, 0.3)
	_front.move_child(big, -1)
	var t := _tw().set_parallel()
	t.tween_property(_table, "modulate", Color.WHITE, 0.25)
	t.tween_property(big, "position", card.at, 0.28).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(big, "scale", Vector2.ONE * card.w / WIDE, 0.28).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(big, "yaw", 0.0, 0.1)
	t.tween_property(big, "pitch", 0.0, 0.1)
	t.chain().tween_callback(func():
		card.tile.position = card.at
		card.tile.scale = Vector2.ONE
		card.tile.rotation = 0.0
		card.tile.visible = true
		card.back.visible = false
		if card.has("halo"): card.halo.visible = false
		_shown(card)
		Prefs.buzz(8)
		if card.rarity == "Rare": _sparks.burst(card.at, 12, LIGHT.Rare, 600.0, card.face.size)
		big.queue_free())


# ---------------- time and touch ----------------
## A tween that a tap can hurry.
func _tw() -> Tween:
	var t := create_tween()
	t.set_speed_scale(_rush)
	_moving = _moving.filter(func(x): return x and x.is_valid())
	_moving.append(t)
	return t


func _wait(time: float) -> void:
	time += _owed
	while time > 0.0 or phase == "over":  # once it is over nothing more happens
		await get_tree().process_frame
		time -= get_process_delta_time() * _rush
	_owed = maxf(time, -0.1)


func _hurry() -> void:
	_rush = RUSH
	for t in _moving: if t and t.is_valid(): t.set_speed_scale(_rush)


## Waits for the player. The words come up at once, or, when `later`, only for someone who hesitates.
func _cue(words: String, what := "wait", later := false) -> void:
	_rush = 1.0
	_owed = 0.0
	for t in _moving: if t and t.is_valid(): t.set_speed_scale(1.0)
	phase = what
	_afloat = 0.0
	_calm = 0.0 if later else -1.0
	if words: _say_hint(words)
	await _went
	_say_hint("")


func _go() -> void:
	phase = ""
	_went.emit()


func _say_hint(words: String) -> void:
	if words: _hint.text = words
	var t := create_tween()
	t.tween_property(_hint, "modulate:a", 1.0 if words else 0.0, 0.2)


func _gui_input(e: InputEvent) -> void:
	accept_event()
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		_held = e.pressed
		if e.pressed:
			_from = e.position
			_last = e.position
			_swept = 0.0
			return
		if _swept > 30.0:
			if phase == "tear" and _tear > 0.55: _tear_rest()
			return
		_picked = e.position
		match phase:
			"tear": _tear_rest()
			"wait": _go()
			"": _hurry()
	elif e is InputEventMouseMotion and _held:
		_swept += e.position.distance_to(_last)
		if phase == "tear" and _swept > 30.0: _tear_to(_tear + absf(e.position.x - _last.x) / (size.x * 0.62))
		_last = e.position


## A tap, or a swipe that got most of the way, tears the rest by itself.
func _tear_rest() -> void:
	var t := _tw()
	t.tween_method(_tear_to, _tear, 1.0, (0.38 if _packs.size() == 1 else 0.75) * (1.0 - _tear) + 0.02)


func _process(dt: float) -> void:
	Frames.wake()
	_clock += dt
	_shade("clock", _clock)
	_sparks.step(dt * lerpf(1.0, _rush, 0.5))
	_next_ember -= dt
	if _next_ember < 0.0:
		_next_ember = 0.11
		_sparks.ember(_tint)
	# the packs hang in the air and lean towards the finger
	for i in _packs.size():
		var its: Dictionary = _packs[i]
		its.bag.shine((0.9 + 0.1 * sin(_clock * 3.0)) * (1.0 if _packs.size() == 1 else 0.34) * its.power, _clock)
		if its.land <= 0.0 or phase != "tear": continue
		its.bag.put(its.at + Vector2(0, sin(_clock * 2.1 + i * 0.35) * 9.0 * minf(1.0, _clock)))
		its.bag.rotation = its.turn + sin(_clock * 1.3 + i * 0.2) * 0.012 + (0.02 * _tear if _packs.size() == 1 else 0.0)
	# a Rare that still lies face down glows
	for card in _cards:
		if card.get("waits"):
			var beat := 0.5 + 0.5 * sin(_clock * 3.4 + card.at.x * 0.004)
			card.back.self_modulate = Color(1.1, 1.05, 0.95).lerp(Color(1.6, 1.32, 0.88), beat)
			card.halo.modulate.a = move_toward(card.halo.modulate.a, 0.55 + 0.45 * beat, dt * 4.0)
			if randf() < dt * 5.0: _sparks.burst(card.at, 1, LIGHT.Rare, 160.0, card.face.size)
	# the large card leans with a finger that moves on it
	var lean := ((_last - _from) / 420.0).limit_length(1.0) if _held and phase == "wait" and _now else Vector2.ZERO
	_lean = _lean.lerp(lean, 1.0 - exp(-dt * 12.0))
	if _now and phase == "wait":
		_afloat += dt
		var ease_ := smoothstep(0.0, 1.6, _afloat)  # it comes to rest first, then starts to float
		_now.yaw = -_lean.x * 0.6 + sin(_afloat * 0.9) * 0.05 * ease_
		_now.pitch = _lean.y * 0.45 + sin(_afloat * 0.65) * 0.03 * ease_
		_now.position = _middle() + Vector2(0, sin(_afloat * 1.25) * 11.0 * ease_)
	Foil.hand = _lean * 0.7
	if _tremble > 0.0 and _now: _now.rotation = sin(_clock * 47.0) * 0.022 * _tremble
	elif _now: _now.rotation = 0.0
	_shake *= exp(-dt * 7.0)
	_world.position = Vector2(sin(_clock * 61.0), cos(_clock * 53.0)) * _shake if _shake > 0.3 else Vector2.ZERO
	if phase == "wait" and _calm >= 0.0:
		_calm += dt
		if _calm > 1.3:
			_calm = -1.0
			_say_hint("Tap to go on")


func _exit_tree() -> void:
	Foil.hand = Vector2.ZERO


# ---------------- the light behind ----------------
func _shade(what: String, to: Variant) -> void:
	_stage.material.set_shader_parameter(what, to)


func _light(at: Vector2) -> void:
	_shade("at", at + Vector2(60, 60))


func _ease(what: String, from: float, to: float, time: float) -> void:
	_tw().tween_method(func(x): _shade(what, x), from, to, time)
