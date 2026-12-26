class_name LabPage
extends RefCounted
## The Laboratory: the skill tree, and research that keeps running while the game is closed. Both work at once,
## also in the siege being fought.

var part := "skills"
var _jobs := []  ## running projects on screen: [key, bar, time left, how long it takes]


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
		j[2].text = Parts.clock(job.ends - J.now())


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
	var points := Look.fill(Look.deal([Parts.plural(free, "point")], func(): c.play.explain(Parts.plural(free, "skill point"), ["You get 1 skill point every %s levels, up to level %s." % [J.s(Num.N.levelsPerPoint), J.s(Meta.level_cap(m))], "Skills work at once, also in the battle you are fighting."]), false, 48))
	var top := Parts.line([points, Parts.grow(Control.new())])
	if spent: top.add_child(Look.off(Look.deal(["Reset", J.loc(price), "@embers"] if price else ["Reset"], _reset.bind(c, price), false, 36), d.embers < price))
	c.bar.add_child(top)
	for t in Meta.TIERS:
		var open: bool = spent >= t.gate
		var why := "" if open else "Spend %s" % Parts.plural(t.gate - spent, "more point")
		if t.gate > Meta.points_at(Meta.level_cap(m)): why = "Reincarnate first"
		var h := Parts.title(t.name, why)
		if not open: h.get_child(0).add_theme_color_override("font_color", Look.DIM)
		box.add_child(h)
		var grid := Parts.pairs()
		for sk in t.skills:
			var have: float = J.nn(m.skills.get(sk.name), 0.0)
			var last := [Look.label("Learned", 34, Look.GREEN, Look.bold)] if have >= sk["max"] else [_spend(c, ["Learn ", J.s(sk.points), "@skills"], _learn.bind(c, sk.name), Meta.can_learn(m, d.level, sk.name) == null)]
			if have < sk["max"] and sk["max"] > 1.0: last.append(Look.label("%s/%s" % [J.s(have), J.s(sk["max"])], 34, Look.DIM))
			grid.add_child(Parts.entry(sk.name, Words.icons(sk.text, 34), last, _skill.bind(c, sk), not open))
		box.add_child(grid)


## One skill: what it does, with its keywords, and the button that learns it.
func _skill(c: Castle, sk: Dictionary) -> void:
	c.pop.page()
	c.pop.head(sk.name, 76)
	c.pop.say(Words.rules(sk.text, 40), 40, Look.PAPER, c.play.keyword)
	if J.nn(c.d.meta.skills.get(sk.name), 0.0) >= sk["max"]: return
	var no = Meta.can_learn(c.d.meta, c.d.level, sk.name)
	if no != null: c.pop.say(no, 36, Look.DIM)
	else: c.pop.act(Look.deal(["Learn for", J.s(sk.points), "@skills"], func(): c.pop.close(); _learn(c, sk.name), true))


func _learn(c: Castle, name: String) -> void:
	if not Meta.learn(c.d.meta, c.d.level, name): return
	Prefs.buzz(15)
	Sound.play("learn")
	c.changed()


func _reset(c: Castle, price: float) -> void:
	c.pop.page(true, false, 0.72, false)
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
	var slot = Meta.free_job_slot(m)
	var grid := Parts.pairs()
	for p in Meta.projects_for(m):
		var key := _running(m, p.name)
		var time := Meta.research_time(m, p.name)
		var press := _project.bind(c, p.name)
		if key:
			var bar := Parts.bar(0.0, Look.SEA, 18)
			var left := Look.label("", 34, Look.SEA, Look.bold)
			grid.add_child(Parts.entry(p.name, _gain(m, p.name), [Parts.middle(bar), left, _spend(c, [J.loc(Meta.rush_price(m, key)), "@embers"], _rush.bind(c, key), d.embers >= Meta.rush_price(m, key))], press))
			_jobs.append([key, bar, left, time])
		else:
			var price := Meta.research_price(m, p.name)
			var ready: bool = m.emberEarned >= Meta.RESEARCH_UNLOCK and slot != null and d.embers >= price
			grid.add_child(Parts.entry(p.name, _gain(m, p.name), [_spend(c, [J.loc(price), "@embers"] if price else ["Free"], _start.bind(c, p.name), ready), Look.icon("timer", 34), Look.label(Parts.clock(time), 34, Look.DIM)], press))
	box.add_child(grid)
	tick(c)


## A price that buys at one tap, on the entry it belongs to. The entry around it explains.
static func _spend(_c: Castle, words: Array, press: Callable, ready: bool) -> Button:
	var b := Look.deal(words, press, ready, 34)
	b.custom_minimum_size.y = 76
	return Look.off(b, not ready)


static func _running(m: Dictionary, name: String) -> String:
	for k in ["job", "job2"]:
		if J.g(m[k], "name") == name: return k
	return ""


static func _gain(m: Dictionary, name: String) -> String:
	var n: Dictionary = Meta.research_nums(m, name)
	return "%s [b]%s[/b] → [b][color=#7fe0a0]%s[/color][/b]" % [n.stat, n.now, n.next]


## One project: what it gives, how long it takes, and the button that starts or rushes it.
func _project(c: Castle, name: String) -> void:
	var m: Dictionary = c.d.meta
	var key := _running(m, name)
	c.pop.page()
	c.pop.head(name, 76)
	c.pop.say(_gain(m, name), 42)
	if key:
		var rush := Meta.rush_price(m, key)
		c.pop.act(Look.off(Look.deal(["Finish now", J.loc(rush), "@embers"], func(): c.pop.close(); _rush(c, key), true), c.d.embers < rush))
		return
	c.pop.say("Takes %s, also while the game is closed. The effect starts as soon as the research is done." % Parts.clock(Meta.research_time(m, name)), 36, Look.DIM)
	if m.emberEarned < Meta.RESEARCH_UNLOCK: return
	if Meta.free_job_slot(m) == null: c.pop.say("Another project is running.", 36, Look.CORAL)
	else:
		var price := Meta.research_price(m, name)
		c.pop.act(Look.off(Look.deal(["Start for", J.loc(price), "@embers"] if price else ["Start free"], func(): c.pop.close(); _start(c, name), true), c.d.embers < price))


func _start(c: Castle, name: String) -> void:
	if Meta.start_research(c.d.meta, name, J.now(), c.pay): c.changed()


func _rush(c: Castle, key: String) -> void:
	var job = c.d.meta[key]
	if job == null or not c.pay(Meta.rush_price(c.d.meta, key)): return
	job.ends = J.now()
	c.play.check_research()
	c.changed()
