class_name Prefs
## The player's settings. They belong to the device, not to the save, so erasing the save keeps them.

const KEY := "rekindle-settings-v1"
const LEVELS := ["Off", "Low", "Medium", "High"]

static var v := { "music": 2.0, "sound": 2.0, "buzz": true, "calm": false, "numbers": true, "saver": false }


static func boot() -> void:
	v.calm = DisplayServer.accessibility_should_reduce_animation() == 1  # the phone's own setting, until the player chooses here
	var text = J.load_text(KEY)
	var old = JSON.parse_string(text) if text else null
	if old is Dictionary:
		for k in v:
			if typeof(old.get(k)) == typeof(v[k]): v[k] = old[k]
	_apply()


static func put(key: String, to: Variant) -> void:
	v[key] = to
	J.save_text(KEY, JSON.stringify(v))
	_apply()


static func _apply() -> void:
	Engine.max_fps = 30 if v.saver else 0
	Sound.level("Music", v.music)
	Sound.level("Sounds", v.sound)


## A short vibration, for the player's own actions and for big moments. `strong` goes from 0 to 1.
static func buzz(ms: int, strong := 0.6) -> void:
	if v.buzz: Input.vibrate_handheld(ms, strong)
