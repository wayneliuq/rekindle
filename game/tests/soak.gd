# Plays the whole app with a careless player: random taps, drags, presses and pauses, castle after castle, in every realm.
# Any engine error is printed by Godot itself; this also reports a frozen battle and memory or nodes that keep growing.
# It replaces the save, so give it an empty data folder:
#   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 --fixed-fps 20 -s tests/soak.gd -- [frames] [seed]
extends SceneTree

const SIZE := Vector2(1179, 2556)
var play: Control
var rng := RandomNumberGenerator.new()
var castles := 0
var bad := 0
var marks: Array = []  ## nodes and memory at each tenth of the run


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func wrong(what: String) -> void:
	bad += 1
	print("WRONG: ", what)


func press(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func move(p: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.button_mask = MOUSE_BUTTON_MASK_LEFT
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func spot() -> Vector2:
	return Vector2(rng.randf() * SIZE.x, rng.randf() * SIZE.y)


## The middle of a random button on screen, or anywhere at all.
func button() -> Vector2:
	var all := root.find_children("*", "Button", true, false).filter(func(b): return b.is_visible_in_tree() and not b.disabled)
	if all.is_empty(): return spot()
	var b: Button = all[rng.randi() % all.size()]
	return b.get_global_transform() * (b.size * 0.5)


func act() -> void:
	var what := rng.randf()
	var from := button() if what < 0.45 else Vector2(rng.randf() * SIZE.x, SIZE.y - rng.randf() * 400.0) if what < 0.85 else spot()
	press(from, true)
	await process_frame
	if what >= 0.45:  # a drag, mostly a card onto the map
		var to := spot()
		for i in 4:
			move(from.lerp(to, (i + 1) / 4.0))
			await process_frame
		from = to
	press(from, false)
	await process_frame


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[0]) if args else 20000
	rng.seed = int(args[1]) if args.size() > 1 else 1
	for i in 4: await process_frame
	play = current_scene
	play.d.meta.realms = 3.0
	play.d.level = 30.0
	play.d.embers = 20000.0
	var start := Engine.get_process_frames()
	var last := []
	var since := start
	var still := 0
	var down := false  # the castle has fallen; a random tap may rekindle it before the line below does
	while Engine.get_process_frames() - start < frames:
		await act()
		for i in rng.randi() % 12: await process_frame
		if rng.randf() < 0.01: play.notification(Node.NOTIFICATION_APPLICATION_PAUSED); play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if not play.ended.is_empty() and not down:
			castles += 1
			play.d.realm = float(castles % 3)
			play.d.hero = ["tallow", "brask"][castles % 2]
		down = not play.ended.is_empty()
		if down: since = Engine.get_process_frames()
		if down and rng.randf() < 0.05:
			play.castle.close()
			play.next_castle()
		elif rng.randf() < 0.02:  # a careless player still comes back to the battle
			play.castle.close(); play.sheet.close(); play.tip.close(); play.paused = false; play.speed = 3
			play.discarding = false
			play._call()
		if play.ended.is_empty() and Engine.get_process_frames() - since > frames / 7: play.s.fort.hp = minf(play.s.fort.hp, 1.0)  # long enough: the next hit ends this castle
		var now := [play.s.t, play.s.wave]
		still = still + 1 if now == last else 0
		last = now
		if still == 3000: wrong("the battle stands still at wave %d" % play.s.wave)
		if (Engine.get_process_frames() - start) * 10 / frames > marks.size():
			marks.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), int(OS.get_static_memory_usage() / 1e6)])
			print("%d0 %%: castle %d, realm %d, wave %d; nodes %d, loose nodes %d, objects %d, %d MB" % ([marks.size(), castles + (0 if down else 1), play.s.realm + 1, play.s.wave] + marks[-1]))
	if castles < 1: wrong("no castle ever fell")
	if marks[-1][0] > 3000 or marks[-1][1] > 100: wrong("nodes keep growing")
	print("soak: %d WRONG" % bad)
	quit(1 if bad else 0)
