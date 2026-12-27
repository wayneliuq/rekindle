class_name Lane
## The road and the pads: what stands where, who walks, and what is near what.

## Bosses by realm: the four mini-bosses take turns every 10 waves, "0" is the realm boss at every REALM_LEN waves.
const BOSSES := [{
	"10": { "name": "Skerrow", "hp": 8.0, "swift": true },
	"20": { "name": "Barnacus", "hp": 12.0 },
	"30": { "name": "Hullgrim", "hp": 10.0, "armoured": true },
	"40": { "name": "Skerrow's Brood", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "Drownmother", "hp": 20.0, "swift": true },
}, {
	"10": { "name": "Sirocco", "hp": 8.0, "swift": true },
	"20": { "name": "Shardmaw", "hp": 12.0, "shatter": 4.0 },
	"30": { "name": "Vitrex", "hp": 10.0, "armoured": true },
	"40": { "name": "Sirocco's Pack", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "Solmara", "hp": 20.0, "swift": true },
}, {
	"10": { "name": "The Yoke", "hp": 6.0, "n": 2.0 },
	"20": { "name": "The Tattered Man", "hp": 12.0 },
	"30": { "name": "Coulter the Ploughman", "hp": 10.0, "armoured": true },
	"40": { "name": "The Gleaners", "hp": 5.0, "swift": true, "n": 3.0 },
	"0": { "name": "The Hayward", "hp": 20.0 },
}, {
	"10": { "name": "The Cage", "hp": 8.0 },
	"20": { "name": "The Drift", "hp": 12.0 },
	"30": { "name": "Auger", "hp": 10.0, "armoured": true },
	"40": { "name": "The Day Shift", "hp": 5.0, "n": 3.0 },
	"0": { "name": "The Pitreeve", "hp": 20.0 },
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


## The site of the map that pad i stands on.
static func _site(s: Dictionary, i: float) -> Dictionary:
	var id = J.at(s.padIds, i)
	var site = J.at(RealmMap.map_of(s.realm).sites, id) if id != null else null
	return site if site != null else { "pt": { "x": 0.5, "y": 50.0 }, "on": true }


## From here on a pad is no pad but one of `s.guests` (Guests).
const GUEST := 1000


static func pad_at(s: Dictionary, i: float) -> Dictionary:
	var g = J.at(s.guests, i - GUEST) if i >= GUEST else null
	return { "x": g.x, "y": g.y } if g != null else _site(s, i).pt


## Is pad i on the path (towers or forts) or beside it (towers only, out of melee reach)?
static func on_path(s: Dictionary, i: float) -> bool:
	return _site(s, i).on


## Is pad i on the map (a supposed pad off the board has no Neighbours and no Watch Fire)?
static func placed(s: Dictionary, i: float) -> bool:
	return i >= 0.0 and i < s.padIds.size()


## Can this card stand here? A Trap stands on the path, and so does a fused card with a Trap in it; a Monument beside it.
static func fits(s: Dictionary, name: String, pad: float) -> bool:
	return suits(s, name, on_path(s, pad))


## The same for any place on the path, or beside it.
static func suits(s: Dictionary, name: String, path: bool) -> bool:
	if Fx.target_kind(name) not in ["slot", "back"]: return true
	if Fx.has_trap(s, name): return path
	return not (Fx.is_monument(s, name) and path)


## The first empty pad (pads are listed best first), for this card if there is one.
static func free_pad(s: Dictionary, name := "") -> float:
	return J.find_ixi(s.slots, func(t, i: float): return t == null and J.at(s.back, i) == null and (not name or fits(s, name, i)))


## Sites the player may open now (none while there is no pad unlock to spend: locked sites stay hidden).
static func candidates(s: Dictionary) -> Array:
	if s.padPicks <= 0.0: return []
	return range(RealmMap.map_of(s.realm).sites.size()).map(func(k): return float(k)).filter(func(k): return not s.padIds.has(k))


## Open a site as a new, empty pad (spends a pad unlock). Returns the new pad's index, or -1.
static func open_pad(s: Dictionary, site: float) -> float:
	if s.padPicks <= 0.0 or J.has(s.padIds, site) or J.at(RealmMap.map_of(s.realm).sites, site) == null:
		return -1.0
	s.padPicks -= 1.0
	s.padIds.append(site)
	s.slots.append(null)
	s.back.append(null)
	Ledger.note(s.led, "site")
	Ledger.top(s.led, "mx:sites", s.slots.size())
	return s.slots.size() - 1.0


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


## The turret on this pad, or the guest there, or null.
static func turret_at(s: Dictionary, i: float) -> Variant:
	return J.g(J.at(s.guests, i - GUEST), "turret") if i >= GUEST else J.at(s.slots, i)


## The Trap or Monument on this pad, or the guest there, or null.
static func trap_at(s: Dictionary, i: float) -> Variant:
	return J.g(J.at(s.guests, i - GUEST), "trap") if i >= GUEST else J.at(s.back, i)


## Every turret that works with its pad, guests included; no Seeds.
static func turrets(s: Dictionary) -> Array:
	var out := []
	for i in s.slots.size(): if s.slots[i] != null and s.slots[i].get("sowAt") == null: out.append([s.slots[i], i])
	for k in s.guests.size(): if s.guests[k].get("turret") != null: out.append([s.guests[k].turret, GUEST + k])
	return out


## Every Trap on the board with its pad, a fused Trap's second one and guests included.
static func forts(s: Dictionary) -> Array:
	var out: Array = []
	for i in s.back.size():
		var f = s.back[i]
		if f == null: continue
		out.append([f, i])
		if f.get("also") != null: out.append([f.also, i])
	for k in s.guests.size(): if s.guests[k].get("trap") != null: out.append([s.guests[k].trap, GUEST + k])
	return out


static func mob(s: Dictionary, w: float, at: float) -> Dictionary:
	# realms: ×4 health and ×2 wall damage per step; Long Memory (bloodline): waves 1-10 half health, later +10%
	var lm: float = (0.5 if w <= 10.0 else 1.1) if Fx.has_line(s, "Long Memory") else 1.0
	var hp: float = Num.mob_hp(w) * J.pw(Num.N.realmHp, s.realm) * lm
	var atk: float = Num.mob_atk(w) * J.pw(Num.N.realmAtk, s.realm)
	var paths: float = RealmMap.map_of(s.realm).paths.size()
	var e := {
		"y": Num.N.lane,
		"x": 0.1 + s.r.next() * 0.8,
		"path": s.r.pick(paths) if paths > 1.0 else 0.0,
		"hp": hp,
		"max": hp,
		"atk": atk,
		"wave": w,
		"swift": false,
		"armoured": false,
		"spawnAt": at,
		"dead": false,
		"st": { "soak": [], "drag": [], "undertow": [], "stun": [], "burn": [], "scorch": [], "cinder": [], "thorns": [], "seeded": [] },
		"moated": false,
		"blocked": false,
		"soaked": false,
	}
	if s.omen: Omens.harden(s, e)
	return e


## An enemy's own pace: its kind's, and up to 6% more or less for each of them. Bosses keep theirs.
static func gait(e: Dictionary) -> float:
	var hurry: float = e.get("hurry", 1.0)
	if e.get("boss"): return hurry
	if e.get("rope"): return hurry * GAIT["cld:roped"]  # those on one rope keep pace
	return hurry * GAIT.get(e.get("foe"), 1.0) * (0.9 if e.get("elite") else 1.0) * (0.94 + 0.12 * fmod(e.id * 0.618034, 1.0))


## Where an enemy will be after `dt` seconds if it goes on as it went a moment ago.
static func ahead(e: Dictionary, dt: float) -> Dictionary:
	return J.mix([e, { "y": maxf(0.0, e.y - e.get("v", 0.0) * dt) }])


## Where an enemy is on the map (its path, how far it still has to walk, a small sideways offset).
static func ep(s: Dictionary, e: Dictionary) -> Dictionary:
	var paths: Array = RealmMap.map_of(s.realm).paths
	return RealmMap.point_at(J.nn(J.at(paths, e.get("path", 0.0)), paths[0]), e.y, (e.x - 0.5) * (RealmMap.PATH_WIDTH - 2.0), Num.N.laneWidth)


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


## The highest wave whose enemies are all gone.
static func cleared_wave(s: Dictionary) -> float:
	var lo: float = s.wave + 1.0
	for e in s.enemies: if not e.dead: lo = minf(lo, e.wave)
	for e in s.queue: lo = minf(lo, e.wave)
	return lo - 1.0


## The wave a Trap set now counts as its own (it never works in it): the wave on the field, or the next one between waves.
static func own_wave(s: Dictionary) -> float:
	return s.wave + 1.0 if field_clear(s) else s.wave


## The waves this castle fought: those that a head start skipped are not among them.
static func fought(s: Dictionary) -> float:
	return s.wave - (s.ahead.to - 1.0 if s.ahead != null else 0.0)


## The waves a lasting spell still works, counting the wave on the field (or the next one, between waves).
static func waves_left(s: Dictionary, l: Dictionary) -> float:
	return maxf(1.0, l.until - maxf(l.from, own_wave(s)) + 1.0)


## Would this card only start a spell's waves over?
static func is_lasting(s: Dictionary, name: String) -> bool:
	return s.lasting.any(func(l): return l.name == name)


## What is still to be fought of the waves on the road: 1 for each enemy at full health, 5 for a boss. An enemy that splits
## counts what comes out of it too.
static func road_left(s: Dictionary) -> float:
	var left := 0.0
	for list in [s.enemies, s.queue]:
		for e in list:
			if e.dead or e.get("stroll"): continue
			var size := 5.0 if e.get("boss") else (0.3 if e.get("shard") else 1.0)
			left += size * Omens.left(s, e)
			if e.get("shatter"): left += 0.3 * ceilf(e.shatter)
	return left


## How much of the waves on the road is done, 0 to 1.
static func road_done(s: Dictionary) -> float:
	if field_clear(s): return 1.0 if s.wave > 0.0 else 0.0
	var all := 0.0
	for k in s.road: all += s.road[k]
	return clampf(1.0 - road_left(s) / all, 0.0, 0.99) if all > 0.0 else 0.0


## A thorn patch where a Seeded enemy fell or a Rootwork shell landed (the oldest goes when there are N.patchMax).
static func add_patch(s: Dictionary, p: Dictionary, waves: float) -> void:
	if s.patches.size() >= Num.N.patchMax:
		s.patches.pop_front()
	s.patches.append({ "x": p.x, "y": p.y, "left": waves, "grow": 0.0, "uid": -100.0 - J.post(s, "uid", 1.0) })
