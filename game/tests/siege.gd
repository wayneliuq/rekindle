extends "res://tests/kit.gd"
## What a siege keeps right while it is played: what a wall gives is taken back whole, a number shown is the number played, a card
## keeps in a pile what is its own, and only a castle that fought is paid.


func go() -> void:
	quiet = true
	walls()


# ---------- walls ----------

## Every Trap that adds fortress health, and two fused ones.
func _walls() -> Array:
	return Cards.CARD.keys().filter(func(n): return Fx.of(siege(), n).get("wall")) + [Fusion.fusion_name("Spike Pit", "Stone Wall", "Welding Rig"), Fusion.fusion_name("Stone Wall", "Quarry Wall", "Welding Rig")]


## However strong a wall got while it stood, the fortress is as strong without it as it was before.
func walls() -> void:
	var known := {}
	for n in Cards.CARD: known[n] = 3.0
	var ways := {
		"left alone": func(_s: Dictionary, _i: int): pass,
		"grown": func(s: Dictionary, i: int): s.back[i].grow = s.back[i].get("grow", 0.0) + 9.0,
		"tempered": func(s: Dictionary, i: int): s.back[i].card.pow *= Spoils.TEMPER,
		"merged": func(s: Dictionary, i: int): give(s, s.back[i].card.name, i),
		"grown and merged": func(s: Dictionary, i: int):
			s.back[i].grow = 5.0
			give(s, s.back[i].card.name, i),
		"better studied": func(s: Dictionary, _i: int): Siege.study(s, {}, {}, known, {}) }
	for card in _walls():
		if Fusion.is_fused(card): Fusion.learn_fusion(siege(), card)
		for way in ways:
			var s := bench()
			var bare: float = s.fort.max
			var i := put(s, card)
			if not ok("%s can be built" % card, i >= 0): continue
			if not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], i, "armed")
			var gave: float = s.fort.max - bare
			ways[way].call(s, i)
			ok("%s, %s: the fortress has what its walls give" % [card, way], near(s.fort.max, bare + Board.walls(s), 0.0) and gave > 0.0)
			if "merged" in way:
				ok("%s, %s: it gives more than before, and both halves are level 2" % [card, way], s.fort.max > bare + gave
					and s.back[i].lvl == 2.0 and (s.back[i].get("also") == null or s.back[i].also.lvl == 2.0))
			Board.clear_fort(s, i)
			ok("%s, %s: gone, it leaves the fortress as it was (%d, now %d)" % [card, way, bare, s.fort.max], near(s.fort.max, bare, 0.0) and s.fort.hp <= s.fort.max)
	var s := bench()
	var at := put(s, "Spike Pit")
	s.hand = [J.mix([Fx.inst(s, "Spike Pit"), { "lv0": 3.0 }])]
	CardPlay.play(s, 0, at)
	ok("a card with levels of its own brings them to a Trap as to a turret", s.back[at].lvl == 4.0)
