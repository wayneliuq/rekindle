extends "res://tests/kit.gd"
## The longer roads that testers can try, in every realm: ground above the map without places for pads. What lies below it stays as it is.

const KINDS := ["straight", "winding", "two"]


func go() -> void:
	for realm in 4:
		var m := RealmMap.map_of(realm)
		for kind in KINDS:
			RealmMap.use(realm, kind)
			var name := "%s, %s" % [Words.realm(realm).name, kind]
			road(name, realm, m)
			walks(name, realm, kind)
			fights(name, realm, kind)
			saved(name, realm, kind)
		siege({ "realm": float(realm) })
		ok("%s: the next siege without it has the old road" % Words.realm(realm).name, RealmMap.map_of(realm) == m)
	change()
	heroes()
	boss()


## The turrets' part of each road is as long as before and runs where it did, and no pad goes above it.
func road(name: String, realm: float, old: Dictionary) -> void:
	var m := RealmMap.map_of(realm)
	for path in m.paths.size():
		var was: Array = old.paths[mini(path, old.paths.size() - 1)]
		var same := range(0, 101, 5).all(func(l):
			return RealmMap.gap(RealmMap.point_at(m.paths[path], l, 0.0, 60.0), RealmMap.point_at(was, l, 0.0, 60.0), 60.0) < 0.01)
		ok("%s: road %d keeps its turrets' part" % [name, path], same)
		ok("%s: road %d begins in the wilds" % [name, path], RealmMap.top(m, path) > 130.0
			and RealmMap.point_at(m.paths[path], RealmMap.top(m, path), 0.0, 60.0).y > 140.0)
	ok("%s: no pad in the wilds" % name, m.sites.all(func(x): return x.pt.y < 100.0))
	var wide: Array = m.paths.filter(func(p): return p.any(func(c): return c.x < -0.2 or c.x > 1.2))
	ok("%s: the road stays on the picture" % name, wide.is_empty())


## An enemy comes in at the top of each road and takes as long as the road is.
func walks(name: String, realm: float, kind: String) -> void:
	for path in RealmMap.map_of(realm).paths.size():
		var s := siege({ "road": kind, "realm": realm })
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
func fights(name: String, realm: float, kind: String) -> void:
	for path in RealmMap.map_of(realm).paths.size():
		var s := siege({ "road": kind, "realm": realm, "hero": true })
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
	var s := siege({ "road": "winding", "realm": 1.0, "hero": true })
	s.hero.merge({ "at": 120.0, "path": 0.0, "hp": 1e9, "max": 1e9 }, true)
	Heroes.send(s, 1.0, 118.0)
	var least := INF
	for i in 300:
		Siege.step(s)
		least = minf(least, Heroes.at(s))
	ok("the hero changes roads where they are one", Heroes.way(s) == 1.0 and least > 110.0)
	RealmMap.use(1.0, "")


## What a hero lays or freezes is up there too, not where the road of today would end.
func heroes() -> void:
	for id in ["garrow", "nye", "halla"]:
		var s := siege({ "road": "two", "hero": true, "heroId": id })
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
	RealmMap.use(0.0, "")


## A boss hurries through the wilds, and its first power comes as long after them as it comes after its arrival today.
func boss() -> void:
	var s := siege({ "road": "winding" })
	s.cantFall = true
	var e := Lane.mob(s, 10.0, s.t)
	e.merge({ "id": 903.0, "boss": "Skerrow", "max": 1e9, "hp": 1e9, "skillT": s.t + Bosses.FIRST }, true)
	s.enemies.append(e)
	var top: float = e.y
	var from: float = s.t
	while e.y > 100.0 and not e.has("wind") and s.t < from + 90.0: Siege.step(s)
	ok("no power in the wilds", e.y <= 100.0)
	ok("it walks twice as fast there", near(s.t - from, (top - 100.0) / 100.0 * 30.0 / 2.0, 0.1))
	from = s.t
	while not e.has("wind") and s.t < from + 20.0: Siege.step(s)
	ok("its first power comes %.1fs later" % (s.t - from), near(s.t - from, Bosses.FIRST, 0.1))
	RealmMap.use(0.0, "")


## A saved siege comes back with its road.
func saved(name: String, realm: float, kind: String) -> void:
	var text := SiegeSave.write(siege({ "road": kind, "realm": realm }))
	RealmMap.use(realm, "")
	var s = SiegeSave.read(text)
	ok("%s: a saved siege has its road again" % name, s != null and s.road == kind and RealmMap.map_of(realm).get("wilds") == kind)
