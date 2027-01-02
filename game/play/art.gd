class_name Art
## Finds the picture for everything the rules can name. Each realm's manifest.json says which file each piece uses, its frames and its
## foot point, so new art goes in by changing files and that list. A name without a picture is an error: tests/pictures.gd asks for all.

const ROOT := "res://art/"
const DIR := ROOT + "realm1/"  ## also holds what every realm shares: icons and the card frame
const REALMS := 4
const FOES := [
	{ "mob": "Drowned", "ranged": "Harpooner", "swift": "Mist Eel", "arm": "Reef Crab" },
	{ "mob": "Glassborn", "ranged": "Sun Slinger", "swift": "Dune Skitter", "arm": "Kiln Guard", "shatter": "Shatterling", "shard": "Shardling" },
	{ "mob": "Ploughman", "ranged": "Scarecrow", "swift": "Field Hare", "arm": "Plough Ox", "burrow": "Burrow" },
	{ "mob": "Picksman", "ranged": "Shotfirer", "swift": "Pit Hound", "arm": "Propman", "rope": "Roped Miner" }]
const FRAMES := { "Water": "card-front", "Fire": "card-front-fire", "Earth": "card-front-earth", "Frost": "card-front-frost", "Neutral": "card-front-neutral" }
const BOSSES := { "Coulter": "Coulter the Ploughman" }  ## drawn under a longer name

static var man := { "turrets": {}, "foes": {}, "props": {} }  ## the pieces of all realms
static var _kept := {}
static var _not_plain := RegEx.create_from_string("[^a-z0-9]+")
static var _slugs := {}
static var _no_screen := DisplayServer.get_name() == "headless"  ## as in the tests: Godot's stand-in for a renderer loses a picture when two threads load one


static func boot() -> void:
	if man.turrets: return
	for r in REALMS:
		var home := "realm%d/" % (r + 1)
		var its: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ROOT + home + "manifest.json"))
		for kind in man:
			for name in its[kind]:
				var piece: Dictionary = its[kind][name]
				piece.file = home + piece.file
				for c in piece.get("clips", {}).values(): c.file = home + c.file
				if kind == "props": for c in piece.get("turn", {}).values(): c.file = home + c.file
				man[kind][name] = its[kind][name]


static func tex(file: String) -> Texture2D:
	if not _kept.has(file):
		var path := (ROOT if ["realm", "relics/", "runes/", "summon/"].any(file.begins_with) else DIR) + file
		_kept[file] = load(path)
	return _kept[file]


static func let_go(file: String) -> void:
	_kept.erase(file)


## The picture if it is loaded; if not, it starts to load in the background and this gives null.
static func tex_soon(file: String) -> Texture2D:
	if _no_screen or _kept.has(file): return tex(file)
	var path := ROOT + file
	match ResourceLoader.load_threaded_get_status(path):
		ResourceLoader.THREAD_LOAD_INVALID_RESOURCE: ResourceLoader.load_threaded_request(path)
		ResourceLoader.THREAD_LOAD_LOADED: _kept[file] = ResourceLoader.load_threaded_get(path)
		ResourceLoader.THREAD_LOAD_FAILED: _kept[file] = null
	return _kept.get(file)


## Has an enemy's motions loaded by the time it arrives.
static func warm(piece: Dictionary) -> void:
	for c in piece.get("clips", {}).values(): tex_soon(c.file)


const BESIDE := { "odile": "clockwork", "wren": "bird" }  ## what two heroes have with them, with sheets of its own


## Has one hero's motions loaded, and lets go of the others': their sheets are large.
static func hero_soon(id: String) -> void:
	for name in man.props:
		if not name.begins_with("hero:"): continue
		for c in man.props[name].get("turn", {}).values():
			if name in ["hero:" + id, "hero:" + BESIDE.get(id, "")]: tex_soon(c.file)
			else: _kept.erase(c.file)


## Lets go of the enemies of the other realms: with all their directions they are large.
static func forget_foes(realm: float) -> void:
	var home := "realm%d/" % (int(realm) + 1)
	for piece in man.foes.values():
		for c in piece.get("clips", {}).values(): if not c.file.begins_with(home): _kept.erase(c.file)


## Lets go of the bosses' pictures, except the ones named.
static func forget_bosses(keep: Array) -> void:
	for name in man.foes:
		if man.foes[name].get("big") and not keep.has(name):
			for c in man.foes[name].clips.values(): _kept.erase(c.file)


## Turret pictures are large; the ones a castle does not use are let go when the next one starts. `cards` are all of its cards.
static func forget_turrets(cards: Array) -> void:
	var keep := J.once(cards.map(art_name))
	for name in man.turrets:
		if not keep.has(name):
			for file in _files(man.turrets[name]): _kept.erase(file)
	for name in keep:  # the others are ready by the time their card is played
		for piece in [man.turrets.get(name), man.props.get("spell:" + name)]:
			if piece:
				for file in _files(piece): tex_soon(file)


static func _files(piece: Dictionary) -> Array:
	return piece.clips.values().map(func(c): return c.file) if piece.has("clips") else [piece.file]


static func slug(name: String) -> String:
	if not _slugs.has(name): _slugs[name] = _not_plain.sub(name.to_lower(), "-", true)
	return _slugs[name]


## An evolved card looks like its base card.
static func art_name(name: String) -> String:
	return Evo.base(name)


static func icon(name: String) -> Texture2D:
	return tex("icons/%s.png" % name)


## The picture of one relic, by its id.
static func relic(id: String) -> Texture2D:
	return tex("relics/relic-%s.webp" % id)


## The stone of a rune. tools/make_runes.py draws them.
static func rune(id: String) -> Texture2D:
	return tex("runes/%s.webp" % id.to_lower())


## The hall inside a realm's castle, behind the menus.
static func hall(realm: float) -> Texture2D:
	return tex("realm%d/hall.webp" % (int(realm) + 1))


static func card(name: String) -> Texture2D:
	var shown := art_name(name)
	return tex("realm%d/cards/%s.webp" % [realm_of(shown), slug(shown)])


## The realm whose folder holds a card's pictures. The cards of no realm are with the first one's.
static func realm_of(name: String) -> int:
	return maxi(0, Cards.REALMS.find(Cards.CARD[name].collection)) + 1


static func turret(name: String) -> Dictionary:
	return man.turrets.get(art_name(name), {})


static func prop(name: String) -> Dictionary:
	return man.props.get(name, {})


## The picture for an enemy's id in the rules, such as "vul:swift" or a boss's name.
static func foe_by_id(id: String) -> Dictionary:
	var at := Ledger.REALM_IDS.find(id.get_slice(":", 0))
	if at < 0: return man.foes.get(BOSSES.get(id, id), man.foes["Drowned"])
	return man.foes[FOES[at].get(id.get_slice(":", 1), FOES[at].mob)]


static func foe(e: Dictionary, realm: float) -> Dictionary:
	var boss := Lane.big(e)
	if boss:
		var by_health := 1 if e.hp >= e.max * 0.66 else 2 if e.hp >= e.max * 0.33 else 3
		var shape: String = ["", " II", " III"][(Bosses.act(e) if Bosses.bars(e) > 1 else by_health) - 1]
		return man.foes[boss + shape] if shape and man.foes.has(boss + shape) else foe_by_id(boss)
	for look in [["rope", "rope"], ["shard", "shard"], ["shatter", "shatter"], ["ranged", "ranged"], ["swift", "swift"], ["armoured", "arm"]]:
		if e.get(look[0]) and FOES[int(realm)].has(look[1]): return man.foes[FOES[int(realm)][look[1]]]
	return man.foes[FOES[int(realm)].mob]


## The degrees a motion's sheet faces: 0 is down the screen, minus is left. The rest say so in their name, such as w-40.
const FACES := { "w0": 0.0, "w1": -60.0, "w2": 60.0, "h": 0.0 }


static func faces(clip: String) -> float:
	return FACES[clip] if FACES.has(clip) else clip.substr(1).to_float()


## The sheet of a motion (w walk, h hit) that faces nearest to `deg`. The one shown before is kept a little longer, so that nobody flickers between two.
static func clip_toward(piece: Dictionary, motion: String, deg: float, shown := "") -> String:
	var best := ""
	var far := INF
	for c in piece.clips:
		if c[0] != motion: continue
		var off := absf(faces(c) - deg) - (3.0 if c == shown else 0.0)
		if off < far:
			far = off
			best = c
	return best


static var _tiled := {}  ## file -> per frame: corners in picture pixels, where they are on the sheet, and the triangles


## A frame of a picture kept as tiles (tools/tiles.py): what stands still in all frames is stored once.
static func _pieced(piece: Dictionary, i: int, size: Vector2) -> Array:
	var how: Dictionary = piece.tiles
	var all: Dictionary = _tiled.get_or_add(piece.file, {})
	if not all.has("index"): all.index = Marshalls.base64_to_raw(how.index).decompress(int(how.bytes), FileAccess.COMPRESSION_DEFLATE)
	if all.has(i): return all[i]
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var tris := PackedInt32Array()
	var wide := int(how.wide)
	var many := wide * int(how.high)
	for j in many:
		var n: int = all.index.decode_u16((i * many + j) * 2) - 1
		if n < 0: continue
		var from: Vector2 = Vector2(j % wide, floori(j / float(wide))) * how.tile
		var on: Vector2 = Vector2(n % int(how.across), floori(n / float(how.across))) * (how.tile + 2.0 * how.rim) + Vector2.ONE * how.rim
		var a := pts.size()
		for q in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
			pts.append(from + q * how.tile)
			uvs.append((on + q * how.tile) / size)
		tris.append_array([a, a + 1, a + 2, a, a + 2, a + 3])
	all[i] = [pts, uvs, tris]
	return all[i]


## Draws frame `i` of a sheet with its foot on `at` (art units), `k` times its own size. `thrown` lifts it off the ground (y) and
## leans it to the side (x, as a share of its height).
static func draw_on(c: CanvasItem, piece: Dictionary, i: int, at: Vector2, k := 1.0, tint := Color.WHITE, thrown := Vector2.ZERO) -> void:
	if piece.is_empty(): return
	var t := tex(piece.file)
	if t == null: return
	var cell := t.get_size() / Vector2(piece.cols, piece.rows)
	var unit: float = k / piece.unit
	if piece.has("tiles"):
		var part_ := _pieced(piece, i, t.get_size())
		var pts_: PackedVector2Array = Transform2D(0.0, Vector2.ONE * unit, 0.0, at - Vector2(piece.ax, piece.ay) * unit) * part_[0]
		RenderingServer.canvas_item_add_triangle_array(c.get_canvas_item(), part_[2], pts_, PackedColorArray([tint]), part_[1],
			PackedInt32Array(), PackedFloat32Array(), t.get_rid())
		return
	var box := Rect2(at - Vector2(piece.ax, piece.ay) * unit, cell * unit)
	var part := Rect2(Vector2(i % int(piece.cols), floori(i / float(piece.cols))) * cell, cell)
	if thrown == Vector2.ZERO:
		c.draw_texture_rect_region(t, box, part, tint)
		return
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN]:
		var q: Vector2 = box.position + box.size * p
		pts.append(q + Vector2((at.y - q.y) * thrown.x, -thrown.y))
		uvs.append((part.position + part.size * p) / t.get_size())
	c.draw_colored_polygon(pts, tint, uvs, t)


## Frame `i` of a sheet for whoever draws it in pieces: the picture, where it lies seen from the foot, and which part of the sheet
## it is, from 0 to 1. Empty until the picture is loaded.
static func frame_of(piece: Dictionary, i: int, k: float) -> Array:
	var t := tex(piece.file)
	if t == null or piece.has("tiles"): return []
	var share := Vector2.ONE / Vector2(piece.cols, piece.rows)
	var unit: float = k / piece.unit
	return [t, Rect2(-Vector2(piece.ax, piece.ay) * unit, t.get_size() * share * unit),
		Rect2(Vector2(i % int(piece.cols), floori(i / float(piece.cols))) * share, share)]


## The cost gem and the element sign are cut out of the card frame along their own outline, without the bricks behind them.
## `part`: how much of the gem is there, from its foot up.
static func gem(c: CanvasItem, at: Vector2, h: float, tint := Color.WHITE, part := 1.0) -> void:
	var line := PackedVector2Array([Vector2(130, -6), Vector2(254, 130), Vector2(130, 286), Vector2(6, 130)])
	if part < 0.02: return
	if part < 1.0:
		var y := 286.0 - 292.0 * part
		line = Geometry2D.intersect_polygons(line, PackedVector2Array([Vector2(0, y), Vector2(260, y), Vector2(260, 290), Vector2(0, 290)]))[0]
	_cut(c, at, h / 292.0, line, Vector2(130, 138), tint)


static func element_sign(c: CanvasItem, element: String, at: Vector2, h: float, tint := Color.WHITE) -> void:
	var ring := PackedVector2Array()
	for i in 28: ring.append(Vector2(842, 129) + Vector2.from_angle(TAU * i / 28.0) * 95.0)
	_cut(c, at, h / 190.0, ring, Vector2(842, 129), tint, element)


## The card frame of an element, or of ice.
static func frame(element: String) -> Texture2D:
	return tex("ui/%s.webp" % FRAMES.get(element, "card-front"))


static func _cut(c: CanvasItem, at: Vector2, k: float, outline: PackedVector2Array, middle: Vector2, tint: Color, element := "Water") -> void:
	var t := frame(element)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for p in outline:
		pts.append(at + (p - middle) * k)
		uvs.append(p / t.get_size())
	c.draw_colored_polygon(pts, tint, uvs, t)
