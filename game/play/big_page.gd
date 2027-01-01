class_name BigPage
## What is special about the elite or boss that comes next, and about the bosses after it, so that the player can plan for them.
## The page behind the countdown and the warning before a boss both take their words from here.


## One of the big ones: the boss of place `at` (Lane.boss_at), or an elite with -1.
static func facts(s: Dictionary, at: float) -> Dictionary:
	if at < 0.0: return { "name": "Elite", "tag": "An ordinary enemy, only bigger",
		"trait": "This enemy has no special power.", "words": [], "boss": false, "realm": false,
		"hp": Num.N.eliteHp, "lives": Num.N.leakElite }
	var b := Lane.boss_at(s.realm, at)
	var foe := Words.boss(b.name)
	return { "name": b.name, "tag": foe.tag, "trait": foe.trait, "words": ["Swift", "Armoured", "Roped", "Thorns"].filter(func(w): return w in foe.trait),
		"boss": true, "realm": Lane.REALM_BOSS.has(b.name), "hp": b.hp * Num.N.bossHp * b.get("n", 1.0),
		"lives": Num.N.leakRealmBoss if Lane.REALM_BOSS.has(b.name) else Num.N.leakBoss }


## The one that is here, or else the one the countdown is for.
static func next(s: Dictionary) -> Dictionary:
	var here = Waves.big_one(s)
	return facts(s, s.bossAt if (here.get("boss") != null if here != null else Waves.boss_next(s)) else -1.0)


static func show(play: Control) -> void:
	var s: Dictionary = play.s
	var tip: Sheet = play.tip
	var one := next(s)
	var title: String = one.name if one.boss else "The elite"
	tip.page()
	tip.head("%s is here" % title if Waves.big_one(s) != null else "%s in %ds" % [one.name, int(Waves.big_in(s) if s.begun else Num.N.bigS)], 72)
	tip.say(one.tag, 38, Look.DIM)
	var says := Words.rules(one.trait, 42)
	if one.boss: tip.beside(_face(one.name, 230.0), says, 42)
	else: tip.say(says, 42, Look.PAPER, play.keyword)
	for w in one.words: tip.say("[b]%s[/b]: %s" % [w, Words.meaning(w).trim_prefix("Enemy trait. ")], 36)
	var hard := "" if one.boss else ", and hits twice as hard"
	var back := " and comes back later at full health" if one.boss else ""
	tip.say("%s times the health of an ordinary enemy%s. At your gate, %s costs %s lives%s." % [J.s(one.hp), hard, one.name if one.boss else "an elite",
		J.s(one.lives), back], 38)
	_after(play, one)
	var goal := RealmPage.goal(play)
	if s.haste >= 1.5:
		tip.say("No enemy comes close, so time runs %d× as fast and enemies grow stronger sooner. Your ◆ and cards don't come faster. " % roundi(s.haste)
			+ "Time slows down again as soon as an enemy gets past the first quarter of the road.", 38)
	tip.say("%s survived. Your longest siege here: %s.%s" % [Flow.clock(Flow.lived(s)),
		Flow.clock(maxf(Dynasty.longest(play.d, s.realm), Flow.lived(s))), " %s." % goal if goal else ""], 34, Look.DIM)


## The bosses that follow, up to the one that guards the next realm.
static func _after(play: Control, one: Dictionary) -> void:
	var s: Dictionary = play.s
	var at: float = s.bossAt + (10.0 if one.boss else 0.0)
	if one.realm: return
	play.tip.head("After that", 52)
	while true:
		var b := facts(s, at)
		play.tip.beside(_face(b.name, 130.0), "[b]%s[/b]\n%s" % [b.name, b.trait], 36)
		if b.realm: return
		at += 10.0


static func _face(name: String, n: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(n, n)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var piece := Art.foe_by_id(name)
		var t := Art.tex(piece.file)
		if t == null: return
		var high: float = t.get_height() / piece.rows / piece.unit
		Art.draw_on(c, piece, 0, Vector2(n * 0.5, n * piece.ay / piece.unit / high), n / high))
	return c
