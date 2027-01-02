class_name FieldEffects
extends FieldPart
## What events look and sound like on the map: rings, flashes, words, bursts of drops and dust, spells coming down.

const SPRUNG := 5  ## the picture of a Trap in which it strikes
const KEG := 23.0  ## the picture of Long Fuse in which its keg goes off

var marks: Array[Dictionary] = []  ## rings, words and puffs that fade
var _shake := 0.0
var _kegs: Array = []  ## where Long Fuses burn


func start() -> void:
	marks.clear()
	_kegs = s.matches.duplicate()


func shakes() -> bool:
	return _shake > 0.0


## How far the map is off its place while the ground shakes.
func quake(real: float) -> Vector2:
	_shake = maxf(0.0, _shake - real * 2.2)
	return Drops.about(1, 1) * _shake * _shake * 14.0


func tick(dt: float, real: float) -> void:
	for m in marks: m.t += dt if f.running and not m.kind in ["num", "word"] else real  # words are read at every speed
	marks = marks.filter(func(m): return m.t < m.life)
	if dt <= 0.0: return
	for r in s.rains:
		var at = r.get("at")
		var c := f.placed(at) if at is Dictionary else Vector2(130, 170)
		var reach := f.reach(J.nn(r.get("r"), 40.0))
		if Art.prop("spell:" + r.name).has("fps"): continue  # it has a picture of its own: draw()
		for i in Drops.many(360.0, dt):
			var p := c + Drops.about(1, 1).limit_length(1.0) * reach
			f.drops.drop(p + Vector2(14, -70), Vector2(-52, 260), 0.27, randf_range(0.9, 1.4), 0.0, 5.0)
	for l in s.lasting: for i in Drops.many(60.0, dt): _lingers(Drops.PAINTS.get(Cards.look(l.name), Drops.WATER))


## A spell that lasts leaves something in the air.
func _lingers(paint: int) -> void:
	var p := Field.LAND.position + Vector2(randf(), randf() * 0.92) * Field.LAND.size
	match paint:
		Drops.FIRE: f.drops.drop(p, Vector2(randf_range(-6, 6), randf_range(-34, -14)), randf_range(0.7, 1.4), randf_range(0.6, 1.2), 0.0, 1.0, paint)
		Drops.SNOW: f.drops.drop(p, Vector2(randf_range(-16, -4), randf_range(14, 30)), randf_range(1.2, 2.2), randf_range(0.6, 1.3), 0.0, 1.0, paint)
		Drops.EARTH: f.drops.drop(p, Vector2(randf_range(8, 20), randf_range(4, 14)), randf_range(0.8, 1.6), randf_range(0.7, 1.3), 0.0, 1.0, paint)
		_: f.drops.drop(p, Vector2(-22, 150), 0.3, randf_range(0.6, 1.0), 0.0, 4.0, paint)


# ---------------- what happened ----------------
func happen(ev: Dictionary) -> void:
	match ev.e:
		"shot": f.shots.shoot(ev, 0.0)
		"lob": f.shots.shoot(ev, ev.flight)
		"eshot": _shot_back(ev)
		"cast": f.shots.strike(ev, Arms.lands(ev.name))
		"burst":
			f.shots.strike(ev, SPRUNG / Field.FPS)
			f.pads.jump(int(ev.pad))
			var trap = s.back[ev.pad]
			if trap != null: f.pads.traps.get_or_add(trap.uid, { "on": true, "t": 0.0, "at": -9.0 }).at = f.now
		"epic": f.epics.land(ev)
		"quake": f.epics.quake(ev)
		"hit": f.foes.hurt(ev)
		"kill": _falls(ev)
		"spell": if Fx.target_kind(ev.name) == "none" and Aim.spell_aim(s, ev.name) == "map": _everywhere(ev.name)
		"aim": _comes_down(ev)
		"swell", "tide": if not f.epics.wave(): marks.append({ "kind": "swell", "t": 0.0, "life": 1.1 })
		"hero": _hero_does(ev)
		"falcon":
			f.hero.hits(ev.id)
			var to := f.foes.spot_of(ev) - Vector2(0, 8)
			f.shots.launch(ev, { "kind": "falcon", "from": f.hero.glove(), "to": to, "life": f.hero.flight(to), "arc": 16.0 })
		"ice", "thaw", "shatter", "crack", "resist": _ice(ev)
		"winch": if f.foes.seen.has(ev.id): marks.append({ "kind": "rope", "at": f.pad_art(int(ev.slot)) - Vector2(0, 20), "id": ev.id, "t": 0.0, "life": 0.7 })
		"blast": _blast(ev)
		"leap":
			var from := f.foes.spot_of({ "x": ev.x, "y": ev.y }) - Vector2(0, 8)
			var to := f.foes.spot_of({ "x": ev.x2, "y": ev.y2 }) - Vector2(0, 8)
			f.shots.launch(ev, { "kind": "ember" if ev.get("fire") else "water", "from": from, "to": to, "life": 0.16, "arc": 6.0 })
		"shield", "shieldbreak": _guard(f.pad_art(int(ev.pad)), ev.e == "shieldbreak")
		"shard":
			var from := f.foes.spot_of({ "x": ev.x, "y": ev.y }) - Vector2(0, 8)
			var to := f.foes.spot_of({ "x": ev.x2, "y": ev.y2, "id": ev.id }) - Vector2(0, 8)
			f.shots.launch(ev, { "kind": "glass", "from": from, "to": to, "life": 0.25, "arc": 8.0 })
		"flare":
			for i in 6:
				var at := f.foes.spot_of(ev) - Vector2(randf_range(-5, 5), 6)
				f.drops.drop(at, Vector2(randf_range(-12, 12), randf_range(-60, -30)), randf_range(0.3, 0.6), randf_range(2, 4), 0.0, 1.0, Drops.FIRE)
		"steam":
			var at := f.foes.spot_of(ev) - Vector2(0, 8)
			for i in 8: f.drops.cloud(at, Vector2(randf_range(-20, 20), randf_range(-40, -10)), 0.8, randf_range(5, 9), 12.0)
		"eaten", "drinks": _fed(ev)
		"lost", "down_pad", "evolve", "swap", "twin", "smith": _building(ev)
		"hedge":  # one of Nye's breaks
			for i in 22: _dust(f.placed(ev) + Vector2(randf_range(-16, 16), randf_range(-12, 2)), Vector2(randf_range(-26, 26), randf_range(-36, 0)),
				Vector2(0.5, 1.0), Vector2(4, 9))
			shake(0.3)
		"boss": shake(0.75)  # its first step
		"fell": puff(f.placed(ev), 14)
		"down": puff(f.foes.spot_of(ev), 4)
		"strolled": word(Vector2(130, 250), "%s will be back" % ev.name, Look.GOLD)
		"skip": word(Vector2(130, 70), "You start at %s" % Flow.clock(f.s.lived0), Look.GOLD)
		"pad": _pad(ev)
		"through": _through(ev)
		"tolls": Sound.play("discard")
		_: f.bosses.happen(ev)


## A turret gets a Shield, or loses the last of it.
func _guard(at: Vector2, broken: bool) -> void:
	if broken: flash(at - Vector2(0, 8), 18.0, 0.3, Look.SHIELD)
	if Prefs.v.calm: return
	if not broken: return ring(at, Vector2(24, 20), 0.45, Look.SHIELD)
	for i in 8: f.drops.drop(at - Vector2(0, 8) + Drops.about(8, 8), Vector2.from_angle(randf() * TAU) * randf_range(20, 50),
		randf_range(0.3, 0.5), randf_range(1.6, 2.8), 90.0, 1.0, Drops.SNOW)


## An enemy shoots at the wall or a turret.
func _shot_back(ev: Dictionary) -> void:
	var from := f.foes.spot_of(ev) - Vector2(0, 12)
	var to := f.placed({ "x": ev.x2, "y": maxf(ev.y2, 1.0) }) - Vector2(0, 10)
	f.shots.list.append({ "kind": ["harpoon", "slag", "stone", "bomb"][int(s.realm)], "from": from, "to": to, "t": 0.0, "life": 0.28, "id": -1.0,
		"lob": false, "big": false })


func _falls(ev: Dictionary) -> void:
	if not ev.boss: Sound.play("kill")
	var at := f.foes.spot_of(ev)
	var m = f.foes.seen.get(ev.id)
	if m: f.bursts.add(m)
	for i in (26 if ev.boss else 4):
		var a := randf() * TAU
		f.drops.cloud(at + Vector2(cos(a) * 3, -randf_range(2, 14)), Vector2(cos(a) * 22, sin(a) * 9 - 14), randf_range(0.4, 0.9),
			randf_range(3, 7) * (2.0 if ev.boss else 1.0), 10.0)
	if not ev.boss: return
	shake(1.0)
	Prefs.buzz(70, 1.0)
	if m: f.bosses.falls(m.e.boss, at, m.tall)
	f.boss_falls(at - Vector2(0, 14))


## A spell that was aimed at a place.
func _comes_down(ev: Dictionary) -> void:
	var at := f.placed(ev)
	var r := f.reach(ev.r)
	var here := func(x): return x.x == ev.x and x.y == ev.y
	var name: String = ev.get("name", "")
	var waits: bool = name == "Burn Line" or s.matches.any(here)  # these stay on the road, and are drawn with what stands there
	if not waits and _kegs.any(here): name = "Long Fuse"
	_kegs = s.matches.duplicate()
	ring(at, r, 0.6, Arms.ELEMENT.get(Cards.look(name), Field.AIM))
	if waits: return
	_burst(name, at, r)
	shake(0.35)


func _hero_does(ev: Dictionary) -> void:
	var at := f.hero.place()
	match ev.what:
		"sweep":
			f.hero.hits(ev.get("id", -1.0))
			f.shots.strike(ev, FieldHero.WIND_UP / Field.FPS)
			if s.heroId == "vesper": ring(at, f.reach(HeroFights.TOLL), 0.9, Color(Look.GOLD, 0.55))
		"cast":
			ring(at, Vector2(22, 14), 0.6, Look.GOLD)
			word(at - Vector2(0, 18), ev.name, Look.GOLD)
		"lay", "ice": f.hero.hits(ev.get("id", -1.0))
		"falls":
			f.hero.state.fell = f.now
			puff(at, 12)
			word(at - Vector2(0, 14), "%s falls" % Words.hero(s.heroId).name, Look.CORAL)
		"up":
			ring(at, Vector2(26, 17), 0.5, Look.GOLD)
			puff(at, 10)
		"mend":
			f.hero.state.hit = f.now
			puff(f.pad_art(ev.slot), 5)


func _ice(ev: Dictionary) -> void:
	var m = f.foes.seen.get(ev.get("id"))
	match ev.e:
		"ice": if m: _snow(m.at, 12)
		"thaw": if m: _snow(m.at - Vector2(0, 8), 8)
		"resist": if m and marks.filter(func(x): return x.get("text") == "Resists").size() < 3: word(m.at - Vector2(0, m.tall * 0.6), "Resists", Look.PAPER)
		"shatter":  # Halla's
			f.hero.state.hit = f.now
			_snow(f.foes.spot_of(ev) - Vector2(0, 8), 34)
			shake(0.2)
		"crack":  # the ice breaks on the one inside it, and on nobody else
			var at := f.foes.spot_of(ev) - Vector2(0, 8)
			_snow(at, 22)
			marks.append({ "kind": "crack", "at": at, "t": 0.0, "life": 0.35, "turn": randf() * TAU })
			Sound.play("frost-spell")


## A new pad: the ground opens up in its colour.
func _pad(ev: Dictionary) -> void:
	var at := f.pad_art(int(ev.pad))
	var color: Color = PadCard.LIGHT[ev.kind]
	flash(at, 24.0, 0.5, Color(color, 0.8))
	for r in [20.0, 34.0]: ring(at, Vector2(r, r * 0.68), 0.35 + r * 0.01, color)
	puff(at, 12)
	shake(0.25)
	Sound.play("build")


## An enemy got through the gate.
func _through(ev: Dictionary) -> void:
	var at := Road.of(s.realm).at(int(J.nn(ev.get("path"), 0.0)), 0.0) - Vector2(0, 6)
	flash(at, 26.0, 0.4, Color(Look.CORAL, 0.8))
	ring(at, Vector2(30, 20), 0.5, Look.CORAL)
	word(at - Vector2(0, 22), "-" + Look.short(ev.dmg), Look.CORAL)
	puff(at, 10)
	shake(0.9 if ev.get("boss") else 0.45)


## A Powder Store tells how far it reaches; one of Garrow's charges does not.
func _blast(ev: Dictionary) -> void:
	var piece := Art.prop("spell:Long Fuse")
	var r := f.reach(ev.get("r", HeroFights.BLAST))
	marks.append({ "kind": "spell", "piece": piece, "at": f.placed(ev), "t": KEG / float(piece.fps),
		"life": piece.frames / float(piece.fps), "k": _fit(piece, r) })
	Sound.play("fire-spell")
	shake(0.3 if ev.has("r") else 0.15)


## A building took a card, or your mana, for its bargain.
func _fed(ev: Dictionary) -> void:
	for i in s.slots.size():
		var on = J.nn(s.slots[i], s.back[i])
		if on == null or on.uid != ev.by: continue
		word(f.pad_art(i) - Vector2(0, 14), ev.name + " is gone" if ev.e == "eaten" else "-%s mana" % J.s(ev.n), Look.CORAL)
		flash(f.pad_art(i), 20.0, 0.5, Color(Look.CORAL, 0.7))


func _building(ev: Dictionary) -> void:
	match ev.e:
		"lost":
			var at := f.pad_art(ev.pad)
			for i in 24: _dust(at + Vector2(randf_range(-12, 12), randf_range(-24, 4)),
				Vector2(randf_range(-30, 30), randf_range(-40, 0)), Vector2(0.5, 1.1), Vector2(5, 11))
			word(at, ev.name + " is destroyed", Look.CORAL)
			shake(0.7)
		"down_pad":
			puff(f.pad_art(ev.pad), 18)
			f.epics.fell.append(f.pad_art(ev.pad))
		"evolve":
			var at := f.pad_art(ev.pad)
			ring(at, Vector2(28, 18), 0.8, Look.GOLD)
			flash(at - Vector2(0, 12), 30.0, 0.35, Look.GOLD)
			f.pads.landed(int(ev.pad))
			for i in 24: _dust(at + Vector2(randf_range(-10, 10), randf_range(-20, 2)), Vector2(randf_range(-18, 18), randf_range(-50, -15)), Vector2(0.6, 1.1),
				Vector2(4, 8))
			word(at, ev.name, Look.GOLD)
		"raised":
			var spot := f.pad_art(ev.pad)
			ring(spot, Vector2(28, 18), 0.8, Look.GOLD)
			flash(spot - Vector2(0, 12), 30.0, 0.35, Look.GOLD)
			f.pads.landed(int(ev.pad))
			word(spot, "+%s levels" % J.s(ev.n), Look.GOLD)
		"swap":
			f.pads.moves[int(ev.a)] = { "from": int(ev.b), "t": f.now }
			f.pads.moves[int(ev.b)] = { "from": int(ev.a), "t": f.now }
			for i in [ev.a, ev.b]: puff(f.pad_art(i), 10)
		"twin": f.pads.landed(int(ev.pad))
		"smith":
			var to := f.pad_art(int(ev.pad))
			var from: Vector2 = (f.loose - Vector2(f.left, f.top)) / f.k if f.loose != Vector2.INF else to - Vector2(0, 60)
			f.shots.list.append({ "kind": "card", "what": ev.name, "from": from, "to": to - Vector2(0, 12), "t": 0.0, "life": 0.45, "big": true, "lob": false,
				"arc": 30.0, "id": -1.0 })
			f.pads.landed(int(ev.pad))


## One cloud of dust; `life` and `size` are the least and the most.
func _dust(at: Vector2, v: Vector2, life: Vector2, size: Vector2) -> void:
	f.drops.cloud(at, v, randf_range(life.x, life.y), randf_range(size.x, size.y), 12.0)


## Chips of ice and a breath of snow.
func _snow(at: Vector2, n: int) -> void:
	for i in n:
		var a := randf() * TAU
		f.drops.drop(at + Vector2(randf_range(-6, 6), randf_range(-10, 4)), Vector2(cos(a) * 46, sin(a) * 26 - 30), randf_range(0.3, 0.6),
			randf_range(0.8, 2.0), 220.0, 1.6, Drops.SNOW)
	for i in ceili(n / 4.0): f.drops.cloud(at + Drops.about(8, 4), Vector2(randf_range(-14, 14), randf_range(-12, -2)), randf_range(0.5, 0.9),
		randf_range(5, 9), 10.0, Drops.SNOW)


func puff(at: Vector2, n: int) -> void:
	for i in n: f.drops.cloud(at + Vector2(randf_range(-9, 9), randf_range(-4, 2)), Vector2(randf_range(-22, 22), randf_range(-14, -2)),
		randf_range(0.4, 0.8), randf_range(4, 8), 10.0)


func word(at: Vector2, text: String, color: Color) -> void:
	marks.append({ "kind": "word", "at": at, "text": text, "c": color, "t": 0.0, "life": 1.7 })


## How strong a flash is drawn: Reduce motion leaves a quarter of it.
static func bright(n: float) -> float:
	return n * 0.25 if Prefs.v.calm else n


func shake(n: float) -> void:
	if Prefs.v.calm: return
	_shake = maxf(_shake, n)


## A spell's hit on a circle of ground.
func _burst(name: String, at: Vector2, r: Vector2) -> void:
	var element := Cards.look(name)
	Sound.play({ "Water": "water-spell", "Fire": "fire-spell", "Earth": "earth-spell", "Frost": "frost-spell" }.get(element, "spell"))
	var piece := Art.prop("spell:" + Arms.SPELL.get(name, name))
	if piece.has("fps"):
		if not s.rains.any(func(x): return x.name == name):
			marks.append({ "kind": "spell", "piece": piece, "at": at, "t": KEG / float(piece.fps) if name == "Long Fuse" else 0.0,
				"life": piece.frames / float(piece.fps), "k": _fit(piece, r) })
		return
	if piece: marks.append({ "kind": "spell", "piece": piece, "at": at, "t": 0.0, "life": piece.frames * 0.11 })
	var paint: int = Drops.PAINTS.get(element, Drops.WATER)
	for i in (90 if not piece else 34):
		var p := at + Drops.about(1, 1).limit_length(1.0) * r
		f.drops.drop(p + Vector2(0, -2), Vector2(randf_range(-12, 12), randf_range(-190, -70)), randf_range(0.4, 0.8), randf_range(0.9, 2.2), 360.0, 2.6, paint)
	for i in 14:
		var p := at + Drops.about(1, 1).limit_length(1.0) * r
		f.drops.cloud(p, Vector2(0, -12), randf_range(0.5, 0.9), randf_range(6, 12), 14.0, paint)


## A spell's picture is as wide as the circle it hits.
func _fit(piece: Dictionary, r: Vector2) -> float:
	return r.x * 2.0 / piece.wide if r else 1.0


## A spell on the whole map shows at the front of each group of enemies, four at most.
func _everywhere(name: String) -> void:
	if name == "Hedge Laying" or not Art.prop("spell:" + name): return  # the hedge itself grows with what stands on the road
	var spots: Array[Vector2] = []
	var all := Lane.live(s)
	all.sort_custom(func(a, b): return a.y < b.y)
	for e in all:
		var at := f.foes.place_of(e)
		if spots.size() < 4 and spots.all(func(q): return q.distance_to(at) > 48.0): spots.append(at)
	for at in spots: _burst(name, at, Vector2.ZERO)


func cast(c: CanvasItem, m: Dictionary) -> void:
	f.stand(c, m.piece, mini(int(m.piece.frames) - 1, int(m.t / m.life * m.piece.frames)), m.at, m.get("k", 1.0),
		Color(1, 1, 1, 0.85 * minf(1.0, 3.0 * (1.0 - m.t / m.life)) if m.get("low") else 1.0))


## The horn runs up the road to where the enemies come from.
func horn() -> void:
	if Prefs.v.calm: return
	var road := Road.of(s.realm)
	for i in 9: marks.append({ "kind": "ring", "at": road.at(0, 4.0 + i * 11.0), "r": Vector2(16, 10), "t": -0.05 * i, "life": 0.3, "c": Look.GOLD })


func ring(at: Vector2, r: Vector2, life: float, color: Color) -> void:
	marks.append({ "kind": "ring", "at": at, "r": r, "t": 0.0, "life": life, "c": color })


func flash(at: Vector2, r: float, life: float, color: Color) -> void:
	marks.append({ "kind": "flash", "at": at, "r": r, "t": 0.0, "life": life, "c": color })


# ---------------- drawing ----------------
func draw() -> void:
	for m in marks:
		var t: float = m.t / m.life
		if t < 0.0: continue
		match m.kind:
			"ring":
				var grows: bool = m.get("grows", false)
				f.oval(f.air, m.at, m.r * (t if grows else 0.55 + 0.45 * sqrt(t)), Color(m.c, 0.95 - 0.5 * t if grows else 0.9 * (1.0 - t)), 1.6)
			"flash":
				f.glow(m.at, m.r * (1.2 + t), Color(m.c, bright(0.9) * (1.0 - t)))
				f.glow(m.at, m.r * 0.6, Color(1, 1, 1, bright(1.0) * (1.0 - t)))
			"spell": if not m.piece.get("flat") and not m.get("low"): cast(f.air, m)
			"shackle": if f.foes.seen.has(m.id): f.bosses.shackle(f.foes.seen[m.id].at, t)
			"rope": if f.foes.seen.has(m.id): f.air.draw_line(m.at, f.foes.seen[m.id].at - Vector2(0, 8), Color(0.62, 0.5, 0.34, 1.0 - t * t), 1.2, true)
			"falcon": f.hero.draw_falcon(m.at.lerp(f.hero.glove(), t) - Vector2(0, sin(t * PI) * 22.0), f.hero.glove() - m.at)
			"crack":  # splinters of ice, straight out of the one it held
				for i in 7:
					var way := Vector2.from_angle(m.turn + i * TAU / 7.0) * Vector2(1.0, 0.72)
					f.air.draw_line(m.at + way * (4.0 + 15.0 * t), m.at + way * (9.0 + 17.0 * sqrt(t)), Color(0.86, 0.97, 1.0, 1.0 - t), 1.5, true)
			"swell":
				var y := Field.LAND.end.y - Field.LAND.size.y * t
				f.air.draw_rect(Rect2(Field.LAND.position.x, y, Field.LAND.size.x, 40), Color(0.44, 0.88, 0.77, 0.30 * (1.0 - t)))
				f.air.draw_line(Vector2(Field.LAND.position.x, y), Vector2(Field.LAND.end.x, y), Color(0.85, 1.0, 0.97, 0.7 * (1.0 - t)), 1.5)


## Spells that rain for a while.
func draw_rains() -> void:
	for r in s.rains:
		var piece := Art.prop("spell:" + r.name)
		if not piece.has("fps"): continue
		var at: Vector2 = f.placed(r.at) if r.get("at") is Dictionary else Vector2(130, 170)
		Art.draw_on(f.air, piece, int(f.now * Field.FPS) % int(piece.frames), at, _fit(piece, f.reach(r.r)) if r.get("r") else 1.5)


## Words and damage numbers, in screen pixels.
func draw_words() -> void:
	for m in marks:
		if m.kind != "num" and m.kind != "word": continue
		var t: float = m.t / m.life
		if m.kind == "word": f.text(f.px(m.at) - Vector2(0, 60.0 * t), m.text, 44, Color(m.c, 1.0 - t * t))
		else: _number(m, t)


## A damage number pops up, rises ever slower and fades. The one that killed is larger.
func _number(m: Dictionary, t: float) -> void:
	var k := 1.0 if Prefs.v.calm else 1.0 + 0.7 * exp(-m.t * 16.0) * cos(m.t * 24.0)
	if m.get("last"): k *= 1.35
	var at := f.px(m.at) - Vector2(0, 70.0 * (1.0 - pow(1.0 - t, 2.0)))
	var w := Look.bold.get_string_size(m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x
	var fade := 1.0 - smoothstep(0.6, 1.0, t)
	f.over.draw_set_transform(at, 0.0, Vector2(k, k))  # one size of letters, drawn larger: another size each frame would be slow
	f.over.draw_string_outline(Look.bold, Vector2(-w * 0.5, 0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 10, Color(0.02, 0.05, 0.08, fade))
	f.over.draw_string(Look.bold, Vector2(-w * 0.5, 0), m.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(m.c, fade))
	f.over.draw_set_transform(Vector2.ZERO)
