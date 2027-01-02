class_name Aim
## What a spell is aimed at.

## How a spell is aimed when dragged onto the map (every card is played by drag and drop):
## 'area' = a circle you drop on the field (it hits every enemy inside; the card's N sets the circle's size and Focus),
## 'enemy' = drop on one enemy, 'map' = drop anywhere (whole map, the walls, or no target).
static func spell_aim(s: Dictionary, name: String) -> String:
	var fx := Fx.of(s, name)
	if fx.get("k") != "spell":
		return "map"
	if Imbue.now(name).get("rune", "") in Runes.NO_AIM: return "map"
	return "area" if fx.get("front") or fx.get("nearest") or fx.get("rain", {}).get("front") else ("enemy" if fx.get("toughest") else "map")


static func radius(n: float, wide: bool) -> float:
	return (Num.N.aimR0 + Num.N.aimPer * n) * (Imbue.WIDE if wide else 1.0)


## An area spell's radius in map units (the field is 60 wide): bigger N, bigger circle.
static func aim_radius(s: Dictionary, name: String) -> float:
	var fx := Fx.of(s, name)
	if fx.get("k") != "spell": return 0.0
	return radius(Cards.area_n(fx), Imbue.has(Imbue.now(name), "wide"))


## Where the bot and autoplay drop an area spell: the enemy position (among the 12 nearest the walls) with the most
## enemies inside the circle, ties to the one nearest the walls.
static func auto_aim(s: Dictionary, r: float):
	var best = null
	var most: float = 0.0
	for e in Lane.front(s, 12.0):
		var p: Dictionary = Lane.ep(s, e)
		var n: float = Lane.in_area(s, p, r).size()
		if n > most:
			most = n
			best = p
	return best


## Where a spell that waits on the road goes when nobody aimed it: the stretch most of your turrets cover.
static func road_spot(s: Dictionary) -> Dictionary:
	var best: Dictionary = { "x": 0.5, "y": 50.0 }
	var v: float = -1.0
	var path = RealmMap.map_of(s.realm).paths[0]
	for left in range(70, 19, -5):
		var p: Dictionary = RealmMap.point_at(path, left, 0.0, Num.N.laneWidth)
		var n: float = range(s.slots.size()).filter(func(i): return s.slots[i] != null and RealmMap.gap(Lane.pad_at(s, i), p, Num.N.laneWidth) <= Reach.reach_t(s, s.slots[i])).size()
		if n > v:
			v = n
			best = p
	return best


## The building a spell for one building goes to when it is dropped at `at`: Tinker's Bench a turret, Rot Down any. -1 for other spells.
static func building(s: Dictionary, name: String, at: Variant) -> float:
	var fx := Fx.of(s, name)
	var best := -1.0
	var least := INF
	if at == null or not fx.get("tinker") and not fx.get("rot"): return best
	for i in s.slots.size():
		var on = s.slots[i] if s.slots[i] != null or fx.get("tinker") else s.back[i]
		if on == null or on.get("sowAt") != null and fx.get("tinker"): continue
		var d := RealmMap.gap(Lane.pad_at(s, i), at, Num.N.laneWidth)
		if d >= least: continue
		least = d
		best = i
	return best
