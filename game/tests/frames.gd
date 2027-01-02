extends "res://tests/kit_app.gd"
## Nothing is drawn while nothing moves, so that the phone stays cool: see play/frames.gd.

## Shaders that move by themselves draw the whole screen again in every picture. These show only for a moment, or on a raised card.
const BY_THEMSELVES := ["fog", "flames", "tide"]


## In how many of so many pictures the screen had to be drawn again.
func changes(pictures: int) -> int:
	await wait(40)
	var n := 0
	for i in pictures:
		RenderingServer.force_draw(false)
		await process_frame
		if RenderingServer.has_changed(): n += 1
	return n


func go() -> void:
	ok("the iPhone Pro's screen stays at 60 pictures a second", ProjectSettings.get_setting("display/window/ios/allow_high_refresh_rate") == false)
	for f in DirAccess.get_files_at("res://play"):
		if f.get_extension().begins_with("gdshader") and f.get_basename() not in BY_THEMSELVES:
			ok("%s moves only when told to" % f, not RegEx.create_from_string("\\bTIME\\b").search(FileAccess.get_file_as_string("res://play/" + f)))
	await start()
	play.skip_lessons()
	play.crier.forget_news()
	ok("an unchanged screen isn't drawn again", OS.low_processor_usage_mode)
	play.sheet.close()
	var s := led("tallow")
	play.s = s
	play.field.start(s)
	play.hud.s = s
	put(s, "Water Cannon")
	crowd(s, range(8).map(func(i): return { "y": 30.0 + i * 5.0 }))
	await wait(20)
	await _battle()
	s.hand = [Fx.inst(s, "Riverheart"), Fx.inst(s, "Squall")]
	Prefs.v.saver = true  # the shine on cards stands still
	play._show_card(s.hand[0].name, s.hand[0].uid)
	var n := await changes(60)
	ok("a page over the battle is hardly drawn: %d of 60" % n, n <= 9)
	play.sheet.close()
	Prefs.v.saver = false
	castle.open("home")
	n = await changes(60)
	ok("the home page stands still: %d of 60" % n, n == 0)


## What walks is drawn 30 times a second and only goes on in between.
func _battle() -> void:
	play.set_process(false)
	var f: Field = play.field
	var drawn := [0]
	f.units.draw.connect(func(): drawn[0] += 1)
	f.running = true
	f.covered = false
	f.pads.fresh.clear()
	var m: Dictionary = f.foes.seen.values()[0]
	m.push = {}
	for i in 60:
		f.passes(1.0 / 60.0, 1.0 / 60.0)
		await process_frame
	ok("the walkers are drawn half as often: %d of 60" % drawn[0], drawn[0] >= 28 and drawn[0] <= 40)
	drawn[0] = 0
	f.running = false
	f.shots.list.clear()
	await _settle(f)
	drawn[0] = 0
	for i in 60:
		f.passes(0.0, 1.0 / 60.0)
		await process_frame
	ok("a battle that holds is drawn ten times a second: %d of 60" % drawn[0], drawn[0] <= 12)
	play.set_process(true)


## Until the last spark is out.
func _settle(f: Field) -> void:
	for i in 300:
		if not f.lively(): return
		f.passes(0.0, 1.0 / 30.0)
		await process_frame
