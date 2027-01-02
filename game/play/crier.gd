class_name Crier
extends Control
## Everything the game says over the map by itself: the large banner, one line of news over the wall, and what heroes say.
## `play` is play.gd.

## What happened -> its sound.
const NOISE := { "swell": "perk", "tide": "perk", "blaze": "perk", "harvest": "perk", "snap": "perk", "stoke": "perk", "boss": "boss",
	"trap": "trap", "evolve": "perk", "lost": "lost", "down_pad": "lost", "eshot": "harpoon",
	"balk": "perk", "fog": "water-spell", "swallow": "crash", "hook": "harpoon", "smash": "crash", "unchain": "crash", "act": "boss", "steal": "rip",
	"loot": "claim", "flood": "water-spell", "drown": "water-spell", "called": "water-spell", "gulp": "crash", "burstout": "build",
	"trip": "crash", "dash": "rip", "shed": "crash", "mirror": "perk", "crack": "crash", "bite": "rip", "heatwave": "perk", "noon": "boss",
	"charge": "rip", "toss": "crash", "crow": "rip", "crowoff": "claim", "tear": "crash", "spill": "claim", "hedgeup": "build", "hedgecut": "crash",
	"step": "rip", "shell": "build", "lift": "trap", "locked": "trap", "slide": "crash", "collapse": "crash", "shaft": "crash", "ring": "perk",
	"shaftdown": "crash", "whistle": "harpoon" }
const RISES := ["A boss rises from the shallows", "A boss rises from the glass", "A boss breaks through the hedge", "A boss comes up from the mine"]

const OVER := 72  ## the banner lies on top of every page

var play: Control
var banner := VBoxContainer.new()
var line := PanelContainer.new()  ## what a hero says
var news := PanelContainer.new()
var pause: Label  ## stands on the map while the siege is paused; before it begins, the map says how to begin
var _told: Array = []  ## lines a hero still has to say
var _line_t := 0.0
var _news: Array = []  ## deeds just done, waiting for their line on screen
var _news_t := 0.0
var _until := 0.0  ## the banner is read until then
var _tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	banner.mouse_filter = MOUSE_FILTER_IGNORE
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.draw.connect(_ground)
	line.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.92), Color.TRANSPARENT, 0, 30, 28))
	line.visible = false
	line.gui_input.connect(func(ev): if Look.let_go(ev): _line_done())
	news.add_theme_stylebox_override("panel", Look.box(Color(Look.PANEL, 0.95), Look.GOLD, 3, 22, 18))
	news.mouse_filter = MOUSE_FILTER_IGNORE
	news.modulate.a = 0.0
	pause = Look.label("Game is paused", 84, Look.PAPER, Look.title)
	_outline(pause)
	pause.visible = false
	for n in [pause, banner, line, news]: add_child(n)


## Shows what waits, once nothing else needs the player.
func tick(real: float) -> void:
	pause.visible = play.paused and play.s.begun and play.ended.is_empty() and not play.covered()
	_tell_news(real)
	_tell_line(real)


# ---------------- the banner ----------------
## A line across the map that fades by itself.
func flash(big: String, small: String, color := Look.PAPER, stay := 1.5) -> void:
	Look.clear(banner)
	banner.z_index = 0
	for l in [[big, 92, color, Look.title], [small, 40, Look.PAPER, Look.bold]]:
		if not l[0]: continue
		var x := Look.label(l[0], l[1], l[2], l[3])
		x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_outline(x)
		banner.add_child(x)
	banner.modulate.a = 0.0
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2.ONE * (1.0 if Prefs.v.calm else 0.86)
	if _tween: _tween.kill()
	_tween = create_tween()
	_tween.tween_property(banner, "modulate:a", 1.0, 0.15)
	_tween.parallel().tween_property(banner, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_interval(stay)
	_tween.tween_property(banner, "modulate:a", 0.0, 0.4)
	_until = Time.get_ticks_msec() + 200.0 + stay * 1000.0


## Words in the middle that can be read on any ground.
func _outline(x: Label) -> void:
	x.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	x.add_theme_constant_override("outline_size", 18)
	x.add_theme_color_override("font_outline_color", Color(0.02, 0.05, 0.08, 0.9))


## The same over whatever page is open, on a dark ground so that nothing behind the words disturbs them.
func over(big: String, small: String, color := Look.PAPER, stay := 3.0) -> void:
	flash(big, small, color, stay)
	banner.z_index = OVER
	banner.queue_redraw()


func _ground() -> void:
	if banner.z_index == OVER: banner.draw_style_box(Look.flat(Color(Look.INK, 0.94), Look.GOLD, 3, 30), Rect2(Vector2.ZERO, banner.size).grow(44))


## Is a banner being read? Nothing opens over it by itself.
func busy() -> bool:
	return Time.get_ticks_msec() <= _until


## What happened in the battle, in words and sounds.
func eat(ev: Dictionary) -> void:
	if NOISE.has(ev.e): Sound.play(NOISE[ev.e])
	if ev.e in ["swell", "blaze", "harvest", "snap", "spend"]: play.hud.glow("aff")
	match ev.e:
		"say": flash(ev.title, ev.text)
		"trap": if not Epic.is_epic(ev.name): play.field.effects.word(play.field.pad_art(int(ev.pad)) - Vector2(0, 14), "Active", Look.GOLD)
		"leveled": for pad in ev.pads: play.field.effects.word(play.field.pad_art(int(pad)) - Vector2(0, 14), "+1 level", Look.GOLD)
		"swell": flash(Words.PERKS.Water.name + "!", "Every card in your hand costs 1 less")
		"blaze": _perk(Words.PERKS.Fire.name + "!", Words.PERKS.Fire)
		"harvest": _perk(Words.PERKS.Earth.name + "!", Words.PERKS.Earth)
		"snap": _perk("%s Affinity spent" % J.s(Frost.SNAP_EVERY), Words.SNAP)
		"stoke": flash("Stoke", "This card gives %s levels" % J.s(ev.levels) if ev.levels > 1.0 else "This card's effects are %s× stronger" % J.s(ev.x), Words.PERKS.Fire.color)
		"boss_soon": play.warning.begin(ev.name, ev.left, _beaten(ev.name))
		"boss": _boss(ev)
		"act": _act(ev)
		"trophy": _trophy(ev)
		"danger": _danger(ev)
		"bossdown": _boss_down(ev)
		"elite": flash("An elite comes", "Beat this one for a spoil" if play.s.sp.cfg != null else "Stronger than the others", Look.GOLD)
		"surge": flash("A rush of enemies", "", Look.CORAL)
		"todeck": flash(ev.name, "Added to your deck")
		"hero": _hero(ev)


func _perk(title: String, perk: Dictionary) -> void:
	flash(title, perk.what[0].to_upper() + perk.what.substr(1), perk.color)


## Was this boss ever beaten, in this siege or any before, in this life or another?
func _beaten(boss: String) -> bool:
	return Ledger.read(play.d.led.life, "b:" + boss, play.s.led) > 0.0


func _boss(ev: Dictionary) -> void:
	if not play.warning.told(ev.name):  # there was no time to warn of it
		play.warning.begin(ev.name, 0.0, _beaten(ev.name))
		return
	var b: Dictionary = Lane.boss_at(play.s.realm, play.s.bossAt)
	flash(ev.name, RISES[play.s.realm] + (", Swift" if b.get("swift") else "") + (", Armoured" if b.get("armoured") else ""), Look.CORAL)
	Prefs.buzz(60)


## A health bar of a realm boss is empty: the next act.
func _act(ev: Dictionary) -> void:
	var does: Dictionary = Bosses.does(ev)[ev.what]
	flash(does.act, does.say, Look.CORAL)
	Prefs.buzz(60)


## What a realm boss leaves, once it was read that it is dead.
func _trophy(ev: Dictionary) -> void:
	var s: Dictionary = play.s
	await get_tree().create_timer(1.8).timeout
	if not is_same(s, play.s): return
	flash(Spoils.HEIR[ev.id].name, Spoils.HEIR[ev.id].text, Look.GOLD)
	Sound.play("claim")


## Enemies get stronger, and what that pays flies to its counters.
func _danger(ev: Dictionary) -> void:
	if ev.sparks >= 1.0 and not play.covered(): play.hud.sparks(play.hud.zone("next").get_center() - Vector2(0, 60), mini(4, ceili(ev.sparks)))


func _boss_down(ev: Dictionary) -> void:
	Sound.play("boss-dead")
	flash("%s is dead" % ev.name, "", Look.GOLD)
	_until += 2000.0 if ev.name in Lane.REALM_BOSS else 900.0  # its fall is seen before any page opens


func _hero(ev: Dictionary) -> void:
	var hero := Words.hero(play.s.heroId)
	if ev.what == "home": speak(Words.titled(play.s.heroId), hero.lines.home)
	elif ev.what == "rank":
		flash("%s: rank %d" % [hero.name, ev.n], "New power: " + hero.skills[ev.n - 1].name, Look.GOLD)
		Sound.play("learn")


# ---------------- news ----------------
## One short line at a time, over the row on the fortress wall.
func report(icon: String, words: String) -> void:
	_news.append([icon, words])


func forget_news() -> void:
	_news.clear()


func _tell_news(real: float) -> void:
	_news_t -= real
	if not _news or _news_t > 0.0 or play.held(): return
	var n: Array = _news.pop_front()
	_news_t = 3.0
	Look.clear(news)
	news.add_child(Parts.line([Look.icon(n[0], 46), Look.label(n[1], 38, Look.PAPER, Look.bold)]))
	news.size = Vector2.ZERO
	news.position = Vector2((size.x - news.get_combined_minimum_size().x) * 0.5, play.hud.row.top() - 100.0)
	var tw := create_tween()
	tw.tween_property(news, "modulate:a", 1.0, 0.2)
	tw.tween_interval(2.2)
	tw.tween_property(news, "modulate:a", 0.0, 0.4)


# ---------------- what heroes say ----------------
## One line at a time, over the map. It leaves by itself or at a tap, and waits while something else needs the player.
func speak(who: String, words: String) -> void:
	_told.append([who, words])


func hush() -> void:
	_told.clear()
	_line_done()


func _line_done() -> void:
	_line_t = 0.0
	line.visible = false


func _tell_line(real: float) -> void:
	if play.held() or play.guide.visible:
		line.visible = false
		return
	if _line_t <= 0.0:
		if _told.is_empty(): return
		var t: Array = _told.pop_front()
		_line_t = 3.0 + t[1].length() * 0.045
		Look.clear(line)
		var v := Parts.column(10)
		v.add_child(Look.label(t[0], 36, Look.GOLD, Look.bold))
		v.add_child(Look.rich(t[1], 38))
		line.add_child(v)
	_line_t -= real
	line.visible = _line_t > 0.0
	line.modulate.a = clampf(_line_t * 3.0, 0.0, 1.0)
	line.position = Vector2(Look.EDGE, 350)
	line.size = Vector2(size.x - Look.EDGE * 2, 0)
