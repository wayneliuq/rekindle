# Plays every realm from wave 1 past the last boss, without drawing, and checks:
#   every card, foe, boss, hero, shot, mark and sign has a picture; enemies walk every road without a jump or a sharp turn; no siege gets stuck; every ten waves, a save loads back to the same values.
# The fortress is kept at full health, so this says nothing about difficulty.
#   godot --headless -s tests/play.gd
extends SceneTree

const LAST := 101.0
const TOO_LONG := 60000  ## steps; a normal run takes about 30,000
var bad := 0


func _initialize() -> void:
	J.boot()
	Art.boot()
	pictures()
	roads()
	saves()
	for realm in Cards.REALMS.size(): play(realm)
	print("play: %d WRONG" % bad)
	quit(1 if bad else 0)


func wrong(what: String) -> void:
	bad += 1
	print("WRONG: ", what)


func pictures() -> void:
	for realm in Cards.REALMS.size():
		for w in range(10, 101, 10):
			var b: String = Siege.boss_at(float(realm), float(w)).name
			if not Art.man.foes.has(Art.BOSSES.get(b, b)): wrong("no picture of " + b)
	for kind in Art.man:
		for piece in Art.man[kind].values():
			for clip in piece.get("clips", { "": piece }).values():
				if not ResourceLoader.exists(Art.ROOT + clip.file): wrong("no picture " + clip.file)
	for c in Cards.CARDS:
		if c.get("fused"): continue
		if Art.card(c.name) == null: wrong("no card picture of " + c.name)
		if c.type == "Turret" and Art.turret(c.name).is_empty(): wrong("no turret picture of " + c.name)
		if c.type in ["Trap", "Monument"] and Art.prop(c.name).is_empty(): wrong("no picture on the map of " + c.name)
	for shot in Arms.SHOT.values():
		for part in ["art", "hit"]: if shot.has(part) and Art.prop(shot[part]).is_empty(): wrong("no picture of " + shot[part])
	for name in Arms.TURRET:
		if Art.turret(name).is_empty(): wrong("no turret called " + name)
		if not Arms.SHOT.has(Arms.TURRET[name].get("shot", "bolt")): wrong("no such shot: " + name)
	var source := ""
	for file in DirAccess.get_files_at("res://play/"): if file.ends_with(".gd"): source += FileAccess.get_file_as_string("res://play/" + file)
	var marks := RegEx.create_from_string("(?:_mark\\(\"|\"mark:)(\\w+)\"")  # the names Field asks for
	for m in marks.search_all(source):
		if Art.prop("mark:" + m.get_string(1)).is_empty(): wrong("no picture of the mark " + m.get_string(1))
	for id in Heroes.POST:
		if Art.prop("hero:" + id).is_empty(): wrong("no picture on the map of " + id)
	var signs: Array = Words.GLYPHS.values() + Words.STATUS.keys()
	var asked := RegEx.create_from_string("icon\\(\"(\\w+)\"")
	for folder in ["res://play/", "res://menus/"]:
		for file in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"): for m in asked.search_all(FileAccess.get_file_as_string(folder + file)): signs.append(m.get_string(1))
	for name in signs:
		if not ResourceLoader.exists(Art.DIR + "icons/%s.png" % name): wrong("no sign called " + name)
	for tune in Cards.REALMS.size():
		if not ResourceLoader.exists("res://sound/music-%s.ogg" % preload("res://play/play.gd").TUNE[tune]): wrong("no music for realm %d" % (tune + 1))
	for line in source.split("\n"):
		if line.contains("Sound.play("): for m in RegEx.create_from_string("\"([a-z]+(?:-[a-z]+)*)\"[,\\])}]").search_all(line.get_slice("Sound.play(", 1)):
			if not ResourceLoader.exists("res://sound/%s.ogg" % m.get_string(1)) and not line.contains("get(\"" + m.get_string(1)): print("     maybe no sound called ", m.get_string(1), ": ", line.strip_edges().left(120))
	for name in Crier.NOISE.values(): if not ResourceLoader.exists("res://sound/%s.ogg" % name): wrong("no sound called " + name)
	for realm in Cards.REALMS.size():
		for file in ["map.webp", "hall.webp", "height.png"]:
			if not ResourceLoader.exists("res://art/realm%d/%s" % [realm + 1, file]): wrong("realm %d has no %s" % [realm + 1, file])


## In the middle of a road and at both edges of it.
func roads() -> void:
	for realm in Cards.REALMS.size():
		var road := Road.of(float(realm))
		for path in RealmMap.map_of(float(realm)).paths.size():
			for lane in [-1.0, 0.0, 1.0]:
				var was := road.at(path, 100.0, lane)
				var way := Vector2.ZERO
				for i in range(1, 161):
					var at := road.at(path, 100.0 - i * 0.5, lane)
					var step := at - was
					was = at
					if step.length() < 0.01: continue  # waiting at the wall
					if step.length() > 6.0: wrong("realm %d: a jump of %.1f with %.1f to go" % [realm + 1, step.length(), 100.0 - i * 0.5])
					if way and absf(way.angle_to(step)) > 0.5: wrong("realm %d: a sharp turn with %.1f to go" % [realm + 1, 100.0 - i * 0.5])
					way = step


## A damaged save gives the one before it; one that makes no sense gives nothing.
func saves() -> void:
	const KEY := "rekindle-test"
	J.save_text(KEY, "{\"n\":1}")
	J.save_text(KEY, "{\"n\":2}")
	if J.load_text(KEY) != "{\"n\":2}": wrong("the newest save is not the one loaded")
	var f := FileAccess.open(J._path(KEY), FileAccess.WRITE)
	f.store_string("{\"n\":")
	f.close()
	if J.load_text(KEY) != "{\"n\":1}": wrong("a damaged save does not fall back to the one before")
	J.erase_text(KEY)
	if J.load_text(KEY) != null: wrong("an erased save is still there")
	# The hero saved as "tallow" is shown as Tallis: the id stays, so older saves keep their hero.
	var d := Dynasty.new_dynasty()
	d.level = 9.0
	if Dynasty.load_dynasty(J.json(d)).hero != "tallow": wrong("an older castle save lost its hero")
	var old = Siege.load_siege(Siege.save_siege(begin(0)))
	if old == null or old.heroId != "tallow": wrong("an older siege save lost its hero")
	if J.data("heroes.json").filter(func(h): return h.id == "tallow" and h.name == "Tallis").size() != 1: wrong("no hero called Tallis")
	for junk in ["{", "null", "[]", "{}", "{\"wave\":3}"]:
		if Siege.load_siege(junk) != null: wrong("a siege was loaded from " + junk)


func begin(realm: int) -> Dictionary:
	var d := Dynasty.new_dynasty()
	var m: Dictionary = d.meta
	var own := Cards.CARDS.filter(func(c): return c.collection == Cards.REALMS[realm] and not c.get("token") and Cards.FX.has(c.name))
	var turrets := own.filter(func(c): return c.type == "Turret").slice(0, 9)
	var rest := own.filter(func(c): return c.type != "Turret").slice(0, 21)
	return Siege.new_siege({ "seed": 77.0, "level": 60.0, "startWave": 1.0, "deck": (turrets + rest).map(func(c): return c.name), "hero": true, "autoplay": true,
		"ranks": m.ranks, "skills": m.skills, "research": m.research, "realm": float(realm), "heroId": "tallow", "rebirths": 0.0, "bloodlines": m.bloodlines, "xpMult": 1.0, "eff": Deeds.chronicle_effects(d), "spoils": Spoils.spoil_cfg(d) })


## What a player adds to Auto: placing turrets, opening glyphs, picking spoils, discarding, calling waves.
func hands(s: Dictionary) -> void:
	for i in s.hand.size():
		var c: Dictionary = s.hand[i]
		var kind = Siege.target_kind(c.name)
		if kind == "none" or not Siege.can_afford(s, c): continue
		var done := false
		for pad in s.slots.size():
			if (kind != "slot" or s.slots[pad] == null and s.back[pad] == null) and Siege.play(s, i, float(pad)):
				done = true
				break
		if done: break
	if s.padPicks > 0.0 and Siege.candidates(s): Siege.open_pad(s, Siege.candidates(s)[0])
	while Siege.over_hand(s) > 0.0: Siege.salvage(s, 0)


func play(realm: int) -> void:
	var s := begin(realm)
	var steps := 0
	var check := 10.0
	while s.wave < LAST and steps < TOO_LONG and not s.over:
		Siege.step(s, Num.N.tick)
		steps += 1
		s.fx.clear()
		s.fort.hp = s.fort["max"]
		if s.sp.picks: Spoils.take_pick(s, 0.0, 0.0)
		if steps % 10 == 0: hands(s)
		if Siege.live(s).size() < 3 and s.queue.is_empty(): Siege.call_wave(s)
		if s.wave >= check:
			check += 10.0
			var text := Siege.save_siege(s)
			var again = Siege.load_siege(text)
			if again == null: wrong("realm %d, wave %d: the save does not load" % [realm + 1, s.wave])
			elif sorted(Siege.save_siege(again)) != sorted(text): wrong("realm %d, wave %d: the save loads different values" % [realm + 1, s.wave])
	if s.wave < LAST: wrong("realm %d: stuck or over at wave %d after %d steps" % [realm + 1, s.wave, steps])
	if not s.bossKills.has(Siege.REALM_BOSS[realm]): wrong("realm %d: %s was not beaten" % [realm + 1, Siege.REALM_BOSS[realm]])
	print("realm %d: wave %d in %d steps, beat %s" % [realm + 1, s.wave, steps, ", ".join(s.bossKills)])


func sorted(text: String) -> String:
	return JSON.stringify(JSON.parse_string(text), "", true)
