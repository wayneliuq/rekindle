extends "res://tests/kit.gd"
## Whatever is wrong with a turret shows on it: every status has its sign, its words and a colour, and whatever stops a turret is a status.

func go() -> void:
	entries()
	stops()
	only_there()
	from_bosses()


func entries() -> void:
	for id in TurretStatus.ALL:
		var its: Dictionary = TurretStatus.ALL[id]
		ok("%s has a short word and a sentence: %s" % [id, its.word], its.word.length() in range(3, 12) and its.say.ends_with("."))
		ok("  and it blinks in a colour one can see", its.color.get_luminance() < 0.85)
	for field in TurretStatus.UNTIL: ok("%s is in the list" % field, TurretStatus.ALL.has(TurretStatus.UNTIL[field]))


## A turret with an enemy in front of it, for some seconds: how often it shot.
func shots(more: Dictionary) -> Array:
	var s := bench()
	var pad := put_best(s, "Archer Loft")
	foes(s, [{ "y": Lane.stop_of(s, pad), "stay": 0.0 }])
	s.still = true
	s.slots[pad].merge(more, true)
	for field in more: s.slots[pad][field] = s.t + more[field]
	var seen := TurretStatus.of(s, pad).map(func(x): return x.id)
	var was: float = s.slots[pad].shots
	for i in 60: Siege.step(s)
	return [s.slots[pad].shots - was, seen]


func stops() -> void:
	var free: Array = shots({})
	ok("a turret with nothing wrong shoots (%d) and wears no sign" % free[0], free[0] > 0.0 and free[1].is_empty())
	for field in TurretStatus.UNTIL:
		var id: String = TurretStatus.UNTIL[field]
		var had: Array = shots({ field: 30.0 })
		var still: bool = TurretStatus.ALL[id].get("stops", false)
		ok("%s shows as %s" % [field, id], had[1] == [id])
		ok("  and %s" % ("keeps it from shooting" if still else "lets it shoot"), (had[0] == 0.0) == still)


## The rules for shooting ask this list, and nothing else ends a turret's turn for a time on a clock.
func only_there() -> void:
	var words := FileAccess.get_file_as_string("res://rules/turrets.gd")
	var from := words.find("static func _turret_acts")
	var body := words.substr(from, words.find("\n\n\n", from) - from)
	ok("a turret asks what stops it", body.contains("TurretStatus.stops("))
	ok("  and looks at no other time by itself", not RegEx.create_from_string("tu\\.get\\(\"\\w+\", [^)]*\\) [<>]=? s\\.t").search(body))


func from_bosses() -> void:
	var s := bench()
	var pad := put_best(s, "Archer Loft")
	s.flood = { "line": 0.0, "from": s.t, "until": s.t + 6.0 }
	ok("the tide floods it", TurretStatus.of(s, pad)[0].id == "flooded" and TurretStatus.stops(s, s.slots[pad], pad))
	s.flood = null
	s.slots[pad].hot = 2.0
	ok("heat shows", TurretStatus.of(s, pad)[0].id == "hot" and TurretStatus.of(s, pad)[0].left == 2.0)
	s.slots[pad].hot = 0.0
	var e: Dictionary = foes(s, [{ "y": Lane.stop_of(s, pad) + 14.0 }])[0]
	s.fogs = [Lane.ep(s, e).merged({ "from": s.t, "until": s.t + 8.0 })]
	ok("who sees only fog is blinded",
		Vaelbrine.hides(s, e, Lane.pad_at(s, pad), Reach.reach_at(s, pad)) == TurretStatus.of(s, pad).any(func(x): return x.id == "blind"))
	s.fogs = []
	e.merge({ "wind": "drown", "windTo": s.t + 3.0, "mark": float(pad) }, true)
	ok("a turret a boss aims at is in danger", TurretStatus.of(s, pad)[0].id == "aimed")
	e.erase("wind")
	ok("and all is well again after that", TurretStatus.of(s, pad).is_empty())
