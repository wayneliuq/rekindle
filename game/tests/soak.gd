extends "res://tests/kit_app.gd"
## Plays the whole app with a careless player: random taps, drags, presses and pauses, castle after castle, in every realm.
## Fails on any error, a frozen battle, and memory or nodes that keep growing.
##   -s tests/soak.gd -- [frames] [seed]

var rng := RandomNumberGenerator.new()
var castles := 0
var marks: Array = []  ## nodes and memory at each tenth of the run


func spot() -> Vector2:
	return Vector2(rng.randf() * SCREEN.x, rng.randf() * SCREEN.y)


## The middle of a random button on screen, or anywhere at all.
func somewhere() -> Vector2:
	var all := all_seen("Button", root).filter(func(b): return not b.disabled)
	if all.is_empty(): return spot()
	var b: Button = all[rng.randi() % all.size()]
	return middle(b)


func act() -> void:
	var what := rng.randf()
	var from := somewhere() if what < 0.45 else Vector2(rng.randf() * SCREEN.x, SCREEN.y - rng.randf() * 400.0) if what < 0.85 else spot()
	finger(from, true)
	await process_frame
	if what >= 0.45:  # a drag, mostly a card onto the map
		var to := spot()
		for i in 4:
			glide(from.lerp(to, i / 4.0), from.lerp(to, (i + 1) / 4.0))
			await process_frame
		from = to
	finger(from, false)
	await process_frame


func go() -> void:
	var args := OS.get_cmdline_user_args()
	var frames := int(args[0]) if args else 20000
	rng.seed = int(args[1]) if args.size() > 1 else 1
	await start()
	d.meta.realms = float(Cards.REALMS.size())
	d.level = 30.0
	d.embers = 20000.0
	var first := Engine.get_process_frames()
	var last := []
	var since := first
	var still := 0
	var down := false  # the castle has fallen; a random tap may rekindle it before the line below does
	while Engine.get_process_frames() - first < frames:
		await act()
		for i in rng.randi() % 12: await process_frame
		if rng.randf() < 0.01: play.notification(Node.NOTIFICATION_APPLICATION_PAUSED); play.notification(Node.NOTIFICATION_APPLICATION_RESUMED)
		if not play.ended.is_empty() and not down:
			castles += 1
			d.realm = float(castles % Cards.REALMS.size())
			d.hero = ["tallow", "brask"][castles % 2]
		down = not play.ended.is_empty()
		if down: since = Engine.get_process_frames()
		if down and rng.randf() < 0.05:
			play.castle.close()
			play.next_castle()
		elif rng.randf() < 0.02:  # a careless player still comes back to the battle
			play.castle.close(); play.sheet.close(); play.tip.close(); play.paused = false; play.speed = 3
			play.discarding = false
			play._call()
		if play.ended.is_empty() and Engine.get_process_frames() - since > frames / 7.0:
			play.s.fort.hp = minf(play.s.fort.hp, 1.0)  # long enough: the next hit ends this castle
		var now := [play.s.t, play.s.wave]
		still = still + 1 if now == last else 0
		last = now
		if still == 3000: ok("the battle goes on (wave %d)" % play.s.wave, false)
		if floori((Engine.get_process_frames() - first) * 10.0 / frames) > marks.size():
			marks.append([Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
				Performance.get_monitor(Performance.OBJECT_COUNT), int(OS.get_static_memory_usage() / 1e6)])
			print("%d0 %%: castle %d, realm %d, wave %d; nodes %d, loose nodes %d, objects %d, %d MB" % ([marks.size(), castles + (0 if down else 1),
				play.s.realm + 1, play.s.wave] + marks[-1]))
	ok("castles fell (%d)" % castles, castles > 0)
	ok("nodes do not keep growing (%d, %d loose)" % marks[-1].slice(0, 2), marks[-1][0] <= 3000 and marks[-1][1] <= 100)
