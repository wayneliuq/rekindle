class_name FieldEpics
extends FieldPart
## How an epic card lands, in a second and a bit: the map darkens as the card slams down, what is painted on it comes to life and does
## what only this card does, then dust and light settle. It runs on the clock on the wall; the battle goes on and taps work meanwhile.
## A new epic card is one entry in LANDINGS.

const LIFE := 1.35  ## seconds, the first time in a siege
const AGAIN := 1.6  ## how many times as fast after that
const SLAM := 0.17  ## seconds in which the card comes down
const DARK := 0.62
const STORM := 0.3  ## how dark it stays while a Monsoon rains
const MOST := 3  ## landings at once
const TALL := 0.9  ## a picture's height for its width; its subject stands this far down it, too
const SKY := Vector2(130, 175)  ## where a card for the whole map comes down
const GATE := Vector2(130, 330)

## For each card: how its subject comes ("rise" from the ground, "drop" from the sky, "loom" over the map, "fly" to the toughest enemy),
## how wide it is, when its blow lands, and what happens around it: the name of a function in EpicScenes, from when until when, and
## what it is made of. Lights of `eyes` go on in places on the picture.
const LANDINGS := {
	"The Warwolf": { "how": "rise", "wide": 150.0, "hit": 0.6, "eyes": [Vector2(0.318, 0.63), Vector2(0.385, 0.625)],
		"does": [["gather", 0.1, 0.6, "fell"]] },
	"Grand Muster": { "how": "loom", "wide": 210.0, "hit": 0.85, "does": [["march", 0.2, 1.3]] },
	"Moonwheel": { "how": "rise", "wide": 135.0, "hit": 0.6, "does": [["moonlight", 0.1, 1.2], ["wave", 0.4, 1.15]] },
	"Linchpin": { "how": "drop", "wide": 120.0, "hit": 0.62, "does": [["chains", 0.3, 1.2, "traps"]] },
	"Crown Gear": { "how": "drop", "wide": 105.0, "hit": 0.6, "does": [["orbit", 0.2, 1.1]] },
	"The Great Fountain": { "how": "rise", "wide": 135.0, "hit": 0.6, "does": [["geyser", 0.3, 1.0], ["wave", 0.45, 1.2]] },
	"Glass Obelisk": { "how": "drop", "wide": 130.0, "hit": 0.5, "does": [["lightning", 0.48, 1.0]] },
	"Sun Altar": { "how": "rise", "wide": 130.0, "hit": 0.6, "does": [["sunbeam", 0.3, 1.25]] },
	"Motherlode": { "how": "rise", "wide": 135.0, "hit": 0.62, "does": [["cracks", 0.35, 1.2], ["geyser", 0.6, 1.0]] },
	"White Silence": { "how": "loom", "soft": true, "wide": 200.0, "hit": 0.6, "does": [["front", 0.15, 0.95, "down"]] },
	"Open Shaft": { "how": "rise", "soft": true, "wide": 120.0, "hit": 0.5, "does": [["pit", 0.15, 1.25]] },
	"Sun Colossus": { "how": "rise", "soft": true, "wide": 185.0, "hit": 0.7, "eyes": [Vector2(0.545, 0.36)], "does": [["geyser", 0.7, 1.0]] },
	"Monsoon": { "how": "loom", "soft": true, "wide": 190.0, "hit": 0.5, "does": [["clouds", 0.0, 1.3]] },
	"Inferno": { "how": "loom", "soft": true, "wide": 210.0, "hit": 0.6, "does": [["front", 0.2, 1.05, "up"]] },
	"Caldera": { "how": "rise", "wide": 135.0, "hit": 0.75, "does": [["gather", 0.1, 0.65, "foes"], ["geyser", 0.7, 1.25]] },
	"Abyssal Harpoon": { "how": "fly", "wide": 110.0, "hit": 0.42, "does": [["rope", 0.15, 1.1]] },
	"Drowned Bastion": { "how": "rise", "wide": 145.0, "hit": 0.6, "does": [["dome", 0.45, 1.3]] },
	"The Old Barrow": { "how": "rise", "wide": 130.0, "hit": 0.6, "does": [["gather", 0.1, 1.0, "road"]] },
	"Mother Oak": { "how": "rise", "wide": 170.0, "hit": 0.6, "does": [["shade", 0.2, 1.3], ["links", 0.4, 1.2, "turrets"]] },
	"Strongroom": { "how": "rise", "wide": 125.0, "hit": 0.6, "does": [["links", 0.4, 1.25, "turrets"]] },
	"Leviathan Ballista": { "how": "rise", "wide": 125.0, "hit": 0.6, "does": [["volley", 0.45, 0.9]] },
	"Rootwork Mortar": { "how": "rise", "wide": 130.0, "hit": 0.75, "does": [["thorns", 0.4, 1.1]] },
	"The Drowned King": { "how": "rise", "wide": 180.0, "hit": 0.65, "eyes": [Vector2(0.435, 0.205), Vector2(0.535, 0.205)],
		"does": [["wave", 0.45, 1.25]] },
	"The Second Sun": { "how": "drop", "wide": 150.0, "hit": 0.5, "does": [["tethers", 0.3, 0.9], ["sunbeam", 0.45, 1.3]] },
	"The World Root": { "how": "rise", "wide": 165.0, "hit": 0.65, "does": [["roots", 0.3, 1.25, "turrets"]] },
}

var stage := Node2D.new()  ## the painted subjects, over the map
var shine := Node2D.new()  ## light in front of them
var list: Array[Dictionary] = []
var fell: Array[Vector2] = []  ## where a Warwolf just took turrets down
var scenes: EpicScenes


func _init(field: Field) -> void:
	super(field)
	scenes = EpicScenes.new(self)
	shine.material = CanvasItemMaterial.new()
	shine.material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	shine.draw.connect(_draw_shine)


func start() -> void:
	for x in list: _ends(x)
	list.clear()
	fell.clear()


## An epic card was played. What its blow did shows when it lands.
func land(ev: Dictionary) -> void:
	var its: Dictionary = LANDINGS[ev.name]
	var fast := AGAIN if ev.again else 1.0
	f.shots.strike(ev, its.hit / fast, true)
	var pad := int(ev.pad)
	var x := { "name": ev.name, "pad": pad, "at": f.pad_art(pad) if pad >= 0 else SKY, "t": 0.0, "fast": fast, "its": its, "hit": false,
		"paint": Drops.PAINTS.get(Cards.look(ev.name), Drops.STONE), "hue": Arms.ELEMENT.get(Cards.look(ev.name), Look.GOLD), "fell": fell.duplicate(),
		"seed": randi() }
	fell.clear()
	x.foe = _toughest()
	x.to = x.foe.get("at", x.at - Vector2(0, 32)) - Vector2(0, 8)
	if not Prefs.v.calm: x.figure = _figure(x)
	list.append(x)
	if list.size() > MOST: _ends(list.pop_front())
	Sound.play("riser")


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
		if not Prefs.v.calm: _moves(x)
		if x.t >= x.its.hit and not x.hit: _hits(x)
		if Prefs.v.calm: continue
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.throws(d[0], x, inverse_lerp(d[1], d[2], x.t), real * x.fast, d)
	for x in list: if x.t >= LIFE: _ends(x)
	list = list.filter(func(x): return x.t < LIFE)
	shine.queue_redraw()


static func _ends(x: Dictionary) -> void:
	if x.has("figure"): x.figure.queue_free()


## The enemy an Abyssal Harpoon goes for.
func _toughest() -> Dictionary:
	var best := {}
	for m in f.foes.seen.values(): if best.is_empty() or m.e.max > best.e.max: best = m
	return best


# ---------------- the painted subject ----------------
func _figure(x: Dictionary) -> Sprite2D:
	var n := Sprite2D.new()
	n.texture = Art.card(x.name)
	n.centered = false
	n.offset = -n.texture.get_size() * Vector2(0.5, TALL)
	var m := ShaderMaterial.new()
	m.shader = preload("res://play/epic_figure.gdshader")
	var its := Foil.subject(Art.slug(x.name))
	its.merge({ "art": n.texture, "hue": x.hue, "soft": x.its.get("soft", false) })
	for k in its: m.set_shader_parameter(k, its[k])
	n.material = m
	n.visible = false
	stage.add_child(n)
	return n


## The subject comes, stands, and burns away.
func _moves(x: Dictionary) -> void:
	var n: Sprite2D = x.figure
	n.visible = x.t > SLAM * 0.7
	var m: ShaderMaterial = n.material
	var come := clampf((x.t - SLAM * 0.7) / 0.42, 0.0, 1.0)
	var out := smoothstep(0.88, LIFE, x.t)
	var size: float = x.its.wide / n.texture.get_width()
	var at: Vector2 = x.at + Vector2(0, 10)
	at.x = clampf(at.x, x.its.wide * 0.42, Field.MAP.x - x.its.wide * 0.42)  # near an edge it steps in, so that all of it is seen
	at.y = maxf(at.y, x.its.wide * TALL)
	m.set_shader_parameter("gone", out)
	m.set_shader_parameter("heat", 1.4 * (1.0 - come) + 0.6 * exp(-absf(x.t - x.its.hit) * 12.0))
	match x.its.how:
		"rise":
			m.set_shader_parameter("sunk", pow(1.0 - come, 2.6))
			at.y += pow(1.0 - come, 2.6) * x.its.wide * TALL
		"drop":
			var down := clampf((x.t - SLAM * 0.7) / 0.26, 0.0, 1.0)
			at.y -= 190.0 * (1.0 - down * down)
			var give := 0.16 * exp(-9.0 * (x.t - 0.38)) * cos(24.0 * (x.t - 0.38)) if x.t > 0.38 else 0.0
			n.scale = Vector2(1.0 + give * 0.6, 1.0 - give) * size
			n.position = at
			return
		"loom":
			at = Vector2(130, 175 + x.its.wide * 0.45)
			size *= 0.9 + 0.16 * x.t
			m.set_shader_parameter("gone", maxf(out, 1.0 - come))
		"fly":
			var on := clampf((x.t - 0.12) / (x.its.hit - 0.12), 0.0, 1.0)
			var from := GATE
			n.rotation = (x.to - from).angle() - deg_to_rad(29.0)
			n.offset = -n.texture.get_size() * Vector2(0.84, 0.62)  # its tip
			at = from.lerp(x.to, on * on)
	n.position = at
	n.scale = Vector2.ONE * size


# ---------------- the blow ----------------
func _hits(x: Dictionary) -> void:
	x.hit = true
	var at: Vector2 = x.to if x.its.how == "fly" else x.at
	Sound.play({ "Water": "water-spell", "Fire": "fire-spell", "Earth": "earth-spell", "Frost": "frost-spell" }.get(Cards.look(x.name), "crash"))
	Prefs.buzz(50, 0.9)
	f.effects.shake(1.0 if x.fast == 1.0 else 0.6)
	f.effects.flash(at - Vector2(0, 14), 60.0, 0.4, x.hue)
	_shock(at, x.get("ring", Vector2(90, 58)), x.paint)
	if x.its.how == "drop": f.effects.puff(at, 26)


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
	for x in list:
		if Prefs.v.calm:
			_card(x, 1.0, 1.0 - smoothstep(0.7, LIFE, x.t))
			continue
		f.glow(x.at - Vector2(0, 30), 95.0, Color(x.hue, 0.26 * smoothstep(0.0, 0.3, x.t) * (1.0 - smoothstep(0.95, LIFE, x.t))))
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.draws(d[0], x, inverse_lerp(d[1], d[2], x.t), d)
		if x.t < SLAM + 0.1:
			_card(x, 1.0 + 2.2 * pow(1.0 - minf(1.0, x.t / SLAM), 2.0), minf(1.0, x.t / 0.05) * (1.0 - smoothstep(SLAM, SLAM + 0.1, x.t)))


## The card itself, on the pad it is played on.
func _card(x: Dictionary, k: float, seen: float) -> void:
	var box := Vector2(40, 36) * k
	var at := Rect2(x.at - Vector2(0, 14) - box * 0.5, box)
	f.glow(at.get_center(), 34.0 * k, Color(x.hue, 0.6 * seen))
	f.air.draw_rect(at.grow(1.6 * k), Color(Look.GOLD, seen))
	f.air.draw_texture_rect(Art.card(x.name), at, false, Color(1, 1, 1, seen))


func _draw_shine() -> void:
	if Prefs.v.calm: return
	for x in list:
		for d in x.its.does: if x.t >= d[1] and x.t < d[2]: scenes.lights(d[0], x, inverse_lerp(d[1], d[2], x.t), d)
		if not x.its.has("eyes"): continue
		var n: Sprite2D = x.figure
		var lit := smoothstep(0.55, 0.62, x.t) * (1.0 - smoothstep(0.95, 1.15, x.t))
		for e in x.its.eyes:
			var at: Vector2 = n.position + (n.offset + n.texture.get_size() * e) * n.scale
			f.glow(at, 9.0, Color(x.hue, lit), shine)
			f.glow(at, 3.0, Color(1, 1, 1, lit), shine)
