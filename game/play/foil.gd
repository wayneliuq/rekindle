class_name Foil
extends Control
## The shine on a card, by its rarity: Uncommons a soft metal sheen, Rares a rainbow foil, and epic cards a gold
## sunburst. Every hero has a hologram in splinters. It follows the tilt of the phone and drifts slowly; reduced motion and
## the battery saver hold it still.

enum { NONE, METAL, RAINBOW, SUNBURST, HOLOGRAM }
const DRIFT := 0.045  ## bands of light a second
const OFTEN := 1.0 / 16.0  ## seconds between two steps of the drift, which is too slow to need more
const COLUMNS := 9  ## on the sheet of cleared backgrounds

static var _all: Array[Foil] = []  ## every one on a page or in the hand
static var _names := []
static var _rest := Vector3.ZERO  ## how the phone is being held
static var _light := Vector3(0.0, 0.0, 0.1)
static var _shown := Vector3.ZERO  ## the light as the cards have it
static var _told := 0.0  ## seconds since they were told
static var hand := Vector2.ZERO  ## a finger that leans a card adds to the tilt of the phone


static func tier(name: String) -> int:
	var card: Dictionary = Cards.CARD.get(Art.art_name(name), {})
	match card.get("rarity"):
		"Uncommon": return METAL
		"Rare", "Fused": return SUNBURST if card.get("epic") else RAINBOW
	return NONE


## Moves the light, for all cards at once.
static func tick(dt: float) -> void:
	if Prefs.v.calm or Prefs.v.saver or not _all.any(func(f): return f.is_visible_in_tree()): return
	var g := Input.get_gravity() / 9.8
	if _rest == Vector3.ZERO: _rest = g
	_rest = _rest.lerp(g, 1.0 - exp(-dt * 0.6))
	var to := (g - _rest).limit_length(0.8) + Vector3(hand.x, hand.y, 0.0)
	var ease_ := 1.0 - exp(-dt * 10.0)
	_light = Vector3(lerpf(_light.x, to.x, ease_), lerpf(_light.y, to.y - to.z, ease_), fposmod(_light.z + dt * DRIFT, 10.0))
	_told += dt
	if _told < OFTEN and Vector2(_light.x - _shown.x, _light.y - _shown.y).length() < 0.004: return  # every change draws the screen again
	_told = 0.0
	_shown = _light
	RenderingServer.global_shader_parameter_set("foil_light", _light)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE: _all.append(self)
	elif what == NOTIFICATION_EXIT_TREE: _all.erase(self)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## The shine for this card, `window` being where its picture is, in card widths; null for a Common.
static func of(name: String, size_: Vector2, window: Rect2, whole := false) -> Foil:
	var t := tier(name)
	if t == NONE: return null
	var element: String = Cards.CARD[name].get("element", "Neutral")
	var plate := Art.frame(Cards.look(name)) if whole else null
	return _made(t, Art.slug(Art.art_name(name)), Art.card(name), size_, window, whole, { "signed_": whole or element != "Neutral" }, plate)


## The hologram of a hero card, `part` being how much of the portrait its window shows.
static func hero(id: String, size_: Vector2, window: Rect2, part := Vector2.ONE, whole := false) -> Foil:
	var plate := Art.tex("ui/hero-front.webp") if whole else null
	return _made(HOLOGRAM, "hero-" + id, HeroCard.portrait(id), size_, window, whole, { "signed_": false, "part": part }, plate)


static func _made(t: int, picture: String, art: Texture2D, size_: Vector2, window: Rect2, whole: bool, its: Dictionary, plate: Texture2D) -> Foil:
	var mask := subject(picture)
	if mask.is_empty(): return null
	var f := new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://play/foil.gdshader")
	its.merge({ "tier": t, "whole": whole, "art": art, "window": _four(window) })
	its.merge(mask)
	if plate: its.plate = plate
	for k in its: m.set_shader_parameter(k, its[k])
	f.material = m
	f.fit(size_)
	return f


## Where the picture's subject is, for a shader: the sheet that is white around it, and the picture's place on that sheet. Empty for a
## picture that isn't on it.
static func subject(picture: String) -> Dictionary:
	if not _names: _names = JSON.parse_string(FileAccess.get_file_as_string(Art.ROOT + "foil.json"))
	var i := _names.find(picture)
	if i < 0: return {}
	var cell := Vector2(1.0 / COLUMNS, 1.0 / ceilf(_names.size() / float(COLUMNS)))
	return { "clear": Art.tex("realm1/ui/foil.webp"), "cell": _four(Rect2(Vector2(i % COLUMNS, floori(i / float(COLUMNS))) * cell, cell)) }


## Follows a card that changes its size.
func fit(to: Vector2) -> void:
	size = to
	material.set_shader_parameter("width", to.x)
	queue_redraw()


## Dims with a card that cannot be paid for, and ends above a note written on the picture.
func under(poor: bool, note: float) -> void:
	self_modulate = Color(0.5, 0.52, 0.58) if poor else Color.WHITE
	material.set_shader_parameter("floor_y", note)


static func _four(r: Rect2) -> Vector4:
	return Vector4(r.position.x, r.position.y, r.size.x, r.size.y)
