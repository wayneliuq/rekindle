class_name TurretStatus
## Everything that is wrong with a turret right now, in one list. The map shows each with a sign and lets the turret blink, and the turret's page
## says what it means (FieldPads, PadPage). Whatever affects turrets goes in here: then all of that comes by itself.
##
## A status that only runs until some time is a field on the turret with that time, and a line in UNTIL. Any other is asked for in of().

## By id: "icon", "word" of at most 11 letters, what it means, and the colour the turret blinks in. "stops": the turret can't shoot.
const ALL := {
	"chained": { "icon": "chain", "word": "Chained", "stops": true, "color": Color(0.50, 0.52, 0.60),
		"say": "This turret can't shoot, and Hullgrim is coming to destroy this turret. Play any card on this turret to snap the chain." },
	"flooded": { "icon": "flood", "word": "Flooded", "stops": true, "color": Color(0.30, 0.58, 0.95), "say": "This turret can't shoot until "
		+ "the sea goes back." },
	"asleep": { "icon": "asleep", "word": "Stunned", "stops": true, "color": Color(0.50, 0.50, 0.70), "say": "This turret is stunned." },
	"hot": { "icon": "burn", "word": "Overheated", "stops": true, "color": Color(1.0, 0.50, 0.32), "say": "This turret can't shoot until this turret "
		+ "has cooled down." },
	"blind": { "icon": "blind", "word": "Blinded", "stops": true, "color": Color(0.58, 0.68, 0.74), "say": "This turret can't see the enemies in the fog." },
	"snowed": { "icon": "chill", "word": "Buried", "stops": true, "color": Color(0.62, 0.84, 1.0), "say": "This turret can't shoot until the "
		+ "snow has slid off." },
	"sanded": { "icon": "sand", "word": "Jammed", "stops": true, "color": Color(0.90, 0.72, 0.42), "say": "This turret can't shoot until the sand is gone." },
	"ruled": { "icon": "asleep", "word": "Silenced", "stops": true, "color": Color(0.55, 0.45, 0.62),
		"say": "This turret can't shoot, because a stronger turret in range has taken its damage." },
	"aimed": { "icon": "aimed", "word": "In danger", "color": Color(1.0, 0.42, 0.36), "say": "A boss is about to strike this turret." } }

## Fields on a turret with the time a status ends, and which one that is.
const UNTIL := { "boundTo": "chained", "restUntil": "asleep", "snowed": "snowed", "litTo": "hot", "sandTo": "sanded" }


## What is wrong with the turret on pad i, the worst first: [{ "id", "left" in seconds, or -1 if nobody knows }].
static func of(s: Dictionary, i: int) -> Array:
	var t = s.slots[i]
	if t == null: return []
	var left := {}
	for field in UNTIL: if t.get(field, -1.0) > s.t: left[UNTIL[field]] = t[field] - s.t
	if left.has("chained"): left.chained = -1.0  # until he is there, or the chain snaps
	if Vaelbrine.flooded(s, i): left.flooded = s.flood.until - s.t
	if t.get("hot", 0.0) > 0.0: left.hot = t.hot
	if _blind(s, t, i): left.blind = -1.0
	if s.get("deals") and Deals.silenced(s).has(i): left.ruled = -1.0
	if not left.has("chained"):
		for e in Lane.alive(s): if e.has("wind") and int(e.get("mark", -1.0)) == i: left.aimed = e.windTo - s.t
	return ALL.keys().filter(func(id): return left.has(id)).map(func(id): return { "id": id, "left": left[id] })


## Does something keep this turret from shooting, whatever stands in front of it? (Heat is counted down by the turret itself, and in the fog
## it may still see someone else.)
static func stops(s: Dictionary, t: Dictionary, i: int) -> bool:
	return UNTIL.keys().any(func(field): return ALL[UNTIL[field]].get("stops") and t.get(field, -1.0) > s.t) or Vaelbrine.flooded(s, i)


## Are there enemies in range, and all of them in the fog?
static func _blind(s: Dictionary, t: Dictionary, i: int) -> bool:
	if not s.fogs: return false
	var me := Lane.pad_at(s, i)
	var reach := Reach.reach_t(s, t)
	var near: Array = Lane.live(s).filter(func(e): return RealmMap.gap(Lane.ep(s, e), me, Num.N.laneWidth) <= reach)
	return not near.is_empty() and near.all(func(e): return Vaelbrine.hides(s, e, me, reach))
