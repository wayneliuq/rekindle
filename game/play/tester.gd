class_name Tester
extends Control
## The tester menu: any wave, level, realm, card and purse at a tap. Only builds with the feature "tester" have it
## (.github/workflows/testflight.yml checks which do).
## Testing happens on a castle of its own, in files of its own. The player's castle and its copy in iCloud are not touched, and
## "Your castle" goes back to them.

const KEY := "rekindle-tester"  ## is a test running
const REAL := ["rekindle-v1", "rekindle-siege-v1"]  ## the castle and its siege
const TEST := ["rekindle-test-v1", "rekindle-test-siege-v1"]
const LAST := 999.0  ## the highest wave to go to
## What remembers a wave by its number. A jump moves these along, so a Trap that needs two more waves still needs two.
const WAVES := {
	"siege": ["start", "salvWave", "freshWave", "echoWave", "reflexW", "firstSpellW", "chainDrawW", "shuffleWave", "midIce"],
	"spoils": ["dareNext", "towerWave", "echoWave", "spoilWave"],
	"pad": ["armAt", "sowAt", "builtW", "coolW", "gateW", "buttW", "firmTo"],
	"list": ["from", "until", "w", "to"],
}

static var allowed := OS.has_feature("tester") or OS.has_feature("editor")
static var on := false
static var safe := false  ## the test castle can't fall

var play: Control
var sheet := Sheet.new()
var pill := PanelContainer.new()
var _word := Look.label("Test", 34, Look.PAPER, Look.bold)
var _held := false
var _speed := false  ## the button shows how fast the game runs
var _slowest := 0.0  ## the longest frame since the last reading, in seconds
var _next := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	visible = allowed
	pill.mouse_filter = MOUSE_FILTER_IGNORE
	pill.position = Vector2(84, 50)  # beside the camera, where no screen has anything
	pill.add_child(_word)
	add_child(pill)
	add_child(sheet)


## Which castle is played: before anything is loaded.
func boot() -> void:
	var was = J.parse(J.nn(J.load_text(KEY), "null")) if allowed else null
	safe = was is Dictionary and was.get("safe") == true
	Store.test(was.get("full") if was is Dictionary and was.get("on") == true else null)
	_use(was is Dictionary and was.get("on") == true)


func _use(test: bool) -> void:
	on = test
	if not on: Store.test(null)
	var keys: Array = TEST if on else REAL
	Dynasty.KEY = keys[0]
	Dynasty.SIEGE_KEY = keys[1]
	Cloud.on = Cloud.HERE and not on
	Cloud.waiting = {}  # the castle it is about asks again
	pill.add_theme_stylebox_override("panel", Look.box(Look.GOLD if on else Color(Look.INK, 0.8), Color(Look.BRONZE, 0.9), 2, 30, 14))
	_word.add_theme_color_override("font_color", Color("2a1a08") if on else Look.PAPER)


func _keep() -> void:
	J.save_text(KEY, J.json({ "on": on, "safe": safe, "full": Store.pretend }))


## The full game, bought or not, on the test castle.
func _full(owned: bool) -> void:
	Store.test(owned)
	_keep()


## The button works over everything, the tutorial too.
func _input(ev: InputEvent) -> void:
	if not allowed or sheet.visible or not (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT): return
	var over := pill.get_global_rect().grow(20).has_point(ev.position)
	if ev.pressed: _held = over
	if not _held: return
	get_viewport().set_input_as_handled()
	if ev.pressed: return
	_held = false
	if over: open()


## How many frames a second, and how long the slowest of the last half second took.
func _process(dt: float) -> void:
	if not _speed: return
	_slowest = maxf(_slowest, dt)
	_next -= dt
	if _next > 0.0: return
	_word.text = "%d fps, %d ms" % [roundi(Engine.get_frames_per_second()), ceili(_slowest * 1000.0)]
	_slowest = 0.0
	_next = 0.5


func _show_speed() -> void:
	_speed = not _speed
	_word.text = "Test"
	pill.reset_size.call_deferred()


# ---------------- the two castles ----------------
## Starts a test: from = "copy" of the castle played now, a "new" one, or "" for the test castle that was left.
func begin(from := "") -> void:
	if not allowed: return
	if not on:
		play.write()
		play._to_cloud()
	var castle := J.json(play.d) if from == "copy" else ""
	var s: Dictionary = play.s
	var siege := SiegeSave.write(s) if from == "copy" and play.ended.is_empty() and not s.over else ""
	_use(true)
	if from:
		for k in TEST: J.erase_text(k)
		safe = false
	if castle: J.save_text(TEST[0], castle)
	if siege: J.save_text(TEST[1], siege)
	_switch()


## Back to the player's own castle, as it was left.
func leave() -> void:
	if not on: return
	play.write()
	_use(false)
	_switch()
	flash_("Your castle", "Testing is over")


func _switch() -> void:
	_keep()
	sheet.close()
	for m in [play.sheet, play.tip]: m.close()
	if play.castle.visible: play.castle.close()
	play.drag.cancel()
	play.crier.forget_news()
	play.paused = false
	play._load()
	play.start_siege(true)
	play._income()
	play.write()


func flash_(big: String, small := "") -> void:
	play.flash(big, small, Look.GOLD)


# ---------------- the menu ----------------
func open() -> void:
	if not allowed: return
	Sound.play("tap")
	play.drag.cancel()
	_draw_page()
	play.refresh()  # a tutorial step makes room


func _draw_page() -> void:
	var at: int = sheet.scrolled()
	sheet.page()
	if on: _tools()
	else: _start()
	await get_tree().process_frame
	sheet.scroll_to(at)


func _start() -> void:
	sheet.head("Tester menu")
	sheet.say("Testing uses a separate castle. Your castle and iCloud stay as they are.", 40)
	if J.load_text(TEST[0]) != null: sheet.act(Look.button("Go on testing", begin))
	sheet.row([Look.button("Copy my castle", begin.bind("copy")), Look.button("New castle", begin.bind("new"))])


func _tools() -> void:
	var d: Dictionary = play.d
	var s: Dictionary = play.s
	sheet.head("Tester menu")
	if play.ended.is_empty():
		_step("Next wave", s.wave + 1.0, func(n: float): jump(s, s.wave + 1.0 + n))
		var boss: float = floorf((s.wave + 1.0) / 10.0) * 10.0 + 10.0
		_row([["Boss %s" % J.s(boss), func(): jump(s, boss)], ["Boss 100", func(): jump(s, 100.0)], ["Win wave", func(): win(s)],
			["Fall", func(): sheet.close(); Siege.fall(s)]])
		_row([["@mana", "Full", func(): s.mana = maxf(s.mana, s.manaMax)], ["@cards", "+1", func(): Piles.draw_one(s)],
			["@spoils", "Spoil", func(): spoil(d, s, false)], ["Relic", func(): spoil(d, s, true)]])
	sheet.add(Parts.switch_("The castle can't fall", safe, _then(func():
		safe = not safe
		s.cantFall = safe
		_keep())))
	sheet.add(Parts.switch_("Show the speed", _speed, _then(_show_speed)))
	sheet.add(Parts.switch_("Full game", Dynasty.full, _then(func():
		_full(not Dynasty.full)
		play.gate())))
	_step("Level", d.level, func(n: float): power(d, s, d.level + n, d.meta.rebirths))
	_step("Reincarnations", d.meta.rebirths, func(n: float): power(d, s, d.level, d.meta.rebirths + n), [-1.0, 1.0])
	_title("New castle in")
	var realms := range(Cards.REALMS.size()).map(func(r): return [str(r), Words.realm(r).name, "", ""])
	sheet.add(Parts.choices(realms, J.s(s.realm), func(r: String): realm(r.to_float())))
	_title("Purse")
	_row([["@embers", "+10k", func(): d.embers += 10000.0], ["@shards", "+1k", func(): d.meta.shards += 1000.0],
		["@spoils", "+10", func(): d.meta.wonPacks += 10.0], ["Empty", func():
		d.embers = 0.0
		d.meta.shards = 0.0
		d.meta.wonPacks = 0.0
		d.meta.freePack = false]])
	_title("Open")
	_row([["Menus", func(): menus(d)],
		["Realms", func(): _full(true); d.meta.realms = float(Cards.REALMS.size())], ["Cards", func(): cards(d)], ["Heroes", func(): heroes(d)]])
	_title("Finish")
	_row([["Research", func(): if d.meta.job: d.meta.job.ends = 0.0], ["Missions", func(): missions(d, s)],
		["8 hours away", func(): d.lastSeen -= 8.0 * 3600000.0; sheet.close()]])
	sheet.row([Look.button("Start over", _over), Look.button("Your castle", leave)])


func _over() -> void:
	sheet.page()
	sheet.head("Start over")
	sheet.say("The test castle is replaced by a new one.", 40)
	sheet.row([Look.button("Back", _draw_page), Look.button("New castle", begin.bind("new"))])


func _title(words: String) -> void:
	sheet.add(Look.label(words, 40, Look.GOLD, Look.bold))


## Runs `act`, then shows what it changed: here, on the map and in the menus behind.
func _then(act: Callable) -> Callable:
	return func():
		act.call()
		var c: Castle = play.castle
		play.check_research()
		play.refresh()
		play.write()
		if c.visible:
			c.renew()
			c.refresh()
		if sheet.visible: _draw_page()


## Buttons side by side: [words or "@icon"..., what it does].
func _row(list: Array) -> void:
	var h := Parts.line([], 14)
	for it in list: h.add_child(Parts.grow(Look.deal(it.slice(0, -1), _then(it[-1]), false, 36)))
	sheet.add(h)


## A number with steps down and up.
func _step(words: String, now: float, act: Callable, steps := [-10.0, -1.0, 1.0, 10.0]) -> void:
	var h := Parts.line([], 14)
	var mid := Parts.column(0)
	for l in [[J.s(now), 60, Look.PAPER], [words, 32, Look.DIM]]:
		var x := Look.label(l[0], l[1], l[2], Look.bold)
		x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mid.add_child(x)
	for n in steps:
		if n > 0.0 and mid.get_parent() == null: h.add_child(mid)
		var b := Look.button(("+" if n > 0.0 else "−") + J.s(absf(n)), _then(act.bind(n)))
		b.custom_minimum_size.x = 170
		h.add_child(b)
	sheet.add(h)


# ---------------- what the buttons do ----------------
## Clears the road and makes `to` the next wave. Buildings, cards, mana and spoils stay.
static func jump(s: Dictionary, to: float) -> void:
	to = clampf(to, 1.0, LAST)
	var by: float = to - 1.0 - s.wave
	clear_road(s)
	_move(s, WAVES.siege, by)
	_move(s.sp, WAVES.spoils, by)
	for on_ in s.slots + s.back: if on_ != null: _move(on_, WAVES.pad, by)
	for list in [s.lasting, s.matches, s.fires, s.walk]: for l in list: _move(l, WAVES.list, by)
	for k in s.onceW: s.onceW[k] += by
	s.wave = to - 1.0
	s.aheadTo = 1.0  # neither the question where to start nor the one about Omens comes any more
	s.ahead = null
	s.askOmen = false
	s.plans = []
	s.plan = null
	Waves.refill_plans(s)


static func _move(on_: Dictionary, keys: Array, by: float) -> void:
	for k in keys: if on_.get(k) is float and on_[k] > -1.0: on_[k] += by


static func clear_road(s: Dictionary) -> void:
	for list in ["enemies", "queue", "lobs"]: s[list] = []
	s.hedge = null
	for k in ["wg", "road"]: s[k] = {}
	s.sp.won = []
	s.sp.dareWave = 0.0
	s.batch = { "total": 0.0 }


## Kills everything on the road the way a turret would, so the wave pays and its spoils come.
static func win(s: Dictionary) -> void:
	for turn in 8:  # some split, some stand up again
		var list: Array = (s.enemies + s.queue).filter(func(e): return not e.dead)
		if list.is_empty(): return
		for e in list: if not e.has("id"): e.merge({ "id": J.post(s, "eid", 1.0), "foe": Ledger.foe_id(s.realm, e) })  # not on the road yet
		s.enemies = list
		s.queue = []
		for e in list: if not e.dead: Hurt.kill(s, e)
	for e in s.enemies: e.dead = true


static func spoil(d: Dictionary, s: Dictionary, relic: bool) -> void:
	if s.sp.cfg == null or relic and s.sp.cfg.heirs.is_empty():
		_open_spoils(d)
		s.sp.cfg = Spoils.spoil_cfg(d)
	Spoils.offer_spoils(s, "hoard" if relic else "wave", s.wave)


## Another level or number of reincarnations, at once in this siege too: damage and all health follow.
static func power(d: Dictionary, s: Dictionary, level: float, rebirths: float) -> void:
	rebirths = clampf(rebirths, 0.0, 99.0)
	var more: float = rebirths - d.meta.rebirths
	d.meta.rebirths = rebirths
	d.bloodXp = 1.0 + 0.5 * rebirths + 0.1 * d.bankedLevels if rebirths else 1.0
	d.level = clampf(level, 0.0, Meta.level_cap(d.meta))
	d.xp = 0.0
	if Meta.points_free(d.meta, d.level) < 0.0: d.meta.skills = {}
	if s.over: return
	var was := Fx.hp_scale(s)
	var part: float = s.fort.hp / s.fort.max
	var bare: float = s.fort.max - Board.walls(s)
	var walls := Board.worths(s, s.back)
	s.mult *= Num.dmg_mult(d.level) / Num.dmg_mult(s.level) * J.pw(Num.heritage_dmg(), more)
	s.fortMult *= J.pw(Num.heritage_hp(), more)
	s.level = d.level
	s.xpMult = d.bloodXp
	var by := Fx.hp_scale(s) / was
	Board.rewall(s, walls)
	s.fort.max = J.rnd(bare * by) + Board.walls(s)
	s.fort.hp = s.fort.max * part
	for k in ["hp", "max"]: s.hero[k] *= by
	Board.retower(s, by)


## A new castle in this realm. The one left behind pays nothing.
func realm(r: float) -> void:
	var d: Dictionary = play.d
	if r >= Dynasty.FREE_REALMS and not Dynasty.full: _full(true)
	d.meta.realms = maxf(d.meta.realms, r + 1.0)
	d.realm = r
	d.castleIx = 0.0
	sheet.close()
	if play.castle.visible: play.castle.close()
	play.next_castle()


static func _open_spoils(d: Dictionary) -> void:
	for it in [["b", 1.0], ["b:Hullgrim", 1.0], ["sp:heir", 3.0]]: Ledger.top(d.led.life, it[0], it[1])


## Everything the first hours open one by one.
func menus(d: Dictionary) -> void:
	d.sieges = maxf(d.sieges, 2.0)
	Dynasty.number(d, play.s)  # or the siege being fought would count as paid
	d.meta.emberEarned = maxf(d.meta.emberEarned, Meta.RESEARCH_UNLOCK)
	_open_spoils(d)
	play.skip_lessons()
	play.s.sp.cfg = Spoils.spoil_cfg(d)
	Missions.refresh(d, play.s)


static func cards(d: Dictionary) -> void:
	for c in Cards.CARDS: if not c.get("token") and not c.get("hero"): d.meta.owned[c.name] = Num.N.maxCopies


static func heroes(d: Dictionary) -> void:
	for h in Meta.for_sale(): while Meta.hero_price(d.meta, h.id): Meta.buy_hero(d.meta, h.id)


static func missions(d: Dictionary, s: Dictionary) -> void:
	for list in Missions.PAY: for m in d.missions[list]: if m != null: m.have = Missions.MISSION[m.id].n
	Missions.check(d, s)
