class_name Fire
## Burn builds: the longer an enemy burns without a break, the harder. And Burn catches: every second a burning enemy also lights
## the nearest one near it that does not burn yet. Nothing here runs for the recordings of the web game (Siege.one_pace).

## How much harder Burn gets each second (a share of what it starts at), and after how many seconds it is at its hottest.
const BUILD := 0.5
const SECS := 8.0
## Seconds between two enemies an enemy lights, and how far away they can be, in map units.
const CATCH := 1.0
const REACH := 20.0
## What Burn that caught from another enemy counts as its source.
const CAUGHT := -41.0

## What the cards that inflicted Scorch in the web game do now, as patches for rank 1, 2 and 3 (each builds on the one before).
const NOW := {
	"Scorchbolt": [{ "on": { "burn": 1.0 } }, {}, { "on": { "burn": 2.0 } }],
	"Glass Obelisk": [{ "on": { "burn": 1.0 } }, {}, {}],
	"Fused Glass": [{ "on": { "burn": 1.0 } }, {}, { "on": { "burn": 2.0 } }],
	"Scorching Sun": [{ "on": { "burn": 2.0 } }, { "on": { "burn": 3.0 } }, { "arrive": { "on": { "burn": 3.0 }, "s": 15.0 } }],
	"Fire Trench": [{}, {}, { "plusOn": null, "moreBurn": 1.0 }],
	"Cinder Trap": [{ "trapBurn": 2.82 }, {}, {}],
	"Burn Line": [{ "line": { "burn": 4.0, "cinder": 1.0 } }, { "line": { "burn": 5.0, "cinder": 1.0 } }, {}],
}
static var cards := {}  ## name -> its effect at rank 1, 2 and 3, with those patches


static func boot() -> void:
	for name in NOW:
		var more := {}
		cards[name] = []
		for r in 3:
			more.merge(NOW[name][r], true)
			cards[name].append(J.mix([Cards.RANKED[name][r], more]))


## Fire strips armour: Pierce shots pass through an Armoured enemy that burns.
static func melts(s: Dictionary, e: Dictionary) -> bool:
	return Siege.stacks(s, e, "scorch") > 0.0 or (not Siege.one_pace and Siege.stacks(s, e, "burn") > 0.0)


## How many times stronger Burn is on this enemy now: 1 when lit, 5 after SECS seconds.
static func heat(s: Dictionary, e: Dictionary) -> float:
	if Siege.one_pace or Siege.stacks(s, e, "burn") <= 0.0: return 1.0
	return 1.0 + BUILD * minf(SECS, e.get("lit", 0.0))


## An enemy burns for another moment.
static func burns(s: Dictionary, e: Dictionary, dt: float) -> void:
	if Siege.one_pace: return
	if s.t - e.get("litAt", -9.0) > dt * 1.5:  # the fire was out in between
		e.lit = 0.0
		e.lights = 0.0
	e.litAt = s.t
	e.lit = minf(SECS, e.get("lit", 0.0) + dt)
	e.lights = e.get("lights", 0.0) + dt
	if e.lights >= CATCH:
		e.lights -= CATCH
		_catch(s, e)


## The nearest enemy that does not burn gets the same Burn. Ice is left alone: fire would open the wall.
static func _catch(s: Dictionary, e: Dictionary) -> void:
	var next = null
	var far := REACH
	for x in Siege.live(s):
		if Siege.stacks(s, x, "burn") > 0.0 or Frost.frozen(s, x): continue
		var d := Siege.dist(s, x, e)
		if d < far:
			far = d
			next = x
	if next != null: Siege.apply(s, next, "burn", Siege.stacks(s, e, "burn"), CAUGHT)


## Stoke: every fire on the road is at its hottest at once.
static func stoke(s: Dictionary) -> void:
	if Siege.one_pace: return
	for e in Siege.live(s):
		if Siege.stacks(s, e, "burn") <= 0.0: continue
		if s.t - e.get("litAt", -9.0) > Num.N.tick * 1.5: e.lights = 0.0
		e.lit = SECS
		e.litAt = s.t
		var p := Siege.ep(s, e)
		s.fx.append({ "e": "flare", "x": p.x, "y": p.y, "id": e.id })
