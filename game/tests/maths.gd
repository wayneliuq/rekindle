extends SceneTree
## The seeded random numbers and the rules' own rounding give the numbers they always gave (tests/data/maths.json), so a siege with
## the same seed goes the same way in every version.
##   godot --headless --path game -s tests/maths.gd

var bad := 0


func _init() -> void:
	var want: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/data/maths.json"))
	var r := Rng.new(42.0)
	for x in want.rolls: same("roll", r.next(), x)
	for x in want.pow: same("pow", pow(x[0], x[1]), x[2])
	for x in want.hypot: same("hypot", J.hypot(x[0], x[1]), x[2])
	for x in want.round: same("round", J.rnd(x[0]), x[1])
	print("maths: %d numbers, %d WRONG" % [want.rolls.size() + want.pow.size() + want.hypot.size() + want.round.size(), bad])
	quit(1 if bad else 0)


## The last digit of a power may differ from one machine to the next.
func same(what: String, got: float, is_now: float) -> void:
	if absf(got - is_now) <= 1e-9 * maxf(1.0, absf(is_now)): return
	bad += 1
	print("WRONG %s: %s, was %s" % [what, String.num(got, 12), String.num(is_now, 12)])
