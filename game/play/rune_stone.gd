class_name RuneStone
## Draws the stone of a rune, and says what the rune does.

const GLOW := { "Aqua": Color("58c6f2"), "Ignis": Color("ff8a4c"), "Terra": Color("8fd06a"), "Fulgur": Color("c3a2ff") }
const GOLD := Color("ffcf70")


## The colour a rune shines in: that of its element, gold for one that is made of several.
static func glow(id: String) -> Color:
	var of: Array = Runes.of(id).get("of", [id])
	return GLOW.get(of[0], GOLD) if J.once(of).size() == 1 else GOLD


static func draw(c: CanvasItem, id: String, at: Vector2, wide: float, tint := Color.WHITE) -> void:
	c.draw_texture_rect(Art.rune(id), Rect2(at - Vector2(wide, wide) * 0.5, Vector2(wide, wide)), false, tint)


## A light around the place of a stone, brighter in the middle.
static func shine(c: CanvasItem, at: Vector2, wide: float, color: Color, strong := 1.0) -> void:
	for i in 7: c.draw_circle(at, wide * (0.48 + 0.035 * i), Color(color, 0.085 * strong), true, -1, true)


## A round number on a gold plate.
static func number(c: CanvasItem, words: String, at: Vector2, fs: int) -> void:
	var w := Look.bold.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(at - Vector2(w * 0.5 + fs * 0.35, fs * 0.58), Vector2(w + fs * 0.7, fs * 1.16))
	c.draw_style_box(Look.flat(Look.INK, Color.TRANSPARENT, 0, int(fs * 0.6)), r.grow(3))
	c.draw_style_box(Look.flat(Look.GOLD, Color.TRANSPARENT, 0, int(fs * 0.55)), r)
	c.draw_string(Look.bold, Vector2(at.x - w * 0.5, at.y + fs * 0.34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("1a1006"))


## A stone that can be tapped. `many` is how many there are: 0 is dark, and 1 says so only where `plus` may come beside it. `plus`: it can be
## merged now, `on`: it is the one chosen.
static func button(id: String, wide: float, many: int, press: Callable, on := false, plus: Variant = null) -> Button:
	var b := Parts.bare(press)
	b.custom_minimum_size = Vector2(wide, wide)
	b.pivot_offset = Vector2(wide, wide) * 0.5
	b.set_meta("rune", id)
	b.draw.connect(func():
		var m := b.size * 0.5
		if on: b.draw_style_box(Look.flat(Color(Look.GOLD, 0.16), Look.GOLD, 4, int(wide * 0.2)), Rect2(m - Vector2(wide, wide) * 0.5, Vector2(wide, wide)))
		draw(b, id, m, wide * 0.94, Color.WHITE if many else Color(0.62, 0.66, 0.74) if plus else Color(0.3, 0.34, 0.4))
		if many > 1 or many and plus != null: number(b, str(many), m + Vector2(wide, wide) * 0.34, int(wide * 0.24))
		if plus: _plus(b, m + Vector2(wide, -wide) * 0.33, wide * 0.13))
	return b


static func _plus(c: CanvasItem, at: Vector2, r: float) -> void:
	c.draw_circle(at, r + 3.0, Look.INK, true, -1, true)
	c.draw_circle(at, r, Look.GREEN, true, -1, true)
	for v in [Vector2(r, 0), Vector2(0, r)]: c.draw_line(at - v * 0.55, at + v * 0.55, Look.INK, r * 0.34)


## What a rune does, as a text of a card: what it gives, and its price in red.
static func line(id: String, named := true) -> String:
	var r := Runes.of(id)
	var out := "[color=#f1c56c][b]%s[/b][/color]  " % id if named else ""
	out += r.gives
	return out + (" [color=#%s]%s[/color]" % [Look.CORAL.to_html(false), r.pays] if r.pays else "")


static func says(id: String, size: int, named := true) -> String:
	return Words.rules(line(id, named), size)
