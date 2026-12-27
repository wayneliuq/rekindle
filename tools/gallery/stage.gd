extends SceneTree
## Puts a few enemies and bosses on the road of realm 1, to look at their pictures. Run it with a window:
##   godot --path game -s "$PWD/tools/gallery/stage.gd" --write-movie /tmp/f.png --fixed-fps 10 --quit-after 40

const ON := [["", 88.0], ["Drownmother", 80.0], ["Hullgrim", 57.0], ["Skerrow", 38.0], ["", 30.0], ["", 8.0]]
var n := 0


func _initialize() -> void: change_scene_to_file("res://play/play.tscn")


func _process(_dt: float) -> bool:
	n += 1
	if n < 5: return false
	var play := current_scene
	play.sheet.close()
	if n > 5: return false
	play.skip_lessons()
	play.start_siege()
	var s: Dictionary = play.s
	s.queue.clear()
	for on in ON:
		var m := Siege.mob(s, 5.0, s.t)
		m.id = 5000.0 + s.enemies.size()
		m.y = on[1]
		m.max = 1e7
		m.hp = m.max
		if on[0]:
			m.boss = on[0]
			m.skillT = s.t + 99.0
		s.enemies.append(m)
	return false
