class_name DeckRail
extends VBoxContainer
## What stands between the table and the hand: filters by element and type, sorting, a bar to jump along the hand, searching, and the
## words to search by. What is chosen lives in the page, so it stays when the page is built again.

var bar: DeckBar
var _page: DeckPage
var _filters := Parts.line([], 10)
var _row := Parts.line([], 14)
var _words := Parts.strip(84)
var _field: LineEdit
var _menu: Control


func _init(page: DeckPage) -> void:
	_page = page
	mouse_filter = MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 16)
	for n in [_filters, _row, _words]: add_child(n)


func _exit_tree() -> void:
	close_menu()


func fill() -> void:
	close_menu()
	_words.visible = _page.search != null and not _page.word
	_fill_filters()
	if _page.search == null: _fill_row()
	elif not is_instance_valid(_field): _fill_search()  # else the keyboard stays
	if _words.visible and not _words.get_child_count():
		var most := DeckPage.count_words(_page.mine(_page.c)).slice(0, 20)
		_words.add_child(Parts.line(most.map(func(w): return word_button(_page, w[0], w[1])), 12))


## A square button with a drawing.
static func sign_button(art: Callable, press: Callable) -> Button:
	var b := Look.fill(Look.button("", press), Look.SLATE, 20)
	b.custom_minimum_size = Vector2(112, 104)
	b.draw.connect(art.bind(b))
	return b


static func arrow(down: bool, press: Callable) -> Button:
	var y := 9.0 if down else -9.0
	return sign_button(func(b: Button):
		var mid := b.size * 0.5
		b.draw_polyline([mid + Vector2(-20, -y), mid + Vector2(0, y), mid + Vector2(20, -y)], Look.PAPER, 7.0, true), press)


func _fill_filters() -> void:
	Look.clear(_filters)
	var mine := _page.mine(_page.c)
	for e in DeckPage.ELEMENTS:
		if not mine.any(func(n): return Runes.el_of(n) == e): continue
		_filters.add_child(_filter(_page.elements, e, func(b: Button): Art.element_sign(b, e, b.size * 0.5, 74.0)))
	for t in DeckPage.TYPES:
		if not mine.any(func(n): return Cards.CARD[Runes.card_of(n)].type == t[0]): continue
		_filters.add_child(_filter(_page.types, t[0], func(b: Button):
			b.draw_texture_rect(Art.icon(t[1]), Rect2(b.size * 0.5 - Vector2(33, 33), Vector2(66, 66)), false)))


func _filter(on: Array, what: String, art: Callable) -> Button:
	var b := sign_button(art, func():
		if on.has(what): on.erase(what)
		else: on.append(what)
		_page.again())
	b.custom_minimum_size = Vector2(40, 104)
	if on.has(what): Look.fill(b, Look.GOLD.darkened(0.25), 20)
	return Parts.grow(b)


func _fill_search() -> void:
	_clear_row()
	_field = LineEdit.new()
	_field.text = _page.search
	_field.placeholder_text = "Name or word"
	_field.custom_minimum_size.y = 104
	_field.add_theme_font_size_override("font_size", 44)
	_field.add_theme_color_override("font_color", Look.PAPER)
	for state in ["normal", "focus"]: _field.add_theme_stylebox_override(state, Look.box(Look.SLATE, Look.GOLD, 4, 20, 24))
	_field.text_changed.connect(func(text: String):
		_page.search = text
		_page.again())
	_row.add_child(Parts.grow(_field))
	var x := Look.fill(Look.deal(["@close"], _page._done_searching), Look.SLATE, 20)
	x.custom_minimum_size = Vector2(112, 104)
	_row.add_child(x)


func _clear_row() -> void:
	Look.clear(_row)
	_field = null
	bar = null


func _fill_row() -> void:
	_clear_row()
	var by := Look.fill(Look.deal([_page.sort, "▲" if _page.up else "▼"], _open_menu), Look.SLATE, 20)
	by.custom_minimum_size = Vector2(200, 104)
	_row.add_child(by)
	bar = DeckBar.new()
	bar.groups = { "Cost": ["0", "1", "2", "3", "4", "5+"], "Rarity": DeckPage.RARITY, "Element": DeckPage.ELEMENTS,
		"Type": DeckPage.TYPES.map(func(x): return "@" + x[1]) }[_page.sort]
	bar.down = not _page.up
	bar.jumped.connect(_page.jump)
	_row.add_child(Parts.grow(bar))
	_row.add_child(_chip() if _page.word or _page.mate or _page.hers else sign_button(_lens, func():
		_page.search = ""
		_page.grid = true
		_page.again()
		_field.grab_focus()))
	_row.add_child(arrow(_page.grid, func():
		_page.grid = not _page.grid
		_page.again()))


static func _lens(b: Button) -> void:
	var m := b.size * 0.5
	b.draw_arc(m + Vector2(-5, -5), 17.0, 0, TAU, 24, Look.PAPER, 6.5, true)
	b.draw_line(m + Vector2(8, 8), m + Vector2(22, 22), Look.PAPER, 7.5, true)


## What the hand is limited to: a word, or a small picture of the card or the hero. A tap shows everything again.
func _chip() -> Button:
	var chip := Look.deal([_page.word, "@close"], func():
		_page.word = ""
		_page.mate = ""
		_page.hers = ""
		_page.again(), true, 36)
	if not _page.word:
		var room := Vector2(76, 76)
		var f := DeckTile.of(_page.mate, 0, "", 1, room) if _page.mate else DeckTile.face(Decks.open(_page.c.d).hero, room)
		f.mouse_filter = MOUSE_FILTER_IGNORE
		f.size_flags_vertical = SIZE_SHRINK_CENTER
		chip.get_child(0).get_child(0).replace_by(f)
	chip.custom_minimum_size.y = 104
	return chip


func _open_menu() -> void:
	if _menu:
		close_menu()
		return
	var v := Parts.column(8)
	for by in DeckPage.SORTS:
		var on: bool = by == _page.sort
		var b := Look.deal([by] + (["▲" if _page.up else "▼"] if on else []), func():
			_page.up = not _page.up if on else true
			_page.sort = by
			_page.again())
		Look.fill(b, Parts.ON if on else Look.SLATE, 18)
		b.custom_minimum_size = Vector2(300, 104)
		v.add_child(b)
	var c := _page.c
	_menu = Control.new()  # a tap beside the choices closes them
	_menu.gui_input.connect(func(ev): if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT and not ev.pressed: close_menu())
	var p := Parts.plate(v)
	p.get_theme_stylebox("panel").set_content_margin_all(12)
	_menu.add_child(p)
	c.add_child(_menu)
	_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	p.position = c.get_global_transform().affine_inverse() * _row.global_position - Vector2(0, p.get_combined_minimum_size().y + 12)


func close_menu() -> void:
	if is_instance_valid(_menu): _menu.queue_free()
	_menu = null


## A keyword with how many cards have it. A tap shows those.
static func word_button(page: DeckPage, k: String, n: int) -> Button:
	var b := Look.fill(Look.deal([k, str(n)], page.show_word.bind(k), false, 36), Look.SLATE, 40)
	b.custom_minimum_size.y = 84
	b.get_child(0).get_child(1).add_theme_color_override("font_color", Look.GOLD)
	return b
