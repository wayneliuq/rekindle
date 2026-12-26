extends SceneTree
## Checks Burn: it builds while an enemy keeps burning, starts over once out, catches on the nearest enemy, and Stoke brings
## every fire to its hottest. The cards that had Scorch inflict Burn, and Burn lets Pierce through armour. A card that is cast for
## free from the hand does so once a wave, each on its own.
##   godot --headless --path game -s tests/burn.gd

var bad := 0


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func near(a: float, b: float, by := 0.02) -> bool: return absf(a - b) <= maxf(0.001, absf(b) * by)


## Enemies that stand still at these places on the road and cannot die.
func siege(places: Array, skills := {}) -> Dictionary:
	var s := Siege.new_siege({ "seed": 5.0, "level": 40.0, "startWave": 1.0, "deck": ["Fan the Flames", "Archer Loft"], "hero": false, "autoplay": false, "skills": skills,
		"realm": 0.0, "spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) })
	s.mult = 1.0
	s.mana = 99.0
	Siege.call_wave(s)
	while s.enemies.is_empty(): Siege.step(s, 0.05)
	var one: Dictionary = s.enemies[0]
	s.queue.clear()
	s.enemies.clear()
	for i in places.size():
		s.enemies.append(J.mix([one.duplicate(true), { "id": 100.0 + i, "hp": 1e12, "max": 1e12, "atk": 0.0, "x": 0.5, "y": places[i], "stay": places[i], "path": 0.0, "boss": null, "elite": null, "swift": false, "armoured": false, "ranged": false, "spawnAt": 0.0 }]))
	return s


func run(s: Dictionary, secs: float) -> void:
	for i in roundi(secs / 0.05):
		for e in s.enemies: e.y = e.stay
		Siege.step(s, 0.05)


## What Burn does to this enemy in the next half second, per second.
func dps(s: Dictionary, e: Dictionary) -> float:
	var hp: float = e.hp
	e.hp = 1e6  # small enough to see small hits
	run(s, 0.5)
	var hurt: float = 1e6 - e.hp
	e.hp = hp
	return hurt / 0.5


func burn(s: Dictionary, e: Dictionary, n := 2.0, secs := 999.0) -> void: Siege.apply(s, e, "burn", n, 1.0, secs)


func _init() -> void:
	J.boot()
	builds()
	catches()
	stokes()
	scorched()
	pierces()
	free_casts()
	recorded()
	print("burn: %d WRONG" % bad)
	quit(1 if bad else 0)


func builds() -> void:
	var s := siege([50.0])
	var e: Dictionary = s.enemies[0]
	var flat: float = Num.N.burnDps * 2.0
	burn(s, e)
	ok("a new fire is as strong as ever", near(dps(s, e), flat * 1.14, 0.03))  # the mean of its first half second
	run(s, 3.5)
	ok("after 4 seconds: 3 times", near(dps(s, e), flat * 3.14, 0.03))
	run(s, 4.0)
	ok("after 8 seconds: 5 times", near(dps(s, e), flat * 5.0))
	run(s, 20.0)
	ok("and never more", near(dps(s, e), flat * 5.0))
	e.st.burn = []
	run(s, 0.5)
	ok("no Burn, no heat", Fire.heat(s, e) == 1.0)
	burn(s, e)
	ok("a fire that went out starts over", near(dps(s, e), flat * 1.14, 0.03))
	run(s, 3.0)
	var was: float = Fire.heat(s, e)
	burn(s, e, 5.0)
	run(s, 0.05)
	ok("more Burn keeps the heat", Fire.heat(s, e) >= was)
	var again: Dictionary = JSON.parse_string(JSON.stringify({ "lit": e.lit, "litAt": e.litAt, "lights": e.lights }))
	ok("the heat is saved with the enemy", near(again.lit, e.lit))


func catches() -> void:
	var s := siege([50.0, 52.0, 54.0, 95.0])
	var e: Array = s.enemies
	burn(s, e[0], 3.0)
	run(s, 0.9)
	ok("nothing catches in the first second", Siege.stacks(s, e[1], "burn") == 0.0)
	run(s, 0.2)
	ok("then the nearest one burns with the same Burn", Siege.stacks(s, e[1], "burn") == 3.0 and Siege.stacks(s, e[2], "burn") == 0.0)
	ok("its fire starts small", Fire.heat(s, e[1]) < 1.2)
	run(s, 1.1)
	ok("then the next one", Siege.stacks(s, e[2], "burn") == 3.0)
	run(s, 12.0)
	ok("no fire adds to one that burns already", Siege.stacks(s, e[0], "burn") == 3.0)
	ok("one far away stays cold", Siege.stacks(s, e[3], "burn") == 0.0)
	s = siege([50.0, 52.0])
	Frost.freeze(s, s.enemies[1], 5.0, true)
	burn(s, s.enemies[0])
	run(s, 2.0)
	ok("fire does not melt a wall of ice by itself", Frost.frozen(s, s.enemies[1]))


func stokes() -> void:
	for card in ["Fan the Flames", "Stoke the Forge", "Stoker's Choice"]:
		var s := siege([50.0, 95.0])
		burn(s, s.enemies[0])
		run(s, 0.5)
		s.hand = [Siege.inst(s, card)]
		s.mana = 99.0
		ok("%s is played" % card, Siege.play(s, 0, null, null, { "mode": 0.0 }) if card == "Stoker's Choice" else Siege.play(s, 0))
		ok("%s: every fire at its hottest" % card, s.stoke > 0.0 and Fire.heat(s, s.enemies[0]) == 5.0)
		run(s, 0.1)
		ok("%s: and stays so" % card, Fire.heat(s, s.enemies[0]) == 5.0)
		ok("%s: lights nobody new" % card, Siege.stacks(s, s.enemies[1], "burn") == 0.0)


## The Burn these cards inflict is the Burn their texts promise.
func scorched() -> void:
	var s := siege([50.0])
	for name in Fire.NOW:
		for r in [1.0, 2.0, 3.0]:
			s.ranks = { name: r }
			var fx: Dictionary = Siege.fx_of(s, name)
			var on: Dictionary = Siege.card_hits(s, { "card": { "name": name, "pow": Siege.card_pow(s, name) }, "lvl": 1.0 }).on if fx.k == "fort" else fx.get("line", fx.get("on", {}))
			var says := RegEx.create_from_string("Burn (\\d+)").search(RankText.ranked_text(name, Cards.CARD[name].text, r))
			ok("%s, rank %d: Burn %s as written" % [name, r, on.get("burn")], says and float(says.get_string(1)) == on.get("burn") and not on.has("scorch"))
	for form in Evo.FORMS.values().reduce(func(a, b): return a + b, []):
		ok("%s has no Scorch" % form.name, not str(Cards.FX[form.name]).contains("scorch"))


func pierces() -> void:
	var s := siege([50.0])
	var e: Dictionary = s.enemies[0]
	ok("armour holds", not Fire.melts(s, e))
	burn(s, e)
	ok("fire strips armour", Fire.melts(s, e))


## Breakwater and Counterweight both answer in the same wave, each once.
func free_casts() -> void:
	var s := siege([20.0])
	s.hand = [Siege.inst(s, "Breakwater"), Siege.inst(s, "Counterweight"), Siege.inst(s, "Breakwater")]
	ok("one card answers", Siege.reflex(s, "walls"))
	ok("another card in the same wave too", Siege.reflex(s, "big"))
	ok("the same card not twice", not Siege.reflex(s, "walls"))
	s.wave += 1.0
	ok("but again next wave", Siege.reflex(s, "walls"))


func recorded() -> void:
	Siege.one_pace = true
	var s := siege([50.0, 52.0])
	burn(s, s.enemies[0])
	run(s, 5.0)
	ok("the recordings keep Scorch", Cards.ranked_fx("Scorchbolt").on == { "scorch": 1.0 })
	ok("the recordings keep the old Burn", Fire.heat(s, s.enemies[0]) == 1.0 and Siege.stacks(s, s.enemies[1], "burn") == 0.0)
	Siege.one_pace = false
