extends "res://tests/kit.gd"
## What a battle has to feel like, by the rules alone: enemies walk at their own speeds and around each other, ranged ones stand to
## shoot, shots land where the enemy is, spoils wait for the whole wave, study counts at once, and each hero does what they promise.


func go() -> void:
	speeds()
	around()
	ranged()
	lobs()
	spoils()
	remove()
	tempered()
	study()
	ahead()
	heroes()
	bought_heroes()
	later_heroes()
	hero_cards()
	hero_kits()


func speeds() -> void:
	for realm in Ledger.REALM_IDS:
		var kinds := Lane.GAIT.keys().filter(func(k): return k.begins_with(realm)).map(func(k): return Lane.GAIT[k])
		ok("%s: no two kinds of enemy walk at one speed" % realm, kinds.size() == J.set_of(kinds).size())


func around() -> void:
	var s := siege()
	var e := crowd(s, [{ "y": 50.0, "x": 0.5}, { "y": 60.0, "x": 0.5 }, { "y": 64.0, "x": 0.5 }])
	var aside := [9.0, 9.0]
	for i in 400:
		Hurt.apply(s, e[0], "stun", 1.0, -45.0)  # one that no enemy resists
		Siege.step(s)
		for k in 2: if absf(e[k + 1].y - e[0].y) < 1.0: aside[k] = minf(aside[k], absf(e[k + 1].x - e[0].x))
	ok("an enemy that stands holds up nobody", e[1].y < 45.0 and e[2].y < 45.0 and e[0].y > 45.0)
	ok("they walk around it, not through it", aside.min() > 0.2 and aside.max() < 2.0)


func ranged() -> void:
	var s := siege()
	var at := put(s, "Archer Loft")
	var foe := { "y": 70.0, "x": 0.5, "ranged": true, "swift": false, "armoured": false }
	var e: Dictionary = crowd(s, [foe])[0]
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
	while not e.dead and s.t - t0 < 400.0:
		s.slots[at].hp = 1e9
		s.slots[at].cd = 1e9
		Siege.step(s)
		s.fx.clear()
		if s.slots[at] == null: break
	ok("and it still comes on when nothing hits it (%d s)" % (s.t - t0), e.dead)


func lobs() -> void:
	for card in ["Trebuchet"]:
		var s := siege()
		if put(s, card) < 0: ok("%s can be placed" % card, false); continue
		var e := crowd(s, [{ "y": 75.0, "x": 0.5, "swift": true, "id": 100.0 }])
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
				off = maxf(off, RealmMap.gap(Lane.ep(s, e[0]), l, Num.N.laneWidth))
			if e[0].y <= 2.0: break
		ok("%s: %d shots land on a Swift enemy that walks (at most %.1f off)" % [card, landed, off], landed > 0 and off < Num.N.splash * 0.6)
		ok("%s: the zone shown is the zone hit" % card, same)


func spoils() -> void:
	var s := siege({ "spoils": played() })
	var e := crowd(s, [{ "y": 60.0, "carry": true, "hp": 1.0 }, { "y": 90.0 }])
	Hurt.damage(s, e[0], 100.0, 1.0)
	Siege.step(s)
	ok("a spoil opens at once, whoever else is on the road", e[0].dead and not e[1].dead and s.sp.picks.size() == 1)


func remove() -> void:
	var s := siege()
	var at := put(s, "Archer Loft")
	s.hand = [s.deck.pop_back()]
	s.discard = [s.deck.pop_back()]
	for p in Spoils.places(s):
		if p[0] == "On the map":
			ok("a building's card is in the pile and not on the map", p[1].is_empty())
			continue
		ok("cards to remove: %s" % p[0], p[1].size() > 0)
		var uid: float = p[1][0].uid
		s.sp.picks = [{ "from": "boss", "label": "", "offers": [{ "t": "burn", "name": "" }], "at": s.t }]
		ok("  one leaves at once", Spoils.take_pick(s, 0.0, 0.0, { "uid": uid }) and not Spoils.find_card(s, uid))
	ok("  a turret on the map stands on without its card", s.slots[at] != null)


## The spoils of a player with a few sieges behind them.
func played() -> Dictionary:
	var player := Dynasty.new_dynasty()
	player.sieges = 5.0
	return Spoils.spoil_cfg(player)


## No spoil is offered that would do nothing.
func tempered() -> void:
	var s := siege({ "deck": ["Quartermaster", "Tidal Volley", "Archer Loft"], "spoils": played() })
	ok("Temper is offered only where a number grows",
		Words.tempers(s, "Quartermaster").is_empty() and not Words.tempers(s, "Tidal Volley").is_empty()
		and not Words.tempers(s, "Archer Loft").is_empty())
	for i in 60:
		var o = Spoils.roll_temper_burn(s)
		if o and o.name == "Quartermaster": ok("Quartermaster is never tempered", false)
	ok("a relic for the hero waits until there is one", not Spoils.works(s, "lamp") and Spoils.works(s, "coin"))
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
	var fresh := siege({ "ranks": { "Archer Loft": 3.0 }, "skills": sk, "research": rs, "eff": s.effBase })
	ok("learning in a siege gives what a new siege has", J.json(s.eff) == J.json(fresh.eff) and s.manaMax == fresh.manaMax and s.pads.free == fresh.pads.free)
	ok("  and the same fortress", absf(s.fort["max"] - Board.walls(s) - fresh.fort["max"]) <= 1.0 and s.fort.hp > before.fort.hp)
	ok("  a standing turret gets stronger", Turrets.tower_dps(s, at) > Turrets.tower_dps(before, at))
	var free := func(): return s.hand.filter(func(c): return c.get("fade")).size()
	ok("  mana and a free turret come at once", s.mana >= s.manaMax + 3.0 and free.call() == 1)
	s.mana = 0.0
	Pads.place(s, Pads.open(s)[0])
	Siege.study(s, {}, {}, {}, {})
	ok("a reset takes it back", s.manaMax == before.manaMax and absf(s.fort["max"] - before.fort["max"]) <= 1.0 and s.pads.free == before.pads.free - 1.0)
	Siege.study(s, sk, rs, {}, {})
	ok("and learning it again gives nothing twice", s.mana == 0.0 and s.pads.free == fresh.pads.free - 1.0 and free.call() == 1)
	ok("a siege saved in between keeps it", J.json(SiegeSave.read(SiegeSave.write(s)).eff) == J.json(s.eff))


## The skip a new castle may start with.
func ahead() -> void:
	var d := Dynasty.new_dynasty()
	ok("the first castle has nothing to skip", Dynasty.ahead_wave(d) == 1.0)
	d.realmBest = [40.0]
	d.lastFall = { "0": { "wave": 40.0, "level": d.level } }
	var to := Dynasty.ahead_wave(d)
	ok("a new castle may skip to wave %d after one that fell at 40" % to, to > 5.0 and to <= 30.0)
	d.level += 5.0
	ok("more levels skip further, but never past the best wave", Dynasty.ahead_wave(d) >= to and Dynasty.ahead_wave(d) < 40.0)
	var s := ready({ "spoils": played() })
	s.sp.picks.clear()
	open_pads(s, 6)
	s.hand = s.hand.slice(0, 4)
	var mana: float = s.mana
	ok("the skip works before the siege begins", HeadStart.skip_ahead(s, 24.0) and s.danger == 24.0 and s.mana > mana)
	ok("and only then", not HeadStart.skip_ahead(s, 30.0))
	ok("no row of spoils waits, only the relics and a card (tests/imbue.gd)",
		not s.sp.owed and s.sp.picks.is_empty() and Imbue.waiting(s).cards.size() == 3)
	ok("it counts as the minutes and the bosses that it skips", Flow.lived(s) == 0.0 and s.lived0 == 288.0 and s.bossAt == 30.0)
	ok("it pays no XP or Sparks by itself", s.xp == 0.0 and s.embers == 0.0)
	Imbue.auto(s)
	put(s, "Trebuchet")
	ok("a card played while building is replaced by a new one", s.hand.size() == 1)
	var paid := 0.0
	for i in 20: paid += HeadStart.pay_ahead(s).xp
	ok("new Danger pays for what was skipped, once", paid > 0.0 and HeadStart.pay_ahead(s).xp == 0.0)
	d = Dynasty.new_dynasty()
	s = ready({ "spoils": played() })
	ok("a castle that never fought pays no Shards", Dynasty.end_siege(d, s, 5.0).shards == 0.0)


## Heroes keep to the road and to their habits, go where they are sent, rest when badly hurt, and each power does what it says.
func heroes() -> void:
	for realm in Cards.REALMS.size():
		for id in Heroes.RANKS:
			var s := led(id, realm, 1)
			for card in ["Archer Loft", "Archer Loft"]: put(s, card)
			crowd(s, [{ "y": 90.0, "path": 0.0 }, { "y": 95.0, "path": float(RealmMap.map_of(realm).paths.size() - 1) }])
			var off := 0.0
			var jump := 0.0
			var top := 0.0
			for i in 260:
				var was := Vector2(s.hero.x * 60.0, s.hero.y)
				steps(s, 1)
				jump = maxf(jump, was.distance_to(Vector2(s.hero.x * 60.0, s.hero.y)))
				off = maxf(off, RealmMap.gap(s.hero, Heroes.point(s, Heroes.way(s), Heroes.at(s)), 60.0))
				top = maxf(top, Heroes.at(s))
			ok("%s, realm %d: walks up the road (to %d), never off it or in jumps" % [id, realm + 1, top],
				off < 0.1 and jump < 3.0 and (top >= 15.0 or id == "wren") and top <= Heroes.LIMIT + Heroes.STEP)
			var last: float = RealmMap.map_of(realm).paths.size() - 1.0
			Heroes.send(s, last, 33.0)
			var to: float = s.hero.order.at
			steps(s, 400)
			ok("%s, realm %d: goes where they are sent and stays" % [id, realm + 1], Heroes.way(s) == last and is_equal_approx(Heroes.at(s), to))
			Heroes.roam(s)
			s.enemies.clear()
			steps(s, 200)
			var home := is_equal_approx(Heroes.at(s), Heroes.POST[id])
			if id == "nye": home = s.hero.get("hedge") == null or absf(Heroes.at(s) - s.hero.hedge.at) < 5.0
			elif id in ["garrow", "odile"]: home = Heroes.at(s) > 15.0
			ok("%s, realm %d: at their place between waves" % [id, realm + 1], home)
	var s := led("tallow", 0.0, 1)
	var foes := crowd(s, [{ "y": 40.0, "x": 0.5 }, { "y": 40.5, "x": 0.5 }, { "y": 41.0, "x": 0.5 }, { "y": 41.5, "x": 0.5 }])
	steps(s, 120)
	ok("Tallis holds three", foes.filter(func(e): return e.blocked).size() == 3)
	s.hero.hp = s.hero.max * 0.2
	Siege.step(s)
	Siege.step(s)
	ok("badly hurt, Tallis lets go and goes home", Heroes.resting(s) and not foes.any(func(e): return e.blocked))
	s.enemies.clear()
	for i in 400: Siege.step(s)
	ok("and comes back rested", not Heroes.resting(s) and s.hero.hp >= s.hero.max * Heroes.RESTED)
	s = led("tallow", 0.0, 4)
	foes = crowd(s, range(7).map(func(i): return { "y": 40.0 + i * 0.2, "x": 0.5 }))
	var most := 0
	for i in 80:
		steps(s, 1)
		most = maxi(most, foes.filter(func(e): return e.blocked).size())
	ok("Breakwater holds six, Dragged", most == 6 and foes.any(func(e): return Hurt.stacks(s, e, "drag") >= 2.0))
	var far: float = foes[0].y
	for i in 60:
		steps(s, 1)
		far = maxf(far, foes[0].y)
	ok("Riptide Hook throws them back", far > foes[0].wasY + 1.0)
	s = led("tallow", 0.0, 2)
	var pad := put(s, "Archer Loft")
	s.hero.on = false
	var plain: float = Turrets.tower_calc(s, pad).rate
	s.hero.on = true
	Heroes.send(s, 0.0, RealmMap.pad_stops(RealmMap.map_of(0.0))[s.padIds[pad]][0].at)
	ok("sent to a turret, a hero stands beside it", absf(s.hero.order.at - RealmMap.pad_stops(RealmMap.map_of(0.0))[s.padIds[pad]][0].at) >= Heroes.STEP - 0.01)
	steps(s, 200)
	ok("Moorings: the turret closest to Tallis fires faster", is_equal_approx(Turrets.tower_calc(s, pad).rate, plain * HeroFights.MOORED))
	s = led("tallow")
	foes = crowd(s, [{ "y": 1.0 }, { "y": 30.0 }])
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
	foes = crowd(s, [{ "y": 30.0, "hp": 2e9, "max": 2e9 }, { "y": 31.0 }, { "y": 32.0 }])
	s.hero.rain = 15.0
	var burst := 0
	for i in 40:
		steps(s, 1)
		burst += s.fx.filter(func(e): return e.e == "shard").size()
		s.fx.clear()
	ok("Glass Rain bursts on those around the target", burst == 2)
	ok("Spotter marks Brask's target", HeroFights.spotted(s, foes[0]) and not HeroFights.spotted(s, foes[1]))
	s = led("brask", 1.0, 1)
	put(s, "Archer Loft")
	foes = crowd(s, [{ "y": 60.0, "hp": 5e6, "max": 5e6, "path": 0.0 }, { "y": 60.0, "hp": 5e6 + 10.0, "max": 5e6, "path": 1.0 }])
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
	foes = crowd(s, [{ "y": 30.0, "boss": "The Tideworn", "hp": 4e8 }])
	steps(s, 2)
	ok("Molten Core burns a boss at half health", Hurt.stacks(s, foes[0], "burn") >= 10.0)
	for id in Heroes.RANKS:
		s = led(id)
		Heroes.send(s, 0.0, 30.0)
		steps(s, 20)
		var again: Dictionary = SiegeSave.read(SiegeSave.write(s))
		ok("%s: place, order and rank are in the save" % id,
			is_equal_approx(Heroes.at(again), Heroes.at(s)) and again.hero.order.at == 30.0 and Heroes.rank(again) == 5)


## Who helps what is closest helps that many and no more, however far away.
func closest_ones() -> void:
	var s := led("nye", 0.0, 2)
	for n in 4: put(s, "Archer Loft")
	ok("Windbreak: Nye shelters the 2 closest turrets", range(s.slots.size()).filter(func(i): return HeroFights.shelter(s, i) < 1.0).size() == 2)
	s = led("tallow", 0.0, 2)
	put(s, "Archer Loft")
	s.hero.at = 90.0
	ok("Moorings: also a turret far away, when no other is closer", HeroFights.moored(s) >= 0)
	s = led("garrow", 0.0, 1)
	for n in 3: put(s, "Spike Pit")
	ok("Short Fuse: the closest Burst Trap", range(s.back.size()).filter(func(i): return HeroFights.short_fuse(s, float(i)) > 1.0).size() == 1)
	s = led("marl", 0.0, 3)
	for n in 3: put(s, "Spike Pit")
	ok("Good Foundations: the closest Trap or Monument", s.back.filter(func(f): return f != null and Landless.founded(s, f) > 1.0).size() == 1)
	s = led("garrow", 0.0, 1)
	s.eff.heroPack = 1.4
	var e := crowd(s, [{ "y": 1.0 }, { "y": 1.0 }])
	for x in e: x.y = s.hero.at + 1.0
	ok("Fangs of the Pack: 2 enemies in range", Trophies.in_pack(s) == 1.4)
	e[1].y = 100.0
	ok("  and not one", Trophies.in_pack(s) == 1.0)


## Garrow, Vesper, Pell and Nye: what they do, and each of their powers.
func bought_heroes() -> void:
	var s := led("garrow", 0.0, 1)
	put(s, "Archer Loft")
	steps(s, 500)
	ok("Garrow lays 5 charges and no more", HeroFights.charges(s).size() == HeroFights.CHARGES)
	var again: Dictionary = SiegeSave.read(SiegeSave.write(s))
	ok("charges are in the save", HeroFights.charges(again).size() == HeroFights.CHARGES)
	var foe: Dictionary = crowd(s, [{ "y": HeroFights.charges(s)[0].at, "x": 0.5 }])[0]
	var was: float = foe.hp
	steps(s, 1)
	ok("an enemy who steps on a charge sets it off", foe.hp < was and HeroFights.charges(s).size() < HeroFights.CHARGES and s.hero.done > 0.0)
	for r in [3, 4]:
		s = led("garrow", 0.0, r)
		foe = crowd(s, [{ "y": 30.0, "x": 0.5 }])[0]
		for i in 3: HeroFights.lay(s, 0.0, 30.0 + i * 5.0)
		steps(s, 1)
		ok("rank %d: charges go off %s" % [r, "together" if r == 4 else "one at a time"], HeroFights.charges(s).size() == (0 if r == 4 else 2))
	s = led("garrow")
	for i in 4: HeroFights.lay(s, 0.0, 20.0 + i * 5.0)
	crowd(s, [{ "y": 49.0, "boss": "The Tideworn", "hp": 4e8 }])
	steps(s, 1)
	ok("Last Fuse sets off every charge, once", HeroFights.charges(s).is_empty() and s.hero.fuse)

	s = led("vesper", 0.0, 3)
	put(s, "Archer Loft")
	var foes := crowd(s, [{ "y": 32.0 }, { "y": 33.0 }])
	steps(s, 70)
	ok("the bell reaches all around and gives Drag", foes.all(func(e): return Hurt.stacks(s, e, "drag") > 0.0))
	was = foes[0].hp
	s.cast.aim = { "x": 0.5, "y": 95.0 }
	HeroFights.spell(s, { "name": "Riptide", "pow": 1.0 })
	ok("an aimed spell lands around Vesper too", foes[0].hp < was and s.hero.done == 1.0)
	ok("Resonance: a spell that is the third card draws one", HeroFights.resonance(s) == 1.0)

	s = led("pell", 0.0, 4)
	foes = crowd(s, [{ "y": 11.0, "hp": 1e6, "max": 1e6 }])
	s.mana = 0.0
	var fort: float = s.fort.hp
	for i in 3: Siege.step(s)
	s.hero.hp = 0.0
	Siege.step(s)
	ok("a fall costs a life and gives mana", s.fort.hp < fort and s.mana >= 1.0 and not Heroes.here(s))
	ok("Grudge: who knocked Pell down", HeroFights.grudge(s, foes[0]))
	foes[0].y = 90.0
	for i in int(HeroFights.UP_AGAIN / Num.N.tick) + 3: Siege.step(s)
	ok("Pell gets up by themselves, stronger", Heroes.here(s) and s.hero.risen == 1.0 and s.hero.hp > s.hero.max * 0.9)
	s.hero.risen = 5.0
	HeroFights.wave(s)
	ok("Long Memory keeps half", s.hero.risen == 2.0)
	s.fort.hp = 1.0
	s.hero.hp = 0.0
	Siege.step(s)
	ok("a fall never ends the castle", not s.over and s.fort.hp >= 1.0)
	s = led("pell")
	foes = crowd(s, [{ "y": 11.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	for i in 5: Siege.step(s)
	was = foes[0].hp
	s.hero.hp = 0.0
	Siege.step(s)
	ok("Dismissed takes 10% from a boss", foes[0].hp <= was - foes[0].max * 0.1 + 1.0)

	for realm in Cards.REALMS.size():
		s = led("nye", realm, 4)
		put(s, "Archer Loft")
		foes = crowd(s, [{ "y": 95.0 }])
		steps(s, 400)
		ok("realm %d: Nye raises a hedge" % (realm + 1), HeroFights.hedges(s).size() == 1)
		foes = crowd(s, [{ "y": s.hero.hedge.at + 0.5, "path": s.hero.hedge.path, "burrowAt": -1.0, "burrowTo": -1.0 }])
		var stood: float = foes[0].y
		steps(s, 10)
		ok("realm %d: the hedge stops an enemy and pricks" % (realm + 1), foes[0].y >= stood - 1.5 and Hurt.stacks(s, foes[0], "thorns") > 0.0)
	s.enemies.clear()
	var size: float = s.hero.hedge.max
	HeroFights.wave(s)
	ok("the hedge grows with a wave", s.hero.hedge.max > size)
	Heroes.send(s, s.hero.hedge.path, 15.0)
	ok("Cuttings: the old hedge stays", s.hero.cuttings.size() == 1 and s.hero.hedge == null)
	for i in 3: HeroFights.wave(s)
	ok("for 3 waves", s.hero.cuttings.is_empty())
	s = led("nye", 0.0, 1)
	crowd(s, [{ "y": 95.0 }])
	steps(s, 400)
	s.hero.hedge.grow = 6.0
	HeroFights._breaks(s, s.hero.hedge)
	ok("Deep Roots keeps half of the growth", s.hero.kept == 3.0 and s.hero.hedge == null)


## The six who joined after them.
func later_heroes() -> void:
	var s := led("odile")
	var pad := put(s, "Archer Loft")
	var foes := crowd(s, [{ "y": 95.0 }, { "y": 96.0 }])
	steps(s, 300)
	ok("Odile sets the clockwork down", J.t(s.hero.get("clock")) and s.hero.clock.of == "Archer Loft")
	foes = crowd(s, [{ "y": s.hero.at + 6.0, "path": s.hero.path }, { "y": s.hero.at + 7.0, "path": s.hero.path }])
	s.slots[pad].cd = 99.0
	var was: float = foes[0].hp
	steps(s, 12)
	ok("and the clockwork shoots", foes[0].hp < was and s.hero.done > 0.0)
	s.slots[pad].lvl += 1.0
	Siege.step(s)
	ok("Spare Key: a level winds the clockwork up", s.hero.get("keyed", -1.0) > s.t)
	crowd(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	Siege.step(s)
	ok("Midnight comes with a boss", s.hero.get("midnight", -1.0) > s.t)
	Heroes.send(s, s.hero.path, 5.0)
	steps(s, 20)
	var old = s.hero.get("clock")
	steps(s, 200)
	ok("the clockwork moves along", old == null and s.hero.get("clock") and s.hero.clock.at < 9.0)

	s = led("marl", 0.0, 4)
	pad = put(s, "Archer Loft")
	crowd(s, [{ "y": 95.0 }])
	var t: Dictionary = s.slots[pad]
	var most: float = t.max
	t.hp = t.max * 0.5
	steps(s, 100)
	ok("Marl heals the turret that is hurt", t.hp > t.max * 0.5)
	ok("Wet Mortar shields it", Landless.mortar(s, pad) == 0.75)
	for i in 600: if t.hp < t.max: steps(s, 1)
	ok("Buttress: full health and more of it", t.max > most * 1.1 and t.hp == t.max and s.hero.done == 1.0)
	s.mana = 0.0
	Board.fall_pad(s, pad)
	ok("Salvaged Stone gives mana", s.slots[pad] == null and s.mana >= 3.0)
	s = led("marl")
	pad = put(s, "Archer Loft")
	s.slots[pad].hp = 0.0
	Board.fall_pad(s, pad)
	ok("Not Today: the turret stands", s.slots[pad] != null and s.slots[pad].hp == s.slots[pad].max)
	Board.fall_pad(s, pad)
	ok("once", s.slots[pad] == null)
	s = led("marl", 0.0, 3)
	pad = put(s, "Spike Pit")
	Board.activate(s, s.back[pad], pad, "armed")
	s.hero.merge(Lane.pad_at(s, pad), true)

	closest_ones()
	s = led("dace")
	put(s, "Archer Loft")
	foes = crowd(s, [{ "y": 40.0 }, { "y": 41.0 }, { "y": 95.0, "hp": 2e9, "max": 2e9 }])
	s.hero.swing = -99.0
	s.hand = [J.mix([s.deck[0], { "name": "Water Cannon", "uid": 9700.0 }]), J.mix([s.deck[0], { "name": "Undertow", "uid": 9701.0 }])]
	was = foes[2].hp
	CardPlay.salvage(s, 0)
	ok("Dace throws a discarded card at the toughest", foes[2].hp < was and s.hero.done == 1.0)
	ok("and keeps the first one", s.hero.coat.name == "Water Cannon" and not s.discard.any(func(c): return c.uid == 9700.0))
	CardPlay.salvage(s, 0)
	ok("only the first one", s.discard.any(func(c): return c.uid == 9701.0))
	var again: Dictionary = SiegeSave.read(SiegeSave.write(s))
	ok("the pocket is in the save", again.hero.coat.name == "Water Cannon")
	s.hand = []
	HeroFights.wave(s)
	ok("which comes back, 1 cheaper", s.hand.size() == 1 and s.hand[0].name == "Water Cannon" and s.hand[0].disc >= 1.0 and s.hero.coat == null)
	s.hero.coat = s.hand[0].duplicate()
	while s.hand.size() < s.handMax: s.hand.append(s.hand[0].duplicate())
	var piled: int = s.discard.size()
	HeroFights.wave(s)
	ok("also into a full hand", s.hero.coat == null and s.discard.size() == piled and s.hand.size() == s.handMax + 1)
	foes = crowd(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	var pile: int = s.discard.size()
	was = foes[0].hp
	Siege.step(s)
	ok("Clean Getaway throws the discard pile and leaves the cards there", foes[0].hp < was and s.discard.size() == pile and pile > 0)

	s = led("linnet", 0.0, 4)
	pad = put(s, "Archer Loft")
	foes = crowd(s, [{ "y": 30.0 }, { "y": 31.0 }])
	Landless.played(s, "Firebolt")
	ok("Linnet's flask carries Burn after a Fire card, and what came before", Landless.in_flask(s).get("burn") == 2.0 and Landless.in_flask(s).size() == 2)
	s.slots[pad].hp = s.slots[pad].max * 0.5
	var hurt: float = s.slots[pad].hp
	steps(s, 100)
	ok("flasks give the status and heal a turret", Hurt.stacks(s, foes[0], "burn") > 0.0 and s.slots[pad].hp > hurt and s.hero.done > 0.0)
	s = led("linnet")
	put(s, "Archer Loft")
	foes = crowd(s, [{ "y": 30.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	for i in 100: if not s.hero.get("last"): steps(s, 1)
	ok("Kill or Cure", J.t(s.hero.get("last")) and Hurt.stacks(s, foes[0], "thorns") > 0.0 and Hurt.stacks(s, foes[0], "soak") > 0.0)

	s = led("wren")
	foes = crowd(s, [{ "y": 40.0 }, { "y": 80.0, "swift": true }, { "y": 85.0, "ranged": true }])
	s.fx.clear()
	s.hero.swing = 9.0
	Siege.step(s)
	ok("the falcons take Swift and ranged enemies first", foes[1].hp < foes[1].max and foes[2].hp < foes[2].max and foes[0].hp == foes[0].max)
	ok("the ones struck are Marked", Landless.marked(s, foes[1]) and s.fx.any(func(f): return f.e == "falcon"))
	foes = crowd(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	was = foes[0].hp
	Siege.step(s)
	ok("Stoop takes 8% from a boss", foes[0].hp <= was - foes[0].max * 0.079)

	s = led("edda", 0.0, 3)
	pad = put(s, "Archer Loft")
	crowd(s, [{ "y": 90.0 }])
	var plain: float = Turrets.tower_calc(s, pad).rate
	s.slots[pad].cd = 9.0
	s.hand = []
	while not Waves.surge(s.band): call_wave(s)
	ok("a surge: turrets 8% faster, and they attack at once",
		is_equal_approx(Turrets.tower_calc(s, pad).rate, plain * 1.08) and s.slots[pad].cd <= 0.0 and s.hero.done == 1.0)
	for i in 9: Landless.called(s, true, false)
	ok("up to 40%", is_equal_approx(Landless.beat(s), 1.4))
	Landless.called(s, false, true)
	ok("a clear road ends the beat", Landless.beat(s) == 1.0)
	s = led("edda", 0.0, 1)
	for i in 9: Landless.called(s, true, false)
	ok("30% at first", is_equal_approx(Landless.beat(s), 1.3))
	s = led("edda")
	put(s, "Archer Loft")
	crowd(s, [{ "y": 60.0, "boss": "The Tideworn", "hp": 4e8, "max": 4e8 }])
	Siege.step(s)
	ok("Last Drumroll doubles the speed", Landless.beat(s) >= 2.0)

	s = led("tallow", 0.0, 1)
	pad = put(s, "Archer Loft")
	plain = Turrets.tower_calc(s, pad).rate
	for card in ["Marching Song", "Master Movement"]:
		s.hand = [J.mix([s.deck[0], { "name": card, "uid": J.post(s, "uid", 1.0) + 9000.0 }])]
		s.mana = 99.0
		CardPlay.play(s, 0)
	ok("Marching Song and Master Movement add up", is_equal_approx(Turrets.tower_calc(s, pad).rate, plain * 1.6))


## The cards that come with a bought hero and do what no other card does.
func hero_cards() -> void:
	var s := led("tallow", 0.0, 1)
	var pad := put(s, "Archer Loft")
	var foes := crowd(s, [{ "y": 60.0 }, { "y": 61.0 }])
	var cast := func(card: String) -> bool:
		s.hand = [J.mix([s.deck[0], { "name": card, "uid": J.post(s, "uid", 1.0) + 9000.0 }])]
		s.mana = 99.0
		return CardPlay.play(s, 0)
	ok("Long Echo is played", cast.call("Long Echo") and s.echoNext == 1.0)
	cast.call("Blasting Charge")
	var was: float = foes[0].hp
	ok("the next aimed spell leaves its Echo in the hand", s.hand.any(func(c): return c.get("fade")) and s.echoNext == 0.0)
	s.slots[pad].cd = 99.0
	steps(s, int(5.0 / Num.N.tick) + 2)
	ok("and lands once", s.later.is_empty() and foes[0].hp < was)
	s.slots[pad].equips.append({ "name": "Bell Rope", "uid": 1.0 })
	s.slots[pad].cd = 5.0
	cast.call("Blasting Charge")
	ok("Bell Rope: the turret attacks at once", s.slots[pad].cd <= 0.0)
	s.fort.hp = 10.0
	s.hero.hp = 1.0
	s.hand = [J.mix([s.deck[0], { "name": "Paid in Full", "uid": 9800.0 }])]
	s.mana = 0.0
	CardPlay.play(s, 0)
	ok("Paid in Full never ends the castle and heals the hero", s.fort.hp >= 1.0 and s.hero.hp == s.hero.max and s.mana == 3.0)
	s = led("tallow", 0.0, 1)
	pad = put(s, "Spike Pit")
	s.hand = [J.mix([s.deck[0], { "name": "Tripwire", "uid": 9901.0 }])]
	s.mana = 99.0
	ok("Tripwire goes on a Trap", CardPlay.play(s, 0, float(pad)))


## What a hero carries: spells are cast with the hero's own mana, equips work for the hero.
func hero_kits() -> void:
	for id in Heroes.RANKS:
		var all := Cards.CARDS.filter(func(c): return Heroes.fits(c.name) != "").map(func(c): return c.name)
		ok("%s: the page tells the right mana speed" % id,
			Words.hero(id).kit.Mana == "1 every %ss, for the spells %s brings along." % [J.s(Heroes.MANA[id]), Words.hero(id).name])
		if Words.hero(id).get("pack"): ok("%s: 4 cards" % id, Cards.of_hero(id).size() == 4)
		var cast := {}
		for at in range(0, all.size(), 6):  # every card once, a few at a time
			var s := led(id, 0.0, 5)
			put(s, "Archer Loft")
			Heroes.pack(s, all.slice(at, at + 6))
			crowd(s, [{ "y": 30.0 }, { "y": 32.0 }])
			for i in 60:
				s.hero.mana = Heroes.PURSE
				if s.enemies.is_empty(): crowd(s, [{ "y": 30.0 }, { "y": 32.0 }])
				steps(s, 1)
				for ev in s.fx: if ev.e == "hero" and ev.what == "cast": cast[ev.name] = true
				s.fx.clear()
		ok("%s: casts what they carry (%d spells)" % [id, cast.size()], cast.size() > 25)
	var s := led("pell", 0.0, 5)
	var plain := Heroes.attack(s)
	Heroes.pack(s, ["Dress Sword", "Buttressed Base"])
	ok("equips make the hero stronger", is_equal_approx(Heroes.attack(s), plain * 1.1) and is_equal_approx(s.hero.max, led("pell").hero.max * 2.5))
	Heroes.pack(s, ["Counterweight"])
	crowd(s, [{ "y": 60.0 }])
	s.fort.hp = s.fort.max * 0.5
	var n := 0
	for i in int(24.0 / Num.N.tick):
		s.hero.hp = s.hero.max
		s.fort.hp = s.fort.max * 0.5
		Siege.step(s)
		n += s.fx.filter(func(ev): return ev.e == "hero" and ev.what == "cast").size()
		s.fx.clear()
	ok("a hero's mana sets the pace (%d casts in 24s)" % n, n >= 1 and n <= 2)
