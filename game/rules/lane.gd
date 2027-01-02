class_name Lane
## The road and the pads: what stands where, who walks, and what is near what.

## Bosses by realm: the four mini-bosses take turns every 10 Danger, "0" is the realm boss at every REALM_LEN. "turns": how long each walks the
## whole road, in turns of N.turnS. 3 is what a boss takes, and 4 a realm boss; one that takes more or less is known for it.
const BOSSES := [{
	"10": { "name": "Skerrow", "hp": 14.0, "turns": 3.0 },
	"20": { "name": "Barnacus", "hp": 20.0, "turns": 5.0 },
	"30": { "name": "Hullgrim", "hp": 16.0, "turns": 3.0, "armoured": true },
	"40": { "name": "Skerrow's Brood", "hp": 7.0, "turns": 2.0, "swift": true, "n": 3.0 },
	"0": { "name": "Drownmother", "hp": 20.0, "turns": 4.0 },
}, {
	"10": { "name": "Sirocco", "hp": 20.0, "turns": 2.0, "swift": true },
	"20": { "name": "Shardmaw", "hp": 24.0, "turns": 3.0, "shatter": 4.0 },
	"30": { "name": "Vitrex", "hp": 24.0, "turns": 3.0, "armoured": true },
	"40": { "name": "Sirocco's Pack", "hp": 12.0, "turns": 2.0, "swift": true, "n": 3.0 },
	"0": { "name": "Solmara", "hp": 26.0, "turns": 4.0 },
}, {
	"10": { "name": "The Yoke", "hp": 12.0, "turns": 3.0, "n": 2.0 },
	"20": { "name": "The Tattered Man", "hp": 16.0, "turns": 3.0 },
	"30": { "name": "Coulter the Ploughman", "hp": 16.0, "turns": 3.0, "armoured": true },
	"40": { "name": "The Gleaners", "hp": 7.0, "turns": 2.0, "swift": true, "n": 3.0 },
	"0": { "name": "The Hayward", "hp": 20.0, "turns": 4.0 },
}, {
	"10": { "name": "The Cage", "hp": 14.0, "turns": 3.0 },
	"20": { "name": "The Drift", "hp": 20.0, "turns": 6.0 },
	"30": { "name": "Auger", "hp": 16.0, "turns": 3.0, "armoured": true },
	"40": { "name": "The Day Shift", "hp": 12.0, "turns": 3.0, "n": 3.0 },
	"0": { "name": "The Pitreeve", "hp": 20.0, "turns": 4.0 },
}]

const REALM_BOSS := ["Drownmother", "Solmara", "The Hayward", "The Pitreeve"]

## How fast each kind of enemy walks, beside being Swift or slowed.
const GAIT := { "vae:mob": 0.96, "vae:swift": 1.06, "vae:arm": 0.88, "vae:ranged": 1.02, "vul:mob": 1.0, "vul:swift": 1.08, "vul:arm": 0.86, "vul:ranged": 0.95, "vul:shatter": 1.06, "vul:shard": 1.15,
	"thm:mob": 0.95, "thm:swift": 1.1, "thm:arm": 0.86, "thm:ranged": 0.98, "thm:burrow": 1.05,
	"cld:mob": 0.94, "cld:swift": 1.08, "cld:arm": 0.84, "cld:ranged": 0.96, "cld:roped": 0.98 }


static func boss_at(realm: float, w: float) -> Dictionary:
	var bosses: Dictionary = J.nn(J.at(BOSSES, realm), BOSSES[0])
	var at: float = fmod(w, Fx.REALM_LEN)
	return bosses["0"] if at == 0.0 else bosses[J.k((fmod(at / 10.0 - 1.0, 4.0) + 1.0) * 10.0)]


static var _turns := {}  ## by the boss's name
static var _eps := {}  ## where each enemy was when last asked (ep)

## The turns a boss takes for the whole road.
static func turns(name: String) -> float:
	if not _turns: for realm in BOSSES: for b in realm.values(): _turns[b.name] = b.turns
	return _turns.get(name, 3.0)


## The site of the map that pad i stands on.
static func _site(s: Dictionary, i: float) -> Dictionary:
	var id = J.at(s.padIds, i)
	var site = J.at(RealmMap.map_of(s.realm).sites, id) if id != null else null
	return site if site != null else { "pt": { "x": 0.5, "y": 50.0 }, "on": true }


static func pad_at(s: Dictionary, i: float) -> Dictionary:
	if s.get("deals"):  # what walks is not where its pad is
		var on = J.nn(J.at(s.slots, i), J.at(s.back, i))
		if on != null and on.get("at") != null: return on.at
	return _site(s, i).pt


## Is pad i on the path (towers or forts) or beside it (towers only, out of melee reach)?
static func on_path(s: Dictionary, i: float) -> bool:
	return _site(s, i).on


## How much of the road is left to walk where it passes pad i.
static func stop_of(s: Dictionary, i: float) -> float:
	return _site(s, i).get("at", 50.0)


## Is pad i on the map (a supposed pad off the board has no Neighbours and no Watch Fire)?
static func placed(s: Dictionary, i: float) -> bool:
	return i >= 0.0 and i < s.padIds.size()


static func fits(s: Dictionary, name: String, pad: float) -> bool:
	return Fx.target_kind(name) != "back" or on_path(s, pad) != Fx.is_monument(s, name)


## The first empty pad (pads are listed best first).
static func free_pad(s: Dictionary) -> float:
	return J.find_ixi(s.slots, func(t, i: float): return t == null and J.at(s.back, i) == null)


## The pad nearest to pad i (never i itself) that `ok` agrees to, or -1.
static func nearest_pad(s: Dictionary, i: float, ok: Callable) -> float:
	var best: float = -1.0
	var least: float = 1e9
	for j in s.slots.size():
		if j == i or not ok.call(j): continue
		var d: float = RealmMap.gap(pad_at(s, i), pad_at(s, j), Num.N.laneWidth)
		if d < least:
			least = d
			best = j
	return best


## Every turret that works with its pad; no Seeds.
static func turrets(s: Dictionary) -> Array:
	var out := []
	for i in s.slots.size(): if s.slots[i] != null and s.slots[i].get("sowAt") == null: out.append([s.slots[i], i])
	return out


## Every Trap and Monument on the board with its pad.
static func forts(s: Dictionary) -> Array:
	var out: Array = []
	for i in s.back.size():
		var f = s.back[i]
		if f != null: out.append([f, i])
	return out


## The first enemies of a siege are weaker, unless it has a head start.
static func gentle(s: Dictionary) -> float:
	if s.ahead != null: return 1.0
	return lerpf(Num.of_realm("ease", s.realm), 1.0, clampf(s.t / Num.N.easeS, 0.0, 1.0))


static func mob(s: Dictionary, w: float, at: float) -> Dictionary:
	# realms: ×4 health and ×2 wall damage per step; Long Memory (bloodline): half health for the first 2 minutes, later +10%
	var lm: float = (0.5 if Flow.lived(s) < 120.0 else 1.1) if Fx.has_line(s, "Long Memory") else 1.0
	var hp: float = Num.mob_hp(w, s.realm) * J.pw(Num.N.realmHp, s.realm) * lm * gentle(s)
	var atk: float = Num.mob_atk(w) * J.pw(Num.N.realmAtk, s.realm)
	var paths: float = RealmMap.map_of(s.realm).paths.size()
	var e := {
		"y": 0.0,
		"x": 0.1 + s.r.next() * 0.8,
		"path": s.r.pick(paths) if paths > 1.0 else 0.0,
		"hp": hp,
		"max": hp,
		"atk": atk,
		"wave": w,  # the Danger it comes at
		"band": s.band,
		"swift": false,
		"armoured": false,
		"spawnAt": at,
		"dead": false,
		"st": { "soak": [], "drag": [], "undertow": [], "stun": [], "burn": [], "scorch": [], "cinder": [], "thorns": [], "seeded": [] },
		"moated": false,
		"blocked": false,
		"soaked": false,
	}
	e.y = top(s, e)
	if s.omen: Omens.harden(s, e)
	return e


## How much of its road is left where an enemy (or anything else with a path) comes in.
static func top(s: Dictionary, e: Dictionary) -> float:
	return RealmMap.top(RealmMap.map_of(s.realm), J.nn(e.get("path"), 0.0))


## An enemy's own pace: its kind's, and up to 6% more or less for each of them. A boss takes its turns.
static func gait(e: Dictionary) -> float:
	var hurry: float = e.get("hurry", 1.0)
	if big(e): return hurry * (Num.N.wildBoss if e.y > Num.N.lane else 1.0) * Num.N.lane / (turns(big(e)) * Num.N.turnS * Num.N.enemySpeed)
	if e.get("rope"): return hurry * GAIT["cld:roped"]  # those on one rope keep pace
	return hurry * GAIT.get(e.get("foe"), 1.0) * (0.9 if e.get("elite") else 1.0) * (0.94 + 0.12 * fmod(e.id * 0.618034, 1.0))


## The seconds an enemy has been on the road, or since Last Tide put it back to the start.
static func been(s: Dictionary, e: Dictionary) -> float:
	return s.t - e.get("anew", e.spawnAt)


const NO_SOURCE := -999.0


## Ice stopped this enemy, for `secs`, or something pulled it. From now on it resists everything else that would, and slows: until N.resistS after
## that, and longer by as much each time. Whatever came with the same hit (its source `by`) still works, and counts once.
static func hold(s: Dictionary, e: Dictionary, secs: float, by := NO_SOURCE) -> void:
	if not resists(s, e): e.holds = e.get("holds", 0.0) + 1.0
	e.resist = s.t + secs + Num.N.resistS * e.holds
	e.heldAt = s.t
	e.heldBy = by


## Does this enemy resist ice, pulls and slows now? So control buys time to deal damage, and never holds a siege for ever.
## Stuns always work, they only don't stack.
static func resists(s: Dictionary, e: Dictionary) -> bool:
	return s.t < e.get("resist", 0.0)


## A spell of the player did nothing to an enemy that resists: that is shown. Buildings try all the time, and theirs would only be noise.
static func shrugs(s: Dictionary, e: Dictionary) -> void:
	if not e.dead and resists(s, e) and s.cast.src.begins_with("spell:"): s.fx.append({ "e": "resist", "id": e.id })


## Where an enemy will be after `dt` seconds if it goes on as it went a moment ago.
static func ahead(e: Dictionary, dt: float) -> Dictionary:
	return J.mix([e, { "y": maxf(0.0, e.y - e.get("v", 0.0) * dt) }])


## Where an enemy is on the map (its path, how far it still has to walk, a small sideways offset). Asked many times a step, so it is
## remembered. Everyone gets a new one, because some are kept and changed.
static func ep(s: Dictionary, e: Dictionary) -> Dictionary:
	var path: float = J.nn(e.get("path"), 0.0)
	var known = _eps.get(e.get("id"))
	if known and known[0] == e.y and known[1] == e.x and known[2] == path and known[3] == s.realm: return { "x": known[4], "y": known[5] }
	var paths: Array = RealmMap.map_of(s.realm).paths
	var at := RealmMap.point_at(J.nn(J.at(paths, path), paths[0]), e.y, (e.x - 0.5) * (RealmMap.PATH_WIDTH - 2.0), Num.N.laneWidth)
	if _eps.size() > 500: _eps.clear()
	_eps[e.get("id")] = [e.y, e.x, path, s.realm, at.x, at.y]
	return at


## Enemies on the field that can be seen, hit and targeted (a Burrowing enemy under the road is not one).
static func live(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t and not under(s, e))


## Every living enemy on the field, Burrowing ones included (they still walk).
static func alive(s: Dictionary) -> Array:
	return s.enemies.filter(func(e): return not e.dead and e.spawnAt <= s.t)


## The n enemies nearest the walls.
static func front(s: Dictionary, n: float) -> Array:
	return J.slice(J.sort(live(s), func(a, b): return a.y - b.y), 0.0, n)


## Distance from the hero, in lane units (x is scaled to the lane's width).
static func near(s: Dictionary, e: Dictionary, r: float) -> bool:
	return RealmMap.gap(ep(s, e), s.hero, Num.N.laneWidth) <= r


## Distance between two enemies on the map.
static func dist(s: Dictionary, a: Dictionary, b: Dictionary) -> float:
	return RealmMap.gap(ep(s, a), ep(s, b), Num.N.laneWidth)


## The other enemies, the nearest to this one first.
static func by_distance(s: Dictionary, e: Dictionary) -> Array:
	return J.sort(live(s).filter(func(x): return not is_same(x, e)), func(a, b): return dist(s, a, e) - dist(s, b, e))


## Up to n live enemies within r of a point, nearest the centre first.
static func in_area(s: Dictionary, at: Dictionary, r: float, n := INF) -> Array:
	var hits: Array = live(s).map(func(e): return { "e": e, "d": RealmMap.gap(ep(s, e), at, Num.N.laneWidth) }).filter(func(x): return x.d <= r)
	return J.slice(J.sort(hits, func(a, b): return a.d - b.d), 0.0, n).map(func(x): return x.e)


## The live enemy nearest a point (an 'enemy' spell's drop).
static func enemy_at(s: Dictionary, at: Dictionary):
	var best = null
	var least: float = INF
	for e in live(s):
		var d: float = RealmMap.gap(ep(s, e), at, Num.N.laneWidth)
		if d < least:
			least = d
			best = e
	return best


## Burrowing: under the road (nothing can hit it or put a status on it) on its stretch, or while a boss digs.
static func under(s: Dictionary, e: Dictionary) -> bool:
	if Omens.away(s, e) or e.get("down") != null: return true
	var dug: bool = e.get("digUntil", 0.0) > s.t or not e.get("up") and e.get("burrowAt") != null and e.y <= e.burrowAt and e.y > e.burrowTo
	return dug and not Fx.last_sum(s, "noBurrow")


## Bring a Burrowing enemy up for good.
static func surface(s: Dictionary, e: Dictionary) -> void:
	if not under(s, e) or Omens.away(s, e):
		return
	e.up = true
	e.digUntil = 0.0
	Ledger.note(s.led, "surface")


## The boss an enemy is, or will be when it comes back to fight (Sneak Preview): "" for all others.
static func big(e: Dictionary) -> String:
	return e.boss if e.get("boss") else e.get("stroll", "")


static func field_clear(s: Dictionary) -> bool:
	return not s.queue and not s.enemies.any(func(e): return not e.dead)


static func boss_alive(s: Dictionary) -> bool:
	return s.enemies.any(func(e): return e.get("boss") and not e.dead) or s.queue.any(func(e): return e.get("boss"))


## The highest Danger that is behind you.
static func cleared_wave(s: Dictionary) -> float:
	return s.danger - 1.0


## The Danger this castle has risen by its own fight: what a head start skipped is not in it.
static func fought(s: Dictionary) -> float:
	return s.danger - (s.ahead.to - 1.0 if s.ahead != null else 0.0) if s.begun else 0.0


## Would this card only start a spell's time over?
static func is_lasting(s: Dictionary, name: String) -> bool:
	return s.lasting.any(func(l): return l.name == name)


## A thorn patch where a Seeded enemy fell or a Rootwork shell landed (the oldest goes when there are N.patchMax).
static func add_patch(s: Dictionary, p: Dictionary, waves: float) -> void:
	var stays: bool = Deals.with(s, "dealStays") != null  # The Choking Field: for the siege, and twice as many
	if s.patches.size() >= Num.N.patchMax * (2.0 if stays else 1.0):
		s.patches.pop_front()
	s.patches.append({ "x": p.x, "y": p.y, "until": Flow.now(s) + (9999.0 if stays else waves), "grow": 0.0, "uid": -100.0 - J.post(s, "uid", 1.0) })


## Thorn patches over every stretch of road in a circle.
static func patches(s: Dictionary, at: Dictionary, r: float, waves: float) -> void:
	var m := RealmMap.map_of(s.realm)
	for path in m.paths:
		var last = null
		for y in range(2, int(RealmMap.top(m, m.paths.find(path))), 2):
			var p: Dictionary = RealmMap.point_at(path, y, 0.0, Num.N.laneWidth)
			if m.has("tops") and not is_same(path, m.paths[0]) and Heroes.one_road(s.realm, y, y): continue  # the first road has them
			if RealmMap.gap(p, at, Num.N.laneWidth) > r or last != null and RealmMap.gap(p, last, Num.N.laneWidth) < Num.N.patchR * 1.4: continue
			add_patch(s, p, waves)
			last = p
	Ledger.note(s.led, "patch")


## An elite or a boss.
static func large(e: Dictionary) -> bool:
	return J.t(e.get("boss")) or J.t(e.get("elite"))
