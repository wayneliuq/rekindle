class_name FieldEpics
extends FieldPart
## How an epic card lands. First comes its moment (Summon), then light strikes the map where the card was played and does
## what only this card does, then dust and light settle. It runs on the clock on the wall. In a siege a card has its full moment once;
## later casts and new buildings have a quick one, and a building that only gains a level has none.
## A new epic card is one entry in LANDINGS and one shape in tools/make_summons.py.

signal summoned(name: String, at: Vector2, quick: bool)  ## `at` on the screen

const LIFE := 1.35  ## seconds, the first time in a siege
const AGAIN := 1.6  ## how many times as fast after that
const FROM := 0.2  ## as far as it is when the moment ends
const DARK := 0.62
const STORM := 0.3  ## how dark it stays while a Monsoon rains
const MOST := 3  ## landings at once
const TALL := 44.0  ## about how high a building stands
const SKY := Vector2(130, 175)  ## where a card for the whole map comes down
const GATE := Vector2(130, 330)

## For each card: the sky of its moment (Summon.SKIES; `sun` is where the light is, `roof` for rock overhead, `height` and `large` fit
## the picture to the band), the words on it, when its blow lands on the map, and what happens there: the name of a function in
## EpicScenes, from when until when, and what it is made of. "fly": it goes for the toughest enemy.
const LANDINGS := {
	"The Warwolf": { "sky": "night", "height": -0.24, "say": "Every wall fears the wolf",
		"hit": 0.6, "does": [["gather", 0.1, 0.6, "fell"]] },
	"Grand Muster": { "sky": "blaze", "sun": Vector2(0.0, -0.4), "height": -0.24, "say": "Every banner answers the call",
		"hit": 0.85, "does": [["march", 0.2, 1.3]] },
	"Moonwheel": { "sky": "night", "sun": Vector2(0.05, -0.275), "height": -0.18, "large": 0.8, "say": "The moon turns and the tide obeys",
		"hit": 0.6, "does": [["moonlight", 0.1, 1.2], ["wave", 0.4, 1.15]] },
	"Linchpin": { "sky": "forge", "height": -0.3, "large": 1.0, "say": "One pin holds the world",
		"hit": 0.62, "does": [["chains", 0.3, 1.2, "traps"]] },
	"Crown Gear": { "sky": "forge", "height": -0.24, "say": "All gears serve the crown",
		"hit": 0.6, "does": [["orbit", 0.2, 1.1]] },
	"The Great Fountain": { "sky": "deep", "height": -0.24, "say": "The deep springs wake",
		"hit": 0.6, "does": [["geyser", 0.3, 1.0], ["wave", 0.45, 1.2]] },
	"Glass Obelisk": { "sky": "storm", "say": "The sky breaks on glass",
		"hit": 0.5, "does": [["lightning", 0.48, 1.0]] },
	"Sun Altar": { "sky": "blaze", "sun": Vector2(0.0, -0.44), "height": -0.2, "say": "The sun takes your offering",
		"hit": 0.6, "does": [["sunbeam", 0.3, 1.25]] },
	"Motherlode": { "sky": "frost", "sun": Vector2(0.0, -0.2), "roof": true, "height": -0.12, "say": "The mountain opens its heart",
		"hit": 0.62, "does": [["cracks", 0.35, 1.2], ["geyser", 0.6, 1.0]] },
	"White Silence": { "sky": "frost", "roof": true, "height": -0.1, "say": "The world holds its breath",
		"hit": 0.6, "does": [["front", 0.15, 0.95, "down"]] },
	"Open Shaft": { "sky": "night", "sun": Vector2(0.0, -0.375), "roof": true, "height": -0.24, "say": "The dark below is hungry",
		"hit": 0.5, "does": [["pit", 0.15, 1.25]] },
	"Sun Colossus": { "sky": "blaze", "sun": Vector2(0.0, -0.465), "say": "The sun stands up to fight",
		"hit": 0.7, "does": [["geyser", 0.7, 1.0]] },
	"Monsoon": { "sky": "storm", "height": -0.18, "say": "Let the heavens drown them",
		"hit": 0.5, "does": [["clouds", 0.0, 1.3]] },
	"Inferno": { "sky": "fire", "height": -0.22, "large": 0.8, "say": "Let everything burn",
		"hit": 0.6, "does": [["front", 0.2, 1.05, "up"]] },
	"Caldera": { "sky": "fire", "sun": Vector2(0.0, -0.25), "height": -0.12, "say": "The mountain remembers its fire",
		"hit": 0.75, "does": [["gather", 0.1, 0.65, "foes"], ["geyser", 0.7, 1.25]] },
	"Abyssal Harpoon": { "sky": "deep", "height": -0.07, "large": 1.0, "say": "The abyss has found its prey",
		"fly": true, "hit": 0.42, "does": [["rope", 0.15, 1.1]] },
	"Drowned Bastion": { "sky": "deep", "height": -0.18, "large": 1.0, "say": "The sunken walls stand again",
		"hit": 0.6, "does": [["dome", 0.45, 1.3]] },
	"The Old Barrow": { "sky": "wood", "height": -0.22, "say": "The dead still keep their oath",
		"hit": 0.6, "does": [["gather", 0.1, 1.0, "road"]] },
	"Mother Oak": { "sky": "wood", "large": 1.0, "height": -0.26, "say": "The oldest forest wakes",
		"hit": 0.6, "does": [["shade", 0.2, 1.3], ["links", 0.4, 1.2, "turrets"]] },
	"Strongroom": { "sky": "forge", "sun": Vector2(0.12, -0.305), "roof": true, "height": -0.18, "say": "The vault opens only for you",
		"hit": 0.6, "does": [["links", 0.4, 1.25, "turrets"]] },
	"Leviathan Ballista": { "sky": "storm", "sun": Vector2(0.12, -0.42), "say": "The leviathan surfaces",
		"hit": 0.6, "does": [["volley", 0.45, 0.9]] },
	"Rootwork Mortar": { "sky": "wood", "height": -0.28, "large": 1.0, "say": "The garden bares its thorns",
		"hit": 0.75, "does": [["thorns", 0.4, 1.1]] },
	"The Drowned King": { "sky": "deep", "sun": Vector2(0.0, -0.42), "say": "The Drowned King rises",
		"hit": 0.65, "does": [["wave", 0.45, 1.25]] },
	"The Second Sun": { "sky": "blaze", "sun": Vector2(0.0, -0.315), "height": -0.22, "large": 0.8, "say": "A second sun is born",
		"hit": 0.5, "does": [["tethers", 0.3, 0.9], ["sunbeam", 0.45, 1.3]] },
	"The World Root": { "sky": "wood", "height": -0.22, "say": "The roots of the world awaken",
		"hit": 0.65, "does": [["roots", 0.3, 1.25, "turrets"]] },
}

var shine := Node2D.new()  ## light over the map
var list: Array[Dictionary] = []
var fell: Array[Vector2] = []  ## where a Warwolf just took turrets down
var scenes: EpicScenes
var _stood := {}  ## the buildings that have had their moment


func _init(field: Field) -> void:
	super(field)
	scenes = EpicScenes.new(self)
	shine.material = CanvasItemMaterial.new()
	shine.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shine.draw.connect(_draw_shine)


func start() -> void:
	list.clear()
	fell.clear()
	_stood.clear()
	for on in s.slots + s.back: if on: _stood[on.uid] = true


## An epic card was played. What its blow did shows when it lands.
func land(ev: Dictionary) -> void:
	var its: Dictionary = LANDINGS[ev.name]
	var pad := int(ev.pad)
	if pad >= 0 and _levels(ev.name, pad):
		fell.clear()
		return f.shots.strike(ev, 0.12)
	var quick: bool = ev.again
	var fast := AGAIN if quick else 1.0
	var t := FROM - Summon.ahead(quick) * fast
	f.shots.strike(ev, (its.hit - t) / fast, true)
	var x := { "name": ev.name, "pad": pad, "at": f.pad_art(pad) if pad >= 0 else SKY, "t": t, "fast": fast, "its": its, "hit": false,
		"paint": Drops.PAINTS.get(Cards.look(ev.name), Drops.STONE), "hue": Arms.ELEMENT.get(Cards.look(ev.name), Look.GOLD), "fell": fell.duplicate(),
		"seed": randi() }
	fell.clear()
	x.foe = _toughest()
	x.to = x.foe.get("at", x.at - Vector2(0, 32)) - Vector2(0, 8)
	list.append(x)
	if list.size() > MOST: list.pop_front()
	Sound.play("riser")
	summoned.emit(ev.name, f.px(x.at), quick)


## A building that was there already only gained a level.
func _levels(name: String, pad: int) -> bool:
	if Cards.CARD[name].type == "Equip": return false
	var on: Dictionary = J.nn(s.slots[pad], s.back[pad])
	var was := _stood.has(on.uid)
	_stood[on.uid] = true
	return was


## The moment was cut short: what waits for its end comes so much sooner.
func hurry(secs: float) -> void:
	for x in list: if x.t < FROM: x.t += secs * x.fast
	f.shots.hurry(secs)


## A Sun Colossus burns everyone around it: with its landing when it has just come, else at once.
func quake(ev: Dictionary) -> void:
	var at := f.pad_art(int(ev.pad))
	var r := f.reach(ev.r)
	for x in list:
		if x.pad == int(ev.pad) and not x.hit:
			x.ring = r
			return f.shots.strike(ev, (x.its.hit - x.t) / x.fast, true)
	f.shots.strike(ev, 0.12)
	_shock(at, r, Drops.FIRE)
	f.effects.shake(0.4)


## A landing that brings a wave of its own, which stands for the Water Surge it sets off.
func wave() -> bool:
	return not Prefs.v.calm and list.any(func(x): return x.its.does.any(func(d): return d[0] == "wave"))


## Runs on the clock on the wall.
func tick(real: float) -> void:
	for x in list:
		x.t += real * x.fast
		if x.t >= x.its.hit and not x.hit: _hits(x)
		if Prefs.v.calm: continue
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.throws(d[0], x, inverse_lerp(d[1], d[2], x.t), real * x.fast, d)
	if list: shine.queue_redraw()
	list = list.filter(func(x): return x.t < LIFE)


## The enemy an Abyssal Harpoon goes for.
func _toughest() -> Dictionary:
	var best := {}
	for m in f.foes.seen.values(): if best.is_empty() or m.e.max > best.e.max: best = m
	return best


# ---------------- the blow ----------------
func _hits(x: Dictionary) -> void:
	x.hit = true
	var at: Vector2 = x.to if x.its.has("fly") else x.at
	Sound.play({ "Water": "water-spell", "Fire": "fire-spell", "Earth": "earth-spell", "Frost": "frost-spell" }.get(Cards.look(x.name), "crash"))
	Prefs.buzz(50, 0.9)
	f.effects.shake(1.0 if x.fast == 1.0 else 0.6)
	f.effects.flash(at - Vector2(0, 14), 60.0, 0.4, x.hue)
	_shock(at, x.get("ring", Vector2(90, 58)), x.paint)
	f.effects.puff(at, 26)


## A ring runs out over the ground and throws up what the card is made of.
func _shock(at: Vector2, r: Vector2, paint: int) -> void:
	f.effects.marks.append({ "kind": "ring", "grows": true, "at": at, "r": r, "t": 0.0, "life": 0.45,
		"c": Drops.HUES[paint] if paint < Drops.HUES.size() else Look.GOLD })
	if Prefs.v.calm: return
	for i in 70:
		var out := Vector2.from_angle(randf() * TAU) * Vector2(1.0, 0.64)
		f.drops.drop(at + out * randf_range(4, 20), out * randf_range(60, 190) - Vector2(0, randf_range(20, 110)),
			randf_range(0.35, 0.75), randf_range(1.0, 2.8), 240.0, 1.8, paint)
	for i in 22: f.drops.cloud(at + Drops.about(16, 8), Vector2.from_angle(randf() * TAU) * Vector2(50, 26),
		randf_range(0.5, 0.9), randf_range(6, 12), 18.0, paint)


# ---------------- drawing ----------------
## The ground goes dark, and what stands on it stays lit.
func darken() -> void:
	var dark := STORM if s.rains.any(func(r): return r.name == "Monsoon") and not Prefs.v.calm else 0.0
	for x in list: dark = maxf(dark, (0.3 if Prefs.v.calm else DARK) * smoothstep(0.0, 0.14, x.t) * (1.0 - smoothstep(0.9, LIFE, x.t)))
	if dark > 0.0: f.under.draw_rect(Rect2(Vector2(-20, -200), Field.MAP + Vector2(40, 400)), Color(0.01, 0.03, 0.08, dark))


func draw() -> void:
	if Prefs.v.calm: return
	for x in list:
		if x.t < 0.0: continue
		f.glow(x.at - Vector2(0, 30), 95.0, Color(x.hue, 0.26 * smoothstep(0.0, 0.3, x.t) * (1.0 - smoothstep(0.95, LIFE, x.t))))
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.draws(d[0], x, inverse_lerp(d[1], d[2], x.t), d)


func _draw_shine() -> void:
	if Prefs.v.calm: return
	for x in list:
		if x.t < 0.0: continue
		if not x.its.has("fly"): _pillar(x)
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.lights(d[0], x, inverse_lerp(d[1], d[2], x.t), d)


## A pillar of light comes down where the card was played, and thins out after the blow.
func _pillar(x: Dictionary) -> void:
	var seen := smoothstep(0.0, 0.12, x.t) * (1.0 - smoothstep(x.its.hit, x.its.hit + 0.35, x.t))
	if seen <= 0.0: return
	var flash := exp(-absf(x.t - x.its.hit) * 14.0)
	var wide := 9.0 + 20.0 * flash
	for k in [[1.0, 0.5, x.hue], [0.4, 0.9, Color(1, 1, 1)]]:
		var c := Color(k[2], k[1] * seen)
		var clear := Color(k[2], 0.0)
		for side in [-1.0, 1.0]:
			var out := Vector2(wide * k[0] * side, 0)
			shine.draw_primitive(PackedVector2Array([Vector2(x.at.x, -120), x.at, x.at + out, Vector2(x.at.x, -120) + out]),
				PackedColorArray([Color(c, c.a * 0.4), c, clear, clear]), PackedVector2Array())
	f.glow(x.at, 26.0 + 40.0 * flash, Color(x.hue, 0.8 * seen), shine)
