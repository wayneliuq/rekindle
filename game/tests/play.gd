extends "res://tests/kit.gd"
## Plays every realm from Danger 1 past the last boss: no siege gets stuck, and every ten Danger a save loads back to the same values.
## The fortress is kept at full health, so this says nothing about difficulty. With a number after --, only that realm.

const LAST := 91.0
const TOO_LONG := 60000  ## steps; a normal run takes about 30,000

var counted := {}  ## what the Ledger counted in any realm


func go() -> void:
	save_files()
	var only := OS.get_cmdline_user_args()
	for realm in Cards.REALMS.size(): if only.is_empty() or realm + 1 == int(only[0]): play(realm)
	if only.is_empty():
		# a Dare is only taken by hand
		var still := Missions.ALL.filter(func(x): return x.has("key") and not x.key in ["daily", "dare"] and not counted.has(x.key))
		ok("what every mission counts goes up in play %s" % [still.map(func(x): return x.id)], still.is_empty())


## A damaged save gives the one before it; one that makes no sense gives nothing.
func save_files() -> void:
	const KEY := "rekindle-test"
	J.save_text(KEY, "{\"n\":1}")
	J.save_text(KEY, "{\"n\":2}")
	ok("the newest save is the one loaded", J.load_text(KEY) == "{\"n\":2}")
	var f := FileAccess.open(J._path(KEY), FileAccess.WRITE)
	f.store_string("{\"n\":")
	f.close()
	ok("a damaged save falls back to the one before", J.load_text(KEY) == "{\"n\":1}")
	J.erase_text(KEY)
	ok("an erased save is gone", J.load_text(KEY) == null)
	# The hero saved as "tallow" is shown as Tallis: the id stays, so older saves keep their hero.
	var d := Dynasty.new_dynasty()
	d.level = 9.0
	ok("an older castle save keeps its hero", Dynasty.load_dynasty(J.json(d)).hero == "tallow")
	var old = SiegeSave.read(SiegeSave.write(begin(0)))
	ok("an older siege save keeps its hero", old != null and old.heroId == "tallow")
	ok("one hero is called Tallis", J.data("heroes.json").filter(func(h): return h.id == "tallow" and h.name == "Tallis").size() == 1)
	for junk in ["{", "null", "[]", "{}", "{\"wave\":3}"]:
		ok("no siege comes from " + junk, SiegeSave.read(junk) == null)


func begin(realm: int) -> Dictionary:
	var d := Dynasty.new_dynasty()
	var m: Dictionary = d.meta
	var own := Cards.CARDS.filter(func(c): return c.collection == Cards.REALMS[realm] and not c.get("token") and Cards.FX.has(c.name))
	var turrets := own.filter(func(c): return c.type == "Turret").slice(0, 9)
	var rest := own.filter(func(c): return c.type != "Turret").slice(0, 21)
	var names := (turrets + rest).map(func(c): return c.name)
	return siege({ "seed": 77.0, "level": 60.0, "deck": (names + names).slice(0, 40), "hero": true, "autoplay": true,
		"realm": float(realm), "heroId": "tallow",
		"ranks": m.ranks, "skills": m.skills, "research": m.research, "bloodlines": m.bloodlines,
		"eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })


## What a player adds to Auto: placing turrets and pads, picking spoils.
func hands(s: Dictionary) -> void:
	if s.hand.size() >= s.handMax: CardPlay.salvage(s, 0)
	for i in s.hand.size():
		var c: Dictionary = s.hand[i]
		var kind = Fx.target_kind(c.name)
		if kind == "none" or not Piles.can_afford(s, c): continue
		var done := false
		for pad in s.slots.size():
			if (kind != "slot" or s.slots[pad] == null and s.back[pad] == null) and CardPlay.play(s, i, float(pad)):
				done = true
				break
		if done: break
	if Pads.sites(s): Pads.place(s, Pads.sites(s)[0])


func play(realm: int) -> void:
	var s := begin(realm)
	s.still = false
	var moves := 0
	var check := 10.0
	while s.danger < LAST and moves < TOO_LONG and not s.over:
		Siege.step(s, Num.N.tick)
		moves += 1
		s.fx.clear()
		if s.fort.max <= 0.0: break  # a castle without walls is no castle
		s.fort.hp = s.fort.max
		if s.sp.picks: Spoils.take_pick(s, 0.0, 0.0)
		if moves % 10 == 0: hands(s)
		if moves % 200 == 0:  # the deck alone would take hours
			for e in Lane.live(s): Hurt.damage(s, e, e.max * 0.6)
		if s.danger >= check:
			check += 10.0
			s.fx.clear()  # what a card just played shows is no part of a save
			var text := SiegeSave.write(s)
			ok("realm %d, Danger %d: every number is a decimal %s" % [realm + 1, s.danger, whole(s)], whole(s).is_empty())
			var again = SiegeSave.read(text)
			ok("realm %d, Danger %d: a save loads the same values" % [realm + 1, s.danger], again != null and sorted(SiegeSave.write(again)) == sorted(text))
	counted.merge(s.led)
	ok("realm %d: not stuck or over (Danger %d in %d moves)" % [realm + 1, s.danger, moves], s.danger >= LAST)
	ok("realm %d: %s is beaten" % [realm + 1, Lane.REALM_BOSS[realm]], s.bossKills.has(Lane.REALM_BOSS[realm]))


## Where a whole number hides. A save would bring it back as a decimal, and then 5 / 2 is no longer 2.
func whole(x: Variant, where := "s") -> Array:
	if x is int: return [where]
	var out := []
	if x is Array: for i in x.size(): out += whole(x[i], "%s[%d]" % [where, i])
	elif x is Dictionary: for k in x: out += whole(x[k], "%s.%s" % [where, k])
	return out


func sorted(text: String) -> String:
	return JSON.stringify(JSON.parse_string(text), "", true)
