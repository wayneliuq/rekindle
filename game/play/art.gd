class_name Art
## Finds the picture for everything the rules can name. art/realm1/manifest.json says which file each piece uses, its frames and its
## foot point, so new art goes in by changing files and that list. Pieces without a picture get a plain one, never an error.

const DIR := "res://art/realm1/"
const FOES := { "ranged": "Harpooner", "swift": "Mist Eel", "armoured": "Reef Crab" }

static var man: Dictionary
static var _kept := {}


static func boot() -> void:
	if man.is_empty(): man = JSON.parse_string(FileAccess.get_file_as_string(DIR + "manifest.json"))


static func tex(file: String) -> Texture2D:
	if not _kept.has(file): _kept[file] = load(DIR + file) if ResourceLoader.exists(DIR + file) else null
	return _kept[file]


## Turret pictures are large; the ones a castle does not use are let go when the next one starts.
static func forget_turrets(keep: Array) -> void:
	for name in man.turrets:
		if not keep.has(name): _kept.erase(man.turrets[name].file)


static func slug(name: String) -> String:
	var r := RegEx.create_from_string("[^a-z0-9]+")
	return r.sub(name.to_lower(), "-", true)


## A fused card looks like the part that leads it.
static func art_name(name: String) -> String:
	var parts = J.g(Cards.CARD.get(name), "fused")
	return art_name(parts[0]) if parts else name


static func icon(name: String) -> Texture2D:
	return tex("icons/%s.png" % name)


static func card(name: String) -> Texture2D:
	return tex("cards/%s.webp" % slug(art_name(name)))


static func turret(name: String) -> Dictionary:
	return man.turrets.get(art_name(name), {})


static func prop(name: String) -> Dictionary:
	return man.props.get(name, {})


static func foe(e: Dictionary) -> Dictionary:
	if e.get("boss") and man.foes.has(e.boss): return man.foes[e.boss]
	for trait_ in FOES:
		if e.get(trait_): return man.foes[FOES[trait_]]
	return man.foes["Drowned"]


## Draws frame `i` of a sheet with its foot on `at` (art units), `k` times its own size.
static func draw_on(c: CanvasItem, piece: Dictionary, i: int, at: Vector2, k := 1.0, tint := Color.WHITE) -> void:
	if piece.is_empty(): return
	var t := tex(piece.file)
	if t == null: return
	var cell := t.get_size() / Vector2(piece.cols, piece.rows)
	var unit: float = k / piece.unit
	c.draw_texture_rect_region(t, Rect2(at - Vector2(piece.ax, piece.ay) * unit, cell * unit), Rect2(Vector2(i % int(piece.cols), i / int(piece.cols)) * cell, cell), tint)


## The cost gem and the element sign are cut out of the card frame along their own outline, without the bricks behind them.
static func gem(c: CanvasItem, at: Vector2, h: float, tint := Color.WHITE) -> void:
	_cut(c, at, h / 292.0, PackedVector2Array([Vector2(130, -6), Vector2(254, 130), Vector2(130, 286), Vector2(6, 130)]), Vector2(130, 138), tint)


static func element_sign(c: CanvasItem, at: Vector2, h: float, tint := Color.WHITE) -> void:
	var ring := PackedVector2Array()
	for i in 28: ring.append(Vector2(842, 129) + Vector2.from_angle(TAU * i / 28.0) * 95.0)
	_cut(c, at, h / 190.0, ring, Vector2(842, 129), tint)


static func _cut(c: CanvasItem, at: Vector2, k: float, outline: PackedVector2Array, middle: Vector2, tint: Color) -> void:
	var t := tex("ui/card-front.webp")
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p in outline:
		pts.append(at + (p - middle) * k)
		uvs.append(p / t.get_size())
	c.draw_colored_polygon(pts, tint, uvs, t)
