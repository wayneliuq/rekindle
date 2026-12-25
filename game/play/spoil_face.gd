class_name SpoilFace
extends Control
## What a spoil is, as a picture. A card you get is the small card itself. Temper is that card with the anvil on its corner, Remove
## a card back with its sign, since any card can go. A relic or a flask is its own picture.

const SIGN := { "temper": "temper", "burn": "remove" }


static func of(s: Dictionary, o: Dictionary, width := 190.0) -> Control:
	var f := SpoilFace.new()
	f.mouse_filter = MOUSE_FILTER_IGNORE
	f.custom_minimum_size = CardFace.SMALL * width / CardFace.SMALL.x
	f.size = f.custom_minimum_size
	f.size_flags_vertical = SIZE_SHRINK_CENTER
	if o.t in ["heir", "flask"]:
		var pic := Sheet._picture(Art.spoil("relic" if o.t == "heir" else "flask", o.id), Vector2(width, width))
		f.custom_minimum_size.y = width
		f.size = f.custom_minimum_size
		f.add_child(pic)
		return f
	if o.name: f.add_child(CardFace.small(o.name, J.s(Cards.CARD[o.name].cost), Words.chips(s, o.name), width))
	else: f.add_child(back(width))
	if SIGN.has(o.t):
		var n := width * (0.54 if o.name else 0.62)
		var sign_ := Look.icon(SIGN[o.t], n)
		sign_.position = Vector2(width * 0.98 - n, width * 0.86 - n) if o.name else (f.size - Vector2(n, n)) * 0.5
		sign_.size = Vector2(n, n)
		f.add_child(sign_)
	return f


## The back of a card.
static func back(width: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Art.tex("ui/card-back.webp")
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.size = CardFace.SMALL * width / CardFace.SMALL.x
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t
