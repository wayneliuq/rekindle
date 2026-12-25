extends SceneTree
## Replays what the web game recorded (parity/golden) through the ported rules and compares every number.
##   godot --headless --path game -s tests/parity.gd -- [maths|shop|cards|screens|sieges|dynasties] [first] [count]
## Ends with exit code 1 when anything differs.

const THINK := 1.5
const CLOSE := 1e-9  ## numbers may differ in their last digits: languages round powers differently
var bad := 0
var worst := 0.0
var exact := 0
var near := 0


func _init() -> void:
	J.boot()
	Siege.one_pace = true
	var a := OS.get_cmdline_user_args()
	var what := a[0] if a.size() > 0 else "all"
	var from := int(a[1]) if a.size() > 1 else 0
	var count := int(a[2]) if a.size() > 2 else 100000
	var t0 := Time.get_ticks_msec()
	if what in ["all", "maths"]: maths(gold("maths"))
	if what in ["all", "shop"]: shop(gold("shop"))
	if what in ["all", "cards"]: cards(gold("cards"))
	if what in ["all", "screens"]: screens(gold("screens"))
	if what in ["all", "sieges"]: sieges(gold("sieges").slice(from, from + count))
	if what in ["all", "dynasties"]: dynasties(gold("dynasties").slice(from, from + count))
	print("%s: %d numbers identical, %d within %s, %d WRONG (%.1f s)" % [what, exact, near, String.num_scientific(worst), bad, (Time.get_ticks_msec() - t0) / 1000.0])
	quit(1 if bad else 0)


func gold(name: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://") + "../parity/golden/" + name + ".json"))


## Compares deeply; returns the first difference, or "".
func diff(got: Variant, want: Variant, at := "") -> String:
	if want is Dictionary:
		if not (got is Dictionary): return "%s: got %s, want a table" % [at, got]
		for k in want:
			var d := diff(got.get(k), want[k], at + "." + k)
			if d: return d
		for k in got:
			if not want.has(k) and got[k] != null and not (got[k] is Callable): return "%s.%s: extra, %s" % [at, k, got[k]]
		return ""
	if want is Array:
		if not (got is Array) or got.size() != want.size(): return "%s: got %s, want %s" % [at, got, want]
		for i in want.size():
			var d := diff(got[i], want[i], "%s[%d]" % [at, i])
			if d: return d
		return ""
	if want is float and (got is float or got is int):
		if got == want:
			exact += 1
			return ""
		var off := absf(got - want) / maxf(1.0, absf(want))
		if off < CLOSE:
			near += 1
			worst = maxf(worst, off)
			return ""
		return "%s: got %s, want %s" % [at, String.num(got, 12), String.num(want, 12)]
	return "" if typeof(got) == typeof(want) and got == want else "%s: got %s, want %s" % [at, got, want]


func check(name: String, got: Variant, want: Variant) -> bool:
	var d := diff(got, want)
	if d == "": return true
	bad += 1
	if bad <= 40: print("  ", name, d.left(300))
	return false


func maths(g: Dictionary) -> void:
	var r := Rng.new(42)
	for x in g.rolls: check("roll", r.next(), x)
	for x in g.pow: check("pow", J.pw(x[0], x[1]), x[2])
	for x in g.hypot: check("hypot", J.hypot(x[0], x[1]), x[2])
	for x in g.round: check("round", J.rnd(x[0]), x[1])


func shop(g: Dictionary) -> void:
	var m := Meta.new_meta()
	m.realms = 3.0
	var themes: Array = Meta.THEMES.filter(func(t): return t.name != "Deep Seam")
	var n := themes.size()
	for i in g.packs.size(): check("pack %d" % i, Meta.open_pack(m, themes[i % n].id, 500.0 + i, i == 0), g.packs[i])
	check("owned", m.owned, g.owned)
	check("shards", m.shards, g.shards)
	check("dry", m.dry, g.dry)
	check("price", [Meta.pack_price(m), Meta.pack_price(m, 10.0)], g.price)
	check("odds", themes.map(func(t): return Meta.draw_odds(m, t.id)), g.odds)
	var noon: float = Time.get_unix_time_from_datetime_string("2026-12-22T12:00:00") - Time.get_time_zone_from_system().bias * 60.0
	check("offer", Meta.refresh_offer(m, noon * 1000.0), g.offer)
	check("rank costs", Cards.CARDS.filter(func(c): return not c.get("hero") and not Cards.newer(c)).map(func(c): return [c.name, Meta.rank_cost(c.name, 2.0), Meta.rank_cost(c.name, 3.0)]), g.rankCosts)


func snap(s: Dictionary) -> Dictionary:
	return {
		"wave": s.wave, "t": s.t, "rng": s.r.state(), "fort": s.fort.hp, "fortMax": s.fort.max, "mana": s.mana, "aff": s.aff, "xp": s.xp, "embers": s.embers,
		"kills": s.kills, "plays": s.plays, "dmg": J.reduce(J.vals(s.dmgBy), 0.0, func(a, b): return a + b), "hand": s.hand.map(func(c): return c.name), "deck": s.deck.size(), "discard": s.discard.size(),
		"slots": s.slots.map(func(t): return [t.card.name, t.lvl, t.hp] if t != null else null), "back": s.back.map(func(f): return [f.card.name, f.lvl, f.left] if f != null else null),
	}


func play(s: Dictionary, max_t: float, on_wave: Callable) -> void:
	var next := 0.0
	while not s.over and s.t < max_t:
		Siege.step(s)
		if s.t >= next:
			next = s.t + THINK
			Siege.bot_think(s)
			while J.at(s.sp.picks, 0) != null and not s.over: if not Spoils.auto_pick(s): Spoils.take_pick(s, 0.0, -1.0)
			Spoils.auto_flask(s)
			if not s.enemies.any(func(e): return not e.dead) and s.queue.is_empty():
				Siege.trim_hand(s)
				if Siege.call_wave(s) and not on_wave.call(): return
		s.fx.clear()


func sieges(g: Array) -> void:
	var waves := 0
	var steps := 0.0
	var t0 := Time.get_ticks_usec()
	for row in g:
		var s: Dictionary = Siege.new_siege(row.opts)
		var i := [0]
		var name := "siege %d" % row.opts.seed
		play(s, 1500.0, func():
			i[0] += 1
			return i[0] <= row.waves.size() and check("%s wave call %d" % [name, i[0]], snap(s), row.waves[i[0] - 1]))
		waves += i[0]
		steps += s.t
		var end := snap(s)
		end.merge({ "over": s.over, "led": s.led, "boss": s.bossKills })
		check(name + " end", end, row.end)
		if row.has("save"): check(name + " save", JSON.parse_string(Siege.save_siege(s)), row.save)
	print("  %d sieges, %d waves, %.0f s of battle, %.0fx real time" % [g.size(), waves, steps, steps * 1e6 / (Time.get_ticks_usec() - t0)])


## The numbers the screens read, at every other wave. Reading them must leave the siege as it was.
func screens(g: Array) -> void:
	for row in g:
		var s: Dictionary = Siege.new_siege(row.opts)
		var i := [0]
		play(s, 400.0, func():
			if fmod(s.wave, 2.0):
				check("screen %d wave %d" % [row.opts.seed, s.wave], _screen(s), row.shown[i[0]])
				i[0] += 1
			return true)
		check("screen %d end" % row.opts.seed, snap(s), row.end)


func _screen(s: Dictionary) -> Dictionary:
	var pads := range(s.slots.size())
	return {
		"hand": J.copy(J.set_of(s.hand.map(func(c): return c.name)).keys()).map(func(n): return { "n": n, "card": Siege.card_numbers(s, n), "hit": Siege.spell_hit(s, n, 100.0), "text": Siege.text_scale(s, n), "trap": Siege.trap_damage(s, n) if Cards.CARD[n].type == "Trap" else 0.0,
			"circle": Siege.circle_of(s, n), "aim": Siege.aim_radius(s, n), "drop": pads.map(func(i): return Siege.drop_preview(s, i, n)) }),
		"pads": pads.map(func(i): return Siege.pad_numbers(s, i)), "next": [0.0, 1.0, 2.0].map(func(k): return Siege.preview_wave(s, k)), "call": Siege.next_call_size(s),
	}


## Every card played by hand once into a running fight.
func cards(g: Array) -> void:
	var list := Cards.CARDS.filter(func(c): return not c.get("token") and not c.get("hero") and not Cards.newer(c))  # the web game has no hero cards
	check("card count", list.size(), float(g.size()))
	for k in g.size():
		var c: Dictionary = list[k]
		var s: Dictionary = Siege.new_siege({ "seed": 9000.0 + k, "level": 20.0, "startWave": 20.0, "deck": J.copy(Cards.STARTER_DECK), "hero": k % 2 == 0, "realm": float(Cards.REALMS.find(c.collection)), "ranks": { c.name: 1.0 + k % 3 } })
		_give(s, "Spray Tower")
		_give(s, "Spray Tower")
		Siege.call_wave(s)
		_run(s, 8)
		var at := _give(s, c.name)
		check(c.name + " played", [at, snap(s)], [g[k].at, g[k].now])
		_run(s, 12)
		Siege.call_wave(s)
		_run(s, 12)
		check(c.name + " after", snap(s), g[k].end)


func _give(s: Dictionary, name: String) -> float:
	s.mana = 99.0
	var x: Dictionary = Siege.new_card(s, name)
	x.disc = 99.0
	s.hand.append(x)
	for pad in range(-1, s.slots.size()):
		if Siege.play(s, J.index(s.hand, x), pad):
			Siege.activate_pad(s, pad)
			return pad
	return -2.0


func _run(s: Dictionary, secs: int) -> void:
	for n in secs * 20: if not s.over: Siege.step(s)
	s.fx.clear()


## The web version ends with the third realm.
func _shut_fourth(d: Dictionary, e: Dictionary) -> void:
	e.realmOpened = ""
	d.meta.realms = 3.0
	d.realm = 2.0


func dynasties(g: Array) -> void:
	for run in g:
		var d := Dynasty.new_dynasty()
		var now := 1.7e12
		Dynasty.accrue(d, now)
		for n in run.rows.size():
			var s: Dictionary = Siege.new_siege({ "seed": run.seed * 100000.0 + n, "level": d.level, "startWave": Dynasty.muster_wave(d), "deck": J.copy(Cards.STARTER_DECK), "hero": d.sieges >= 1.0, "realm": d.realm, "rebirths": d.meta.rebirths, "bloodlines": d.meta.bloodlines, "xpMult": d.bloodXp, "spoils": Spoils.spoil_cfg(d) })
			play(s, 3600.0, func(): return true)
			Dynasty.note_cleared(d, s.wave - 1.0, s.bossKills.has(J.nn(J.at(Siege.REALM_BOSS, s.realm), "")))
			var e = Dynasty.end_siege(d, s, run.seed + n)
			if J.g(e, "realmOpened") == Cards.REALMS[3]: _shut_fourth(d, e)
			now += 3.0 * 3600000.0
			Dynasty.accrue(d, now)
			var away = Dynasty.collect_away(d)
			if Dynasty.can_reincarnate(d): Dynasty.reincarnate(d, null, run.seed * 7.0 + n)
			if not check("dynasty %d siege %d" % [run.seed, n + 1], { "t": s.t, "rng": s.r.state(), "end": e, "away": away, "level": d.level, "xp": d.xp, "embers": d.embers, "realm": d.realm, "realms": d.meta.realms, "gemsPaid": d.gemsPaid, "shards": d.meta.shards, "rate": Dynasty.passive_rate(d) }, run.rows[n]): break
			print("  dynasty %d, siege %d done" % [run.seed, n + 1])
