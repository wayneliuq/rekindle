extends "res://tests/kit_app.gd"
## What a battle has to look like on the screen: whatever moves is seen moving, a hit is seen when its shot lands, everyone looks where
## they walk and hit, and a finger opens, slides and sends what it should.


func go() -> void:
	await start()
	words()
	grounds()
	hall()
	heals_at_home()
	lifts()
	await evolves()
	firing()
	thrown()
	landing()
	await explodes()
	hero_turns()
	hero_rests()
	hero_throws()
	foes_turn()
	await winding()
	await crows()
	at_the_wall()
	picks_hero()
	await card_moves()
	await swipe()


## Every card's text fits on the card, at every rank.
func words() -> void:
	var s := siege()
	var least := 99
	var over := []
	for rank in [1.0, 2.0, 3.0]:
		var ranks := {}
		for name in Cards.CARD: ranks[name] = rank
		s.ranks = ranks
		for name in Cards.CARD:
			if Evo.is_form(name): continue  # never seen as a card
			var fit := CardFace.words_fit(Words.now_text(s, name), 900.0 / CardFace.WHOLE.x)
			least = mini(least, fit.size)
			if fit.has("over"): over.append(name)
	for name in Cards.CARD: if Words.epic_line(name):  # the line of the type, with what Epic means for this card in smaller letters
		var size := CardFace.means_size(Words.type_line(s, name), Words.epic_line(name))
		ok("%s: what Epic means fits behind the type (%d)" % [name, size], size >= 25.0)
	ok("every card's text fits on it (smallest letters %d) %s" % [least, over], over.is_empty() and least >= 25)


## Every map has a height picture that fits it, so what stands on a road is hidden by the bank in front of it.
func grounds() -> void:
	for realm in Cards.REALMS.size():
		play.s = siege({ "realm": float(realm) })
		play.field.start(play.s)
		var wrong := []
		var map: Dictionary = RealmMap.map_of(float(realm))
		for i in map.sites.size():
			var at: Vector2 = play.field.site_art(i)
			var on_road: bool = map.sites[i].on
			var low: float = play.field.ground(at)
			var tall := -99.0  # nothing on the map may stand where a turret does
			for off in [Vector2.ZERO, Vector2(9, 0), Vector2(-9, 0), Vector2(0, -5), Vector2(0, 5)]: tall = maxf(tall, play.field.ground(at + off))
			if at.y < Field.WALL - 10.0 and tall > 8.0: wrong.append([i, "tall", roundf(tall), at])
			if low >= -3.0 if on_road else low < -6.0: wrong.append([i, roundf(low)])
		ok("realm %d: the road is sunken and the grass is not, at every building place %s" % [realm + 1, wrong], wrong.is_empty())
	ok("the map hides what stands behind it", play.field.units.material is ShaderMaterial and play.field.under.material is ShaderMaterial)


## Whatever moves an enemy is seen as a motion: no picture ever jumps.
func thrown() -> void:
	var f: Field = play.field
	var was: Dictionary = f.s
	for by in [30.0, -20.0, 45.0]:
		var s := siege()
		s.wave = 5.0
		var foe: Dictionary = crowd(s, [{ "y": 35.0, "x": 0.5 }])[0]
		f.s = s
		f.foes.seen.clear()
		f.tick(0.05, 0.05)
		if by > 0.0: Hurt.apply(s, foe, "undertow", by / Num.N.undertowPer, 0.0)
		else: foe.y += by
		var most := 0.0
		var far := 0.0
		var at: Vector2 = f.foes.seen[foe.id].at
		var goal := f.foes.place_of(foe)
		var whole := at.distance_to(goal)
		for i in 60:
			f.tick(1.0 / 60.0, 1.0 / 60.0)
			var to: Vector2 = f.foes.seen[foe.id].at
			most = maxf(most, to.distance_to(at))
			far = maxf(far, f._off_road(to))
			at = to
		ok("an enemy moved by %d slides there (at most %.1f of %.0f a frame), along the road" % [by, most, whole],
			most < whole * 0.2 and far < 17.0 and at.distance_to(goal) < 0.5)
	f.s = was
	f.foes.seen.clear()


## The hall fills with what was earned, and with nothing else.
func hall() -> void:
	var d := Dynasty.new_dynasty()
	ok("a new player's hall is bare", Hall.names(d, 0.0).is_empty())
	var last := 0
	var grows := true
	for n in Hall.PILES:
		d.meta.research = { "Shard Press": n }
		var piles: int = Hall.names(d, 0.0).filter(func(x): return x.begins_with("manuscripts")).size()
		grows = grows and piles >= maxi(1, last)
		last = piles
	ok("finished research piles up", grows and last == 2)
	for x in Deeds.DEEDS: d.deeds[x.id] = float(x.tiers.size())
	d.bosses = [Lane.REALM_BOSS[1]]
	ok("a boss's crown hangs only in its own realm", Hall.names(d, 1.0).has("trophy-boss") and not Hall.names(d, 0.0).has("trophy-boss"))
	ok("every kind of deed but Fusion has a trophy", Deeds.GROUPS.all(func(g): return g == "Fusion" or Hall.names(d, 0.0).has("trophy-" + g.to_lower())))
	d.meta.realms = 3.0
	d.bosses = Lane.REALM_BOSS.duplicate()
	var h := Hall.new()
	root.add_child(h)
	h.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for realm in Cards.REALMS.size():
		var all := Hall.names(d, float(realm)) + ["papers"]
		for high in Hall.places().manuscripts: all.append_array(high)
		h.fill(d, float(realm))
		h.size = Vector2(1179, 2556)
		ok("realm %d has every picture, on the screen and above the menu" % (realm + 1), all.all(func(n):
			var r := h.place(n)
			return Art.tex("realm%d/hall/%s.webp" % [realm + 1,
				n]) != null and r.size.x > 20.0 and r.end.x > 40.0 and r.position.x < 1139.0 and r.position.y > 480.0 and r.end.y < 1640.0))
	ok("a trophy leads to the Chronicle", h.leads(h.place("trophy-siege").get_center()) == "book")
	h.queue_free()


## While a card is dragged, exactly what it would level up is lit.
func lifts() -> void:
	var was: Dictionary = play.s
	var s := siege()
	var a := put(s, "Water Cannon")
	var b := put(s, "Archer Loft")
	play.field.s = s
	play.field.aim = { "name": "Water Cannon", "pad": -1, "site": -1, "at": Vector2.ZERO }
	ok("a dragged card lights the turret it levels up, and no other", play.field.pads.ups() == [a] and play.field.pads.dim(b) != Color.WHITE)
	s.slots[a].lvl = 12.0
	ok("there is no highest level", play.field.pads.ups() == [a])
	play.field.aim = {}
	ok("nothing is lit without a card", play.field.pads.ups() == [] and play.field.pads.dim(b) == Color.WHITE)
	play.field.s = was


## The card that brings a turret to level 5 opens the choice of its form. "Later" leaves it on the map.
func evolves() -> void:
	var was: Dictionary = play.s
	var s := siege()
	s.sp.picks.clear()  # a spoil would be asked about after the form
	play.s = s
	play.field.s = s
	var pad := put(s, "Water Cannon")
	for n in int(Evo.at) - 2: give(s, "Water Cannon", pad)
	s.hand = [Fx.inst(s, "Water Cannon")]
	s.mana = 20.0
	play.sheet.close()
	play.drag.uid = s.hand[0].uid
	play.drag.drop(play.field.pad_px(pad))
	await process_frame
	var offers := func() -> Array: return play.sheet.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok("the copy that makes it level 5 opens the choice", play.sheet.visible and offers.call().has("Dreadnought") and offers.call().has("Abyssal Howitzer"))
	play.sheet.close()
	play._show_pad(pad)
	var b: Array = play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.text == "Evolve")
	ok("Later leaves it on the turret", b.size() == 1 and Evo.waiting(s) == [pad])
	if b: b[0].pressed.emit()
	ok("  and its button opens the choice again", offers.call().has("Dreadnought"))
	var stay: Array = play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.text == "Don't evolve")
	if stay: stay[0].pressed.emit()
	ok("Don't evolve closes the page and stops the asking", stay.size() == 1 and not play.sheet.visible and Evo.waiting(s).is_empty())
	play._show_pad(pad)
	b = play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.text == "Evolve")
	ok("  but its page can still evolve it", b.size() == 1)
	play._evolve(pad, 0)
	ok("a choice closes the page", not play.sheet.visible and s.slots[pad].card.name == "Dreadnought")
	play._show_pad(pad)
	var lines: Array = play.sheet.find_children("*", "RichTextLabel", true, false).map(func(r): return r.get_parsed_text())
	ok("its page tells the next level %s" % [lines],
		lines.any(func(t): return t.begins_with("Another Water Cannon for level 6: damage/second ")))
	give(s, "Tide Lens", pad)
	play._show_pad(pad)
	await wait(4)
	var piles: Array = play.sheet.find_children("*", "HFlowContainer", true, false)[0].get_children()
	var names := piles.map(func(x): return x.get_child(0).data.name)
	ok("its page shows the cards on it %s" % [names],
		names == ["Water Cannon", "Tide Lens"])
	await tap(piles[1])
	ok("  a tap opens the card over the page", play.tip.visible and play.sheet.visible)
	play.tip.close()
	ok("  and closing the card leaves the page", play.sheet.visible)
	play.sheet.close()
	play.s = was
	play.field.s = was


## Every turret and every form it takes shows that it fires: a shot large enough for a phone or a ring, a flash at the barrel, a motion.
func firing() -> void:
	var was: Dictionary = play.s
	var f: Field = play.field
	var dull := []
	var seen := 0
	for card in Cards.CARDS.filter(func(c): return c.type == "Turret" and Evo.forms(c.name)):
		for which in [-1, 0, 1]:
			var s := siege({ "realm": maxf(0.0, Cards.REALMS.find(card.collection)) })
			play.s = s
			f.s = s
			f.shots.list.clear()
			f.effects.marks.clear()
			f.pads.fired.clear()
			f.pads.kicks.clear()
			var pad := range(s.slots.size()).filter(func(i): return Lane.on_path(s, i))[2] as int
			for n in int(Evo.at): give(s, card.name, pad)
			if which >= 0: Evo.evolve(s, pad, which)
			s.hand = []
			call_wave(s)
			var shot := {}
			for n in 900:
				s.fx.clear()
				Siege.step(s, 0.05)
				var mine: Array = s.fx.filter(func(e): return e.e in ["shot", "lob"] and e.slot == float(pad))
				if mine:
					shot = mine[0]
					break
			var name: String = s.slots[pad].card.name if s.slots[pad] else card.name
			if shot.is_empty():
				dull.append(name + ": never fires")
				continue
			f.effects.marks.clear()
			f.eat(shot)
			seen += 1
			var x: Dictionary = f.shots.list[-1] if f.shots.list else {}
			var uid: float = s.slots[pad].uid
			if x.is_empty() or not f.pads.fired.has(uid): dull.append(name + ": no shot or no motion")
			elif x.kind in ["ring", "blade"]:
				if not f.effects.marks.any(func(m): return m.kind == "ring"): dull.append(name + ": no ring")
			else:
				var piece := Art.prop(Arms.SHOT[x.kind].get("art", ""))
				var wide: float = Art.tex(piece.file).get_width() / float(piece.cols) / piece.unit * Arms.size(x) * f.k if piece else 0.0
				if wide < 60.0: dull.append("%s: its shot is %d pixels" % [name, wide])
				if not f.effects.marks.any(func(m): return m.kind == "flash"): dull.append(name + ": no flash")
			if Art.turret(name).has("turn") and not f.pads.kicks.has(uid): dull.append(name + ": no recoil")
	ok("every turret and form shows that it fires (%d) %s" % [seen, dull], dull.is_empty() and seen > 90)
	f.shots.list.clear()
	f.effects.marks.clear()
	play.s = was
	f.s = was


## Nobody is hurt, changed or dead on the map before what did it is there: every turret and form, spell, Trap and hero.
func landing() -> void:
	var cases := []
	for card in Cards.CARDS:
		if card.type == "Turret": for which in ([-1, 0, 1] if Evo.forms(card.name) else [-1]): cases.append([card.name, which])
		elif card.type in ["Spell", "Trap"]: cases.append([card.name, -1])
	for id in Heroes.RANKS: cases.append([id, -2])
	var was: Dictionary = play.s
	var early := []
	var tally := { "hits": 0, "falls": 0, "waited": 0 }
	for case in cases: _land_case(case[0], case[1], early, tally)
	ok("nobody falls before the shot is there (%s) %s" % [tally, early.slice(0, 12)], early.is_empty() and tally.waited > 150)
	play.s = was
	play.field.start(was)


func _land_case(name: String, which: int, early: Array, tally: Dictionary) -> void:
	var f: Field = play.field
	var realm := 0.0 if which == -2 else maxf(0.0, Cards.REALMS.find(Cards.CARD[name].collection))
	var s := led(name, realm) if which == -2 else siege({ "realm": float(realm) })
	play.s = s
	var kind: String = "Hero" if which == -2 else Cards.CARD[name].type
	var pad := -1
	if kind in ["Turret", "Trap"]:
		pad = range(s.slots.size()).filter(func(i): return Lane.on_path(s, i))[0] as int
		for n in (int(Evo.at) if which >= 0 else 3 if kind == "Turret" else 1): give(s, name, pad)
		if which >= 0: Evo.evolve(s, pad, which)
		if s.back[pad] != null: Board.activate(s, s.back[pad], pad, "armed")
	if kind == "Hero": steps(s, 200)
	f.start(s)
	s.fx.clear()
	var y: float = Lane.pad_at(s, pad).y if pad >= 0 else s.hero.at + 8.0 if kind == "Hero" else 45.0
	var foes: Array = []
	for i in 6: foes.append({ "y": y + i * 1.5 + 2.0, "x": 0.4 + i * 0.04, "hp": 60.0 if i % 2 else 1e6, "max": 60.0 if i % 2 else 1e6,
		"path": s.hero.path if kind == "Hero" else 0.0 })
	foes = crowd(s, foes)
	s.fx.clear()
	s.hand = []
	f.tick(0.016, 0.016)
	if kind == "Spell":
		s.hand = [Fx.inst(s, name)]
		s.mana = 20.0
		var aim: Variant = null
		if Aim.spell_aim(s, name) != "map": aim = Lane.ep(s, foes[2])
		CardPlay.play(s, 0, -1.0, aim)
	var gone := {}
	var hurt := {}
	var lobs_ := false
	var hits := 0
	for frame in 260:
		if frame % 3 == 0: Siege.step(s)
		var straight := false
		for ev in s.fx:
			if ev.e in ["shot", "falcon", "burst"]: straight = true
			if ev.e == "lob": lobs_ = true
			if ev.e == "hit":
				tally.hits += 1
				hits += 1
				if ev.has("by"): hurt[ev.id] = true
				elif straight and kind == "Hero": early.append(name + ": a hit without its shot")
			if ev.e == "kill": gone[ev.id] = frame
			f.eat(ev)
		s.fx.clear()
		var before := f.shots.list.filter(func(x): return x.has("cargo") and not x.get("landed"))
		var stood: Array = f.foes.seen.keys()
		f.tick(1.0 / 60.0, 1.0 / 60.0)
		for id in gone.keys():
			if f.foes.seen.has(id):
				if frame - gone[id] > 50: early.append("%s: stands %d frames after death" % [name, frame - gone[id]])
				continue
			if not stood.has(id): early.append(name + ": gone before it was drawn dying")
			if hurt.has(id):
				if frame > gone[id]: tally.waited += 1
				if f.shots.list.any(func(x): return FieldShots.bound(x, id)): early.append(name + ": falls while a shot flies to it")
				# a shot that flies is at the enemy in the frame in which it falls
				for x in before:
					if x.id == id and x.get("landed") and x.has("p") and x.p.distance_to(x.to) > 1.0: early.append(name + ": its shot is still on the way")
			tally.falls += 1
			gone.erase(id)
	if hits and hurt.is_empty() and not lobs_ and name != "garrow" and (kind in ["Turret", "Hero"]
		or Fx.of(s, name).has("dmg" if kind == "Spell" else "spikes")): early.append(name + ": its hits wait for nothing")
	for e in foes:
		var m = f.foes.seen.get(e.id)
		if m and absf(m.owed) > 1e-3 and not f.shots.list.any(func(x): return FieldShots.bound(x, e.id)):
			early.append("%s: %.1f damage never shown" % [name, m.owed])


## Whoever is killed flies apart, with the number of the last blow, and that is over soon at every speed.
func explodes() -> void:
	var f: Field = play.field
	var was: Dictionary = f.s
	for faster in [1.0, 4.0]:
		var s := siege()
		var foes := crowd(s, [{ "y": 40.0, "x": 0.5 }, { "y": 50.0, "x": 0.5 }])
		f.start(s)
		f.running = true
		var foe: Dictionary = foes[0]
		for i in 1000:  # until its picture is loaded and it has been drawn
			f.tick(faster / 60.0, 1.0 / 60.0)
			if f.foes.seen.get(foe.id, {}).has("look"): break
			OS.delay_msec(5)
			await wait(1)
		s.fx.clear()
		Hurt.damage(s, foe, foe.max * 2.0)
		for ev in s.fx: f.eat(ev)
		s.fx.clear()
		f.tick(faster / 60.0, 1.0 / 60.0)
		ok("at x%d a killed enemy flies apart" % faster, f.bursts.list.size() == 1 and not f.bursts.list[0].parts.is_empty())
		ok("at x%d the last blow has its number" % faster, f.effects.marks.any(func(m): return m.kind == "num" and m.last))
		for i in 24: f.tick(faster / 60.0, 1.0 / 60.0)
		ok("at x%d that number can be read for 0.4 seconds" % faster, f.effects.marks.any(func(m): return m.kind == "num"))
		for i in 30: f.tick(faster / 60.0, 1.0 / 60.0)
		ok("at x%d nothing is left of it after 0.9 seconds" % faster, f.bursts.list.is_empty())
	f.start(was)


func slide(by: float) -> void:
	await drag(Vector2(600, 900), Vector2(600 + by, 920), 10)
	await wait(26)


func swipe() -> void:
	play.skip_lessons()
	play.castle.close()
	await wait(10)
	var among := ["Archer Loft", "Moat", "Undertow"]
	play._show_card("Archer Loft", -1.0, among)
	var fan: CardFan = play.sheet._fan
	for step in [["left", -330, 1], ["left", -330, 2], ["left at the last", -330, 2], ["right", 330, 1], ["too short", -60, 1], ["right", 330, 0]]:
		await slide(step[1])
		ok("slide %s: %s in front, with its page" % [step[0], among[step[2]]],
			play.sheet.visible and play.sheet._fan == fan and fan.front() == step[2] and fan.shown == step[2])
	var beside := fan.global_position + Vector2(fan.size.x * 0.5 + 540.0, 500.0)
	ok("the next card shows beside the front one", fan.card_at(beside) == 1)
	await tap(beside, 30)
	ok("a tap on the card beside brings it to the front", play.sheet.visible and fan.shown == 1)
	play.sheet.close()
	play._show_card("Moat", -1.0, ["Archer Loft", "Moat", "Moat", "Undertow"])
	await slide(-330)
	ok("a list with a card twice slides on", play.sheet._fan.shown == 2 and play.sheet._fan.many == 3)
	play.sheet.close()
	for uid in play.hand.cards.map(func(c): return c.uid):
		play._show_card(play.s.hand[play._index(uid)].name, uid, play.hand.cards.map(func(c): return c.uid))
		ok("a card of the hand opens among the hand", play.sheet._fan.many == play.hand.cards.size())
	play.sheet.close()
	castle.open("packs")  # the deck page has its own test, tests/decks.gd
	await wait(6)
	var all := []
	_buttons(castle, all)
	ok("packs: every card opens with its neighbours", all.size() > 0 and all.all(func(c): return c.get_bound_arguments_count() >= 2))


func _buttons(n: Node, out: Array) -> void:
	for sig in ["pressed", "tapped", "gui_input"]:
		if n.has_signal(sig):
			for c in n.get_signal_connection_list(sig): if c.callable.get_method() == "show_card": out.append(c.callable)
	for c in n.get_children(): _buttons(c, out)


## A worn-out hero is a light inside the fortress: nothing hurts them, they hurt nobody, and the bar over the gate only grows until they are back.
func heals_at_home() -> void:
	var field: Field = play.field
	for id in Heroes.POST:
		if id == "pell": continue  # never rests
		var s := led(id)
		field.start(s)
		var foes := crowd(s, [{ "y": 9.0, "x": 0.5 }, { "y": 10.0, "x": 0.5 }])
		steps(s, 2)
		s.hero.charges = []  # what lies on the road goes on without Garrow
		s.hero.hp = s.hero.max * 0.29
		Siege.step(s)
		field.tick(Num.N.tick, Num.N.tick)
		var health: Array = foes.map(func(e): return e.hp)
		var low: float = s.hero.hp
		var part := -1.0
		var good: bool = field.hero.wisp.home and not Heroes.here(s)
		var n := 0
		while Heroes.healing(s) and n < 600:
			var how := Heroes.healing(s)
			good = good and how.part >= part and how.left.ends_with("s") and s.hero.hp >= low
			part = how.part
			low = s.hero.hp
			for e in foes: e.y = maxf(e.y, 9.0)
			s.fort.hp = s.fort.max
			Siege.step(s)
			field.tick(Num.N.tick, Num.N.tick)
			n += 1
		ok("%s heals as a light, safe, in %.1fs" % [id, n * Num.N.tick], good and n * Num.N.tick < 12.0 and part > 0.9 and not field.hero.wisp.home)
		if s.slots.all(func(t): return t == null): ok("%s hurts nobody from there" % id, n > 0
			and range(foes.size()).all(func(i): return foes[i].hp == health[i]))
		s.hero.hp = 0.0
		Siege.step(s)
		var secs: float = Heroes.healing(s).secs
		ok("%s knocked out counts the seconds" % id, Heroes.healing(s).left == "%ds" % int(secs) and secs >= Num.N.roundS and not Heroes.here(s))
		s.t += secs - 1.0
		Flow.due(s)
		ok("%s is not back too soon" % id, not Heroes.here(s))
		s.roundAt -= 1.1
		s.t += 1.1
		for i in 4: if not Heroes.here(s): call_wave(s)
		ok("%s is back after %ds" % [id, int(secs)], Heroes.here(s) and Heroes.healing(s).is_empty())


## What the later heroes throw and send is seen on the map, on its way before it hurts, and comes from where they stand.
func hero_throws() -> void:
	var field: Field = play.field
	var throws := { "dace": ["glass", "card"], "linnet": ["flask"], "wren": ["falcon"], "odile": ["bolt"], "edda": [], "marl": [] }
	for want in throws:
		var kinds: Array = throws[want]
		var s := led(want)
		var pad := put(s, "Archer Loft")
		crowd(s, [{ "y": 95.0 }])
		steps(s, 300)
		field.start(s)
		crowd(s, [{ "y": s.hero.at + 9.0, "path": s.hero.path, "v": 0.0, "speed": 0.0 },
			{ "y": s.hero.at + 12.0, "path": s.hero.path, "v": 0.0, "speed": 0.0 }])
		s.slots[pad].hp = s.slots[pad].max * 0.5
		s.slots[pad].cd = 999.0
		var seen := {}
		var late := 0
		var moved := false
		for n in 400:
			steps(s, 1)
			if n == 20 and want == "dace":
				s.hand = [Fx.inst(s, "Firebolt")]
				CardPlay.salvage(s, 0)
			var told := false
			for ev in s.fx:
				if ev.e in ["shot", "falcon"]: told = true
				elif ev.e == "hit" and not told and s.fx.any(func(x): return x.e in ["shot", "falcon"]): late += 1
				field.eat(ev)
			s.fx.clear()
			for x in field.shots.list: seen[x.kind] = true
			if field.now - field.hero.state.hit < 0.1: moved = true
			field.tick(Num.N.tick, Num.N.tick)
		ok("%s: seen on the map: %s" % [want, seen.keys()], kinds.all(func(k): return seen.has(k)) and late == 0 and moved)
	field.start(led("tallow"))


## On the screen: a tap on the hero opens their panel, a tap on the road sends them, a tap beside it lets go.
## A hero looks where they walk, also up the road and through its bends, and at the enemy they hit; and doesn't slide while hitting.
func hero_turns() -> void:
	var field: Field = play.field
	var dt: float = Num.N.tick
	for realm in Cards.REALMS.size():
		for id in ["tallow", "brask", "pell"]:
			for path in RealmMap.map_of(realm).paths.size():
				var s := led(id, realm, 1)
				field.start(s)
				var seen := {}
				var wrong := []
				var way := []  # where the hero was
				var turn := func(n: int) -> void:
					for i in n:
						steps(s, 1)
						for ev in s.fx: field.eat(ev)
						s.fx.clear()
						field.tick(dt, dt)
						way.append(field.hero.state.at)
						if way.size() < 12: continue
						if way.size() > 12: way.pop_front()
						var went: Array = range(11).map(func(j): return way[j + 1] - way[j])
						if went.any(func(v): return v.length() < 3.0 * dt or v.angle_to(went[-1]) > 0.2) or field.now - field.hero.state.hit < 1.2: continue
						var by: Vector2 = went[-1]
						by.y /= sin(Field.TILT)
						var off: float = absf(angle_difference(atan2(-by.x, by.y), field.hero.state.row * PI / 4.0))
						seen[roundi(field.hero.state.row) % 8] = true
						if off > PI / 4.0: wrong.append("%.1f s: %d of 8 at %s" % [field.now, roundi(field.hero.state.row) % 8, by.round()])
				Heroes.send(s, path, Heroes.LIMIT)
				turn.call(200)
				Heroes.send(s, path, 5.0)
				turn.call(200)
				ok("%s, realm %d, road %d: looks where they walk (%s) %s" % [id, realm + 1, path + 1, seen.keys(), wrong.slice(0, 3)],
					wrong.size() < 2 and seen.size() >= 3 and [3, 4, 5].any(func(r): return seen.has(r)))
				for y in [30.0, 50.0]:  # one enemy further down, one further up
					Heroes.send(s, path, 40.0)
					turn.call(160)
					s.enemies.clear()
					var foe: Dictionary = crowd(s, [{ "y": y - (0.0 if id == "brask" else (y - 40.0) * 0.6), "path": float(path), "v": 0.0, "speed": 0.0 }])[0]
					var tries := 0
					var good := false
					while tries < 60 and not good:
						tries += 1
						turn.call(1)
						var off: float = field.hero.state.row + Field.angle(field.foes.seen[foe.id].at - field.hero.state.at) / (PI / 4.0)
						good = field.now - field.hero.state.hit < 0.4 and field.hero.state.foe == foe.id and absf(fposmod(off + 4.0, 8.0) - 4.0) < 0.5
					ok("%s, realm %d, road %d: looks at the enemy they hit" % [id, realm + 1, path + 1], good)
					s.enemies.clear()
	field.start(led("tallow"))


## Where nobody comes within reach, a hero stands still, looks up the road and breathes; also when enemies keep falling as soon as they
## come into sight, first on one road and then on the other.
func hero_rests() -> void:
	var field: Field = play.field
	var dt: float = Num.N.tick
	for realm in [0, 1]:
		for id in Heroes.POST:
			if id == "wren": continue  # the falcon reaches everyone
			var s := led(id, realm, 1)
			field.start(s)
			var one: Dictionary = crowd(s, [{ "y": 99.0 }])[0].duplicate(true)
			var turned := 0.0
			for i in 30:
				s.enemies = [one.merged({ "id": 200.0 + i, "path": float(i % RealmMap.map_of(float(realm)).paths.size()) }, true)]
				for n in 30:
					if n == 20: s.enemies.clear()
					var was: float = field.hero.state.row
					steps(s, 1)
					for ev in s.fx: field.eat(ev)
					s.fx.clear()
					field.tick(dt, dt)
					if i >= 10: turned += absf(fposmod(field.hero.state.row - was + 4.0, 8.0) - 4.0)
			var road := Road.of(realm)
			var up := Field.toward(road.at(int(Heroes.way(s)), Heroes.at(s) + 4.0) - road.at(int(Heroes.way(s)), Heroes.at(s)))
			var off := absf(fposmod(field.hero.state.row - up + 4.0, 8.0) - 4.0)
			ok("%s, realm %d: rests looking up the road (%.1f of 8 off, turned %.1f of 8)" % [id, realm + 1, off, turned],
				off < 0.3 and turned < 2.0 and field.hero.state.calm == 1.0)
	field.start(led("tallow"))


## Enemies turn a little at a time and look at the hero who stops them, also where the road runs sideways.
## What seems to strike the fortress does: an enemy comes to the wall in the moment it begins to hurt it, and one that is
## stopped before (by the hero, a turret or a hedge) is seen on the road, looking at what it hits.
func at_the_wall() -> void:
	var field: Field = play.field
	for realm in Cards.REALMS.size():
		for path in RealmMap.map_of(float(realm)).paths.size():
			var s := siege({ "realm": float(realm) })
			field.start(s)
			var foe: Dictionary = crowd(s, [{ "y": 45.0, "x": 0.5, "path": float(path), "swift": false, "ranged": false }])[0]
			var wrong := 0
			var least := INF
			var was: Vector2 = field.foes.place_of(foe)
			var hurt := 0
			for i in 400:
				steps(s, 1)  # it starts with a whole fortress
				field.tick(Num.N.tick, Num.N.tick)
				var at: Vector2 = field.foes.place_of(foe)
				if foe.y > 0.0: least = minf(least, at.distance_to(was))
				if s.fort.hp < s.fort.max:
					hurt += 1
					if not foe.dead or was.y < Field.WALL - 12.0: wrong += 1
				was = at
			ok("realm %d, road %d: an enemy hurts the fortress once, as it comes to the wall, and is gone" % [realm + 1, path + 1], wrong == 0 and hurt == 1)
			ok("and walks until it is there (at least %.2f a step)" % least, least > 0.3)
	var s := led("tallow")
	field.start(s)
	Heroes.send(s, 0.0, 3.0)
	s.hero.at = 3.0
	s.hero.path = 0.0
	s.hero.merge(Heroes.point(s, 0.0, 3.0), true)
	var foe: Dictionary = crowd(s, [{ "y": 9.0, "x": 0.5, "path": 0.0, "swift": false, "ranged": false }])[0]
	for i in 60:
		steps(s, 1)
		field.tick(Num.N.tick, Num.N.tick)
	ok("an enemy the hero stops stands before the wall (%.0f)" % field.foes.seen[foe.id].at.y,
		foe.blocked and s.fort.hp == s.fort.max and field.foes.seen[foe.id].at.y < Field.WALL - 5.0)
	s = siege()
	field.start(s)
	s.padIds[0] = 16.0  # the building place on the road nearest to the wall
	var pad := put(s, "Trebuchet")
	foe = crowd(s, [{ "y": 30.0, "x": 0.5, "path": 0.0, "armoured": true }])[0]  # one that stops to strike
	for i in 100:
		s.slots[pad].hp = s.slots[pad].max
		steps(s, 1)
		field.tick(Num.N.tick, Num.N.tick)
	var m: Dictionary = field.foes.seen[foe.id]
	ok("and one that hits a turret looks at the turret",
		pad == 0 and foe.get("tgt") == 0.0
		and absf(angle_difference(m.heading, clampf(Field.angle(field.pad_art(0) - m.at), -1.3, 1.3))) < 0.2
		and s.fort.hp == s.fort.max)
	field.start(led("tallow"))


func foes_turn() -> void:
	var piece := { "clips": { "w0": {}, "w1": {}, "w2": {}, "w-40": {}, "w-20": {}, "w20": {}, "w40": {}, "h": {}, "h-60": {} } }
	var seen := []
	for d in range(-70, 71):
		var c := Art.clip_toward(piece, "w", d, seen[-1] if seen else "")
		if not seen or seen[-1] != c: seen.append(c)
	ok("each picture of a turn comes in its order (%s)" % [seen], seen == ["w1", "w-40", "w-20", "w0", "w20", "w40", "w2"])
	ok("no flicker between two", Art.clip_toward(piece, "w", 31.0, "w20") == "w20" and Art.clip_toward(piece, "w", 29.0, "w40") == "w40")
	ok("the hit has its own", Art.clip_toward(piece, "h", -50.0) == "h-60" and Art.clip_toward(piece, "h", 50.0) == "h")
	var field: Field = play.field
	var s := led("tallow")
	field.start(s)
	var foe: Dictionary = crowd(s, [{ "y": 60.0, "path": 0.0 }])[0]
	var most := 0.0
	var was := 0.0
	for i in 400:
		steps(s, 1)
		field.tick(Num.N.tick, Num.N.tick)
		if not field.foes.seen.has(foe.id): continue
		var m: Dictionary = field.foes.seen[foe.id]
		if i > 20: most = maxf(most, absf(angle_difference(was, m.heading)))
		was = m.heading
	ok("an enemy never turns more than 20 degrees at once (%d)" % rad_to_deg(most), most < deg_to_rad(20.0))
	var m: Dictionary = field.foes.seen[foe.id]
	ok("it looks at the hero who stops it", not foe.blocked or absf(angle_difference(m.heading, Field.angle(field.hero.place() - m.at))) < 0.3)
	field.start(led("tallow"))


## A crow is drawn with its wings at every height: a shape that crosses itself is an error.
func crows() -> void:
	var on := Control.new()
	root.add_child(on)
	var drawn := [0]
	on.draw.connect(func():
		drawn[0] += 1
		for i in 6284: FieldPowers.crow(on, Vector2(200, 300), 7.0, i * 0.001))
	await wait(2)
	ok("a crow flaps without a fault", drawn[0] > 0)
	on.queue_free()


## What a boss gets ready for is drawn, each on its own layer: drawing on another one is an error.
func winding() -> void:
	var was: Dictionary = play.s
	var paused: bool = play.paused
	play.paused = true
	var seen := []
	for realm in Cards.REALMS.size():
		var s := siege({ "realm": float(realm) })
		put(s, "Water Cannon")
		play.s = s
		play.field.start(s)
		for b in Lane.BOSSES[realm].values().filter(func(x): return Bosses.turns(x.name)):
			var e := Waves._big(s, 0, b)
			e.merge({ "boss": b.name, "id": 9000.0 + seen.size(), "y": 50.0, "spawnAt": s.t, "mark": 0.0, "shore": 40.0, "side": -1.0, "prey": "hero" }, true)
			s.enemies = [e]
			for what in Bosses.does(e):
				e.wind = what
				e.windTo = s.t + 0.5
				play.field.tick(0.05, 0.05)
				await wait(2)
				if play.field.foes.seen.has(e.id): seen.append(what)
	ok("every power of a boss is drawn while it winds up (%d)" % seen.size(), seen.size() > 20)
	play.s = was
	play.field.start(was)
	play.paused = paused


## Whatever puts a card into the discard pile or the deck, the card is seen flying there, and is counted once it arrives.
func card_moves() -> void:
	var m: CardMoves = play.moves
	var calm: bool = Prefs.v.calm
	Prefs.v.calm = false
	play.start_siege()
	play.sheet.close()
	var s: Dictionary = play.s
	s.sp.picks.clear()
	open_pads(s)
	Flow.begin(s)
	s.still = true
	play.paused = true
	await process_frame
	await process_frame
	var ways := func() -> Dictionary:
		m.look(s)
		var out := {}
		for f in m._air: out[f.to] = out.get(f.to, 0) + f.many
		return out
	var land := func() -> void: m._process(9.0)
	land.call()
	ok("nothing flies while nothing moves", ways.call().is_empty())
	var hand_size: int = s.hand.size()
	CardPlay.salvage(s, 0)
	ok("a discarded card flies to the discard pile", ways.call() == { "pile": 1 })
	ok("the pile counts it once it is there", play.hud.coming.pile == 1)
	land.call()
	ok("and then does", play.hud.coming.pile == 0 and m._air.is_empty())
	m._send(play.s, -7.0, "Trebuchet", "hand", "foe:9", 0.0, 1)
	m._count()
	ok("a card a boss snatches flies to the boss, and no counter waits for it",
		m._air.size() == 1 and play.hud.coming.values().all(func(n): return n == 0))
	for f in m._air: f.node.queue_free()
	m._air.clear()
	while s.hand: CardPlay.salvage(s, 0)
	ok("a whole hand flies, card by card", ways.call() == { "pile": hand_size - 1 } and m._air.size() == hand_size - 1)
	land.call()
	m.start(s)
	var pad := put(s, "Water Cannon")
	ok("a card that builds a turret flies from its pad to the discard pile",
		ways.call() == { "pile": 1 } and m._air[0].from.distance_to(play.field.pad_px(pad)) < 100.0)
	land.call()
	give(s, "Water Cannon", pad)
	ok("  one that levels up a turret flies there too", ways.call() == { "pile": 1 })
	land.call()
	Board.clear_tower(s, float(pad))
	ok("  when the turret falls no card is left to fly", ways.call().is_empty())
	land.call()
	s.hand = [Fx.inst(s, "Undertow")]
	s.mana = 99.0
	m.start(s)
	m.put_down(s.hand[0].uid, Vector2(300, 900))
	CardPlay.play(s, 0, -1.0, { "x": 0.5, "y": 50.0 })
	ok("a spell flies from where it was cast", ways.call().get("pile") == 1 and m._air.any(func(f): return f.from == Vector2(300, 900)))
	land.call()
	s.sp.picks = [{ "label": "", "offers": [{ "t": "card", "name": "Undertow", "borrowed": false }] }]
	Spoils.take_pick(s, 0.0, 0.0)
	ok("a card won as a spoil flies to the deck", ways.call() == { "deck": 1 })
	land.call()
	s.discard.append_array(s.deck)
	s.deck = []
	s.hand = []
	s.shuffleWave = -1.0
	m.start(s)
	Piles.draw_one(s)
	ok("the used cards lie at the deck already, so nothing flies when they are shuffled in", ways.call().is_empty() and s.deck.size() > 0)
	land.call()
	s.discard = s.deck
	s.deck = []
	s.shuffleWave = -1.0
	m.start(s)
	var gone: float = s.hand[0].uid
	CardPlay.salvage(s, 0)
	Piles.draw_one(s)
	if s.hand[0].uid == gone:  # drawn again at once: it would just stay in the hand
		s.deck.append(s.hand.pop_back())
		s.hand.append(s.deck.pop_front())

	ok("a card discarded and reshuffled at once still flies to the pile, which no longer counts it", ways.call() == { "pile": 0 })
	land.call()
	s.hand = []
	m.start(s)
	play.refresh()
	var drawn: float = s.deck[-1].uid
	Piles.draw_one(s)
	play.refresh()
	var face: CardFace = play.hand.face(drawn)
	ok("a drawn card waits in the deck", not face.visible)
	play.hand._process(0.001)
	ok("and comes out of its sign", face.visible and (face.position + face.pivot_offset + play.hand.position).distance_to(play.hud.counter("deck")) < 30.0)
	s.discard = [Fx.inst(s, "Undertow")]
	m.start(s)
	s.hand.append(s.discard.pop_back())
	m.look(s)
	ok("a card brought back comes out of the discard pile", play.hand.dealt[s.hand[-1].uid].at.call() == play.hud.counter("pile"))
	s.ash = []
	s.hand = [Fx.inst(s, "Contraband")]
	m.start(s)
	m.put_down(s.hand[0].uid, Vector2(400, 1000))
	CardPlay.play(s, 0)
	ok("a card with one use burns where it was let go", ways.call().is_empty() and m._fires.size() == 1 and m._fires[0].from == Vector2(400, 1000))
	m._process(CardBurn.BURN * 0.5)
	ok("the sign of the spent cards counts the card once the ember is there", m._fires.size() == 1 and play.hud.coming.spent == 1)
	m._process(CardBurn.ALL)
	ok("and then does", m._fires.is_empty() and play.hud.coming.spent == 0)
	Prefs.v.calm = true
	s.hand = [Fx.inst(s, "Undertow"), Fx.inst(s, "Contraband")]
	m.start(s)
	CardPlay.salvage(s, 0)
	CardPlay.play(s, 0)
	ok("with less motion nothing flies or burns", ways.call().is_empty() and m._fires.is_empty())
	Prefs.v.calm = calm
	play.paused = false


func picks_hero() -> void:
	var s := led("tallow", 0.0, 3)
	play.s = s
	play.field.start(s)
	play.hud.s = s
	steps(s, 3)
	play._on_map(play.field.px(play.field.hero.place()))
	play.refresh()
	ok("a tap on the hero opens the panel in place of the hand", play.hero.visible and not play.hand.visible)
	play._on_map(play.field.px(Road.of(0.0).at(0, 40.0)))
	ok("a tap on the road sends the hero there", s.hero.has("order") and absf(s.hero.order.at - 40.0) < 1.5)
	play._on_map(play.field.px(Road.of(0.0).at(0, Lane.top(s, {}) - 4.0)))
	ok("no further than the limit", s.hero.order.at == Heroes.limit(s, 0.0))
	play.hero.freed.emit()
	ok("Roam lets the hero go", not s.hero.has("order"))
	for p in Words.hero("tallow").skills: play._explain_power(p.name)
	ok("a power explains itself", play.tip.visible)
	play.tip.close()
	play._on_map(play.field.px(Vector2(130, 160)))
	ok("a tap beside the road closes the panel", not play.hero.visible and play.hand.visible)
