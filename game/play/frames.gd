class_name Frames
## How often the screen is drawn. A phone gets warm from pictures that nobody can tell apart, so: nothing on the screen changes, nothing is
## drawn; something only glows or drifts, CALM pictures a second; something moves or a finger is down, all that the screen shows
## (60: project.godot keeps the iPhone Pro's screen at that). What moves by itself says so with wake().

const CALM := 30
const AFTER := 2.5  ## seconds after a touch in which a list may still slide

static var fps := 0  ## what is asked for now; 0 is as many as the screen shows
static var _until := 0  ## something moves until then, on the clock of the engine


static func boot() -> void:
	OS.low_processor_usage_mode = true  # an unchanged screen isn't drawn again


## Something moves for so many seconds more.
static func wake(secs := 0.1) -> void:
	_until = maxi(_until, Time.get_ticks_msec() + int(secs * 1000.0))


static func awake() -> bool:
	return Time.get_ticks_msec() < _until


static func tick(moves: bool) -> void:
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT): wake(AFTER)
	fps = 0 if (moves or awake()) and not Prefs.v.saver else CALM
	if DisplayServer.get_name() != "headless" and Engine.max_fps != fps: Engine.max_fps = fps  # the tests run as fast as they can
