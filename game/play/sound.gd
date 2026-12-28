class_name Sound
extends Node
## Plays the sounds and the music in sound/, which tools/make_sound.py makes. Any script can call play("build").

const DIR := "res://sound/"
const VOICES := 14
const DB := [-80.0, -14.0, -6.0, 0.0]  ## Off, Low, Medium, High
const GAP := 0.08  ## the same sound never starts twice within this many seconds
const GAPS := { "kill": 0.12, "crash": 0.14, "hurt": 0.9, "tap": 0.03 }
const QUIET := { "arrow": -15.0, "thorn": -15.0, "water": -15.0, "ember": -14.0, "stone": -14.0, "harpoon": -13.0, "crash": -11.0, "kill": -14.0,
	"tap": -12.0, "lift": -14.0, "discard": -8.0, "flip": -8.0, "hurt": -5.0, "wave": -7.0, "coins": -9.0,
	"rip": -7.0, "whoosh": -10.0, "pack": -6.0, "glint": -9.0, "riser": -6.0, "riser-long": -6.0, "rare-turn": -1.0, "rare-grand": 0.0 }
## These keep their pitch.
const SAME := ["wave", "boss", "boss-dead", "cleared", "perk", "fallen", "rare", "learn", "claim", "open", "riser", "riser-long", "rare-turn",
	"rare-grand"]

static var me: Sound

var _run := 0  ## kills in quick succession so far: each sounds a little higher
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}  ## sound -> when it last started
var _tracks: Array[AudioStreamPlayer] = []  ## two, so one can fade into the other
var _on := 0
var _song := ""
var _left := {}  ## song -> where it was when it faded out


func _init() -> void:
	me = self
	for bus in ["Music", "Sounds"]:
		if AudioServer.get_bus_index(bus) >= 0: continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	for i in VOICES + 2:
		var p := AudioStreamPlayer.new()
		p.bus = "Sounds" if i < VOICES else "Music"
		add_child(p)
		(_voices if i < VOICES else _tracks).append(p)


static func level(bus: String, step: float) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0: return
	AudioServer.set_bus_volume_db(i, DB[int(step)])
	AudioServer.set_bus_mute(i, step == 0.0)


static func play(name: String) -> void:
	if me: me._play(name)


static func music(name: String) -> void:
	if me and me._song != name: me._music(name)


func _play(name: String) -> void:
	var now := Time.get_ticks_msec() * 0.001
	if now - _last.get(name, -9.0) < GAPS.get(name, GAP): return
	if name == "kill": _run = mini(_run + 1, 8) if now - _last.get(name, -9.0) < 0.6 else 0
	if name == "boss-dead": _hush()
	_last[name] = now
	var p := _voices[_next]
	for i in VOICES:  # a free voice, or else the oldest
		if not _voices[(_next + i) % VOICES].playing:
			p = _voices[(_next + i) % VOICES]
			break
	_next = (_voices.find(p) + 1) % VOICES
	p.stream = load(DIR + name + ".ogg")
	p.volume_db = QUIET.get(name, -4.0)
	p.pitch_scale = 1.0 if SAME.has(name) else randf_range(0.93, 1.07) + (0.04 * _run if name == "kill" else 0.0)
	p.play()


## The music steps back for a moment.
func _hush() -> void:
	var bus := AudioServer.get_bus_index("Music")
	var was: float = DB[int(Prefs.v.music)]
	var set_ := func(db: float) -> void: AudioServer.set_bus_volume_db(bus, db)
	var t := create_tween()
	t.tween_method(set_, was - 14.0, was - 14.0, 0.7)
	t.tween_method(set_, was - 14.0, was, 0.8)
	t.tween_callback(func(): level("Music", Prefs.v.music))


func _music(name: String) -> void:
	var old := _tracks[_on]
	if old.playing: _left[_song] = old.get_playback_position()
	_song = name
	_on = 1 - _on
	var p := _tracks[_on]
	p.stream = load(DIR + "music-%s.ogg" % name)
	p.stream.loop = true
	p.volume_db = -40.0
	p.play(0.0 if name == "boss" else _left.get(name, 0.0))
	var t := create_tween().set_parallel()
	t.tween_property(p, "volume_db", 0.0, 1.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	t.tween_property(old, "volume_db", -40.0, 1.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.chain().tween_callback(func(): if old != _tracks[_on]: old.stop())
