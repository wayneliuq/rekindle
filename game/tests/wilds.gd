extends "res://tests/kit.gd"
## The longer road that testers can try: ground above the map without places for pads. What lies below it stays as it is.

const KINDS := ["straight", "winding", "two"]


func go() -> void:
	var m := RealmMap.map_of(0.0)
	var was := range(0, 101, 5).map(func(l): return RealmMap.point_at(m.paths[0], l, 0.0, 60.0))
	for kind in KINDS:
		RealmMap.use(0.0, kind)
		road(kind, was)
		walks(kind)
		fights(kind)
		saved(kind)
	siege()
	ok("the next siege without it has the old road", RealmMap.map_of(0.0) == m)


## The turrets' part of each road is as long as before and runs where it did, and no pad goes above it.
func road(kind: String, was: Array) -> void:
	var m := RealmMap.map_of(0.0)
	for path in m.paths.size():
		var same := range(was.size()).all(func(i):
			return RealmMap.gap(RealmMap.point_at(m.paths[path], i * 5.0, 0.0, 60.0), was[i], 60.0) < 0.01)
		ok("%s: road %d keeps its turrets' part" % [kind, path], same)
		ok("%s: road %d begins in the wilds" % [kind, path], RealmMap.top(m, path) > 130.0
			and RealmMap.point_at(m.paths[path], RealmMap.top(m, path), 0.0, 60.0).y > 140.0)
	ok("%s: no pad in the wilds" % kind, m.sites.all(func(x): return x.pt.y < 100.0))
	var wide: Array = m.paths.filter(func(p): return p.any(func(c): return c.x < -0.2 or c.x > 1.2))
	ok("%s: the road stays on the picture" % kind, wide.is_empty())


## An enemy comes in at the top and takes as long as the road is.
func walks(kind: String) -> void:
	var s := siege({ "road": kind })
	s.cantFall = true
	var e := Lane.mob(s, 1.0, s.t)
	e.id = 900.0
	s.enemies.append(e)
	ok("%s: enemies come in at the top" % kind, e.y == Lane.top(s, e))
	ok("%s: one that just came has been on the road for no time" % kind, Lane.been(s, e) < 0.1)
	while e.y > 100.0 and s.t < 90.0: Siege.step(s)
	ok("%s: its time on the road counts from the turrets' part" % kind, s.t > 4.0 and Lane.been(s, e) < 1.0)
	while not e.dead and s.t < 200.0: Siege.step(s)
	ok("%s: it gets to the gate" % kind, e.dead and e.y <= 0.0)


## Turrets shoot up into the wilds, spells land there, and the hero goes there when sent.
func fights(kind: String) -> void:
	var s := siege({ "road": kind, "hero": true })
	s.cantFall = true
	var near := RealmMap.closest(0.0, { "x": 0.45, "y": 95.0 }, false, s.padIds)
	var pad := int(Pads.add(s, near, "plain"))
	ok("%s: a turret stands at the wall" % kind, give(s, "Archer Loft", pad))
	var e := Lane.mob(s, 1.0, s.t)
	e.id = 901.0
	e.y = 112.0
	e.max = 1e6
	e.hp = 1e6
	s.enemies.append(e)
	while e.hp == 1e6 and e.y > 100.5: Siege.step(s)
	ok("%s: it hits an enemy in the wilds" % kind, e.hp < 1e6 and e.y > 100.0)
	e.y = 125.0
	var hp: float = e.hp
	s.hand = [Fx.inst(s, "Tidal Volley")]
	s.mana = 99.0
	ok("%s: a spell lands there" % kind, CardPlay.play(s, 0, -1.0, Lane.ep(s, e)) and e.hp < hp)
	Heroes.send(s, 0.0, 115.0)
	for i in 800: Siege.step(s)
	ok("%s: the hero goes there" % kind, Heroes.at(s) > 100.0)


## A saved siege comes back with its road.
func saved(kind: String) -> void:
	var text := SiegeSave.write(siege({ "road": kind }))
	RealmMap.use(0.0, "")
	var s = SiegeSave.read(text)
	ok("%s: a saved siege has its road again" % kind, s != null and s.road == kind and RealmMap.map_of(0.0).get("wilds") == kind)
