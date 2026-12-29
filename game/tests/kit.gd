extends SceneTree
## What every test stands on. A test overrides go() and says what it expects with ok(). It fails by itself on any engine or script
## error, when it stops before its end and when it takes too long. It plays in a new, empty save folder that goes away afterwards.
## Names nothing that draws, so the tests of the rules run without the pictures.

## Hears every error of the engine and of a script, also those that print nothing a test would look at.
class Ears extends Logger:
	var heard: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, why: String, _notify: bool, type: int, trace: Array[ScriptBacktrace]) -> void:
		if type == ERROR_TYPE_WARNING: return
		var at := "%s:%d" % [file, line]
		for t in trace: if t.get_frame_count(): at = "%s:%d" % [t.get_frame_file(0), t.get_frame_line(0)]
		_lock.lock()
		heard.append("%s %s (%s)" % [code, why, at])
		_lock.unlock()

const STAND := 1e12  ## health that no fight uses up

var ears := Ears.new()
var limit := 600.0  ## seconds on the clock before a test counts as stuck
var quiet := false  ## for tests with thousands of checks: print only what is wrong
var checks := 0
var bad := 0
var _done := false


func _initialize() -> void:
	OS.add_logger(ears)
	var old := OS.get_user_data_dir()
	ProjectSettings.set_setting("application/config/name", "Rekindle test %d" % OS.get_process_id())
	_same_folders(old, OS.get_user_data_dir())
	boot()
	@warning_ignore("redundant_await")  # it is one in most tests
	await go()
	finish()


## What must be ready before the test begins.
func boot() -> void: J.boot()


## The test itself.
func go() -> void: pass


func _process(_dt: float) -> bool:
	if not _done and Time.get_ticks_msec() > limit * 1000.0:
		ok("done within %d seconds" % limit, false)
		finish()
	return false


func finish() -> void:
	if _done: return
	_done = true
	for e in ears.heard.slice(0, 20): print("WRONG error: ", e)
	bad += ears.heard.size()
	print("%s: %d checks, %d WRONG" % [get_script().resource_path.get_file().get_basename(), checks, bad])
	quit(1 if bad or not checks else 0)


func _finalize() -> void:
	if not _done:
		print("WRONG: stopped before its end")
		quit(1)
	_remove(OS.get_user_data_dir())


## The engine keeps folders of its own beside the saves and expects them to be there.
func _same_folders(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for inside in DirAccess.get_directories_at(from): _same_folders(from.path_join(inside), to.path_join(inside))


func _remove(folder: String) -> void:
	for inside in DirAccess.get_directories_at(folder): _remove(folder.path_join(inside))
	for file in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)


# ---------- what a test says ----------

## Gives back `yes`, so a test can leave a part it can't reach: if not ok("a Trap stands", pad >= 0): return
func ok(what: String, yes: bool) -> bool:
	checks += 1
	if not yes: bad += 1
	if not yes or not quiet: print("ok   " if yes else "WRONG ", what)
	return yes


## Every file with this ending in a folder and the folders inside it.
func files(folder: String, ending: String) -> Array:
	var out := []
	for file in DirAccess.get_files_at(folder): if file.ends_with(ending): out.append(folder.path_join(file))
	for inside in DirAccess.get_directories_at(folder): out += files(folder.path_join(inside), ending)
	return out


func near(a: float, b: float, by := 0.02) -> bool: return absf(a - b) <= maxf(0.001, absf(b) * by)


# ---------- a siege to try things in ----------

## A quiet siege: no hero, no bot, always the same deal. It has begun, but its clocks stand still: nothing comes that the test
## doesn't call for (call_wave). Six pads are on the map. `more` changes any of it.
func siege(more := {}) -> Dictionary:
	var s := ready(more)
	open_pads(s, 6)
	s.begun = true
	s.still = true
	return s


## The same siege before the player calls it.
func ready(more := {}) -> Dictionary:
	return Siege.new_siege(J.mix([{ "seed": 5.0, "level": 20.0, "deck": J.copy(Cards.STARTER_DECK), "hero": false, "autoplay": false,
		"realm": 0.0,
		"spoils": J.mix([Spoils.spoil_cfg(Dynasty.new_dynasty()), { "noDraft": true }]) }, more]))


## The same with every building place open, and damage as written on the cards.
func bench(more := {}) -> Dictionary:
	var s := siege(J.mix([{ "level": 40.0, "deck": ["Archer Loft"] }, more]))
	s.mult = 1.0
	s.mana = 99.0
	open_pads(s)
	return s


## Pads without a bonus, on places spread over the map: 9 on the road, 7 or more beside it.
func open_pads(s: Dictionary, most := 99) -> void:
	for at in RealmMap.map_of(s.realm).old.slice(s.padIds.size(), most): Pads.add(s, RealmMap.closest(s.realm, at, at.on, s.padIds), "plain")


## The next 20 seconds begin, and enemies come. The Danger is the number of these rounds, as if they had all been beaten.
func call_wave(s: Dictionary) -> void:
	s.danger = s.wave + 1.0
	Flow.round_(s)
	Waves.band(s)


## Plays this card on a pad, a spell on the first enemy, anything else on nothing.
func give(s: Dictionary, card: String, pad := -1) -> bool:
	s.hand = [Fx.inst(s, card)]
	s.mana = 99.0
	var fx: Dictionary = Fx.of(s, card)
	var aim: Variant = null
	if fx.get("aim"): aim = Lane.ep(s, s.enemies[0])
	if fx.k == "spell": return CardPlay.play(s, 0, -1.0, aim)
	return CardPlay.play(s, 0, float(pad)) if pad >= 0 else CardPlay.play(s, 0)


func empty_pads(s: Dictionary) -> Array:
	return range(s.slots.size()).filter(func(i): return s.slots[i] == null and s.back[i] == null)


## Builds a card on the first empty pad that takes it. Gives the pad, or -1.
func put(s: Dictionary, card: String) -> int:
	for i in empty_pads(s): if give(s, card, i): return i
	return -1


## The empty pad that is best for this card, or -1.
func free_site(s: Dictionary, card: String) -> int:
	var best := -1
	for i in empty_pads(s): if best < 0 or Bot.pad_score(s, i, card) > Bot.pad_score(s, best, card): best = i
	return best


## Builds a card there. Gives the pad, or -1.
func put_best(s: Dictionary, card: String) -> int:
	var best := free_site(s, card)
	return best if best >= 0 and give(s, card, best) else -1


## A Trap that is active already.
func trap(s: Dictionary, card: String) -> int:
	var i := put_best(s, card)
	if not ok("%s can be built" % card, i >= 0): return i
	if not Fx.trap_on(s.back[i]): Board.activate(s, s.back[i], i, "armed")
	s.back[i].erase("fresh")
	return i


## Only these enemies, one for each entry, made from one the game itself sends. With "stay" run() holds an enemy in its place.
func foes(s: Dictionary, each: Array, all := {}) -> Array:
	call_wave(s)
	while s.enemies.is_empty():
		if s.over: ok("a siege that has fallen gets no enemies", false); finish(); return []
		Siege.step(s)
	var one: Dictionary = s.enemies[0]
	for k in ["rope", "burrowAt", "burrowTo"]: one.erase(k)
	s.queue.clear()
	s.enemies.clear()
	s.sp.won = []
	s.sp.picks = []
	for i in each.size():
		var e: Dictionary = J.mix([one.duplicate(true),
			{ "id": 100.0 + i, "hp": STAND, "max": STAND, "atk": 0.0, "path": 0.0, "el": "Neutral", "boss": null, "elite": null, "swift": false,
			"armoured": false, "ranged": false }, all, each[i]])
		if not each[i].has("wasY"): e.wasY = e.y
		s.enemies.append(e)
	return s.enemies


## Enemies that hit back a little.
func crowd(s: Dictionary, each: Array) -> Array: return foes(s, each, { "hp": 1e9, "max": 1e9, "atk": 1.0 })


## n enemies that stand still at this place on the road.
func standing(s: Dictionary, y: float, n := 1, more := {}) -> Array:
	return foes(s, range(n).map(func(_i): return { "y": y, "stay": y, "spd": 0.0, "speed": 0.0 }), more)


## n enemies that walk on from this place.
func walking(s: Dictionary, y: float, n := 1, more := {}) -> Array:
	return foes(s, range(n).map(func(_i): return { "y": y }), more)


## Where the road comes closest to this pad.
func beside(s: Dictionary, pad: int) -> float:
	var gap := func(y: float) -> float: return RealmMap.gap(Lane.ep(s, { "path": 0.0, "y": y, "x": 0.0, "lat": 0.0 }), Lane.pad_at(s, pad), Num.N.laneWidth)
	var best := 50.0
	for y in range(5, 90): if gap.call(y) < gap.call(best): best = y
	return best


func run(s: Dictionary, secs: float) -> void:
	for i in roundi(secs / Num.N.tick):
		for e in s.enemies: if e.has("stay"): e.y = e.stay
		Siege.step(s)


# ---------- heroes ----------

## A castle with a hero of this rank.
func led(id: String, realm := 0.0, rank := 5) -> Dictionary:
	var s := siege({ "realm": realm })
	s.hero.on = true
	s.heroId = id
	s.hero.before = Heroes.RANKS[id][rank - 1]
	Heroes.home(s)
	return s


## Steps in which neither the hero nor the fortress falls.
func steps(s: Dictionary, n: int) -> void:
	for i in n:
		s.hero.hp = maxf(s.hero.hp, s.hero.max * 0.5)
		s.fort.hp = s.fort.max
		Siege.step(s)
