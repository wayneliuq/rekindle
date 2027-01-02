extends "res://tests/kit.gd"
## The wilds: ground at the top of every map without places for pads, where the roads begin. The roads of Vaelbrine and Vulkrave wind, Thornmarch's
## comes straight down, and Coldharrow has two that join.

const ROADS := [1, 2, 1, 2]  ## Vulkrave has one in the wilds and two beside the turrets


func go() -> void:
	for realm in 4:
		road(Words.realm(realm).name, realm)
		walks(Words.realm(realm).name, realm)
		fights(Words.realm(realm).name, realm)
	change()
	heroes()
	boss()
	auto()


## The turrets' part of each road is the whole road of data/maps.json, and no pad goes above it.
func road(name: String, realm: float) -> void:
	var m := RealmMap.map_of(realm)
	ok("%s: its roads" % name, m.paths.size() == ROADS[realm])
	var mains: Array = J.data("maps.json")[realm].paths
	for path in m.paths.size():
		var main: Array = mains[mini(path, mains.size() - 1)]
		var same := range(0, 101, 5).all(func(l):
			return RealmMap.gap(RealmMap.point_at(m.paths[path], l, 0.0, 60.0), RealmMap.point_at(main, l, 0.0, 60.0), 60.0) < 0.01)
		ok("%s: road %d has its turrets' part" % [name, path], same)
		ok("%s: road %d begins in the wilds, off the screen or at its top" % [name, path], RealmMap.top(m, path) > 130.0
			and RealmMap.point_at(m.paths[path], RealmMap.top(m, path), 0.0, 60.0).y > 120.0)
	ok("%s: no pad in the wilds" % name, m.sites.all(func(x): return x.pt.y < 100.0))
	ok("%s: the road stays on the screen" % name, m.paths.all(func(p): return p.slice(1).all(func(c): return c.x > -0.15 and c.x < 1.15)))


## An enemy comes in at the top of each road and takes as long as the road is.
func walks(name: String, realm: float) -> void:
	for path in RealmMap.map_of(realm).paths.size():
		var s := siege({ "realm": realm })
		s.cantFall = true
		var e := Lane.mob(s, 1.0, s.t)
		e.id = 900.0
		e.path = float(path)
		e.y = Lane.top(s, e)
		s.enemies.append(e)
		ok("%s: one that just came on road %d has been there for no time" % [name, path], Lane.been(s, e) < 0.1)
		while e.y > 100.0 and s.t < 90.0: Siege.step(s)
		ok("%s: its time on road %d counts from the turrets' part" % [name, path], s.t > 4.0 and Lane.been(s, e) < 1.0)
		while not e.dead and s.t < 200.0: Siege.step(s)
		ok("%s: it gets to the gate on road %d" % [name, path], e.dead and e.y <= 0.0)


## Turrets shoot up into the wilds, spells land there, and the hero goes there when sent, on each road.
func fights(name: String, realm: float) -> void:
	for path in RealmMap.map_of(realm).paths.size():
		var s := siege({ "realm": realm, "hero": true })
		s.cantFall = true
		var e := Lane.mob(s, 1.0, s.t)
		e.merge({ "id": 901.0, "path": float(path), "y": 108.0, "max": 1e6, "hp": 1e6 }, true)
		s.enemies.append(e)
		var near := RealmMap.closest(realm, Lane.ep(s, e), false, s.padIds)
		ok("%s: a turret stands near the wall" % name, give(s, "Archer Loft", int(Pads.add(s, near, "plain"))))
		while e.hp == 1e6 and e.y > 100.5: Siege.step(s)
		ok("%s: it hits an enemy in the wilds, road %d" % [name, path], e.hp < 1e6 and e.y > 100.0)
		e.y = 125.0
		var hp: float = e.hp
		s.hand = [Fx.inst(s, "Tidal Volley")]
		s.mana = 99.0
		ok("%s: a spell lands there, road %d" % [name, path], CardPlay.play(s, 0, -1.0, Lane.ep(s, e)) and e.hp < hp)
		Heroes.send(s, path, 115.0)
		s.hero.merge({ "max": 1e9, "hp": 1e9 }, true)
		for i in 800: Siege.step(s)
		ok("%s: the hero goes there, road %d" % [name, path], Heroes.at(s) > 100.0 and Heroes.way(s) == path)


## Above the turrets' part, Vulkrave's two roads are one, and the hero changes from one to the other there.
func change() -> void:
	var s := siege({ "realm": 1.0, "hero": true })
	s.hero.merge({ "at": 120.0, "path": 0.0, "hp": 1e9, "max": 1e9 }, true)
	Heroes.send(s, 1.0, 118.0)
	var least := INF
	for i in 300:
		Siege.step(s)
		least = minf(least, Heroes.at(s))
	ok("the hero changes roads where they are one", Heroes.way(s) == 1.0 and least > 110.0)


## What a hero lays or freezes is up there too, not where the road of today would end.
func heroes() -> void:
	for id in ["garrow", "nye", "halla"]:
		var s := siege({ "realm": 3.0, "hero": true, "heroId": id })
		s.cantFall = true
		s.hero.merge({ "hp": 1e9, "max": 1e9, "at": 125.0, "path": 1.0 }, true)
		Heroes.send(s, 1.0, 125.0)
		if id == "nye":  # Nye plants only when enemies come
			s.enemies.append(Lane.mob(s, 1.0, s.t))
			s.enemies[0].merge({ "id": 904.0, "path": 1.0, "y": 150.0, "max": 1e9, "hp": 1e9 }, true)
		for i in 200: Siege.step(s)
		match id:
			"garrow": ok("Garrow's charges lie up there", HeroFights.charges(s).size() > 1 and HeroFights.charges(s).all(func(c): return c.at > 110.0))
			"nye": ok("Nye's hedge stands up there", s.hero.get("hedge") != null and s.hero.hedge.at > 120.0)
			"halla":
				var e := Lane.mob(s, 1.0, s.t)
				e.merge({ "id": 902.0, "path": 1.0, "y": 130.0, "max": 1e9, "hp": 1e9 }, true)
				s.enemies.append(e)
				for i in 40: Siege.step(s)
				ok("Halla freezes up there", Frost.frozen(s, e))


## A boss hurries through the wilds, and its first power comes as long after them as it comes after its arrival today.
func boss() -> void:
	var s := siege({ "realm": 1.0 })
	s.cantFall = true
	var e := Lane.mob(s, 10.0, s.t)
	e.merge({ "id": 903.0, "boss": Lane.BOSSES[1]["10"].name, "max": 1e9, "hp": 1e9, "skillT": s.t + Bosses.FIRST }, true)
	s.enemies.append(e)
	var top: float = e.y
	var from: float = s.t
	while e.y > 100.0 and not e.has("wind") and s.t < from + 90.0: Siege.step(s)
	ok("no power in the wilds", e.y <= 100.0)
	ok("it walks twice as fast there", near(s.t - from, (top - 100.0) / 100.0 * Num.N.turnS * Lane.BOSSES[1]["10"].turns / Num.N.wildBoss, 0.1))
	from = s.t
	while not e.has("wind") and s.t < from + 20.0: Siege.step(s)
	ok("its first power comes %.1fs later" % (s.t - from), near(s.t - from, Bosses.FIRST, 0.1))


## Auto play counts only the road beside the pads when it looks for the best place, or every turret would go to the top.
func auto() -> void:
	for realm in 4:
		var s := siege({ "realm": float(realm) })
		s.padIds = Pads.open(s)
		ok("Auto play doesn't count the wilds of %s" % Words.realm(realm).name,
			range(s.padIds.size()).all(func(i): return Bot.pad_cover(s, float(i), 20.0).first <= Num.N.lane))
