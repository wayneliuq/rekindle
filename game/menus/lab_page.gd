class_name LabPage
extends RefCounted
## The Laboratory: the skill tree, and research that keeps running while the game is closed. Both apply from the next castle.

var part := "skills"
var _jobs := []  ## running projects on screen: [key, bar, time left, rush button]


func enter(c: Castle) -> void:
	if not Castle.part_open(c.d, part): part = "research" if part == "skills" else "skills"


## Only what moves is redrawn, so a button is never swapped under a finger.
func tick(c: Castle) -> void:
	if part != "research": return
	for j in _jobs:
		var job = c.d.meta[j[0]]
		if job == null:
			c.refresh()
			return
		if not is_instance_valid(j[1]): continue
		j[1].value = 1.0 - (job.ends - J.now()) / j[3]
		j[2].text = Parts.clock(job.ends - J.now()) + " left"


func build(c: Castle, box: VBoxContainer) -> void:
	_jobs = []
	var parts := []
	for p in [["skills", "Skills", "skills"], ["research", "Research", "research"]]:
		if Castle.part_open(c.d, p[0]): parts.append(p + [Castle.part_waits(c.d, p[0])])
	if parts.size() > 1: c.bar.add_child(Parts.choices(parts, part, func(id): c.go("lab:" + id)))
	if part == "skills": _skills(c, box)
	else: _research(c, box)


func _skills(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var m: Dictionary = d.meta
	var free := Meta.points_free(m, d.level)
	var spent := Meta.points_spent(m)
	var price := Meta.respec_price(m)
	var reset := Look.deal(["Reset points", J.loc(price), "@embers"] if price else ["Reset points", "(free)"], func(): _reset(c, price), false, 34)
	reset.custom_minimum_size.y = 96
	Look.off(reset, not spent or d.embers < price)
	c.bar.add_child(Parts.plate(Parts.line([Parts.middle(Look.label(J.s(free), 60, Look.GOLD if free else Look.PAPER, Look.bold)), Parts.grow(Parts.middle(Look.label("points to spend · %s spent" % J.s(spent), 36, Look.DIM))), reset])))
	box.add_child(Parts.note("You get 1 skill point every %s levels, up to the level cap (current: %s). Skills apply from your next castle." % [J.s(Num.N.levelsPerPoint), J.s(Meta.level_cap(m))]))
	for t in Meta.TIERS:
		var open: bool = spent >= t.gate
		var why := "" if open else "spend %s to open" % Parts.plural(t.gate - spent, "more point")
		if t.gate > Meta.points_at(Meta.level_cap(m)): why = "reincarnate first, for a higher level cap"
		var h := Parts.title(t.name, why)
		if not open: h.get_child(0).add_theme_color_override("font_color", Look.DIM)
		box.add_child(h)
		for sk in t.skills:
			var have: float = J.nn(m.skills.get(sk.name), 0.0)
			var no = Meta.can_learn(m, d.level, sk.name)
			var words := Parts.column(4)
			words.add_child(Look.label(sk.name + ("  %s/%s" % [J.s(have), J.s(sk["max"])] if sk["max"] > 1.0 else ""), 42, Look.PAPER if open else Look.DIM, Look.bold))
			words.add_child(Look.rich(Words.rules(sk.text, 34), 34, Color(Look.PAPER, 0.85) if open else Look.DIM, c.play.keyword))
			var line := Parts.line([words], 24)
			if have >= sk["max"]: line.add_child(Parts.middle(Look.label("Learned", 36, Look.GREEN, Look.bold)))
			else:
				var b := Look.deal(["Learn · " + J.s(sk.points)], func(): _learn(c, sk.name), no == null, 36)
				b.custom_minimum_size = Vector2(220, 100)
				line.add_child(Parts.middle(Look.off(b, no != null)))
			box.add_child(Parts.plate(line, Color(Look.GREEN, 0.6) if have else Color(Look.BRONZE, 0.45 if open else 0.2)))


func _learn(c: Castle, name: String) -> void:
	if not Meta.learn(c.d.meta, c.d.level, name): return
	Prefs.buzz(15)
	Sound.play("learn")
	c.changed()


func _reset(c: Castle, price: float) -> void:
	c.pop.page()
	c.pop.head("Reset your skills?", 76)
	c.pop.say("You get all your points back%s. The next reset costs %s Sparks." % [" for %s Sparks" % J.loc(price) if price else ", free this time", J.loc(_after(c, price))], 40)
	c.pop.row([Look.button("Not now", c.pop.close), Look.button("Reset", func():
		c.pop.close()
		var m: Dictionary = c.d.meta
		if not c.pay(price): return
		if price: m.paidRespecs += 1.0
		elif m.freeRespec: m.freeRespec = false
		else: m.extraRespec = false
		m.skills = {}
		c.changed())])


## What the reset after this one costs.
static func _after(c: Castle, price: float) -> float:
	var m := { "freeRespec": false, "extraRespec": false, "paidRespecs": c.d.meta.paidRespecs + (1.0 if price else 0.0), "bloodlines": c.d.meta.bloodlines }
	return Meta.respec_price(m)


func _research(c: Castle, box: VBoxContainer) -> void:
	var d := c.d
	var m: Dictionary = d.meta
	if m.emberEarned < Meta.RESEARCH_UNLOCK:
		box.add_child(Parts.note("Earn %s Sparks to open Research (current: %s)." % [J.s(Meta.RESEARCH_UNLOCK), Look.short(floorf(m.emberEarned))], 38))
	else: box.add_child(Parts.note("One project at a time. It keeps running while the game is closed, and applies from your next castle." + (" Your first project is free." if Meta.first_project_free(m) else "")))
	var slot = Meta.free_job_slot(m)
	for p in Meta.projects_for(m):
		var n: Dictionary = Meta.research_nums(m, p.name)
		var key := ""
		for k in ["job", "job2"]:
			if J.g(m[k], "name") == p.name: key = k
		var level := Look.label(J.s(Meta.lv(m, p.name)), 52, Look.GOLD, Look.bold)
		level.custom_minimum_size.x = 76
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var words := Parts.column(4)
		words.add_child(Look.label(p.name, 42, Look.PAPER, Look.bold))
		words.add_child(Look.rich("%s [b]%s[/b] → [b][color=#7fe0a0]%s[/color][/b]" % [n.stat, n.now, n.next], 36))
		var line := Parts.line([Parts.middle(level), words], 22)
		if key:
			var time := Meta.research_time(m, p.name)
			var left := Look.label("", 34, Look.DIM)
			var bar := Parts.bar(0.0, Look.SEA, 18)
			words.add_child(bar)
			words.add_child(left)
			_jobs.append([key, bar, left, time])
			var rush := Look.deal(["Rush", J.loc(Meta.rush_price(m, key)), "@embers"], func(): _rush(c, key), true, 36)
			line.add_child(Parts.middle(Look.off(rush, d.embers < Meta.rush_price(m, key))))
		else:
			words.add_child(Parts.line([Look.icon("timer", 34), Look.label(Parts.clock(Meta.research_time(m, p.name)), 34, Look.DIM)], 8))
			var price := Meta.research_price(m, p.name)
			var ready: bool = m.emberEarned >= Meta.RESEARCH_UNLOCK and slot != null and d.embers >= price
			var go := Look.deal([J.loc(price), "@embers"] if price else ["Free"], func(): _start(c, p.name), ready, 38)
			go.custom_minimum_size = Vector2(210, 100)
			line.add_child(Parts.middle(Look.off(go, not ready)))
		box.add_child(Parts.plate(line, Look.SEA if key else Color(Look.BRONZE, 0.45)))
	tick(c)


func _start(c: Castle, name: String) -> void:
	if Meta.start_research(c.d.meta, name, J.now(), c.pay): c.changed()


func _rush(c: Castle, key: String) -> void:
	var job = c.d.meta[key]
	if job == null or not c.pay(Meta.rush_price(c.d.meta, key)): return
	job.ends = J.now()
	c.play.check_research()
	c.changed()
