class_name FieldWall
extends FieldPart
## The fortress wall feels what hits it: stones break off where the blow lands. When the castle falls, the gate shakes, its fires go
## out and embers rise.

const OFTEN := 0.3  ## seconds between two jolts at the least
const FOOT := 309.0  ## how far down the map stones break off
const FALL := 1.1  ## seconds in which the castle falls, before its page opens

var _had := 0.0  ## health and shield at the last look
var _calm := 0.0  ## seconds until the wall may jolt again
var _fell := -1.0  ## seconds since the castle fell; before that -1


func start() -> void:
	_had = s.fort.hp + s.fort.shield
	_fell = FALL if s.over else -1.0


## Runs on the clock on the wall.
func tick(real: float) -> void:
	_calm -= real
	var has: float = s.fort.hp + s.fort.shield
	if has < _had - 0.01 and _calm <= 0.0 and f.running: _hit((_had - has) / s.fort.max)
	_had = has
	if s.over and _fell < 0.0: _breaks()
	if _fell >= 0.0 and _fell < FALL: _burns(real)


func falls() -> bool:
	return _fell >= 0.0 and _fell < FALL


## Stones where the enemies at the wall stand; `part` is how much of its health the blow took.
func _hit(part: float) -> void:
	_calm = OFTEN
	var at := []
	for m in f.foes.seen.values(): if m.at.y > Field.WALL - Field.CROWD: at.append(m.at.x)
	if at.is_empty(): at.append(FieldHero.KEEP.x)
	for x in at.slice(0, 3):
		for i in 9: f.drops.drop(Vector2(x + randf_range(-5, 5), FOOT), Vector2(randf_range(-34, 34), randf_range(-70, -20)),
			randf_range(0.3, 0.55), randf_range(2.0, 4.2), 260.0, 1.0, Drops.STONE)
		f.drops.cloud(Vector2(x, FOOT), Vector2(randf_range(-6, 6), -8), 0.5, 8.0, 18.0, Drops.STONE)
	f.effects.shake(clampf(0.26 + part * 3.0, 0.0, 0.6))


func _breaks() -> void:
	_fell = 0.0
	f.effects.shake(1.0)
	f.effects.flash(FieldHero.KEEP - Vector2(0, 14), 34.0, 0.3, Drops.HUES[Drops.FIRE])
	for i in 40: f.drops.drop(FieldHero.KEEP + Vector2(randf_range(-40, 40), randf_range(-30, -10)),
		Vector2(randf_range(-60, 60), randf_range(-110, -20)), randf_range(0.5, 1.0), randf_range(2.4, 5.5), 240.0, 1.0, Drops.STONE)


func _burns(real: float) -> void:
	_fell += real
	for i in Drops.many(170.0, real): f.drops.drop(FieldHero.KEEP + Vector2(randf_range(-60, 60), randf_range(-24, 4)),
		Vector2(randf_range(-10, 10), randf_range(-90, -40)), randf_range(0.7, 1.3), randf_range(1.3, 2.8), 0.0, 1.0, Drops.FIRE)
	for i in Drops.many(24.0, real): f.drops.cloud(FieldHero.KEEP + Vector2(randf_range(-50, 50), randf_range(-26, -8)),
		Vector2(randf_range(-8, 8), -26), 1.1, 9.0, 16.0, Drops.FIRE)


## The dark over the gate once its fires are out.
func draw() -> void:
	if _fell < 0.0: return
	var dark := minf(1.0, _fell / FALL)
	for i in 4: f.oval(f.air, FieldHero.KEEP - Vector2(0, 8), Vector2(34, 26) * (1.0 - i * 0.2), Color(0.03, 0.03, 0.05, 0.3 * dark))
