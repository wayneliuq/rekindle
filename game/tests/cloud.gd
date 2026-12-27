extends "res://tests/kit_app.gd"
## Two devices sharing one iCloud, played by one script: each has its own folder of saves and `up` carries copies between them.

const FILES := [Cloud.OUT, Cloud.IN, Cloud.KEY, "rekindle-v1", "rekindle-siege-v1"]

var now_on := "a"
var shelf := { "a": {}, "b": {} }


func boot() -> void: Cloud.HERE = true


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
	await start()
	Prefs.v.calm = true
	play.sheet.close()


## iCloud brings a device's copy to the one in hand.
func up(from: String) -> void:
	J.save_text(Cloud.IN, shelf[from][Cloud.OUT])
	play._from_cloud()
	await wait()


## The castle on this device has come this far.
func reached(castle_no: float, level: float) -> void:
	d.sieges = castle_no
	d.level = level
	Dynasty.number(d, play.s)


func go() -> void:
	await start_calm()
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok("a first castle is not sent", J.load_text(Cloud.OUT) == null)
	reached(4.0, 20.0)
	Cloud.touched = true
	await pick_up("b")
	ok("a played castle is sent", shelf.a.has(Cloud.OUT))
	print("     a copy is %d KB" % (shelf.a[Cloud.OUT].length() / 1024))
	await up("a")
	ok("a new device takes it without asking", d.level == 20.0 and d.sieges == 4.0 and not Cloud.waiting)
	reached(5.0, 21.0)
	Cloud.touched = true
	await pick_up("a")
	ok("the first device still has its own", d.level == 20.0)
	await up("b")
	ok("it takes the castle that was played on", d.level == 21.0 and not Cloud.waiting)
	Cloud.touched = true; d.level = 22.0
	await pick_up("b")
	Cloud.touched = true; d.level = 30.0
	J.save_text(Cloud.IN, shelf.a[Cloud.OUT])
	J.erase_text(Cloud.OUT)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok("nothing is sent over a copy that nobody has looked at yet", J.load_text(Cloud.OUT) == null)
	await up("a")
	ok("played on both: it asks", button("Keep this", play.sheet) != null and d.level == 30.0)
	var before = J.load_text(Cloud.OUT)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	ok("nothing is sent while it asks", J.load_text(Cloud.OUT) == before)
	await press("Keep this", play.sheet)
	ok("kept, and sent", d.level == 30.0 and J.parse(J.load_text(Cloud.OUT)).level == 30.0)
	play._from_cloud()
	ok("it asks once", not Cloud.waiting)
	await pick_up("a")
	await up("b")
	ok("the other device follows", d.level == 30.0 and not Cloud.waiting)
	Cloud.touched = true; d.level = 31.0
	await pick_up("b")
	Cloud.touched = true
	await up("a")
	await press("Use iCloud", play.sheet)
	ok("took iCloud's", d.level == 31.0 and not play.sheet.visible)
	ok("the replaced castle is put aside", J.parse(J.load_text(Cloud.ASIDE)).level == 30.0)
	play.erase()
	await wait()
	ok("erasing leaves no castle from before",
		[Cloud.ASIDE, Cloud.IN].all(func(k): return J.load_text(k) == null) and J.parse(J.load_text(Cloud.OUT)).level == 0.0)
	await pick_up("a")
	await up("b")
	ok("an erased castle does not erase the other device without asking", d.level == 31.0 and button("Keep this", play.sheet) != null)
	await two_in_a_row()
	J.save_text(Cloud.IN, J.json({ "v": 1.0, "id": "x-1", "sieges": 9.0, "level": 9.0, "castle": "broken" }))
	ok("a broken copy is left alone", Cloud.look(d, 1.0) == "")
	J.save_text(Cloud.IN, J.json({ "v": 1.0, "id": "x-2", "sieges": 9.0, "level": 9.0, "castle": J.json({ "v": 2.0 }) }))
	J.erase_text(Cloud.OUT)
	Cloud.touched = true
	Cloud.give(d, null)
	ok("a copy of a newer version of the game is left alone, here and in iCloud", Cloud.look(d, 1.0) == "" and J.load_text(Cloud.OUT) == null)
	Cloud.forget()
	Cloud.give(d, null, true)
	ok("only erasing everything replaces it", J.load_text(Cloud.OUT) != null)


## iCloud keeps the last copy only, so a device often sees one made from a copy that never came by.
func two_in_a_row() -> void:
	await press("Use iCloud", play.sheet)
	Cloud.touched = true; reached(6.0, 40.0)
	await pick_up("b")
	await up("a")
	for level in [41.0, 42.0]:
		Cloud.touched = true; reached(6.0, level)
		play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
		await seconds(0.01)
	await pick_up("a")
	await up("b")
	ok("the second of two copies is taken too", d.level == 42.0 and not Cloud.waiting)
	Cloud.touched = true; reached(6.0, 43.0)
	await pick_up("b")
	Cloud.touched = true; reached(6.0, 50.0)
	await pick_up("a")
	await up("b")
	ok("what was sent from here but never seen there is not given up unasked", d.level == 43.0 and not Cloud.waiting.is_empty())
	await press("Keep this", play.sheet)
