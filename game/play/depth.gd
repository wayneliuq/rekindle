class_name Depth
extends ColorRect
## One layer of a whole card whose picture has two: the subject stands in front of the frame and its background lies behind it. Both follow the
## light of Foil, so they slide apart when the phone tilts or a finger leans the card, and rest with reduced motion and the battery saver.

const WINDOW := Rect2(110, 110, 752, 676)  ## where the picture is on a whole card, CardFace.WHOLE being all of it
const FRONT := Rect2(-50, -140, 852, 866)  ## what the two pictures cover, measured from the window's corner; the same in the script that cuts them
const BACK := Rect2(-40, -40, 832, 756)
const OVER := 98.0  ## how far a subject may rise over the window
const SLIDE := Vector2(37, 19)  ## how far the front goes for a full tilt; the background goes the other way

## The cards with two layers: the height at which the subject stands, which stays in place while the rest leans, and whether it rises
## over the frame. 0 = nothing holds it.
const CARDS := {
	"Abyssal Harpoon": [0.0, false], "Caldera": [558.0, false], "Crown Gear": [590.0, false],
	"Grand Muster": [615.0, true], "Linchpin": [606.0, true],
	"Moonwheel": [606.0, true], "Mother Oak": [623.0, true],
	"The Drowned King": [606.0, true], "The Old Barrow": [485.0, true], "The Second Sun": [639.0, true],
	"The Warwolf": [688.0, true], "The World Root": [704.0, false] }


static func has(name: String) -> bool:
	return CARDS.has(name)


static func path(name: String, layer: String) -> String:
	return "realm%d/deep/%s-%s.webp" % [Art.realm_of(name), Art.slug(name), layer]


## The background of this card, for a whole card `u` times the size of its frame picture.
static func back(name: String, u: float) -> Depth:
	return _made(name, "back", BACK, Rect2(Vector2.ZERO, WINDOW.size), -0.65, 0.0, u)


## Its subject, to lie over the frame. The cost gem and the element sign stay on top of it.
static func front(name: String, u: float) -> Depth:
	var over: float = OVER if CARDS[name][1] else 0.0
	return _made(name, "front", FRONT, Rect2(0, -over, WINDOW.size.x, WINDOW.size.y + over), 1.0, CARDS[name][0], u)


static func _made(name: String, layer: String, covers: Rect2, seen: Rect2, share: float, stands: float, u: float) -> Depth:
	var d := new()
	d.mouse_filter = MOUSE_FILTER_IGNORE
	d.position = (WINDOW.position + seen.position) * u
	d.size = seen.size * u
	var m := ShaderMaterial.new()
	m.shader = preload("res://play/depth.gdshader")
	var its := { "picture": Art.tex(path(name, layer)), "covers": Vector4(covers.position.x, covers.position.y, covers.size.x, covers.size.y),
		"seen": seen.position, "u": u, "slide": SLIDE * share, "stands": stands, "in_front": layer == "front" }
	for k in its: m.set_shader_parameter(k, its[k])
	d.material = m
	return d
