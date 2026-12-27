extends SceneTree
## Two devices sharing one iCloud, played by one script: each has its own folder of saves and `up` carries copies between them.
## It replaces the save, so give it an empty data folder, like taps.gd.

const FILES := [Cloud.OUT, Cloud.IN, Cloud.KEY, "rekindle-v1", "rekindle-siege-v1"]

var play: Control
var bad := 0
var now_on := "a"
var shelf := { "a": {}, "b": {} }


func _initialize() -> void:
	Cloud.HERE = true
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func wait() -> void:
	for i in 4: await process_frame


## Puts this device away, as when its player leaves the game, and starts the game on the other one.
func pick_up(device: String) -> void:
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	shelf[now_on] = {}
	for k in FILES:
		var text = J.load_text(k)
		if text: shelf[now_on][k] = text
		J.erase_text(k)
	now_on = device
	for k in shelf[device]: J.save_text(k, shelf[device][k])
	play.d = {}
	play.sheet.close()
	change_scene_to_file("res://play/play.tscn")
	await wait()
	play = current_scene
	Prefs.v.calm = true
	play.sheet.close()


## iCloud brings a device's copy to the one in hand.
func up(from: String) -> void:
	J.save_text(Cloud.IN, shelf[from][Cloud.OUT])
	play._from_cloud()
	await wait()


func find(words: String) -> Button:
	for b in play.sheet.find_children("*", "Button", true, false):
		if b.text == words: return b
	return null


func _run() -> void:
	await wait()
	play = current_scene
	play.skip_lessons()
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok("a first castle is not sent", J.load_text(Cloud.OUT) == null)
	play.d.sieges = 4.0; play.d.level = 20.0
	Cloud.touched = true
	await pick_up("b")
	ok("a played castle is sent", shelf.a.has(Cloud.OUT))
	print("     a copy is %d KB" % (shelf.a[Cloud.OUT].length() / 1024))
	await up("a")
	ok("a new device takes it without asking", play.d.level == 20.0 and play.d.sieges == 4.0 and not Cloud.waiting)
	play.d.level = 21.0; play.d.sieges = 5.0
	Cloud.touched = true
	await pick_up("a")
	ok("the first device still has its own", play.d.level == 20.0)
	await up("b")
	ok("it takes the castle that was played on", play.d.level == 21.0 and not Cloud.waiting)
	Cloud.touched = true; play.d.level = 22.0
	await pick_up("b")
	Cloud.touched = true; play.d.level = 30.0
	await up("a")
	ok("played on both: it asks", find("Keep this") != null and play.d.level == 30.0)
	if OS.get_environment("SHOT"):
		for i in 20: await process_frame
		root.get_texture().get_image().save_png(OS.get_environment("SHOT"))
	var before = J.load_text(Cloud.OUT)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok("nothing is sent while it asks", J.load_text(Cloud.OUT) == before)
	find("Keep this").pressed.emit()
	await wait()
	ok("kept, and sent", play.d.level == 30.0 and J.parse(J.load_text(Cloud.OUT)).level == 30.0)
	play._from_cloud()
	ok("it asks once", not Cloud.waiting)
	await pick_up("a")
	await up("b")
	ok("the other device follows", play.d.level == 30.0 and not Cloud.waiting)
	Cloud.touched = true; play.d.level = 31.0
	await pick_up("b")
	Cloud.touched = true
	await up("a")
	find("Use iCloud").pressed.emit()
	await wait()
	ok("took iCloud's", play.d.level == 31.0 and not play.sheet.visible)
	ok("the replaced castle is put aside", J.parse(J.load_text(Cloud.ASIDE)).level == 30.0)
	play.erase()
	await wait()
	ok("erasing leaves no castle from before", [Cloud.ASIDE, Cloud.IN].all(func(k): return J.load_text(k) == null) and J.parse(J.load_text(Cloud.OUT)).level == 0.0)
	await pick_up("a")
	await up("b")
	ok("an erased castle does not erase the other device without asking", play.d.level == 31.0 and find("Keep this") != null)
	J.save_text(Cloud.IN, J.json({ "v": 1.0, "id": "x-1", "sieges": 9.0, "level": 9.0, "castle": "broken" }))
	Cloud.keep()
	ok("a broken copy is left alone", Cloud.look(play.d, 1.0) == "")
	print("cloud: %d WRONG" % bad)
	quit(1 if bad else 0)
