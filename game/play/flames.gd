class_name Flames
extends Control
## Small flames around what a Stoke raised on a card: its cost gem and its number chips. They leave the inside free, so numbers stay
## readable. Reduced motion and the battery saver hold them still.

const ROOM := [0.35, 0.9, 0.35, 0.25]  ## left, over, right and under, in heights of the thing that burns; flames.gdshader has the same

static var _fire: ShaderMaterial
static var _white: Texture2D  ## gives the shader its UV
var _all := []  ## [Rect2, 0 for a chip, 1 for a gem, 0.5 for one with low flames]
var _shade := 1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if _fire == null:
		_fire = ShaderMaterial.new()
		_fire.shader = preload("res://play/flames.gdshader")
		_white = ImageTexture.create_from_image(Image.create_empty(1, 1, false, Image.FORMAT_RGBA8))
	_fire.set_shader_parameter("pace", 0.0 if Prefs.v.calm or Prefs.v.saver else 1.0)
	material = _fire


func clear(shade := Color.WHITE) -> void:
	_all = []
	_shade = shade.b
	queue_redraw()


## `low` flames stay within half the gem's height over it.
func gem(at: Vector2, high: float, low := false) -> void:
	_all.append([Rect2(at - Vector2(0.43, 0.5) * high, Vector2(0.86, 1.0) * high), 0.5 if low else 1.0])


func chip(r: Rect2) -> void:
	_all.append([r, 0.0])


## The colour carries what the shader has to know: how wide for its height, what burns, and where in the noise it burns.
func _draw() -> void:
	for one in _all:
		var r: Rect2 = one[0]
		var h := r.size.y
		draw_texture_rect(_white, r.grow_individual(ROOM[0] * h, ROOM[1] * h, ROOM[2] * h, ROOM[3] * h), false,
			Color(r.size.x / h / 8.0, one[1], fposmod(r.position.x * 0.013, 1.0), _shade))
