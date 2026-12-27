class_name Guide
extends Control
## The tutorial. It shows one thing at a time, on the thing itself: the rest goes dark, a finger shows the move, a few words say
## why, and it is over when the player has done it. A step shows only when its move can be made right now, and never together
## with a panel. What the player has seen is kept in d.tut: a lesson's name, or "try-…" for a move still to be shown.

const TYPE_LESSON := { "Spell": "spells", "Trap": "forts", "Monument": "forts", "Equip": "equips" }  ## card types join the deck with a lesson
const STEPS := ["place", "call", "draw", "more", "salvage", "sites", "cast", "trap", "next", "monument", "equip", "ranged", "affinity", "menu"]  ## the first that can show, shows
const MENU := {  ## what opened -> its tab, the words at the menu button, the words at the tab
	"realms": ["home", "A new realm is open", "Choose your realm and hero here"],
	"skills": ["lab", "You have a skill point", "Spend your skill point here"],
	"research": ["lab", "Research is open", "Start your first project here"],
	"deck": ["deck", "You can build your own deck", "Choose your cards here"],
	"ranks": ["deck", "Shards make your cards stronger", "Tap a card here to raise its rank"],
}
const TOUR := ["place", "call", "draw", "more"]  ## the first steps follow each other without a pause
const REST := 3.0  ## seconds between two other steps
const SOFT := 9.0  ## seconds a hint stays that asks for nothing
const LONGEST := 240.0  ## seconds of play the battle steps may take; what is not shown by then is open without a word
const LOOP := 2.2  ## seconds of one showing of a move

var play: Control
var step := ""
var view := {}  ## words, holes (rect, corner), card, from, to, hold, tap
var _rest := 0.0
var _age := 0.0
var _picks := 0.0  ## pads the player could open a moment ago
var _made := {}  ## how much of each move there was a moment ago
var _trading := false  ## the player was discarding a moment ago
var _shade := ColorRect.new()
var _bubble := PanelContainer.new()
var _words := Label.new()
var _skip: Button
var _finger := TextureRect.new()
var _ghost: CardFace


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = false
	var m := ShaderMaterial.new()
	m.shader = load("res://play/guide.gdshader")
	_shade.material = m
	_shade.mouse_filter = MOUSE_FILTER_IGNORE
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.show_behind_parent = true
	_ghost = CardFace.new()
	_ghost.set_width(200)
	_ghost.visible = false
	_finger.texture = load("res://ui/finger.svg")
	_finger.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_finger.size = Vector2(132, 156)
	_finger.pivot_offset = Vector2(54, 6)
	_finger.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.add_theme_stylebox_override("panel", Look.box(Color("1b2b3b"), Color(Look.GOLD, 0.85), 3, 30, 30))
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.add_theme_font_override("font", Look.bold)
	_words.add_theme_font_size_override("font_size", 46)
	_bubble.add_child(_words)
	_skip = Look.button("Skip tutorial", func(): play.skip_lessons())
	_skip.add_theme_font_size_override("font_size", 34)
	_skip.custom_minimum_size = Vector2(270, 92)
	Look.fill(_skip, Color(Look.INK, 0.8), 46)
	for n in [_shade, _ghost, _finger, _bubble, _skip]: add_child(n)


func _d() -> Dictionary: return play.d
func _s() -> Dictionary: return play.s


## The battle waits while a move is shown.
func holds() -> bool:
	return visible and view.get("hold", false)


func clear() -> void:
	step = ""
	view = {}
	visible = false
	_rest = 0.0
	_picks = _s().padPicks
	_made = _count()
	play.hand.lifted = -1.0


# ---------------- what the player learns when ----------------
func _learn(l: String, then := []) -> void:
	var late: Array = play.held_back(l)
	if not Dynasty.learn(_d(), l): return
	var kinds := TYPE_LESSON.keys().filter(func(k): return TYPE_LESSON[k] == l)
	if kinds:
		Siege.shuffle_in(_s(), late)
		var deck: Array = _s().deck
		kinds.reverse()
		for k in kinds:  # one of each kind comes with the next waves, so its move is shown soon
			var i := deck.rfind_custom(func(c): return Cards.CARD[c.name].type == k)
			if i >= 0: deck.append(deck.pop_at(i))
	for t in then: _d().tut["try-" + t] = true
	if MENU.has(l): _d().tut.menu = _d().tut.get("menu", []) + [l]
	play.save()


## Lessons that open something do so as soon as they are due. How it is shown comes when the move can be made.
func _due() -> void:
	var d := _d()
	var s := _s()
	if _turrets() >= 2: _learn("spells", ["cast"])
	if s.wave >= 3.0: _learn("forts", ["trap", "next", "monument"])
	if s.wave >= 5.0 and _turrets(): _learn("equips", ["equip"])
	if d.tut.get("clock", 0.0) >= LONGEST: _over()
	if d.meta.realms >= 2.0: _learn("realms")
	if d.level >= Num.N.levelsPerPoint: _learn("skills")
	if d.meta.emberEarned >= Meta.RESEARCH_UNLOCK: _learn("research")
	if d.sieges >= 1.0: _learn("deck")
	if d.meta.shards > 0.0 and d.sieges >= 4.0: _learn("ranks")
	# moves the player has made, shown or not
	if s.padPicks < _picks: _learn("sites")
	_picks = s.padPicks
	if step == "salvage" and _trading and not play.discarding: _learn("salvage")
	_trading = play.discarding
	var now := _count()
	for what in now:
		if now[what] > _made.get(what, 0.0): _tried(what)
	_made = now


## The battle steps have had their time: every kind of card joins the deck, and no more moves are shown.
func _over() -> void:
	var d := _d()
	for l in ["spells", "forts", "equips", "draw", "salvage", "sites", "ranged", "affinity"]: _learn(l)
	for k in d.tut.keys(): if k.begins_with("try-") and k != "try-monument": d.tut.erase(k)  # a Monument comes later, from a pack or a spoil


func _count() -> Dictionary:
	var s := _s()
	var out := { "place": s.plays, "call": s.wave, "cast": s.spellsCast, "trap": 0.0, "monument": 0.0, "equip": 0.0 }
	for f in s.back:
		if f != null: out["monument" if Siege.is_monument(s, f.card.name) else "trap"] += 1.0
	for on in s.slots + s.back:
		if on != null: out.equip += J.arr(J.nn(on.get("equips"), on.get("gear"))).size()
	return out


## The moves still to be shown are not shown any more.
func forget() -> void:
	for k in _d().tut.keys(): if k in ["menu", "clock"] or k.begins_with("try-"): _d().tut.erase(k)


## Shows the moves again, each when it can be made. Nothing the player has is taken away.
func replay() -> void:
	for l in ["draw", "salvage", "sites", "ranged", "affinity", "clock"]: _d().tut.erase(l)
	for t in ["place", "call", "cast", "trap", "next", "monument", "equip"]: _d().tut["try-" + t] = true
	clear()


func _tried(what: String) -> void:
	_d().tut.erase("try-" + what)


## Called whenever something may have changed.
func refresh() -> void:
	if play.ended.is_empty(): _due()
	var free: bool = not play.tip.visible and not play.tester.sheet.visible and (not play.castle.pop.visible if play.castle.visible else not play.sheet.visible and play.ended.is_empty() and not play.paused)
	var next := {}
	var name_ := ""
	if free and step:
		next = _view(step)
		name_ = step
		if next.is_empty() and _look_away(): return
	if free and next.is_empty() and _rest <= 0.0 and play._drag < 0.0 and Time.get_ticks_msec() > play._banner_until:
		for n in STEPS:
			next = _view(n)
			name_ = n
			if next: break
	if next.is_empty(): name_ = ""
	if step and name_ != step: _rest = maxf(_rest, 0.4 if TOUR.has(step) else REST)
	if step and name_ and name_ != step:  # one step's end is never another's start
		next = {}
		name_ = ""
	if name_ != step: _age = 0.0
	step = name_
	view = next
	visible = not view.is_empty()
	play.hand.lifted = view.get("card", -1.0)
	z_index = 66 if play.castle.visible else 45
	if view: _dress()


## While a card is in the player's hand the step stays, whatever the card.
func _look_away() -> bool:
	return play._drag >= 0.0 and not view.is_empty()


func _dress() -> void:
	_words.text = view.words
	_words.autowrap_mode = TextServer.AUTOWRAP_OFF
	var w := Look.bold.get_string_size(view.words, HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x
	if w > 800.0:  # two lines of about the same length
		_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_words.custom_minimum_size.x = minf(860.0, w * 0.5 + 90.0)
	else: _words.custom_minimum_size.x = 0.0
	_skip.visible = view.hold and not play.castle.visible


# ---------------- the steps ----------------
func _view(name_: String) -> Dictionary:
	var d := _d()
	var s := _s()
	if play.castle.visible and name_ != "menu": return {}
	var clear_ := Siege.field_clear(s)
	match name_:
		"place":
			if d.tut.get("try-place") or (d.sieges == 0.0 and s.plays == 0.0 and not Dynasty.learned(d, "draw")): return _drag_to("Turret", "Drag a turret onto a glowing circle")
		"call":
			if clear_ and play.hud.view.call.kind in ["go", "boss"] and ((d.tut.get("try-call") and not d.tut.get("try-place")) or (d.sieges == 0.0 and s.wave == 0.0 and s.plays > 0.0 and not Dynasty.learned(d, "draw"))): return _point("Tap to call the first wave" if s.wave == 0.0 else "Tap to call the next wave", play.hud.zone("call"), 26.0, true)
		"draw":
			if s.wave >= 1.0 and clear_ and not Dynasty.learned(d, "draw"): return _note("Every wave you call gives +%s mana and a new card" % J.s(Num.N.manaPerWave), play.hud.zone("mana"))
		"more":
			if d.sieges == 0.0 and _turrets() == 1 and Dynasty.learned(d, "draw") and not Dynasty.learned(d, "spells"): return _drag_to("Turret", "Build a second turret")
		"salvage":
			if Dynasty.learned(d, "draw") and not Dynasty.learned(d, "salvage") and Siege.over_hand(s) > 0.0:
				if not play.discarding: return _point("Your hand is full. Tap Discard", play.hud.zone("call"), 26.0, true)
				return _point("Tap a card to discard for mana", Rect2(20, play.hand.position.y + 20, size.x - 40, 400), 40.0, true)
		"sites":
			if s.padPicks > 0.0 and not Dynasty.learned(d, "sites"):
				var best := _middle(Siege.candidates(s).map(func(x): return play.field.px(play.field.site_art(x))))
				if best != Vector2.INF: return _point("Tap a plus to open a new pad there", _round(best), 999.0, true)
		"cast": if d.tut.get("try-cast"): return _drag_to("Spell", "")
		"trap": if d.tut.get("try-trap"): return _drag_to("Trap", "Drag this Trap onto the path. Traps work after a few waves")
		"monument": if d.tut.get("try-monument"): return _drag_to("Monument", "Drag this Monument beside the path. Monuments help your turrets")
		"equip": if d.tut.get("try-equip"): return _drag_to("Equip", "Drag this onto a turret for more power")
		"next":
			if d.tut.get("try-next") and not d.tut.get("try-trap"): return _note("The next waves. Orange means your Trap is strong against them", play.hud.zone("next"))
		"ranged":
			if not Dynasty.learned(d, "ranged"):
				for e in s.enemies:
					if e.get("ranged") and not e.dead and e.spawnAt <= s.t and e.y < 90.0: return _note("Ranged enemies shoot your turrets from a distance", _round(play.field.px(play.field._foe_at(e)) - Vector2(0, 40)), 999.0)
		"affinity":
			if s.wave >= 4.0 and s.affEl == "Water" and s.aff >= 3.0 and not Dynasty.learned(d, "affinity"):
				return _note("Water cards build Affinity. Every %s, your hand costs 1 less" % J.s(Siege.perk_every(s)), play.hud.zone("aff"))
		"menu":
			var due: Array = d.tut.get("menu", [])
			if due.is_empty(): return {}
			var to: Array = MENU[due[0]]
			if not play.castle.visible: return _hint(to[1], play.hud.zone("menu").grow(-6)) if clear_ else {}
			var tab: Control = play.castle.tab_button(to[0])
			if play.castle.tab == to[0] or tab == null: _menu_done()
			else: return _hint(to[2], tab.get_global_rect())
	return {}


func _menu_done() -> void:
	_d().tut.menu.pop_front()
	if _d().tut.menu.is_empty(): _d().tut.erase("menu")


## Something to press.
func _point(words: String, r: Rect2, corner := 26.0, hold := false) -> Dictionary:
	return { "words": words, "holes": [[r, corner]], "hold": hold, "tap": false } if r.size.x > 0.0 else {}


## Something to know. A tap anywhere goes on.
func _note(words: String, r: Rect2, corner := 26.0) -> Dictionary:
	var v := _point(words, r, corner, true)
	if v: v.tap = true
	return v


## Something new that can wait: no dark, the battle goes on, and it leaves by itself.
func _hint(words: String, r: Rect2) -> Dictionary:
	return _point(words, r)


## A card of this type to drag, and where to. Nothing when the hand has none that can be played now.
func _drag_to(kind: String, words: String) -> Dictionary:
	var s := _s()
	var field: Field = play.field
	var cards: Array = play.hand.cards.duplicate()
	if kind == "Spell": cards = cards.filter(func(c): return Siege.spell_aim(c.name) != "map") + cards.filter(func(c): return Siege.spell_aim(c.name) == "map")
	for shown in cards:
		var c = J.find(s.hand, func(x): return x.uid == shown.uid)
		if c == null or Cards.CARD[c.name].type != kind or not Siege.can_afford(s, c): continue
		var at := Vector2.INF
		var say := words
		if kind == "Spell":
			if not Siege.castable(s, c) or Cards.FX[c.name].get("choose") or Cards.FX[c.name].get("fuse"): continue
			var aim := Siege.spell_aim(c.name)
			var foes: Array = s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t and e.y < 88.0 and e.y > 8.0)
			if foes.is_empty(): return {}
			foes.sort_custom(func(a, b): return a.y < b.y)
			at = field.px(field._foe_at(foes[foes.size() / 2]))
			say = "Drag this spell onto the enemies" if aim != "map" else "Drag this spell onto the map to cast"
		else:
			var pads: Array = _empty() if kind != "Equip" else range(s.slots.size()).filter(func(i): return s.slots[i] != null)
			if kind in ["Trap", "Monument"]: pads = pads.filter(func(i): return Siege.fits(s, c.name, i))
			at = _middle(pads.map(func(i): return field.pad_px(i)))
		if at == Vector2.INF: continue
		var card: Rect2 = play.hand.rect(c.uid)
		return { "words": say, "holes": [[_round(at), 999.0], [card, 24.0]], "card": c.uid, "face": shown, "from": card.get_center(), "to": at, "hold": true, "tap": false }
	return {}


func _turrets() -> int:
	return _s().slots.filter(func(t): return t != null).size()


func _empty() -> Array:
	var s := _s()
	return range(s.slots.size()).filter(func(i): return s.slots[i] == null and s.back[i] == null)


func _round(at: Vector2) -> Rect2:
	return Rect2(at - Vector2(105, 105), Vector2(210, 210))


## The place nearest the middle of the map, where a finger and its shadow hide least.
func _middle(list: Array) -> Vector2:
	var best := Vector2.INF
	for p in list:
		if best == Vector2.INF or p.distance_to(size * Vector2(0.5, 0.42)) < best.distance_to(size * Vector2(0.5, 0.42)): best = p
	return best


# ---------------- on screen ----------------
func _process(dt: float) -> void:
	_rest = maxf(0.0, _rest - dt)
	if not play.castle.visible and not play.sheet.visible and not play.paused and play.ended.is_empty() and _age < 20.0:  # someone who puts the phone away misses nothing
		_d().tut.clock = minf(LONGEST, _d().tut.get("clock", 0.0) + dt)
	if not visible: return
	_age += dt
	if step == "menu" and not play.castle.visible and _age > SOFT:
		_menu_done()
		play.save()
		return refresh()
	modulate.a = minf(1.0, _age * 5.0)
	var dragging: bool = play._drag >= 0.0
	var holes := _holes()
	_shade.visible = view.hold
	if view.hold:
		var m: ShaderMaterial = _shade.material
		m.set_shader_parameter("size", size)
		m.set_shader_parameter("many", holes.size())
		var rects: Array[Vector4] = []
		var corners: Array[float] = []
		for i in 4:
			var r: Rect2 = holes[i][0].grow(8) if i < holes.size() else Rect2()
			rects.append(Vector4(r.get_center().x, r.get_center().y, r.size.x * 0.5, r.size.y * 0.5))
			corners.append(minf(holes[i][1], minf(r.size.x, r.size.y) * 0.5) if i < holes.size() else 0.0)
		m.set_shader_parameter("holes", rects)
		m.set_shader_parameter("round_", corners)
	# the words stand by the place they are about, on the side with room
	var b := _bubble.get_combined_minimum_size()
	_bubble.size = b
	var aim: Rect2 = holes[0][0]
	var over := aim.position.y - b.y - 56.0
	var under := over < 330.0
	_bubble.position = Vector2(clampf(aim.get_center().x - b.x * 0.5, Look.EDGE, size.x - Look.EDGE - b.x), aim.end.y + 56.0 if under else over)
	_skip.position = Vector2((size.x - _skip.size.x) * 0.5, 268.0 if _bubble.position.y > 390.0 else play.hud.dock_y() - 120.0)
	_show_move(dragging)
	queue_redraw()


## What stays bright: without the card's place in the hand once the card has left it.
func _holes() -> Array:
	return view.holes.slice(0, 1) if view.has("card") and play._drag >= 0.0 else view.holes


## The finger takes the card to its place, or presses what is to be pressed.
func _show_move(dragging: bool) -> void:
	var moves := view.has("card")
	_ghost.visible = moves and not dragging and not Prefs.v.calm
	_finger.visible = not dragging and not view.tap and view.hold
	if not _finger.visible: return
	var t := fmod(_age, LOOP) / LOOP
	if Prefs.v.calm: t = 0.12
	var at: Vector2 = view.holes[0][0].get_center()
	var down := 0.0
	if moves:
		_ghost.show_card(view.face)
		var go := smoothstep(0.2, 0.68, t)
		at = (view.from as Vector2).lerp(view.to, go) + Vector2(sin(go * PI) * 60.0, 0)
		down = smoothstep(0.1, 0.18, t) * (1.0 - smoothstep(0.72, 0.8, t))
		_ghost.position = at - _ghost.size * 0.5 - Vector2(0, 40.0 * down)
		_ghost.scale = Vector2.ONE * lerpf(1.0, 0.75, go)
		_ghost.modulate.a = 0.85 * down
		_finger.modulate.a = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.86, 0.98, t))
	else:
		down = 0.5 - 0.5 * cos(_age * 5.0)
		_finger.modulate.a = 1.0
		at.y += 20.0
	_finger.scale = Vector2.ONE * lerpf(1.12, 0.96, down)
	_finger.position = at - _finger.pivot_offset + Vector2(0, 14.0 * (1.0 - down))


func _draw() -> void:
	if view.is_empty(): return
	var beat := 0.5 + 0.5 * sin(_age * 4.5)
	for h in _holes():
		var r: Rect2 = h[0].grow(8.0 + 7.0 * beat)
		draw_style_box(Look.box(Color.TRANSPARENT, Color(Look.GOLD, 0.95 - 0.45 * beat), 5, int(minf(h[1] + 10.0, minf(r.size.x, r.size.y) * 0.5))), r)
	# the bubble's point
	var aim: Rect2 = view.holes[0][0]
	var b := Rect2(_bubble.position, _bubble.size)
	var x := clampf(aim.get_center().x, b.position.x + 60.0, b.end.x - 60.0)
	var up := b.position.y > aim.position.y
	var y := b.position.y + 2.0 if up else b.end.y - 2.0
	draw_colored_polygon(PackedVector2Array([Vector2(x - 24, y), Vector2(x + 24, y), Vector2(x, y + (-28.0 if up else 28.0))]), Look.GOLD)


## A tap goes on from something to know. It does nothing else.
func _input(ev: InputEvent) -> void:
	if not visible or not view.get("tap", false) or not ev is InputEventMouseButton or ev.button_index != MOUSE_BUTTON_LEFT: return
	if _skip.visible and _skip.get_global_rect().has_point(ev.position): return
	get_viewport().set_input_as_handled()
	if ev.pressed or _age < 0.5: return
	if step == "next": _tried("next")
	else: _learn(step)
	play.save()
	refresh()
