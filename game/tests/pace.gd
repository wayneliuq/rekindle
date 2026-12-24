extends "res://tests/guide.gd"
## Plays the first castle at the pace of someone new to the game and checks that every move is shown within five minutes, and
## that the tutorial ends by itself. It replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 --fixed-fps 20 -s tests/pace.gd

const FPS := 20.0
const READ := 3.0  ## seconds a player reads and looks before a move
const MOST := 300.0


func _run() -> void:
	await frames(4)
	play = current_scene
	guide = play.guide
	Prefs.v.sound = 0.0
	Prefs.v.music = 0.0
	for deal in [1.0, 2.0, 3.0]: await _castle(deal)  # always the same deals, so that luck can't change the result
	print("pace: %d WRONG" % bad)
	quit(1 if bad else 0)


func _castle(deal: float) -> void:
	play.erase()
	var s: Dictionary = play.new_siege(deal)
	play.s = s
	play.field.start(s)
	play.hud.s = s
	guide.clear()
	play.refresh()
	var shown := {}
	var taught := 0.0  # seconds a step was on the screen
	var last := 0.0
	var own := 0.0
	var start := Engine.get_process_frames()
	while true:
		await process_frame
		var t := (Engine.get_process_frames() - start) / FPS
		if t > MOST + 60.0 or play.ended: break
		play._banner_until = 0  # banners go by the clock on the wall, and this runs faster
		s.fort.hp = s.fort.max  # this player is no good, and the lessons are what is tested, not the castle
		if play.sheet.visible: play.sheet.close(); s.sp.picks.clear()
		if play.castle.visible: play.castle.close()
		if guide.visible:
			taught += 1.0 / FPS
			last = t
			if not shown.has(guide.step):
				shown[guide.step] = t
				print("     %3d s  %s: %s" % [t, guide.step, guide.view.words])
			if guide._age < READ or not guide.view.get("hold"): continue
			if guide.view.has("from"): await drag(guide.view.from, guide.view.to)
			else: await tap(middle())
			own = t + 2.0
		elif t >= own:  # between the steps the player plays on, one move every two seconds
			own = t + 2.0
			if play.discarding: play._on_card(_spare(s))
			elif not _plays(s) and Siege.field_clear(s): await tap(play.hud.zone("call").get_center())
	print("     %d steps, %d s on the screen, the last one ended at %d s, wave %d" % [shown.size(), taught, last, s.wave])
	for step_ in ["place", "call", "draw", "cast", "trap", "next", "equip"]: ok("%s is shown" % step_, shown.has(step_))
	ok("a second turret is asked for, or already built", shown.has("more") or Dynasty.learned(play.d, "spells"))
	ok("the last step ends within five minutes", last <= MOST)
	ok("nothing is left to show", not play.d.tut.keys().any(func(k): return k.begins_with("try-") and k != "try-monument") and Guide.TYPE_LESSON.values().all(func(l): return Dynasty.learned(play.d, l)))


## The card to give up: a turret, since the others are what the next lessons are about.
func _spare(s: Dictionary) -> float:
	for c in s.hand: if Cards.CARD[c.name].type == "Turret": return c.uid
	return s.hand[0].uid


## A turret onto the first place that takes it.
func _plays(s: Dictionary) -> bool:
	for i in s.hand.size():
		var kind: String = Cards.CARD[s.hand[i].name].type
		if kind != "Turret" or not Siege.can_afford(s, s.hand[i]): continue
		for pad in s.slots.size(): if s.slots[pad] == null and s.back[pad] == null and Siege.play(s, i, float(pad)): return true
	return false
