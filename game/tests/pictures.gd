extends "res://tests/kit.gd"
## Everything the rules and the code name has its picture and its sound, and enemies walk every road without a jump or a sharp turn.

## Turrets that shoot but have nothing that turns, and why.
const NO_AIM := {
	"Tide Bell": "rings outward", "Lock Keeper": "works all around", "Reef Turret": "corals on all sides", "The Great Fountain": "a round basin",
	"Brazier Tower": "a fire bowl", "Sunspire": "shines from its tip", "Bellows": "feeds its neighbours", "Glass Obelisk": "shines from its tip",
	"Bramble Post": "a living bush", "Thornback": "a living bush", "Bramble Seed": "a living plant",
	"Thistle Seed": "a living plant", "Oak Seed": "a living plant",
	"Scythe Wheel": "a flat wheel", "Elder Hedge": "a hedge", "Warden Oak": "a tree",
	"Assay Tower": "scales on a round tower", "Winding Engine": "a hoist, its hook goes down anywhere", "Donkey Engine": "a steam boiler",
	"Confluence": "a ball of water", "The Drowned King": "a king who looks at no one", "Twinfire Tower": "two fire bowls", "The Second Sun": "a sun",
	"Twin Oak": "two trees", "The World Root": "a tree" }


func go() -> void:
	compiles()
	exported()
	Art.boot()
	manifests()
	pieces()
	depth()
	signs()
	sounds()
	turning()
	roads()


## Every script, also those no other test opens.
func compiles() -> void:
	var all := files("res://", ".gd")
	none("every script compiles", all.filter(func(f): return not (load(f) as GDScript).can_instantiate()), all.size())


## The app has every file these tests load: only they stay out of it, and files the code reads as text are named in the export.
func exported() -> void:
	var preset := ConfigFile.new()
	preset.load("res://export_presets.cfg")
	ok("only the tests stay out of the app", preset.get_value("preset.0", "export_filter") == "all_resources"
		and preset.get_value("preset.0", "exclude_filter") == "tests/*")
	var with: PackedStringArray = preset.get_value("preset.0", "include_filter").split(", ")
	var find := RegEx.create_from_string("get_file_as_string\\([^#\\n]*\"[^\"\\n]*(\\.\\w+)\"")
	var read := []
	for folder in ["res://rules", "res://play", "res://menus"]:
		for file in files(folder, ".gd"):
			for m in find.search_all(FileAccess.get_file_as_string(file)): read.append(m.get_string(1))
	none("every kind of file the code reads as text is in the app", read.filter(func(kind): return not with.has("*" + kind)), read.size())


## A card whose picture has two layers has both, a shine that spares its subject, and the flat picture for small cards.
func depth() -> void:
	var there := func(f): return ResourceLoader.exists(Art.ROOT + f)
	var short := Depth.CARDS.keys().filter(func(n):
		var files := [Depth.path(n, "front"), Depth.path(n, "back"), "realm%d/cards/%s.webp" % [Art.realm_of(n), Art.slug(n)]]
		return Foil.subject(Art.slug(n)).is_empty() or not files.all(there))
	none("every card with two layers has them", short, Depth.CARDS.size())
	var deep: Control = CardFace.whole({}, "The Warwolf", "7", 486.0, Callable())
	ok("a whole card lays its subject over the frame", deep.get_children().filter(func(c): return c is Depth).size() == 2)
	deep.free()


## Says which of these are missing.
func none(what: String, missing: Array, of: int) -> void: ok("%s (%d) %s" % [what, of, missing], missing.is_empty() and of > 0)


func manifests() -> void:
	var gone := []
	var all := 0
	for kind in Art.man:
		for piece in Art.man[kind].values():
			for clip in [piece] + piece.get("clips", {}).values() + (piece.get("turn", {}).values() if kind == "props" else []):
				all += 1
				if not ResourceLoader.exists(Art.ROOT + clip.file): gone.append(clip.file)
	none("every picture named in a manifest is there", gone, all)
	for realm in Cards.REALMS.size():
		var files := ["map.webp", "hall.webp", "height.png"].filter(func(f): return not ResourceLoader.exists("res://art/realm%d/%s" % [realm + 1, f]))
		none("realm %d has its map" % (realm + 1), files, 3)
	for list in [Art.FOES, Crier.RISES, preload("res://play/play.gd").TUNE]:
		ok("each realm has its enemies' pictures, its bosses' entrance and its music", list.size() == Cards.REALMS.size())


func pieces() -> void:
	var gone := []
	for realm in Cards.REALMS.size():
		for w in range(10, 101, 10):
			var b: String = Lane.boss_at(float(realm), float(w)).name
			if not Art.man.foes.has(Art.BOSSES.get(b, b)): gone.append(b)
		for kind in Art.FOES[realm]:
			if not Lane.GAIT.has("%s:%s" % [Ledger.REALM_IDS[realm], "roped" if kind == "rope" else kind]): gone.append("speed of " + Art.FOES[realm][kind])
	for c in Cards.CARDS:
		if Art.card(c.name) == null: gone.append("card " + c.name)
		if c.type == "Turret" and Art.turret(c.name).is_empty(): gone.append("turret " + c.name)
		if c.type in ["Trap", "Monument"] and Art.prop(c.name).is_empty(): gone.append("on the map " + c.name)
	for base in Evo.FORMS: for form in Evo.forms(base): if Art.card(form.name) != Art.card(base): gone.append("form " + form.name)
	for shot in Arms.SHOT.values(): for part in ["art", "hit"]: if shot.has(part) and Art.prop(shot[part]).is_empty(): gone.append(shot[part])
	for name in Arms.TURRET:
		if Art.turret(name).is_empty(): gone.append("turret %s of the table" % name)
		if not Arms.SHOT.has(Arms.TURRET[name].get("shot", "bolt")): gone.append("the shot of " + name)
	for id in Heroes.POST: if Art.prop("hero:" + id).is_empty() or HeroCard.portrait(id) == null: gone.append(id)
	none("every boss, card, form, shot and hero has a picture", gone, Cards.CARDS.size())


func signs() -> void:
	var asked := named("\\b(?:icon|_i)\\(\"([\\w-]+)\"[,)]") + Words.GLYPHS.values() + Words.STATUS.keys()
	asked += TurretStatus.ALL.values().map(func(x): return x.icon) + Missions.ALL.map(func(x): return x.icon)
	none("every sign asked for is there", asked.filter(func(x): return not ResourceLoader.exists(Art.DIR + "icons/%s.png" % x)), asked.size())
	var marks := named("(?:_mark\\(\"|\"mark:)(\\w+)\"")
	none("every mark on an enemy is there", marks.filter(func(x): return Art.prop("mark:" + x).is_empty()), marks.size())
	var plain := Spoils.HEIRLOOMS.filter(func(h): return Art.spoil("relic", h.id) == null)
	plain += Spoils.FLASKS.filter(func(f): return Art.spoil("flask", f.id) == null)
	none("every relic and flask has its picture", plain.map(func(x): return x.id), Spoils.HEIRLOOMS.size())


func sounds() -> void:
	var asked := named("Sound\\.play\\(\"([a-z-]+)\"") + Array(preload("res://play/play.gd").TUNE).map(func(x): return "music-" + x) + Crier.NOISE.values()
	none("every sound asked for is there", asked.filter(func(x): return not ResourceLoader.exists("res://sound/%s.ogg" % x)), asked.size())


## What this pattern finds in the scripts of the app.
func named(pattern: String) -> Array:
	var find := RegEx.create_from_string(pattern)
	var out := []
	for file in files("res://play", ".gd") + files("res://menus", ".gd"):
		for m in find.search_all(FileAccess.get_file_as_string(file)): out.append(m.get_string(1))
	return out


func turning() -> void:
	var fine := { "cols": 12.0, "rows": 16.0, "turn": { "between": true } }
	var rows := range(32).map(func(i): return FieldPads.turned(fine, i / 4.0, 0))
	ok("at rest a turret has 32 directions, in their order",
		range(16).all(func(i): return rows[i * 2] == i * 12 and rows[i * 2 + 1] == 16 * 12 + i) and FieldPads.turned(fine, 7.99, 0) == 0)
	ok("and shoots in 16", FieldPads.turned(fine, 1.5, 2) == 3 * 12 + 2 and FieldPads.turned(fine, 7.9, 2) == 2)
	var stiff: Array = Art.man.turrets.keys().filter(func(t): return not NO_AIM.has(t) and not Art.turret(t).has("turn"))
	none("every turret that aims turns to its target", stiff, Art.man.turrets.size() - NO_AIM.size())
	ok("a turret faces the way it shoots", range(8).all(func(i): return is_equal_approx(Field.facing(Vector2(0, 1).rotated(i * PI / 4.0)), i)))


## In the middle of a road and at both edges of it.
func roads() -> void:
	for realm in Cards.REALMS.size():
		var road := Road.of(float(realm))
		var jumps := []
		var turns := []
		var walked := 0
		for path in RealmMap.map_of(float(realm)).paths.size():
			for lane in [-1.0, 0.0, 1.0]:
				var was := road.at(path, 100.0, lane)
				var way := Vector2.ZERO
				for i in range(1, 161):
					var at := road.at(path, 100.0 - i * 0.5, lane)
					var step := at - was
					was = at
					if step.length() < 0.01: continue  # waiting at the wall
					walked += 1
					if step.length() > 6.0: jumps.append(100.0 - i * 0.5)
					if way and absf(way.angle_to(step)) > 0.5: turns.append(100.0 - i * 0.5)
					way = step
		none("realm %d: no jump on the road" % (realm + 1), jumps, walked)
		none("realm %d: no sharp turn" % (realm + 1), turns, walked)
