class_name Toll
extends Control
## A pad that costs cards or a building is paid for where those are: the player taps the cards in the hand, or the building on the map.
## A tap anywhere else takes the pad back. The siege waits meanwhile. `play` is play.gd.

var play: Control
var _site := -1.0
var _line := PanelContainer.new()
var _words := Look.label("", 42, Look.PAPER, Look.bold)


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visible = false
	z_index = 46  # over the hand
	_line.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.97), Look.GOLD, 3, 22, 14))
	_line.mouse_filter = MOUSE_FILTER_PASS
	var x := Look.fill(Look.deal(["@close"], stop))
	x.custom_minimum_size = Vector2(84, 76)
	_line.add_child(Parts.line([_words, x], 16))
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_line)


func on() -> bool:
	return visible


## The pad was dropped on this place. What can pay for the pad is lit.
func ask(site: float) -> void:
	_site = site
	play.hand.chosen.clear()
	visible = true
	play.field.pad_aim = { "kind": Pads.ready(play.s), "site": site, "ok": true, "at": Vector2.ZERO, "only": true }
	if not _cards(): play.field.focus = payers(play.s)
	_say()


func stop() -> void:
	if not visible: return
	visible = false
	play.hand.chosen.clear()
	play.field.pad_aim = {}
	play.field.focus = []
	play.refresh()


## The pads whose building is strong enough to pay.
static func payers(s: Dictionary) -> Array:
	return range(s.slots.size()).filter(func(i): return Board.stands(s, i) != null and Board.stands(s, i).lvl >= Pads.price(s).n)


func _cards() -> bool:
	return Pads.price(play.s).what == "cards"


func _say() -> void:
	var n: float = Pads.price(play.s).n
	_words.text = "Tap %s to discard" % Parts.plural(n - play.hand.chosen.size(), "card") if _cards() \
		else "Tap a building%s to take down" % (" of level %s or more" % J.s(n) if n > 1.0 else "")


func _gui_input(ev: InputEvent) -> void:
	accept_event()
	if not Look.let_go(ev): return
	if _cards():
		var uid: float = play.hand.card_at(ev.position)
		if uid < 0.0: return stop()
		Sound.play("tap")
		var chosen: Array[float] = play.hand.chosen
		if uid in chosen: chosen.erase(uid)
		else: chosen.append(uid)
		if chosen.size() >= int(Pads.price(play.s).n): return _pay({ "cards": chosen.duplicate() })
		_say()
		play.refresh()
		return
	var i: int = play.field.pad_near(ev.position)
	if i in payers(play.s): _pay({ "pad": float(i) })
	else: stop()


func _pay(with: Dictionary) -> void:
	stop()
	play.put_pad(_site, with)


func _process(_dt: float) -> void:
	if not visible: return
	_line.size = Vector2.ZERO
	var room := _line.get_combined_minimum_size()
	_line.position = Vector2((size.x - room.x) * 0.5, play.hud.dock_y() - room.y - 24.0)
	queue_redraw()


## What can't pay goes dark.
func _draw() -> void:
	var y: float = play.hud.dock_y()
	draw_rect(Rect2(0, 0, size.x, y) if _cards() else Rect2(0, y, size.x, size.y - y), Color(Look.INK, 0.45 if _cards() else 0.6))
