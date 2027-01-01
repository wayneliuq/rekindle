class_name RankEdge
## The metal around a card, grander with every rank. A rank more is a line more in STEPS; past the last line the last one holds.

const SILVER := [Color("1d232b"), Color("7f8b9a"), Color("f1f6fb")]
const GOLD := [Color("3a2206"), Color("c98a22"), Color("ffeaa6")]
const WHITE_GOLD := [Color("4a2a10"), Color("e9b85c"), Color("fffbea")]
## metal: dark, middle, light; rails; corner, crest, foot, side: how large each ornament is; glow: how far light spreads
const STEPS: Array[Dictionary] = [
	{},
	{ "metal": SILVER, "rails": 1, "corner": 1.0 },
	{ "metal": GOLD, "rails": 2, "corner": 1.3, "crest": 1.0, "foot": 0.7, "glow": 10.0 },
	{ "metal": GOLD, "rails": 2, "corner": 1.5, "crest": 1.25, "foot": 0.9, "side": 0.85, "glow": 16.0, "jewel": Color("e0503a") },
	{ "metal": WHITE_GOLD, "rails": 3, "corner": 1.75, "crest": 1.65, "foot": 1.1, "side": 1.1, "wings": 1.0, "glow": 26.0, "jewel": Color("5fd0ff") },
]
const ARM := [Vector2(-8, -8), Vector2(15, -6), Vector2(21, -11), Vector2(27, -6), Vector2(48, -2), Vector2(27, 3), Vector2(13, 4), Vector2(9, 9)]
const CREST := [Vector2(-50, -1), Vector2(-30, -7), Vector2(-24, -13), Vector2(-17, -7), Vector2(-9, -12), Vector2(0, -25), Vector2(9, -12),
	Vector2(17, -7), Vector2(24, -13), Vector2(30, -7), Vector2(50, -1), Vector2(28, 4), Vector2(0, 7), Vector2(-28, 4)]
const WING := [Vector2(0, 0), Vector2(-16, -10), Vector2(-26, -34), Vector2(-5, -22), Vector2(2, -46), Vector2(12, -20), Vector2(30, -28), Vector2(18, -4)]


static func of(rank: int) -> Dictionary:
	return STEPS[clampi(rank - 1, 0, STEPS.size() - 1)]


## Light behind the card, drawn before it.
static func under(c: CanvasItem, r: Rect2, u: float, rank: int) -> void:
	var far: float = of(rank).get("glow", 0.0)
	for i in 6 if far else 0:
		c.draw_style_box(Look.flat(Color(1.0, 0.76, 0.3, 0.07), Color.TRANSPARENT, 0, int((18 + far * (i + 1) / 6.0) * u)), r.grow(far * (i + 1) / 6.0 * u))


static func over(c: CanvasItem, r: Rect2, u: float, rank: int, shade := Color.WHITE, round_ := 18.0) -> void:
	var step := of(rank)
	if not step: return
	var metal: Array = step.metal.map(func(x): return x * shade)
	var clear := Color(metal[1], 0.0)
	c.draw_style_box(Look.flat(clear, metal[0], maxi(1, int(8 * u)), int((round_ + 3) * u)), r.grow(3 * u))
	c.draw_style_box(Look.flat(clear, metal[1], maxi(1, int(5 * u)), int((round_ + 2) * u)), r.grow(1.5 * u))
	c.draw_style_box(Look.flat(clear, metal[2], maxi(1, int(1.6 * u)), int((round_ + 2) * u)), r.grow(1.5 * u))
	if step.rails > 1: c.draw_style_box(Look.flat(clear, Color(metal[2], 0.55), maxi(1, int(1.6 * u)), int((round_ - 5) * u)), r.grow(-7 * u))
	var arm := ARM.duplicate()
	for i in range(ARM.size() - 2, 0, -1): arm.append(Vector2(ARM[i].y, ARM[i].x))
	for to: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var at: Vector2 = r.get_center() - r.size * 0.5 * to + to * 3.0 * u
		if step.get("wings"): _plate(c, WING, Transform2D(0.0, to * u * 0.8 * step.wings, 0.0, at), metal, u)
		_plate(c, arm, Transform2D(0.0, to * u * step.corner, 0.0, at), metal, u)
		if step.get("jewel"): _jewel(c, at, 7 * u * step.corner, step.jewel * shade, metal)
	for it in [["crest", Vector2(0.5, 0), 0.0], ["foot", Vector2(0.5, 1), PI], ["side", Vector2(0, 0.5), -PI / 2], ["side", Vector2(1, 0.5), PI / 2]]:
		var big: float = step.get(it[0], 0.0)
		if not big: continue
		var at: Vector2 = r.position + r.size * it[1]
		_plate(c, CREST, Transform2D(it[2], Vector2.ONE * u * big, 0.0, at), metal, u)
		_jewel(c, at + Vector2(0, -7 * u * big).rotated(it[2]), 6.5 * u * big, step.get("jewel", metal[2]) * shade, metal)


static func _plate(c: CanvasItem, shape: Array, to: Transform2D, metal: Array, u: float) -> void:
	var line := to * PackedVector2Array(shape)
	var high := Vector2(line[0].y, line[0].y)
	for p in line: high = Vector2(minf(high.x, p.y), maxf(high.y, p.y))
	var colors := PackedColorArray()
	for p in line: colors.append(metal[2].lerp(metal[1], clampf((p.y - high.x) / maxf(1.0, high.y - high.x) * 1.5, 0.0, 1.0)))
	line.append(line[0])
	c.draw_polyline(line, metal[0], 5.0 * u, true)
	c.draw_polygon(line.slice(0, -1), colors)
	c.draw_polyline(line, Color(metal[2], 0.8), maxf(1.0, 1.1 * u), true)


static func _jewel(c: CanvasItem, at: Vector2, r: float, color: Color, metal: Array) -> void:
	var cut := [Vector2(0, -1.2), Vector2(1, 0), Vector2(0, 1.2), Vector2(-1, 0)]
	for it in [[1.45, metal[0]], [1.0, color]]: c.draw_colored_polygon(PackedVector2Array(cut.map(func(p): return at + p * r * it[0])), it[1])
	c.draw_colored_polygon(PackedVector2Array([Vector2(0, -1.2), Vector2(0, 0), Vector2(-1, 0)].map(func(p): return at + p * r)), color.lightened(0.5))
