extends SceneTree
## Checks what a battle has to feel like: enemies walk at their own speeds and around each other, ranged ones stand to shoot,
## shots land where the enemy is, spoils wait for the whole wave, a card can be removed from anywhere, turrets that aim
## turn, and a swipe shows the next card. Replaces the save, so give it an empty data folder:
##   XDG_DATA_HOME=/tmp/rekindle godot --headless --path game --resolution 1179x2556 -s tests/battle.gd

## Turrets that shoot but have nothing that turns, and why.
const NO_AIM := {
	"Tide Bell": "rings outward", "Lock Keeper": "works all around", "Reef Turret": "corals on all sides", "The Great Fountain": "a round basin",
	"Brazier Tower": "a fire bowl", "Sunspire": "shines from its tip", "Bellows": "feeds its neighbours", "Glass Obelisk": "shines from its tip",
	"Bramble Post": "a living bush", "Thornback": "a living bush", "Bramble Seed": "a living plant", "Thistle Seed": "a living plant", "Oak Seed": "a living plant",
	"Scythe Wheel": "a flat wheel", "Elder Hedge": "a hedge", "Warden Oak": "a tree",
	"Assay Tower": "scales on a round tower", "Winding Engine": "a hoist, its hook goes down anywhere", "Donkey Engine": "a steam boiler" }
## Turrets that should turn and wait for their pictures. Take a name out when its sheet comes in; none may be added.
const WAITING: Array[String] = []

var bad := 0


func _initialize() -> void:
	change_scene_to_file("res://play/play.tscn")
	_run()


func ok(what: String, yes: bool) -> void:
	print("ok   " if yes else "WRONG ", what)
	if not yes: bad += 1


func siege(realm := 0.0, deck: Array = Cards.STARTER_DECK) -> Dictionary:
	var d := Dynasty.new_dynasty()
	d.sieges = 5.0
	var m: Dictionary = d.meta
	var s := Siege.new_siege({ "seed": 5.0, "level": 20.0, "startWave": 1.0, "deck": deck, "hero": false, "autoplay": false, "ranks": m.ranks, "skills": m.skills, "research": m.research,
		"realm": realm, "heroId": "tallow", "rebirths": 0.0, "bloodlines": m.bloodlines, "xpMult": 1.0, "eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })
	return s


## A battle with exactly these enemies, made from the ones the game itself sends.
func with_foes(s: Dictionary, changes: Array) -> Array:
	Siege.call_wave(s)
	while s.enemies.is_empty(): Siege.step(s)
	var one: Dictionary = s.enemies[0]
	s.queue.clear()
	s.enemies.clear()
	s.sp.won = []
	s.sp.picks = []  # a strong player skips waves and gets their spoils
	for i in changes.size(): s.enemies.append(J.mix([one.duplicate(true), { "id": 100.0 + i, "hp": 1e9, "max": 1e9, "atk": 1.0, "wasY": changes[i].y }, changes[i]]))
	return s.enemies


func put(s: Dictionary, card: String) -> int:
	for i in s.slots.size():
		if s.slots[i] != null or s.back[i] != null: continue
		s.hand = [J.mix([s.deck[0], { "name": card, "uid": J.post(s, "uid", 1.0) + 9000.0 }])]
		s.mana = 99.0
		if Siege.play(s, 0, float(i)): return i
	return -1


func _run() -> void:
	J.boot()
	for i in 6: await process_frame
	speeds()
	around()
	ranged()
	lobs()
	spoils()
	remove()
	study()
	words()
	tempered()
	turning()
	grounds()
	ahead()
	hall()
	heroes()
	bought_heroes()
	later_heroes()
	hero_cards()
	hero_kits()
	lifts()
	await evolves()
	road_bar()
	firing()
	thrown()
	landing()
	hero_turns()
	hero_throws()
	foes_turn()
	at_the_wall()
	picks_hero()
	await card_moves()
	await swipe()
	print("battle: %d WRONG" % bad)
	quit(1 if bad else 0)


func speeds() -> void:
	for realm in ["vae", "vul", "thm"]:
		var kinds := Siege.GAIT.keys().filter(func(k): return k.begins_with(realm)).map(func(k): return Siege.GAIT[k])
		ok("%s: no two kinds of enemy walk at one speed" % realm, kinds.size() == J.set_of(kinds).size())
	for r in 3:
		for kind in Art.FOES[r]: ok("%s has its own speed" % Art.FOES[r][kind], Siege.GAIT.has("%s:%s" % [Ledger.REALM_IDS[r], kind]))


func around() -> void:
	var s := siege()
	var e := with_foes(s, [{ "y": 50.0, "x": 0.5}, { "y": 60.0, "x": 0.5 }, { "y": 64.0, "x": 0.5 }])
	var aside := [9.0, 9.0]
	for i in 600:
		Siege.apply(s, e[0], "stun", 1.0, -20.0)
		Siege.step(s)
		for k in 2: if absf(e[k + 1].y - e[0].y) < 1.0: aside[k] = minf(aside[k], absf(e[k + 1].x - e[0].x))
	ok("an enemy that stands holds up nobody", e[1].y < 45.0 and e[2].y < 45.0 and e[0].y > 45.0)
	ok("they walk around it, not through it", aside.min() > 0.2 and aside.max() < 2.0)


func ranged() -> void:
	var s := siege()
	var at := put(s, "Archer Loft")
	var foe := { "y": 70.0, "x": 0.5, "ranged": true, "swift": false, "armoured": false }
	var e: Dictionary = with_foes(s, [foe])[0]
	var shots := 0
	var walked := 0.0
	for i in 1200:
		var was: float = e.y
		s.slots[at].hp = 1e9
		e.hp -= 1.0
		Siege.step(s)
		if s.fx.any(func(f): return f.e == "eshot"):
			shots += 1
			walked += was - e.y
		s.fx.clear()
		if shots > 5: break
	ok("a ranged enemy shoots turrets and does not walk while it does (%d shots, %.2f walked)" % [shots, walked], shots > 5 and walked == 0.0)
	# a turret that never falls and never hits back must not hold a wave forever
	var t0: float = s.t
	e.atk = 0.0
	while e.y > Num.N.rangedWallY and s.t - t0 < 400.0:
		s.slots[at].hp = 1e9
		s.slots[at].cd = 1e9
		Siege.step(s)
		s.fx.clear()
		if s.slots[at] == null: break
	ok("and it still comes on when nothing hits it (%d s)" % (s.t - t0), e.y <= Num.N.rangedWallY)


func lobs() -> void:
	for card in ["Catapult", "Trebuchet"]:
		var s := siege()
		if put(s, card) < 0: ok("%s can be placed" % card, false); continue
		var e := with_foes(s, [{ "y": 75.0, "x": 0.5, "swift": true, "id": 100.0 }])
		var landed := 0
		var off := 0.0
		var same := true
		for i in 2400:
			for ev in s.fx: if ev.e == "lob": same = same and s.lobs.any(func(l): return l.r == ev.r and l.x == ev.x and l.y == ev.y)
			s.fx.clear()
			var due: Array = s.lobs.filter(func(l): return l.at <= s.t + Num.N.tick)
			Siege.step(s)
			for l in due:
				landed += 1
				off = maxf(off, RealmMap.gap(Siege.ep(s, e[0]), l, Num.N.laneWidth))
			if e[0].y <= 2.0: break
		ok("%s: %d shots land on a Swift enemy that walks (at most %.1f off)" % [card, landed, off], landed > 0 and off < Num.N.splash * 0.6)
		ok("%s: the zone shown is the zone hit" % card, same)


func spoils() -> void:
	var s := siege()
	var e := with_foes(s, [{ "y": 60.0, "carry": true, "hp": 1.0 }, { "y": 90.0 }])
	Siege.damage(s, e[0], 100.0, 1.0)
	Siege.step(s)
	ok("a spoil waits while its wave lives", e[0].dead and s.sp.picks.is_empty())
	e[1].hp = 1.0
	Siege.damage(s, e[1], 100.0, 1.0)
	Siege.step(s)
	ok("and opens when the wave is cleared", s.sp.picks.size() == 1)


func remove() -> void:
	var s := siege()
	var at := put(s, "Archer Loft")
	s.hand = [s.deck.pop_back()]
	s.discard = [s.deck.pop_back()]
	for p in Spoils.places(s):
		ok("cards to remove: %s" % p[0], p[1].size() > 0)
		var uid: float = p[1][0].uid
		s.sp.picks = [{ "from": "boss", "label": "", "offers": [{ "t": "burn", "name": "" }], "at": s.t }]
		ok("  one leaves at once", Spoils.take_pick(s, 0.0, 0.0, { "uid": uid }) and not Spoils.find_card(s, uid))
	ok("  a turret on the map goes with its card", s.slots[at] == null)


## Every card's text fits on the card, at every rank.
func words() -> void:
	var s := siege()
	var least := 99
	var over := []
	for rank in [1.0, 2.0, 3.0]:
		for name in Cards.CARD: s.ranks[name] = rank
		for name in Cards.CARD:
			if Evo.is_form(name): continue  # never seen as a card
			var fit := CardFace.words_fit(Words.now_text(s, name), 900.0 / CardFace.WHOLE.x)
			least = mini(least, fit.size)
			if fit.has("over"): over.append(name)
	ok("every card's text fits on it (smallest letters %d) %s" % [least, over], over.is_empty() and least >= 25)


## No spoil is offered that would do nothing.
func tempered() -> void:
	var s := siege(0.0, ["Wellspring", "Tidal Volley", "Archer Loft"])
	ok("Temper is offered only where a number grows", Words.tempers(s, "Wellspring").is_empty() and not Words.tempers(s, "Tidal Volley").is_empty() and not Words.tempers(s, "Archer Loft").is_empty())
	for i in 60:
		var o = Spoils.roll_temper_burn(s)
		if o and o.name == "Wellspring": ok("Wellspring is never tempered", false)
	ok("a relic for the hero waits until there is one", not Spoils.works(s, "lamp") and Spoils.works(s, "coin"))
	var plain := Spoils.HEIRLOOMS.filter(func(h): return Art.spoil("relic", h.id) == Art.icon("spoils")) + Spoils.FLASKS.filter(func(f): return Art.spoil("flask", f.id) == Art.icon("flask"))
	ok("every relic and flask has its own picture %s" % [plain.map(func(x): return x.id)], plain.is_empty())
	s.sp.tempered = ["Tidal Volley"]
	var on := Words.tempers(s, "Tidal Volley")
	ok("looking at Temper changes nothing", s.sp.tempered == ["Tidal Volley"] and not on.is_empty())


## Skills, research and ranks count in the siege that is being fought, as if it had begun with them, and only once.
func study() -> void:
	var s := siege()
	var at := put(s, "Archer Loft")
	put(s, "Stone Wall")
	s.mana = 2.0
	s.fort.hp = s.fort["max"] * 0.5
	var before: Dictionary = s.duplicate(true)
	var rs := {}
	for p in Meta.PROJECTS: rs[p.name] = 3.0
	var sk := { "Deep Coffers": 1.0, "Wide Walls": 1.0, "Kindled Start": 1.0, "Wellspring": 1.0, "Iron Discipline": 1.0, "Firm Foundations": 1.0 }
	Siege.study(s, sk, rs, { "Archer Loft": 3.0 }, {})
	var fresh := Siege.new_siege({ "seed": 5.0, "level": 20.0, "startWave": 1.0, "deck": Cards.STARTER_DECK, "hero": false, "autoplay": false, "ranks": { "Archer Loft": 3.0 }, "skills": sk, "research": rs, "realm": 0.0,
		"heroId": "tallow", "rebirths": 0.0, "bloodlines": [], "xpMult": 1.0, "eff": s.effBase })
	ok("learning in a siege gives what a new siege has", J.json(s.eff) == J.json(fresh.eff) and s.manaMax == fresh.manaMax and s.padPicks == fresh.padPicks)
	ok("  and the same fortress", absf(s.fort["max"] - Siege._walls(s) - fresh.fort["max"]) <= 1.0 and s.fort.hp > before.fort.hp)
	ok("  a standing turret gets stronger", s.slots[at]["max"] > before.slots[at]["max"])
	ok("  mana and a turret come at once", s.mana >= s.manaMax + 3.0 and s.slots.filter(func(t): return t != null).size() == 2)
	s.mana = 0.0
	Siege.open_pad(s, Siege.candidates(s)[0])
	Siege.study(s, {}, {}, {}, {})
	ok("a reset takes it back", s.manaMax == before.manaMax and absf(s.fort["max"] - before.fort["max"]) <= 1.0 and s.padPicks == 0.0)
	Siege.study(s, sk, rs, {}, {})
	ok("and learning it again gives nothing twice", s.mana == 0.0 and s.padPicks == 0.0 and s.slots.filter(func(t): return t != null).size() == 2)
	ok("a siege saved in between keeps it", J.json(Siege.load_siege(Siege.save_siege(s)).eff) == J.json(s.eff))


func turning() -> void:
	var gone := []
	for kind in Art.man:
		for name in Art.man[kind]:
			var piece: Dictionary = Art.man[kind][name]
			for c in [piece] + piece.get("clips", {}).values() + (piece.get("turn", {}).values() if kind == "props" else []):
				if not ResourceLoader.exists(Art.ROOT + c.file): gone.append(c.file)
	ok("every picture named in a manifest is there %s" % [gone], gone.is_empty())
	var fine := { "cols": 12.0, "rows": 16.0, "turn": { "between": true } }
	var steps_ := []
	for i in 32: steps_.append(FieldPads.turned(fine, i / 4.0, 0))
	ok("at rest a turret has 32 directions, in their order", range(16).all(func(i): return steps_[i * 2] == i * 12 and steps_[i * 2 + 1] == 16 * 12 + i) and FieldPads.turned(fine, 7.99, 0) == 0)
	ok("and shoots in 16", FieldPads.turned(fine, 1.5, 2) == 3 * 12 + 2 and FieldPads.turned(fine, 7.9, 2) == 2)
	for t in Art.man.turrets:
		var turns: bool = Art.turret(t).has("turn")
		if NO_AIM.has(t): continue
		if WAITING.has(t): ok("%s waits for its turning pictures (once they are in, take it off the list)" % t, not turns)
		else: ok("%s turns to its target" % t, turns)
	for i in 8: ok("a turret faces the way it shoots (%d)" % i, is_equal_approx(Field.facing(Vector2(0, 1).rotated(i * PI / 4.0)), i))


## Every map has a height picture that fits it, so what stands on a road is hidden by the bank in front of it.
func grounds() -> void:
	var play := current_scene
	for realm in Cards.REALMS.size():
		play.s = siege(realm)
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
			if on_road != (low < -3.0): wrong.append([i, roundf(low)])
		ok("realm %d: the road is sunken and the grass is not, at every building place %s" % [realm + 1, wrong], wrong.is_empty())
	ok("the map hides what stands behind it", play.field.units.material is ShaderMaterial and play.field.under.material is ShaderMaterial)


## The skip a new castle may start with.
func ahead() -> void:
	var d := Dynasty.new_dynasty()
	ok("the first castle has nothing to skip", Dynasty.ahead_wave(d) == 1.0)
	d.realmBest = [40.0]
	d.lastFall = { "0": { "wave": 40.0, "level": d.level } }
	var to := Dynasty.ahead_wave(d)
	ok("a new castle may skip to wave %d after one that fell at 40" % to, to > 5.0 and to <= 30.0 and fmod(to, 10.0) != 0.0)
	d.level += 5.0
	ok("more levels skip further, but never past the best wave", Dynasty.ahead_wave(d) >= to and Dynasty.ahead_wave(d) < 40.0)
	var s := siege()
	s.sp.picks.clear()
	s.hand = s.hand.slice(0, 4)
	var mana: float = s.mana
	var due: float = s.sp.eliteDue
	ok("the skip works before the first wave", Siege.skip_ahead(s, 24.0) and s.wave == 23.0 and s.mana > mana)
	ok("and only then", not Siege.skip_ahead(s, 30.0))
	ok("no row of spoils waits, only the relics and a card (tests/imbue.gd)", not s.sp.has("owed") and s.sp.picks.is_empty() and Imbue.waiting(s).cards.size() == 3)
	ok("the next spoil of a wave is as far away as after fighting there", s.sp.eliteDue > due)
	ok("it pays no XP or Sparks by itself", s.xp == 0.0 and s.embers == 0.0)
	Imbue.auto(s)
	put(s, "Ballista")
	ok("a card played while building is replaced by a new one", s.hand.size() == 1)
	var paid := 0.0
	for i in 20: paid += Siege.pay_ahead(s).xp
	ok("cleared waves pay for the skipped ones, once", paid > 0.0 and Siege.pay_ahead(s).xp == 0.0)
	d = Dynasty.new_dynasty()
	s = siege()
	ok("a castle that never fought pays no Shards", Dynasty.end_siege(d, s, 5.0).shards == 0.0)


## Whatever moves an enemy is seen as a motion: no picture ever jumps.
func thrown() -> void:
	var f: Field = current_scene.field
	var was: Dictionary = f.s
	for by in [30.0, -20.0, 45.0]:
		var s := siege()
		s.wave = 5.0
		var foe: Dictionary = with_foes(s, [{ "y": 35.0, "x": 0.5 }])[0]
		f.s = s
		f.foes.seen.clear()
		f.tick(0.05, 0.05)
		if by > 0.0: Siege.apply(s, foe, "undertow", by / Num.N.undertowPer, 0.0)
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
		ok("an enemy moved by %d slides there (at most %.1f of %.0f a frame), along the road" % [by, most, whole], most < whole * 0.2 and far < 17.0 and at.distance_to(goal) < 0.5)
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
	d.bosses = [Siege.REALM_BOSS[1]]
	ok("a boss's crown hangs only in its own realm", Hall.names(d, 1.0).has("trophy-boss") and not Hall.names(d, 0.0).has("trophy-boss"))
	ok("every kind of deed has a trophy", Deeds.GROUPS.all(func(g): return Hall.names(d, 0.0).has("trophy-" + g.to_lower())))
	d.meta.realms = 3.0
	d.bosses = Siege.REALM_BOSS.duplicate()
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
			return Art.tex("realm%d/hall/%s.webp" % [realm + 1, n]) != null and r.size.x > 20.0 and r.end.x > 40.0 and r.position.x < 1139.0 and r.position.y > 480.0 and r.end.y < 1640.0))
	ok("a trophy leads to the Chronicle", h.leads(h.place("trophy-siege").get_center()) == "book")
	h.queue_free()


## While a card is dragged, exactly what it would level up is lit.
func lifts() -> void:
	var play: Control = current_scene
	var was: Dictionary = play.s
	var s := siege()
	var a := put(s, "Spray Tower")
	var b := put(s, "Archer Loft")
	play.field.s = s
	play.field.aim = { "name": "Spray Tower", "pad": -1, "site": -1, "at": Vector2.ZERO }
	ok("a dragged card lights the turret it levels up, and no other", play.field.pads.ups() == [a] and play.field.pads.dim(b) != Color.WHITE)
	s.slots[a].lvl = 12.0
	ok("there is no highest level", play.field.pads.ups() == [a])
	play.field.aim = {}
	ok("nothing is lit without a card", play.field.pads.ups() == [] and play.field.pads.dim(b) == Color.WHITE)
	play.field.s = was


## The card that brings a turret to level 3 opens the choice of its form. "Later" leaves it on the map.
func evolves() -> void:
	var play: Control = current_scene
	var was: Dictionary = play.s
	var s := siege()
	s.sp.picks.clear()  # a spoil would be asked about after the form
	play.s = s
	play.field.s = s
	var pad := put(s, "Spray Tower")
	put_on(s, "Spray Tower", pad)
	s.hand = [Siege.inst(s, "Spray Tower")]
	s.mana = 20.0
	play.sheet.close()
	play.drag.uid = s.hand[0].uid
	play.drag.drop(play.field.pad_px(pad))
	await process_frame
	var offers := func() -> Array: return play.sheet.find_children("*", "Label", true, false).map(func(l): return l.text)
	ok("the third copy opens the choice", play.sheet.visible and offers.call().has("Maelstrom") and offers.call().has("Kraken's Grasp"))
	play.sheet.close()
	play._show_pad(pad)
	var b: Array = play.sheet.find_children("*", "Button", true, false).filter(func(x): return x.text == "Evolve")
	ok("Later leaves it on the turret", b.size() == 1 and Evo.waiting(s) == [pad])
	if b: b[0].pressed.emit()
	ok("  and its button opens the choice again", offers.call().has("Maelstrom"))
	play._evolve(pad, 0)
	ok("a choice closes the page", not play.sheet.visible and s.slots[pad].card.name == "Maelstrom")
	play._show_pad(pad)
	ok("its page tells the next level", play.sheet.find_children("*", "RichTextLabel", true, false).any(func(r): return r.get_parsed_text() == "Play another Spray Tower here for level 4."))
	put_on(s, "Tide Lens", pad)
	play._show_pad(pad)
	for i in 4: await process_frame
	var piles: Array = play.sheet.find_children("*", "HFlowContainer", true, false)[0].get_children()
	var names := piles.map(func(x): return x.get_child(0).data.name)
	ok("its page shows the cards on it %s" % [names], names == ["Spray Tower", "Tide Lens"] and piles[0].find_children("*", "Label", true, false).any(func(l): return l.text == "×3"))
	var middle: Vector2 = piles[1].get_global_rect().get_center()
	press(middle, true)
	press(middle, false)
	for i in 4: await process_frame
	ok("  a tap opens the card over the page", play.tip.visible and play.sheet.visible)
	play.tip.close()
	ok("  and closing the card leaves the page", play.sheet.visible)
	play.sheet.close()
	play.s = was
	play.field.s = was


## The bar by the wave number: empty at a call, fuller with each fallen enemy, never back but at the next call, full on a clear road.
func road_bar() -> void:
	var play: Control = current_scene
	var was: Dictionary = play.s
	for realm in Cards.REALMS.size():
		var s := siege(realm)
		play.s = s
		ok("realm %d: nothing done before the first wave" % (realm + 1), Siege.road_done(s) == 0.0 and not play._call_view().early)
		s.hand = []
		Siege.call_wave(s)
		s.hand = []
		ok("  a called wave starts empty", is_zero_approx(Siege.road_done(s)))
		ok("  and the button tells that enemies are left", play._call_view().early)
		var half: int = s.queue.size() / 2
		for i in half: s.queue.pop_back()
		var one := Siege.road_done(s)
		ok("  half the enemies gone, half full (%.2f)" % one, absf(one - 0.5) < 0.2)
		Siege.call_wave(s)
		ok("  a second wave joins the count", s.road.size() == 2 and Siege.road_done(s) < one and Siege.road_done(s) > 0.0)
		s.queue.clear()
		ok("  a clear road is full", Siege.road_done(s) == 1.0 and not play._call_view().early)
		s.hand = []
		Siege.call_wave(s)
		ok("  the next wave starts over", s.road.size() == 1 and is_zero_approx(Siege.road_done(s)))
	play.s = was


## Every turret and every form it takes shows that it fires: a shot large enough for a phone or a ring, a flash at the barrel, a motion.
func firing() -> void:
	var play: Control = current_scene
	var was: Dictionary = play.s
	var f: Field = play.field
	var dull := []
	var seen := 0
	for card in Cards.CARDS.filter(func(c): return c.type == "Turret" and Evo.forms(c.name)):
		for which in [-1, 0, 1]:
			var s := siege(maxf(0.0, Cards.REALMS.find(card.collection)))
			play.s = s
			f.s = s
			f.shots.list.clear()
			f.effects.marks.clear()
			f.pads.fired.clear()
			f.pads.kicks.clear()
			var pad := range(s.slots.size()).filter(func(i): return Siege.on_path(s, i))[2] as int
			for n in 3: put_on(s, card.name, pad)
			if which >= 0: Evo.evolve(s, pad, which)
			s.hand = []
			Siege.call_wave(s)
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
	var was: Dictionary = current_scene.s
	var early := []
	var tally := { "hits": 0, "falls": 0, "waited": 0 }
	for case in cases: _land_case(case[0], case[1], early, tally)
	ok("nobody falls before the shot is there (%s) %s" % [tally, early.slice(0, 12)], early.is_empty() and tally.waited > 200)
	current_scene.s = was
	current_scene.field.start(was)


func _land_case(name: String, which: int, early: Array, tally: Dictionary) -> void:
	var f: Field = current_scene.field
	var realm := 0.0 if which == -2 else maxf(0.0, Cards.REALMS.find(Cards.CARD[name].collection))
	var s := led(name, realm) if which == -2 else siege(realm)
	current_scene.s = s
	var kind: String = "Hero" if which == -2 else Cards.CARD[name].type
	var pad := -1
	if kind in ["Turret", "Trap"]:
		pad = range(s.slots.size()).filter(func(i): return Siege.on_path(s, i))[0] as int
		for n in (3 if kind == "Turret" else 1): put_on(s, name, pad)
		if which >= 0: Evo.evolve(s, pad, which)
		if s.back[pad] != null: Siege.activate(s, s.back[pad], pad, "armed")
	if kind == "Hero": steps(s, 200)
	f.start(s)
	s.fx.clear()
	var y: float = Siege.pad_at(s, pad).y if pad >= 0 else s.hero.at + 8.0 if kind == "Hero" else 45.0
	var foes: Array = []
	for i in 6: foes.append({ "y": y + i * 1.5 + 2.0, "x": 0.4 + i * 0.04, "hp": 60.0 if i % 2 else 1e6, "max": 60.0 if i % 2 else 1e6, "path": s.hero.path if kind == "Hero" else 0.0 })
	foes = with_foes(s, foes)
	s.fx.clear()
	s.hand = []
	f.tick(0.016, 0.016)
	if kind == "Spell":
		s.hand = [Siege.inst(s, name)]
		s.mana = 20.0
		Siege.play(s, 0, -1.0, Siege.ep(s, foes[2]) if Siege.spell_aim(name) != "map" else null)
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
	if hits and hurt.is_empty() and not lobs_ and name != "garrow" and (kind in ["Turret", "Hero"] or Siege.fx_of(s, name).has("dmg" if kind == "Spell" else "spikes")): early.append(name + ": its hits wait for nothing")
	for e in foes:
		var m = f.foes.seen.get(e.id)
		if m and absf(m.owed) > 1e-3 and not f.shots.list.any(func(x): return FieldShots.bound(x, e.id)): early.append("%s: %.1f damage never shown" % [name, m.owed])


func put_on(s: Dictionary, card: String, pad: int) -> void:
	s.hand = [Siege.inst(s, card)]
	s.mana = 20.0
	Siege.play(s, 0, float(pad))


func press(p: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = p
	e.global_position = p
	root.push_input(e, true)


func drag(from: Vector2, by: Vector2) -> void:
	press(from, true)
	for i in 10:
		await process_frame
		var e := InputEventMouseMotion.new()
		e.position = from + by * (i + 1) / 10.0
		e.global_position = e.position
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
	press(from + by, false)
	for i in 30: await process_frame


func swipe() -> void:
	var play: Control = current_scene
	play.skip_lessons()
	play.castle.close()
	for i in 10: await process_frame
	var seen := []
	var among := ["Archer Loft", "Moat", "Ebb"]
	play._show_card("Archer Loft", -1.0, among)
	var fan: CardFan = play.sheet._fan
	for step in [["left", -330, 1], ["left", -330, 2], ["left at the last", -330, 2], ["right", 330, 1], ["too short", -60, 1], ["right", 330, 0]]:
		await drag(Vector2(600, 900), Vector2(step[1], 20))
		ok("slide %s: %s in front, with its page" % [step[0], among[step[2]]], play.sheet.visible and play.sheet._fan == fan and fan.front() == step[2] and fan.shown == step[2])
	var beside := fan.global_position + Vector2(fan.size.x * 0.5 + 540.0, 500.0)
	ok("the next card shows beside the front one", fan.card_at(beside) == 1)
	await drag(beside, Vector2.ZERO)
	ok("a tap on the card beside brings it to the front", play.sheet.visible and fan.shown == 1)
	play.sheet.close()
	play._show_card("Moat", -1.0, ["Archer Loft", "Moat", "Moat", "Ebb"])
	await drag(Vector2(600, 900), Vector2(-330, 20))
	ok("a list with a card twice slides on", play.sheet._fan.shown == 2 and play.sheet._fan.many == 3)
	play.sheet.close()
	for uid in play.hand.cards.map(func(c): return c.uid):
		play._show_card(play.s.hand[play._index(uid)].name, uid, play.hand.cards.map(func(c): return c.uid))
		ok("a card of the hand opens among the hand", play.sheet._fan.many == play.hand.cards.size())
	play.sheet.close()
	for page in ["packs"]:  # the deck page has its own test, tests/decks.gd
		play.castle.open()
		play.castle.go(page)
		for i in 6: await process_frame
		var all := []
		_buttons(play.castle, all)
		ok("%s: every card opens with its neighbours" % page, all.size() > 0 and all.all(func(c): return c.get_bound_arguments_count() >= 2))


func _buttons(n: Node, out: Array) -> void:
	for sig in ["pressed", "tapped", "gui_input"]:
		if n.has_signal(sig):
			for c in n.get_signal_connection_list(sig): if c.callable.get_method() == "show_card": out.append(c.callable)
	for c in n.get_children(): _buttons(c, out)


## A worn-out hero is a light inside the fortress: nothing hurts them, they hurt nobody, and the bar over the gate only grows until they are back.
func heals_at_home() -> void:
	var field: Field = current_scene.field
	for id in Heroes.POST:
		if id == "pell": continue  # never rests
		var s := led(id)
		field.start(s)
		var foes := with_foes(s, [{ "y": 9.0, "x": 0.5 }, { "y": 10.0, "x": 0.5 }])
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
		if s.slots.all(func(t): return t == null): ok("%s hurts nobody from there" % id, range(foes.size()).all(func(i): return foes[i].hp == health[i] or n == 0))
		s.hero.hp = 0.0
		Siege.step(s)
		var waves := int(s.hero.out)
		ok("%s knocked out counts waves" % id, Heroes.healing(s).left == ("Next wave" if waves == 1 else "%d waves" % waves) and not Heroes.here(s))
		for i in waves: Siege.call_wave(s)
		ok("%s is back after %d" % [id, waves], Heroes.here(s) and Heroes.healing(s).is_empty())


## A castle with a hero of this rank.
func led(id: String, realm := 0.0, rank := 5) -> Dictionary:
	var s := siege(realm)
	s.hero.on = true
	s.heroId = id
	s.hero.before = Heroes.RANKS[id][rank - 1]
	Heroes.home(s)
	return s


func steps(s: Dictionary, n: int) -> void:
	for i in n:
		s.hero.hp = maxf(s.hero.hp, s.hero.max * 0.5)
		s.fort.hp = s.fort.max
		Siege.step(s)


## Heroes keep to the road and to their habits, go where they are sent, rest when badly hurt, and each power does what it says.
func heroes() -> void:
	for realm in Cards.REALMS.size():
		for id in Heroes.RANKS:
			var s := led(id, realm, 1)
			for card in ["Archer Loft", "Archer Loft"]: put(s, card)
			with_foes(s, [{ "y": 90.0, "path": 0.0 }, { "y": 95.0, "path": float(RealmMap.map_of(realm).paths.size() - 1) }])
			var off := 0.0
			var jump := 0.0
			var top := 0.0
			for i in 260:
				var was := Vector2(s.hero.x * 60.0, s.hero.y)
				steps(s, 1)
				jump = maxf(jump, was.distance_to(Vector2(s.hero.x * 60.0, s.hero.y)))
				off = maxf(off, RealmMap.gap(s.hero, Heroes.point(s, Heroes.way(s), Heroes.at(s)), 60.0))
				top = maxf(top, Heroes.at(s))
			ok("%s, realm %d: walks up the road (to %d), never off it or in jumps" % [id, realm + 1, top], off < 0.1 and jump < 3.0 and (top > 15.0 or id == "wren") and top <= Heroes.LIMIT + Heroes.STEP)
			var last: float = RealmMap.map_of(realm).paths.size() - 1.0
			Heroes.send(s, last, 33.0)
			var to: float = s.hero.order.at
			steps(s, 200)
			ok("%s, realm %d: goes where they are sent and stays" % [id, realm + 1], Heroes.way(s) == last and is_equal_approx(Heroes.at(s), to))
			Heroes.roam(s)
			s.enemies.clear()
			steps(s, 200)
			ok("%s, realm %d: at their place between waves" % [id, realm + 1], absf(Heroes.at(s) - s.hero.hedge.at) < 5.0 if id == "nye" else Heroes.at(s) > 15.0 if id in ["garrow", "odile"] else is_equal_approx(Heroes.at(s), Heroes.POST[id]))
	var s := led("tallow", 0.0, 1)
	var foes := with_foes(s, [{ "y": 40.0, "x": 0.5 }, { "y": 40.5, "x": 0.5 }, { "y": 41.0, "x": 0.5 }, { "y": 41.5, "x": 0.5 }])
	steps(s, 120)
	ok("Tallis holds three", foes.filter(func(e): return e.blocked).size() == 3)
	s.hero.hp = s.hero.max * 0.2
	Siege.step(s)
	Siege.step(s)
	ok("badly hurt, Tallis lets go and goes home", Heroes.resting(s) and not foes.any(func(e): return e.blocked))
	s.enemies.clear()
	for i in 400: Siege.step(s)
	ok("and comes back rested", not Heroes.resting(s) and s.hero.hp >= s.hero.max * Heroes.RESTED)
	heals_at_home()
	s = led("tallow", 0.0, 4)
	foes = with_foes(s, range(7).map(func(i): return { "y": 40.0 + i * 0.2, "x": 0.5 }))
	var most := 0
	for i in 80:
		steps(s, 1)
		most = maxi(most, foes.filter(func(e): return e.blocked).size())
	ok("Breakwater holds six, Dragged", most == 6 and foes.any(func(e): return Siege.stacks(s, e, "drag") >= 2.0))
	var far: float = foes[0].y
	for i in 60:
		steps(s, 1)
		far = maxf(far, foes[0].y)
	ok("Riptide Hook throws them back", far > foes[0].wasY + 1.0)
	s = led("tallow", 0.0, 2)
	var pad := put(s, "Archer Loft")
	var plain: float = Siege.tower_calc(s, pad).rate
	Heroes.send(s, 0.0, RealmMap.pad_stops(RealmMap.map_of(0.0))[s.padIds[pad]][0].at)
	ok("sent to a turret, a hero stands beside it", absf(s.hero.order.at - RealmMap.pad_stops(RealmMap.map_of(0.0))[s.padIds[pad]][0].at) >= Heroes.STEP - 0.01)
	steps(s, 200)
	ok("Moorings: the turret beside Tallis fires faster", is_equal_approx(Siege.tower_calc(s, pad).rate, plain * Heroes.MOORED))
	s = led("tallow")
	foes = with_foes(s, [{ "y": 1.0 }, { "y": 30.0 }])
	s.fort.hp = 0.0
	Siege.step(s)
	ok("Last Tide saves the fortress", not s.over and s.fort.hp > 0.0 and foes.all(func(e): return e.y > 90.0))
	Siege.step(s)
	s.fort.hp = 0.0
	Siege.step(s)
	ok("but only once, and it costs Tallis the wave", s.over and not Heroes.here(s))
	s = led("tallow", 0.0, 1)
	s.hero.before = 499.0
	Heroes.did(s, "tallow")
	ok("rank 2 opens in the middle of a siege", Heroes.rank(s) == 2 and s.fx.any(func(e): return e.get("what") == "rank"))
	var d := Dynasty.new_dynasty()
	Heroes.bank(d, s)
	ok("what a hero did is kept, once", Heroes.known(d, "tallow") == 1.0 and Heroes.rank(s) == 2)
	Heroes.bank(d, s)
	ok("and not twice", Heroes.known(d, "tallow") == 1.0)
	s = led("brask", 0.0, 3)
	put(s, "Archer Loft")
	foes = with_foes(s, [{ "y": 30.0, "hp": 2e9, "max": 2e9 }, { "y": 31.0 }, { "y": 32.0 }])
	s.hero.rain = 15.0
	var burst := 0
	for i in 40:
		steps(s, 1)
		burst += s.fx.filter(func(e): return e.e == "shard").size()
		s.fx.clear()
	ok("Glass Rain bursts on those around the target", burst == 2)
	ok("Spotter marks Brask's target", Heroes.spotted(s, foes[0]) and not Heroes.spotted(s, foes[1]))
	s = led("brask", 1.0, 1)
	put(s, "Archer Loft")
	foes = with_foes(s, [{ "y": 60.0, "hp": 5e6, "max": 5e6, "path": 0.0 }, { "y": 60.0, "hp": 5e6 + 10.0, "max": 5e6, "path": 1.0 }])
	var turns := 0
	var heading := 0.0
	for i in 200:
		var was := Heroes.at(s)
		steps(s, 1)
		var by := signf(Heroes.at(s) - was)
		if by and heading and by != heading: turns += 1
		if by: heading = by
	ok("Brask stays on one enemy and does not walk to and fro (%d turns)" % turns, turns <= 2)
	s = led("brask")
	Heroes.played(s, 3.0)
	ok("Annealing starts at 4 mana", s.hero.get("glass", 0.0) == 0.0)
	Heroes.played(s, 4.0)
	ok("Annealing heats the next lob", s.hero.glass == 2.0)
	foes = with_foes(s, [{ "y": 30.0, "boss": "The Tideworn", "hp": 4e8 }])
	steps(s, 2)
	ok("Molten Core burns a boss at half health", Siege.stacks(s, foes[0], "burn") >= 10.0)
	for id in Heroes.RANKS:
		s = led(id)
		Heroes.send(s, 0.0, 30.0)
		steps(s, 20)
		var again: Dictionary = Siege.load_siege(Siege.save_siege(s))
		ok("%s: place, order and rank are in the save" % id, is_equal_approx(Heroes.at(again), Heroes.at(s)) and again.hero.order.at == 30.0 and Heroes.rank(again) == 5)


## Garrow, Vesper, Pell and Nye: what they do, and each of their powers.
func bought_heroes() -> void:
	var s := led("garrow", 0.0, 1)
	put(s, "Archer Loft")
	steps(s, 500)
	ok("Garrow lays 5 charges and no more", Heroes.charges(s).size() == Heroes.CHARGES)
	var again: Dictionary = Siege.load_siege(Siege.save_siege(s))
	ok("charges are in the save", Heroes.charges(again).size() == Heroes.CHARGES)
	var foe: Dictionary = with_foes(s, [{ "y": Heroes.charges(s)[0].at, "x": 0.5 }])[0]
	var was: float = foe.hp
	steps(s, 1)
	ok("an enemy who steps on a charge sets it off", foe.hp < was and Heroes.charges(s).size() < Heroes.CHARGES and s.hero.done > 0.0)
	for r in [3, 4]:
		s = led("garrow", 0.0, r)
		foe = with_foes(s, [{ "y": 30.0, "x": 0.5 }])[0]
		for i in 3: Heroes.lay(s, 0.0, 30.0 + i * 4.0)
		steps(s, 1)
		ok("rank %d: charges go off %s" % [r, "together" if r == 4 else "one at a time"], Heroes.charges(s).size() == (0 if r == 4 else 2))
	s = led("garrow")
	for i in 4: Heroes.lay(s, 0.0, 20.0 + i * 5.0)
	with_foes(s, [{ "y": 49.0, "boss": "The Tideworn", "hp": 4e8 }])
	steps(s, 1)
	ok("Last Fuse sets off every charge, once", Heroes.charges(s).is_empty() and s.hero.fuse)

	s = led("vesper", 0.0, 3)
	put(s, "Archer Loft")
	var foes := with_foes(s, [{ "y": 32.0 }, { "y": 33.0 }])
	steps(s, 70)
	ok("the bell reaches all around and gives Drag", foes.all(func(e): return Siege.stacks(s, e, "drag") > 0.0))
	was = foes[0].hp
	Siege.cur_aim = { "x": 0.5, "y": 95.0 }
	Heroes.spell(s, "Riptide", 1.0)
	ok("an aimed spell lands around Vesper too", foes[0].hp < was and s.hero.done == 1.0)
	ok("Resonance keeps the Chain once a wave", Heroes.keeps_chain(s) and not Heroes.keeps_chain(s))

	s = led("pell", 0.0, 4)
	foes = with_foes(s, [{ "y": 11.0, "hp": 1e6, "max": 1e6 }])
	s.mana = 0.0
	var fort: float = s.fort.hp
	for i in 3: Siege.step(s)
	s.hero.hp = 0.0
	Siege.step(s)
	ok("a fall costs 4% of the fortress and gives mana", s.fort.hp < fort and s.mana >= 1.0 and not Heroes.here(s))
	ok("Grudge: who knocked Pell down", Heroes.grudge(s, foes[0]))
	foes[0].y = 90.0
	for i in int(Heroes.UP_AGAIN / Num.N.tick) + 3: Siege.step(s)
	ok("Pell gets up by themselves, stronger", Heroes.here(s) and s.hero.risen == 1.0 and s.hero.hp > s.hero.max * 0.9)
	s.hero.risen = 5.0
	Heroes.wave(s)
	ok("Long Memory keeps half", s.hero.risen == 2.0)
	s.fort.hp = 1.0
	s.hero.hp = 0.0
	Siege.step(s)
	ok("a fall never ends the castle", not s.over and s.fort.hp >= 1.0)
	s = led("pell")
	foes = with_foes(s, [{ "y": 11.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	for i in 5: Siege.step(s)
	was = foes[0].hp
	s.hero.hp = 0.0
	Siege.step(s)
	ok("Dismissed takes 10% from a boss", foes[0].hp <= was - foes[0].max * 0.1 + 1.0)

	for realm in Cards.REALMS.size():
		s = led("nye", realm, 4)
		put(s, "Archer Loft")
		foes = with_foes(s, [{ "y": 95.0 }])
		steps(s, 400)
		ok("realm %d: Nye raises a hedge" % (realm + 1), Heroes.hedges(s).size() == 1)
		foes = with_foes(s, [{ "y": s.hero.hedge.at + 0.5, "path": s.hero.hedge.path, "burrowAt": -1.0, "burrowTo": -1.0 }])
		var stood: float = foes[0].y
		steps(s, 10)
		ok("realm %d: the hedge stops an enemy and pricks" % (realm + 1), foes[0].y >= stood - 1.5 and Siege.stacks(s, foes[0], "thorns") > 0.0)
	s.enemies.clear()
	var size: float = s.hero.hedge.max
	Heroes.wave(s)
	ok("the hedge grows with a wave", s.hero.hedge.max > size)
	Heroes.send(s, s.hero.hedge.path, 15.0)
	ok("Cuttings: the old hedge stays", s.hero.cuttings.size() == 1 and s.hero.hedge == null)
	for i in 3: Heroes.wave(s)
	ok("for 3 waves", s.hero.cuttings.is_empty())
	s = led("nye", 0.0, 1)
	with_foes(s, [{ "y": 95.0 }])
	steps(s, 400)
	s.hero.hedge.grow = 6.0
	Heroes._breaks(s, s.hero.hedge)
	ok("Deep Roots keeps half of the growth", s.hero.kept == 3.0 and s.hero.hedge == null)


## The six who joined after them.
func later_heroes() -> void:
	var s := led("odile")
	var pad := put(s, "Archer Loft")
	var foes := with_foes(s, [{ "y": 95.0 }, { "y": 96.0 }])
	steps(s, 300)
	ok("Odile sets the clockwork down", J.t(s.hero.get("clock")) and s.hero.clock.of == "Archer Loft")
	foes = with_foes(s, [{ "y": s.hero.at + 6.0, "path": s.hero.path }, { "y": s.hero.at + 7.0, "path": s.hero.path }])
	s.slots[pad].cd = 99.0
	var was: float = foes[0].hp
	steps(s, 12)
	ok("and the clockwork shoots", foes[0].hp < was and s.hero.done > 0.0)
	s.slots[pad].lvl += 1.0
	Siege.step(s)
	ok("Spare Key: a level winds the clockwork up", s.hero.get("keyed", -1.0) > s.t)
	with_foes(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	Siege.step(s)
	ok("Midnight comes with a boss", s.hero.get("midnight", -1.0) > s.t)
	Heroes.send(s, s.hero.path, 5.0)
	steps(s, 20)
	var old = s.hero.get("clock")
	steps(s, 200)
	ok("the clockwork moves along", old == null and s.hero.get("clock") and s.hero.clock.at < 9.0)

	s = led("marl", 0.0, 4)
	pad = put(s, "Archer Loft")
	with_foes(s, [{ "y": 95.0 }])
	var t: Dictionary = s.slots[pad]
	var most: float = t.max
	t.hp = t.max * 0.5
	steps(s, 100)
	ok("Marl heals the turret that is hurt", t.hp > t.max * 0.5)
	ok("Wet Mortar shields it", Landless.mortar(s, pad) == 0.75)
	for i in 600: if t.hp < t.max: steps(s, 1)
	ok("Buttress: full health and more of it", t.max > most * 1.1 and t.hp == t.max and s.hero.done == 1.0)
	s.mana = 0.0
	Siege.fall_pad(s, pad)
	ok("Salvaged Stone gives mana", s.slots[pad] == null and s.mana >= 3.0)
	s = led("marl")
	pad = put(s, "Archer Loft")
	s.slots[pad].hp = 0.0
	Siege.fall_pad(s, pad)
	ok("Not Today: the turret stands", s.slots[pad] != null and s.slots[pad].hp == s.slots[pad].max)
	Siege.fall_pad(s, pad)
	ok("once", s.slots[pad] == null)
	s = led("marl", 0.0, 3)
	pad = put(s, "Spike Pit")
	Siege.activate(s, s.back[pad], pad, "armed")
	s.hero.merge(Siege.pad_at(s, pad), true)
	var left: float = s.back[pad].left
	s.wave = 4.0
	Siege.traps_age(s)
	ok("Good Foundations: no wave lost on an even one", s.back[pad].left == left)
	s.wave = 5.0
	Siege.traps_age(s)
	ok("but on an odd one", s.back[pad].left == left - 1.0)

	s = led("dace")
	put(s, "Archer Loft")
	foes = with_foes(s, [{ "y": 40.0 }, { "y": 41.0 }, { "y": 95.0, "hp": 2e9, "max": 2e9 }])
	s.hero.swing = -99.0
	s.hand = [J.mix([s.deck[0], { "name": "Water Cannon", "uid": 9700.0 }]), J.mix([s.deck[0], { "name": "Undertow", "uid": 9701.0 }])]
	was = foes[2].hp
	Siege.salvage(s, 0)
	ok("Dace throws a discarded card at the toughest", foes[2].hp < was and s.hero.done == 1.0)
	ok("and keeps the first one", s.hero.coat.name == "Water Cannon" and not s.discard.any(func(c): return c.uid == 9700.0))
	Siege.salvage(s, 0)
	ok("only the first one", s.discard.any(func(c): return c.uid == 9701.0))
	var again: Dictionary = Siege.load_siege(Siege.save_siege(s))
	ok("the pocket is in the save", again.hero.coat.name == "Water Cannon")
	s.hand = []
	Heroes.wave(s)
	ok("which comes back, 1 cheaper", s.hand.size() == 1 and s.hand[0].name == "Water Cannon" and s.hand[0].disc >= 1.0 and s.hero.coat == null)
	s.hero.coat = s.hand[0].duplicate()
	while s.hand.size() < s.handMax: s.hand.append(s.hand[0].duplicate())
	var piled: int = s.discard.size()
	Heroes.wave(s)
	ok("or goes to the discard pile when the hand is full", s.hero.coat == null and s.discard.size() == piled + 1 and s.hand.size() == s.handMax)
	foes = with_foes(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	var pile: int = s.discard.size()
	was = foes[0].hp
	Siege.step(s)
	ok("Clean Getaway throws the discard pile and leaves the cards there", foes[0].hp < was and s.discard.size() == pile and pile > 0)

	s = led("linnet", 0.0, 4)
	pad = put(s, "Archer Loft")
	foes = with_foes(s, [{ "y": 30.0 }, { "y": 31.0 }])
	Landless.played(s, "Firebolt")
	ok("Linnet's flask carries Burn after a Fire card, and what came before", Landless.in_flask(s).get("burn") == 2.0 and Landless.in_flask(s).size() == 2)
	s.slots[pad].hp = s.slots[pad].max * 0.5
	var hurt: float = s.slots[pad].hp
	steps(s, 200)
	ok("flasks give the status and heal a turret", Siege.stacks(s, foes[0], "burn") > 0.0 and s.slots[pad].hp > hurt and s.hero.done > 0.0)
	s = led("linnet")
	put(s, "Archer Loft")
	foes = with_foes(s, [{ "y": 30.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	for i in 100: if not s.hero.get("last"): steps(s, 1)
	ok("Kill or Cure", J.t(s.hero.get("last")) and Siege.stacks(s, foes[0], "thorns") > 0.0 and Siege.stacks(s, foes[0], "soak") > 0.0)

	s = led("wren")
	foes = with_foes(s, [{ "y": 40.0 }, { "y": 80.0, "swift": true }, { "y": 85.0, "ranged": true }])
	s.fx.clear()
	s.hero.swing = 9.0
	Siege.step(s)
	ok("the falcons take Swift and ranged enemies first", foes[1].hp < foes[1].max and foes[2].hp < foes[2].max and foes[0].hp == foes[0].max)
	ok("the ones struck are Marked", Landless.marked(s, foes[1]) and s.fx.any(func(f): return f.e == "falcon"))
	foes = with_foes(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	was = foes[0].hp
	Siege.step(s)
	ok("Stoop takes 8% from a boss", foes[0].hp <= was - foes[0].max * 0.079)

	s = led("edda", 0.0, 3)
	pad = put(s, "Archer Loft")
	with_foes(s, [{ "y": 90.0 }])
	var plain: float = Siege.tower_calc(s, pad).rate
	s.slots[pad].cd = 9.0
	s.hand = []
	Siege.call_wave(s)
	ok("an early wave: turrets 8% faster, and they attack at once", is_equal_approx(Siege.tower_calc(s, pad).rate, plain * 1.08) and s.slots[pad].cd <= 0.0 and s.hero.done == 1.0)
	for i in 9: Landless.called(s, true)
	ok("up to 40%", is_equal_approx(Landless.beat(s), 1.4))
	Landless.called(s, false)
	ok("a clear road ends the beat", Landless.beat(s) == 1.0)
	s = led("edda", 0.0, 1)
	for i in 9: Landless.called(s, true)
	ok("30% at first", is_equal_approx(Landless.beat(s), 1.3))
	s = led("edda")
	put(s, "Archer Loft")
	with_foes(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	Siege.step(s)
	ok("Last Drumroll doubles the speed", Landless.beat(s) >= 2.0)

	s = led("tallow", 0.0, 1)
	pad = put(s, "Archer Loft")
	plain = Siege.tower_calc(s, pad).rate
	for card in ["Marching Song", "Master Movement"]:
		s.hand = [J.mix([s.deck[0], { "name": card, "uid": J.post(s, "uid", 1.0) + 9000.0 }])]
		s.mana = 99.0
		Siege.play(s, 0)
	ok("Marching Song and Master Movement add up", is_equal_approx(Siege.tower_calc(s, pad).rate, plain * 1.65))


## The cards that come with a bought hero and do what no other card does.
func hero_cards() -> void:
	var s := led("tallow", 0.0, 1)
	var pad := put(s, "Archer Loft")
	var foes := with_foes(s, [{ "y": 60.0 }, { "y": 61.0 }])
	var cast := func(card: String) -> bool:
		s.hand = [J.mix([s.deck[0], { "name": card, "uid": J.post(s, "uid", 1.0) + 9000.0 }])]
		s.mana = 99.0
		return Siege.play(s, 0)
	ok("Long Echo is played", cast.call("Long Echo") and s.echoNext == 1.0)
	cast.call("Caltrops")
	var was: float = foes[0].hp
	ok("the next aimed spell waits to land again", s.later.size() == 1 and s.echoNext == 0.0)
	s.slots[pad].cd = 99.0
	steps(s, int(5.0 / Num.N.tick) + 2)
	ok("and lands 5s later", s.later.is_empty() and foes[0].hp < was)
	cast.call("Full Circle")
	s.fort.hp = s.fort.max * 0.5
	cast.call("Caltrops")
	ok("Full Circle repairs with each spell", s.fort.hp > s.fort.max * 0.515)
	s.slots[pad].equips.append({ "name": "Bell Rope", "uid": 1.0 })
	s.slots[pad].cd = 5.0
	cast.call("Caltrops")
	ok("Bell Rope: the turret attacks at once", s.slots[pad].cd <= 0.0)
	var plain: float = Siege.tower_calc(s, pad).rate
	cast.call("Standing Order")
	ok("Standing Order waits for damage", is_equal_approx(Siege.tower_calc(s, pad).rate, plain))
	Siege.step(s)
	s.fort.hp -= 50.0
	Siege.step(s)
	ok("and then turrets fire 25% faster", is_equal_approx(Siege.tower_calc(s, pad).rate, plain * 1.25))
	s.fort.hp = 10.0
	s.hero.hp = 1.0
	s.hand = [J.mix([s.deck[0], { "name": "Paid in Full", "uid": 9800.0 }])]
	s.mana = 0.0
	Siege.play(s, 0)
	ok("Paid in Full never ends the castle and heals the hero", s.fort.hp >= 1.0 and s.hero.hp == s.hero.max and s.mana == 3.0)
	s = led("tallow", 0.0, 1)
	pad = put(s, "Moat")
	ok("a Trap is set", pad >= 0 and s.back[pad] != null and not Siege.trap_on(s.back[pad]))
	var left: float = s.back[pad].armAt
	s.hand = [J.mix([s.deck[0], { "name": "False Floor", "uid": 9900.0 }])]
	s.mana = 99.0
	Siege.play(s, 0)
	ok("False Floor: a Trap activates sooner", Siege.trap_on(s.back[pad]) or s.back[pad].armAt < left)
	s = led("tallow", 0.0, 1)
	pad = put(s, "Spike Pit")
	s.hand = [J.mix([s.deck[0], { "name": "Tripwire", "uid": 9901.0 }])]
	s.mana = 99.0
	ok("Tripwire goes on a Trap", Siege.play(s, 0, float(pad)))
	ok("and it activates at once", Siege.trap_on(s.back[pad]))


## What a hero carries: spells are cast with the hero's own mana, equips work for the hero.
func hero_kits() -> void:
	for id in Heroes.RANKS:
		var all := Cards.CARDS.filter(func(c): return Heroes.fits(c.name) != "").map(func(c): return c.name)
		ok("%s: the page tells the right mana speed" % id, Words.hero(id).kit.Mana == "1 every %ss, for the spells %s brings along." % [J.s(Heroes.MANA[id]), Words.hero(id).name])
		if Words.hero(id).get("pack"): ok("%s: 8 cards, and most of them fit a hero" % id, Cards.of_hero(id).size() == 8 and Cards.of_hero(id).filter(func(c): return Heroes.fits(c.name) != "").size() >= 5)
		var cast := {}
		for at in range(0, all.size(), 6):  # every card once, a few at a time
			var s := led(id, 0.0, 5)
			put(s, "Archer Loft")
			Heroes.pack(s, all.slice(at, at + 6))
			with_foes(s, [{ "y": 30.0 }, { "y": 32.0 }])
			for i in 60:
				s.hero.mana = Heroes.PURSE
				if s.enemies.is_empty(): with_foes(s, [{ "y": 30.0 }, { "y": 32.0 }])
				steps(s, 1)
				for ev in s.fx: if ev.e == "hero" and ev.what == "cast": cast[ev.name] = true
				s.fx.clear()
		ok("%s: casts what they carry (%d spells)" % [id, cast.size()], cast.size() > 25)
	var s := led("pell", 0.0, 5)
	var plain := Heroes.attack(s)
	Heroes.pack(s, ["Dress Sword", "Livery Coat"])
	ok("equips make the hero stronger", Heroes.attack(s) > plain * 1.25 and is_equal_approx(s.hero.max, led("pell").hero.max * 1.5))
	Heroes.pack(s, ["Silver Tray"])
	with_foes(s, [{ "y": 60.0 }])
	s.fort.hp = s.fort.max * 0.5
	var n := 0
	for i in int(24.0 / Num.N.tick):
		s.hero.hp = s.hero.max
		s.fort.hp = s.fort.max * 0.5
		Siege.step(s)
		n += s.fx.filter(func(ev): return ev.e == "hero" and ev.what == "cast").size()
		s.fx.clear()
	ok("a hero's mana sets the pace (%d casts in 24s)" % n, n >= 1 and n <= 2)


## What the later heroes throw and send is seen on the map, on its way before it hurts, and comes from where they stand.
func hero_throws() -> void:
	var field: Field = current_scene.field
	var throws := { "dace": ["glass", "card"], "linnet": ["flask"], "wren": ["falcon"], "odile": ["bolt"], "edda": [], "marl": [] }
	for want in throws:
		var kinds: Array = throws[want]
		var s := led(want)
		var pad := put(s, "Archer Loft")
		with_foes(s, [{ "y": 95.0 }])
		steps(s, 300)
		field.start(s)
		with_foes(s, [{ "y": s.hero.at + 9.0, "path": s.hero.path, "v": 0.0, "speed": 0.0 }, { "y": s.hero.at + 12.0, "path": s.hero.path, "v": 0.0, "speed": 0.0 }])
		s.slots[pad].hp = s.slots[pad].max * 0.5
		s.slots[pad].cd = 999.0
		var seen := {}
		var late := 0
		var moved := false
		for n in 400:
			steps(s, 1)
			if n == 50 and want == "dace": Siege.salvage(s, 0)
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
	var field: Field = current_scene.field
	var dt: float = Num.N.tick
	for realm in Cards.REALMS.size():
		for id in ["tallow", "brask", "pell"]:
			for path in RealmMap.map_of(realm).paths.size():
				var s := led(id, realm, 1)
				field.start(s)
				var seen := {}
				var wrong := 0
				var way := []  # where the hero was
				var turn := func(n: int) -> void:
					for i in n:
						steps(s, 1)
						for ev in s.fx: field.eat(ev)
						s.fx.clear()
						field.tick(dt, dt)
						way.append(field.hero.state.at)
						if way.size() < 12: continue
						way = way.slice(-12)
						var went: Array = range(11).map(func(j): return way[j + 1] - way[j])
						if went.any(func(v): return v.length() < 3.0 * dt or v.angle_to(went[-1]) > 0.2) or field.now - field.hero.state.hit < 1.2: continue
						var by: Vector2 = went[-1]
						by.y /= sin(Field.TILT)
						var off: float = absf(angle_difference(atan2(-by.x, by.y), field.hero.state.row * PI / 4.0))
						seen[roundi(field.hero.state.row) % 8] = true
						if off > PI / 4.0: wrong += 1
				Heroes.send(s, path, Heroes.LIMIT)
				turn.call(200)
				Heroes.send(s, path, 5.0)
				turn.call(200)
				ok("%s, realm %d, road %d: looks where they walk (%s)" % [id, realm + 1, path + 1, seen.keys()], wrong == 0 and seen.size() >= 4 and [3, 4, 5].any(func(r): return seen.has(r)))
				for y in [30.0, 50.0]:  # one enemy further down, one further up
					Heroes.send(s, path, 40.0)
					turn.call(160)
					s.enemies.clear()
					var foe: Dictionary = with_foes(s, [{ "y": y - (0.0 if id == "brask" else (y - 40.0) * 0.6), "path": float(path), "v": 0.0, "speed": 0.0 }])[0]
					var tries := 0
					var good := false
					while tries < 60 and not good:
						tries += 1
						turn.call(1)
						good = field.now - field.hero.state.hit < 0.4 and field.hero.state.foe == foe.id and absf(fposmod(field.hero.state.row + Field.angle(field.foes.seen[foe.id].at - field.hero.state.at) / (PI / 4.0) + 4.0, 8.0) - 4.0) < 0.5
					ok("%s, realm %d, road %d: looks at the enemy they hit" % [id, realm + 1, path + 1], good)
					s.enemies.clear()
	field.start(led("tallow"))


## Enemies turn a little at a time and look at the hero who stops them, also where the road runs sideways.
## What seems to strike the fortress does: an enemy comes to the wall in the moment it begins to hurt it, and one that is
## stopped before (by the hero, a turret or a hedge) is seen on the road, looking at what it hits.
func at_the_wall() -> void:
	var field: Field = current_scene.field
	for realm in Cards.REALMS.size():
		for path in RealmMap.map_of(float(realm)).paths.size():
			var s := siege(realm)
			field.start(s)
			var foe: Dictionary = with_foes(s, [{ "y": 45.0, "x": 0.5, "path": float(path), "swift": false, "ranged": false }])[0]
			var wrong := 0
			var least := INF
			var was: Vector2 = field.foes.place_of(foe)
			var hurt := 0
			for i in 400:
				steps(s, 1)  # it starts with a whole fortress
				field.tick(Num.N.tick, Num.N.tick)
				var at: Vector2 = field.foes.place_of(foe)
				if foe.y > 0.0: least = minf(least, at.distance_to(was))
				if (Road.of(realm).at(path, foe.y).y >= Field.WALL - 0.01) != (s.fort.hp < s.fort.max): wrong += 1
				if s.fort.hp < s.fort.max: hurt += 1
				was = at
			ok("realm %d, road %d: an enemy hurts the fortress whenever it stands at the wall, and only then" % [realm + 1, path + 1], wrong == 0 and hurt > 0)
			ok("and walks until it is there (at least %.2f a step)" % least, least > 0.3)
	var s := led("tallow")
	field.start(s)
	Heroes.send(s, 0.0, 3.0)
	s.hero.at = 3.0
	s.hero.path = 0.0
	s.hero.merge(Heroes.point(s, 0.0, 3.0), true)
	var foe: Dictionary = with_foes(s, [{ "y": 9.0, "x": 0.5, "path": 0.0, "swift": false, "ranged": false }])[0]
	for i in 60:
		steps(s, 1)
		field.tick(Num.N.tick, Num.N.tick)
	ok("an enemy the hero stops stands before the wall (%.0f)" % field.foes.seen[foe.id].at.y, foe.blocked and s.fort.hp == s.fort.max and field.foes.seen[foe.id].at.y < Field.WALL - 5.0)
	s = siege()
	field.start(s)
	s.padIds[0] = 5.0  # the building place on the road nearest to the wall
	var pad := put(s, "Ballista")
	foe = with_foes(s, [{ "y": 30.0, "x": 0.5, "path": 0.0, "swift": false, "ranged": false }])[0]
	for i in 100:
		steps(s, 1)
		field.tick(Num.N.tick, Num.N.tick)
	var m: Dictionary = field.foes.seen[foe.id]
	ok("and one that hits a turret looks at the turret", pad == 0 and foe.get("tgt") == 0.0 and absf(angle_difference(m.heading, clampf(Field.angle(field.pad_art(0) - m.at), -1.3, 1.3))) < 0.2 and s.fort.hp == s.fort.max)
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
	var field: Field = current_scene.field
	var s := led("tallow")
	field.start(s)
	var foe: Dictionary = with_foes(s, [{ "y": 60.0, "path": 0.0 }])[0]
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


## Whatever puts a card into the discard pile or the deck, the card is seen flying there, and is counted once it arrives.
func card_moves() -> void:
	var play := current_scene
	var m: CardMoves = play.moves
	var calm: bool = Prefs.v.calm
	Prefs.v.calm = false
	play.start_siege()
	play.sheet.close()
	var s: Dictionary = play.s
	s.sp.picks.clear()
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
	Siege.salvage(s, 0)
	ok("a discarded card flies to the discard pile", ways.call() == { "pile": 1 })
	ok("the pile counts it once it is there", play.hud.coming.pile == 1)
	land.call()
	ok("and then does", play.hud.coming.pile == 0 and m._air.is_empty())
	while s.hand: Siege.salvage(s, 0)
	ok("a whole hand flies, card by card", ways.call() == { "pile": hand_size - 1 } and m._air.size() == hand_size - 1)
	land.call()
	var pad := put(s, "Water Cannon")
	m.start(s)
	Siege.clear_tower(s, float(pad))
	ok("a turret that falls flies to the discard pile", ways.call() == { "pile": 1 } and m._air[0].from.distance_to(play.field.pad_px(pad)) < 100.0)
	land.call()
	s.hand = [Siege.inst(s, "Undertow")]
	s.mana = 99.0
	m.start(s)
	m.put_down(s.hand[0].uid, Vector2(300, 900))
	Siege.play(s, 0, -1.0, { "x": 0.5, "y": 50.0 })
	ok("a spell flies from where it was cast", ways.call().get("pile") == 1 and m._air.any(func(f): return f.from == Vector2(300, 900)))
	land.call()
	s.sp.picks = [{ "label": "", "offers": [{ "t": "card", "name": "Undertow", "borrowed": false }] }]
	Spoils.take_pick(s, 0.0, 0.0)
	ok("a card won as a spoil flies to the deck", ways.call() == { "deck": 1 })
	land.call()
	s.discard.append_array(s.deck)
	s.deck = []
	s.hand = []
	s.erase("shuffleWave")
	m.start(s)
	var many: int = s.discard.size()
	Siege.draw_one(s)
	ok("a reshuffle streams from the pile to the deck", ways.call() == { "deck": many - 1 } and m._air.size() == CardMoves.BACKS and m._air[0].from == play.hud.counter("pile"))
	land.call()
	s.discard = s.deck
	s.deck = []
	s.erase("shuffleWave")
	m.start(s)
	var gone: float = s.hand[0].uid
	Siege.salvage(s, 0)
	Siege.draw_one(s)
	if s.hand[0].uid == gone:  # drawn again at once: it would just stay in the hand
		s.deck.append(s.hand.pop_back())
		s.hand.append(s.deck.pop_front())
	var both: Dictionary = ways.call()
	ok("a card discarded and reshuffled at once flies to the pile first", m._air[0].to == "pile" and both.deck == s.deck.size() and m._air[-1].t < m._air[0].t)
	land.call()
	s.hand = []
	m.start(s)
	play.refresh()
	var drawn: float = s.deck[-1].uid
	Siege.draw_one(s)
	play.refresh()
	var face: CardFace = play.hand.face(drawn)
	ok("a drawn card waits in the deck", not face.visible)
	play.hand._process(0.001)
	ok("and comes out of its sign", face.visible and (face.position + face.pivot_offset + play.hand.position).distance_to(play.hud.counter("deck")) < 30.0)
	s.discard = [Siege.inst(s, "Undertow")]
	m.start(s)
	s.hand.append(s.discard.pop_back())
	m.look(s)
	ok("a card brought back comes out of the discard pile", play.hand.dealt[s.hand[-1].uid].at.call() == play.hud.counter("pile"))
	Prefs.v.calm = true
	s.hand = [Siege.inst(s, "Undertow")]
	m.start(s)
	Siege.salvage(s, 0)
	ok("with less motion nothing flies", ways.call().is_empty())
	Prefs.v.calm = calm
	play.paused = false


func picks_hero() -> void:
	var play := current_scene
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
	play._on_map(play.field.px(Road.of(0.0).at(0, 90.0)))
	ok("no further than halfway", s.hero.order.at == Heroes.LIMIT)
	play.hero.freed.emit()
	ok("Roam lets the hero go", not s.hero.has("order"))
	for p in Words.hero("tallow").skills: play._explain_power(p.name)
	ok("a power explains itself", play.tip.visible)
	play.tip.close()
	play._on_map(play.field.px(Vector2(130, 160)))
	ok("a tap beside the road closes the panel", not play.hero.visible and play.hand.visible)
